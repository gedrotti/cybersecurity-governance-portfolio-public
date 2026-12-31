Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.ComplianceMapping.psm1') -Force

# Proposed calendar-day targets, not organization-approved SLAs.
$script:targets=[ordered]@{
    Remediate=[ordered]@{Critical=1;High=7;Medium=30;Low=90}
    Investigate=[ordered]@{Critical=1;High=3;Medium=7;Low=14}
}
$script:owners=[ordered]@{
    'access-review'=@('IAM Governance / Resource Owner','Governança IAM / Responsável pelo recurso')
    'adminsdholder-audit'=@('Directory Services / PAM','Serviços de Diretório / PAM')
    'computer-compliance'=@('Endpoint Management','Gestão de endpoints')
    'cross-department'=@('IAM Governance / Business Owner','Governança IAM / Responsável de negócio')
    'dc-health'=@('Directory Services / DNS Operations','Serviços de Diretório / Operações DNS')
    'delegation-audit'=@('Directory Services / PAM','Serviços de Diretório / PAM')
    'disabled-account-access'=@('IAM Operations / Resource Owner','Operações IAM / Responsável pelo recurso')
    'empty-groups'=@('IAM Operations / Group Owner','Operações IAM / Responsável pelo grupo')
    'gpo-audit'=@('Directory Services / Endpoint Management','Serviços de Diretório / Gestão de endpoints')
    'group-ownership'=@('IAM Governance / Business Owner','Governança IAM / Responsável de negócio')
    'inactive-accounts'=@('IAM Operations / Identity Owner','Operações IAM / Responsável pela identidade')
    'identity-lifecycle'=@('IAM Governance / HR Process Owner','Governança IAM / Responsável pelo processo de RH')
    'nested-group-audit'=@('IAM Operations / Group Owner','Operações IAM / Responsável pelo grupo')
    'ntfs-audit'=@('File Services / Data Owner','Serviços de arquivos / Responsável pelos dados')
    'orphan-accounts'=@('IAM Governance / Identity Owner','Governança IAM / Responsável pela identidade')
    'ou-compliance'=@('Directory Services / IAM Governance','Serviços de Diretório / Governança IAM')
    'password-compliance'=@('Directory Services / Security Architecture','Serviços de Diretório / Arquitetura de Segurança')
    'privileged-account-audit'=@('PAM / Directory Services','PAM / Serviços de Diretório')
    'service-account'=@('Application Owner / PAM','Responsável pela aplicação / PAM')
    'share-permissions'=@('File Services / Data Owner','Serviços de arquivos / Responsável pelos dados')
    'sod'=@('Business Process Owner / GRC','Responsável pelo processo de negócio / GRC')
}
function Get-RPId {
    param([string]$Kind,[string]$Module,[string]$FindingId='')
    $key=$Kind+[char]0+$Module+[char]0+$FindingId
    'RP-'+[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($key))).ToLowerInvariant()
}
function Get-RPDate {
    param([string]$Value)
    $d=[DateTime]::MinValue
    if(-not [DateTime]::TryParseExact($Value,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$d) -or $d.Year -lt 1900 -or $d.Year -gt 9998){throw 'PlanDate must be a valid ISO calendar date (1900–9998).'}
    $d
}
function Format-RPDate {
    param([DateTime]$Date)
    $Date.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)
}
function Get-ADRemediationProposal {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$MappingPath,
        [Parameter(Mandatory)][string]$RiskPolicyPath,
        [Parameter(Mandatory)][string]$PlanDate,
        [string[]]$EvidencePath
    )
    $date=Get-RPDate $PlanDate
    $params=@{MappingPath=$MappingPath;RiskPolicyPath=$RiskPolicyPath}
    if($PSBoundParameters.ContainsKey('EvidencePath')){$params.EvidencePath=$EvidencePath}
    # Re-read original evidence through the accepted mapping/risk modules. No mutable summary input.
    $mapping=Get-ADComplianceAssessment @params
    $tasks=[System.Collections.Generic.List[object]]::new()
    $links=[System.Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach($a in $mapping.associations){
        $key=$a.module+[char]0+$a.findingId
        if(-not $links.ContainsKey($key)){$links.Add($key,[System.Collections.Generic.List[object]]::new())}
        $links[$key].Add($a)
    }
    if($links.Count -ne $mapping.summary.uniqueFindings){throw 'Unexpected mapping cardinality.'}
    foreach($group in $links.Values){
        if($group.Count -ne 3){throw 'Expected three contextual references per observation.'}
        $f=$group[0]
        if($script:owners.Keys -cnotcontains $f.module){throw 'No proposed owner role for module.'}
        if($f.status -cnotin @('Fail','Unknown')){continue}
        $kind=if($f.status -ceq 'Fail'){'Remediate'}else{'Investigate'}
        $owner=$script:owners[$f.module]
        $days=$script:targets[$kind][$f.severity]
        $score=if($kind -eq 'Remediate'){$f.priorityScore}else{$f.evidencePriority}
        if($null -eq $score -or $null -eq $days){throw 'Missing source priority or treatment target.'}
        $actionEn=if($kind -eq 'Remediate'){
            'Review the source recommendation; confirm business need, dependencies and impact; obtain change approval and test in a lab before any authorized implementation.'
        }else{
            'Collect missing evidence and resolve uncertainty. Do not change access or configuration based only on an Unknown observation.'
        }
        $actionPt=if($kind -eq 'Remediate'){
            'Revisar a recomendação de origem; confirmar necessidade de negócio, dependências e impacto; obter aprovação da mudança e testar em laboratório antes de qualquer implementação autorizada.'
        }else{
            'Coletar as evidências faltantes e resolver a incerteza. Não alterar acesso ou configuração apenas com base em uma observação indeterminada.'
        }
        $verificationEn=if($kind -eq 'Remediate'){
            'After an independently approved change, repeat the relevant check, validate business access and attach evidence; a human must approve closure or document an exception.'
        }else{
            'Repeat the relevant evidence collection and record a supported result; if Fail, propose treatment; if still Unknown, keep open.'
        }
        $verificationPt=if($kind -eq 'Remediate'){
            'Após mudança aprovada separadamente, repetir a verificação pertinente, validar o acesso de negócio e anexar evidências; aprovação humana do encerramento ou registro de exceção.'
        }else{
            'Repetir a coleta pertinente e registrar um resultado sustentado; se houver falha, propor tratamento; se continuar indeterminado, manter aberto.'
        }
        $tasks.Add([pscustomobject][ordered]@{
            taskId=(Get-RPId $kind $f.module $f.findingId);kind=$kind;state='Proposed';approval='PendingHumanApproval'
            module=$f.module;findingId=$f.findingId;subject=$f.subject;sourceStatus=$f.status;severity=$f.severity
            sourcePriority=$score;targetDays=$days;suggestedDueDate=(Format-RPDate ($date.AddDays($days)))
            ownerRoleEn=$owner[0];ownerRolePt=$owner[1];assignedOwner=$null
            controls=@($group | ForEach-Object controlKey | Sort-Object -CaseSensitive -Culture en-US);controlBasis='ModuleContextOnly'
            sourceSha256=$f.sourceSha256;detailEn=$f.detailEn;detailPt=$f.detailPt
            recommendationEn=$f.recommendationEn;recommendationPt=$f.recommendationPt
            actionEn=$actionEn;actionPt=$actionPt;verificationEn=$verificationEn;verificationPt=$verificationPt
        })
    }
    foreach($module in $mapping.summary.missingModules){
        $owner=$script:owners[$module]
        $tasks.Add([pscustomobject][ordered]@{
            taskId=(Get-RPId 'CollectSource' $module);kind='CollectSource';state='Proposed';approval='PendingHumanApproval'
            module=$module;findingId=$null;subject=$null;sourceStatus='MissingSource';severity=$null;sourcePriority=$null
            targetDays=7;suggestedDueDate=(Format-RPDate ($date.AddDays(7)));ownerRoleEn=$owner[0];ownerRolePt=$owner[1];assignedOwner=$null
            controls=@();controlBasis=$null;sourceSha256=$null
            detailEn='Expected source not supplied.';detailPt='Fonte esperada não fornecida.'
            recommendationEn='Request an authorized, complete synthetic evidence export.';recommendationPt='Solicitar exportação fictícia, completa e autorizada.'
            actionEn='Obtain the source plus completion marker; no inferred risk or automatic action.';actionPt='Obter a fonte e o marcador de conclusão; sem risco inferido ou ação automática.'
            verificationEn='Validate source and marker with the accepted reader; regenerate the proposal.';verificationPt='Validar fonte e marcador com o leitor homologado; gerar novamente a proposta.'
        })
    }
    $rows=@($tasks|Sort-Object suggestedDueDate,@{Expression={if($_.kind -eq 'CollectSource'){1}else{0}}},@{Expression='sourcePriority';Descending=$true},module,findingId,taskId -Culture en-US)
    $rem=@($rows|Where-Object kind -ceq Remediate).Count
    $inv=@($rows|Where-Object kind -ceq Investigate).Count
    $missing=@($rows|Where-Object kind -ceq CollectSource).Count
    if($rem -ne $mapping.summary.fail -or $inv -ne $mapping.summary.unknown -or $missing -ne $mapping.summary.missingModules.Count -or @($rows|ForEach-Object taskId|Sort-Object -Unique).Count -ne $rows.Count){throw 'Proposal reconciliation failed.'}
    [pscustomobject][ordered]@{
        schemaVersion=1;mode='Fixture';domain=$mapping.domain;method='RemediationProposal-v1';planDate=(Format-RPDate $date)
        mappingRevision=$mapping.mappingRevision;mappingSha256=$mapping.mappingSha256;targetPolicy=$script:targets;missingSourceTargetDays=7
        summary=[ordered]@{
            totalObservations=$mapping.summary.uniqueFindings;pass=$mapping.summary.pass;fail=$mapping.summary.fail
            unknown=$mapping.summary.unknown;notApplicable=$mapping.summary.notApplicable
            expectedModules=$mapping.summary.expectedModules;presentModules=$mapping.summary.presentModules;missingModules=$mapping.summary.missingModules
            scope=$mapping.summary.scope;proposals=$rows.Count;remediate=$rem;investigate=$inv;collectSource=$missing
            approval='PendingHumanApproval';execution='NotPerformed';complianceConclusion='NotAssessed'
        }
        moduleEvidence=$mapping.moduleEvidence;tasks=$rows
    }
}
function Protect-RPCsv {
    param($Value)
    if($null -eq $Value){return ''}
    $s=if($Value -is [array]){$Value -join '; '}else{[string]$Value}
    if($s -match '^[\s\p{Cf}]*[=+@-]' -or $s -match '^[\t\r\n]'){return "'"+$s}
    $s
}
function New-RPHtml {
    param($Plan,[string]$Lang)
    $pt=$Lang -eq 'pt-BR';$s=$Plan.summary
    $e={param($v)if($null -eq $v){'N/A'}else{[Net.WebUtility]::HtmlEncode([string]$v)}}
    $l=if($pt){
        @{
            title='Plano proposto de tratamento';
            note='Dados fictícios. Nenhuma mudança executada. Responsáveis são papéis sugeridos e prazos são dias corridos propostos, não SLAs aprovados. Cada tarefa exige avaliação e aprovação humana.';
            source='Fontes presentes';
            total='Propostas';
            rem='Tratar desvios';
            inv='Investigar evidências';
            missing='Obter fontes';
            module='Módulo / ID';
            subject='Objeto';
            severity='Criticidade';
            due='Prazo sugerido';
            owner='Papel sugerido';
            action='Recomendação e ação';
            verify='Validação';
            controls='Referências temáticas';
            other='English';
            date='Data-base';
            detail='Evidência';
            status='Aprovação pendente';
            empty='Nenhuma proposta nesta fila.';
            scrollHint='Role a tabela na horizontal para ver todas as colunas.'
        }
    }else{
        @{
            title='Proposed remediation plan';
            note='Synthetic data. No change executed. Owners are suggested roles and calendar-day targets are not approved SLAs. Each task requires human assessment and approval.';
            source='Sources present';
            total='Proposals';
            rem='Treat deviations';
            inv='Investigate evidence';
            missing='Collect sources';
            module='Module / ID';
            subject='Subject';
            severity='Severity';
            due='Suggested due';
            owner='Suggested role';
            action='Recommendation and action';
            verify='Validation';
            controls='Thematic references';
            other='Português';
            date='Plan date';
            detail='Evidence';
            status='Approval pending';
            empty='No proposals in this queue.';
            scrollHint='Scroll the table horizontally to see all columns.'
        }
    }
    $other=if($pt){'en'}else{'pt-BR'}
    $metrics=@(@($l.source,"$($s.presentModules)/$($s.expectedModules)"),@($l.total,$s.proposals),@($l.rem,$s.remediate),@($l.inv,$s.investigate),@($l.missing,$s.collectSource))
    $cards=($metrics|ForEach-Object {"<div class='metric'><span>$(& $e $_[0])</span><strong>$(& $e $_[1])</strong></div>"}) -join ''
    $heads=(@($l.module,$l.subject,$l.severity,$l.due,$l.owner,$l.detail,$l.action,$l.verify,$l.controls)|ForEach-Object {"<th scope='col'>$(& $e $_)</th>"}) -join ''
    $titles=@{Remediate=$l.rem;Investigate=$l.inv;CollectSource=$l.missing}
    $sections=foreach($kind in @('Remediate','Investigate','CollectSource')){
        $rows=@(foreach($t in $Plan.tasks|Where-Object kind -ceq $kind){
            $owner=if($pt){$t.ownerRolePt}else{$t.ownerRoleEn}
            $detail=if($pt){$t.detailPt}else{$t.detailEn}
            $rec=if($pt){$t.recommendationPt}else{$t.recommendationEn}
            $action=if($pt){$t.actionPt}else{$t.actionEn}
            $verify=if($pt){$t.verificationPt}else{$t.verificationEn}
            $sev=if($pt -and $null -ne $t.severity){@{Critical='Crítica';High='Alta';Medium='Média';Low='Baixa'}[$t.severity]}else{$t.severity}
            "<tr><td>$(& $e $t.module)<br>$(& $e $t.findingId)</td><td>$(& $e $t.subject)</td><td><span class='tag $(& $e $t.severity)'>$(& $e $sev)</span></td><td>$(& $e $t.suggestedDueDate)</td><td>$(& $e $owner)</td><td>$(& $e $detail)</td><td>$(& $e $rec)<p>$(& $e $action)</p></td><td>$(& $e $verify)</td><td>$(& $e ($t.controls -join '; '))</td></tr>"
        })
        $body=if($rows.Count){"<p class='scroll-hint'>$(& $e $l.scrollHint)</p><div class='scroll' role='region' tabindex='0' aria-label='$(& $e $titles[$kind])'><table><thead><tr>$heads</tr></thead><tbody>$($rows -join '')</tbody></table></div>"}else{"<p>$($l.empty)</p>"}
        "<details><summary>$($titles[$kind]) ($($rows.Count))</summary>$body</details>"
    }
    @"
<!doctype html><html lang="$Lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>$($l.title)</title><style>
*{box-sizing:border-box}body{margin:0;background:#eef3f8;color:#142338;font:15px system-ui,sans-serif}main{max-width:1450px;margin:auto;padding:24px}header{background:#152e50;color:white;border-radius:16px;padding:25px}header a{color:#addef2}header p{max-width:95ch;color:#dbe8f2}h1{font-size:clamp(24px,4vw,34px)}.metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px;margin:20px 0}.metric,details{background:#fff;border:1px solid #d5e0ed;border-radius:12px;padding:16px}.metric strong{font-size:25px;display:block;margin-top:7px}details{margin:15px 0}summary{font-weight:700;font-size:19px;cursor:pointer}.scroll-hint{margin:12px 0 8px;color:#41566e;font-size:14px}
.scroll{max-width:100%;max-height:min(65vh,640px);overflow:auto;scrollbar-gutter:stable;border:1px solid #d5e0ed;border-radius:8px}
.scroll:focus-visible{outline:3px solid #175d85;outline-offset:2px}
table{width:100%;min-width:2280px;table-layout:fixed;border-collapse:separate;border-spacing:0}
th,td{text-align:left;vertical-align:top;padding:12px;border-bottom:1px solid #dce8f4}
th{position:sticky;top:0;z-index:1;background:#dce8f4;overflow-wrap:normal}
td{overflow-wrap:anywhere}td:nth-child(3),td:nth-child(4){white-space:nowrap;overflow-wrap:normal}
th:nth-child(1){width:180px}th:nth-child(2){width:240px}th:nth-child(3){width:120px}th:nth-child(4){width:145px}th:nth-child(5){width:220px}th:nth-child(6){width:430px}th:nth-child(7){width:390px}th:nth-child(8){width:360px}th:nth-child(9){width:195px}
.tag{display:inline-block;border-radius:7px;padding:5px 8px;font-weight:600;white-space:nowrap}
@media(max-width:600px){main{padding:12px}header{padding:18px}.metrics{grid-template-columns:repeat(auto-fit,minmax(130px,1fr))}.metric,details{padding:12px}}.Critical{background:#7f1d1d;color:white}.High{background:#fee2e2;color:#991b1b}.Medium{background:#fef3c7;color:#92400e}.Low{background:#dbeafe;color:#1e40af}a{color:#175d85}
</style></head><body><main><header><a href="remediation.$other.html">$($l.other)</a><h1>$($l.title)</h1><p>$($l.note)</p><p>$($l.date): $(& $e $Plan.planDate) · $($l.status) · Fixture</p></header><div class="metrics">$cards</div>$($sections -join '')<footer><a href="remediation.json">JSON</a> | <a href="remediation.csv">CSV</a></footer></main></body></html>
"@
}
function Export-ADRemediationProposal {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Plan,[Parameter(Mandatory)][string]$OutputDirectory)
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    # CreateNew on each output prevents overwriting even if the directory is unexpectedly populated.
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    $columns=@('taskId',
        'kind',
        'state',
        'approval',
        'module',
        'findingId',
        'subject',
        'sourceStatus',
        'severity',
        'sourcePriority',
        'targetDays',
        'suggestedDueDate',
        'ownerRoleEn',
        'ownerRolePt',
        'assignedOwner',
        'controls',
        'controlBasis',
        'sourceSha256',
        'detailEn',
        'detailPt',
        'recommendationEn',
        'recommendationPt',
        'actionEn',
        'actionPt',
        'verificationEn',
        'verificationPt')
    $csv=if($Plan.tasks.Count){
        @($Plan.tasks | ForEach-Object {$r=[ordered]@{};foreach($k in $columns){$r[$k]=Protect-RPCsv $_.$k};[pscustomobject]$r} | ConvertTo-Csv -NoTypeInformation)
    }else{@('"' + ($columns -join '","') + '"')}
    $outputs=[ordered]@{
        'remediation.csv'=($csv -join [Environment]::NewLine)
        'remediation.json'=($Plan|ConvertTo-Json -Depth 12)
        'remediation.en.html'=(New-RPHtml $Plan 'en')
        'remediation.pt-BR.html'=(New-RPHtml $Plan 'pt-BR')
    }
    foreach($name in $outputs.Keys){
        $stream=[IO.File]::Open((Join-Path $full $name),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($outputs[$name]+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
    }
    $marker=[ordered]@{event='remediation_proposal_export_complete';utc=[DateTime]::UtcNow.ToString('o');mode='Fixture';count=$Plan.summary.proposals;status='success';execution='NotPerformed'}
    $stream=[IO.File]::Open((Join-Path $full 'audit.jsonl'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($marker|ConvertTo-Json -Compress)+[Environment]::NewLine);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
}
Export-ModuleMember -Function Get-ADRemediationProposal,Export-ADRemediationProposal
