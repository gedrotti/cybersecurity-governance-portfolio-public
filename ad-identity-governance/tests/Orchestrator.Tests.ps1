BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.Orchestrator.psm1') -Force
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $fullPaths=@((Get-Content (Join-Path $root 'config/risk-score.json') -Raw|ConvertFrom-Json -AsHashtable).expectedModules.Values|ForEach-Object {Join-Path $root $_})
    $partial=Join-Path $TestDrive 'partial'
    $full=Join-Path $TestDrive 'full'
    $null=Invoke-ADIGTAuditRun -OutputDirectory $partial -AuditDate 2026-12-31 -Module dc-health
    $null=Invoke-ADIGTAuditRun -OutputDirectory $full -AuditDate 2026-12-31 -BaselineEvidencePath $fullPaths -BaselineDate 2026-12-30
    function Read-J($p){Get-Content -LiteralPath $p -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
    $r=Read-J (Join-Path $partial 'run.json');$f=Read-J (Join-Path $full 'run.json')
}
Describe 'Executed orchestration and reconciled artifacts' {
    It 'runs all 28 stages with an explicit full baseline' {
        $f.status|Should -Be 'Succeeded'
        $f.stages.Count|Should -Be 28
        @($f.stages|Where-Object status -ceq 'Succeeded').Count|Should -Be 28
        $f.summary.presentModules|Should -Be 21;$f.summary.total|Should -Be 1158;$f.summary.proposals|Should -Be 597
    }
    It 'runs exactly the selected source and six downstream stages without baseline' {
        $r.summary.total|Should -Be 164;$r.summary.presentModules|Should -Be 1;$r.summary.proposals|Should -Be 99
        @($r.stages|Where-Object status -ceq 'Succeeded').Count|Should -Be 7
        @($r.stages|Where-Object status -ceq 'Skipped').Count|Should -Be 21
        ($r.stages|Where-Object name -ceq 'comparison').reason|Should -Be 'NoBaseline'
        Test-Path (Join-Path $partial 'derived/comparison')|Should -BeFalse
    }
    It 'preserves all source statuses and explicitly records missing sources' {
        $r.summary.missingModules.Count|Should -Be 20
        $f.summary.pass|Should -Be 493;$f.summary.fail|Should -Be 302;$f.summary.unknown|Should -Be 295;$f.summary.notApplicable|Should -Be 68
    }
    It 'records result manifest and last success marker with verified digest' {
        foreach($p in @($partial,$full)){
            $a=Read-J (Join-Path $p 'audit.jsonl')
            $a.status|Should -Be 'success'
            $a.event|Should -Be 'governance_audit_run_complete'
            $a.runSha256|Should -BeExactly ((Get-FileHash (Join-Path $p 'run.json')).Hash.ToLowerInvariant())
        }
    }
    It 'lists exact file inventory with byte size and hash' {
        foreach($pair in @(@($partial,$r),@($full,$f))){
            $p=$pair[0];$m=$pair[1]
            $m.files.Count|Should -Be (@(Get-ChildItem $p -File -Recurse).Count-2)
            foreach($row in $m.files){
                $file=Get-Item -LiteralPath (Join-Path $p $row.path)
                if($file.Length -ne $row.bytes -or (Get-FileHash $file.FullName).Hash.ToLowerInvariant() -cne $row.sha256){throw "File inventory mismatch: $($row.path)"}
            }
        }
    }
    It 'reconciles risk and dashboard from newly generated source' {
        $risk=Read-J (Join-Path $partial 'derived/risk/risk.json')
        $dash=Read-J (Join-Path $partial 'derived/dashboard/dashboard.json')
        $actual=(Get-FileHash (Join-Path $partial 'sources/dc-health/evidence.json')).Hash.ToLowerInvariant()
        ($risk.modules|Where-Object module -ceq 'dc-health').sourceSha256|Should -BeExactly $actual
        ($dash.modules|Where-Object module -ceq 'dc-health').sourceSha256|Should -BeExactly $actual
        $dash.summary.total|Should -Be $risk.summary.total
    }
    It 'reconciles comparison against explicit baseline and newly generated sources' {
        $c=Read-J (Join-Path $full 'derived/comparison/comparison.json')
        $c.baselineDate|Should -Be '2026-12-30';$c.currentDate|Should -Be '2026-12-31'
        $c.summary.matched|Should -Be 1158
        $c.summary.matchedFailDelta|Should -Be 0
        $f.summary.comparison|Should -Be 'Completed'
    }
    It 'archives the exact generated source bytes' {
        $z=[IO.Compression.ZipFile]::OpenRead((Join-Path $partial 'derived/archive/evidence.zip'))
        try{
            $s=$z.GetEntry('sources/dc-health/evidence.json').Open();$m=[IO.MemoryStream]::new()
            try{$s.CopyTo($m);[Linq.Enumerable]::SequenceEqual[byte]($m.ToArray(),[IO.File]::ReadAllBytes((Join-Path $partial 'sources/dc-health/evidence.json')))|Should -BeTrue}finally{$m.Dispose();$s.Dispose()}
        }finally{$z.Dispose()}
    }
    It 'records no operational execution or compliance conclusion' {$f.execution|Should -Be 'NotPerformed';$f.complianceConclusion|Should -Be 'NotAssessed';$f.mode|Should -Be 'Fixture'}
    It 'has no live server or authorization parameters' {
        $p=(Get-Command (Join-Path $root 'Invoke-ADGovernanceAudit.ps1')).Parameters.Keys
        $p|Should -Not -Contain 'AuthorizeLabRead';$p|Should -Not -Contain 'Server';$p|Should -Not -Contain 'PolicyPath'
    }
}
Describe 'Fail closed and scope checks' {
    It 'rejects unknown and duplicate modules before writing output' {
        $p=Join-Path $TestDrive 'invalid'
        {Invoke-ADIGTAuditRun -Module '../invalid' -AuditDate 2026-12-31 -OutputDirectory $p}|Should -Throw '*Unknown or duplicate*'
        {Invoke-ADIGTAuditRun -Module @('dc-health','dc-health') -AuditDate 2026-12-31 -OutputDirectory $p}|Should -Throw
        Test-Path $p|Should -BeFalse
    }
    It 'rejects missing baseline date or missing evidence' {
        $p=Join-Path $TestDrive 'invalid-baseline'
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -OutputDirectory $p -BaselineEvidencePath $dc}|Should -Throw '*provided together*'
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -OutputDirectory $p -BaselineDate 2026-12-30}|Should -Throw
        Test-Path $p|Should -BeFalse
    }
    It 'rejects invalid and reversed dates' {
        $p=Join-Path $TestDrive 'bad-date'
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-02-30 -OutputDirectory $p}|Should -Throw
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -BaselineEvidencePath $dc -BaselineDate 2026-12-31 -OutputDirectory $p}|Should -Throw
        Test-Path $p|Should -BeFalse
    }
    It 'rejects pre-existing output without changing its manifest' {
        $hash=(Get-FileHash (Join-Path $partial 'run.json')).Hash
        {Invoke-ADIGTAuditRun -OutputDirectory $partial -AuditDate 2026-12-31 -Module dc-health}|Should -Throw
        (Get-FileHash (Join-Path $partial 'run.json')).Hash|Should -BeExactly $hash
    }
    It 'rejects nonlocal output and missing parent' {
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -OutputDirectory '//example.invalid/share'}|Should -Throw
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -OutputDirectory (Join-Path $TestDrive 'absent/out')}|Should -Throw
    }
    It 'rejects invalid baseline before executing modules' {
        $p=Join-Path $TestDrive 'missing-baseline'
        {Invoke-ADIGTAuditRun -Module dc-health -AuditDate 2026-12-31 -BaselineEvidencePath (Join-Path $TestDrive 'nonexistent.json') -BaselineDate 2026-12-30 -OutputDirectory $p}|Should -Throw
        Test-Path $p|Should -BeFalse
    }
    It 'stops on source failure and blocks downstream work with no success marker' {
        Mock -ModuleName ADIGT.Orchestrator Invoke-GAScript {throw 'Injected source failure'}
        $p=Join-Path $TestDrive 'failed-source'
        {Invoke-ADIGTAuditRun -OutputDirectory $p -AuditDate 2026-12-31 -Module dc-health}|Should -Throw '*Injected source failure*'
        $run=Read-J (Join-Path $p 'run.json')
        $run.status|Should -Be 'Failed';$run.error|Should -Be 'dc-health'
        ($run.stages|Where-Object name -ceq 'dc-health').status|Should -Be 'Failed'
        ($run.stages|Where-Object name -ceq 'risk').status|Should -Be 'Blocked'
        Test-Path (Join-Path $p 'audit.jsonl')|Should -BeFalse
        Should -Invoke -ModuleName ADIGT.Orchestrator Invoke-GAScript -Exactly -Times 1
    }
    It 'stops when a child reports success but has no valid evidence' {
        Mock -ModuleName ADIGT.Orchestrator Invoke-GAScript {param($ScriptName,$Arguments) $null=New-Item -ItemType Directory -Path $Arguments.OutputDirectory}
        $p=Join-Path $TestDrive 'missing-artifact'
        {Invoke-ADIGTAuditRun -OutputDirectory $p -AuditDate 2026-12-31 -Module dc-health}|Should -Throw
        (Read-J (Join-Path $p 'run.json')).status|Should -Be 'Failed'
        Test-Path (Join-Path $p 'audit.jsonl')|Should -BeFalse
    }
    It 'blocks downstream when a derived stage fails' {
        Mock -ModuleName ADIGT.Orchestrator Invoke-GAScript {param($ScriptName,$Arguments) throw 'Injected risk failure'} -ParameterFilter {$ScriptName -ceq 'Get-ADRiskScore.ps1'}
        $p=Join-Path $TestDrive 'failed-risk'
        {Invoke-ADIGTAuditRun -OutputDirectory $p -AuditDate 2026-12-31 -Module dc-health}|Should -Throw '*Injected risk failure*'
        $run=Read-J (Join-Path $p 'run.json')
        ($run.stages|Where-Object name -ceq 'dc-health').status|Should -Be 'Succeeded'
        ($run.stages|Where-Object name -ceq 'risk').status|Should -Be 'Failed'
        ($run.stages|Where-Object name -ceq 'archive').status|Should -Be 'Blocked'
        Test-Path (Join-Path $p 'audit.jsonl')|Should -BeFalse
    }
    It 'executes CLI in fixture mode and preserves original checked-in evidence' {
        $hash=(Get-FileHash $dc).Hash;$p=Join-Path $TestDrive 'cli'
        $x=& (Join-Path $root 'Invoke-ADGovernanceAudit.ps1') -OutputDirectory $p -Module dc-health -AuditDate 2026-12-31
        $x.total|Should -Be 164
        (Get-FileHash $dc).Hash|Should -BeExactly $hash
        Test-Path (Join-Path $p 'audit.jsonl')|Should -BeTrue
    }
}
