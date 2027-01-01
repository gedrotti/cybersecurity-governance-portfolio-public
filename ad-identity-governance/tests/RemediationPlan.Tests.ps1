#Requires -Version 7.5
BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.RemediationPlan.psm1') -Force
    $argsPlan=@{MappingPath=(Join-Path $root 'config/compliance-mapping.json');RiskPolicyPath=(Join-Path $root 'config/risk-score.json');PlanDate='2026-12-31'}
    $plan=Get-ADRemediationProposal @argsPlan
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $partial=Get-ADRemediationProposal @argsPlan -EvidencePath @($dc)
    function New-TestEvidence {
        param([string]$Status,[string]$Severity='High',[string]$Subject='synthetic',[string]$Module='dc-health')
        $dir=Join-Path $TestDrive ([guid]::NewGuid().ToString())
        $null=New-Item -ItemType Directory -Path $dir
        $d=Get-Content -LiteralPath $dc -Raw | ConvertFrom-Json -AsHashtable -DateKind String
        $f=$d.findings[0]
        $f.status=$Status;$f.severity=$Severity;$f.subject=$Subject;$f.module=$Module
        $d.findings=@($f)
        $d.summary=@{total=1;pass=[int]($Status -eq 'Pass');fail=[int]($Status -eq 'Fail');unknown=[int]($Status -eq 'Unknown');notApplicable=[int]($Status -eq 'NotApplicable');coverage=if($Status -eq 'NotApplicable'){$null}elseif($Status -eq 'Unknown'){0}else{100};passAmongDecided=if($Status -in @('Unknown','NotApplicable')){$null}elseif($Status -eq 'Pass'){100}else{0}}
        $path=Join-Path $dir 'evidence.json'
        $d|ConvertTo-Json -Depth 64|Set-Content -LiteralPath $path -Encoding utf8
        @{event='fixture_export_complete';utc='2026-12-31T00:00:00Z';mode='Fixture';count=1;status='success'}|ConvertTo-Json -Compress|Set-Content -LiteralPath (Join-Path $dir 'audit.jsonl') -Encoding utf8
        $path
    }
}
Describe 'Remediation plan verified fixture inputs and reconciliation' {
    It 'has 21 input modules and 1158 observations' {
        $plan.summary.presentModules | Should -Be 21
        $plan.summary.totalObservations | Should -Be 1158
    }
    It 'creates 302 treatment, 295 investigation and no missing-source proposals' {
        $plan.summary.remediate | Should -Be 302
        $plan.summary.investigate | Should -Be 295
        $plan.summary.collectSource | Should -Be 0
        $plan.summary.proposals | Should -Be 597
    }
    It 'keeps IDs unique and deterministic' {
        @($plan.tasks.taskId | Sort-Object -Unique).Count | Should -Be 597
        $again=Get-ADRemediationProposal @argsPlan
        ($again.tasks.taskId -join ',') | Should -Be ($plan.tasks.taskId -join ',')
    }
    It 'does not create proposals from passed or non-applicable observations' {
        @($plan.tasks | Where-Object sourceStatus -in @('Pass','NotApplicable')).Count | Should -Be 0
    }
    It 'leaves all tasks unassigned and pending human approval' {
        @($plan.tasks | Where-Object {$null -ne $_.assignedOwner -or $_.approval -ne 'PendingHumanApproval' -or $_.state -ne 'Proposed'}).Count | Should -Be 0
        $plan.summary.execution | Should -Be 'NotPerformed'
        $plan.summary.complianceConclusion | Should -Be 'NotAssessed'
    }
    It 'preserves contextual links and source priorities without counting links as separate tasks' {
        foreach($t in $plan.tasks){
            $t.controls.Count | Should -Be 3
            $t.controlBasis | Should -Be 'ModuleContextOnly'
            $t.sourceSha256 | Should -Match '^[a-f0-9]{64}$'
            $t.sourcePriority | Should -Not -BeNullOrEmpty
        }
    }
    It 'keeps partial sources visible rather than assigning risk to absent data' {
        $partial.summary.presentModules | Should -Be 1
        $partial.summary.collectSource | Should -Be 20
        $partial.summary.scope | Should -Be 'PartialSources'
        foreach($t in $partial.tasks | Where-Object kind -eq 'CollectSource'){
            $t.severity | Should -BeNullOrEmpty
            $t.sourcePriority | Should -BeNullOrEmpty
            $t.sourceSha256 | Should -BeNullOrEmpty
            $t.controls.Count | Should -Be 0
            $t.targetDays | Should -Be 7
        }
    }
    It 'rejects duplicate and empty source lists' {
        {Get-ADRemediationProposal @argsPlan -EvidencePath @($dc,$dc)} | Should -Throw
        {Get-ADRemediationProposal @argsPlan -EvidencePath @()} | Should -Throw
    }
    It 'rejects malformed date values' -ForEach @('2026-02-30','12/31/2026','2026-12-3','9999-12-31') {
        $a=$argsPlan.Clone();$a.PlanDate=$_
        {Get-ADRemediationProposal @a} | Should -Throw
    }
    It 'uses separate proposed calendar-day targets for each status and severity' -ForEach @(
        @{status='Fail';sev='Critical';days=1;kind='Remediate'},
        @{status='Fail';sev='High';days=7;kind='Remediate'},
        @{status='Fail';sev='Medium';days=30;kind='Remediate'},
        @{status='Fail';sev='Low';days=90;kind='Remediate'},
        @{status='Unknown';sev='Critical';days=1;kind='Investigate'},
        @{status='Unknown';sev='High';days=3;kind='Investigate'},
        @{status='Unknown';sev='Medium';days=7;kind='Investigate'},
        @{status='Unknown';sev='Low';days=14;kind='Investigate'}
    ) {
        $p=New-TestEvidence $status $sev
        $r=Get-ADRemediationProposal @argsPlan -EvidencePath @($p)
        $task=@($r.tasks|Where-Object kind -ceq $kind)
        $task.Count | Should -Be 1
        $task[0].targetDays | Should -Be $days
        $task[0].suggestedDueDate | Should -Be (([datetime]'2026-12-31').AddDays($days).ToString('yyyy-MM-dd'))
    }
    It 'does not treat a passed or non-applicable check' -ForEach @('Pass','NotApplicable') {
        $p=New-TestEvidence $_
        $r=Get-ADRemediationProposal @argsPlan -EvidencePath @($p)
        $r.summary.proposals | Should -Be 20
        $r.summary.remediate | Should -Be 0
        $r.summary.investigate | Should -Be 0
    }
    It 'rejects a non-fixture source and incomplete marker' {
        $p=New-TestEvidence 'Fail'
        $d=Get-Content -LiteralPath $p -Raw|ConvertFrom-Json -AsHashtable
        $d.mode='AuthorizedLab'
        $d|ConvertTo-Json -Depth 64|Set-Content -LiteralPath $p
        {Get-ADRemediationProposal @argsPlan -EvidencePath @($p)}|Should -Throw
        $p=New-TestEvidence 'Fail'
        Remove-Item -LiteralPath (Join-Path (Split-Path -Parent $p) 'audit.jsonl')
        {Get-ADRemediationProposal @argsPlan -EvidencePath @($p)}|Should -Throw
    }
}
Describe 'Output and presentation' {
    It 'writes five artifacts, correctly counts CSV rows, and refuses overwrite' {
        $out=Join-Path $TestDrive 'full-plan'
        Export-ADRemediationProposal -Plan $plan -OutputDirectory $out
        @(Get-ChildItem -LiteralPath $out -File).Count|Should -Be 5
        @(Import-Csv -LiteralPath (Join-Path $out 'remediation.csv')).Count|Should -Be 597
        $m=Get-Content -LiteralPath (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json
        $m.count|Should -Be 597
        $m.execution|Should -Be 'NotPerformed'
        {Export-ADRemediationProposal -Plan $plan -OutputDirectory $out}|Should -Throw
        foreach($lang in @('en','pt-BR')){
            $h=Get-Content -LiteralPath (Join-Path $out "remediation.$lang.html") -Raw
            $h|Should -Match '<details>'
            $h|Should -Not -Match '<script'
        }
    }
    It 'protects CSV formulas and HTML markup in source subjects' {
        $p=New-TestEvidence 'Fail' 'High' '=1+1<script>alert(1)</script>'
        $r=Get-ADRemediationProposal @argsPlan -EvidencePath @($p)
        $out=Join-Path $TestDrive 'escaping'
        Export-ADRemediationProposal -Plan $r -OutputDirectory $out
        $task=Import-Csv -LiteralPath (Join-Path $out 'remediation.csv')|Where-Object kind -eq Remediate
        $task.subject|Should -Be "'=1+1<script>alert(1)</script>"
        $html=Get-Content -LiteralPath (Join-Path $out 'remediation.en.html') -Raw
        $html|Should -Not -Match '<script'
        $html|Should -Match '&lt;script&gt;'
    }
    It 'writes a valid empty plan when every module has only passed observations' {
        $risk=Get-Content -LiteralPath $argsPlan.RiskPolicyPath -Raw|ConvertFrom-Json -AsHashtable
        $inputs=@(foreach($module in $risk.expectedModules.Keys){New-TestEvidence -Status Pass -Module $module})
        $r=Get-ADRemediationProposal @argsPlan -EvidencePath $inputs
        $r.summary.proposals|Should -Be 0
        $out=Join-Path $TestDrive 'empty-plan'
        Export-ADRemediationProposal -Plan $r -OutputDirectory $out
        @(Import-Csv -LiteralPath (Join-Path $out 'remediation.csv')).Count|Should -Be 0
        (Get-Content -LiteralPath (Join-Path $out 'remediation.csv') -TotalCount 1)|Should -Match 'taskId'
    }
    It 'executes the CLI with a partial source and preserves source/marker hashes' {
        $marker=Join-Path (Split-Path -Parent $dc) 'audit.jsonl'
        $before=@(Get-FileHash -LiteralPath @($dc,$marker) -Algorithm SHA256 | ForEach-Object Hash)
        $out=Join-Path $TestDrive 'cli-partial'
        $summary=& (Join-Path $root 'Get-ADRemediationPlan.ps1') -PlanDate '2026-12-31' -EvidencePath @($dc) -OutputDirectory $out
        $summary.proposals|Should -Be 99
        $summary.collectSource|Should -Be 20
        (Get-Content -LiteralPath (Join-Path $out 'remediation.json') -Raw|ConvertFrom-Json).summary.proposals|Should -Be 99
        $after=@(Get-FileHash -LiteralPath @($dc,$marker) -Algorithm SHA256 | ForEach-Object Hash)
        ($after -join ',')|Should -Be ($before -join ',')
    }
    It 'rejects network and nonexistent-parent output paths' {
        {Export-ADRemediationProposal -Plan $plan -OutputDirectory '//server/share/plan'}|Should -Throw
        {Export-ADRemediationProposal -Plan $plan -OutputDirectory (Join-Path $TestDrive 'nonexistent/plan')}|Should -Throw
    }
}
