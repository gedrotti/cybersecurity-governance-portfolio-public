BeforeAll {
    $root=Split-Path -Parent $PSScriptRoot
    Import-Module (Join-Path $root 'src/ADIGT.EvidenceExport.psm1') -Force
    $policy=Join-Path $root 'config/risk-score.json'
    $dc=Join-Path $root 'evidence/dc-health/demo/evidence.json'
    $ar=Join-Path $root 'evidence/access-review/demo/evidence.json'
    $out=Join-Path $TestDrive 'partial'
    $receipt=Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $dc -OutputDirectory $out
    $archive=Join-Path $out 'evidence.zip'
    function Get-EntryBytes($path,$name){
        $zip=[IO.Compression.ZipFile]::OpenRead($path)
        try{$entry=$zip.GetEntry($name);$s=$entry.Open();$m=[IO.MemoryStream]::new();try{$s.CopyTo($m);,$m.ToArray()}finally{$s.Dispose();$m.Dispose()}}finally{$zip.Dispose()}
    }
    function New-TestArchive($name,[scriptblock]$Edit){
        $dest=Join-Path $TestDrive "$name.zip"
        Copy-Item -LiteralPath $archive -Destination $dest
        $z=[IO.Compression.ZipFile]::Open($dest,[IO.Compression.ZipArchiveMode]::Update)
        try{& $Edit $z}finally{$z.Dispose()}
        $dest
    }
    function Write-Entry($zip,$name,[byte[]]$bytes){
        $e=$zip.CreateEntry($name);$s=$e.Open()
        try{$s.Write($bytes,0,$bytes.Length)}finally{$s.Dispose()}
    }
}
Describe 'Evidence archive export and verification' {
    It 'creates exactly a ZIP and success receipt' {
        @(Get-ChildItem $out).Count|Should -Be 2
        $receipt.status|Should -Be 'success'
        $receipt.presentModules|Should -Be 1
        $receipt.observations|Should -Be 164
        $receipt.payloadFiles|Should -Be 3
    }
    It 'preserves original evidence, marker and policy bytes' {
        foreach($pair in @(@($dc,'sources/dc-health/evidence.json'),@((Join-Path (Split-Path $dc) 'audit.jsonl'),'sources/dc-health/audit.jsonl'),@($policy,'config/risk-score.json'))){
            $bytes=Get-EntryBytes $archive $pair[1]
            [Linq.Enumerable]::SequenceEqual[byte]([IO.File]::ReadAllBytes($pair[0]),$bytes)|Should -BeTrue
        }
    }
    It 'verifies manifest hashes and records missing sources' {
        $m=[Text.Encoding]::UTF8.GetString((Get-EntryBytes $archive 'manifest.json'))|ConvertFrom-Json
        $m.presentModules|Should -Be 1;$m.missingModules.Count|Should -Be 20
        $m.modules.Count|Should -Be 21
        $m.files.Count|Should -Be 3
        foreach($f in $m.files){
            $bytes=Get-EntryBytes $archive $f.path
            $f.bytes|Should -Be $bytes.Length
            $f.sha256|Should -BeExactly ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant())
        }
    }
    It 'verifies locally without a trusted external digest but does not claim authenticity' {
        $v=Test-ADAuditEvidenceArchive $archive
        $v.status|Should -Be 'Verified'
        $v.externalDigestMatched|Should -BeFalse
        $v.authenticity|Should -Be 'NotEstablished'
    }
    It 'checks independently supplied archive SHA-256' {
        $v=Test-ADAuditEvidenceArchive $archive -ExpectedArchiveSha256 $receipt.archiveSha256
        $v.externalDigestMatched|Should -BeTrue
        $v.manifestSha256|Should -BeExactly $receipt.manifestSha256
    }
    It 'exports multiple modules and reports exact scope' {
        $r=Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath @($dc,$ar) -OutputDirectory (Join-Path $TestDrive 'two')
        $r.presentModules|Should -Be 2;$r.observations|Should -Be 194;$r.payloadFiles|Should -Be 5
    }
    It 'exports all expected modules by default' {
        $r=Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -OutputDirectory (Join-Path $TestDrive 'full')
        $r.presentModules|Should -Be 21;$r.observations|Should -Be 1158;$r.payloadFiles|Should -Be 43
    }
    It 'reproducibly creates the same manifest for identical inputs' {
        $r=Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $dc -OutputDirectory (Join-Path $TestDrive 'repeat')
        $r.manifestSha256|Should -BeExactly $receipt.manifestSha256
    }
    It 'rejects an incorrect external digest' {
        {Test-ADAuditEvidenceArchive $archive -ExpectedArchiveSha256 ('0'*64)}|Should -Throw '*SHA-256 mismatch*'
    }
    It 'rejects a changed manifest' {
        $bad=New-TestArchive 'manifest' {param($z) $z.GetEntry('manifest.json').Delete();Write-Entry $z 'manifest.json' ([Text.Encoding]::UTF8.GetBytes('{}'))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*Manifest mismatch*'
    }
    It 'rejects changed evidence even if semantically identical' {
        $bad=New-TestArchive 'evidence' {param($z)
            $p='sources/dc-health/evidence.json';$bytes=Get-EntryBytes $archive $p
            $z.GetEntry($p).Delete();Write-Entry $z $p ($bytes+[byte]32)
        }
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*Manifest mismatch*'
    }
    It 'rejects missing marker' {
        $bad=New-TestArchive 'missing' {param($z)$z.GetEntry('sources/dc-health/audit.jsonl').Delete();Write-Entry $z 'sources/access-review/audit.jsonl' ([byte[]]@(123,125))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw
    }
    It 'rejects a traversal path without extracting it' {
        $bad=New-TestArchive 'traversal' {param($z)Write-Entry $z '../outside.txt' ([byte[]]@(65))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*Unexpected archive entry path*'
        Test-Path (Join-Path $TestDrive 'outside.txt')|Should -BeFalse
    }
    It 'rejects duplicate case-insensitive paths' {
        $bad=New-TestArchive 'duplicate' {param($z)Write-Entry $z 'MANIFEST.JSON' ([byte[]]@(65))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw
    }
    It 'rejects an orphan marker' {
        $bad=New-TestArchive 'orphan' {param($z)Write-Entry $z 'sources/access-review/audit.jsonl' ([byte[]]@(123,125))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*orphaned*'
    }
    It 'rejects an oversized manifest' {
        $bad=New-TestArchive 'big' {param($z)$z.GetEntry('manifest.json').Delete();Write-Entry $z 'manifest.json' ([byte[]]::new(65537))}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*size*'
    }
    It 'rejects symlink archive entries' {
        $bad=New-TestArchive 'link' {param($z)$z.GetEntry('manifest.json').ExternalAttributes=[int]0xA0000000}
        {Test-ADAuditEvidenceArchive $bad}|Should -Throw '*type or size*'
    }
    It 'rejects duplicate source modules before export' {
        $p=Join-Path $TestDrive 'dupe-source'
        {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath @($dc,$dc) -OutputDirectory $p}|Should -Throw '*Duplicate module*'
        Test-Path $p|Should -BeFalse
    }
    It 'rejects non-fixture source' {
        $p=Join-Path $TestDrive 'live';$null=New-Item -ItemType Directory $p
        $bad=Join-Path $p 'evidence.json'
        $j=Get-Content $dc -Raw|ConvertFrom-Json;$j.mode='Live';$j|ConvertTo-Json -Depth 20|Set-Content $bad
        Copy-Item (Join-Path (Split-Path $dc) 'audit.jsonl') $p
        {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $bad -OutputDirectory (Join-Path $TestDrive 'live-out')}|Should -Throw '*synthetic*'
    }
    It 'rejects existing and nonlocal output directories' {
        {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $dc -OutputDirectory $out}|Should -Throw
        {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $dc -OutputDirectory '//example.invalid/share'}|Should -Throw
    }
    It 'rejects source symlink' {
        if(-not $IsWindows){
            $link=Join-Path $TestDrive 'link.json';$null=New-Item -ItemType SymbolicLink -Path $link -Target $dc
            {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath $link -OutputDirectory (Join-Path $TestDrive 'link-out')}|Should -Throw '*reparse*'
        }else{
            {Export-ADAuditEvidenceArchive -RiskPolicyPath $policy -EvidencePath '//example.invalid/evidence.json' -OutputDirectory (Join-Path $TestDrive 'link-out')}|Should -Throw
        }
    }
    It 'runs both CLI modes without modifying originals' {
        $hash=(Get-FileHash $dc).Hash;$p=Join-Path $TestDrive 'cli'
        $r=& (Join-Path $root 'Export-ADAuditEvidence.ps1') -EvidencePath $dc -OutputDirectory $p
        $v=& (Join-Path $root 'Export-ADAuditEvidence.ps1') -VerifyArchive (Join-Path $p 'evidence.zip') -ExpectedArchiveSha256 $r.archiveSha256
        $v.status|Should -Be 'Verified';(Get-FileHash $dc).Hash|Should -BeExactly $hash
    }
}
