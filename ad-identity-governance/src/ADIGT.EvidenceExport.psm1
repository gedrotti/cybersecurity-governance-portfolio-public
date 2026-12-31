Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ADIGT.RiskScore.psm1') -Force
$script:root=Split-Path -Parent $PSScriptRoot
$script:maxEvidence=16777216
$script:maxSmall=65536
$script:maxTotal=134217728
function New-EETemp {
    $p=Join-Path ([IO.Path]::GetTempPath()) ('adigt-evidence-'+[guid]::NewGuid().ToString('N'))
    if($IsWindows){$null=[IO.Directory]::CreateDirectory($p)}
    else{$null=[IO.Directory]::CreateDirectory($p,[IO.UnixFileMode]::UserRead -bor [IO.UnixFileMode]::UserWrite -bor [IO.UnixFileMode]::UserExecute)}
    $p
}
function Get-EELocalFile {
    param([string]$Path,[long]$MaxBytes)
    if([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('\\') -or $Path.StartsWith('//')){throw 'Local file required.'}
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f -isnot [IO.FileInfo] -or $f.Length -lt 1 -or $f.Length -gt $MaxBytes -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid local file, size or reparse point.'}
    for($d=$f.Directory;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse points rejected.'}}
    $f
}
function Copy-EEBounded {
    param([IO.Stream]$InputStream,[IO.Stream]$OutputStream,[long]$Limit)
    $buffer=[byte[]]::new(65536);$total=0L
    while(($n=$InputStream.Read($buffer,0,$buffer.Length)) -gt 0){
        $total+=$n;if($total -gt $Limit){throw 'Stream size limit exceeded.'}
        $OutputStream.Write($buffer,0,$n)
    }
    if($total -eq 0){throw 'Empty stream rejected.'}
    $total
}
function Copy-EELocal {
    param([string]$Path,[string]$Destination,[long]$Limit)
    $f=Get-EELocalFile $Path $Limit
    $i=[IO.File]::Open($f.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
    try{
        $o=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{Copy-EEBounded $i $o $Limit}finally{$o.Dispose()}
    }finally{$i.Dispose()}
}
function Get-EESha {
    param([string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Convert-EEJsonBytes {
    param($Data)
    # Explicit LF and UTF-8; canonical form within this schema/version.
    ,([Text.UTF8Encoding]::new($false).GetBytes(($Data|ConvertTo-Json -Depth 12 -Compress)+"`n"))
}
function Get-EEManifest {
    param($Assessment,[System.Collections.IDictionary]$Files)
    $fileRows=@(foreach($key in @($Files.Keys|Sort-Object -CaseSensitive -Culture en-US)){
        [ordered]@{path=$key;bytes=(Get-Item -LiteralPath $Files[$key]).Length;sha256=Get-EESha $Files[$key]}
    })
    $s=$Assessment.summary
    $moduleRows=@(foreach($m in @($Assessment.modules|Sort-Object module -Culture en-US)){
        [ordered]@{module=$m.module;availability=$m.availability;observations=$m.total;sourceSha256=$m.sourceSha256;completionSha256=$m.completionSha256}
    })
    [ordered]@{schemaVersion=1;method='AuditEvidenceArchive-v1';mode='Fixture';domain=$Assessment.domain;scope=$s.scope;
        expectedModules=$s.expectedModules;presentModules=$s.presentModules;missingModules=@($s.missingModules|Sort-Object -Culture en-US);
        observations=$s.total;pass=$s.pass;fail=$s.fail;unknown=$s.unknown;notApplicable=$s.notApplicable;
        policySha256=Get-EESha $Files['config/risk-score.json'];modules=$moduleRows;files=$fileRows;authenticity='NotEstablished';complianceConclusion='NotAssessed';execution='NotPerformed'}
}
function New-EEArchive {
    param([string]$Path,[System.Collections.IDictionary]$Files,$Manifest)
    $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        $zip=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$true)
        try{
            foreach($key in @($Files.Keys|Sort-Object -CaseSensitive -Culture en-US)){
                $entry=$zip.CreateEntry($key,[IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime=[DateTimeOffset]::new(1980,1,1,0,0,0,[TimeSpan]::Zero)
                $i=[IO.File]::OpenRead($Files[$key]);$o=$entry.Open()
                try{$i.CopyTo($o)}finally{$o.Dispose();$i.Dispose()}
            }
            $entry=$zip.CreateEntry('manifest.json',[IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime=[DateTimeOffset]::new(1980,1,1,0,0,0,[TimeSpan]::Zero)
            $o=$entry.Open();try{$bytes=Convert-EEJsonBytes $Manifest;$o.Write($bytes,0,$bytes.Length)}finally{$o.Dispose()}
        }finally{$zip.Dispose()}
    }finally{$stream.Dispose()}
}
function Test-ADAuditEvidenceArchive {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$ArchivePath,[ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedArchiveSha256)
    $f=Get-EELocalFile $ArchivePath ($script:maxTotal+1048576)
    $tmp=New-EETemp
    try{
        # Verify a private bounded copy so the same bytes are hashed and parsed.
        $copy=Join-Path $tmp 'input.zip'
        $null=Copy-EELocal $f.FullName $copy ($script:maxTotal+1048576)
        $digest=Get-EESha $copy
        $pinned=$PSBoundParameters.ContainsKey('ExpectedArchiveSha256')
        if($pinned -and $digest -cne $ExpectedArchiveSha256.ToLowerInvariant()){throw 'Archive SHA-256 mismatch.'}
        $stream=[IO.File]::OpenRead($copy)
        $files=[ordered]@{};$paths=[Collections.Generic.List[string]]::new()
        $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $total=0L;$storedManifest=$null
        try{
            $zip=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read,$true)
            try{
                if($zip.Entries.Count -lt 4 -or $zip.Entries.Count -gt 44){throw 'Invalid archive entry count.'}
                foreach($entry in $zip.Entries){
                    $key=$entry.FullName
                    if(-not $seen.Add($key)){throw 'Duplicate archive entry.'}
                    if($key -ceq 'manifest.json' -or $key -ceq 'config/risk-score.json'){$limit=$script:maxSmall}
                    elseif($key -cmatch '^sources/([a-z0-9-]{1,64})/(evidence\.json|audit\.jsonl)$'){
                        $limit=if($Matches[2] -ceq 'evidence.json'){$script:maxEvidence}else{$script:maxSmall}
                    }else{throw 'Unexpected archive entry path.'}
                    # Never extract using an untrusted path; only validated fixed names under the private directory.
                    if(($entry.ExternalAttributes -band 0xF0000000) -eq 0xA0000000 -or $entry.Length -lt 1 -or $entry.Length -gt $limit -or ($total+$entry.Length) -gt $script:maxTotal){throw 'Invalid archive entry type or size.'}
                    $dest=Join-Path $tmp $key
                    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
                    $i=$entry.Open()
                    try{
                        $o=[IO.File]::Open($dest,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                        try{$n=Copy-EEBounded $i $o ([math]::Min($limit,$script:maxTotal-$total))}finally{$o.Dispose()}
                    }finally{$i.Dispose()}
                    if($n -ne $entry.Length){throw 'Archive entry length mismatch.'};$total+=$n
                    if($key -ceq 'manifest.json'){$storedManifest=$dest}else{$files[$key]=$dest}
                    if($key -cmatch '/evidence\.json$'){$paths.Add($dest)}
                }
            }finally{$zip.Dispose()}
        }finally{$stream.Dispose()}
        if($null -eq $storedManifest -or -not $files.Contains('config/risk-score.json') -or $paths.Count -lt 1){throw 'Missing manifest, policy or evidence.'}
        $policy=Read-RiskPolicy $files['config/risk-score.json']
        $assessment=Get-RiskAssessment -Policy $policy -EvidencePath $paths.ToArray()
        $expected=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        $null=$expected.Add('config/risk-score.json')
        foreach($m in $assessment.modules|Where-Object availability -ceq 'Present'){
            $e="sources/$($m.module)/evidence.json";$a="sources/$($m.module)/audit.jsonl"
            if(-not $files.Contains($e) -or -not $files.Contains($a) -or (Get-EESha $files[$e]) -cne $m.sourceSha256 -or (Get-EESha $files[$a]) -cne $m.completionSha256){throw 'Source identity or hash mismatch.'}
            $null=$expected.Add($e);$null=$expected.Add($a)
        }
        if(-not $expected.SetEquals([string[]]@($files.Keys))){throw 'Unexpected or orphaned archive file.'}
        $manifest=Get-EEManifest $assessment $files
        $canonical=Convert-EEJsonBytes $manifest
        $stored=[IO.File]::ReadAllBytes($storedManifest)
        if(-not [Linq.Enumerable]::SequenceEqual[byte]($canonical,$stored)){throw 'Manifest mismatch: contents, hashes or metadata changed.'}
        [pscustomobject][ordered]@{status='Verified';archiveSha256=$digest;manifestSha256=Get-EESha $storedManifest;externalDigestMatched=$pinned;
            authenticity='NotEstablished';presentModules=$manifest.presentModules;expectedModules=$manifest.expectedModules;observations=$manifest.observations;payloadFiles=$manifest.files.Count;scope=$manifest.scope}
    }finally{Remove-Item -LiteralPath $tmp -Recurse -Force}
}
function Export-ADAuditEvidenceArchive {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$OutputDirectory,[Parameter(Mandatory)][string]$RiskPolicyPath,[string[]]$EvidencePath)
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    if(-not $PSBoundParameters.ContainsKey('EvidencePath')){$EvidencePath=@(Get-RiskDemoPath -Root $script:root)}
    if($EvidencePath.Count -lt 1 -or $EvidencePath.Count -gt 21){throw 'Provide one to 21 evidence files.'}
    $tmp=New-EETemp
    try{
        $policyFile=Join-Path $tmp 'risk-score.json'
        $total=Copy-EELocal $RiskPolicyPath $policyFile $script:maxSmall
        $policy=Read-RiskPolicy $policyFile
        $staged=[Collections.Generic.List[string]]::new();$byHash=@{};$idx=0
        foreach($source in $EvidencePath){
            $f=Get-EELocalFile $source $script:maxEvidence
            $dir=Join-Path $tmp ('input-'+(++$idx));$null=[IO.Directory]::CreateDirectory($dir)
            $e=Join-Path $dir 'evidence.json';$a=Join-Path $dir 'audit.jsonl'
            $total+=Copy-EELocal $f.FullName $e $script:maxEvidence
            $total+=Copy-EELocal (Join-Path $f.DirectoryName 'audit.jsonl') $a $script:maxSmall
            if($total -gt ($script:maxTotal-$script:maxSmall)){throw 'Total uncompressed limit exceeded.'}
            $staged.Add($e);$byHash[(Get-EESha $e)]=$e
        }
        $assessment=Get-RiskAssessment -Policy $policy -EvidencePath $staged.ToArray()
        $files=[ordered]@{'config/risk-score.json'=$policyFile}
        foreach($m in $assessment.modules|Where-Object availability -ceq 'Present'){
            $e=$byHash[$m.sourceSha256];$a=Join-Path (Split-Path -Parent $e) 'audit.jsonl'
            if((Get-EESha $a) -cne $m.completionSha256){throw 'Staged completion hash mismatch.'}
            $files["sources/$($m.module)/evidence.json"]=$e;$files["sources/$($m.module)/audit.jsonl"]=$a
        }
        $manifest=Get-EEManifest $assessment $files
        $archive=Join-Path $tmp 'evidence.zip'
        New-EEArchive $archive $files $manifest
        $verified=Test-ADAuditEvidenceArchive -ArchivePath $archive -ExpectedArchiveSha256 (Get-EESha $archive)
        $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
        $dest=Join-Path $full 'evidence.zip'
        $null=Copy-EELocal $archive $dest ($script:maxTotal+1048576)
        if((Get-EESha $dest) -cne $verified.archiveSha256){throw 'Final archive hash mismatch.'}
        $receipt=[ordered]@{
            event='audit_evidence_export_complete';
            utc=[DateTime]::UtcNow.ToString('o');
            mode='Fixture';
            status='success';
            archive='evidence.zip';
            archiveSha256=$verified.archiveSha256;
            manifestSha256=$verified.manifestSha256;
            presentModules=$verified.presentModules;
            expectedModules=$verified.expectedModules;
            observations=$verified.observations;
            payloadFiles=$verified.payloadFiles;
            authenticity='NotEstablished';
            execution='NotPerformed'
        }
        $bytes=Convert-EEJsonBytes $receipt
        $o=[IO.File]::Open((Join-Path $full 'receipt.json'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$o.Write($bytes,0,$bytes.Length)}finally{$o.Dispose()}
        [pscustomobject]$receipt
    }finally{Remove-Item -LiteralPath $tmp -Recurse -Force}
}
Export-ModuleMember -Function Export-ADAuditEvidenceArchive,Test-ADAuditEvidenceArchive
