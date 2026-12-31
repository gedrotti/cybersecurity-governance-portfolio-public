BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.NTFS.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/ntfs.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/ntfs.snapshot.json'
 $script:p=Read-NTFPolicy $script:pp;$script:x=Read-NTFFixture $script:xp $script:p;$script:r=@(Get-NTFFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object id -eq $id}
}
Describe 'Folder and ACE decisions' {
 It 'folder <id> yields <code> <status>' -ForEach @(
 @{id='LAB-APPROVED-BREAK';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-EMPTY';code='EMPTY_DACL';status='Fail'}
 @{id='LAB-FINANCE';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-HR';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-INHERITANCE';code='INHERITANCE_BLOCKED';status='Fail'}
 @{id='LAB-IT';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-LAB-MASK';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-MISSING';code='SCOPE_OR_ACL_UNVERIFIED';status='Unknown'}
 @{id='LAB-NONCANONICAL';code='NONCANONICAL_DACL';status='Fail'}
 @{id='LAB-NULL';code='NULL_DACL';status='Fail'}
 @{id='LAB-OWNER';code='OWNER_NOT_APPROVED';status='Fail'}
 @{id='LAB-SHARED';code='FOLDER_BASELINE_MATCH';status='Pass'}
 @{id='LAB-UNKNOWN-OWNER';code='ACL_METADATA_UNVERIFIED';status='Unknown'}
 @{id='LAB-UNREADABLE';code='SCOPE_OR_ACL_UNVERIFIED';status='Unknown'}
 ) {$v=Find-R "$id-FOLDER";$v.code|Should -Be $code;$v.status|Should -Be $status}
 It 'Finance ACE <n> yields <code> <status>' -ForEach @(
 @{n=1;code='DENY_REVIEW';status='NotApplicable'}
 @{n=2;code='ALLOW_WITHIN_POLICY';status='Pass'}
 @{n=3;code='CROSS_DEPARTMENT_ALLOW';status='Fail'}
 @{n=4;code='DIRECT_USER_ALLOW';status='Fail'}
 @{n=5;code='DISABLED_PRINCIPAL_ALLOW';status='Fail'}
 @{n=6;code='ORPHAN_SID';status='Fail'}
 @{n=7;code='SID_UNRESOLVED';status='Unknown'}
 @{n=8;code='BROAD_ALLOW';status='Fail'}
 @{n=9;code='EXCESSIVE_ALLOW';status='Fail'}
 @{n=10;code='ACE_SEMANTICS_UNVERIFIED';status='Unknown'}
 @{n=11;code='ACE_SEMANTICS_UNVERIFIED';status='Unknown'}
 @{n=12;code='ACE_SEMANTICS_UNVERIFIED';status='Unknown'}
 @{n=13;code='ACCOUNT_STATE_UNVERIFIED';status='Unknown'}
 @{n=14;code='DEPARTMENT_UNVERIFIED';status='Unknown'}
 @{n=15;code='UNAPPROVED_ALLOW';status='Fail'}
 @{n=16;code='UNAPPROVED_ALLOW';status='Fail'}
 @{n=17;code='BROAD_ALLOW';status='Fail'}
 @{n=18;code='BROAD_ALLOW';status='Fail'}
 @{n=19;code='ALLOW_WITHIN_POLICY';status='Pass'}
 ) {$v=Find-R ('LAB-FINANCE-ACE-{0:D4}' -f $n);$v.code|Should -Be $code;$v.status|Should -Be $status}
 It 'null vs empty DACL risk differs' {(Find-R LAB-NULL-FOLDER).severity|Should -Be Critical;(Find-R LAB-EMPTY-FOLDER).severity|Should -Be High}
 It 'HR grant on finance has both departments and mask' {$v=Find-R LAB-FINANCE-ACE-0003;$v.principalDepartment|Should -Be HR;$v.resourceDepartment|Should -Be Finance;$v.accessMask|Should -Be 1245631;$v.severity|Should -Be High}
 It 'approved read cap is preserved with excess mask' {$v=Find-R LAB-FINANCE-ACE-0009;$v.policyMaxMask|Should -Be 1179817;$v.accessMask|Should -Be 2032127;$v.severity|Should -Be High}
 It 'inherited evidence is not mistaken for explicit' {(Find-R LAB-FINANCE-ACE-0019).inherited|Should -BeTrue;(Find-R LAB-FINANCE-ACE-0010).inheritOnly|Should -BeTrue}
 It 'non-sensitive excess modify is medium' {(Find-R LAB-IT-ACE-0003).severity|Should -Be Medium}
 It 'allow ACE remains recorded on folder with structural failure' {(Find-R LAB-NONCANONICAL-ACE-0001).code|Should -Be ALLOW_WITHIN_POLICY;(Find-R LAB-NONCANONICAL-FOLDER).code|Should -Be NONCANONICAL_DACL}
 It 'zero mask is unknown' {(Find-R LAB-LAB-MASK-ACE-0001).code|Should -Be ACE_SEMANTICS_UNVERIFIED}
 It 'individual synchronize and inheritance flags preserved' {(Find-R LAB-LAB-MASK-ACE-0002).accessMask|Should -Be 1048576;(Find-R LAB-LAB-MASK-ACE-0003).aceFlags|Should -Be 3}
 It 'invalid no-propagate flags are unknown' {$x=Copy-X;$x.folders[0].aces[1].flags=4;(Get-NTFFinding $script:p $x|Where-Object id -eq LAB-FINANCE-ACE-0002).code|Should -Be ACE_SEMANTICS_UNVERIFIED}
 It 'unknown SID differs from verified missing' {(Find-R LAB-FINANCE-ACE-0006).principalResolution|Should -Be VerifiedMissing;(Find-R LAB-FINANCE-ACE-0007).principalResolution|Should -Be Unknown}
 It 'incomplete identity inventory does not assert orphan or pass ACE' {$x=Copy-X;$x.principalInventoryComplete=$false;$r=@(Get-NTFFinding $script:p $x);@($r|Where-Object code -eq ORPHAN_SID).Count|Should -Be 0;@($r|Where-Object code -eq ALLOW_WITHIN_POLICY).Count|Should -Be 0}
 It 'explicit group grant permits approved cross-department policy' {$p=Copy-P;$p.targets[0].grants+=@(@{sid='S-1-5-21-100-200-300-2002';maxMask=1245631});(Get-NTFFinding $p $script:x|Where-Object id -eq LAB-FINANCE-ACE-0003).code|Should -Be ALLOW_WITHIN_POLICY}
 It 'direct user grant flagged even if mask approved' {$p=Copy-P;$p.targets[0].grants+=@(@{sid='S-1-5-21-100-200-300-2101';maxMask=1179817});(Get-NTFFinding $p $script:x|Where-Object id -eq LAB-FINANCE-ACE-0004).code|Should -Be DIRECT_USER_ALLOW}
 It 'approved owner missing independent resolution is unknown' {$x=Copy-X;$x.principals=@($x.principals|Where-Object sid -ne 'S-1-5-32-544');(Get-NTFFinding $script:p $x|Where-Object id -eq LAB-FINANCE-FOLDER).code|Should -Be OWNER_RESOLUTION_UNVERIFIED}
 It 'disabled approved owner still flagged' {$p=Copy-P;$x=Copy-X;$x.folders[0].ownerSid='S-1-5-21-100-200-300-2102';$p.targets[0].allowedOwners+=@($x.folders[0].ownerSid);(Get-NTFFinding $p $x|Where-Object id -eq LAB-FINANCE-FOLDER).code|Should -Be OWNER_DISABLED}
 It 'stale or future capture yields all Unknown' -ForEach @(@{date='2026-12-27T12:00:00Z'},@{date='2026-12-31T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@((Get-NTFFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete folder inventory yields all Unknown' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-NTFFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'stable unique rows and recommendations only' {$script:r.Count|Should -Be 58;@($script:r.id|Sort-Object -Unique).Count|Should -Be 58;(@(Get-NTFFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',');@($script:r|Where-Object proposal -match 'Delete|Remove|Set-|TakeOwnership').Count|Should -Be 0}
}
Describe 'Policy and fixture validation' {
 It 'rejects bad policy <key>' -ForEach @(
 @{key='domain';value='prod.example'},@{key='domainSid';value='S-1-5-21-1-2-3'},@{key='maxSnapshotAgeHours';value=0},@{key='fixtureAsOfUtc';value='2026-02-30T00:00:00Z'}
 ) {$p=Copy-P;$p[$key]=$value;{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid target path <path>' -ForEach @(
 @{path='\\server\share'},@{path='C:\'},@{path='X:\LAB\..\OTHER'},@{path='X:\LAB\LAB-FINANCE:stream'},@{path='X:\LAB\LAB-*'},@{path='X:\LAB\CON'},@{path='X:\LAB\LAB-FINANCE '},@{path='C:\Finance'}
 ) {$p=Copy-P;$p.targets[0].path=$path;{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate path' {$p=Copy-P;$p.targets[1].path=$p.targets[0].path;{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate id' {$p=Copy-P;$p.targets[1].id=$p.targets[0].id;{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects broad approved SID' {$p=Copy-P;$p.targets[0].grants[0].sid='S-1-1-0';{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects excessive generic policy mask' {$p=Copy-P;$p.targets[0].grants[0].maxMask=2147483648;{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate grant' {$p=Copy-P;$p.targets[0].grants+=@($p.targets[0].grants[0]);{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects real-looking SID in fixture policy' {$p=Copy-P;$p.targets[0].allowedOwners=@('S-1-5-21-123-456-789-1001');{Read-NTFPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonfixture SID evidence' {$x=Copy-X;$x.principals[0].sid='S-1-5-21-123-456-789-1001';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate principal' {$x=Copy-X;$x.principals+=@($x.principals[0]);{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate folder' {$x=Copy-X;$x.folders+=@($x.folders[0]);{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects foreign resource' {$x=Copy-X;$x.folders[0].id='LAB-OTHER';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects mismatched resource path' {$x=Copy-X;$x.folders[0].path='X:\LAB\LAB-OTHER';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects inconsistent DACL state' {$x=Copy-X;$x.folders[0].daclState='Empty';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects unreadable yet present DACL' {$x=Copy-X;$x.folders[0].aclReadable=$false;{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects false ACL flag string' {$x=Copy-X;$x.folders[0].canonical='false';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects invalid ACE <key>' -ForEach @(
 @{key='sid';value='S-1-5-21-100-200-300-4294967296'},@{key='sid';value='S-1-5-21-123-456-789-1001'},@{key='type';value='Grant'},@{key='mask';value=-1},@{key='mask';value='1'},@{key='flags';value=256},@{key='supported';value=1},@{key='sid';value=$null},@{key='flags';value=128}
 ) {$x=Copy-X;$x.folders[0].aces[0][$key]=$value;{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects asserted fields for unresolved identity' {$x=Copy-X;$x.principals[-1].kind='User';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects unexpected property on fixture' {$x=Copy-X;$x.extra='test';{Read-NTFFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded lab collection mocks' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null;$script:lp.targets=@($script:lp.targets[0]);$script:lp.targets[0].path='D:\Lab\Finance'
  Mock -ModuleName ADIGT.NTFS Initialize-NTFWindows {}
  Mock -ModuleName ADIGT.NTFS Read-NTFDrive {}
  Mock -ModuleName ADIGT.NTFS Read-NTFItem {param($Path) [pscustomobject]@{FullName=$Path;PSIsContainer=$true;Attributes=[IO.FileAttributes]::Directory}}
  Mock -ModuleName ADIGT.NTFS Read-NTFDescriptor {@{daclState='Present';canonical=$true;inheritanceProtected=$false;ownerSid='S-1-5-32-544';aces=@(@{sid='S-1-5-18';mask=2032127L;flags=0;type='Allow';supported=$true})}}
 }
 It 'requires authorization and lab policy' {{Get-NTFLabSnapshot $script:lp}|Should -Throw;{Get-NTFLabSnapshot $script:p -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-NTFWindows -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'checks each ancestor and reads ACL once, no clearance' {$x=Get-NTFLabSnapshot $script:lp -AuthorizeLabRead;$x.folders[0].daclState|Should -Be Present;$x.folders[0].aces.Count|Should -Be 1;@((Get-NTFFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-NTFItem -ModuleName ADIGT.NTFS -Times 2 -Exactly;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 1 -Exactly}
 It 'rejects reparse point in ancestor' {Mock -ModuleName ADIGT.NTFS Read-NTFItem {param($Path) [pscustomobject]@{FullName=$Path;PSIsContainer=$true;Attributes=[IO.FileAttributes]::ReparsePoint}};{Get-NTFLabSnapshot $script:lp -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'rejects redirected path' {Mock -ModuleName ADIGT.NTFS Read-NTFItem {[pscustomobject]@{FullName='D:\Other';PSIsContainer=$true;Attributes=[IO.FileAttributes]::Directory}};{Get-NTFLabSnapshot $script:lp -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'rejects non-directory' {Mock -ModuleName ADIGT.NTFS Read-NTFItem {param($Path) [pscustomobject]@{FullName=$Path;PSIsContainer=$false;Attributes=[IO.FileAttributes]::Normal}};{Get-NTFLabSnapshot $script:lp -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'rejects non-NTFS or non-fixed drive' {Mock -ModuleName ADIGT.NTFS Read-NTFDrive {throw 'Not NTFS'};{Get-NTFLabSnapshot $script:lp -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'rejects UNC even if bypassing policy reader' {$script:lp.targets[0].path='\\server\share';{Get-NTFLabSnapshot $script:lp -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-NTFDescriptor -ModuleName ADIGT.NTFS -Times 0 -Exactly}
 It 'access denied remains Unknown' {Mock -ModuleName ADIGT.NTFS Read-NTFDescriptor {throw 'Access denied'};$x=Get-NTFLabSnapshot $script:lp -AuthorizeLabRead;$x.folders[0].aclReadable|Should -BeFalse;$x.folders[0].daclState|Should -Be Unknown}
 It 'ACE cap gives unreadable evidence' {Mock -ModuleName ADIGT.NTFS Read-NTFDescriptor {@{daclState='Present';canonical=$true;inheritanceProtected=$false;ownerSid='S-1-5-32-544';aces=@(1..2001)}};$x=Get-NTFLabSnapshot $script:lp -AuthorizeLabRead;$x.folders[0].aclReadable|Should -BeFalse}
}
Describe 'CLI report' {
 It 'exports all rows and both languages' {
  $out=Join-Path $TestDrive 'report';$null=& (Join-Path $PSScriptRoot '../Get-ADNTFSAudit.ps1') -OutputDirectory $out
  $j=Get-Content "$out/evidence.json" -Raw|ConvertFrom-Json;$j.summary.total|Should -Be 58;$j.summary.pass|Should -Be 25;$j.summary.fail|Should -Be 21;$j.summary.unknown|Should -Be 10;$j.summary.notApplicable|Should -Be 2
  @(Import-Csv "$out/findings.csv").Count|Should -Be 58
  Get-Content "$out/report.en.html" -Raw|Should -Match 'NTFS permissions audit';Get-Content "$out/report.pt-BR.html" -Raw|Should -Match 'Auditoria de permissões NTFS';Test-Path "$out/audit.jsonl"|Should -BeTrue
  {& (Join-Path $PSScriptRoot '../Get-ADNTFSAudit.ps1') -OutputDirectory $out}|Should -Throw
 }
}
