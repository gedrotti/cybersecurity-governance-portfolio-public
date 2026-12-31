BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.OUCompliance.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/ou-compliance.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/ou-compliance.snapshot.json'
 $script:p=Read-OUCPolicy $script:pp;$script:x=Read-OUCFixture $script:xp $script:p;$script:r=@(Get-OUCFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n){$name='LAB-OBJECT-{0:D3}' -f $n;$script:r|Where-Object objectName -eq $name}
}
Describe 'OU placement classification' {
 It 'object <n>: <code> <status>' -ForEach @(
@{n=1;code='PLACEMENT_MATCH';status='Pass'}
@{n=2;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=3;code='PLACEMENT_MATCH';status='Pass'}
@{n=4;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=5;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=6;code='PLACEMENT_MATCH';status='Pass'}
@{n=7;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=8;code='PLACEMENT_MATCH';status='Pass'}
@{n=9;code='PLACEMENT_MATCH';status='Pass'}
@{n=10;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=11;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=12;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=13;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=14;code='PLACEMENT_MATCH';status='Pass'}
@{n=15;code='DEFAULT_CONTAINER';status='Fail'}
@{n=16;code='DEFAULT_CONTAINER';status='Fail'}
@{n=17;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=18;code='PLACEMENT_MATCH';status='Pass'}
@{n=19;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=20;code='PLACEMENT_MATCH';status='Pass'}
@{n=21;code='DOMAIN_ROOT_PLACEMENT';status='Fail'}
@{n=22;code='PLACEMENT_MISMATCH';status='Fail'}
@{n=23;code='CLASSIFICATION_UNVERIFIED';status='Unknown'}
@{n=24;code='PLACEMENT_UNVERIFIED';status='Unknown'}
@{n=25;code='ACCOUNT_CLASS_CONFLICT';status='Unknown'}
@{n=26;code='DC_CLASS_CONFLICT';status='Unknown'}
@{n=27;code='CLASS_CONFLICT';status='Unknown'}
@{n=28;code='GROUP_CLASS_CONFLICT';status='Unknown'}
@{n=29;code='SYSTEM_OBJECT_HOLD';status='NotApplicable'}
@{n=30;code='SYSTEM_OBJECT_HOLD';status='NotApplicable'}
@{n=31;code='SYSTEM_STATUS_UNVERIFIED';status='Unknown'}
@{n=32;code='PLACEMENT_UNVERIFIED';status='Unknown'}
@{n=33;code='ACTUAL_OU_UNVERIFIED';status='Unknown'}
@{n=34;code='ACCOUNT_STATE_UNVERIFIED';status='Unknown'}
@{n=35;code='COMPUTER_STATE_UNVERIFIED';status='Unknown'}
@{n=36;code='CLASSIFICATION_UNVERIFIED';status='Unknown'}
@{n=37;code='GROUP_CATEGORY_UNVERIFIED';status='Unknown'}
@{n=38;code='PRIVILEGE_CLASS_CONFLICT';status='Unknown'}
@{n=39;code='PLACEMENT_MATCH';status='Pass'}
@{n=40;code='PLACEMENT_MATCH';status='Pass'}
@{n=41;code='PLACEMENT_MATCH';status='Pass'}
 ) {$v=Find-R $n;$v.code|Should -Be $code;$v.status|Should -Be $status}
 It 'privileged, service, server and DC deviations are high priority' {foreach($n in 4,5,7,12,13){(Find-R $n).severity|Should -Be High}}
 It 'nested and lookalike OUs are not automatically allowed' {foreach($n in 19,22){(Find-R $n).code|Should -Be PLACEMENT_MISMATCH}}
 It 'allowlisted second immediate parent accepted' {(Find-R 20).code|Should -Be PLACEMENT_MATCH}
 It 'both managed service account types supported' {foreach($n in 8,9){(Find-R $n).status|Should -Be Pass}}
 It 'default containers distinguish root' {(Find-R 15).code|Should -Be DEFAULT_CONTAINER;(Find-R 16).code|Should -Be DEFAULT_CONTAINER;(Find-R 21).code|Should -Be DOMAIN_ROOT_PLACEMENT}
 It 'no automatic move proposal' {@($script:r|Where-Object proposal -match 'Move|Delete|Remove|Set-').Count|Should -Be 0}
 It 'GUID and exact actual/allowed location included' {$v=Find-R 2;$v.objectGuid|Should -Be $script:x.objects[1].guid;$v.actualParent|Should -Be $script:p.placements.EmployeeFinance[0];$v.allowedParents|Should -Be $script:p.placements.EmployeeHR[0]}
 It 'missing target OU cannot clear or recommend moving' {$x=Copy-X;$x.knownOUs=@($x.knownOUs|Where-Object {$_ -ne $script:p.placements.EmployeeFinance[0]});(Get-OUCFinding $script:p $x|Where-Object objectName -eq LAB-OBJECT-001).code|Should -Be TARGET_OU_UNVERIFIED}
 It 'incomplete OU inventory prevents pass' {$x=Copy-X;$x.ouInventoryComplete=$false;@((Get-OUCFinding $script:p $x)|Where-Object status -eq Pass).Count|Should -Be 0}
 It 'stale or future capture cannot clear objects' -ForEach @(@{date='2026-12-27T12:00:00Z'},@{date='2026-12-31T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@((Get-OUCFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory cannot clear objects' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-OUCFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'empty inventory is not applicable' {$x=Copy-X;$x.objects=@();(Get-OUCFinding $script:p $x).code|Should -Be NO_OBJECTS_OBSERVED}
 It 'stable and unique findings' {$script:r.Count|Should -Be 41;@($script:r.id|Sort-Object -Unique).Count|Should -Be 41;(@(Get-OUCFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
}
Describe 'Strict policy and fixture validation' {
 It 'rejects invalid policy <key>' -ForEach @(
 @{key='domain';value='prod.example'},@{key='domainSid';value='S-1-5-21-1-2-3'},@{key='maxSnapshotAgeHours';value=0},@{key='fixtureAsOfUtc';value='2026-02-30T00:00:00Z'}
 ) {$p=Copy-P;$p[$key]=$value;{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects default container as destination' {$p=Copy-P;$p.placements.EmployeeFinance=@('CN=Users,DC=corp,DC=example,DC=com');{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects shared target across classifications' {$p=Copy-P;$p.placements.EmployeeHR=$p.placements.EmployeeFinance;{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate target within classification' {$p=Copy-P;$p.placements.EmployeeFinance+=@($p.placements.EmployeeFinance[0]);{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects external OU' {$p=Copy-P;$p.placements.EmployeeFinance=@('OU=LAB-FINANCE,DC=other,DC=example');{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects complex OU' {$p=Copy-P;$p.placements.EmployeeFinance=@('OU=LAB-FINANCE\,TEAM,DC=corp,DC=example,DC=com');{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing role' {$p=Copy-P;$p.placements.Remove('EmployeeFinance');{Read-OUCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid object <key>' -ForEach @(
 @{key='guid';value='invalid'},@{key='name';value='actual-user'},@{key='objectClass';value='contact'},@{key='dn';value='CN=LAB-OBJECT-001,OU=Finance,DC=corp,DC=example,DC=com'},@{key='dn';value='CN=LAB-OTHER,OU=LAB-FINANCE,DC=corp,DC=example,DC=com'},@{key='classification';value='Other'},@{key='classificationComplete';value='true'},@{key='placementReadable';value=1},@{key='enabled';value='true'},@{key='privilegedIndicator';value=0},@{key='dcIndicator';value=$true},@{key='systemReserved';value='false'},@{key='groupCategory';value='Security'}
 ) {$x=Copy-X;$x.objects[0][$key]=$value;{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate GUID' {$x=Copy-X;$x.objects[1].guid=$x.objects[0].guid;{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate DN' {$x=Copy-X;$x.objects[1].dn=$x.objects[0].dn;$x.objects[1].name=$x.objects[0].name;{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects unknown field' {$x=Copy-X;$x.objects[0].extra='test';{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate inventory OU' {$x=Copy-X;$x.knownOUs+=@($x.knownOUs[0]);{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects nonfixture OU inventory' {$x=Copy-X;$x.knownOUs+=@('OU=Finance,DC=corp,DC=example,DC=com');{Read-OUCFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded lab collector mock' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  Mock -ModuleName ADIGT.OUCompliance Initialize-OUCAD {}
  Mock -ModuleName ADIGT.OUCompliance Read-OUCDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-100-200-300'}}
  Mock -ModuleName ADIGT.OUCompliance Read-OUCObjects {[pscustomobject]@{ObjectGUID='70000000-0000-4000-8000-000000000001';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';ObjectClass='user';userAccountControl=512;adminCount=0;isCriticalSystemObject=$false;objectSid='S-1-5-21-100-200-300-2001'}}
  Mock -ModuleName ADIGT.OUCompliance Read-OUCOUs {[pscustomobject]@{DistinguishedName='OU=Lab,DC=lab,DC=example'}}
 }
 It 'requires authorization' {{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example'}|Should -Throw;Should -Invoke Initialize-OUCAD -ModuleName ADIGT.OUCompliance -Times 0 -Exactly}
 It 'rejects fixture mode' {{Get-OUCLabSnapshot $script:p dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-OUCAD -ModuleName ADIGT.OUCompliance -Times 0 -Exactly}
 It 'rejects foreign DC, domain root and escaped OU before import' {{Get-OUCLabSnapshot $script:lp dc.other.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;{Get-OUCLabSnapshot $script:lp dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab\,Other,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-OUCAD -ModuleName ADIGT.OUCompliance -Times 0 -Exactly}
 It 'scope and observed state but no registry and no clearance' {$x=Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead;$x.objects[0].enabled|Should -BeTrue;$x.objects[0].classification|Should -BeNullOrEmpty;$x.knownOUs[0]|Should -Be 'OU=Lab,DC=lab,DC=example';@((Get-OUCFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-OUCObjects -ModuleName ADIGT.OUCompliance -Times 1 -Exactly}
 It 'domain mismatch stops inventory' {Mock -ModuleName ADIGT.OUCompliance Read-OUCDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example';DomainSID='S-1-5-21-100-200-300'}};{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-OUCObjects -ModuleName ADIGT.OUCompliance -Times 0 -Exactly}
 It 'foreign returned OU rejected' {Mock -ModuleName ADIGT.OUCompliance Read-OUCOUs {[pscustomobject]@{DistinguishedName='OU=Other,DC=lab,DC=example'}};{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'foreign returned object rejected' {Mock -ModuleName ADIGT.OUCompliance Read-OUCObjects {[pscustomobject]@{ObjectGUID='70000000-0000-4000-8000-000000000001';DistinguishedName='CN=Example,OU=Other,DC=lab,DC=example';Name='Example';ObjectClass='user'}};{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'inventory cap fails closed' {Mock -ModuleName ADIGT.OUCompliance Read-OUCObjects {1..2001};{Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'observes disabled plus DC flags' {Mock -ModuleName ADIGT.OUCompliance Read-OUCObjects {[pscustomobject]@{ObjectGUID='70000000-0000-4000-8000-000000000001';DistinguishedName='CN=Example,OU=Lab,DC=lab,DC=example';Name='Example';ObjectClass='computer';userAccountControl=8194;adminCount=0;isCriticalSystemObject=$false}};$x=Get-OUCLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead;$x.objects[0].enabled|Should -BeFalse;$x.objects[0].dcIndicator|Should -BeTrue}
}
Describe 'CLI output' {
 It 'exports all artifacts and matching rows' {
  $out=Join-Path $TestDrive 'report';$null=& (Join-Path $PSScriptRoot '../Get-ADOUCompliance.ps1') -OutputDirectory $out
  $j=Get-Content "$out/evidence.json" -Raw|ConvertFrom-Json;$j.summary.total|Should -Be 41;$j.summary.pass|Should -Be 11;$j.summary.fail|Should -Be 14;$j.summary.unknown|Should -Be 14;$j.summary.notApplicable|Should -Be 2
  @(Import-Csv "$out/findings.csv").Count|Should -Be 41
  Get-Content "$out/report.en.html" -Raw|Should -Match 'OU placement compliance audit';Get-Content "$out/report.pt-BR.html" -Raw|Should -Match 'Auditoria de classificação em OUs';Test-Path "$out/audit.jsonl"|Should -BeTrue
  {& (Join-Path $PSScriptRoot '../Get-ADOUCompliance.ps1') -OutputDirectory $out}|Should -Throw
 }
}
