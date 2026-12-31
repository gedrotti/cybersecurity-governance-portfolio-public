BeforeAll {
    $root=Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'src/ADIGT.RiskScore.psm1') -Force
    $policyPath=Join-Path $root 'config/risk-score.json'
    $policy=Read-RiskPolicy $policyPath
    $paths=@(Get-RiskDemoPath $root)
    $all=Get-RiskAssessment $policy $paths
    function New-TestRow([string]$Id,[string]$Status,[string]$Severity,[string]$Module='dc-health') {
        [ordered]@{id=$Id;module=$Module;subject='LAB-TEST';status=$Status;severity=$Severity;detailEn='Synthetic evidence';detailPt='Evidência fictícia';recommendationEn='Review';recommendationPt='Revisar'}
    }
    function New-TestEvidence([object[]]$Rows,[string]$Name='test.json') {
        $pass=@($Rows|Where-Object status -eq Pass).Count
        $fail=@($Rows|Where-Object status -eq Fail).Count
        $unknown=@($Rows|Where-Object status -eq Unknown).Count
        $na=@($Rows|Where-Object status -eq NotApplicable).Count
        $a=$pass+$fail+$unknown;$d=$pass+$fail
        $payload=[ordered]@{schemaVersion=1;mode='Fixture';domain='corp.example.com';summary=[ordered]@{total=$Rows.Count;pass=$pass;fail=$fail;unknown=$unknown;notApplicable=$na;coverage=if($a){[math]::Round(100.0*$d/$a,2)}else{$null};passAmongDecided=if($d){[math]::Round(100.0*$pass/$d,2)}else{$null}};findings=$Rows}
        $dir=Join-Path $TestDrive ([IO.Path]::GetFileNameWithoutExtension($Name));$null=New-Item -ItemType Directory -Path $dir -Force
        $p=Join-Path $dir $Name
        [ordered]@{event='fixture_export_complete';utc='2026-12-30T00:00:00Z';mode='Fixture';count=$Rows.Count;status='success'} | ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $dir 'audit.jsonl')
        $payload|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $p -Encoding utf8
        $p
    }
    function Update-TestEvidence([string]$Path,[scriptblock]$Edit){
        $obj=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
        & $Edit $obj
        $obj|ConvertTo-Json -Depth 10|Set-Content -LiteralPath $Path -Encoding utf8
    }
}
Describe 'Risk scoring full repository integration' {
    It 'loads all 21 audit modules, without the foundation demonstration' {
        $paths.Count | Should -Be 21
        $all.summary.presentModules | Should -Be 21
        $all.summary.expectedModules | Should -Be 21
        $all.summary.scope | Should -Be 'AllExpectedSourcesPresent'
        $all.summary.sourceCoverage | Should -Be 100
        $all.summary.missingModules.Count | Should -Be 0
        $all.modules.module | Should -Not -Contain 'foundation-demo'
    }
    It 'recomputes reconciled status counts from all sample files' {
        $all.summary.total | Should -Be 1158
        $all.summary.pass | Should -Be 493
        $all.summary.fail | Should -Be 302
        $all.summary.unknown | Should -Be 295
        $all.summary.notApplicable | Should -Be 68
        $all.summary.coverage | Should -Be 72.94
        $all.summary.confirmedPoints | Should -Be 880
        $all.summary.weightedConfirmedIndex | Should -Be 40.67
        $all.summary.weightedPotentialCeiling | Should -Be 72.23
        $all.summary.observedLower | Should -Be 20.18
        $all.summary.observedUpper | Should -Be 47.25
        $all.summary.maxConfirmedPriority | Should -Be 100
        $all.summary.failBySeverity.Critical|Should -Be 51
    }
    It 'preserves all source rows and separates priority queues' {
        $all.findings.Count|Should -Be 1158
        $all.confirmedRisks.Count|Should -Be 302
        $all.evidenceGaps.Count|Should -Be 295
        @($all.confirmedRisks|Where-Object status -ne Fail).Count|Should -Be 0
        @($all.evidenceGaps|Where-Object {$_.status -ne 'Unknown' -or $null -ne $_.priorityScore}).Count|Should -Be 0
        @($all.findings|Where-Object {$_.status -in 'Pass','NotApplicable' -and ($null -ne $_.priorityScore -or $null -ne $_.evidencePriority)}).Count|Should -Be 0
    }
    It 'sorts confirmed risks and evidence gaps independently' {
        $all.confirmedRisks[0].priorityScore|Should -Be 100
        $all.confirmedRisks[-1].priorityScore|Should -Be 25
        for($i=1;$i -lt $all.confirmedRisks.Count;$i++){($all.confirmedRisks[$i-1].priorityScore -ge $all.confirmedRisks[$i].priorityScore)|Should -BeTrue}
        for($i=1;$i -lt $all.evidenceGaps.Count;$i++){($all.evidenceGaps[$i-1].evidencePriority -ge $all.evidenceGaps[$i].evidencePriority)|Should -BeTrue}
    }
    It 'matches actual SHA256 for every source and its findings' {
        foreach($path in $paths){
            $d=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
            $module=$d.findings[0].module
            $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
            ($all.modules|Where-Object module -eq $module).sourceSha256|Should -Be $hash
            $marker=Join-Path (Split-Path -Parent $path) 'audit.jsonl'
            ($all.modules|Where-Object module -eq $module).completionSha256|Should -Be (Get-FileHash -LiteralPath $marker -Algorithm SHA256).Hash.ToLowerInvariant()
            @($all.findings|Where-Object {$_.module -eq $module -and $_.sourceSha256 -ne $hash}).Count|Should -Be 0
        }
    }
    It 'does not change totals or tie ordering when input order is reversed' {
        $reverse=$paths.Clone();[array]::Reverse($reverse)
        $a=Get-RiskAssessment $policy $reverse
        ($a.confirmedRisks|ForEach-Object {"$($_.module):$($_.id)"}) -join '|'|Should -Be (($all.confirmedRisks|ForEach-Object {"$($_.module):$($_.id)"}) -join '|')
        $a.summary.confirmedPoints|Should -Be $all.summary.confirmedPoints
    }
    It 'reports each module without adding its counts twice (<index>)' -ForEach @(0..20|ForEach-Object {@{index=$_}}) {
        $source=Get-Content -LiteralPath $paths[$index] -Raw|ConvertFrom-Json
        $m=$all.modules|Where-Object module -eq $source.findings[0].module
        $m.total|Should -Be $source.summary.total
        $m.fail|Should -Be $source.summary.fail
        $m.unknown|Should -Be $source.summary.unknown
        $m.coverage|Should -Be $source.summary.coverage
    }
}
Describe 'Risk math and incomplete scope' {
    It 'maps <severity> to <score> with baseline weights' -ForEach @(
        @{severity='Critical';score=100},@{severity='High';score=75},@{severity='Medium';score=50},@{severity='Low';score=25}
    ) {
        $p=New-TestEvidence @((New-TestRow 'A' Fail $severity))
        $a=Get-RiskAssessment $policy @($p)
        $a.confirmedRisks[0].priorityScore|Should -Be $score
        $a.summary.observedLower|Should -Be $score
        $a.summary.observedUpper|Should -Be $score
        $a.summary.maxConfirmedPriority|Should -Be $score
    }
    It 'handles all-unknown without suggesting either low risk or complete coverage' {
        $a=Get-RiskAssessment $policy @((New-TestEvidence @((New-TestRow A Unknown Low))))
        $a.summary.coverage | Should -Be 0
        $a.summary.observedLower|Should -Be 0
        $a.summary.observedUpper|Should -Be 100
        $a.summary.maxConfirmedPriority|Should -BeNullOrEmpty
        $a.evidenceGaps[0].priorityScore|Should -BeNullOrEmpty
        $a.evidenceGaps[0].evidencePriority|Should -Be 25
    }
    It 'returns N/A when no findings are applicable' {
        $a=Get-RiskAssessment $policy @((New-TestEvidence @((New-TestRow A NotApplicable Low))))
        $a.summary.coverage|Should -BeNullOrEmpty
        $a.summary.observedLower|Should -BeNullOrEmpty
        $a.summary.observedUpper|Should -BeNullOrEmpty
        $a.summary.maxConfirmedPriority|Should -BeNullOrEmpty
    }
    It 'returns 0 exposure for pass-only input without declaring global safety' {
        $a=Get-RiskAssessment $policy @((New-TestEvidence @((New-TestRow A Pass Low))))
        $a.summary.observedLower|Should -Be 0
        $a.summary.observedUpper|Should -Be 0
        $a.summary.scope|Should -Be PartialSources
        $a.summary.sourceCoverage|Should -Be 4.76
        $a.summary.missingModules.Count|Should -Be 20
        @($a.modules|Where-Object availability -eq Missing).Count|Should -Be 20
        ($a.modules|Where-Object availability -eq Missing)[0].total|Should -BeNullOrEmpty
    }
    It 'excludes NotApplicable and bounds unknown conservatively' {
        $rows=@((New-TestRow A Fail High),(New-TestRow B Pass Low),(New-TestRow C Unknown Low),(New-TestRow D NotApplicable Critical))
        $a=Get-RiskAssessment $policy @((New-TestEvidence $rows))
        $a.summary.confirmedPoints|Should -Be 3
        $a.summary.observedLower|Should -Be 25
        $a.summary.observedUpper|Should -Be 58.33
        $a.summary.coverage|Should -Be 66.67
    }
    It 'allows configured weights while keeping severity order' {
        $p=Read-RiskPolicy $policyPath
        $p.severityWeights.High=2
        $p.severityWeights.Medium=1
        $p.severityWeights.Low=0
        {Get-RiskAssessment $p $paths}|Should -Throw
        $p.severityWeights=[ordered]@{Critical=100;High=80;Medium=40;Low=10}
        $a=Get-RiskAssessment $p @((New-TestEvidence @((New-TestRow A Fail High))))
        $a.confirmedRisks[0].priorityScore|Should -Be 80
    }
    It 'allows identical IDs from different modules without collision' {
        $a=New-TestEvidence @((New-TestRow A Fail Critical)) 'a.json'
        $b=New-TestEvidence @((New-TestRow A Fail High 'gpo-audit')) 'b.json'
        (Get-RiskAssessment $policy @($a,$b)).summary.fail|Should -Be 2
    }
}
Describe 'Evidence and policy validation' {
    It 'rejects <name>' -ForEach @(
        @{name='wrong scope';edit={param($x)$x.mode='AuthorizedLab'}},
        @{name='foreign domain';edit={param($x)$x.domain='lab.example.net'}},
        @{name='schema version';edit={param($x)$x.schemaVersion=2}},
        @{name='string schema version';edit={param($x)$x.schemaVersion='1'}},
        @{name='forged count';edit={param($x)$x.summary.fail=99}},
        @{name='forged coverage';edit={param($x)$x.summary.coverage=1}},
        @{name='string count';edit={param($x)$x.summary.fail='1'}},
        @{name='unknown module';edit={param($x)$x.findings[0].module='unapproved'}},
        @{name='foundation demo';edit={param($x)$x.findings[0].module='foundation-demo'}},
        @{name='status typo';edit={param($x)$x.findings[0].status='fail'}},
        @{name='invalid severity';edit={param($x)$x.findings[0].severity='Extreme'}},
        @{name='missing ID';edit={param($x)$null=$x.findings[0].Remove('id')}},
        @{name='blank subject';edit={param($x)$x.findings[0].subject=' '}},
        @{name='null detail';edit={param($x)$x.findings[0].detailEn=$null}},
        @{name='numeric subject';edit={param($x)$x.findings[0].subject=7}},
        @{name='extra envelope field';edit={param($x)$x.extra='not allowed'}}
    ) {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        Update-TestEvidence $p $edit
        {Get-RiskAssessment $policy @($p)}|Should -Throw
    }
    It 'rejects duplicate IDs, including case variants' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical),(New-TestRow a Fail High))
        {Get-RiskAssessment $policy @($p)}|Should -Throw '*Duplicate finding ID*'
    }
    It 'rejects mixed modules in one file' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical),(New-TestRow B Fail High 'gpo-audit'))
        {Get-RiskAssessment $policy @($p)}|Should -Throw '*Mixed modules*'
    }
    It 'rejects duplicate sources and repeated module snapshots' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical)) 'a.json'
        $q=New-TestEvidence @((New-TestRow B Fail High)) 'b.json'
        {Get-RiskAssessment $policy @($p,$p)}|Should -Throw '*Duplicate module*'
        {Get-RiskAssessment $policy @($p,$q)}|Should -Throw '*Duplicate module*'
    }
    It 'rejects an empty source and missing input paths' {
        $p=New-TestEvidence @()
        {Get-RiskAssessment $policy @($p)}|Should -Throw
        {Get-RiskAssessment $policy @()}|Should -Throw
        {Get-RiskAssessment $policy @((Join-Path $TestDrive 'missing.json'))}|Should -Throw
    }
    It 'rejects duplicate JSON keys rather than silently accepting the last value' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        $raw=Get-Content -LiteralPath $p -Raw
        $raw=$raw.Replace('"mode": "Fixture"','"mode": "Fixture", "mode": "Fixture"')
        $raw|Set-Content -LiteralPath $p
        {Get-RiskAssessment $policy @($p)}|Should -Throw '*Duplicate JSON object key*'
    }
    It 'rejects malformed JSON and invalid UTF8' {
        $p=Join-Path $TestDrive 'invalid.json'
        '{bad'|Set-Content -LiteralPath $p
        {Get-RiskAssessment $policy @($p)}|Should -Throw
        [IO.File]::WriteAllBytes($p,[byte[]]@(255,255,255))
        {Get-RiskAssessment $policy @($p)}|Should -Throw
    }
    It 'rejects non-local UNC path before attempting a read' {
        {Get-RiskAssessment $policy @('\\server\share\evidence.json')}|Should -Throw '*Local file required*'
    }
    It 'rejects missing source completion marker' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        Remove-Item -LiteralPath (Join-Path (Split-Path -Parent $p) 'audit.jsonl')
        {Get-RiskAssessment $policy @($p)}|Should -Throw
    }
    It 'rejects mismatched completion marker count' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        $marker=Join-Path (Split-Path -Parent $p) 'audit.jsonl'
        Update-TestEvidence $marker {param($x)$x.count=0}
        {Get-RiskAssessment $policy @($p)}|Should -Throw '*Invalid or incomplete source export marker*'
    }
    It 'rejects incomplete completion marker status' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        $marker=Join-Path (Split-Path -Parent $p) 'audit.jsonl'
        Update-TestEvidence $marker {param($x)$x.status='failure'}
        {Get-RiskAssessment $policy @($p)}|Should -Throw
    }
    It 'rejects manipulated policy <name>' -ForEach @(
        @{name='scope';edit={param($x)$x.mode='AuthorizedLab'}},
        @{name='severity tie';edit={param($x)$x.severityWeights.High=4}},
        @{name='decimal weight';edit={param($x)$x.severityWeights.High=2.5}},
        @{name='weight above bound';edit={param($x)$x.severityWeights.Critical=101}},
        @{name='path escape';edit={param($x)$x.expectedModules['dc-health']='../../sensitive.json'}},
        @{name='missing module';edit={param($x)$null=$x.expectedModules.Remove('dc-health')}}
    ) {
        $p=Read-RiskPolicy $policyPath
        & $edit $p
        {Get-RiskAssessment $p $paths}|Should -Throw
    }
}
Describe 'Safe and bilingual export' {
    It 'generates full files, exact CSV counts, source hashes and completion marker' {
        $dir=Join-Path $TestDrive 'full'
        Export-RiskAssessment $all $dir
        @(Get-ChildItem -LiteralPath $dir -File).Count|Should -Be 7
        @(Import-Csv (Join-Path $dir 'confirmed-risks.csv')).Count|Should -Be 302
        @(Import-Csv (Join-Path $dir 'evidence-gaps.csv')).Count|Should -Be 295
        @(Import-Csv (Join-Path $dir 'modules.csv')).Count|Should -Be 21
        $j=Get-Content (Join-Path $dir 'risk.json') -Raw|ConvertFrom-Json
        $j.findings.Count|Should -Be 1158
        (Get-Content (Join-Path $dir 'audit.jsonl') -Raw|ConvertFrom-Json).event|Should -Be risk_export_complete
        (Get-Content (Join-Path $dir 'risk.en.html') -Raw)|Should -Match 'Confirmed risks'
        (Get-Content (Join-Path $dir 'risk.pt-BR.html') -Raw)|Should -Match 'Riscos confirmados'
        {Export-RiskAssessment $all $dir}|Should -Throw
    }
    It 'escapes hostile HTML and formula prefixes, preserving original JSON' {
        $row=New-TestRow '=HYPERLINK("x")' Fail High
        $row.subject='<script>alert(1)</script>'
        $row.detailEn="  +1+2";$row.detailPt="@formula"
        $a=Get-RiskAssessment $policy @((New-TestEvidence @($row)))
        $dir=Join-Path $TestDrive 'hostile'
        Export-RiskAssessment $a $dir
        $html=Get-Content (Join-Path $dir 'risk.en.html') -Raw
        $html|Should -Not -Match '<script>'
        $html|Should -Match '&lt;script&gt;'
        $csv=Import-Csv (Join-Path $dir 'confirmed-risks.csv')
        $csv.id|Should -Be "'$($row.id)"
        $csv.detailEn|Should -Be "'$($row.detailEn)"
        $csv.detailPt|Should -Be "'$($row.detailPt)"
        (Get-Content (Join-Path $dir 'risk.json') -Raw|ConvertFrom-Json).findings[0].id|Should -Be $row.id
    }
    It 'exports valid header-only queues and N/A without errors' {
        $a=Get-RiskAssessment $policy @((New-TestEvidence @((New-TestRow A NotApplicable Low))))
        $dir=Join-Path $TestDrive 'none'
        Export-RiskAssessment $a $dir
        @(Import-Csv (Join-Path $dir 'confirmed-risks.csv')).Count|Should -Be 0
        @(Import-Csv (Join-Path $dir 'evidence-gaps.csv')).Count|Should -Be 0
        (Get-Content (Join-Path $dir 'risk.en.html') -Raw)|Should -Match 'N/A'
    }
    It 'rejects missing output parent' {
        {Export-RiskAssessment $all (Join-Path $TestDrive 'nonexistent/sub')}|Should -Throw
    }
    It 'CLI supports alternate explicit evidence root and preserves partial scope' {
        $p=New-TestEvidence @((New-TestRow A Fail Critical))
        $er=Join-Path $TestDrive 'explicit-root';$target=Join-Path $er 'dc-health/demo'
        $null=New-Item -ItemType Directory -Path $target -Force
        Copy-Item -LiteralPath $p -Destination (Join-Path $target 'evidence.json')
        Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $p) 'audit.jsonl') -Destination $target
        $dir=Join-Path $TestDrive 'root-output'
        & (Join-Path $root 'Get-ADRiskScore.ps1') -EvidenceRoot $er -OutputDirectory $dir | Out-Null
        (Get-Content (Join-Path $dir 'risk.json') -Raw|ConvertFrom-Json).summary.presentModules|Should -Be 1
    }
    It 'CLI uses repository demo with no external AD modules' {
        $dir=Join-Path $TestDrive 'cli'
        & (Join-Path $root 'Get-ADRiskScore.ps1') -OutputDirectory $dir | Out-Null
        (Get-Content (Join-Path $dir 'risk.json') -Raw|ConvertFrom-Json).summary.total|Should -Be 1158
    }
}
