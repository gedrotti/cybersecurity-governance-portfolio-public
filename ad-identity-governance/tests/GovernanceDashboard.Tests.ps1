#Requires -Version 7.5
BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.GovernanceDashboard.psm1') -Force
    $argsDashboard=@{MappingPath=(Join-Path $root 'config/compliance-mapping.json');RiskPolicyPath=(Join-Path $root 'config/risk-score.json');PlanDate='2026-12-31'}
    $full=Get-ADGovernanceDashboardData @argsDashboard
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $partial=Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($dc)
    function New-GDFixture {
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
Describe 'Dashboard aggregate model' {
    It 'identifies its version and accepted upstream method' {
        $full.method|Should -Be 'GovernanceDashboard-v1'
        $full.executiveMethod|Should -Be 'ExecutiveSnapshot-v1'
        $full.mode|Should -Be 'Fixture'
    }
    It 'preserves source counts and denominators' {
        $full.summary.expectedModules|Should -Be 21
        $full.summary.presentModules|Should -Be 21
        $full.summary.total|Should -Be 1158
        $full.summary.sourceCoverage|Should -Be 100
        $full.summary.decisionCoverage|Should -Be 72.94
        $full.summary.passAmongDecided|Should -Be 62.01
        $full.summary.decided|Should -Be 795
        $full.summary.applicable|Should -Be 1090
    }
    It 'keeps observations, proposals and contextual associations distinct' {
        $full.summary.pass|Should -Be 493
        $full.summary.fail|Should -Be 302
        $full.summary.unknown|Should -Be 295
        $full.summary.notApplicable|Should -Be 68
        $full.summary.proposals|Should -Be 597
        $full.summary.contextualAssociations|Should -Be 3474
        $full.summary.candidateControls|Should -Be 24
    }
    It 'preserves severity pairs and queue totals' {
        ($full.severity.confirmed -join ',')|Should -Be '51,176,73,2'
        ($full.severity.unknown -join ',')|Should -Be '15,63,217,0'
        $full.summary.remediate|Should -Be 302
        $full.summary.investigate|Should -Be 295
        $full.summary.collectSource|Should -Be 0
    }
    It 'retains all module rows and missing-source nulls in the partial scenario' {
        $partial.modules.Count|Should -Be 21
        $partial.summary.presentModules|Should -Be 1
        $partial.summary.sourceCoverage|Should -Be 4.76
        $partial.summary.decisionCoverage|Should -Be 70.62
        $partial.summary.proposals|Should -Be 99
        $partial.summary.collectSource|Should -Be 20
        $missing=@($partial.modules|Where-Object availability -eq Missing)
        $missing.Count|Should -Be 20
        foreach($m in $missing){$m.fail|Should -BeNullOrEmpty;$m.decisionCoverage|Should -BeNullOrEmpty;$m.criticalConfirmed|Should -BeNullOrEmpty;$m.sourceSha256|Should -BeNullOrEmpty}
    }
    It 'retains mapping revision and source fingerprints' {
        $full.mappingSha256|Should -Match '^[a-f0-9]{64}$'
        foreach($m in $full.modules){$m.sourceSha256|Should -Match '^[a-f0-9]{64}$';$m.completionSha256|Should -Match '^[a-f0-9]{64}$'}
    }
    It 'is deterministic for identical original evidence' {
        $again=Get-ADGovernanceDashboardData @argsDashboard
        ($again|ConvertTo-Json -Depth 16 -Compress)|Should -Be ($full|ConvertTo-Json -Depth 16 -Compress)
    }
    It 'keeps zero denominators N/A instead of showing a percentage' {
        $p=New-GDFixture -Status NotApplicable
        $r=Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($p)
        $r.summary.decisionCoverage|Should -BeNullOrEmpty
        $r.summary.passAmongDecided|Should -BeNullOrEmpty
        $out=Join-Path $TestDrive 'zero';Export-ADGovernanceDashboard $r $out
        Get-Content (Join-Path $out 'dashboard.en.html') -Raw|Should -Match "data-metric='decisionCoverage'.*?<strong>N/A</strong>"
    }
    It 'renders a zero proposal queue without divide-by-zero' {
        $policy=Get-Content $argsDashboard.RiskPolicyPath -Raw|ConvertFrom-Json -AsHashtable
        $paths=@(foreach($m in $policy.expectedModules.Keys){New-GDFixture -Module $m})
        $r=Get-ADGovernanceDashboardData @argsDashboard -EvidencePath $paths
        $r.summary.proposals|Should -Be 0
        $out=Join-Path $TestDrive 'no-proposals';Export-ADGovernanceDashboard $r $out
        $h=Get-Content (Join-Path $out 'dashboard.en.html') -Raw
        $h|Should -Match 'No proposals in this scope'
        $h|Should -Not -Match 'width:(?:NaN|Infinity)%'
    }
    It 'does not assert compliance or trends, approval or execution' {
        $full.summary.complianceConclusion|Should -Be 'NotAssessed'
        $full.summary.trend|Should -Be 'NotAssessed'
        $full.summary.approval|Should -Be 'PendingHumanApproval'
        $full.summary.execution|Should -Be 'NotPerformed'
    }
    It 'rejects inconsistent upstream aggregate' {
        Mock Get-ADExecutiveSummary { [pscustomobject]@{mode='Fixture';domain='corp.example.com';method='ExecutiveSnapshot-v1';modules=@();summary=@{expectedModules=21}} } -ModuleName ADIGT.GovernanceDashboard
        {Get-ADGovernanceDashboardData @argsDashboard}|Should -Throw '*reconciliation*'
    }
    It 'rejects duplicates, empty source lists and invalid dates' {
        {Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($dc,$dc)}|Should -Throw
        {Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @()}|Should -Throw
        {Get-ADGovernanceDashboardData @argsDashboard -PlanDate '2026-02-30'}|Should -Throw
    }
    It 'rejects non-fixture input and absent completion marker' {
        $p=New-GDFixture;$d=Get-Content $p -Raw|ConvertFrom-Json -AsHashtable;$d.mode='AuthorizedLab';$d|ConvertTo-Json -Depth 64|Set-Content $p
        {Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($p)}|Should -Throw
        $p=New-GDFixture;Remove-Item (Join-Path (Split-Path $p -Parent) 'audit.jsonl')
        {Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($p)}|Should -Throw
    }
}
Describe 'Bilingual offline output and safety' {
    It 'writes five artifacts, 21 CSV rows and completion marker' {
        $o=Join-Path $TestDrive 'full';Export-ADGovernanceDashboard $full $o
        @(Get-ChildItem $o -File).Count|Should -Be 5
        @(Import-Csv (Join-Path $o 'modules.csv')).Count|Should -Be 21
        $j=Get-Content (Join-Path $o 'dashboard.json') -Raw|ConvertFrom-Json
        $j.summary.proposals|Should -Be 597
        $a=Get-Content (Join-Path $o 'audit.jsonl') -Raw|ConvertFrom-Json
        $a.event|Should -Be 'governance_dashboard_export_complete'
        $a.status|Should -Be 'success';$a.proposals|Should -Be 597
        {Export-ADGovernanceDashboard $full $o}|Should -Throw
    }
    It 'has localized percent formatting and local radio filters without JavaScript' {
        $o=Join-Path $TestDrive 'bilingual';Export-ADGovernanceDashboard $partial $o
        foreach($lang in @('en','pt-BR')){
            $h=Get-Content (Join-Path $o "dashboard.$lang.html") -Raw
            $h|Should -Match 'filter-all';$h|Should -Match 'filter-present';$h|Should -Match 'filter-missing'
            $h|Should -Match 'Content-Security-Policy';$h|Should -Not -Match '<script'
            $h|Should -Match 'dashboard.json';$h|Should -Match 'modules.csv'
        }
        (Get-Content (Join-Path $o 'dashboard.en.html') -Raw)|Should -Match '4\.76%'
        (Get-Content (Join-Path $o 'dashboard.pt-BR.html') -Raw)|Should -Match '4,76%'
    }
    It 'does not export raw identities or injected subject content' {
        $p=New-GDFixture -Status Fail
        $r=Get-ADGovernanceDashboardData @argsDashboard -EvidencePath @($p)
        $o=Join-Path $TestDrive 'aggregate';Export-ADGovernanceDashboard $r $o
        foreach($f in (Get-ChildItem $o -File)){(Get-Content $f.FullName -Raw)|Should -Not -Match 'alert\(1\)|<script|recommendationEn|findingId|subject'}
    }
    It 'rejects remote and missing parent output paths' {
        {Export-ADGovernanceDashboard $full '//server/share/dashboard'}|Should -Throw
        {Export-ADGovernanceDashboard $full (Join-Path $TestDrive 'missing/report')}|Should -Throw
    }
    It 'rejects an unexpected model' {
        $o=Join-Path $TestDrive 'wrong'
        {Export-ADGovernanceDashboard ([pscustomobject]@{mode='AuthorizedLab';domain='corp.example.com';method='GovernanceDashboard-v1'}) $o}|Should -Throw
        Test-Path $o|Should -BeFalse
    }
    It 'runs partial CLI without modifying input or marker' {
        $marker=Join-Path (Split-Path $dc -Parent) 'audit.jsonl'
        $before=@(Get-FileHash -LiteralPath @($dc,$marker)|ForEach-Object Hash)
        $o=Join-Path $TestDrive 'cli'
        $r=& (Join-Path $root 'Get-ADGovernanceDashboard.ps1') -PlanDate '2026-12-31' -EvidencePath @($dc) -OutputDirectory $o
        $r.proposals|Should -Be 99
        $after=@(Get-FileHash -LiteralPath @($dc,$marker)|ForEach-Object Hash)
        ($before -join ',')|Should -Be ($after -join ',')
    }
}
