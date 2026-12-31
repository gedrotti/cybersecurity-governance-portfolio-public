Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.RemediationPlan.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ADIGT.ComplianceMapping.psm1') -Force
$script:levels=@('Critical','High','Medium','Low')
function Get-ERPercent {
    param([long]$Numerator,[long]$Denominator)
    if($Denominator -gt 0){[math]::Round(100.0*$Numerator/$Denominator,2)}
}
function Get-ADExecutiveSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MappingPath,
        [Parameter(Mandatory)][string]$RiskPolicyPath,
        [Parameter(Mandatory)][string]$PlanDate,
        [string[]]$EvidencePath
    )
    $p=@{MappingPath=$MappingPath;RiskPolicyPath=$RiskPolicyPath}
    if($PSBoundParameters.ContainsKey('EvidencePath')){$p.EvidencePath=$EvidencePath}
    # Recompute from the validated synthetic originals; never ingest editable exports.
    $plan=Get-ADRemediationProposal @p -PlanDate $PlanDate
    $map=Get-ADComplianceAssessment @p
    if($plan.mappingSha256 -cne $map.mappingSha256 -or $plan.mappingRevision -cne $map.mappingRevision -or
       ($plan.moduleEvidence|ConvertTo-Json -Depth 16 -Compress) -cne ($map.moduleEvidence|ConvertTo-Json -Depth 16 -Compress)){
        throw 'Source or mapping changed between assessments; retry from a stable snapshot.'
    }
    $s=$plan.summary
    if($plan.mode -cne 'Fixture' -or $map.mode -cne 'Fixture' -or $plan.domain -cne 'corp.example.com' -or
        $map.summary.uniqueFindings -ne $s.totalObservations -or $map.summary.associations -ne 3*$s.totalObservations -or
        $s.proposals -ne ($s.fail+$s.unknown+$s.missingModules.Count)){
        throw 'Executive report reconciliation failed.'
    }
    $present=@($plan.moduleEvidence|Where-Object availability -ceq 'Present')
    $app=$s.pass+$s.fail+$s.unknown;$decided=$s.pass+$s.fail
    $severity=@(foreach($level in $script:levels){
        $f=0;$u=0
        foreach($m in $present){$f+=$m.failBySeverity[$level];$u+=$m.unknownBySeverity[$level]}
        [pscustomobject][ordered]@{severity=$level;confirmed=$f;unknown=$u}
    })
    if(($severity.confirmed|Measure-Object -Sum).Sum -ne $s.fail -or ($severity.unknown|Measure-Object -Sum).Sum -ne $s.unknown){throw 'Severity reconciliation failed.'}
    $deadline=@(foreach($kind in @('Remediate','Investigate','CollectSource')){
        $subset=@($plan.tasks|Where-Object kind -ceq $kind)
        foreach($days in @($subset|ForEach-Object targetDays|Sort-Object -Unique)){
            $group=@($subset|Where-Object targetDays -eq $days)
            [pscustomobject][ordered]@{queue=$kind;targetDays=$days;dueDate=$group[0].suggestedDueDate;count=$group.Count}
        }
    })
    $targetTotal=0;foreach($row in $deadline){$targetTotal+=$row.count}
    if($targetTotal -ne $s.proposals){throw 'Target reconciliation failed.'}
    $modules=@(foreach($m in $plan.moduleEvidence){
        $has=$m.availability -ceq 'Present'
        [pscustomobject][ordered]@{module=$m.module;availability=$m.availability;total=$m.total;pass=$m.pass;fail=$m.fail;unknown=$m.unknown;notApplicable=$m.notApplicable;
            decisionCoverage=$m.coverage;criticalConfirmed=if($has){$m.failBySeverity.Critical}else{$null};highConfirmed=if($has){$m.failBySeverity.High}else{$null};
            criticalUnknown=if($has){$m.unknownBySeverity.Critical}else{$null};remediate=if($has){$m.fail}else{0};investigate=if($has){$m.unknown}else{0};
            collectSource=if($has){0}else{1};sourceSha256=$m.sourceSha256;completionSha256=$m.completionSha256}
    })
    $modules=@($modules|Sort-Object @{Expression={if($_.availability -ceq 'Present'){0}else{1}}},@{Expression='criticalConfirmed';Descending=$true},@{Expression='highConfirmed';Descending=$true},@{Expression='fail';Descending=$true},module -Culture en-US)
    $frameworks=@($map.frameworkSummary|ForEach-Object {
        [pscustomobject][ordered]@{framework=$_.framework;version=$_.version;candidateControls=$_.candidateControls;potentialGap=$_.potentialGap;evidenceGap=$_.evidenceGap;missingSources=$_.missingSources;positiveOnly=$_.positiveOnly;noApplicable=$_.noApplicable;associationCount=$_.associationCount}
    })
    [pscustomobject][ordered]@{
        schemaVersion=1;method='ExecutiveSnapshot-v1';mode='Fixture';domain=$plan.domain;planDate=$plan.planDate;mappingRevision=$plan.mappingRevision;mappingSha256=$plan.mappingSha256
        summary=[ordered]@{expectedModules=$s.expectedModules;presentModules=$s.presentModules;missingModules=$s.missingModules;scope=$s.scope;sourceCoverage=(Get-ERPercent $s.presentModules $s.expectedModules);
            total=$s.totalObservations;pass=$s.pass;fail=$s.fail;unknown=$s.unknown;notApplicable=$s.notApplicable;applicable=$app;decided=$decided;
            decisionCoverage=(Get-ERPercent $decided $app);passAmongDecided=(Get-ERPercent $s.pass $decided);criticalConfirmed=$severity[0].confirmed;criticalUnknown=$severity[0].unknown;
            proposals=$s.proposals;remediate=$s.remediate;investigate=$s.investigate;collectSource=$s.collectSource;candidateControls=$map.summary.candidateControls;contextualAssociations=$map.summary.associations;
            approval='PendingHumanApproval';execution='NotPerformed';complianceConclusion='NotAssessed';trend='NotAssessed'}
        severity=$severity;modules=$modules;frameworks=$frameworks;proposedTargets=$deadline
    }
}
function Protect-ERCsv {
    param($Value)
    if($null -eq $Value){return ''}
    $s=[string]$Value
    if($s -match '^[\s\p{Cf}]*[=+@-]' -or $s -match '^[\t\r\n]'){return "'"+$s}
    $s
}
function New-ERHtml {
    param($Report,[string]$Lang)
    $pt=$Lang -eq 'pt-BR';$s=$Report.summary
    $e={param($v)if($null -eq $v){'N/A'}else{[Net.WebUtility]::HtmlEncode([string]$v)}}
    $pct={param($v)if($null -eq $v){'N/A'}else{(& $e $v)+'%'}}
    $other=if($pt){'en'}else{'pt-BR'}
    $l=if($pt){
        @{
            title='Relatório executivo de governança de identidades';
            other='English';
            date='Data-base';
            scope='Fontes disponíveis';
            coverage='Cobertura de evidências';
            observations='Observações';
            risk='Desvios confirmados';
            unknown='Lacunas de evidência';
            critical='Desvios críticos';
            proposals='Propostas pendentes';
            pass='Aprovadas nas verificações';
            na='Não aplicáveis';
            decided='Decididas / aplicáveis';
            passRate='Aprovação entre decididas';
            severity='Criticidade';
            confirmed='Confirmados';
            missing='Fontes ausentes';
            module='Módulo';
            moduleTitle='Visão por módulo';
            available='Disponível';
            absent='Ausente';
            total='Total';
            high='Alta';
            crit='Crítica';
            framework='Framework';
            version='Versão';
            candidate='Controles candidatos';
            potential='Lacunas potenciais';
            gap='Lacunas de evidência';
            positive='Somente positivas';
            noApplicable='Sem observações aplicáveis';
            links='Associações contextuais';
            target='Prazo sugerido (dias)';
            due='Data sugerida';
            queue='Fila';
            count='Quantidade';
            targets='Prioridades e prazos propostos';
            frameworks='Referências temáticas';
            decision='Decisões solicitadas à gestão';
            dec1='Priorizar a revisão humana dos desvios confirmados por criticidade; avaliar impacto antes de qualquer mudança.';
            dec2='Investigar lacunas de evidência; não tratá-las como falhas confirmadas.';
            dec3='Solicitar fontes ausentes; não inferir risco ou cobertura a partir delas.';
            dec4='Validar papéis responsáveis e prazos propostos antes de aprovar o plano.';
            dec0='Sem propostas neste recorte; revisar escopo e evidências antes de concluir.';
            note='Dados fictícios; nenhuma mudança executada. Não é avaliação de conformidade, tendência histórica ou garantia de risco. Prazos sugeridos em dias corridos, não SLAs aprovados.';
            mapping='Mapeamento contextual por módulo; associações não multiplicam observações. Um controle pode ter fontes ausentes e também lacunas potenciais.';
            empty='Nenhum item nesta visão.';
            scroll='Role horizontalmente para ver todas as colunas.';
            present='Fontes presentes';
            actions='Plano de tratamento';
            rem='Tratar desvios';
            inv='Investigar evidências';
            collect='Obter fontes';
            missingModules='Fontes não fornecidas';
            none='Nenhuma'
        }
    }else{
        @{
            title='Executive identity governance report';
            other='Português';
            date='As-of date';
            scope='Available sources';
            coverage='Evidence decision coverage';
            observations='Observations';
            risk='Confirmed deviations';
            unknown='Evidence gaps';
            critical='Critical deviations';
            proposals='Pending proposals';
            pass='Passed checks';
            na='Not applicable';
            decided='Decided / applicable';
            passRate='Pass among decided';
            severity='Severity';
            confirmed='Confirmed';
            missing='Missing sources';
            module='Module';
            moduleTitle='Module overview';
            available='Present';
            absent='Missing';
            total='Total';
            high='High';
            crit='Critical';
            framework='Framework';
            version='Version';
            candidate='Candidate controls';
            potential='Potential gaps';
            gap='Evidence gaps';
            positive='Positive only';
            noApplicable='No applicable observations';
            links='Contextual associations';
            target='Suggested target (days)';
            due='Suggested date';
            queue='Queue';
            count='Count';
            targets='Proposed priorities and targets';
            frameworks='Thematic references';
            decision='Management decisions requested';
            dec1='Prioritize human review of confirmed deviations by severity; assess impact before any change.';
            dec2='Investigate evidence gaps; do not treat them as confirmed failures.';
            dec3='Request missing sources; do not infer risk or coverage from them.';
            dec4='Validate responsible roles and proposed targets before approving the plan.';
            dec0='No proposals in this scope; review scope and evidence before drawing a conclusion.';
            note='Synthetic data; no change executed. Not a compliance assessment, historical trend or risk guarantee. Calendar-day targets are suggested, not approved SLAs.';
            mapping='Contextual module mapping; associations do not multiply observations. A control may have both missing sources and potential gaps.';
            empty='No items in this view.';
            scroll='Scroll horizontally to see all columns.';
            present='Present sources';
            actions='Treatment plan';
            rem='Treat deviations';
            inv='Investigate evidence';
            collect='Collect sources';
            missingModules='Sources not supplied';
            none='None'
        }
    }
    $sevNames=if($pt){@{Critical='Crítica';High='Alta';Medium='Média';Low='Baixa'}}else{@{Critical='Critical';High='High';Medium='Medium';Low='Low'}}
    $queueNames=@{Remediate=$l.rem;Investigate=$l.inv;CollectSource=$l.collect}
    $cards=@(@($l.scope,"$($s.presentModules)/$($s.expectedModules)"),@($l.coverage,(& $pct $s.decisionCoverage)),@($l.observations,$s.total),@($l.risk,$s.fail),@($l.unknown,$s.unknown),@($l.critical,$s.criticalConfirmed),@($l.proposals,$s.proposals))
    $cardHtml=($cards|ForEach-Object {"<div class='metric'><span>$(& $e $_[0])</span><strong>$(& $e $_[1])</strong></div>"}) -join ''
    $sevRows=($Report.severity|ForEach-Object {"<tr><th scope='row'>$(& $e $sevNames[$_.severity])</th><td>$($_.confirmed)</td><td>$($_.unknown)</td></tr>"}) -join ''
    $makeRow={param($v) '<tr>'+ (($v|ForEach-Object {"<td>$(& $e $_)</td>"}) -join '')+'</tr>'}
    $moduleRows=($Report.modules|ForEach-Object {& $makeRow @($_.module,$(if($_.availability -eq 'Present'){$l.available}else{$l.absent}),$_.total,$_.pass,$_.fail,$_.unknown,$_.notApplicable,$_.criticalConfirmed,$_.highConfirmed,(& $pct $_.decisionCoverage))}) -join ''
    $fwRows=($Report.frameworks|ForEach-Object {& $makeRow @($_.framework,$_.version,$_.candidateControls,$_.potentialGap,$_.evidenceGap,$_.missingSources,$_.positiveOnly,$_.noApplicable,$_.associationCount)}) -join ''
    $targetRows=($Report.proposedTargets|ForEach-Object {& $makeRow @($queueNames[$_.queue],$_.targetDays,$_.dueDate,$_.count)}) -join ''
    if(-not $targetRows){$targetRows="<tr><td colspan='4'>$(& $e $l.empty)</td></tr>"}
    $head={param($values) '<tr>'+ (($values|ForEach-Object {"<th scope='col'>$(& $e $_)</th>"}) -join '')+'</tr>'}
    $moduleHead=& $head @($l.module,$l.scope,$l.total,$l.pass,$l.confirmed,$l.gap,$l.na,$l.crit,$l.high,$l.coverage)
    $fwHead=& $head @($l.framework,$l.version,$l.candidate,$l.potential,$l.gap,$l.missing,$l.positive,$l.noApplicable,$l.links)
    $targetHead=& $head @($l.queue,$l.target,$l.due,$l.count)
    $missingText=if($s.missingModules.Count){$s.missingModules -join ', '}else{$l.none}
    $decisionList=@();if($s.fail){$decisionList+=$l.dec1};if($s.unknown){$decisionList+=$l.dec2};if($s.collectSource){$decisionList+=$l.dec3};if($s.proposals){$decisionList+=$l.dec4}else{$decisionList+=$l.dec0}
    $decisions=($decisionList|ForEach-Object {"<li>$(& $e $_)</li>"}) -join ''
    @"
<!doctype html><html lang="$Lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$(& $e $l.title)</title><style>
*{box-sizing:border-box}body{margin:0;background:#edf2f7;color:#142338;font:15px system-ui,sans-serif;line-height:1.5}main{max-width:1250px;margin:auto;padding:24px}header{background:#142f50;color:white;border-radius:16px;padding:28px}header a{color:#b6e3ff}h1{font-size:clamp(24px,4vw,34px);line-height:1.2;margin:12px 0}h2{font-size:20px;margin:0 0 12px}header p{max-width:95ch;color:#dbe8f2}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:20px 0}.metric,section{background:white;border:1px solid #d5e0ed;border-radius:12px;padding:18px;min-width:0}.metric{display:flex;flex-direction:column}.metric strong{font-size:27px;display:block;margin-top:auto}.metric span{display:block;min-height:2.8em;color:#41566e}section{margin:14px 0}.two{display:grid;grid-template-columns:1fr 1fr;gap:14px}.two section{margin:0}.scroll{overflow:auto;max-width:100%;max-height:65vh;border:1px solid #e0e8f1;border-radius:7px}.scroll:focus-visible{outline:3px solid #175d85}.hint{font-size:13px;color:#41566e}table{width:100%;border-collapse:separate;border-spacing:0}th,td{text-align:left;vertical-align:top;padding:11px;border-bottom:1px solid #e0e8f1;overflow-wrap:normal}thead th{background:#dce8f4;position:sticky;top:0;z-index:1}.wide{min-width:1195px;table-layout:fixed}.wide th:nth-child(1){width:220px}.wide th:nth-child(2){width:125px}.wide th:nth-child(3){width:70px}.wide th:nth-child(4){width:100px}.wide th:nth-child(5){width:110px}.wide th:nth-child(6){width:115px}.wide th:nth-child(7){width:110px}.wide th:nth-child(8){width:85px}.wide th:nth-child(9){width:80px}.wide th:nth-child(10){width:180px}.wide td:first-child{overflow-wrap:anywhere}.framework{min-width:1365px;table-layout:fixed}.framework th:nth-child(1){width:125px}.framework th:nth-child(2){width:210px}.framework th:nth-child(3){width:140px}.framework th:nth-child(4){width:150px}.framework th:nth-child(5){width:140px}.framework th:nth-child(6){width:140px}.framework th:nth-child(7){width:130px}.framework th:nth-child(8){width:170px}.framework th:nth-child(9){width:160px}.target{min-width:520px}.sev{min-width:310px}a{color:#175d85}footer{padding:12px 0}ul{padding-left:24px}li{margin:6px 0}@media(max-width:760px){main{padding:12px}header{padding:18px}.two{grid-template-columns:1fr}.metrics{grid-template-columns:repeat(auto-fit,minmax(135px,1fr))}}
</style></head><body><main><header><a href="executive.$other.html">$(& $e $l.other)</a><h1>$(& $e $l.title)</h1><p>$(& $e $l.note)</p><p>$(& $e $l.date): $(& $e $Report.planDate) · Fixture</p></header><div class="metrics">$cardHtml</div>
<section><h2>$(& $e $l.decision)</h2><ul>$decisions</ul><p>$(& $e $l.missingModules): $(& $e $missingText)</p></section>
<div class="two"><section><h2>$(& $e $l.severity)</h2><div class="scroll" tabindex="0" role="region" aria-label="$(& $e $l.severity)"><table class="sev"><thead>$(& $head @($l.severity,$l.confirmed,$l.unknown))</thead><tbody>$sevRows</tbody></table></div><p>$(& $e $l.pass): $($s.pass) · $(& $e $l.na): $($s.notApplicable)</p><p>$(& $e $l.decided): $($s.decided)/$($s.applicable) · $(& $e $l.passRate): $(& $pct $s.passAmongDecided)</p></section>
<section><h2>$(& $e $l.targets)</h2><p>$(& $e $l.rem): $($s.remediate) · $(& $e $l.inv): $($s.investigate) · $(& $e $l.collect): $($s.collectSource)</p><div class="scroll" tabindex="0" role="region" aria-label="$(& $e $l.targets)"><table class="target"><thead>$targetHead</thead><tbody>$targetRows</tbody></table></div></section></div>
<section><h2>$(& $e $l.moduleTitle)</h2><p class="hint">$(& $e $l.scroll)</p><div class="scroll" tabindex="0" role="region" aria-label="$(& $e $l.moduleTitle)"><table class="wide"><thead>$moduleHead</thead><tbody>$moduleRows</tbody></table></div></section>
<section><h2>$(& $e $l.frameworks)</h2><p>$(& $e $l.mapping)</p><p>$(& $e $l.candidate): $($s.candidateControls) · $(& $e $l.links): $($s.contextualAssociations)</p><p class="hint">$(& $e $l.scroll)</p><div class="scroll" tabindex="0" role="region" aria-label="$(& $e $l.frameworks)"><table class="framework"><thead>$fwHead</thead><tbody>$fwRows</tbody></table></div></section>
<footer>AD-IGT · ExecutiveSnapshot-v1 · <a href="executive.json">JSON</a> | <a href="modules.csv">CSV</a></footer></main></body></html>
"@
}
function Export-ADExecutiveSummary {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Report,[Parameter(Mandatory)][string]$OutputDirectory)
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    $columns=@('module','availability','total','pass','fail','unknown','notApplicable','decisionCoverage','criticalConfirmed','highConfirmed','criticalUnknown','remediate','investigate','collectSource','sourceSha256','completionSha256')
    $csv=@($Report.modules|ForEach-Object {$r=[ordered]@{};foreach($k in $columns){$r[$k]=Protect-ERCsv $_.$k};[pscustomobject]$r}|ConvertTo-Csv -NoTypeInformation)
    $outputs=[ordered]@{'executive.json'=($Report|ConvertTo-Json -Depth 16);'modules.csv'=($csv -join [Environment]::NewLine);'executive.en.html'=(New-ERHtml $Report 'en');'executive.pt-BR.html'=(New-ERHtml $Report 'pt-BR')}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    foreach($name in $outputs.Keys){
        $stream=[IO.File]::Open((Join-Path $full $name),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($outputs[$name]+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
    }
    $marker=[ordered]@{event='executive_report_export_complete';utc=[DateTime]::UtcNow.ToString('o');mode='Fixture';count=$Report.summary.total;proposals=$Report.summary.proposals;status='success';execution='NotPerformed'}
    $stream=[IO.File]::Open((Join-Path $full 'audit.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($marker|ConvertTo-Json -Compress)+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
}
Export-ModuleMember -Function Get-ADExecutiveSummary,Export-ADExecutiveSummary
