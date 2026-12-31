BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:configPath = Join-Path $PSScriptRoot '../config/lab.json'
    $script:fixturePath = Join-Path $PSScriptRoot '../fixtures/findings.json'
    $script:config = Read-ADIGTConfig $script:configPath
    $script:findings = @(Read-ADIGTFindings $script:fixturePath)
    function Save-TestJson($Object, $Name) {
        $p = Join-Path $TestDrive $Name
        ConvertTo-Json -InputObject $Object -Depth 12 | Set-Content -LiteralPath $p
        $p
    }
    function New-TestConfig { Get-Content -LiteralPath $script:configPath -Raw | ConvertFrom-Json -AsHashtable }
    function New-TestFindings { Get-Content -LiteralPath $script:fixturePath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate }
}
Describe 'Fixture-only configuration' {
    It 'accepts the provided config' { $script:config.mode | Should -BeExactly 'Fixture' }
    It 'rejects Live mode' { $c=New-TestConfig; $c.mode='Live'; {Read-ADIGTConfig (Save-TestJson $c 'live.json')} | Should -Throw }
    It 'rejects non-lab domains' { $c=New-TestConfig; $c.domain='real.example'; {Read-ADIGTConfig (Save-TestJson $c 'domain.json')} | Should -Throw }
    It 'rejects unapproved properties' { $c=New-TestConfig; $c.server='other.example'; {Read-ADIGTConfig (Save-TestJson $c 'extra.json')} | Should -Throw }
    It 'rejects unsupported languages' { $c=New-TestConfig; $c.language='es'; {Read-ADIGTConfig (Save-TestJson $c 'lang.json')} | Should -Throw }
    It 'rejects invalid weight ordering' { $c=New-TestConfig; $c.severityWeights.Low=99; {Read-ADIGTConfig (Save-TestJson $c 'weight.json')} | Should -Throw }
    It 'rejects strings instead of integers' { $c=New-TestConfig; $c.severityWeights.Low='1'; {Read-ADIGTConfig (Save-TestJson $c 'weightstring.json')} | Should -Throw }
    It 'rejects missing property' { $c=New-TestConfig; $c.Remove('domain'); {Read-ADIGTConfig (Save-TestJson $c 'missing.json')} | Should -Throw }
}
Describe 'Finding validation and summary' {
    It 'reads four synthetic rows' { $script:findings.Count | Should -Be 4 }
    It 'rejects duplicates' { $r=New-TestFindings; $r[1].id=$r[0].id; {Read-ADIGTFindings (Save-TestJson $r 'dup.json')} | Should -Throw }
    It 'rejects unknown status labels' { $r=New-TestFindings; $r[1].status='Compliant'; {Read-ADIGTFindings (Save-TestJson $r 'status.json')} | Should -Throw }
    It 'rejects non-lab subjects' { $r=New-TestFindings; $r[0].subject='REAL-DC'; {Read-ADIGTFindings (Save-TestJson $r 'subject.json')} | Should -Throw }
    It 'rejects invalid severity' { $r=New-TestFindings; $r[0].severity='Extreme'; {Read-ADIGTFindings (Save-TestJson $r 'severity.json')} | Should -Throw }
    It 'rejects blank recommendation' { $r=New-TestFindings; $r[0].recommendationPt=' '; {Read-ADIGTFindings (Save-TestJson $r 'blank.json')} | Should -Throw }
    It 'rejects object instead of array' { $r=New-TestFindings; {Read-ADIGTFindings (Save-TestJson $r[0] 'object.json')} | Should -Throw }
    It 'accepts an empty fixture array' { @(Read-ADIGTFindings (Save-TestJson @() 'empty.json')).Count | Should -Be 0 }
    It 'counts all four statuses separately' { $s=Get-ADIGTSummary $script:findings; $s.total | Should -Be 4; $s.pass | Should -Be 1; $s.fail | Should -Be 1; $s.unknown | Should -Be 1; $s.notApplicable | Should -Be 1 }
    It 'calculates coverage independently from pass rate' { $s=Get-ADIGTSummary $script:findings; $s.coverage | Should -Be 66.67; $s.passAmongDecided | Should -Be 50 }
    It 'does not show empty scope as compliant' { $s=Get-ADIGTSummary @(); $s.coverage | Should -BeNullOrEmpty; $s.passAmongDecided | Should -BeNullOrEmpty }
    It 'does not treat unknown as pass' { $s=Get-ADIGTSummary @($script:findings[2]); $s.coverage | Should -Be 0; $s.passAmongDecided | Should -BeNullOrEmpty }
}
Describe 'Evidence export' {
    BeforeAll {
        $script:out = Join-Path $TestDrive 'result'
        $null=Export-ADIGTEvidence -Findings $script:findings -OutputDirectory $script:out -Config $script:config
    }
    It 'creates all five artifacts' { @(Get-ChildItem -LiteralPath $script:out -File).Count | Should -Be 5 }
    It 'round-trips four CSV rows' { @(Import-Csv (Join-Path $script:out 'findings.csv')).Count | Should -Be 4 }
    It 'round-trips JSON counts' { (Get-Content (Join-Path $script:out 'evidence.json') -Raw | ConvertFrom-Json).summary.unknown | Should -Be 1 }
    It 'creates a structured completion log' { (Get-Content (Join-Path $script:out 'audit.jsonl') -Raw | ConvertFrom-Json).event | Should -Be 'fixture_export_complete' }
    It 'produces Portuguese labels' { Get-Content (Join-Path $script:out 'report.pt-BR.html') -Raw | Should -Match 'Desconhecido' }
    It 'produces English labels' { Get-Content (Join-Path $script:out 'report.en.html') -Raw | Should -Match 'Unknown' }
    It 'prevents overwriting existing output' { {Export-ADIGTEvidence $script:findings $script:out $script:config} | Should -Throw }
    It 'escapes HTML and mitigates spreadsheet formula injection' {
        $r=New-TestFindings; $r[0].detailEn='<script>alert(1)</script>'; $r[0].recommendationEn='=1+1'
        $f=@(Read-ADIGTFindings (Save-TestJson $r 'special.json')); $dest=Join-Path $TestDrive 'special'
        $null=Export-ADIGTEvidence $f $dest $script:config
        $html=Get-Content (Join-Path $dest 'report.en.html') -Raw
        $html | Should -Not -Match '<script>'
        $html | Should -Match '&lt;script&gt;'
        (Import-Csv (Join-Path $dest 'findings.csv'))[0].recommendationEn | Should -BeExactly "'=1+1"
    }
    It 'produces header-only CSV for an empty fixture' {
        $dest=Join-Path $TestDrive 'empty-export'; $null=Export-ADIGTEvidence @() $dest $script:config
        @(Get-Content (Join-Path $dest 'findings.csv')).Count | Should -Be 1
        @(Import-Csv (Join-Path $dest 'findings.csv')).Count | Should -Be 0
    }
    It 'rejects existing parent absence' { { Export-ADIGTEvidence $script:findings (Join-Path $TestDrive 'no-parent/result') $script:config } | Should -Throw }
    It 'rejects direct live export' { $c=New-TestConfig; $c.mode='Live'; { Export-ADIGTEvidence $script:findings (Join-Path $TestDrive 'live-output') $c } | Should -Throw }
}
