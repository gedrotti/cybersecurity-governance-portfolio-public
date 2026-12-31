BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.SharePermissions.psm1') -Force
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.NTFS.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/share-permissions.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/share-permissions.snapshot.json'
 $script:np=Read-NTFPolicy (Join-Path $PSScriptRoot '../config/ntfs.lab.json')
 $script:npPath=Join-Path $PSScriptRoot '../fixtures/ntfs.snapshot.json'
 $script:p=Read-SMBPolicy $script:pp
 $script:x=Read-SMBFixture $script:xp $script:p
 $script:n=Read-NTFFixture $script:npPath $script:np
 $script:r=@(Get-SMBFinding $script:p $script:x $script:n)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-N {Get-Content $script:npPath -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object id -eq $id}
}
Describe 'SMB policy decisions' {
 It 'finding <id> yields <code> <status>' -ForEach @(
 @{id='LAB-FINANCE-ACE-0001';code='ALLOW_WITHIN_POLICY';status='Pass'}
 @{id='LAB-FINANCE-ACE-0002';code='CROSS_DEPARTMENT_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0003';code='DIRECT_USER_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0004';code='DISABLED_PRINCIPAL_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0005';code='ORPHAN_SID';status='Fail'}
 @{id='LAB-FINANCE-ACE-0006';code='SID_UNRESOLVED';status='Unknown'}
 @{id='LAB-FINANCE-ACE-0007';code='BROAD_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0008';code='EXCESSIVE_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0009';code='DENY_REVIEW';status='NotApplicable'}
 @{id='LAB-FINANCE-ACE-0010';code='SID_UNRESOLVED';status='Unknown'}
 @{id='LAB-FINANCE-ACE-0011';code='ACE_UNVERIFIED';status='Unknown'}
 @{id='LAB-FINANCE-ACE-0012';code='ACCOUNT_STATE_UNVERIFIED';status='Unknown'}
 @{id='LAB-FINANCE-ACE-0013';code='DEPARTMENT_UNVERIFIED';status='Unknown'}
 @{id='LAB-FINANCE-ACE-0014';code='UNAPPROVED_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0015';code='BROAD_ALLOW';status='Fail'}
 @{id='LAB-FINANCE-ACE-0016';code='ALLOW_WITHIN_POLICY';status='Pass'}
 @{id='LAB-FINANCE-ENCRYPTION';code='ENCRYPTION_REQUIRED_MISSING';status='Fail'}
 @{id='LAB-HR-ACE-0001-NTFS';code='SMB_BROADER_THAN_NTFS';status='Fail'}
 @{id='LAB-HR-ACE-0002-NTFS';code='SAME_SID_MASK_MATCH';status='Pass'}
 @{id='LAB-HR-ACE-0003';code='ALLOW_WITHIN_POLICY';status='Pass'}
 @{id='LAB-HR-ACE-0004';code='CROSS_DEPARTMENT_ALLOW';status='Fail'}
 @{id='LAB-HR-ACE-0005-NTFS';code='SMB_NARROWER_THAN_NTFS';status='NotApplicable'}
 @{id='LAB-INHERITANCE-OWNER';code='OWNER_DISABLED';status='Fail'}
 @{id='LAB-IT-ACE-0001';code='EXCESSIVE_ALLOW';status='Fail'}
 @{id='LAB-IT-ENCRYPTION';code='ENCRYPTION_NOT_REQUIRED';status='NotApplicable'}
 @{id='LAB-MISSING-SHARE';code='SCOPE_UNVERIFIED';status='Unknown'}
 @{id='LAB-NULL-SHARE';code='PATH_MISMATCH';status='Fail'}
 @{id='LAB-NULL-ACE-0001';code='ACE_UNVERIFIED';status='Unknown'}
 @{id='LAB-OWNER-OWNER';code='OWNER_NOT_RECORDED';status='Fail'}
 @{id='LAB-UNKNOWN-OWNER-OWNER';code='OWNER_NOT_APPROVED';status='Fail'}
 @{id='LAB-EMPTY-SHARE';code='EMPTY_ACL_UNVERIFIED';status='Unknown'}
 @{id='LAB-UNREADABLE-SHARE';code='ACL_UNREADABLE';status='Unknown'}
 @{id='LAB-APPROVED-BREAK-SHARE';code='SPECIAL_SHARE_REVIEW';status='NotApplicable'}
 @{id='LAB-SHARED-ACE-0003-NTFS';code='NTFS_SAME_SID_NOT_OBSERVED';status='Unknown'}
 ) {$v=Find-R $id;$v.code|Should -Be $code;$v.status|Should -Be $status}
 It 'observed NTFS mask is union of same SID only' {(Find-R LAB-HR-ACE-0001-NTFS).ntfsSameSidAllowMask|Should -Be (1179817 -bor 1245631)}
 It 'deny or unsupported NTFS prevents comparison even when SMB allowed' {(Find-R LAB-FINANCE-ACE-0001-NTFS).status|Should -Be Unknown}
 It 'explicit approved cross-department group is accepted' {(Find-R LAB-HR-ACE-0003).principalDepartment|Should -Be Finance;(Find-R LAB-HR-ACE-0003).status|Should -Be Pass}
 It 'owner registry coverage is required' {$x=Copy-X;$x.ownerRegistryComplete=$false;@((Get-SMBFinding $script:p $x $script:n)|Where-Object {$_.rowType -eq 'Owner' -and $_.status -ne 'Unknown'}).Count|Should -Be 0}
 It 'unavailable NTFS never makes comparison pass' {@((Get-SMBFinding $script:p $script:x)|Where-Object {$_.rowType -eq 'Comparison' -and $_.status -ne 'Unknown'}).Count|Should -Be 0}
 It 'stale, future or unbound NTFS <key> does not compare' -ForEach @(
 @{key='capturedUtc';value='2026-12-30T10:59:00Z'},@{key='capturedUtc';value='2026-12-31T12:00:00Z'},@{key='capturedUtc';value='2026-12-27T12:00:00Z'},@{key='id';value='LAB-OTHER'},@{key='inventoryComplete';value=$false}
 ) {$n=Copy-N;$n[$key]=$value;@((Get-SMBFinding $script:p $script:x $n)|Where-Object {$_.rowType -eq 'Comparison' -and $_.status -ne 'Unknown'}).Count|Should -Be 0}
 It 'stale, future or incomplete SMB <key>' -ForEach @(@{key='capturedUtc';value='2026-12-27T12:00:00Z'},@{key='capturedUtc';value='2026-12-31T12:00:00Z'},@{key='inventoryComplete';value=$false}) {$x=Copy-X;$x[$key]=$value;@((Get-SMBFinding $script:p $x $script:n)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'identity incomplete blocks identity classification, not well-known broad grants' {$n=Copy-N;$n.principalInventoryComplete=$false;$r=@(Get-SMBFinding $script:p $script:x $n);($r|Where-Object id -eq LAB-FINANCE-ACE-0005).status|Should -Be Unknown;($r|Where-Object id -eq LAB-FINANCE-ACE-0007).status|Should -Be Fail}
 It 'direct user is reviewed even if named in policy' {$p=Copy-P;$p.targets[0].grants+=@(@{sid='S-1-5-21-100-200-300-2101';maxRight='Read'});(Get-SMBFinding $p $script:x $script:n|Where-Object id -eq LAB-FINANCE-ACE-0003).code|Should -Be DIRECT_USER_ALLOW}
 It 'duplicate path in NTFS evidence is ambiguous' {$n=Copy-N;$n.folders+=@($n.folders[1]);(Get-SMBFinding $script:p $script:x $n|Where-Object id -eq LAB-HR-ACE-0001-NTFS).status|Should -Be Unknown}
 It 'null and empty NTFS DACL must not be compared as ordinary masks' -ForEach @(@{state='Null'},@{state='Empty'}) {$n=Copy-N;$n.folders[1].daclState=$state;$n.folders[1].aces=@();(Get-SMBFinding $script:p $script:x $n|Where-Object id -eq LAB-HR-ACE-0001-NTFS).status|Should -Be Unknown}
 It 'unknown encryption does not pass required encryption' {$x=Copy-X;$x.shares[0].encryptData=$null;(Get-SMBFinding $script:p $x $script:n|Where-Object id -eq LAB-FINANCE-ENCRYPTION).status|Should -Be Unknown}
 It 'same-name but wrong path never compares' {(Find-R LAB-NULL-ACE-0001-NTFS).status|Should -Be Unknown}
 It 'review result IDs stable and unique' {$script:r.Count|Should -Be 95;@($script:r.id|Sort-Object -Unique).Count|Should -Be 95;(@(Get-SMBFinding $script:p $script:x $script:n).id -join ',')|Should -Be ($script:r.id -join ',')}
}
Describe 'Fail closed schema' {
 It 'reject bad policy <key>' -ForEach @(
 @{key='schemaVersion';value=2},@{key='mode';value='Production'},@{key='domain';value='prod.example'},@{key='domainSid';value='S-1-5-21-1-2-3'},@{key='server';value='PROD'},@{key='maxSnapshotAgeHours';value=0},@{key='maxSnapshotAgeHours';value='48'},@{key='fixtureAsOfUtc';value='2026-02-30T00:00:00Z'}
 ) {$p=Copy-P;$p[$key]=$value;{Read-SMBPolicy (Save-J $p)}|Should -Throw}
 It 'reject bad target <key>' -ForEach @(
 @{key='id';value='OTHER'},@{key='name';value='*'},@{key='name';value='C$'},@{key='name';value='LAB-?'},
 @{key='path';value='\\server\share'},@{key='path';value='X:\LAB\..\LAB-FINANCE'},@{key='path';value='X:\LAB\LAB-FINANCE:stream'},
 @{key='path';value='C:\LAB\LAB-FINANCE'},@{key='department';value='OTHER'},@{key='sensitive';value='true'},@{key='requireEncryption';value=1},@{key='approvedOwnerSid';value='S-1-1-0'}
 ) {$p=Copy-P;$p.targets[0][$key]=$value;{Read-SMBPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate target names or IDs' -ForEach @(@{key='name'},@{key='id'}) {$p=Copy-P;$p.targets[1][$key]=$p.targets[0][$key];{Read-SMBPolicy (Save-J $p)}|Should -Throw}
 It 'reject broad policy principal, bad cap or duplicate grant' -ForEach @(@{key='sid';value='S-1-1-0'},@{key='sid';value='S-1-5-21-100-200-300-513'},@{key='maxRight';value='Write'}) {$p=Copy-P;$p.targets[0].grants[0][$key]=$value;{Read-SMBPolicy (Save-J $p)}|Should -Throw}
 It 'reject repeated grant' {$p=Copy-P;$p.targets[0].grants+=@($p.targets[0].grants[0]);{Read-SMBPolicy (Save-J $p)}|Should -Throw}
 It 'reject bad snapshot <key>' -ForEach @(@{key='server';value='PROD'},@{key='id';value='other'},@{key='inventoryComplete';value='true'},@{key='ownerRegistryComplete';value='true'},@{key='ntfsSnapshotId';value='bad'},@{key='capturedUtc';value='nope'}) {$x=Copy-X;$x[$key]=$value;{Read-SMBFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad share <key>' -ForEach @(@{key='id';value='LAB-UNLISTED'},@{key='name';value='LAB-OTHER'},@{key='path';value='C:\PROD'},@{key='aclReadable';value=$false},@{key='special';value='false'},@{key='encryptData';value='true'},@{key='ownerSid';value='S-1-5-21-1-2-3-4'}) {$x=Copy-X;$x.shares[0][$key]=$value;{Read-SMBFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad ACE <key>' -ForEach @(@{key='sid';value='S-1-5-21-1-2-3-4'},@{key='type';value='Other'},@{key='right';value='Write'},@{key='accountName';value='RealUser'}) {$x=Copy-X;$x.shares[0].aces[0][$key]=$value;{Read-SMBFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate snapshot record' {$x=Copy-X;$x.shares+=@($x.shares[0]);{Read-SMBFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Local lab collection (mock only)' {
 BeforeEach {
  $script:lab=Copy-P;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example.net';$script:lab.fixtureAsOfUtc=$null;$script:lab.targets=@($script:lab.targets[0])
  Mock Test-SMBLocalHost -ModuleName ADIGT.SharePermissions {$true}
  Mock Initialize-SMBModule -ModuleName ADIGT.SharePermissions {}
  Mock Read-SMBLocalShare -ModuleName ADIGT.SharePermissions {[pscustomobject]@{Name='LAB-FINANCE';ScopeName='*';Path='X:\LAB\LAB-FINANCE';Special=$false;EncryptData=$true}}
  Mock Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions {[pscustomobject]@{AccountName='LAB\Group';AccessControlType='Allow';AccessRight='Read'}}
 }
 It 'does not collect without gate' {{Get-SMBLabSnapshot $script:lab}|Should -Throw;Should -Invoke Read-SMBLocalShare -ModuleName ADIGT.SharePermissions -Times 0 -Exactly}
 It 'does not collect on unexpected local machine' {Mock Test-SMBLocalHost -ModuleName ADIGT.SharePermissions {$false};{Get-SMBLabSnapshot $script:lab -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-SMBLocalShare -ModuleName ADIGT.SharePermissions -Times 0 -Exactly}
 It 'reads only exact approved local share, never claims compliance' {$x=Get-SMBLabSnapshot $script:lab -AuthorizeLabRead;$x.shares.Count|Should -Be 1;$x.shares[0].aces[0].accountName|Should -Be 'LAB\Group';$x.shares[0].aces[0].sid|Should -BeNullOrEmpty;@((Get-SMBFinding $script:lab $x)|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-SMBLocalShare -ModuleName ADIGT.SharePermissions -Times 1 -Exactly -ParameterFilter {$name -eq 'LAB-FINANCE'};Should -Invoke Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions -Times 1 -Exactly}
 It 'wrong path avoids ACL read' {Mock Read-SMBLocalShare -ModuleName ADIGT.SharePermissions {[pscustomobject]@{Name='LAB-FINANCE';ScopeName='*';Path='C:\wrong';Special=$false;EncryptData=$true}};$x=Get-SMBLabSnapshot $script:lab -AuthorizeLabRead;$x.shares[0].aclReadable|Should -BeFalse;Should -Invoke Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions -Times 0 -Exactly}
 It 'cluster scope is not read' {Mock Read-SMBLocalShare -ModuleName ADIGT.SharePermissions {[pscustomobject]@{Name='LAB-FINANCE';ScopeName='CLUSTER';Path='X:\LAB\LAB-FINANCE';Special=$false;EncryptData=$true}};$x=Get-SMBLabSnapshot $script:lab -AuthorizeLabRead;$x.shares.Count|Should -Be 0;Should -Invoke Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions -Times 0 -Exactly}
 It 'ACL access denied becomes unreadable' {Mock Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions {throw 'denied'};$x=Get-SMBLabSnapshot $script:lab -AuthorizeLabRead;$x.shares[0].aclReadable|Should -BeFalse;$x.shares[0].aces.Count|Should -Be 0}
 It 'ambiguous matches never read ACL' {Mock Read-SMBLocalShare -ModuleName ADIGT.SharePermissions {1..2|ForEach-Object {[pscustomobject]@{Name='LAB-FINANCE';ScopeName='*';Path='X:\LAB\LAB-FINANCE';Special=$false;EncryptData=$true}}};$x=Get-SMBLabSnapshot $script:lab -AuthorizeLabRead;$x.shares.Count|Should -Be 0;Should -Invoke Read-SMBLocalAccess -ModuleName ADIGT.SharePermissions -Times 0 -Exactly}
}
Describe 'CLI evidence' {
 It 'exports all rows and bilingual HTML' {
  $out=Join-Path $TestDrive 'report';$r=& (Join-Path $PSScriptRoot '../Get-ADSharePermissions.ps1') -OutputDirectory $out
  $r.total|Should -Be 95;$r.pass|Should -Be 40;$r.fail|Should -Be 17;$r.unknown|Should -Be 32;$r.notApplicable|Should -Be 6
  @(Import-Csv (Join-Path $out 'findings.csv')).Count|Should -Be 95
  (Get-Content (Join-Path $out 'report.en.html') -Raw)|Should -Match 'SMB share permissions audit'
  (Get-Content (Join-Path $out 'report.pt-BR.html') -Raw)|Should -Match 'Auditoria de permissões SMB'
  (Get-Content (Join-Path $out 'report.en.html') -Raw)|Should -Match 'not effective access'
  (Get-Content (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json).event|Should -Be fixture_export_complete
  {& (Join-Path $PSScriptRoot '../Get-ADSharePermissions.ps1') -OutputDirectory $out}|Should -Throw
 }
 It 'wrong mode fails before output' {$out=Join-Path $TestDrive 'wrong';{& (Join-Path $PSScriptRoot '../Get-ADSharePermissions.ps1') -OutputDirectory $out -AuthorizeLabRead}|Should -Throw;Test-Path $out|Should -BeFalse}
}
