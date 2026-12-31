BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.SnapshotComparison.psm1') -Force
    $policy=Join-Path $root 'config/risk-score.json'
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $ar=Join-Path $root 'evidence/access-review/demo/evidence.json'
    function New-Finding($id,$status,$severity='Low',$subject='LAB-SUBJECT'){
        [ordered]@{id=$id;module='dc-health';subject=$subject;status=$status;severity=$severity;detailEn='Synthetic';detailPt='Fictício';recommendationEn='Review';recommendationPt='Revisar'}
    }
    function New-Source($name,$rows,$mode='Fixture'){
        $dir=Join-Path $TestDrive $name
        $null=New-Item -ItemType Directory -Path $dir
        $p=@($rows|Where-Object status -ceq 'Pass').Count;$f=@($rows|Where-Object status -ceq 'Fail').Count;$u=@($rows|Where-Object status -ceq 'Unknown').Count;$n=@($rows|Where-Object status -ceq 'NotApplicable').Count
        $app=$p+$f+$u;$dec=$p+$f
        $d=[ordered]@{schemaVersion=1;mode=$mode;domain='corp.example.com';summary=[ordered]@{total=$rows.Count;pass=$p;fail=$f;unknown=$u;notApplicable=$n;coverage=if($app){[math]::Round(100.0*$dec/$app,2)}else{$null};passAmongDecided=if($dec){[math]::Round(100.0*$p/$dec,2)}else{$null}};findings=@($rows)}
        $path=Join-Path $dir 'evidence.json'
        $d|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $path -Encoding utf8
        [ordered]@{event='fixture_export_complete';utc='2026-12-31T12:00:00Z';mode='Fixture';count=$rows.Count;status='success'}|ConvertTo-Json -Compress|Set-Content -LiteralPath (Join-Path $dir 'audit.jsonl')
        $path
    }
    $b=@();$a=@()
    $pairs=@(@('Pass','Fail'),@('Fail','Pass'),@('Unknown','Fail'),@('NotApplicable','Fail'),@('Fail','Unknown'),@('Fail','NotApplicable'),@('Pass','Unknown'),@('Fail','Fail'),@('Pass','Pass'))
    for($i=0;$i -lt $pairs.Count;$i++){$b+=New-Finding "F$i" $pairs[$i][0];$a+=New-Finding "F$i" $pairs[$i][1]}
    $b+=New-Finding 'SEV' 'Pass';$a+=New-Finding 'SEV' 'Pass' 'Critical'
    $b+=New-Finding 'CONFLICT' 'Fail';$a+=New-Finding 'CONFLICT' 'Pass' 'Low' 'LAB-DIFFERENT'
    $b+=New-Finding 'REMOVE' 'Fail';$a+=New-Finding 'ADD' 'Fail'
    $b+=New-Finding 'Case' 'Fail';$a+=New-Finding 'CASE' 'Pass'
    $baseline=New-Source 'base' $b; $current=New-Source 'current' $a
    function Compare-Test($left,$right,$start='2026-12-30',$end='2026-12-31'){
        Get-ADAuditSnapshotComparison -BaselineEvidencePath $left -CurrentEvidencePath $right -BaselineDate $start -CurrentDate $end -RiskPolicyPath $policy
    }
    $r=Compare-Test $baseline $current
}
Describe 'Conservative historical matching' {
    It 'reconciles exact classifications and counts' {
        $r.summary.rows | Should -Be 14
        $r.summary.matched | Should -Be 10
        $r.summary.unmatched | Should -Be 4
        foreach($k in @('NewFail','ResolvedFail','ConfirmedFromUnknown','NewApplicableFail','FailToUnknown','FailToNotApplicable','OtherStatusChange','PersistentFail','Unchanged','SeverityChanged','BaselineOnlyFinding','CurrentOnlyFinding')){$r.summary.classes[$k]|Should -Be 1}
        $r.summary.classes.IdentityConflict|Should -Be 2
    }
    It 'distinguishes confirmed risk decrease from remediation evidence' {
        $r.summary.baselineMatchedFail|Should -Be 4
        $r.summary.currentMatchedFail|Should -Be 4
        $r.summary.matchedFailDelta|Should -Be 0
        $r.summary.classes.ResolvedFail|Should -Be 1
        $r.execution|Should -Be 'NotPerformed'
    }
    It 'does not expose subject or raw identifiers' {
        $j=$r|ConvertTo-Json -Depth 12
        $j|Should -Not -Match 'LAB-SUBJECT|LAB-DIFFERENT|"CONFLICT"|"REMOVE"'
        @($r.changes|Where-Object baselineRef -match '^[a-f0-9]{64}$').Count|Should -Be 13
    }
    It 'tracks severity changes separately from status changes' {$r.summary.severityChanges|Should -Be 1;($r.changes|Where-Object classification -eq 'SeverityChanged').severityChanged|Should -BeTrue}
    It 'returns safe no-overlap result for disjoint modules' {
        $x=Compare-Test $dc $ar
        $x.summary.scope|Should -Be 'NoCommonSources'
        $x.summary.matched|Should -Be 0
        $x.summary.matchedFailDelta|Should -BeNullOrEmpty
        $x.summary.classes.BaselineOnlyModule|Should -Be 164
        $x.summary.classes.ResolvedFail|Should -Be 0
    }
    It 'does not equate missing modules with resolved findings' {
        $x=Compare-Test @($dc,$ar) $dc
        $x.summary.matched|Should -Be 164
        $x.summary.classes.ResolvedFail|Should -Be 0
        $x.summary.classes.BaselineOnlyModule|Should -BeGreaterThan 0
        $x.summary.matchedFailDelta|Should -Be 0
    }
    It 'handles newly available modules without new deviation claim' {
        $x=Compare-Test $dc @($dc,$ar)
        $x.summary.classes.CurrentOnlyModule|Should -BeGreaterThan 0
        $x.summary.classes.NewFail|Should -Be 0
    }
    It 'returns null delta for common module without matched findings' {
        $x=Compare-Test (New-Source 'only-left' @(New-Finding 'L' 'Fail')) (New-Source 'only-right' @(New-Finding 'R' 'Pass'))
        $x.summary.scope|Should -Be 'NoMatchedFindings'
        $x.summary.matchedFailDelta|Should -BeNullOrEmpty
    }
    It 'is deterministic and retains input source and completion hashes' {
        ($r|ConvertTo-Json -Depth 12 -Compress)|Should -BeExactly ((Compare-Test $baseline $current)|ConvertTo-Json -Depth 12 -Compress)
        $m=$r.modules|Where-Object module -eq 'dc-health'
        $m.baselineSourceSha256|Should -BeExactly (Get-FileHash $baseline).Hash.ToLowerInvariant()
        $m.currentCompletionSha256|Should -BeExactly (Get-FileHash (Join-Path (Split-Path $current) 'audit.jsonl')).Hash.ToLowerInvariant()
    }
    It 'keeps absent module observations null' {($r.modules|Where-Object module -eq 'access-review').baselineTotal|Should -BeNullOrEmpty}
    It 'separates caller dates from capture timestamps' {$r.dateBasis|Should -Be 'CallerDeclaredNotCaptureVerified'}
    It 'rejects reversed, equal and invalid dates' {
        {Compare-Test $baseline $current '2026-12-31' '2026-12-30'}|Should -Throw
        {Compare-Test $baseline $current '2026-12-31' '2026-12-31'}|Should -Throw
        {Compare-Test $baseline $current '2026-02-30' '2026-12-31'}|Should -Throw
    }
    It 'rejects repeated module sources' {{Compare-Test @($dc,$dc) $current}|Should -Throw '*Duplicate module*'}
    It 'rejects non-fixture input' {{Compare-Test (New-Source 'real' @(New-Finding 'A' 'Pass') 'Live') $current}|Should -Throw '*synthetic*'}
    It 'rejects incomplete source marker' {
        $p=New-Source 'incomplete' @(New-Finding 'A' 'Pass')
        Remove-Item -LiteralPath (Join-Path (Split-Path $p) 'audit.jsonl')
        {Compare-Test $p $current}|Should -Throw
    }
    It 'rejects case-insensitive duplicate finding IDs within source' {
        $p=New-Source 'duplicate' @((New-Finding 'A' 'Pass'),(New-Finding 'a' 'Fail'))
        {Compare-Test $p $current}|Should -Throw '*Duplicate finding ID*'
    }
}
Describe 'Offline export and integration' {
    It 'writes five files, correct CSV row counts and audit marker' {
        $out=Join-Path $TestDrive 'report'
        Export-ADAuditSnapshotComparison $r $out
        @(Get-ChildItem $out).Count|Should -Be 5
        @(Import-Csv (Join-Path $out 'changes.csv')).Count|Should -Be 14
        $m=Get-Content (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json
        $m.status|Should -Be 'success';$m.matched|Should -Be 10
        $h=Get-Content (Join-Path $out 'comparison.pt-BR.html') -Raw
        [Net.WebUtility]::HtmlDecode($h)|Should -Match 'Desvio convertido em aprovação';$h|Should -Not -Match '<script|LAB-SUBJECT'
    }
    It 'refuses to overwrite existing output' {{Export-ADAuditSnapshotComparison $r $TestDrive}|Should -Throw}
    It 'refuses missing parent and remote output' {
        {Export-ADAuditSnapshotComparison $r (Join-Path $TestDrive 'missing/report')}|Should -Throw
        {Export-ADAuditSnapshotComparison $r '//example.invalid/share'}|Should -Throw
    }
    It 'runs the CLI without modifying evidence' {
        $hash=(Get-FileHash $baseline).Hash
        $out=Join-Path $TestDrive 'cli'
        & (Join-Path $root 'Compare-ADAuditSnapshots.ps1') -BaselineEvidencePath $baseline -CurrentEvidencePath $current -BaselineDate 2026-12-30 -CurrentDate 2026-12-31 -OutputDirectory $out|Out-Null
        (Get-FileHash $baseline).Hash|Should -BeExactly $hash
        Test-Path (Join-Path $out 'audit.jsonl')|Should -BeTrue
    }
}
