BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.ServiceAccounts.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/service-accounts.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/service-accounts.snapshot.json'
 $script:p=Read-SAPolicy $script:pp;$script:x=Read-SAFixture $script:xp;$script:r=@(Get-SAAuditFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object subject -eq $id}
}
Describe 'Schema and policy' {
 It 'loads 32 accounts' {$script:x.accounts.Count|Should -Be 32}
 It 'rejects duplicate registry GUID' {$p=Copy-P;$p.registry[1].guid=$p.registry[0].guid;{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid owner state' {$p=Copy-P;$p.registry[0].ownerState='Bad';{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing owner ID with active state' {$p=Copy-P;$p.registry[0].ownerId=$null;{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing owner with ID' {$p=Copy-P;$p.registry[0].ownerState='Missing';{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate prefix' {$p=Copy-P;$p.candidatePrefixes=@('SVC','svc');{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonliteral prefix' {$p=Copy-P;$p.candidatePrefixes=@('.*');{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects foreign fixture domain' {$p=Copy-P;$p.domain='lab.example';{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects excessive age threshold' {$p=Copy-P;$p.maxPasswordAgeDays=5000;{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid UTC date' {$p=Copy-P;$p.fixtureAsOfUtc='2026-02-30T00:00:00Z';{Read-SAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects bad fixture GUID' {$x=Copy-X;$x.accounts[0].guid='bad';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate GUID' {$x=Copy-X;$x.accounts[1].guid=$x.accounts[0].guid;{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate ID' {$x=Copy-X;$x.accounts[1].id=$x.accounts[0].id;{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects invalid kind' {$x=Copy-X;$x.accounts[0].kind='Computer';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects string enabled' {$x=Copy-X;$x.accounts[0].enabled='true';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects negative SPN count' {$x=Copy-X;$x.accounts[0].spnCount=-1;{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects non-gMSA retrieval scope' {$x=Copy-X;$x.accounts[0].retrievalScope='Approved';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects gMSA retrieval N/A' {$x=Copy-X;$x.accounts[13].retrievalScope='NotApplicable';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects real-looking fixture name' {$x=Copy-X;$x.accounts[0].name='svc-real';{Read-SAFixture (Save-J $x)}|Should -Throw}
 It 'rejects unknown input fields including credential fields' {$x=Copy-X;$x.accounts[0].extra='bad';{Read-SAFixture (Save-J $x)}|Should -Throw}
}
Describe 'Fictional classification' {
 It 'classifies <id> as <status> with <severity>' -ForEach @(
@{id='LAB-S001';status='Pass';severity='Low'}
@{id='LAB-S002';status='Fail';severity='High'}
@{id='LAB-S003';status='Fail';severity='High'}
@{id='LAB-S004';status='Pass';severity='Low'}
@{id='LAB-S005';status='Unknown';severity='Medium'}
@{id='LAB-S006';status='Unknown';severity='Medium'}
@{id='LAB-S007';status='Fail';severity='High'}
@{id='LAB-S008';status='Fail';severity='High'}
@{id='LAB-S009';status='Unknown';severity='Medium'}
@{id='LAB-S010';status='Fail';severity='Critical'}
@{id='LAB-S011';status='Fail';severity='High'}
@{id='LAB-S012';status='Unknown';severity='Medium'}
@{id='LAB-S013';status='Unknown';severity='Medium'}
@{id='LAB-S014';status='Pass';severity='Low'}
@{id='LAB-S015';status='Fail';severity='High'}
@{id='LAB-S016';status='Unknown';severity='Medium'}
@{id='LAB-S017';status='Pass';severity='Low'}
@{id='LAB-S018';status='Unknown';severity='Medium'}
@{id='LAB-S019';status='Fail';severity='High'}
@{id='LAB-S020';status='Unknown';severity='Medium'}
@{id='LAB-S021';status='Unknown';severity='Medium'}
@{id='LAB-S022';status='NotApplicable';severity='Low'}
@{id='LAB-S023';status='Unknown';severity='Medium'}
@{id='LAB-S024';status='NotApplicable';severity='Low'}
@{id='LAB-S025';status='Unknown';severity='Critical'}
@{id='LAB-S026';status='Unknown';severity='Medium'}
@{id='LAB-S027';status='Fail';severity='High'}
@{id='LAB-S028';status='NotApplicable';severity='Low'}
@{id='LAB-S029';status='Unknown';severity='Medium'}
@{id='LAB-S030';status='Unknown';severity='Medium'}
@{id='LAB-S031';status='NotApplicable';severity='Low'}
@{id='LAB-S032';status='Unknown';severity='Medium'}
 ) {$v=Find-R $id;$v.status|Should -Be $status;$v.severity|Should -Be $severity}
 It 'recommends compatible migration without changing identity' {(Find-R LAB-S001).recommendationEn|Should -Match 'Assess gMSA migration'}
 It 'does not exempt vaulted never-expires account' {(Find-R LAB-S002).detailEn|Should -Match 'PASSWORD_NEVER_EXPIRES'}
 It 'does not penalize managed password age or expiration flags' {(Find-R LAB-S014).detailEn|Should -Not -Match 'PASSWORD_NEVER_EXPIRES|PASSWORD_AGE_EXCEEDED'}
 It 'treats adminCount as review indicator' {(Find-R LAB-S012).detailEn|Should -Match 'ADMINCOUNT_REVIEW'}
 It 'does not confirm SPN candidate' {(Find-R LAB-S021).detailEn|Should -Match 'confirmed=False'}
 It 'does not infer unregistered from partial registry' {$p=Copy-P;$p.registryComplete=$false;$r=@(Get-SAAuditFinding $p $script:x);($r|Where-Object subject -eq 'LAB-S019').status|Should -Be Unknown}
 It 'does not pass incomplete inventory' {$x=Copy-X;$x.inventoryComplete=$false;$r=@(Get-SAAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-S001').status|Should -Be Unknown}
 It 'empty scope is N/A' {$x=Copy-X;$x.accounts=@();(Get-SAAuditFinding $script:p $x).status|Should -Be NotApplicable}
 It 'unique finding ids' {@($script:r.id|Sort-Object -Unique).Count|Should -Be 32}
 It 'fixture date is deterministic' {(Find-R LAB-S004).detailEn|Should -Match 'passwordAgeDays=90'}
 It 'uses highest severity' {$x=Copy-X;$x.accounts[1].privilege='Critical';$r=@(Get-SAAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-S002').severity|Should -Be Critical}
}
Describe 'Guarded lab read-only collector' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  Mock -ModuleName ADIGT.ServiceAccounts Initialize-SAAD {}
  Mock -ModuleName ADIGT.ServiceAccounts Read-SADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-1-2-3'}}
  Mock -ModuleName ADIGT.ServiceAccounts Read-SAGroup {[pscustomobject]@{SID=$Sid;DistinguishedName="CN=$Sid,CN=Users,DC=lab,DC=example"}}
  Mock -ModuleName ADIGT.ServiceAccounts Read-SAUsers {[pscustomobject]@{SID='S-1-5-21-1-2-3-1001';DistinguishedName='CN=Test,OU=Lab,DC=lab,DC=example';ObjectGUID='10000000-0000-4000-8000-000000000001';SamAccountName='LAB-SVC-TEST';Enabled=$true;ObjectClass='user';PasswordNeverExpires=$true;PasswordLastSet=[datetime]::UtcNow;servicePrincipalName=@('fictional');adminCount=1;memberOf=@('CN=S-1-5-21-1-2-3-512,CN=Users,DC=lab,DC=example');primaryGroupID=513}}
  Mock -ModuleName ADIGT.ServiceAccounts Read-SAManaged {[pscustomobject]@{SID='S-1-5-21-1-2-3-1002';DistinguishedName='CN=Managed,OU=Lab,DC=lab,DC=example';ObjectGUID='10000000-0000-4000-8000-000000000014';SamAccountName='managed$';Enabled=$true;ObjectClass='msDS-GroupManagedServiceAccount';adminCount=0;primaryGroupID=515}}
 }
 It 'requires explicit authorization' {{Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example'}|Should -Throw}
 It 'rejects wrong DC' {{Get-SALabSnapshot $script:lp 'dc.other.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects domain root' {{Get-SALabSnapshot $script:lp 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects fixture mode' {{Get-SALabSnapshot $script:p 'dc.corp.example.com' 'OU=Lab,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
 It 'collects users and managed accounts, exact direct group indicator, no lab Pass' {
  $x=Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.accounts.Count|Should -Be 2;$x.accounts[0].privilege|Should -Be Critical;$x.accounts[1].kind|Should -Be gMSA;$x.accounts[1].retrievalScope|Should -Be Unknown
  $r=@(Get-SAAuditFinding $script:lp $x);@($r|Where-Object status -ne Unknown).Count|Should -Be 0
  Should -Invoke Read-SAGroup -ModuleName ADIGT.ServiceAccounts -Times 2 -Exactly
  Should -Invoke Read-SAUsers -ModuleName ADIGT.ServiceAccounts -Times 1 -Exactly
  Should -Invoke Read-SAManaged -ModuleName ADIGT.ServiceAccounts -Times 1 -Exactly
 }
 It 'rejects unexpected returned domain' {Mock -ModuleName ADIGT.ServiceAccounts Read-SADomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}};{Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects returned object outside scope' {Mock -ModuleName ADIGT.ServiceAccounts Read-SAUsers {[pscustomobject]@{SID='S-1-5-21-1-2-3-1001';DistinguishedName='CN=Test,OU=Other,DC=lab,DC=example';ObjectGUID='10000000-0000-4000-8000-000000000001'}};{Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects wrong group resolution' {Mock -ModuleName ADIGT.ServiceAccounts Read-SAGroup {[pscustomobject]@{SID='S-1-5-21-1-2-3-999';DistinguishedName='CN=Other,DC=lab,DC=example'}};{Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'fails closed on query error' {Mock -ModuleName ADIGT.ServiceAccounts Read-SAManaged {throw 'query error'};{Get-SALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
}
