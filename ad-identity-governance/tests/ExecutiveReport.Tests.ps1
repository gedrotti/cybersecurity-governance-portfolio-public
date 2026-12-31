#Requires -Version 7.5
BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.ExecutiveReport.psm1') -Force
    $argsReport=@{MappingPath=(Join-Path $root 'config/compliance-mapping.json');RiskPolicyPath=(Join-Path $root 'config/risk-score.json');PlanDate='2026-12-31'}
    $full=Get-ADExecutiveSummary @argsReport
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $partial=Get-ADExecutiveSummary @argsReport -EvidencePath @($dc)
    function New-ERFixture {
        param([string]$Module='dc-health',[string]$Status='Pass',[string]$Subject='=1+1<script>alert(1)</script>')
        $dir=Join-Path $TestDrive ([guid]::NewGuid().ToString());$null=New-Item -ItemType Directory -Path $dir
        $d=Get-Content -LiteralPath $dc -Raw|ConvertFrom-Json -AsHashtable -DateKind String
        $f=$d.findings[0];$f.status=$Status;$f.module=$Module;$f.subject=$Subject
        $d.findings=@($f)
        $d.summary=@{total=1;pass=[int]($Status -eq 'Pass');fail=[int]($Status -eq 'Fail');unknown=[int]($Status -eq 'Unknown');notApplicable=[int]($Status -eq 'NotApplicable');coverage=if($Status -eq 'NotApplicable'){$null}elseif($Status -eq 'Unknown'){0}else{100};passAmongDecided=if($Status -in @('Unknown','NotApplicable')){$null}elseif($Status -eq 'Pass'){100}else{0}}
        $file=Join-Path $dir 'evidence.json';$d|ConvertTo-Json -Depth 64|Set-Content -LiteralPath $file
        @{event='fixture_export_complete';utc='2026-12-31T00:00:00Z';mode='Fixture';count=1;status='success'}|ConvertTo-Json -Compress|Set-Content -LiteralPath (Join-Path $dir 'audit.jsonl')
        $file
    }
}
Describe 'Executive snapshot reconciliation' {
    It 'preserves full counts, denominators and coverage' {
        $full.summary.total|Should -Be 1158
        $full.summary.pass|Should -Be 493
        $full.summary.fail|Should -Be 302
        $full.summary.unknown|Should -Be 295
        $full.summary.notApplicable|Should -Be 68
        $full.summary.applicable|Should -Be 1090
        $full.summary.decided|Should -Be 795
        $full.summary.decisionCoverage|Should -Be 72.94
        $full.summary.passAmongDecided|Should -Be 62.01
        $full.summary.sourceCoverage|Should -Be 100
    }
    It 'separates confirmed and unknown severity levels' {
        ($full.severity.confirmed -join ',')|Should -Be '51,176,73,2'
        ($full.severity.unknown -join ',')|Should -Be '15,63,217,0'
        $full.summary.criticalConfirmed|Should -Be 51
        $full.summary.criticalUnknown|Should -Be 15
    }
    It 'counts proposals independently of contextual associations' {
        $full.summary.proposals|Should -Be 597
        $full.summary.contextualAssociations|Should -Be 3474
        $full.summary.candidateControls|Should -Be 24
        @($full.frameworks).Count|Should -Be 3
        ($full.frameworks|Measure-Object associationCount -Sum).Sum|Should -Be 3474
    }
    It 'preserves 21 distinct module summaries and original source hashes' {
        $full.modules.Count|Should -Be 21
        @($full.modules.module|Sort-Object -Unique).Count|Should -Be 21
        ($full.modules|Measure-Object total -Sum).Sum|Should -Be 1158
        foreach($m in $full.modules){$m.sourceSha256|Should -Match '^[a-f0-9]{64}$';$m.completionSha256|Should -Match '^[a-f0-9]{64}$'}
    }
    It 'uses deterministic sort and output for a stable date and sources' {
        $again=Get-ADExecutiveSummary @argsReport
        ($again|ConvertTo-Json -Depth 16 -Compress)|Should -Be ($full|ConvertTo-Json -Depth 16 -Compress)
    }
    It 'shows missing source coverage without imputing zero observations or risk' {
        $partial.summary.presentModules|Should -Be 1
        $partial.summary.sourceCoverage|Should -Be 4.76
        $partial.summary.total|Should -Be 164
        $partial.summary.scope|Should -Be 'PartialSources'
        $partial.summary.collectSource|Should -Be 20
        $partial.summary.proposals|Should -Be 99
        $missing=@($partial.modules|Where-Object availability -eq 'Missing')
        $missing.Count|Should -Be 20
        foreach($m in $missing){$m.fail|Should -BeNullOrEmpty;$m.decisionCoverage|Should -BeNullOrEmpty;$m.criticalConfirmed|Should -BeNullOrEmpty;$m.sourceSha256|Should -BeNullOrEmpty;$m.collectSource|Should -Be 1}
    }
    It 'displays partial decisions separately from source coverage' {
        $partial.summary.decisionCoverage|Should -Be 70.62
        $partial.summary.passAmongDecided|Should -Be 71.68
        $partial.summary.criticalConfirmed|Should -Be 0
        $partial.summary.contextualAssociations|Should -Be 492
    }
    It 'reconciles proposed target counts and date arithmetic' {
        ($full.proposedTargets|Measure-Object count -Sum).Sum|Should -Be 597
        ($partial.proposedTargets|Measure-Object count -Sum).Sum|Should -Be 99
        ($full.proposedTargets|Where-Object {$_.queue -eq 'Remediate' -and $_.targetDays -eq 1}).count|Should -Be 51
        foreach($row in $full.proposedTargets){$row.dueDate|Should -Be ([datetime]'2026-12-31').AddDays($row.targetDays).ToString('yyyy-MM-dd')}
    }
    It 'does not assert compliance, trend, approval or execution' {
        $full.summary.complianceConclusion|Should -Be 'NotAssessed'
        $full.summary.trend|Should -Be 'NotAssessed'
        $full.summary.approval|Should -Be 'PendingHumanApproval'
        $full.summary.execution|Should -Be 'NotPerformed'
    }
    It 'represents null denominators as unavailable' {
        $p=New-ERFixture -Status NotApplicable
        $r=Get-ADExecutiveSummary @argsReport -EvidencePath @($p)
        $r.summary.decisionCoverage|Should -BeNullOrEmpty
        $r.summary.passAmongDecided|Should -BeNullOrEmpty
        $r.summary.proposals|Should -Be 20
    }
    It 'handles no proposals with all modules present and passing' {
        $policy=Get-Content $argsReport.RiskPolicyPath -Raw|ConvertFrom-Json -AsHashtable
        $paths=@(foreach($m in $policy.expectedModules.Keys){New-ERFixture -Module $m})
        $r=Get-ADExecutiveSummary @argsReport -EvidencePath $paths
        $r.summary.proposals|Should -Be 0
        $r.proposedTargets.Count|Should -Be 0
        $r.summary.decisionCoverage|Should -Be 100
        $o=Join-Path $TestDrive 'empty';Export-ADExecutiveSummary $r $o
        Get-Content (Join-Path $o 'executive.en.html') -Raw|Should -Match 'No proposals in this scope'
    }
    It 'does not copy subject, finding detail or raw identity fields to the output' {
        $p=New-ERFixture -Status Fail
        $r=Get-ADExecutiveSummary @argsReport -EvidencePath @($p)
        $o=Join-Path $TestDrive 'aggregate';Export-ADExecutiveSummary $r $o
        foreach($f in (Get-ChildItem $o -File)){(Get-Content $f.FullName -Raw)|Should -Not -Match 'alert\(1\)|<script|recommendationEn|findingId|subject'}
    }
    It 'rejects a mapping change between recomputed snapshots' {
        Mock Get-ADComplianceAssessment { [pscustomobject]@{mappingSha256='changed'} } -ModuleName ADIGT.ExecutiveReport
        {Get-ADExecutiveSummary @argsReport}|Should -Throw '*changed between assessments*'
    }
    It 'rejects empty and duplicate inputs' {
        {Get-ADExecutiveSummary @argsReport -EvidencePath @()}|Should -Throw
        {Get-ADExecutiveSummary @argsReport -EvidencePath @($dc,$dc)}|Should -Throw
    }
    It 'rejects malformed plan date' {{Get-ADExecutiveSummary @argsReport -PlanDate '2026-02-30'}|Should -Throw}
    It 'rejects non-fixture and missing completion marker' {
        $p=New-ERFixture;$d=Get-Content $p -Raw|ConvertFrom-Json -AsHashtable;$d.mode='AuthorizedLab';$d|ConvertTo-Json -Depth 64|Set-Content $p
        {Get-ADExecutiveSummary @argsReport -EvidencePath @($p)}|Should -Throw
        $p=New-ERFixture;Remove-Item (Join-Path (Split-Path $p -Parent) 'audit.jsonl')
        {Get-ADExecutiveSummary @argsReport -EvidencePath @($p)}|Should -Throw
    }
}
Describe 'Executive report export safety and presentation' {
    It 'exports five artifacts, local links and CSV rows without overwriting' {
        $out=Join-Path $TestDrive 'full'
        Export-ADExecutiveSummary $full $out
        @(Get-ChildItem $out -File).Count|Should -Be 5
        @(Import-Csv (Join-Path $out 'modules.csv')).Count|Should -Be 21
        $j=Get-Content (Join-Path $out 'executive.json') -Raw|ConvertFrom-Json
        $j.summary.total|Should -Be 1158
        $a=Get-Content (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json
        $a.event|Should -Be 'executive_report_export_complete';$a.status|Should -Be 'success';$a.proposals|Should -Be 597
        foreach($lang in @('en','pt-BR')){$h=Get-Content (Join-Path $out "executive.$lang.html") -Raw;$h|Should -Match 'Content-Security-Policy';$h|Should -Not -Match '<script';$h|Should -Match '597';$h|Should -Match 'modules.csv'}
        {Export-ADExecutiveSummary $full $out}|Should -Throw
    }
    It 'rejects network and missing parent destinations' {
        {Export-ADExecutiveSummary $full '//server/share/executive'}|Should -Throw
        {Export-ADExecutiveSummary $full (Join-Path $TestDrive 'missing/report')}|Should -Throw
    }
    It 'runs partial CLI without modifying original evidence or marker' {
        $marker=Join-Path (Split-Path $dc -Parent) 'audit.jsonl'
        $before=@(Get-FileHash -LiteralPath @($dc,$marker)|ForEach-Object Hash)
        $o=Join-Path $TestDrive 'cli'
        $r=& (Join-Path $root 'Get-ADExecutiveReport.ps1') -PlanDate '2026-12-31' -EvidencePath @($dc) -OutputDirectory $o
        $r.proposals|Should -Be 99
        $after=@(Get-FileHash -LiteralPath @($dc,$marker)|ForEach-Object Hash)
        ($before -join ',')|Should -Be ($after -join ',')
    }
}
