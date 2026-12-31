BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.CrossDepartment.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/cross-department.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/cross-department.snapshot.json'
 $script:p=Read-CDPolicy $script:pp;$script:x=Read-CDFixture $script:xp $script:p;$script:r=@(Get-CDFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n,$sid){$g='40000000-0000-4000-8000-{0:D12}' -f $n;$script:r|Where-Object {$_.accountGuid -eq $g -and $(if($sid){$_.groupSid.EndsWith("-$sid")}else{-not $_.groupSid})}}
}
Describe 'Cross-department classification' {
 It 'classifies account <n>, group <sid>, <status>: <code>' -ForEach @(
  @{n=1;sid=2301;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=1;sid=2302;status='Fail';code='DEPARTMENT_NOT_ALLOWED'}
  @{n=1;sid=2303;status='Fail';code='DEPARTMENT_NOT_ALLOWED'}
  @{n=1;sid=2304;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=2;sid=2301;status='Fail';code='DEPARTMENT_NOT_ALLOWED'}
  @{n=2;sid=2302;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=3;sid=2302;status='Fail';code='DEPARTMENT_NOT_ALLOWED'}
  @{n=3;sid=2303;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=4;sid=2302;status='Pass';code='AUTHORIZED_EXCEPTION'}
  @{n=5;sid=2303;status='Fail';code='EXCEPTION_EXPIRED'}
  @{n=6;sid=2302;status='Fail';code='EXCEPTION_INVALID_BINDING'}
  @{n=7;sid=2303;status='Fail';code='EXCEPTION_NOT_YET_APPROVED'}
  @{n=8;sid=2302;status='Fail';code='EXCEPTION_INVALID_BINDING'}
  @{n=9;sid=2303;status='Unknown';code='DEPARTMENT_UNVERIFIED'}
  @{n=10;sid=2302;status='Unknown';code='DEPARTMENT_UNVERIFIED'}
  @{n=11;sid=2303;status='Unknown';code='DEPARTMENT_UNVERIFIED'}
  @{n=12;sid=2302;status='Unknown';code='DEPARTMENT_UNVERIFIED'}
  @{n=13;sid=2302;status='Fail';code='DEPARTMENT_NOT_ALLOWED'}
  @{n=13;sid=2304;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=14;sid=9999;status='Unknown';code='GROUP_NOT_CATALOGED'}
  @{n=15;sid=2302;status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=16;sid=0;status='Unknown';code='ACCOUNT_EVIDENCE_INCOMPLETE'}
  @{n=17;sid=2303;status='Fail';code='DISABLED_ACCOUNT_MEMBERSHIP'}
  @{n=18;sid=2302;status='Unknown';code='ACCOUNT_STATE_UNKNOWN'}
  @{n=19;sid=2303;status='Pass';code='DEPARTMENT_ALLOWED'}
  @{n=20;sid=2301;status='Pass';code='DEPARTMENT_ALLOWED'}
 ) {$v=Find-R $n $sid;$v.status|Should -Be $status;$v.code|Should -Be $code}
 It 'contains 26 distinct items' {$script:r.Count|Should -Be 26;@($script:r.id|Sort-Object -Unique).Count|Should -Be 26}
 It 'tracks primary separately' {(Find-R 1 2303).membershipSource|Should -Be Primary}
 It 'tracks critical resource' {(Find-R 1 2302).severity|Should -Be Critical}
 It 'preserves exception reference' {(Find-R 4 2302).exceptionReference|Should -Be LAB-TICKET-4}
 It 'rejects expired exception at exact expiry' {(Find-R 5 2303).code|Should -Be EXCEPTION_EXPIRED}
 It 'rejects self approval' {$p=Copy-P;$p.groups[1].ownerGuid=$p.exceptions[0].accountGuid;$p.exceptions[0].approverGuid=$p.exceptions[0].accountGuid;$r=@(Get-CDFinding $p $script:x);($r|Where-Object exceptionId -eq 'LAB-EX-4').code|Should -Be EXCEPTION_INVALID_BINDING}
 It 'does not assume permission from matching name' {$x=Copy-X;$x.accounts[0].memberships[0].sid='S-1-5-21-100-200-300-9998';$r=@(Get-CDFinding $script:p $x);($r|Where-Object groupSid -like '*-9998').status|Should -Be Unknown}
 It 'stale inventory all Unknown' {$p=Copy-P;$p.fixtureAsOfUtc='2027-01-02T12:00:00Z';$r=@(Get-CDFinding $p $script:x);@($r|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'future inventory all Unknown' {$x=Copy-X;$x.capturedUtc='2027-01-01T00:00:00Z';$r=@(Get-CDFinding $script:p $x);@($r|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete registry all Unknown' {$p=Copy-P;$p.registryComplete=$false;@((Get-CDFinding $p $script:x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory all Unknown' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-CDFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'no memberships not applicable' {$x=Copy-X;$x.accounts=@();(Get-CDFinding $script:p $x).status|Should -Be NotApplicable}
 It 'item cap fails closed' {{Get-CDFinding $script:p $script:x -MaxItems 2}|Should -Throw}
}
Describe 'Schema validation' {
 It 'rejects duplicate department' {$p=Copy-P;$p.departments[1].id=$p.departments[0].id;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects ambiguous OU' {$p=Copy-P;$p.departments[1].ou=$p.departments[0].ou;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects ambiguous department attribute' {$p=Copy-P;$p.departments[1].adDepartment=$p.departments[0].adDepartment;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects foreign OU' {$p=Copy-P;$p.departments[0].ou='OU=FIN,DC=other,DC=example';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong fixture domain' {$p=Copy-P;$p.domain='lab.example';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid timestamp' {$p=Copy-P;$p.fixtureAsOfUtc='2026-02-30T00:00:00Z';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid freshness' {$p=Copy-P;$p.maxSnapshotAgeHours=0;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate group SID' {$p=Copy-P;$p.groups[1].sid=$p.groups[0].sid;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects unknown allowed department' {$p=Copy-P;$p.groups[0].allowedDepartments=@('OPS');{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate allowed department' {$p=Copy-P;$p.groups[0].allowedDepartments=@('FIN','FIN');{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate identity' {$p=Copy-P;$p.principals[1].guid=$p.principals[0].guid;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects mismatched owner' {$p=Copy-P;$p.groups[0].ownerGuid=$p.groups[1].ownerGuid;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid risk' {$p=Copy-P;$p.groups[0].risk='Unknown';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate exception pair' {$p=Copy-P;$p.exceptions[1].accountGuid=$p.exceptions[0].accountGuid;$p.exceptions[1].groupSid=$p.exceptions[0].groupSid;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects exception for unclassified group' {$p=Copy-P;$p.exceptions[0].groupSid='S-1-5-21-100-200-300-9999';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects blank exception reference' {$p=Copy-P;$p.exceptions[0].reference='';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects inverted exception dates' {$p=Copy-P;$p.exceptions[0].expiresUtc=$p.exceptions[0].approvedUtc;{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects fixture non-LAB reference' {$p=Copy-P;$p.exceptions[0].reference='real';{Read-CDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate account' {$x=Copy-X;$x.accounts[1].guid=$x.accounts[0].guid;{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects string boolean' {$x=Copy-X;$x.accounts[0].enabled='true';{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate membership' {$x=Copy-X;$x.accounts[0].memberships+=@($x.accounts[0].memberships[0]);{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects multiple primary groups' {$x=Copy-X;$x.accounts[0].memberships[0].source='Primary';{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects unsupported membership source' {$x=Copy-X;$x.accounts[0].memberships[0].source='Nested';{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects real snapshot identifier' {$x=Copy-X;$x.id='production';{Read-CDFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded read-only collector' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null;$script:lp.groups=@($script:lp.groups[0],$script:lp.groups[1])
  Mock -ModuleName ADIGT.CrossDepartment Initialize-CDAD {}
  Mock -ModuleName ADIGT.CrossDepartment Read-CDDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-100-200-300'}}
  Mock -ModuleName ADIGT.CrossDepartment Read-CDGroup {[pscustomobject]@{SID=$Sid;GroupCategory='Security';DistinguishedName="CN=Group-$Sid,OU=Groups,DC=lab,DC=example"}}
  Mock -ModuleName ADIGT.CrossDepartment Read-CDUsers {[pscustomobject]@{SID='S-1-5-21-100-200-300-1001';DistinguishedName='CN=Test,OU=Lab,DC=lab,DC=example';ObjectGUID='40000000-0000-4000-8000-000000000001';Enabled=$true;department='Finance';memberOf=@('CN=Group-S-1-5-21-100-200-300-2301,OU=Groups,DC=lab,DC=example');primaryGroupID=2302}}
 }
 It 'requires authorization' {{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example'}|Should -Throw}
 It 'rejects wrong DC' {{Get-CDLabSnapshot $script:lp 'dc.other.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects root scope' {{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects fixture policy' {{Get-CDLabSnapshot $script:p 'dc.corp.example.com' 'OU=Lab,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
 It 'collects direct and primary separately without assurance' {
  $x=Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.accounts.Count|Should -Be 1;$x.accounts[0].ou|Should -Be 'OU=Lab,DC=lab,DC=example';$x.accounts[0].memberships.Count|Should -Be 2
  ($x.accounts[0].memberships|Where-Object source -eq Primary).sid|Should -Be 'S-1-5-21-100-200-300-2302'
  $x.inventoryComplete|Should -BeFalse;@((Get-CDFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0
  Should -Invoke Read-CDGroup -ModuleName ADIGT.CrossDepartment -Times 2 -Exactly;Should -Invoke Read-CDUsers -ModuleName ADIGT.CrossDepartment -Times 1 -Exactly
 }
 It 'rejects foreign group SID' {$script:lp.groups[0].sid='S-1-5-21-1-2-3-2301';{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects distribution group' {Mock -ModuleName ADIGT.CrossDepartment Read-CDGroup {[pscustomobject]@{SID=$Sid;GroupCategory='Distribution';DistinguishedName='CN=Group,DC=lab,DC=example'}};{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects inconsistent domain' {Mock -ModuleName ADIGT.CrossDepartment Read-CDDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}};{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'fails closed on query error' {Mock -ModuleName ADIGT.CrossDepartment Read-CDUsers {throw 'query error'};{Get-CDLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
}
Describe 'CLI evidence' {
 It 'exports all five files with bilingual reports' {
  $o=Join-Path $TestDrive 'report';$s=& (Join-Path $PSScriptRoot '../Get-ADCrossDepartmentAccess.ps1') -OutputDirectory $o
  $s.total|Should -Be 26;$s.pass|Should -Be 8;$s.fail|Should -Be 10;$s.unknown|Should -Be 8
  @(Get-ChildItem $o).Count|Should -Be 5
  @(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 26
  Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Cross-department access audit'
  Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de acessos entre departamentos'
  {& (Join-Path $PSScriptRoot '../Get-ADCrossDepartmentAccess.ps1') -OutputDirectory $o}|Should -Throw
 }
 It 'rejects lab mode with fixture policy before AD query' {
  $o=Join-Path $TestDrive 'blocked';{& (Join-Path $PSScriptRoot '../Get-ADCrossDepartmentAccess.ps1') -OutputDirectory $o -AuthorizeLabRead -Server dc.lab.example -SearchBase 'OU=Lab,DC=lab,DC=example'}|Should -Throw
  Test-Path $o|Should -BeFalse
 }
}
