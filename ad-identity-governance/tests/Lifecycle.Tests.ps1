BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Lifecycle.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/lifecycle.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/lifecycle.snapshot.json'
 $script:p=Read-LCPolicy $script:pp;$script:x=Read-LCFixture $script:xp;$script:r=@(Get-LCAuditFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object subject -eq $id}
}
Describe 'Lifecycle schema' {
 It 'loads 34 HR mappings and 30 AD objects' {$script:p.records.Count|Should -Be 34;$script:x.accounts.Count|Should -Be 30}
 It 'rejects duplicate registry GUID' {$p=Copy-P;$p.records[1].guid=$p.records[0].guid;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate registry ID' {$p=Copy-P;$p.records[1].id=$p.records[0].id;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid event' {$p=Copy-P;$p.records[0].event='Other';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects inconsistent same employee event' {$p=Copy-P;$p.records[1].employeeId=$p.records[0].employeeId;$p.records[1].effectiveUtc='2026-12-27T00:00:00Z';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid UTC event' {$p=Copy-P;$p.records[0].effectiveUtc='2026-02-30T00:00:00Z';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects non-UTC timestamp' {$p=Copy-P;$p.records[0].effectiveUtc='2026-12-30T00:00:00-03:00';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects negative SLA' {$p=Copy-P;$p.slaHours.Leaver=-1;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects oversized SLA' {$p=Copy-P;$p.slaHours.Mover=721;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong fixture domain' {$p=Copy-P;$p.domain='lab.example';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects required group outside allowlist' {$p=Copy-P;$p.records[0].allowedGroups=@();{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate groups' {$p=Copy-P;$p.records[0].allowedGroups+=@($p.records[0].allowedGroups[0]);{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonfixture group name' {$p=Copy-P;$p.records[0].allowedGroups=@('CN=Real,OU=LAB-GROUPS,DC=corp,DC=example,DC=com');{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid expected OU' {$p=Copy-P;$p.records[0].ou='DC=corp,DC=example,DC=com';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects leaver with role data' {$p=Copy-P;$p.records[19].department='LAB-NEW';{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects previous groups on Joiner' {$p=Copy-P;$p.records[0].previousGroups=@($p.records[0].allowedGroups[0]);{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate observed GUID' {$x=Copy-X;$x.accounts[1].guid=$x.accounts[0].guid;{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate observed ID' {$x=Copy-X;$x.accounts[1].id=$x.accounts[0].id;{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects string enabled' {$x=Copy-X;$x.accounts[0].enabled='true';{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects nonfictional employee ID' {$x=Copy-X;$x.accounts[0].employeeId='123';{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects invalid group coverage' {$x=Copy-X;$x.accounts[0].groupsComplete='yes';{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects foreign group DN' {$x=Copy-X;$x.accounts[0].directGroups=@('CN=LAB-BASELINE,OU=LAB-GROUPS,DC=other,DC=example');{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'rejects unexpected attribute' {$x=Copy-X;$x.accounts[0].secret='x';{Read-LCFixture (Save-J $x)}|Should -Throw}
 It 'accepts unbound Joiner before provisioning' {$script:p.records[1].guid|Should -BeNullOrEmpty}
 It 'rejects unbound Mover' {$p=Copy-P;$p.records[12].guid=$null;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'rejects overlapping unbound and mapped record' {$p=Copy-P;$p.records[31].guid=$null;{Read-LCPolicy (Save-J $p)}|Should -Throw}
 It 'accepts empty registry' {$p=Copy-P;$p.records=@();(Read-LCPolicy (Save-J $p)).records.Count|Should -Be 0}
}
Describe 'Fictional JML classification' {
 It 'classifies <id> as <status> with <severity>' -ForEach @(
@{id='LAB-L001';status='Pass';severity='Low'}
@{id='LAB-L002';status='Fail';severity='High'}
@{id='LAB-L003';status='Unknown';severity='Medium'}
@{id='LAB-L004';status='NotApplicable';severity='Low'}
@{id='LAB-L005';status='Fail';severity='High'}
@{id='LAB-L006';status='NotApplicable';severity='Low'}
@{id='LAB-L007';status='Fail';severity='High'}
@{id='LAB-L008';status='Fail';severity='Medium'}
@{id='LAB-L009';status='Fail';severity='Medium'}
@{id='LAB-L010';status='Fail';severity='High'}
@{id='LAB-L011';status='Unknown';severity='Medium'}
@{id='LAB-L012';status='Fail';severity='High'}
@{id='LAB-L013';status='Pass';severity='Low'}
@{id='LAB-L014';status='Fail';severity='High'}
@{id='LAB-L015';status='Unknown';severity='Medium'}
@{id='LAB-L016';status='Fail';severity='High'}
@{id='LAB-L017';status='Fail';severity='Medium'}
@{id='LAB-L018';status='NotApplicable';severity='Low'}
@{id='LAB-L019';status='Unknown';severity='Medium'}
@{id='LAB-L020';status='Pass';severity='Low'}
@{id='LAB-L021';status='Fail';severity='Critical'}
@{id='LAB-L022';status='Fail';severity='High'}
@{id='LAB-L023';status='Unknown';severity='Medium'}
@{id='LAB-L024';status='NotApplicable';severity='Low'}
@{id='LAB-L025';status='Unknown';severity='Medium'}
@{id='LAB-L026';status='Unknown';severity='Medium'}
@{id='LAB-L027';status='Unknown';severity='Medium'}
@{id='LAB-L028';status='Fail';severity='High'}
@{id='LAB-L029';status='Fail';severity='High'}
@{id='LAB-L030';status='Fail';severity='High'}
@{id='LAB-L031';status='Fail';severity='Critical'}
@{id='LAB-L032';status='Pass';severity='Low'}
@{id='LAB-L033';status='Pass';severity='Low'}
@{id='LAB-L034';status='Unknown';severity='Medium'}
@{id='LAB-A035';status='Fail';severity='High'}
@{id='LAB-A036';status='Unknown';severity='Medium'}
 ) {$v=Find-R $id;$v.status|Should -Be $status;$v.severity|Should -Be $severity}
 It 'flags early enabled before effective date' {(Find-R LAB-L005).detailEn|Should -Match 'EARLY_ENABLED'}
 It 'does not conclude deletion from absent leaver' {(Find-R LAB-L023).detailEn|Should -Match 'ACCOUNT_NOT_OBSERVED'}
 It 'recognizes an allowed retained former group' {(Find-R LAB-L033).detailEn|Should -Not -Match 'OBSOLETE_DIRECT_GROUP'}
 It 'flags unapproved group even inside mover SLA' {(Find-R LAB-L016).detailEn|Should -Match 'UNAPPROVED_DIRECT_GROUP'}
 It 'flags residual leaver direct groups' {(Find-R LAB-L022).detailEn|Should -Match 'LEAVER_RESIDUAL_DIRECT_GROUP'}
 It 'does not infer missing group from partial membership' {(Find-R LAB-L011).detailEn|Should -Not -Match 'REQUIRED_DIRECT_GROUP_MISSING'}
 It 'records expected and observed department' {(Find-R LAB-L008).detailEn|Should -Match 'expectedDepartment=LAB-NEW; observedDepartment=LAB-OLD'}
 It 'uses deadline boundary inclusive' {(Find-R LAB-L029).detailEn|Should -Match 'EXPECTED_ACCOUNT_NOT_OBSERVED'}
 It 'marks missing joiner Unknown on incomplete scope' {$x=Copy-X;$x.inventoryComplete=$false;$r=@(Get-LCAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-L002').status|Should -Be Unknown}
 It 'marks no hit Unknown on incomplete registry' {$p=Copy-P;$p.registryComplete=$false;$r=@(Get-LCAuditFinding $p $script:x);($r|Where-Object subject -eq 'LAB-L001').status|Should -Be Unknown;($r|Where-Object subject -eq 'LAB-A035').status|Should -Be Unknown}
 It 'supports explicitly approved second account' {(Find-R LAB-L032).status|Should -Be Pass}
 It 'uses highest observed risk' {$x=Copy-X;$a=$x.accounts|Where-Object id -eq 'LAB-A021';$a.directGroups=@($script:p.records[0].allowedGroups[1]);$r=@(Get-LCAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-L021').severity|Should -Be Critical}
 It 'uses configurable leaver grace with pending state' {$p=Copy-P;$p.slaHours.Leaver=1;$r=@(Get-LCAuditFinding $p $script:x);($r|Where-Object subject -eq 'LAB-L031').status|Should -Be Unknown;($r|Where-Object subject -eq 'LAB-L031').detailEn|Should -Match 'DISABLE_WINDOW'}
 It 'does not bind a candidate by employee ID alone' {$x=Copy-X;$a=$x.accounts[-1];$a.employeeId='LAB-E002';$r=@(Get-LCAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-L002').status|Should -Be Unknown;($r|Where-Object subject -eq 'LAB-L002').detailEn|Should -Match 'unboundCandidates=1';($r|Where-Object subject -eq $a.id).status|Should -Be Unknown}
 It 'does not bind multiple candidates by employee ID' {$x=Copy-X;$x.accounts[-1].employeeId='LAB-E002';$x.accounts[-2].employeeId='LAB-E002';$r=@(Get-LCAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-L002').detailEn|Should -Match 'unboundCandidates=2';($r|Where-Object subject -eq 'LAB-L002').status|Should -Be Unknown}
 It 'generates unique finding identifiers' {@($script:r.id|Sort-Object -Unique).Count|Should -Be 36}
 It 'empty complete scope N/A' {$p=Copy-P;$p.records=@();$x=Copy-X;$x.accounts=@();(Get-LCAuditFinding $p $x).status|Should -Be NotApplicable}
}
Describe 'Guarded lab collector' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  $script:lp.records=@($script:lp.records[0]);$script:lp.records[0].ou='OU=Lab,DC=lab,DC=example';$script:lp.records[0].allowedGroups=@('CN=Group,OU=Lab,DC=lab,DC=example');$script:lp.records[0].requiredGroups=@('CN=Group,OU=Lab,DC=lab,DC=example')
  Mock -ModuleName ADIGT.Lifecycle Initialize-LCAD {}
  Mock -ModuleName ADIGT.Lifecycle Read-LCDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-1-2-3'}}
  Mock -ModuleName ADIGT.Lifecycle Read-LCUsers {[pscustomobject]@{SID='S-1-5-21-1-2-3-1001';DistinguishedName='CN=Test\, User,OU=Lab,DC=lab,DC=example';ObjectGUID='20000000-0000-4000-8000-000000000001';SamAccountName='test';Enabled=$true;employeeID='LAB-E001';department='LAB-NEW';memberOf=@('CN=Group,OU=Lab,DC=lab,DC=example')}}
 }
 It 'requires authorization' {{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example'}|Should -Throw}
 It 'rejects wrong DC' {{Get-LCLabSnapshot $script:lp 'dc.other.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects root' {{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects fixture policy' {{Get-LCLabSnapshot $script:p 'dc.corp.example.com' 'OU=Lab,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
 It 'collects direct scoped evidence and handles escaped CN, never concludes Pass' {
  $x=Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.accounts.Count|Should -Be 1;$x.accounts[0].ou|Should -Be 'OU=Lab,DC=lab,DC=example';$x.accounts[0].directGroups.Count|Should -Be 1;$x.accounts[0].groupsComplete|Should -BeFalse
  $r=@(Get-LCAuditFinding $script:lp $x -AsOf ([DateTimeOffset]'2026-12-30T00:00:00Z'));@($r|Where-Object status -eq Pass).Count|Should -Be 0
  Should -Invoke Read-LCUsers -ModuleName ADIGT.Lifecycle -Times 1 -Exactly
 }
 It 'rejects returned outside OU' {Mock -ModuleName ADIGT.Lifecycle Read-LCUsers {[pscustomobject]@{SID='S-1-5-21-1-2-3-1001';DistinguishedName='CN=Test,OU=Other,DC=lab,DC=example';ObjectGUID='20000000-0000-4000-8000-000000000001'}};{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects foreign SID' {Mock -ModuleName ADIGT.Lifecycle Read-LCUsers {[pscustomobject]@{SID='S-1-5-21-1-2-4-1001';DistinguishedName='CN=Test,OU=Lab,DC=lab,DC=example';ObjectGUID='20000000-0000-4000-8000-000000000001'}};{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects returned wrong domain' {Mock -ModuleName ADIGT.Lifecycle Read-LCDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}};{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'stops on query failure' {Mock -ModuleName ADIGT.Lifecycle Read-LCUsers {throw 'query error'};{Get-LCLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
}
