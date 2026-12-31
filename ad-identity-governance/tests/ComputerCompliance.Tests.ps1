BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.ComputerCompliance.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/computer-compliance.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/computer-compliance.snapshot.json'
 $script:p=Read-CCPolicy $script:pp;$script:x=Read-CCFixture $script:xp $script:p;$script:r=@(Get-CCFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Find-R($id,$rows=$script:r){$v=$id -creplace '^C(\d\d)-','00000000-0000-4000-9000-0000000000$1-';$rows|Where-Object id -eq $v}
}
Describe 'Computer audit decisions' {
 It 'control <id> yields <code> / <status>' -ForEach @(
 @{id='CC-INVENTORY';code='CONTROL_MATCH';status='Pass'}
 @{id='C01-ENABLED';code='CONTROL_MATCH';status='Pass'}
 @{id='C01-OS';code='CONTROL_MATCH';status='Pass'}
 @{id='C01-DNS-UNIQUE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='C02-OS';code='OS_BASELINE_DEVIATION';status='Fail'}
 @{id='C02-LOGON';code='STALE_LOGON_METADATA';status='Fail'}
 @{id='C02-PASSWORD';code='STALE_MACHINE_PASSWORD_METADATA';status='Fail'}
 @{id='C03-OU';code='OU_DEVIATION';status='Fail'}
 @{id='C03-DNS';code='DNS_NAME_DEVIATION';status='Fail'}
 @{id='C04-ENABLED';code='ENABLEMENT_DEVIATION';status='Fail'}
 @{id='C04-ROLE';code='DC_ROLE_DEVIATION';status='Fail'}
 @{id='C04-LOGON';code='DISABLED_ACTIVITY_REVIEW';status='NotApplicable'}
 @{id='C05-ROLE';code='DC_ROLE_DEVIATION';status='Fail'}
 @{id='C06-DNS';code='DNS_NAME_DEVIATION';status='Fail'}
 @{id='C06-DNS-UNIQUE';code='DUPLICATE_DNS_NAME';status='Fail'}
 @{id='C07-DNS-UNIQUE';code='DUPLICATE_DNS_NAME';status='Fail'}
 @{id='C08-ENABLED';code='CONTROL_MATCH';status='Pass'}
 @{id='C08-PASSWORD';code='DISABLED_ACTIVITY_REVIEW';status='NotApplicable'}
 @{id='C09-LOGON';code='NEW_ASSET_GRACE';status='NotApplicable'}
 @{id='C09-PASSWORD';code='NEW_ASSET_GRACE';status='NotApplicable'}
 @{id='C10-LOGON';code='NO_TIMESTAMP_RECORDED';status='Fail'}
 @{id='C10-PASSWORD';code='NO_TIMESTAMP_RECORDED';status='Fail'}
 @{id='C11-LOGON';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='C11-PASSWORD';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='C12-OS';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='C12-ENABLED';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='C13-LOGON';code='CONTROL_MATCH';status='Pass'}
 @{id='C13-PASSWORD';code='CONTROL_MATCH';status='Pass'}
 @{id='C14-INVENTORY';code='EXPECTED_ASSET_MISSING';status='Fail'}
 @{id='C15-INVENTORY';code='UNREGISTERED_COMPUTER';status='Fail'}
 @{id='C15-ROLE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 ) {$r=Find-R $id;$r.code|Should -Be $code;$r.status|Should -Be $status}
 It 'stable report with unique IDs' {$script:r.Count|Should -Be 128;@($script:r.id|Sort-Object -Unique).Count|Should -Be 128;(@(Get-CCFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
 It 'stale or future evidence <date> is indeterminate' -ForEach @(@{date='2026-12-01T12:00:00Z'},@{date='2027-01-01T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@(Get-CCFinding $script:p $x|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'partial inventory all unknown' {$x=Copy-X;$x.inventoryComplete=$false;@(Get-CCFinding $script:p $x|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'unique DNS only with complete coverage' {$x=Copy-X;$x.computers[11].complete=$true;$x.computers[11].dnsHostName='lab-c12.corp.example.com';(Find-R C01-DNS-UNIQUE @(Get-CCFinding $script:p $x)).status|Should -Be Pass}
 It 'incomplete duplicate evidence cannot prove conflict' {$x=Copy-X;$x.computers[5].complete=$false;(Find-R C07-DNS-UNIQUE @(Get-CCFinding $script:p $x)).status|Should -Be Unknown}
 It 'exact new grace boundary no timestamp fails' {$x=Copy-X;$x.computers[8].createdUtc='2026-12-16T12:00:00Z';(Find-R C09-LOGON @(Get-CCFinding $script:p $x)).status|Should -Be Fail}
 It 'timestamp before creation unknown' {$x=Copy-X;$x.computers[0].createdUtc='2026-12-29T12:00:00Z';(Find-R C01-LOGON @(Get-CCFinding $script:p $x)).status|Should -Be Unknown}
 It 'null attribute does not mean never logged on' {$x=Copy-X;$x.computers[9].logonFileTime=$null;(Find-R C10-LOGON @(Get-CCFinding $script:p $x)).status|Should -Be Unknown}
 It 'missing approved asset never inferred in incomplete scope' {$x=Copy-X;$x.inventoryComplete=$false;(Find-R C14-INVENTORY @(Get-CCFinding $script:p $x)).status|Should -Be Unknown}
}
Describe 'Strict policy and snapshot' {
 It 'reject invalid policy <key>' -ForEach @(
 @{key='schemaVersion';value=2},@{key='mode';value='Production'},@{key='domain';value='other.example'},@{key='server';value='lab-dc.other.example'},@{key='searchBase';value='DC=corp,DC=example,DC=com'},@{key='inactiveDays';value=0},@{key='logonLagDays';value=-1},@{key='newGraceDays';value=0},@{key='passwordAgeDays';value=0},@{key='fixtureAsOfUtc';value='bad'},@{key='maxSnapshotAgeHours';value=721}
 ) {$p=Copy-P;$p[$key]=$value;{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate approved GUID' {$p=Copy-P;$p.approved+=@($p.approved[0]);{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid role' {$p=Copy-P;$p.approved[0].role='Unknown';{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid enablement' {$p=Copy-P;$p.approved[0].enabled='true';{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject external role OU' {$p=Copy-P;$p.roles.Workstation.ous=@('OU=External,DC=corp,DC=example,DC=com');{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject unexpected OS baseline fields' {$p=Copy-P;$p.roles.Workstation.osVersions[0].extra=1;{Read-CCPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid snapshot <key>' -ForEach @(@{key='id';value='REAL'},@{key='domain';value='other.example'},@{key='server';value='other.example'},@{key='searchBase';value='DC=corp,DC=example,DC=com'},@{key='capturedUtc';value='bad'},@{key='inventoryComplete';value='true'}) {$x=Copy-X;$x[$key]=$value;{Read-CCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject invalid computer <key>' -ForEach @(@{key='guid';value='bad'},@{key='name';value='REAL'},@{key='parentDN';value='DC=corp,DC=example,DC=com'},@{key='enabled';value='true'},@{key='isDC';value=1},@{key='os';value=1},@{key='osVersion';value=''},@{key='dnsHostName';value='prod.example.net'},@{key='createdUtc';value='bad'},@{key='logonFileTime';value=-1},@{key='pwdLastSet';value='0'},@{key='complete';value='true'}) {$x=Copy-X;$x.computers[0][$key]=$value;{Read-CCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate observed GUID' {$x=Copy-X;$x.computers+=@($x.computers[0]);{Read-CCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject unexpected secret attributes' {$x=Copy-X;$x.computers[0].password='fake';{Read-CCFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Explicit Windows lab collection (mocked)' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example.net';$script:lp.server='lab-dc01.lab.example.net';$script:lp.fixtureAsOfUtc=$null;$script:lp.searchBase='OU=LAB-MANAGED,DC=lab,DC=example,DC=net'
  foreach($r in $script:lp.roles.Values){$r.ous=@($r.ous|ForEach-Object {$_.Replace('DC=corp,DC=example,DC=com','DC=lab,DC=example,DC=net')})}
  Mock Initialize-CCLab {} -ModuleName ADIGT.ComputerCompliance
  Mock Read-CCDomain {[pscustomobject]@{DNSRoot='lab.example.net';DistinguishedName='DC=lab,DC=example,DC=net'}} -ModuleName ADIGT.ComputerCompliance
  Mock Read-CCComputers {[pscustomobject]@{ObjectGUID='00000000-0000-4000-9000-000000000001';Name='LAB-C01';DistinguishedName='CN=LAB-C01,OU=LAB-WORKSTATIONS,OU=LAB-MANAGED,DC=lab,DC=example,DC=net';Enabled=$true;userAccountControl=4096;OperatingSystem='Windows 11 Enterprise';OperatingSystemVersion='10.0 (26100)';dNSHostName='lab-c01.lab.example.net';whenCreated=[datetime]::UtcNow;lastLogonTimestamp=0L;pwdLastSet=0L}} -ModuleName ADIGT.ComputerCompliance
 }
 It 'requires opt-in' {{Get-CCLabSnapshot $script:lp $script:lp.server}|Should -Throw;Should -Invoke Initialize-CCLab -Times 0 -Exactly -ModuleName ADIGT.ComputerCompliance}
 It 'requires matching server' {{Get-CCLabSnapshot $script:lp 'lab-other.lab.example.net' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-CCLab -Times 0 -Exactly -ModuleName ADIGT.ComputerCompliance}
 It 'direct collector rejects domain root before RSAT import' {$script:lp.searchBase='DC=lab,DC=example,DC=net';{Get-CCLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-CCLab -Times 0 -Exactly -ModuleName ADIGT.ComputerCompliance}
 It 'rejects domain mismatch before reading computers' {Mock Read-CCDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.ComputerCompliance;{Get-CCLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-CCComputers -Times 0 -Exactly -ModuleName ADIGT.ComputerCompliance}
 It 'valid lab policy and explicit scoped query; no compliance conclusion' {$p=Read-CCPolicy (Save-J $script:lp);$x=Get-CCLabSnapshot $p $p.server -AuthorizeLabRead;$x.computers.Count|Should -Be 1;$x.computers[0].isDC|Should -BeFalse;$x.computers[0].dnsHostName|Should -Be 'lab-c01.lab.example.net';$x.inventoryComplete|Should -BeFalse;@(Get-CCFinding $p $x|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-CCComputers -Times 1 -Exactly -ModuleName ADIGT.ComputerCompliance -ParameterFilter {$Base -eq 'OU=LAB-MANAGED,DC=lab,DC=example,DC=net' -and $Server -eq 'lab-dc01.lab.example.net'}}
 It 'detects writable or read-only DC flag <uac>' -ForEach @(@{uac=8192},@{uac=83890176}) {Mock Read-CCComputers {[pscustomobject]@{ObjectGUID='00000000-0000-4000-9000-000000000001';Name='LAB-C01';DistinguishedName='CN=LAB-C01,OU=LAB-MANAGED,DC=lab,DC=example,DC=net';userAccountControl=$uac}} -ModuleName ADIGT.ComputerCompliance;$x=Get-CCLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;$x.computers[0].isDC|Should -BeTrue}
 It 'rejects out of scope returned object' {Mock Read-CCComputers {[pscustomobject]@{ObjectGUID='00000000-0000-4000-9000-000000000001';Name='LAB-C01';DistinguishedName='CN=LAB-C01,OU=LAB-OTHER,DC=lab,DC=example,DC=net'}} -ModuleName ADIGT.ComputerCompliance;{Get-CCLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw}
 It 'query failure propagates without partial snapshot' {Mock Read-CCComputers {throw 'Access denied'} -ModuleName ADIGT.ComputerCompliance;{Get-CCLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw}
}
