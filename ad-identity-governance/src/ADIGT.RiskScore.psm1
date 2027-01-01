Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:levels = @('Critical','High','Medium','Low')
$script:states = @('Pass','Fail','Unknown','NotApplicable')
$script:requiredFields = @('id','module','subject','status','severity','detailEn','detailPt','recommendationEn','recommendationPt')
$script:demoPaths = [ordered]@{
    'access-review'='access-review'; 'adminsdholder-audit'='adminsdholder'; 'computer-compliance'='computer-compliance'
    'cross-department'='cross-department'; 'dc-health'='dc-health'; 'delegation-audit'='delegation'
    'disabled-account-access'='disabled-access'; 'empty-groups'='empty-groups'; 'gpo-audit'='gpo-audit'
    'group-ownership'='group-ownership'; 'inactive-accounts'='inactive'; 'identity-lifecycle'='lifecycle'
    'nested-group-audit'='nested'; 'ntfs-audit'='ntfs'; 'orphan-accounts'='orphan'; 'ou-compliance'='ou-compliance'
    'password-compliance'='password-compliance'; 'privileged-account-audit'='privilege'
    'service-account'='service-accounts'; 'share-permissions'='share-permissions'; 'sod'='sod'
}
function Assert-RiskKeys {
    param($Object,[string[]]$Keys,[switch]$AllowExtra)
    if($Object -isnot [System.Collections.IDictionary]){throw 'Expected a JSON object.'}
    if(-not $AllowExtra -and $Object.Count -ne $Keys.Count){throw 'Unexpected object fields.'}
    foreach($k in $Keys){if($Object.Keys -cnotcontains $k){throw "Missing field: $k"}}
}
function Assert-RiskUniqueJson {
    param([System.Text.Json.JsonElement]$Element)
    if($Element.ValueKind -eq 'Object'){
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($p in $Element.EnumerateObject()){
            if(-not $seen.Add($p.Name)){throw 'Duplicate JSON object key.'}
            Assert-RiskUniqueJson $p.Value
        }
    }elseif($Element.ValueKind -eq 'Array'){
        foreach($e in $Element.EnumerateArray()){Assert-RiskUniqueJson $e}
    }
}
function Read-RiskJson {
    param([string]$Path,[int]$MaxBytes=16777216)
    if([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('\\') -or $Path.StartsWith('//')){throw 'Local file required.'}
    $file=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($file.Attributes -band [System.IO.FileAttributes]::ReparsePoint){throw 'Reparse points are not accepted.'}
    if($file -isnot [System.IO.FileInfo]){throw 'Expected a local file.'}
    $parent=$file.Directory
    while($null -ne $parent){if($parent.Attributes -band [System.IO.FileAttributes]::ReparsePoint){throw 'Reparse points are not accepted.'};$parent=$parent.Parent}
    if($file -isnot [System.IO.FileInfo] -or $file.Length -gt $MaxBytes){throw 'Invalid file or size limit exceeded.'}
    $bytes=[System.IO.File]::ReadAllBytes($file.FullName)
    if($bytes.Length -gt $MaxBytes){throw 'File size limit exceeded.'}
    $raw=[System.Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xFEFF)
    $doc=[System.Text.Json.JsonDocument]::Parse($raw)
    try{Assert-RiskUniqueJson $doc.RootElement}finally{$doc.Dispose()}
    $data=ConvertFrom-Json -InputObject $raw -AsHashtable -NoEnumerate -Depth 64 -DateKind String
    [pscustomobject]@{data=$data;sha256=[Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()}
}
function Read-RiskPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=(Read-RiskJson $Path 65536).data
    Assert-RiskPolicy $p
    $p
}
function Assert-RiskPolicy {
    param($p)
    Assert-RiskKeys $p @('schemaVersion','mode','domain','severityWeights','expectedModules')
    if(($p.schemaVersion -isnot [long] -and $p.schemaVersion -isnot [int]) -or $p.schemaVersion -ne 1 -or $p.mode -cne 'Fixture' -or $p.domain -cne 'corp.example.com'){throw 'Fixture-only policy required.'}
    Assert-RiskKeys $p.severityWeights $script:levels
    $previous=101
    foreach($level in $script:levels){
        $w=$p.severityWeights[$level]
        if(($w -isnot [long] -and $w -isnot [int]) -or $w -lt 1 -or $w -ge $previous){throw 'Severity weights must be strictly descending integers in 1..100.'}
        $previous=$w
    }
    # Synthetic audit scope is fixed; policy paths are descriptive, never executed or followed.
    Assert-RiskKeys $p.expectedModules @($script:demoPaths.Keys)
    foreach($m in $script:demoPaths.Keys){
        if($p.expectedModules[$m] -cne "evidence/$($script:demoPaths[$m])/demo/evidence.json"){throw 'Unexpected demonstration path.'}
    }
}
function Get-RiskDemoPath {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Root)
    foreach($m in $script:demoPaths.Keys){Join-Path $Root "evidence/$($script:demoPaths[$m])/demo/evidence.json"}
}
function Get-RiskStats {
    param([object[]]$Rows,[System.Collections.IDictionary]$Weights)
    $pass=0;$fail=0;$unknown=0;$na=0;$points=0;$applicableWeight=0;$unknownWeight=0
    $failLevels=[ordered]@{Critical=0;High=0;Medium=0;Low=0}
    $unknownLevels=[ordered]@{Critical=0;High=0;Medium=0;Low=0}
    foreach($row in $Rows){
        if($row.status -cne 'NotApplicable'){$applicableWeight+=$Weights[$row.severity]}
        switch -CaseSensitive ($row.status){
            Pass {$pass++}
            Fail {$fail++;$points+=$Weights[$row.severity];$failLevels[$row.severity]++}
            Unknown {$unknown++;$unknownWeight+=$Weights[$row.severity];$unknownLevels[$row.severity]++}
            NotApplicable {$na++}
        }
    }
    $applicable=$pass+$fail+$unknown;$decided=$pass+$fail;$max=$Weights.Critical
    $coverage=if($applicable){[math]::Round(100.0*$decided/$applicable,2)}else{$null}
    $lower=if($applicable){[math]::Round(100.0*$points/($applicable*$max),2)}else{$null}
    $upper=if($applicable){[math]::Round(100.0*($points+$unknown*$max)/($applicable*$max),2)}else{$null}
    $maxPriority=if($fail){foreach($l in $script:levels){if($failLevels[$l]){[math]::Round(100.0*$Weights[$l]/$max,2);break}}}else{$null}
    [ordered]@{total=$Rows.Count;pass=$pass;fail=$fail;unknown=$unknown;notApplicable=$na;applicable=$applicable;decided=$decided;coverage=$coverage;
        passAmongDecided=if($decided){[math]::Round(100.0*$pass/$decided,2)}else{$null}
        confirmedPoints=$points;
        applicableWeight=$applicableWeight;
        unknownWeight=$unknownWeight;
        weightedConfirmedIndex=if($applicableWeight){
            [math]::Round(100.0*$points/$applicableWeight,
                2)
        }else{
            $null
        };
        weightedPotentialCeiling=if($applicableWeight){
            [math]::Round(100.0*($points+$unknownWeight)/$applicableWeight,
                2)
        }else{
            $null
        };
        observedLower=$lower;
        observedUpper=$upper;
        maxConfirmedPriority=$maxPriority;
        failBySeverity=$failLevels;
        unknownBySeverity=$unknownLevels
        }
}
function Read-RiskSource {
    param([string]$Path,$Policy)
    $sourceData=Read-RiskJson $Path
    $d=$sourceData.data
    Assert-RiskKeys $d @('schemaVersion','mode','domain','summary','findings')
    if(($d.schemaVersion -isnot [int] -and $d.schemaVersion -isnot [long]) -or $d.schemaVersion -ne 1 -or $d.mode -cne 'Fixture' -or $d.domain -cne $Policy.domain){throw 'Only matching synthetic evidence is accepted.'}
    if($d.findings -isnot [array] -or $d.findings.Count -lt 1 -or $d.findings.Count -gt 100000){throw 'Evidence requires 1..100000 findings; empty envelopes have no module identity.'}
    $module=$null
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $rows=@(foreach($f in $d.findings){
        Assert-RiskKeys $f $script:requiredFields -AllowExtra
        foreach($key in $script:requiredFields){
            $value=$f[$key]
            if($value -isnot [string] -or [string]::IsNullOrWhiteSpace($value) -or $value.Length -gt 16000 -or $value.Contains([char]0)){throw "Invalid finding field: $key"}
        }
        if($script:demoPaths.Keys -cnotcontains $f.module){throw 'Unrecognized audit module.'}
        if($null -eq $module){$module=$f.module}
        if($f.module -cne $module){throw 'Mixed modules in a single evidence file.'}
        if(-not $seen.Add($f.id)){throw 'Duplicate finding ID within module.'}
        if($script:states -cnotcontains $f.status -or $script:levels -cnotcontains $f.severity){throw 'Invalid finding status or severity.'}
        $row=[ordered]@{}
        foreach($key in $script:requiredFields){$row[$key]=$f[$key]}
        $row.sourceSha256=$sourceData.sha256
        $row.priorityScore=if($f.status -ceq 'Fail'){[math]::Round(100.0*$Policy.severityWeights[$f.severity]/$Policy.severityWeights.Critical,2)}else{$null}
        $row.evidencePriority=if($f.status -ceq 'Unknown'){[math]::Round(100.0*$Policy.severityWeights[$f.severity]/$Policy.severityWeights.Critical,2)}else{$null}
        [pscustomobject]$row
    })
    $stats=Get-RiskStats $rows $Policy.severityWeights
    Assert-RiskKeys $d.summary @('total','pass','fail','unknown','notApplicable','coverage','passAmongDecided')
    foreach($key in @('total','pass','fail','unknown','notApplicable')){
        if(($d.summary[$key] -isnot [int] -and $d.summary[$key] -isnot [long]) -or $d.summary[$key] -ne $stats[$key]){throw "Source summary mismatch: $key"}
    }
    foreach($key in @('coverage','passAmongDecided')){
        $x=$d.summary[$key];$y=$stats[$key]
        if(($null -eq $x) -ne ($null -eq $y)){throw "Source summary mismatch: $key"}
        if($null -ne $x -and (($x -isnot [double] -and $x -isnot [decimal] -and $x -isnot [int] -and $x -isnot [long]) -or [math]::Abs($x-$y) -gt 0.000001)){throw "Source summary mismatch: $key"}
    }
    $markerPath=Join-Path (Split-Path -Parent (Get-Item -LiteralPath $Path).FullName) 'audit.jsonl'
    $markerData=Read-RiskJson $markerPath 65536
    $marker=$markerData.data
    Assert-RiskKeys $marker @('event','utc','mode','count','status')
    $stamp=[DateTimeOffset]::MinValue
    if($marker.event -cne 'fixture_export_complete' -or $marker.mode -cne 'Fixture' -or $marker.status -cne 'success' -or
        ($marker.count -isnot [int] -and $marker.count -isnot [long]) -or $marker.count -ne $stats.total -or
        $marker.utc -isnot [string] -or -not [DateTimeOffset]::TryParse($marker.utc,[ref]$stamp)){throw 'Invalid or incomplete source export marker.'}
    [pscustomobject]@{module=$module;sha256=$sourceData.sha256;completionSha256=$markerData.sha256;stats=$stats;rows=$rows}
}
function Get-RiskAssessment {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][AllowEmptyCollection()][string[]]$EvidencePath)
    Assert-RiskPolicy $Policy
    if($EvidencePath.Count -lt 1 -or $EvidencePath.Count -gt $script:demoPaths.Count){throw 'Provide one to 21 evidence files.'}
    $sources=[ordered]@{}
    $all=[System.Collections.Generic.List[object]]::new()
    foreach($path in $EvidencePath){
        $source=Read-RiskSource $path $Policy
        if($sources.Contains($source.module)){throw 'Duplicate module/source; repeated snapshots must not inflate scores.'}
        $sources[$source.module]=$source
        foreach($r in $source.rows){$all.Add($r)}
        if($all.Count -gt 250000){throw 'Total finding limit exceeded.'}
    }
    $moduleStats=@(foreach($m in $script:demoPaths.Keys){
        if($sources.Contains($m)){
            [pscustomobject]([ordered]@{module=$m;availability='Present';sourceSha256=$sources[$m].sha256;completionSha256=$sources[$m].completionSha256}+ $sources[$m].stats)
        }else{
            $nullStats=[ordered]@{}
            foreach($k in (Get-RiskStats @() $Policy.severityWeights).Keys){$nullStats[$k]=$null}
            [pscustomobject]([ordered]@{module=$m;availability='Missing';sourceSha256=$null;completionSha256=$null}+$nullStats)
        }
    })
    $summary=Get-RiskStats $all.ToArray() $Policy.severityWeights
    $summary.expectedModules=$script:demoPaths.Count
    $summary.presentModules=$sources.Count
    $summary.missingModules=@($moduleStats | Where-Object availability -eq 'Missing' | ForEach-Object module)
    $summary.sourceCoverage=[math]::Round(100.0*$sources.Count/$script:demoPaths.Count,2)
    $summary.scope=if($sources.Count -eq $script:demoPaths.Count){'AllExpectedSourcesPresent'}else{'PartialSources'}
    $ranked=@($all | Where-Object status -eq 'Fail' | Sort-Object @{Expression='priorityScore';Descending=$true},module,id -Culture en-US)
    $pending=@($all | Where-Object status -eq 'Unknown' | Sort-Object @{Expression='evidencePriority';Descending=$true},module,id -Culture en-US)
    [pscustomobject]@{schemaVersion=1;mode='Fixture';domain=$Policy.domain;method='SeverityPriority-v1';severityWeights=$Policy.severityWeights;
        summary=$summary;modules=$moduleStats;confirmedRisks=$ranked;evidenceGaps=$pending;findings=@($all | Sort-Object module,id -Culture en-US)}
}
function Protect-RiskCsv {
    param($Value)
    if($null -eq $Value){return ''}
    $s=[string]$Value
    if($s -match '^[\s\p{Cf}]*[=+@-]' -or $s -match '^[\t\r\n]'){return "'"+$s}
    $s
}
function Export-RiskCsv {
    param([object[]]$Rows,[string[]]$Columns,[string]$Path)
    if(-not $Rows.Count){('"' + ($Columns -join '","') + '"') | Set-Content -LiteralPath $Path -Encoding utf8;return}
    $Rows | ForEach-Object {
        $r=[ordered]@{}
        foreach($key in $Columns){$r[$key]=Protect-RiskCsv $_.$key}
        [pscustomobject]$r
    } | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding utf8
}
function New-RiskHtml {
    param($Assessment,[string]$Language)
    $pt=$Language -eq 'pt-BR';$s=$Assessment.summary
    $labels=if($pt){
        @('Priorização de riscos AD',
            'Dados fictícios. Índice de exposição observada, não probabilidade, risco residual ou conformidade. Fontes ausentes e achados indeterminados não são aprovações.',
            'Fontes presentes',
            'Cobertura decisória',
            'Falhas confirmadas',
            'Evidências pendentes',
            'Faixa de exposição observada',
            'Módulos',
            'Riscos confirmados',
            'Lacunas de evidência',
            'Módulo',
            'Disponibilidade',
            'Falhas',
            'Indeterminados',
            'Cobertura',
            'Faixa',
            'ID',
            'Objeto',
            'Criticidade',
            'Prioridade',
            'Evidência',
            'Recomendação',
            'Presente',
            'Ausente',
            'Crítica',
            'Alta',
            'Média',
            'Baixa')
    }else{
        @('AD risk prioritization',
            'Synthetic data. Observed exposure index, not probability, residual risk or compliance. Missing sources and unknown findings are not passes.',
            'Sources present',
            'Decision coverage',
            'Confirmed failures',
            'Evidence gaps',
            'Observed exposure range',
            'Modules',
            'Confirmed risks',
            'Evidence gaps',
            'Module',
            'Availability',
            'Failures',
            'Unknown',
            'Coverage',
            'Range',
            'ID',
            'Subject',
            'Severity',
            'Priority',
            'Evidence',
            'Recommendation',
            'Present',
            'Missing',
            'Critical',
            'High',
            'Medium',
            'Low')
    }
    $enc={param($x) if($null -eq $x){'N/A'}else{[System.Net.WebUtility]::HtmlEncode([string]$x)}}
    $pct={param($x) if($null -eq $x){'N/A'}else{"$x%"}}
    $range={param($x,$y) if($null -eq $x -or $null -eq $y){'N/A'}else{"$x% – $y%"}}
    $cards=@("$($s.presentModules)/$($s.expectedModules)",(& $pct $s.coverage),$s.fail,$s.unknown,(& $range $s.observedLower $s.observedUpper))
    $metrics=for($i=0;$i -lt $cards.Count;$i++){"<div class='metric'><span>$(& $enc $labels[$i+2])</span><strong>$(& $enc $cards[$i])</strong></div>"}
    $moduleRows=foreach($m in $Assessment.modules){
        $availability=if($m.availability -eq 'Present'){$labels[22]}else{$labels[23]}
        "<tr><td>$(& $enc $m.module)</td><td>$(& $enc $availability)</td><td>$(& $enc $m.fail)</td><td>$(& $enc $m.unknown)</td><td>$(& $enc (& $pct $m.coverage))</td><td>$(& $enc (& $range $m.observedLower $m.observedUpper))</td></tr>"
    }
    $rowBuilder={param($Rows,$Unknown)
        foreach($f in $Rows){
            $sev=$labels[24+[array]::IndexOf($script:levels,$f.severity)]
            $detail=if($pt){$f.detailPt}else{$f.detailEn}
            $rec=if($pt){$f.recommendationPt}else{$f.recommendationEn}
            $priority=if($Unknown){$f.evidencePriority}else{$f.priorityScore}
            "<tr><td>$(& $enc $f.module)</td><td>$(& $enc $f.id)</td><td>$(& $enc $f.subject)</td><td><span class='tag $(& $enc $f.severity)'>$(& $enc $sev)</span></td><td>$(& $enc $priority)</td><td>$(& $enc $detail)</td><td>$(& $enc $rec)</td></tr>"
        }
    }
    $tableHead=($labels[10,16,17,18,19,20,21] | ForEach-Object {"<th scope='col'>$(& $enc $_)</th>"}) -join ''
    $moduleHead=($labels[10..15] | ForEach-Object {"<th scope='col'>$(& $enc $_)</th>"}) -join ''
    $failRows=(& $rowBuilder $Assessment.confirmedRisks $false) -join ''
    $gapRows=(& $rowBuilder $Assessment.evidenceGaps $true) -join ''
    $other=if($pt){'English'}else{'Português'}
    $otherLang=if($pt){'en'}else{'pt-BR'}
    $scope=if($s.scope -eq 'PartialSources'){
        if($pt){
            'Escopo parcial: a faixa se limita às fontes fornecidas.'
        }else{
            'Partial scope: the range applies only to supplied sources.'
        }
    }else{
        if($pt){
            'Todas as fontes esperadas foram fornecidas; cobertura real não comprovada.'
        }else{
            'All expected sources supplied; real coverage is unverified.'
        }
    }
    $weightedLabel=if($pt){'Índice ponderado de referência (rascunho anterior)'}else{'Reference weighted index (previous draft)'}
    $weightedDisplay=& $range $s.weightedConfirmedIndex $s.weightedPotentialCeiling
    @"
<!doctype html><html lang="$Language"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$($labels[0])</title><style>
*{box-sizing:border-box}body{margin:0;font:15px system-ui,sans-serif;background:#edf3f8;color:#162638}main{max-width:1440px;margin:auto;padding:24px}header{background:#142d4d;color:white;border-radius:18px;padding:26px}header a{color:#a5e1f4}header p{max-width:90ch;color:#d8e8f6}h1{font-size:clamp(24px,4vw,34px);margin:12px 0}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:12px;margin:20px 0}.metric{background:white;border:1px solid #ceddeb;border-radius:12px;padding:16px}.metric strong{display:block;font-size:24px;margin-top:6px}details{border:1px solid #d4e1eb;border-radius:12px;background:white;margin:14px 0;padding:15px}summary{font-size:19px;font-weight:700;cursor:pointer}.scroll{overflow:auto;margin-top:12px}table{width:100%;border-collapse:collapse;min-width:720px}th,td{padding:10px;text-align:left;vertical-align:top;border-bottom:1px solid #e3eaf1;overflow-wrap:anywhere}th{background:#dce8f4}.tag{display:inline-block;padding:4px 8px;border-radius:8px;font-weight:700}.Critical{background:#7f1d1d;color:white}.High{background:#fee2e2;color:#991b1b}.Medium{background:#fef3c7;color:#92400e}.Low{background:#dbeafe;color:#1e40af}a{color:#175d85}footer{padding:12px 0}
</style></head><body><main><header><a href="risk.$otherLang.html">$other</a><h1>$($labels[0])</h1><p>$($labels[1])</p><p>$scope</p><p>$weightedLabel : $weightedDisplay</p></header><div class="metrics">$($metrics -join '')</div><details open><summary>$($labels[7])</summary><div class="scroll"><table><thead><tr>$moduleHead</tr></thead><tbody>$($moduleRows -join '')</tbody></table></div></details><details open><summary>$($labels[8]) ($($s.fail))</summary><div class="scroll"><table><thead><tr>$tableHead</tr></thead><tbody>$failRows</tbody></table></div></details><details><summary>$($labels[9]) ($($s.unknown))</summary><div class="scroll"><table><thead><tr>$tableHead</tr></thead><tbody>$gapRows</tbody></table></div></details><footer>AD-IGT 0.23.0 | <a href="risk.json">JSON</a> | <a href="confirmed-risks.csv">CSV</a> | <a href="evidence-gaps.csv">CSV ($($labels[9]))</a></footer></main></body></html>
"@
}
function Export-RiskAssessment {
    [CmdletBinding()]param([Parameter(Mandatory)]$Assessment,[Parameter(Mandatory)][string]$OutputDirectory)
    $full=[System.IO.Path]::GetFullPath($OutputDirectory)
    if($full.StartsWith('\\') -or $full.StartsWith('//') -or (Test-Path -LiteralPath $full) -or -not (Test-Path -LiteralPath ([System.IO.Path]::GetDirectoryName($full)) -PathType Container)){throw 'New local output directory with existing parent required.'}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    $columns=@('module','id','subject','status','severity','priorityScore','evidencePriority','detailEn','detailPt','recommendationEn','recommendationPt','sourceSha256')
    Export-RiskCsv $Assessment.confirmedRisks $columns (Join-Path $full 'confirmed-risks.csv')
    Export-RiskCsv $Assessment.evidenceGaps $columns (Join-Path $full 'evidence-gaps.csv')
    $modColumns=@('module','availability','sourceSha256','completionSha256','total','pass','fail','unknown','notApplicable','coverage','observedLower','observedUpper','weightedConfirmedIndex','weightedPotentialCeiling','maxConfirmedPriority')
    Export-RiskCsv $Assessment.modules $modColumns (Join-Path $full 'modules.csv')
    $Assessment | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath (Join-Path $full 'risk.json') -Encoding utf8
    foreach($lang in @('en','pt-BR')){New-RiskHtml $Assessment $lang | Set-Content -LiteralPath (Join-Path $full "risk.$lang.html") -Encoding utf8}
    [ordered]@{event='risk_export_complete';utc=[DateTime]::UtcNow.ToString('o');mode='Fixture';sources=$Assessment.summary.presentModules;count=$Assessment.summary.total;status='success'} | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $full 'audit.jsonl') -Encoding utf8
}
Export-ModuleMember -Function Read-RiskPolicy,Get-RiskDemoPath,Get-RiskAssessment,Export-RiskAssessment
