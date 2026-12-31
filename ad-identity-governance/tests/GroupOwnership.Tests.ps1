BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.GroupOwnership.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/group-ownership.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/group-ownership.snapshot.json'
 $script:p=Read-GOPolicy $script:pp;$script:x=Read-GOFixture $script:xp $script:p;$script:r=@(Get-GOFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n){$name='LAB-GROUP-{0:D3}' -f $n;$script:r|Where-Object groupName -eq $name}
}
Describe 'Group ownership classification' {
 It 'group <n>: <status> <code>' -ForEach @(
 @{n=1;status='Pass';code='OWNER_ATTESTED'}
 @{n=2;status='Pass';code='OWNER_ATTESTED'}
 @{n=3;status='Fail';code='OWNER_MISSING'}
 @{n=4;status='Fail';code='OWNER_NOT_FOUND'}
 @{n=5;status='Fail';code='OWNER_DISABLED'}
 @{n=6;status='Fail';code='OWNER_TYPE_REVIEW'}
 @{n=7;status='Fail';code='OWNER_TYPE_REVIEW'}
 @{n=8;status='Fail';code='OWNER_TYPE_REVIEW'}
 @{n=9;status='Fail';code='OWNER_MISMATCH'}
 @{n=10;status='Fail';code='REGISTRY_OWNER_MISSING'}
 @{n=11;status='Fail';code='ATTESTATION_MISSING'}
 @{n=12;status='Fail';code='ATTESTATION_EXPIRED'}
 @{n=13;status='Unknown';code='MANAGEDBY_UNVERIFIED'}
 @{n=14;status='Unknown';code='OWNER_LOOKUP_UNVERIFIED'}
 @{n=15;status='Unknown';code='OWNER_STATE_UNVERIFIED'}
 @{n=16;status='Unknown';code='REGISTRY_UNVERIFIED'}
 @{n=17;status='Unknown';code='ATTESTATION_FUTURE'}
 @{n=18;status='Unknown';code='PRIVILEGE_UNVERIFIED'}
 @{n=19;status='Unknown';code='PRIVILEGE_UNVERIFIED'}
 @{n=20;status='Fail';code='OWNER_MISSING'}
 @{n=21;status='Fail';code='OWNER_MISSING'}
 @{n=22;status='Fail';code='OWNER_DISABLED'}
 @{n=23;status='Pass';code='OWNER_ATTESTED'}
 @{n=24;status='Fail';code='SELF_REFERENCE'}
 @{n=25;status='Fail';code='OWNER_TYPE_REVIEW'}
 @{n=26;status='Pass';code='OWNER_ATTESTED'}
 @{n=27;status='Fail';code='OWNER_MISSING'}
 @{n=28;status='Fail';code='OWNER_MISSING'}
 ) {$v=Find-R $n;$v.status|Should -Be $status;$v.code|Should -Be $code}
 It 'prioritizes adminCount, configured SID and built-in SID' {foreach($n in 20,21,22){(Find-R $n).severity|Should -Be High;(Find-R $n).elevatedIndicator|Should -BeTrue}}
 It 'unknown privilege does not reduce priority' {(Find-R 28).severity|Should -Be High;(Find-R 28).elevatedIndicator|Should -BeFalse}
 It 'same GUID independently attested' {(Find-R 1).ownerGuid|Should -Be (Find-R 1).expectedOwnerGuid}
 It 'nonhuman and group owners are policy review, not Microsoft invalidity' {(Find-R 6).proposal|Should -Be ReviewOwnerType}
 It 'empty inventory is not applicable' {$x=Copy-X;$x.groups=@();(Get-GOFinding $script:p $x).code|Should -Be NO_GROUPS_OBSERVED}
 It 'stale or future snapshot cannot clear groups' -ForEach @(@{date='2026-12-27T12:00:00Z'},@{date='2026-12-31T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@((Get-GOFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory cannot clear groups' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-GOFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'unverified blank is not proven missing' {$x=Copy-X;$x.groups[2].managedByReadable=$false;($x.groups|Where-Object name -eq LAB-GROUP-003).managedBy|Should -BeNullOrEmpty;@(Get-GOFinding $script:p $x|Where-Object groupName -eq LAB-GROUP-003)[0].code|Should -Be MANAGEDBY_UNVERIFIED}
 It 'stable unique rows and only recommendations' {$script:r.Count|Should -Be 28;@($script:r.id|Sort-Object -Unique).Count|Should -Be 28;(@(Get-GOFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',');@($script:r|Where-Object proposal -match 'Delete|Remove|Set-').Count|Should -Be 0}
}
Describe 'Strict fixture scope and schema' {
 It 'rejects bad policy <key>' -ForEach @(
 @{key='domain';value='prod.example'},@{key='domainSid';value='S-1-5-21-1-2-3'},@{key='maxSnapshotAgeHours';value=0},@{key='maxAttestationAgeDays';value=3651},@{key='fixtureAsOfUtc';value='2026-02-30T00:00:00Z'},@{key='privilegedSids';value=@('S-1-5-21-1-2-3-2000')},@{key='privilegedSids';value=@('S-1-5-21-100-200-300-2021','S-1-5-21-100-200-300-2021')}
 ) {$p=Copy-P;$p[$key]=$value;{Read-GOPolicy (Save-J $p)}|Should -Throw}
 It 'rejects bad group <key>' -ForEach @(
 @{key='guid';value='invalid'},@{key='sid';value='S-1-5-21-1-2-3-2000'},@{key='name';value='real-user'},@{key='category';value='Other'},@{key='adminCount';value=-1},@{key='managedByReadable';value='true'},@{key='privilegeEvidenceComplete';value=1},@{key='registryComplete';value='true'},@{key='managedBy';value='CN=Actual,DC=corp,DC=example,DC=com'},@{key='lookup';value='Bogus'},@{key='ownerGuid';value='invalid'},@{key='ownerClass';value='unknown'},@{key='ownerEnabled';value='false'},@{key='expectedOwnerGuid';value='invalid'},@{key='attestedUtc';value='invalid'},@{key='ownerGuid';value=$null},@{key='managedBy';value=$null},@{key='expectedOwnerGuid';value=$null},@{key='ownerClass';value='group'},@{key='lookup';value='Unknown'}
 ) {$x=Copy-X;$x.groups[0][$key]=$value;{Read-GOFixture (Save-J $x) $script:p}|Should -Throw}
 It 'duplicate group GUID rejected' {$x=Copy-X;$x.groups[1].guid=$x.groups[0].guid;{Read-GOFixture (Save-J $x) $script:p}|Should -Throw}
 It 'duplicate group SID rejected' {$x=Copy-X;$x.groups[1].sid=$x.groups[0].sid;{Read-GOFixture (Save-J $x) $script:p}|Should -Throw}
 It 'unexpected property rejected' {$x=Copy-X;$x.groups[0].extra='test';{Read-GOFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded lab collector mock' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  Mock -ModuleName ADIGT.GroupOwnership Initialize-GOAD {}
  Mock -ModuleName ADIGT.GroupOwnership Read-GODomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-100-200-300'}}
  Mock -ModuleName ADIGT.GroupOwnership Read-GOGroups {[pscustomobject]@{ObjectGUID='60000000-0000-4000-8000-000000000001';SID='S-1-5-21-100-200-300-2001';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';GroupCategory='Security';managedBy='CN=Manager,OU=People,DC=lab,DC=example';adminCount=0}}
  Mock -ModuleName ADIGT.GroupOwnership Read-GOOwner {[pscustomobject]@{DistinguishedName='CN=Manager,OU=People,DC=lab,DC=example';ObjectGUID='60000000-0000-4000-8000-000000000099';ObjectClass='user';userAccountControl=512}}
 }
 It 'requires both approvals' {{Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;{Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeOwnerLookup}|Should -Throw;Should -Invoke Initialize-GOAD -ModuleName ADIGT.GroupOwnership -Times 0 -Exactly}
 It 'rejects out of scope server or base' {{Get-GOLabSnapshot $script:lp dc.other.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup}|Should -Throw;{Get-GOLabSnapshot $script:lp dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup}|Should -Throw;Should -Invoke Initialize-GOAD -ModuleName ADIGT.GroupOwnership -Times 0 -Exactly}
 It 'same-domain targeted lookup retains observed owner but no compliance verdict' {$x=Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup;$x.groups[0].lookup|Should -Be Found;$x.groups[0].ownerEnabled|Should -BeTrue;@((Get-GOFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-GOOwner -ModuleName ADIGT.GroupOwnership -Times 1 -Exactly}
 It 'lookup error remains unknown, not proven nonexistent' {Mock -ModuleName ADIGT.GroupOwnership Read-GOOwner {throw 'Access denied'};$x=Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup;$x.groups[0].lookup|Should -Be Unknown}
 It 'cross-domain owner is not queried' {Mock -ModuleName ADIGT.GroupOwnership Read-GOGroups {[pscustomobject]@{ObjectGUID='60000000-0000-4000-8000-000000000001';SID='S-1-5-21-100-200-300-2001';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';GroupCategory='Security';managedBy='CN=Manager,DC=other,DC=example';adminCount=0}};$x=Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup;$x.groups[0].lookup|Should -Be Unknown;Should -Invoke Read-GOOwner -ModuleName ADIGT.GroupOwnership -Times 0 -Exactly}
 It 'wrong returned DN is not accepted' {Mock -ModuleName ADIGT.GroupOwnership Read-GOOwner {[pscustomobject]@{DistinguishedName='CN=Other,DC=lab,DC=example';ObjectGUID='60000000-0000-4000-8000-000000000099';ObjectClass='user';userAccountControl=512}};$x=Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup;$x.groups[0].lookup|Should -Be Unknown}
 It 'UAC disabled flag correctly observed' {Mock -ModuleName ADIGT.GroupOwnership Read-GOOwner {[pscustomobject]@{DistinguishedName='CN=Manager,OU=People,DC=lab,DC=example';ObjectGUID='60000000-0000-4000-8000-000000000099';ObjectClass='user';userAccountControl=514}};$x=Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup;$x.groups[0].ownerEnabled|Should -BeFalse}
 It 'domain mismatch halts before inventory' {Mock -ModuleName ADIGT.GroupOwnership Read-GODomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example';DomainSID='S-1-5-21-100-200-300'}};{Get-GOLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeOwnerLookup}|Should -Throw;Should -Invoke Read-GOGroups -ModuleName ADIGT.GroupOwnership -Times 0 -Exactly}
}
Describe 'CLI output' {
 It 'exports all artifacts and matching rows' {
  $out=Join-Path $TestDrive 'report';$null=& (Join-Path $PSScriptRoot '../Get-ADGroupOwnership.ps1') -OutputDirectory $out
  $j=Get-Content "$out/evidence.json" -Raw|ConvertFrom-Json;$j.summary.total|Should -Be 28;$j.summary.pass|Should -Be 4;$j.summary.fail|Should -Be 17;$j.summary.unknown|Should -Be 7
  @(Import-Csv "$out/findings.csv").Count|Should -Be 28
  Get-Content "$out/report.en.html" -Raw|Should -Match 'Group ownership audit';Get-Content "$out/report.pt-BR.html" -Raw|Should -Match 'Auditoria de responsáveis';Test-Path "$out/audit.jsonl"|Should -BeTrue
  {& (Join-Path $PSScriptRoot '../Get-ADGroupOwnership.ps1') -OutputDirectory $out}|Should -Throw
 }
}
