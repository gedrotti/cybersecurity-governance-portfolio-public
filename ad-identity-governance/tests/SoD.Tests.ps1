BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.SoD.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/sod.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/sod.snapshot.json'
 $script:p=Read-SoDPolicy $script:pp;$script:x=Read-SoDFixture $script:xp $script:p;$script:r=@(Get-SoDFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n,$rule){$id='LAB-P{0:D3}' -f $n;$script:r|Where-Object {$_.personId -eq $id -and $_.ruleId -eq "LAB-SOD-$rule"}}
}
Describe 'Segregation of duties classification' {
 It 'person <n> rule <rule> yields <status> with <code>' -ForEach @(
  @{n=1;rule='PAY';status='Fail';code='SOD_CONFLICT'}
  @{n=2;rule='PAY';status='Fail';code='SOD_CONFLICT'}
  @{n=3;rule='IAM';status='Pass';code='NO_OBSERVED_CONFLICT'}
  @{n=4;rule='IAM';status='Pass';code='NO_OBSERVED_CONFLICT'}
  @{n=5;rule='PAY';status='Pass';code='EXCEPTION_RECORDED'}
  @{n=6;rule='PAY';status='Fail';code='EXCEPTION_EXPIRED'}
  @{n=7;rule='IAM';status='Fail';code='EXCEPTION_INVALID_APPROVER'}
  @{n=8;rule='IAM';status='Fail';code='EXCEPTION_INVALID_APPROVER'}
  @{n=9;rule='VENDOR';status='Fail';code='EXCEPTION_NOT_YET_APPROVED'}
  @{n=10;rule='CHANGE';status='Fail';code='EXCEPTION_INVALID_APPROVER'}
  @{n=11;rule='IAM';status='Fail';code='SOD_RESIDUAL_CONFLICT'}
  @{n=12;rule='PAY';status='Fail';code='SOD_CONFLICT'}
  @{n=13;rule='CHANGE';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=13;rule='IAM';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=13;rule='PAY';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=13;rule='VENDOR';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=14;rule='CHANGE';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=14;rule='IAM';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=14;rule='PAY';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=14;rule='VENDOR';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=15;rule='CHANGE';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=15;rule='IAM';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=15;rule='PAY';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=15;rule='VENDOR';status='Unknown';code='EVIDENCE_INCOMPLETE'}
  @{n=16;rule='IAM';status='Unknown';code='EXCEPTION_WITHOUT_OBSERVED_CONFLICT'}
  @{n=17;rule='IAM';status='Fail';code='SOD_CONFLICT'}
  @{n=17;rule='PAY';status='Fail';code='SOD_CONFLICT'}
  @{n=18;rule='VENDOR';status='Pass';code='EXCEPTION_RECORDED'}
  @{n=19;rule='CHANGE';status='Fail';code='EXCEPTION_INVALID_APPROVER'}
  @{n=20;rule='PAY';status='Pass';code='NO_OBSERVED_CONFLICT'}
  @{n=22;rule='PAY';status='Pass';code='EXCEPTION_RECORDED'}
 ) {$v=Find-R $n $rule;$v.status|Should -Be $status;$v.code|Should -Be $code}
 It 'emits unique deterministic rows' {$script:r.Count|Should -Be 31;@($script:r.id|Sort-Object -Unique).Count|Should -Be 31;(@(Get-SoDFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
 It 'detects same person across different GUIDs' {$v=Find-R 2 PAY;$v.leftEvidence|Should -Match '000000000002:Direct';$v.rightEvidence|Should -Match '000000000003:Direct'}
 It 'does not merge unrelated people' {(Find-R 3 IAM).rightEvidence|Should -Be '';(Find-R 4 IAM).leftEvidence|Should -Be ''}
 It 'preserves primary membership evidence' {(Find-R 12 PAY).rightEvidence|Should -Match ':Primary:'}
 It 'preserves disabled contributor and ignores valid exception' {$v=Find-R 11 IAM;$v.rightEvidence|Should -Match 'enabled=False';$v.code|Should -Be SOD_RESIDUAL_CONFLICT}
 It 'preserves compensating control evidence reference' {(Find-R 5 PAY).compensatingControlRef|Should -Be LAB-CONTROL-1}
 It 'risk comes from rule' {(Find-R 1 PAY).severity|Should -Be Critical;(Find-R 9 VENDOR).severity|Should -Be High}
 It 'uncatalogued group alone is outside conflict matrix' {@($script:r|Where-Object personId -eq 'LAB-P021').Count|Should -Be 0}
 It 'missing expected GUID is Unknown' {@($script:r|Where-Object personId -eq 'LAB-P015'|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'stale snapshot blocks all decisions' {$p=Copy-P;$p.fixtureAsOfUtc='2027-01-02T12:00:00Z';@((Get-SoDFinding $p $script:x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'future snapshot blocks all decisions' {$x=Copy-X;$x.capturedUtc='2026-12-31T00:00:00Z';@((Get-SoDFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete registry blocks all decisions' {$p=Copy-P;$p.registryComplete=$false;@((Get-SoDFinding $p $script:x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory blocks all decisions' {$x=Copy-X;$x.inventoryComplete=$false;@((Get-SoDFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'unmapped observed account blocks all decisions' {$x=Copy-X;$x.accounts[0].guid='50000000-0000-4000-8000-000000009999';$r=@(Get-SoDFinding $script:p $x);@($r|Where-Object status -ne Unknown).Count|Should -Be 0;($r|Where-Object id -eq SOD-SCOPE).code|Should -Be SCOPE_INCOMPLETE_OR_STALE}
 It 'empty scoped population returns not applicable' {$p=Copy-P;$p.principals=@();$p.exceptions=@();$x=Copy-X;$x.accounts=@();(Get-SoDFinding $p $x).status|Should -Be NotApplicable}
 It 'bound person-rule computation' {{Get-SoDFinding $script:p $script:x -MaxItems 10}|Should -Throw}
 It 'no independent approver data means no approved exception' {$x=Copy-X;$x.accounts=@($x.accounts|Where-Object guid -ne '50000000-0000-4000-8000-000000000090');$r=@(Get-SoDFinding $script:p $x);($r|Where-Object exceptionId -eq 'LAB-EX-1').code|Should -Be EXCEPTION_INVALID_APPROVER}
 It 'self approval is rejected even when owner is same person' {$p=Copy-P;$p.rules[1].ownerPersonId='LAB-P007';$r=@(Get-SoDFinding $p $script:x);($r|Where-Object exceptionId -eq 'LAB-EX-3').code|Should -Be EXCEPTION_INVALID_APPROVER}
}
Describe 'Policy and snapshot schema' {
 It 'rejects duplicate GUID in registry' {$p=Copy-P;$p.principals[1].guid=$p.principals[0].guid;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonfixture person IDs' {$p=Copy-P;$p.principals[0].personId='REAL';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate catalog group' {$p=Copy-P;$p.groups[1].sid=$p.groups[0].sid;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects unknown group in rule' {$p=Copy-P;$p.rules[0].rightSid='S-1-5-21-100-200-300-9999';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects rule with same SID on both sides' {$p=Copy-P;$p.rules[0].rightSid=$p.rules[0].leftSid;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects reversed duplicate conflict pair' {$p=Copy-P;$p.rules[1].leftSid=$p.rules[0].rightSid;$p.rules[1].rightSid=$p.rules[0].leftSid;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate rule ID' {$p=Copy-P;$p.rules[1].id=$p.rules[0].id;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects unknown rule owner' {$p=Copy-P;$p.rules[0].ownerPersonId='LAB-P999';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid risk' {$p=Copy-P;$p.rules[0].risk='Other';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects empty matrix' {$p=Copy-P;$p.rules=@();{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong domain' {$p=Copy-P;$p.domain='lab.example';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid snapshot threshold' {$p=Copy-P;$p.maxSnapshotAgeHours=721;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid time' {$p=Copy-P;$p.fixtureAsOfUtc='2026-02-30T00:00:00Z';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicated exception person-rule' {$p=Copy-P;$p.exceptions[1].personId=$p.exceptions[0].personId;$p.exceptions[1].ruleId=$p.exceptions[0].ruleId;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects unknown exception rule' {$p=Copy-P;$p.exceptions[0].ruleId='LAB-SOD-OTHER';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing compensating control reference' {$p=Copy-P;$p.exceptions[0].compensatingControlRef='';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing approval reference' {$p=Copy-P;$p.exceptions[0].reference='';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonfixture ticket' {$p=Copy-P;$p.exceptions[0].reference='REAL';{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects inverted exception window' {$p=Copy-P;$p.exceptions[0].expiresUtc=$p.exceptions[0].approvedUtc;{Read-SoDPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate observed account' {$x=Copy-X;$x.accounts[1].guid=$x.accounts[0].guid;{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects nonboolean enabled state' {$x=Copy-X;$x.accounts[0].enabled='true';{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects duplicate membership' {$x=Copy-X;$x.accounts[0].memberships+=@($x.accounts[0].memberships[0]);{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects multiple primary memberships' {$x=Copy-X;$x.accounts[0].memberships[0].source='Primary';$x.accounts[0].memberships[1].source='Primary';{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects nested source outside scope' {$x=Copy-X;$x.accounts[0].memberships[0].source='Nested';{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
 It 'rejects real snapshot ID' {$x=Copy-X;$x.id='production';{Read-SoDFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Guarded lab adapter' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  Mock -ModuleName ADIGT.SoD Read-SoDScopedMembership {@{id='fake-test';capturedUtc='2026-12-30T11:00:00Z';inventoryComplete=$true;accounts=@(@{guid='50000000-0000-4000-8000-000000000001';enabled=$true;complete=$true;memberships=@(@{sid='S-1-5-21-100-200-300-2401';source='Direct'},@{sid='S-1-5-21-100-200-300-2402';source='Primary'})})}}
 }
 It 'requires explicit authorization' {{Get-SoDLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example'}|Should -Throw;Should -Invoke Read-SoDScopedMembership -ModuleName ADIGT.SoD -Times 0 -Exactly}
 It 'blocks fixture mode' {{Get-SoDLabSnapshot $script:p dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-SoDScopedMembership -ModuleName ADIGT.SoD -Times 0 -Exactly}
 It 'preserves only membership evidence and forces unknown coverage' {
  $x=Get-SoDLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.accounts[0].memberships.Count|Should -Be 2;$x.inventoryComplete|Should -BeFalse;$x.accounts[0].complete|Should -BeFalse
  @((Get-SoDFinding $script:lp $x)|Where-Object status -ne Unknown).Count|Should -Be 0
  Should -Invoke Read-SoDScopedMembership -ModuleName ADIGT.SoD -Times 1 -Exactly -ParameterFilter {$Server -eq 'dc.lab.example' -and $SearchBase -eq 'OU=Lab,DC=lab,DC=example'}
 }
 It 'propagates query failure' {Mock -ModuleName ADIGT.SoD Read-SoDScopedMembership {throw 'query error'};{Get-SoDLabSnapshot $script:lp dc.lab.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
}
Describe 'CLI evidence' {
 It 'exports five files and bilingual HTML, refuses overwrite' {
  $o=Join-Path $TestDrive 'report';$s=& (Join-Path $PSScriptRoot '../Get-ADSoDViolations.ps1') -OutputDirectory $o
  $s.total|Should -Be 31;$s.pass|Should -Be 6;$s.fail|Should -Be 12;$s.unknown|Should -Be 13
  @(Get-ChildItem $o).Count|Should -Be 5
  @(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 31
  Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Segregation of duties audit'
  Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de segregação de funções'
  {& (Join-Path $PSScriptRoot '../Get-ADSoDViolations.ps1') -OutputDirectory $o}|Should -Throw
 }
 It 'blocks lab mode with fixture policy before query' {
  $o=Join-Path $TestDrive 'blocked';{& (Join-Path $PSScriptRoot '../Get-ADSoDViolations.ps1') -OutputDirectory $o -AuthorizeLabRead -Server dc.lab.example -SearchBase 'OU=Lab,DC=lab,DC=example'}|Should -Throw
  Test-Path $o|Should -BeFalse
 }
}
Describe 'Reused collector integration guards' {
 It 'rejects foreign DC through actual adapter before AD import' {
  $p=Copy-P;$p.mode='AuthorizedLab';$p.domain='lab.example';$p.fixtureAsOfUtc=$null
  {Get-SoDLabSnapshot $p dc.other.example 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Invalid lab DC FQDN*'
 }
 It 'rejects domain root through actual adapter before AD import' {
  $p=Copy-P;$p.mode='AuthorizedLab';$p.domain='lab.example';$p.fixtureAsOfUtc=$null
  {Get-SoDLabSnapshot $p dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Explicit simple lab OU required*'
 }
}
