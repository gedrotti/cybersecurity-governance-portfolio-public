Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.RiskScore.psm1') -Force
$script:classes=@('Unchanged','PersistentFail','NewFail','ResolvedFail','ConfirmedFromUnknown','NewApplicableFail','FailToUnknown','FailToNotApplicable','OtherStatusChange','SeverityChanged','IdentityConflict','BaselineOnlyFinding','CurrentOnlyFinding','BaselineOnlyModule','CurrentOnlyModule')
function Convert-SCDate {
    param([string]$Value)
    $d=[datetime]::MinValue
    if(-not [datetime]::TryParseExact($Value,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$d)){throw 'Dates must be yyyy-MM-dd.'}
    $d
}
function Get-SCHash {
    param([string[]]$Parts)
    $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Parts -Compress))
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
}
function Get-SCClass {
    param($Before,$After,[bool]$BothSources)
    if($null -eq $Before){if($BothSources){return 'CurrentOnlyFinding'}return 'CurrentOnlyModule'}
    if($null -eq $After){if($BothSources){return 'BaselineOnlyFinding'}return 'BaselineOnlyModule'}
    if($Before.id -cne $After.id -or $Before.subject -cne $After.subject){return 'IdentityConflict'}
    if($Before.status -ceq $After.status){
        if($After.status -ceq 'Fail'){return 'PersistentFail'}
        if($Before.severity -cne $After.severity){return 'SeverityChanged'}
        return 'Unchanged'
    }
    switch -CaseSensitive ("$($Before.status):$($After.status)") {
        'Pass:Fail' {'NewFail'}
        'Fail:Pass' {'ResolvedFail'}
        'Unknown:Fail' {'ConfirmedFromUnknown'}
        'NotApplicable:Fail' {'NewApplicableFail'}
        'Fail:Unknown' {'FailToUnknown'}
        'Fail:NotApplicable' {'FailToNotApplicable'}
        default {'OtherStatusChange'}
    }
}
function Get-SCCounts {
    param([object[]]$Rows)
    $c=[ordered]@{};foreach($k in $script:classes){$c[$k]=0}
    $matched=0;$bf=0;$af=0;$bc=0;$ac=0;$severity=0;$same=0
    foreach($r in $Rows){
        $c[$r.classification]++
        if($r.comparable){
            $matched++
            if($r.baselineStatus -ceq 'Fail'){$bf++;if($r.baselineSeverity -ceq 'Critical'){$bc++}}
            if($r.currentStatus -ceq 'Fail'){$af++;if($r.currentSeverity -ceq 'Critical'){$ac++}}
            if($r.severityChanged){$severity++}
            if($r.baselineStatus -ceq $r.currentStatus -and -not $r.severityChanged){$same++}
        }
    }
    [ordered]@{rows=$Rows.Count;matched=$matched;unmatched=$Rows.Count-$matched;unchangedStatusAndSeverity=$same;severityChanges=$severity;
        baselineMatchedFail=$bf;currentMatchedFail=$af;matchedFailDelta=if($matched){$af-$bf}else{$null};
        baselineMatchedCritical= $bc;currentMatchedCritical=$ac;matchedCriticalDelta=if($matched){$ac-$bc}else{$null};classes=$c}
}
function Get-ADAuditSnapshotComparison {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string[]]$BaselineEvidencePath,[Parameter(Mandatory)][string[]]$CurrentEvidencePath,
        [Parameter(Mandatory)][string]$BaselineDate,[Parameter(Mandatory)][string]$CurrentDate,[Parameter(Mandatory)][string]$RiskPolicyPath)
    if((Convert-SCDate $CurrentDate) -le (Convert-SCDate $BaselineDate)){throw 'Current date must follow baseline date.'}
    $policy=Read-RiskPolicy -Path $RiskPolicyPath
    $b=Get-RiskAssessment -Policy $policy -EvidencePath $BaselineEvidencePath
    $a=Get-RiskAssessment -Policy $policy -EvidencePath $CurrentEvidencePath
    $bi=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::OrdinalIgnoreCase)
    $ai=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($x in $b.findings){$bi.Add(($x.module+':'+$x.id),$x)}
    foreach($x in $a.findings){$ai.Add(($x.module+':'+$x.id),$x)}
    $keys=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $keys.UnionWith($bi.Keys);$keys.UnionWith($ai.Keys)
    $bm=@{};$am=@{};foreach($m in $b.modules){$bm[$m.module]=$m};foreach($m in $a.modules){$am[$m.module]=$m}
    $rows=@(foreach($key in @($keys|Sort-Object -Culture en-US -CaseSensitive)){
        $before=$null;$after=$null;$null=$bi.TryGetValue($key,[ref]$before);$null=$ai.TryGetValue($key,[ref]$after)
        $m=if($null -ne $before){$before.module}else{$after.module}
        $both=$bm[$m].availability -ceq 'Present' -and $am[$m].availability -ceq 'Present'
        $class=Get-SCClass $before $after $both
        $comp=$null -ne $before -and $null -ne $after -and $class -cne 'IdentityConflict'
        [pscustomobject][ordered]@{module=$m;baselineRef=if($null -ne $before){Get-SCHash @($m,$before.id,$before.subject)}else{$null};
            currentRef=if($null -ne $after){Get-SCHash @($m,$after.id,$after.subject)}else{$null};
            baselineStatus=if($null -ne $before){$before.status}else{$null};currentStatus=if($null -ne $after){$after.status}else{$null};
            baselineSeverity=if($null -ne $before){$before.severity}else{$null};currentSeverity=if($null -ne $after){$after.severity}else{$null};
            comparable=$comp;classification=$class;severityChanged=if($comp){$before.severity -cne $after.severity}else{$null}}
    })
    $modules=@(foreach($m in @($policy.expectedModules.Keys|Sort-Object -Culture en-US)){
        $left=$bm[$m];$right=$am[$m];$r=@($rows|Where-Object module -ceq $m)
        $scope=if($left.availability -ceq 'Present' -and $right.availability -ceq 'Present'){'Both'}elseif($left.availability -ceq 'Present'){'BaselineOnly'}elseif($right.availability -ceq 'Present'){'CurrentOnly'}else{'Neither'}
        [pscustomobject]([ordered]@{module=$m;scope=$scope;baselineTotal=$left.total;currentTotal=$right.total;baselineSourceSha256=$left.sourceSha256;currentSourceSha256=$right.sourceSha256;
            baselineCompletionSha256=$left.completionSha256;currentCompletionSha256=$right.completionSha256}+(Get-SCCounts $r))
    })
    $summary=Get-SCCounts $rows
    $summary.baselineSources=$b.summary.presentModules;$summary.currentSources=$a.summary.presentModules
    $summary.commonSources=@($modules|Where-Object scope -ceq 'Both').Count;$summary.expectedSources=$policy.expectedModules.Count
    $summary.baselineObserved=$b.summary.total;$summary.currentObserved=$a.summary.total
    $summary.baselineObservedFail=$b.summary.fail;$summary.currentObservedFail=$a.summary.fail
    $summary.scope=if($summary.commonSources -eq 0){'NoCommonSources'}elseif($summary.matched -eq 0){'NoMatchedFindings'}elseif($summary.commonSources -eq $summary.expectedSources -and $summary.unmatched -eq 0){'CompleteMatchedScope'}else{'PartialMatchedScope'}
    if(@($rows|Where-Object {$null -ne $_.baselineRef}).Count -ne $b.summary.total -or @($rows|Where-Object {$null -ne $_.currentRef}).Count -ne $a.summary.total -or
        ($summary.classes.Values|Measure-Object -Sum).Sum -ne $rows.Count -or
        ($summary.matched -gt 0 -and
            $summary.matchedFailDelta -ne ($summary.classes.NewFail+$summary.classes.ConfirmedFromUnknown+$summary.classes.NewApplicableFail-$summary.classes.ResolvedFail-$summary.classes.FailToUnknown-$summary.classes.FailToNotApplicable))){
            throw 'Comparison reconciliation failed.'
        }
    [pscustomobject][ordered]@{schemaVersion=1;method='AuditSnapshotComparison-v1';mode='Fixture';domain=$policy.domain;baselineDate=$BaselineDate;currentDate=$CurrentDate;
        dateBasis='CallerDeclaredNotCaptureVerified';identityBasis='ExactModuleIdSubject';approval='PendingHumanApproval';execution='NotPerformed';complianceConclusion='NotAssessed';
        summary=$summary;modules=$modules;changes=$rows}
}
function New-SCHtml {
    param($Comparison,[string]$Lang)
    $pt=$Lang -ceq 'pt-BR';$s=$Comparison.summary
    $l=if($pt){
        @{
            title='Comparação histórica de auditorias AD';
            other='English';
            note='Dados fictícios. Datas declaradas, não comprovam a data de coleta. Apenas correspondências exatas de módulo, ID e objeto são comparáveis. Não é prova de remediação nem conformidade.';
            scope='Escopo comum';
            matched='Observações comparáveis';
            unmatched='Sem correspondência segura';
            delta='Variação de desvios comparáveis';
            classes='Classificação das observações';
            modules='Escopo por módulo';
            module='Módulo';
            before='Base';
            after='Atual';
            common='Comuns';
            change='Variação';
            count='Quantidade';
            details='Resultado';
            json='Dados JSON';
            csv='Alterações CSV';
            sourceNote='Ausência de fonte, ausência de observação ou alteração do identificador não significa resolução. A redução de desvios pode decorrer de perda de evidência.';
            classNames=@('Sem alteração',
                'Desvio persistente',
                'Novo desvio',
                'Desvio convertido em aprovação',
                'Confirmado a partir de lacuna',
                'Novo desvio aplicável',
                'Desvio agora indeterminado',
                'Desvio agora não aplicável',
                'Outra mudança de estado',
                'Mudança de criticidade',
                'Conflito de identidade',
                'Observação só na base',
                'Observação só na atual',
                'Fonte só na base',
                'Fonte só na atual');
            scopeNames=@{
                Both='Ambas';
                BaselineOnly='Só base';
                CurrentOnly='Só atual';
                Neither='Nenhuma'
            }
        }
    }else{
        @{
            title='AD audit snapshot comparison';
            other='Português';
            note='Synthetic data. Caller-declared dates do not verify capture time. Only exact module, ID and subject matches are comparable. Not proof of remediation or compliance.';
            scope='Common sources';
            matched='Comparable observations';
            unmatched='Without safe match';
            delta='Comparable deviation delta';
            classes='Observation classifications';
            modules='Module scope';
            module='Module';
            before='Baseline';
            after='Current';
            common='Matched';
            change='Delta';
            count='Count';
            details='Outcome';
            json='JSON data';
            csv='Changes CSV';
            sourceNote='Missing sources, missing observations or changed identities do not imply resolution. A decrease in deviations can reflect loss of evidence.';
            classNames=@('Unchanged',
                'Persistent deviation',
                'New deviation',
                'Deviation now passed',
                'Confirmed from unknown',
                'New applicable deviation',
                'Deviation now unknown',
                'Deviation now not applicable',
                'Other status change',
                'Severity change',
                'Identity conflict',
                'Baseline-only observation',
                'Current-only observation',
                'Baseline-only source',
                'Current-only source');
            scopeNames=@{
                Both='Both';
                BaselineOnly='Baseline only';
                CurrentOnly='Current only';
                Neither='Neither'
            }
        }
    }
    $other=if($pt){'en'}else{'pt-BR'}
    $e={param($v)if($null -eq $v){'N/A'}else{[Net.WebUtility]::HtmlEncode([string]$v)}}
    $cards=@(@($l.scope,"$($s.commonSources)/$($s.expectedSources)"),@($l.matched,$s.matched),@($l.unmatched,$s.unmatched),@($l.delta,$s.matchedFailDelta))
    $cardHtml=($cards|ForEach-Object {"<div class='metric'><span>$(& $e $_[0])</span><strong>$(& $e $_[1])</strong></div>"}) -join ''
    $classRows=($(for($i=0;$i -lt $script:classes.Count;$i++){"<tr><th scope='row'>$(& $e $l.classNames[$i])</th><td>$($s.classes[$script:classes[$i]])</td></tr>"})) -join ''
    $moduleRows=($Comparison.modules|ForEach-Object {"<tr><th scope='row'>$(& $e $_.module)</th><td>$(& $e $l.scopeNames[$_.scope])</td><td>$(& $e $_.baselineTotal)</td><td>$(& $e $_.currentTotal)</td><td>$($_.matched)</td><td>$(& $e $_.matchedFailDelta)</td></tr>"}) -join ''
    @"
<!doctype html><html lang="$Lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$(& $e $l.title)</title><style>
*{box-sizing:border-box}body{margin:0;background:#f1f5f9;color:#172b42;font:15px system-ui,sans-serif;line-height:1.55}main{max-width:1200px;margin:auto;padding:24px}header{background:#15334f;color:white;padding:26px;border-radius:14px}header a{color:#c6e9ff}h1{font-size:clamp(24px,4vw,34px);line-height:1.2}h2{font-size:20px;margin:0 0 12px}.metrics{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;margin:18px 0}.metric,section{background:white;border:1px solid #d9e3ee;border-radius:10px;padding:16px;min-width:0}.metric{display:flex;flex-direction:column;gap:8px}.metric strong{font-size:28px;margin-top:auto}.metric span{color:#46627d}section{margin:14px 0}.note{background:#fff5df;padding:14px;border-radius:9px}.wrap{overflow:auto;max-height:65vh;border:1px solid #d9e3ee;border-radius:8px}table{width:100%;border-collapse:separate;border-spacing:0}table.module{min-width:820px}th,td{padding:10px 12px;text-align:left;border-bottom:1px solid #e2e9f1}thead th{position:sticky;top:0;background:#dce8f4}tbody th{font-weight:600;overflow-wrap:anywhere}td{font-variant-numeric:tabular-nums}a{color:#175d85}.wrap:focus-visible{outline:3px solid #175d85}@media(max-width:720px){main{padding:12px}header{padding:18px}.metrics{grid-template-columns:repeat(2,minmax(0,1fr))}.metric,section{padding:12px}}
</style></head><body><main><header><a href="comparison.$other.html">$(& $e $l.other)</a><h1>$(& $e $l.title)</h1><p>$(& $e $l.note)</p><p>$(& $e $Comparison.baselineDate) → $(& $e $Comparison.currentDate)</p></header><div class="metrics">$cardHtml</div><p class="note">$(& $e $l.sourceNote)</p><section><h2>$(& $e $l.classes)</h2><div class="wrap" tabindex="0"><table><thead><tr><th scope="col">$(& $e $l.details)</th><th scope="col">$(& $e $l.count)</th></tr></thead><tbody>$classRows</tbody></table></div></section><section><h2>$(& $e $l.modules)</h2><div class="wrap" tabindex="0"><table class="module"><thead><tr><th scope="col">$(& $e $l.module)</th><th scope="col">$(& $e $l.scope)</th><th scope="col">$(& $e $l.before)</th><th scope="col">$(& $e $l.after)</th><th scope="col">$(& $e $l.common)</th><th scope="col">$(& $e $l.change)</th></tr></thead><tbody>$moduleRows</tbody></table></div></section><footer><a href="comparison.json">$(& $e $l.json)</a> · <a href="changes.csv">$(& $e $l.csv)</a></footer></main></body></html>
"@
}
function Export-ADAuditSnapshotComparison {
    [CmdletBinding()]param([Parameter(Mandatory)]$Comparison,[Parameter(Mandatory)][string]$OutputDirectory)
    if($Comparison.mode -cne 'Fixture' -or $Comparison.domain -cne 'corp.example.com' -or $Comparison.method -cne 'AuditSnapshotComparison-v1'){throw 'Only synthetic comparison accepted.'}
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    # CSV contains only fixed enumerations, module names and digest references, never raw identities or details.
    $csv=@($Comparison.changes|ConvertTo-Csv -NoTypeInformation)
    $outputs=[ordered]@{'comparison.json'=($Comparison|ConvertTo-Json -Depth 12);'changes.csv'=($csv -join [Environment]::NewLine);'comparison.en.html'=(New-SCHtml $Comparison 'en');'comparison.pt-BR.html'=(New-SCHtml $Comparison 'pt-BR')}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    foreach($name in $outputs.Keys){
        $stream=[IO.File]::Open((Join-Path $full $name),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($outputs[$name]+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
    }
    $marker=[ordered]@{event='audit_snapshot_comparison_complete';utc=[DateTime]::UtcNow.ToString('o');mode='Fixture';count=$Comparison.summary.rows;matched=$Comparison.summary.matched;status='success';execution='NotPerformed'}
    $stream=[IO.File]::Open((Join-Path $full 'audit.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($marker|ConvertTo-Json -Compress)+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
}
Export-ModuleMember -Function Get-ADAuditSnapshotComparison,Export-ADAuditSnapshotComparison
