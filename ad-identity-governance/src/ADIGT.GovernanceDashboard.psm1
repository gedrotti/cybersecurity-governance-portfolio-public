Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.ExecutiveReport.psm1') -Force

function Get-ADGovernanceDashboardData {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MappingPath,
        [Parameter(Mandatory)][string]$RiskPolicyPath,
        [Parameter(Mandatory)][string]$PlanDate,
        [string[]]$EvidencePath
    )
    $p=@{MappingPath=$MappingPath;RiskPolicyPath=$RiskPolicyPath;PlanDate=$PlanDate}
    if($PSBoundParameters.ContainsKey('EvidencePath')){$p.EvidencePath=$EvidencePath}
    # No exported snapshot is trusted as input: use the accepted executive reader.
    $r=Get-ADExecutiveSummary @p
    if($r.mode -cne 'Fixture' -or $r.domain -cne 'corp.example.com' -or $r.method -cne 'ExecutiveSnapshot-v1'){throw 'Unexpected executive snapshot.'}
    $s=$r.summary
    if($r.modules.Count -ne $s.expectedModules -or
       @($r.modules|Where-Object availability -ceq 'Present').Count -ne $s.presentModules -or
       ($s.pass+$s.fail+$s.unknown+$s.notApplicable) -ne $s.total -or
       ($s.remediate+$s.investigate+$s.collectSource) -ne $s.proposals -or
       $s.contextualAssociations -ne 3*$s.total){throw 'Dashboard reconciliation failed.'}
    [pscustomobject][ordered]@{
        schemaVersion=1;method='GovernanceDashboard-v1';executiveMethod=$r.method;mode=$r.mode;domain=$r.domain;planDate=$r.planDate
        mappingRevision=$r.mappingRevision;mappingSha256=$r.mappingSha256
        summary=$r.summary;severity=$r.severity;modules=$r.modules;frameworks=$r.frameworks;proposedTargets=$r.proposedTargets
    }
}
function Format-GDText {
    param($Value)
    if($null -eq $Value){return 'N/A'}
    [Net.WebUtility]::HtmlEncode([string]$Value)
}
function Format-GDPercent {
    param($Value,[string]$Lang)
    if($null -eq $Value){return 'N/A'}
    ([double]$Value).ToString('0.##',[Globalization.CultureInfo]::GetCultureInfo($Lang))+'%'
}
function New-GDBar {
    param([string]$Label,[long]$Count,[long]$Scale,[ValidateSet('pass','fail','unknown','na','source')][string]$Color)
    if($Count -lt 0 -or $Scale -lt 0 -or $Count -gt $Scale){throw 'Invalid chart scale.'}
    $width=if($Scale -gt 0){(100.0*$Count/$Scale).ToString('0.######',[Globalization.CultureInfo]::InvariantCulture)}else{'0'}
    "<div class='bar-row'><span class='bar-label'>$(Format-GDText $Label)</span><div class='track' aria-hidden='true'><div class='fill $Color' style='width:$width%'></div></div><strong>$Count</strong></div>"
}
function Protect-GDCsv {
    param($Value)
    if($null -eq $Value){return ''}
    $s=[string]$Value
    if($s -match '^[\s\p{Cf}]*[=+@-]' -or $s -match '^[\t\r\n]'){return "'"+$s}
    $s
}
function New-GDHtml {
    param($Dashboard,[string]$Lang)
    $pt=$Lang -ceq 'pt-BR';$s=$Dashboard.summary
    $other=if($pt){'en'}else{'pt-BR'}
    $l=if($pt){
        @{
            title='Painel de governança de identidades';
            other='English';
            date='Data-base';
            note='Dados fictícios. Nenhuma mudança executada. Não é avaliação de conformidade nem tendência histórica.';
            scope='Cobertura de fontes';
            decision='Cobertura de decisão';
            passRate='Aprovação entre decididas';
            proposals='Propostas pendentes';
            total='Observações';
            risk='Desvios confirmados';
            gaps='Lacunas de evidência';
            critical='Críticos confirmados';
            status='Resultado das observações';
            severity='Criticidade por estado';
            queue='Fila de propostas';
            confirmed='Confirmados';
            unknown='Indeterminados';
            pass='Aprovadas';
            fail='Desvios';
            na='Não aplicáveis';
            criticalLabel='Crítica';
            high='Alta';
            medium='Média';
            low='Baixa';
            rem='Tratar desvios';
            inv='Investigar evidências';
            collect='Obter fontes';
            scale='Comprimento das barras: escala comum dentro de cada gráfico. Valores absolutos ao lado.';
            missing='Fontes ausentes';
            modules='Módulos de auditoria';
            available='Disponível';
            absent='Ausente';
            all='Todos';
            presentFilter='Disponíveis';
            missingFilter='Ausentes';
            filter='Filtrar módulos';
            filterHint='O filtro altera somente a tabela de módulos; os indicadores acima mantêm o escopo completo do relatório.';
            emptyMissing='Nenhuma fonte ausente neste recorte.';
            emptyPresent='Nenhuma fonte disponível neste recorte.';
            module='Módulo';
            availability='Fonte';
            coverage='Decisão';
            criticalShort='Críticos';
            frameworks='Referências temáticas';
            framework='Framework';
            version='Versão';
            candidate='Controles candidatos';
            potential='Lacunas potenciais';
            evidence='Lacunas de evidência';
            missingControls='Com fontes ausentes';
            links='Associações contextuais';
            mappingNote='Associações temáticas não são achados adicionais. Fontes ausentes podem coexistir com lacunas potenciais ou de evidência. Não há índice de conformidade.';
            targetTitle='Prazos propostos';
            target='Dias corridos';
            due='Data sugerida';
            count='Quantidade';
            targetNote='Prazos e ações propostos, sujeitos à decisão humana. Nenhum SLA aprovado.';
            noTargets='Nenhuma proposta neste recorte.';
            scroll='Role horizontalmente para consultar todas as colunas.';
            scopeNote='O denominador das taxas de decisão e aprovação considera somente as fontes disponíveis.';
            partial='Escopo parcial: as fontes ausentes não têm risco nem cobertura inferidos.';
            full='Todas as fontes esperadas estão disponíveis neste recorte.';
            json='Dados agregados JSON';
            csv='Módulos CSV'
        }
    }else{
        @{
            title='Identity governance dashboard';
            other='Português';
            date='As-of date';
            note='Synthetic data. No change executed. Not a compliance assessment or historical trend.';
            scope='Source coverage';
            decision='Decision coverage';
            passRate='Pass among decided';
            proposals='Pending proposals';
            total='Observations';
            risk='Confirmed deviations';
            gaps='Evidence gaps';
            critical='Critical confirmed';
            status='Observation outcomes';
            severity='Severity by status';
            queue='Proposal queues';
            confirmed='Confirmed';
            unknown='Unknown';
            pass='Passed';
            fail='Deviations';
            na='Not applicable';
            criticalLabel='Critical';
            high='High';
            medium='Medium';
            low='Low';
            rem='Treat deviations';
            inv='Investigate evidence';
            collect='Collect sources';
            scale='Bar lengths share a scale within each chart. Absolute values are shown alongside.';
            missing='Missing sources';
            modules='Audit modules';
            available='Present';
            absent='Missing';
            all='All';
            presentFilter='Present';
            missingFilter='Missing';
            filter='Filter modules';
            filterHint='This filter changes only the module table; the indicators above retain the full report scope.';
            emptyMissing='No missing sources in this scope.';
            emptyPresent='No available sources in this scope.';
            module='Module';
            availability='Source';
            coverage='Decision';
            criticalShort='Critical';
            frameworks='Thematic references';
            framework='Framework';
            version='Version';
            candidate='Candidate controls';
            potential='Potential gaps';
            evidence='Evidence gaps';
            missingControls='With missing sources';
            links='Contextual associations';
            mappingNote='Thematic associations are not additional findings. Missing sources can coexist with potential or evidence gaps. No compliance score is asserted.';
            targetTitle='Proposed targets';
            target='Calendar days';
            due='Suggested date';
            count='Count';
            targetNote='Suggested targets and actions require human decisions. No approved SLA.';
            noTargets='No proposals in this scope.';
            scroll='Scroll horizontally to see all columns.';
            scopeNote='The denominator of decision and pass rates considers available sources only.';
            partial='Partial scope: no risk or coverage is inferred for missing sources.';
            full='All expected sources are available in this scope.';
            json='Aggregate JSON data';
            csv='Module CSV'
        }
    }
    $e={param($x)Format-GDText $x}
    $pct={param($x)Format-GDPercent $x $Lang}
    $cards=@(
        @('sourceCoverage',$l.scope,(& $pct $s.sourceCoverage),"$($s.presentModules)/$($s.expectedModules)"),
        @('decisionCoverage',$l.decision,(& $pct $s.decisionCoverage),"$($s.decided)/$($s.applicable)"),
        @('passAmongDecided',$l.passRate,(& $pct $s.passAmongDecided),"$($s.pass)/$($s.decided)"),
        @('total',$l.total,$s.total,''),
        @('fail',$l.risk,$s.fail,''),
        @('unknown',$l.gaps,$s.unknown,''),
        @('criticalConfirmed',$l.critical,$s.criticalConfirmed,''),
        @('proposals',$l.proposals,$s.proposals,'')
    )
    $cardHtml=($cards|ForEach-Object {
        $den=if($_[3]){"<small>$(& $e $_[3])</small>"}else{''}
        "<div class='metric' data-metric='$($_[0])'><span>$(& $e $_[1])</span><strong>$(& $e $_[2])</strong>$den</div>"
    }) -join ''
    $statusScale=[long](@($s.pass,$s.fail,$s.unknown,$s.notApplicable)|Measure-Object -Maximum).Maximum
    $statusBars=(New-GDBar $l.pass $s.pass $statusScale 'pass')+(New-GDBar $l.fail $s.fail $statusScale 'fail')+(New-GDBar $l.unknown $s.unknown $statusScale 'unknown')+(New-GDBar $l.na $s.notApplicable $statusScale 'na')
    $sevNames=@{Critical=$l.criticalLabel;High=$l.high;Medium=$l.medium;Low=$l.low}
    $severityScale=[long](@($Dashboard.severity|ForEach-Object {$_.confirmed;$_.unknown})|Measure-Object -Maximum).Maximum
    $severityBars=($Dashboard.severity|ForEach-Object {
        "<div class='severity-group'><h3>$(& $e $sevNames[$_.severity])</h3>$(New-GDBar $l.confirmed $_.confirmed $severityScale 'fail')$(New-GDBar $l.unknown $_.unknown $severityScale 'unknown')</div>"
    }) -join ''
    $queueScale=[long](@($s.remediate,$s.investigate,$s.collectSource)|Measure-Object -Maximum).Maximum
    $queueBars=(New-GDBar $l.rem $s.remediate $queueScale 'fail')+(New-GDBar $l.inv $s.investigate $queueScale 'unknown')+(New-GDBar $l.collect $s.collectSource $queueScale 'source')
    $queueNames=@{Remediate=$l.rem;Investigate=$l.inv;CollectSource=$l.collect}
    $row={param($xs) '<tr>'+ (($xs|ForEach-Object {"<td>$(& $e $_)</td>"}) -join '')+'</tr>'}
    $heads={param($xs) '<tr>'+ (($xs|ForEach-Object {"<th scope='col'>$(& $e $_)</th>"}) -join '')+'</tr>'}
    $modHead=& $heads @($l.module,$l.availability,$l.total,$l.pass,$l.fail,$l.unknown,$l.na,$l.criticalShort,$l.coverage)
    $modRows=($Dashboard.modules|ForEach-Object {
        $available=$_.availability -ceq 'Present';$mode=if($available){'present'}else{'missing'}
        $badge=if($available){$l.available}else{$l.absent}
        $values=@($_.total,$_.pass,$_.fail,$_.unknown,$_.notApplicable,$_.criticalConfirmed,(& $pct $_.decisionCoverage))
        $cells=($values|ForEach-Object {"<td>$(& $e $_)</td>"}) -join ''
        "<tr data-source='$mode'><th scope='row'>$(& $e $_.module)</th><td><span class='badge $mode'>$(& $e $badge)</span></td>$cells</tr>"
    }) -join ''
    $emptyMissing=if(-not $s.missingModules.Count){"<p class='empty-missing'>$(& $e $l.emptyMissing)</p>"}else{''}
    $emptyPresent=if(-not $s.presentModules){"<p class='empty-present'>$(& $e $l.emptyPresent)</p>"}else{''}
    $fwHead=& $heads @($l.framework,$l.version,$l.candidate,$l.potential,$l.evidence,$l.missingControls,$l.links)
    $fwRows=($Dashboard.frameworks|ForEach-Object {& $row @($_.framework,$_.version,$_.candidateControls,$_.potentialGap,$_.evidenceGap,$_.missingSources,$_.associationCount)}) -join ''
    $targetHead=& $heads @($l.queue,$l.target,$l.due,$l.count)
    $targetRows=($Dashboard.proposedTargets|ForEach-Object {& $row @($queueNames[$_.queue],$_.targetDays,$_.dueDate,$_.count)}) -join ''
    if(-not $targetRows){$targetRows="<tr><td colspan='4'>$(& $e $l.noTargets)</td></tr>"}
    $scopeText=if($s.missingModules.Count){$l.partial}else{$l.full}
    @"
<!doctype html><html lang="$Lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$(& $e $l.title)</title><style>
*{box-sizing:border-box}body{margin:0;background:#f1f5f9;color:#172b42;font:15px system-ui,sans-serif;line-height:1.55}main{max-width:1380px;margin:auto;padding:24px}header{background:#15334f;border-radius:16px;color:white;padding:28px 32px}header a{color:#b9e2ff}header p{color:#e1eaf3;max-width:95ch;margin:10px 0 0}h1{font-size:clamp(25px,4vw,36px);line-height:1.2;margin:12px 0}h2{font-size:20px;margin:0 0 12px}h3{font-size:15px;margin:0 0 6px}.scope-banner{background:#e7eef8;border:1px solid #c9d9ec;border-radius:10px;padding:12px 16px;margin:18px 0;color:#294c60}.metrics{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;margin:18px 0}.metric,section{background:#fff;border:1px solid #d9e3ee;border-radius:12px;padding:18px;min-width:0}.metric{display:flex;flex-direction:column;gap:6px;min-height:104px}.metric span{color:#46627d}.metric strong{font-size:30px;margin-top:auto;line-height:1.2;font-variant-numeric:tabular-nums}.metric small{color:#557087}.grid{display:grid;grid-template-columns:1fr 1fr;gap:14px}.grid section{margin:0}.stack{display:grid;gap:14px;margin:16px 0}.bar-row{display:grid;grid-template-columns:minmax(0,130px) minmax(0,1fr) 44px;align-items:center;gap:10px;margin:9px 0}.bar-label{overflow-wrap:normal}.bar-row strong{text-align:right;font-variant-numeric:tabular-nums}.track{height:14px;background:#e6edf5;border-radius:4px;overflow:hidden}.fill{height:100%;min-width:0}.fill.pass{background:#137b70}.fill.fail{background:#b84646}.fill.unknown{background:#c17e19}.fill.na{background:#7f91a4}.fill.source{background:#326aa6}.severity-group{padding:7px 0;border-bottom:1px solid #e4ebf3}.severity-group:last-child{border:0}.hint{font-size:13px;color:#49637b}.table-wrap{max-width:100%;max-height:65vh;overflow:auto;scrollbar-gutter:stable;border:1px solid #d5e0eb;border-radius:8px}.table-wrap:focus-visible,input:focus-visible{outline:3px solid #175d85;outline-offset:3px}table{width:100%;border-spacing:0;border-collapse:separate}th,td{padding:11px 12px;text-align:left;vertical-align:top;border-bottom:1px solid #e2e9f1}thead th{position:sticky;top:0;background:#dce8f4;z-index:1;overflow-wrap:normal}tbody th{font-weight:600}td{font-variant-numeric:tabular-nums}.mod{min-width:1215px;table-layout:fixed}.mod th:nth-child(1){width:245px}.mod th:nth-child(2){width:130px}.mod th:nth-child(3){width:135px}.mod th:nth-child(4){width:110px}.mod th:nth-child(5){width:110px}.mod th:nth-child(6){width:155px}.mod th:nth-child(7){width:120px}.mod th:nth-child(8){width:100px}.mod th:nth-child(9){width:110px}.mod tbody th{overflow-wrap:anywhere}.fw{min-width:1030px;table-layout:fixed}.fw th:first-child{width:120px}.fw th:nth-child(2){width:205px}.fw th:nth-child(3){width:140px}.fw th:nth-child(4){width:150px}.fw th:nth-child(5){width:145px}.fw th:nth-child(6){width:135px}.fw th:nth-child(7){width:135px}.targets{min-width:510px}.badge{display:inline-block;border-radius:5px;padding:4px 8px;font-size:13px;background:#e2f2ed;color:#176452}.badge.missing{background:#eceff3;color:#4f5e70}fieldset{border:0;min-width:0;padding:0;margin:0}legend{font-weight:650;margin:0 0 8px}input[type=radio]{accent-color:#236d98;margin:8px 5px 8px 0}label{margin-right:14px;white-space:nowrap;cursor:pointer}#filter-present:checked~.table-wrap tr[data-source=missing],#filter-missing:checked~.table-wrap tr[data-source=present]{display:none}.empty-missing,.empty-present{display:none}#filter-missing:checked~.empty-missing,#filter-present:checked~.empty-present{display:block}footer{padding:14px 0;color:#49637b}a{color:#175d85}@media(max-width:760px){main{padding:12px}header{padding:20px}.metrics{grid-template-columns:repeat(2,minmax(0,1fr))}.metric,section{padding:14px}.grid{grid-template-columns:1fr}.bar-row{grid-template-columns:minmax(0,105px) minmax(0,1fr) 36px;gap:8px}.metric strong{font-size:25px}}
</style></head><body><main><header><a href="dashboard.$other.html">$(& $e $l.other)</a><h1>$(& $e $l.title)</h1><p>$(& $e $l.note)</p><p>$(& $e $l.date): $(& $e $Dashboard.planDate) · Fixture</p></header><p class="scope-banner">$(& $e $scopeText) $(& $e $l.scopeNote)</p><div class="metrics">$cardHtml</div>
<div class="grid"><section id="outcomes"><h2>$(& $e $l.status)</h2>$statusBars<p class="hint">$(& $e $l.scale)</p><h2>$(& $e $l.queue)</h2>$queueBars<p class="hint">$(& $e $l.targetNote)</p></section><section id="severity"><h2>$(& $e $l.severity)</h2>$severityBars<p class="hint">$(& $e $l.scale)</p></section></div>
<div class="stack"><section><h2>$(& $e $l.modules)</h2><p class="hint">$(& $e $l.filterHint)</p><fieldset><legend>$(& $e $l.filter)</legend><input id="filter-all" type="radio" name="module-filter" checked><label for="filter-all">$(& $e $l.all) ($($s.expectedModules))</label><input id="filter-present" type="radio" name="module-filter"><label for="filter-present">$(& $e $l.presentFilter) ($($s.presentModules))</label><input id="filter-missing" type="radio" name="module-filter"><label for="filter-missing">$(& $e $l.missingFilter) ($($s.missingModules.Count))</label>$emptyPresent$emptyMissing<p class="hint">$(& $e $l.scroll)</p><div class="table-wrap" tabindex="0" role="region" aria-label="$(& $e $l.modules)"><table class="mod"><thead>$modHead</thead><tbody>$modRows</tbody></table></div></fieldset></section>
<section><h2>$(& $e $l.frameworks)</h2><p>$(& $e $l.candidate): $($s.candidateControls) · $(& $e $l.links): $($s.contextualAssociations)</p><p class="hint">$(& $e $l.mappingNote) $(& $e $l.scroll)</p><div class="table-wrap" tabindex="0" role="region" aria-label="$(& $e $l.frameworks)"><table class="fw"><thead>$fwHead</thead><tbody>$fwRows</tbody></table></div></section>
<section><h2>$(& $e $l.targetTitle)</h2><p class="hint">$(& $e $l.targetNote)</p><div class="table-wrap" tabindex="0" role="region" aria-label="$(& $e $l.targetTitle)"><table class="targets"><thead>$targetHead</thead><tbody>$targetRows</tbody></table></div></section></div>
<footer>AD-IGT · GovernanceDashboard-v1 · <a href="dashboard.json">$(& $e $l.json)</a> | <a href="modules.csv">$(& $e $l.csv)</a></footer></main></body></html>
"@
}
function Export-ADGovernanceDashboard {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Dashboard,[Parameter(Mandatory)][string]$OutputDirectory)
    if($Dashboard.mode -cne 'Fixture' -or $Dashboard.domain -cne 'corp.example.com' -or $Dashboard.method -cne 'GovernanceDashboard-v1'){throw 'Only the synthetic dashboard model is accepted.'}
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    $columns=@('module','availability','total','pass','fail','unknown','notApplicable','decisionCoverage','criticalConfirmed','highConfirmed','criticalUnknown','remediate','investigate','collectSource','sourceSha256','completionSha256')
    $csv=@($Dashboard.modules|ForEach-Object {$r=[ordered]@{};foreach($k in $columns){$r[$k]=Protect-GDCsv $_.$k};[pscustomobject]$r}|ConvertTo-Csv -NoTypeInformation)
    $outputs=[ordered]@{'dashboard.json'=($Dashboard|ConvertTo-Json -Depth 16);'modules.csv'=($csv -join [Environment]::NewLine);'dashboard.en.html'=(New-GDHtml $Dashboard 'en');'dashboard.pt-BR.html'=(New-GDHtml $Dashboard 'pt-BR')}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    foreach($name in $outputs.Keys){
        $stream=[IO.File]::Open((Join-Path $full $name),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($outputs[$name]+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
    }
    $marker=[ordered]@{event='governance_dashboard_export_complete';utc=[DateTime]::UtcNow.ToString('o');mode='Fixture';count=$Dashboard.summary.total;proposals=$Dashboard.summary.proposals;status='success';execution='NotPerformed'}
    $stream=[IO.File]::Open((Join-Path $full 'audit.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($marker|ConvertTo-Json -Compress)+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
}
Export-ModuleMember -Function Get-ADGovernanceDashboardData,Export-ADGovernanceDashboard
