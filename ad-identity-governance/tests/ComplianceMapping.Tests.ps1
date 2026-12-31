BeforeAll {
    $root=Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'src/ADIGT.ComplianceMapping.psm1') -Force
    $map=Join-Path $root 'config/compliance-mapping.json'
    $risk=Join-Path $root 'config/risk-score.json'
    $all=Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $partial=Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @($dc)
    function New-CMTestEvidence {
        param([string]$Status,[string]$Module='dc-health',[string]$Subject='LAB-CM-TEST')
        $folder=Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $null=New-Item -ItemType Directory -Path $folder
        $r=[ordered]@{id='TEST-001';module=$Module;subject=$Subject;status=$Status;severity='High';detailEn='<script>alert(1)</script>';detailPt='Evidência';recommendationEn='Review';recommendationPt='Revisar'}
        $summary=[ordered]@{total=1;pass=[int]($Status -eq 'Pass');fail=[int]($Status -eq 'Fail');unknown=[int]($Status -eq 'Unknown');notApplicable=[int]($Status -eq 'NotApplicable');coverage=if($Status -eq 'NotApplicable'){$null}elseif($Status -eq 'Unknown'){0}else{100};passAmongDecided=if($Status -eq 'Pass'){100}elseif($Status -eq 'Fail'){0}else{$null}}
        [ordered]@{schemaVersion=1;mode='Fixture';domain='corp.example.com';summary=$summary;findings=@($r)}|ConvertTo-Json -Depth 8|Set-Content -LiteralPath (Join-Path $folder 'evidence.json')
        [ordered]@{event='fixture_export_complete';utc='2026-12-30T00:00:00Z';mode='Fixture';count=1;status='success'}|ConvertTo-Json -Compress|Set-Content -LiteralPath (Join-Path $folder 'audit.jsonl')
        Join-Path $folder 'evidence.json'
    }
    function New-CMTestPolicy {
        param([scriptblock]$Change)
        $obj=Get-Content -LiteralPath $map -Raw|ConvertFrom-Json -AsHashtable
        & $Change $obj
        $p=Join-Path $TestDrive 'catalog.json'
        $obj|ConvertTo-Json -Depth 10|Set-Content -LiteralPath $p
        $p
    }
}
Describe 'Full synthetic consolidation and lineage' {
    It 'reconciles the unique finding count separately from associations' {
        $all.summary.uniqueFindings|Should -Be 1158
        $all.summary.pass|Should -Be 493
        $all.summary.fail|Should -Be 302
        $all.summary.unknown|Should -Be 295
        $all.summary.notApplicable|Should -Be 68
        $all.summary.presentModules|Should -Be 21
        $all.summary.expectedModules|Should -Be 21
        $all.summary.candidateControls|Should -Be 24
        $all.summary.associations|Should -Be 3474
        $all.summary.decisionCoverage|Should -Be 72.94
        $all.summary.complianceConclusion|Should -Be NotAssessed
        $all.summary.scope|Should -Be AllExpectedSourcesPresent
        $all.summary.potentialGapControls|Should -Be 24
    }
    It 'has exactly three links per observation without status changes' {
        $groups=@($all.associations|Group-Object module,findingId)
        $groups.Count|Should -Be 1158
        @($groups|Where-Object Count -ne 3).Count|Should -Be 0
        foreach($g in $groups){
            @($g.Group.framework|Sort-Object -Unique).Count|Should -Be 3
            @($g.Group.status|Sort-Object -Unique).Count|Should -Be 1
        }
    }
    It 'does not convert Unknown or Pass into confirmed framework nonconformity' {
        @($all.associations|Where-Object {$_.status -ne 'Fail' -and $null -ne $_.priorityScore}).Count|Should -Be 0
        @($all.associations|Where-Object {$_.status -ne 'Unknown' -and $null -ne $_.evidencePriority}).Count|Should -Be 0
        @($all.associations|Where-Object basis -cne 'ModuleContextOnly').Count|Should -Be 0
        $all.summary.complianceConclusion|Should -Be NotAssessed
    }
    It 'retains actual catalog SHA256 and source completion hashes' {
        $all.mappingSha256|Should -Be (Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash.ToLowerInvariant()
        foreach($m in $all.moduleEvidence){
            $m.sourceSha256|Should -Match '^[a-f0-9]{64}$'
            $m.completionSha256|Should -Match '^[a-f0-9]{64}$'
            @($all.associations|Where-Object {$_.module -eq $m.module -and $_.sourceSha256 -ne $m.sourceSha256}).Count|Should -Be 0
        }
    }
    It 'provides one framework association per observation for <fw>' -ForEach @(
        @{fw='ISO';n=10},@{fw='NIST';n=5},@{fw='CIS';n=9}
    ) {
        $x=$all.frameworkSummary|Where-Object framework -ceq $fw
        $x.candidateControls|Should -Be $n
        $x.associationCount|Should -Be 1158
        $x.potentialGap|Should -Be $n
        @($all.associations|Where-Object framework -ceq $fw).Count|Should -Be 1158
    }
    It 'maps SoD to the specific ISO and NIST topics but contextual CIS role governance' {
        $r=$all.mappingRules|Where-Object module -ceq sod
        $r.controls|Should -Contain 'ISO:A.5.3'
        $r.controls|Should -Contain 'NIST:PR.AA-05'
        $r.controls|Should -Contain 'CIS:6.8'
        $r.rationaleEn|Should -Match 'contextual'
    }
    It 'preserves control aggregation totals and candidate semantics (<index>)' -ForEach @(0..23|ForEach-Object {@{index=$_}}) {
        $c=$all.controls[$index]
        $a=@($all.associations|Where-Object controlKey -ceq $c.controlKey)
        $c.total|Should -Be $a.Count
        $c.fail|Should -Be @($a|Where-Object status -ceq Fail).Count
        $c.unknown|Should -Be @($a|Where-Object status -ceq Unknown).Count
        $c.reviewStatus|Should -Be PotentialGap
        $c.sourceCoverage|Should -Be 100
    }
}
Describe 'Partial and synthetic edge cases' {
    It 'marks unprovided sources as missing instead of zero-risk' {
        $partial.summary.uniqueFindings|Should -Be 164
        $partial.summary.associations|Should -Be 492
        $partial.summary.presentModules|Should -Be 1
        $partial.summary.missingModules.Count|Should -Be 20
        $partial.summary.scope|Should -Be PartialSources
        $missing=@($partial.controls|Where-Object reviewStatus -ceq MissingSources)
        $missing.Count|Should -Be 21
        @($missing|Where-Object {$null -ne $_.total -or $null -ne $_.fail -or $null -ne $_.coverage}).Count|Should -Be 0
        foreach($c in $missing){$c.sourceCoverage|Should -Be 0}
    }
    It 'retains missing source flag even if a linked source has failures' {
        $c=$partial.controls|Where-Object controlKey -ceq 'NIST:PR.PS-01'
        $c.reviewStatus|Should -Be PotentialGap
        $c.missingModules.Count|Should -BeGreaterThan 0
        $c.fail|Should -Be 32
    }
    It 'classifies unknown-only supplied observations as evidence gap' {
        $x=Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @((New-CMTestEvidence Unknown))
        ($x.controls|Where-Object controlKey -ceq 'ISO:A.8.9').reviewStatus|Should -Be EvidenceGap
        ($x.controls|Where-Object controlKey -ceq 'ISO:A.8.9').fail|Should -Be 0
    }
    It 'never declares compliance on pass-only evidence' {
        $x=Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @((New-CMTestEvidence Pass 'sod'))
        ($x.controls|Where-Object controlKey -ceq 'ISO:A.5.3').reviewStatus|Should -Be PositiveObservationsOnly
        ($x.controls|Where-Object controlKey -ceq 'NIST:PR.AA-05').reviewStatus|Should -Be MissingSources
        $x.summary.complianceConclusion|Should -Be NotAssessed
    }
    It 'has no applicable decision on N/A-only evidence' {
        $x=Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @((New-CMTestEvidence NotApplicable 'sod'))
        $c=$x.controls|Where-Object controlKey -ceq 'ISO:A.5.3'
        $c.reviewStatus|Should -Be NoApplicableObservations
        $c.coverage|Should -BeNullOrEmpty
    }
    It 'rejects duplicate evidence module via the accepted risk reader' {
        {Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @($dc,$dc)}|Should -Throw '*Duplicate module*'
    }
    It 'rejects missing completion marker' {
        $p=New-CMTestEvidence Fail
        Remove-Item (Join-Path (Split-Path -Parent $p) 'audit.jsonl')
        {Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @($p)}|Should -Throw
    }
    It 'rejects non-fixture source' {
        $p=New-CMTestEvidence Fail
        $raw=Get-Content $p -Raw
        $raw.Replace('"Fixture"','"AuthorizedLab"')|Set-Content $p
        {Get-ADComplianceAssessment -MappingPath $map -RiskPolicyPath $risk -EvidencePath @($p)}|Should -Throw
    }
}
Describe 'Mapping catalog validation' {
    It 'rejects <name>' -ForEach @(
        @{name='wrong schema';change={param($x)$x.schemaVersion=2}},
        @{name='wrong mode';change={param($x)$x.mode='AuthorizedLab'}},
        @{name='incorrect domain';change={param($x)$x.domain='evil.example.net'}},
        @{name='false equivalence basis';change={param($x)$x.basis='Compliant'}},
        @{name='bad revision';change={param($x)$x.revision='unknown'}},
        @{name='unknown NIST version';change={param($x)$x.sources.NIST.version='NIST CSF 1.1'}},
        @{name='unapproved source URL';change={param($x)$x.sources.ISO.url='https://example.com'}},
        @{name='unknown control';change={param($x)$x.controls[0].id='A.8.99'}},
        @{name='wrong control key';change={param($x)$x.controls[0].key='ISO:wrong'}},
        @{name='blank label';change={param($x)$x.controls[0].labelPt=''}},
        @{name='duplicate control';change={param($x)$x.controls[1]=$x.controls[0]}},
        @{name='duplicate module';change={param($x)$x.mappings[1]=$x.mappings[0]}},
        @{name='unrecognized module';change={param($x)$x.mappings[0].module='invalid'}},
        @{name='unknown control association';change={param($x)$x.mappings[0].controls[0]='ISO:A.8.99'}},
        @{name='duplicate framework association';change={param($x)$x.mappings[0].controls[1]=$x.mappings[0].controls[0]}},
        @{name='missing module';change={param($x)$x.mappings=@($x.mappings[1..20])}},
        @{name='empty rationale';change={param($x)$x.mappings[0].rationaleEn=' '}},
        @{name='extra property';change={param($x)$x.extra='unexpected'}}
    ){
        $p=New-CMTestPolicy $change
        {Get-ADComplianceAssessment -MappingPath $p -RiskPolicyPath $risk -EvidencePath @($dc)}|Should -Throw
    }
    It 'rejects duplicate JSON object keys' {
        $p=Join-Path $TestDrive 'dupe.json'
        $raw=(Get-Content $map -Raw).Replace('"mode": "Fixture"','"mode": "Fixture", "mode": "Fixture"')
        $raw|Set-Content $p
        {Get-ADComplianceAssessment -MappingPath $p -RiskPolicyPath $risk -EvidencePath @($dc)}|Should -Throw '*Duplicate mapping JSON key*'
    }
    It 'rejects UNC mapping path before network access' {
        {Get-ADComplianceAssessment -MappingPath '\\server\share\catalog.json' -RiskPolicyPath $risk -EvidencePath @($dc)}|Should -Throw '*Local mapping file required*'
    }
}
Describe 'Exports and CLI' {
    It 'generates six artifacts with matching counts and explicit limitations' {
        $out=Join-Path $TestDrive 'full'
        Export-ADComplianceAssessment $all $out
        @(Get-ChildItem $out -File).Count|Should -Be 6
        @(Import-Csv (Join-Path $out 'finding-mapping.csv')).Count|Should -Be 3474
        @(Import-Csv (Join-Path $out 'control-summary.csv')).Count|Should -Be 24
        $j=Get-Content (Join-Path $out 'mapping.json') -Raw|ConvertFrom-Json
        $j.summary.complianceConclusion|Should -Be NotAssessed
        $j.associations.Count|Should -Be 3474
        $log=Get-Content (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json
        $log.event|Should -Be compliance_mapping_export_complete
        $log.count|Should -Be 1158
        $log.associations|Should -Be 3474
        (Get-Content (Join-Path $out 'mapping.en.html') -Raw)|Should -Match 'Not a compliance'
        (Get-Content (Join-Path $out 'mapping.pt-BR.html') -Raw)|Should -Match 'Não constitui conformidade'
        {Export-ADComplianceAssessment $all $out}|Should -Throw
    }
    It 'guards CSV formula prefixes, encodes mapping HTML and preserves JSON text' {
        $p=New-CMTestPolicy {param($x)$x.controls[0].labelEn='<script>alert(1)</script>'}
        $e=New-CMTestEvidence Fail 'dc-health' '=1+1'
        $x=Get-ADComplianceAssessment -MappingPath $p -RiskPolicyPath $risk -EvidencePath @($e)
        $out=Join-Path $TestDrive 'hostile'
        Export-ADComplianceAssessment $x $out
        $h=Get-Content (Join-Path $out 'mapping.en.html') -Raw
        $h|Should -Not -Match '<script>'
        $h|Should -Match '&lt;script&gt;'
        $csv=Import-Csv (Join-Path $out 'finding-mapping.csv')
        $csv[0].subject|Should -Be "'=1+1"
        (Get-Content (Join-Path $out 'mapping.json') -Raw|ConvertFrom-Json).associations[0].subject|Should -Be '=1+1'
    }
    It 'rejects nonexistent output parent' {
        {Export-ADComplianceAssessment $partial (Join-Path $TestDrive 'missing/sub')}|Should -Throw
    }
    It 'runs CLI with fixture evidence without AD modules' {
        $out=Join-Path $TestDrive 'cli'
        & (Join-Path $root 'Get-ADComplianceMapping.ps1') -EvidencePath @($dc) -OutputDirectory $out|Out-Null
        (Get-Content (Join-Path $out 'mapping.json') -Raw|ConvertFrom-Json).summary.uniqueFindings|Should -Be 164
    }
}
