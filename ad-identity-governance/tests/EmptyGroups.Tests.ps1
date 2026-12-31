BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.EmptyGroups.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/empty-groups.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/empty-groups.snapshot.json'
 $script:p=Read-EGPolicy $script:pp;$script:x=Read-EGFixture $script:xp $script:p;$script:r=@(Get-EGFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n){$name='LAB-GROUP-{0:D3}' -f $n;$script:r|Where-Object groupName -eq $name}
}
Describe 'Empty group classification' {
 It 'group <n> yields <status> and <code>' -ForEach @(
 @{n=1;status='Pass';code='NONEMPTY_OBSERVED'}
 @{n=2;status='Pass';code='NONEMPTY_OBSERVED'}
 @{n=3;status='Pass';code='NONEMPTY_OBSERVED'}
 @{n=4;status='Fail';code='EMPTY_REVIEW_CANDIDATE'}
 @{n=5;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=6;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=7;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=8;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=9;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=10;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 @{n=11;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 @{n=12;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 @{n=13;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 @{n=14;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 @{n=15;status='NotApplicable';code='RECENT_GROUP_HOLD'}
 @{n=16;status='NotApplicable';code='RECENT_GROUP_HOLD'}
 @{n=17;status='Unknown';code='MEMBERSHIP_UNVERIFIED'}
 @{n=18;status='Unknown';code='MEMBERSHIP_UNVERIFIED'}
 @{n=19;status='Unknown';code='DEPENDENCIES_UNVERIFIED'}
 @{n=20;status='Unknown';code='DEPENDENCIES_UNVERIFIED'}
 @{n=21;status='Unknown';code='PROTECTION_UNVERIFIED'}
 @{n=22;status='Unknown';code='AGE_UNVERIFIED'}
 @{n=23;status='Unknown';code='AGE_UNVERIFIED'}
 @{n=24;status='Fail';code='EMPTY_REVIEW_CANDIDATE'}
 @{n=25;status='Fail';code='EMPTY_REVIEW_CANDIDATE'}
 @{n=26;status='Pass';code='NONEMPTY_OBSERVED'}
 @{n=27;status='Fail';code='EMPTY_WITH_DEPENDENCY'}
 @{n=28;status='Unknown';code='PROTECTION_UNVERIFIED'}
 @{n=29;status='Unknown';code='AGE_UNVERIFIED'}
 @{n=30;status='NotApplicable';code='PROTECTED_GROUP_HOLD'}
 ) {$v=Find-R $n;$v.status|Should -Be $status;$v.code|Should -Be $code}
 It 'primary membership prevents false empty' {$v=Find-R 2;$v.directMemberCount|Should -Be 0;$v.primaryMemberCount|Should -Be 2;$v.proposal|Should -Be Retain}
 It 'parent is a dependency, not a member' {$v=Find-R 5;$v.parentGroupCount|Should -Be 1;$v.directMemberCount|Should -Be 0;$v.proposal|Should -Be ReviewDependency}
 It 'records actual synthetic reference' {(Find-R 6).knownReferences|Should -Be 'ACL:LAB-ACL-6'}
 It 'keeps distribution category' {(Find-R 9).category|Should -Be Distribution}
 It 'review never deletion' {@($script:r|Where-Object proposal -eq ReviewOnly).Count|Should -Be 3;@($script:r|Where-Object proposal -match 'Delete|Remove').Count|Should -Be 0}
 It 'stable unique rows' {$script:r.Count|Should -Be 30;@($script:r.id|Sort-Object -Unique).Count|Should -Be 30;(@(Get-EGFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
 It 'exact age boundaries accepted' {(Find-R 25).code|Should -Be EMPTY_REVIEW_CANDIDATE}
 It 'known positive membership does not prove completeness' {$v=Find-R 26;$v.membersComplete|Should -BeFalse;$v.proposal|Should -Be Retain}
 It 'known dependency blocks candidate even if other references incomplete' {(Find-R 27).proposal|Should -Be ReviewDependency}
 It 'stale snapshot all Unknown' {$p=Copy-P;$p.fixtureAsOfUtc='2027-01-02T12:00:00Z';@((Get-EGFinding $p $script:x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'future snapshot all Unknown' {$x=Copy-X;$x.capturedUtc='2026-12-31T12:00:00Z';@((Get-EGFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory all Unknown' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-EGFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'no groups NotApplicable' {$x=Copy-X;$x.groups=@();(Get-EGFinding $script:p $x).code|Should -Be NO_GROUPS_OBSERVED}
}
Describe 'Schema checks' {
 It 'rejects invalid fixture domain' {$p=Copy-P;$p.domain='lab.example';{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong fixture domain SID' {$p=Copy-P;$p.domainSid='S-1-5-21-1-2-3';{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects foreign protected SID' {$p=Copy-P;$p.protectedSids=@('S-1-5-21-1-2-3-2000');{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate protected SID' {$p=Copy-P;$p.protectedSids+=@($p.protectedSids[0]);{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid age' {$p=Copy-P;$p.minimumAgeDays=0;{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid unchanged threshold' {$p=Copy-P;$p.minimumUnchangedDays=3651;{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid freshness' {$p=Copy-P;$p.maxSnapshotAgeHours=0;{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects malformed UTC' {$p=Copy-P;$p.fixtureAsOfUtc='2026-02-30T00:00:00Z';{Read-EGPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate GUID' {$x=Copy-X;$x.groups[1].guid=$x.groups[0].guid;{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate SID' {$x=Copy-X;$x.groups[1].sid=$x.groups[0].sid;{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects foreign group SID' {$x=Copy-X;$x.groups[0].sid='S-1-5-21-1-2-3-2000';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects negative count' {$x=Copy-X;$x.groups[0].directCount=-1;{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects string count' {$x=Copy-X;$x.groups[0].primaryCount='0';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects invalid scope' {$x=Copy-X;$x.groups[0].scope='Other';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects invalid category' {$x=Copy-X;$x.groups[0].category='Other';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects invalid reference type' {$x=Copy-X;$x.groups[5].references[0].kind='OtherThing';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate reference' {$x=Copy-X;$x.groups[5].references+=@($x.groups[5].references[0]);{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects nonfixture reference' {$x=Copy-X;$x.groups[5].references[0].reference='real';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects string protection flag' {$x=Copy-X;$x.groups[0].protectedFromAccidentalDeletion='false';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects real group name' {$x=Copy-X;$x.groups[0].name='Production';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects nonfixture snapshot ID' {$x=Copy-X;$x.id='production';{Read-EGFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded read-only lab collector' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  Mock -ModuleName ADIGT.EmptyGroups Initialize-EGAD {}
  Mock -ModuleName ADIGT.EmptyGroups Read-EGDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-100-200-300'}}
  Mock -ModuleName ADIGT.EmptyGroups Read-EGGroups {[pscustomobject]@{ObjectGUID='60000000-0000-4000-8000-000000000001';SID='S-1-5-21-100-200-300-2001';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';GroupCategory='Security';GroupScope='Global';member=@();memberOf=@('CN=Parent,DC=lab,DC=example');adminCount=0;ProtectedFromAccidentalDeletion=$false;isCriticalSystemObject=$false;whenCreated=[datetime]'2025-01-01';whenChanged=[datetime]'2026-01-01'}}
  Mock -ModuleName ADIGT.EmptyGroups Read-EGPrimary {[pscustomobject]@{Name='Primary user'}}
 }
 It 'requires explicit lab authorization' {{Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeDomainPrimaryRead}|Should -Throw;Should -Invoke Initialize-EGAD -ModuleName ADIGT.EmptyGroups -Times 0 -Exactly}
 It 'requires additional domain-wide targeted primary read authorization' {{Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-EGAD -ModuleName ADIGT.EmptyGroups -Times 0 -Exactly}
 It 'blocks fixture mode' {{Get-EGLabSnapshot $script:p dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
 It 'blocks foreign DC' {{Get-EGLabSnapshot $script:lp dc.other.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
 It 'blocks root scope' {{Get-EGLabSnapshot $script:lp dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
 It 'collects primary presence beyond OU and withholds lab assurance' {
  $x=Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead
  $x.groups.Count|Should -Be 1;$x.groups[0].primaryCount|Should -Be 1;$x.groups[0].parentCount|Should -Be 1;$x.groups[0].membersComplete|Should -BeFalse;$x.inventoryComplete|Should -BeFalse
  @((Get-EGFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0
  Should -Invoke Read-EGPrimary -ModuleName ADIGT.EmptyGroups -Times 1 -Exactly -ParameterFilter {$DomainDN -eq 'DC=lab,DC=example' -and $Rid -eq 2001}
 }
 It 'preserves unknown primary count for builtin SID' {
  Mock -ModuleName ADIGT.EmptyGroups Read-EGGroups {[pscustomobject]@{ObjectGUID='60000000-0000-4000-8000-000000000001';SID='S-1-5-32-544';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';GroupCategory='Security';GroupScope='DomainLocal'}}
  (Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead).groups[0].primaryCount|Should -BeNullOrEmpty
  Should -Invoke Read-EGPrimary -ModuleName ADIGT.EmptyGroups -Times 0 -Exactly
 }
 It 'rejects mismatched domain SID' {Mock -ModuleName ADIGT.EmptyGroups Read-EGDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-1-2-3'}};{Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
 It 'fails closed on primary lookup error' {Mock -ModuleName ADIGT.EmptyGroups Read-EGPrimary {throw 'lookup failed'};{Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
 It 'fails closed on group query error' {Mock -ModuleName ADIGT.EmptyGroups Read-EGGroups {throw 'lookup failed'};{Get-EGLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead -AuthorizeDomainPrimaryRead}|Should -Throw}
}
Describe 'CLI evidence' {
 It 'exports five files and bilingual HTML; refuses overwrite' {
  $o=Join-Path $TestDrive 'report';$s=& (Join-Path $PSScriptRoot '../Get-ADEmptyGroups.ps1') -OutputDirectory $o
  $s.total|Should -Be 30;$s.pass|Should -Be 4;$s.fail|Should -Be 9;$s.unknown|Should -Be 9;$s.notApplicable|Should -Be 8
  @(Get-ChildItem $o).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 30
  Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Empty group audit'
  Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de grupos vazios'
  {& (Join-Path $PSScriptRoot '../Get-ADEmptyGroups.ps1') -OutputDirectory $o}|Should -Throw
 }
 It 'blocks lab mode with fixture policy' {$o=Join-Path $TestDrive 'blocked';{& (Join-Path $PSScriptRoot '../Get-ADEmptyGroups.ps1') -OutputDirectory $o -AuthorizeLabRead -AuthorizeDomainPrimaryRead -Server dc.lab.example -SearchBase 'OU=Lab,DC=lab,DC=example'}|Should -Throw;Test-Path $o|Should -BeFalse}
}
