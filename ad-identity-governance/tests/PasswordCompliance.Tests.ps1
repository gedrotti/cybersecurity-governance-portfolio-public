BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.PasswordCompliance.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/password-compliance.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/password-compliance.snapshot.json'
 $script:p=Read-PWCPolicy $script:pp;$script:x=Read-PWCFixture $script:xp $script:p;$script:r=@(Get-PWCFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object id -eq $id}
}
Describe 'Policy and account decisions' {
 It 'finding <id> yields <code> <status>' -ForEach @(
 @{id='DOMAIN-minLength';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-history';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-complexity';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-reversible';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-minAgeSec';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-maxAgeSec';code='ROTATION_LIMIT_NOT_DEFINED';status='NotApplicable'}
 @{id='DOMAIN-lockoutThreshold';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-lockoutDurationSec';code='SETTING_MATCH';status='Pass'}
 @{id='DOMAIN-lockoutWindowSec';code='SETTING_MATCH';status='Pass'}
 @{id='LAB-PSO-WEAK-minLength';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-history';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-complexity';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-reversible';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-minAgeSec';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-lockoutThreshold';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-WEAK-lockoutDurationSec';code='LOCKOUT_DISABLED';status='NotApplicable'}
 @{id='LAB-PSO-WEAK-lockoutWindowSec';code='LOCKOUT_DISABLED';status='NotApplicable'}
 @{id='LAB-PSO-MANUAL-lockoutDurationSec';code='SETTING_MATCH';status='Pass'}
 @{id='LAB-PSO-INCONSISTENT-maxAgeSec';code='AGE_POLICY_INCONSISTENT';status='Fail'}
 @{id='LAB-PSO-INCONSISTENT-lockoutDurationSec';code='SETTING_DEVIATION';status='Fail'}
 @{id='LAB-PSO-INCOMPLETE-minLength';code='SETTING_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-DEFAULT-RESULT';code='RESULTANT_POLICY_RESOLVED';status='Pass'}
 @{id='LAB-PW-STRICT-RESULT';code='RESULTANT_POLICY_RESOLVED';status='Pass'}
 @{id='LAB-PW-STRICT-BASELINE';code='RESULTANT_POLICY_BASELINE_MATCH';status='Pass'}
 @{id='LAB-PW-STRICT-AGE';code='AGE_WITHIN_CONFIGURED_LIMIT';status='Pass'}
 @{id='LAB-PW-AGE-BOUNDARY-AGE';code='PASSWORD_AGE_AT_OR_OVER_LIMIT';status='Fail'}
 @{id='LAB-PW-AGE-OLD-AGE';code='PASSWORD_AGE_AT_OR_OVER_LIMIT';status='Fail'}
 @{id='LAB-PW-FLAGS-passwordNotRequired';code='PASSWORD_NOT_REQUIRED_FLAG';status='Fail'}
 @{id='LAB-PW-FLAGS-passwordNeverExpires';code='PASSWORD_NEVER_EXPIRES_FLAG';status='Fail'}
 @{id='LAB-PW-FLAGS-reversible';code='REVERSIBLE_ACCOUNT_FLAG';status='Fail'}
 @{id='LAB-PW-FLAGS-AGE';code='NONEXPIRY_FLAG_AGE';status='NotApplicable'}
 @{id='LAB-PW-DISABLED-passwordNotRequired';code='PASSWORD_NOT_REQUIRED_FLAG';status='Fail'}
 @{id='LAB-PW-DISABLED-AGE';code='DISABLED_AGE_REVIEW';status='NotApplicable'}
 @{id='LAB-PW-NEXT-LOGON-AGE';code='CHANGE_AT_NEXT_LOGON';status='NotApplicable'}
 @{id='LAB-PW-CONFLICT-AGE';code='CONFLICTING_PASSWORD_FLAGS';status='Unknown'}
 @{id='LAB-PW-FUTURE-AGE';code='FUTURE_PWD_TIMESTAMP';status='Unknown'}
 @{id='LAB-PW-SMARTCARD-AGE';code='SMARTCARD_AGE_REVIEW';status='Unknown'}
 @{id='LAB-PW-UNRESOLVED-RESULT';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-MISSING-PSO-RESULT';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-PARTIAL-passwordNotRequired';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-NULL-FLAGS-reversible';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-WEAK-BASELINE';code='RESULTANT_POLICY_DEVIATION';status='Fail'}
 @{id='LAB-PW-WEAK-AGE';code='PASSWORD_AGE_AT_OR_OVER_LIMIT';status='Fail'}
 @{id='LAB-PW-INCONSISTENT-AGE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-UNKNOWN-MAX-BASELINE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-NO-DATE-AGE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-PW-NO-ROTATION-OLD-AGE';code='NO_CONFIGURED_EXPIRATION';status='NotApplicable'}
 ) {$r=Find-R $id;$r.code|Should -Be $code;$r.status|Should -Be $status}
 It 'positive age uses captured UTC and exact seconds' {(Find-R LAB-PW-AGE-BOUNDARY-AGE).passwordAgeSeconds|Should -Be (90*86400);(Find-R LAB-PW-AGE-OLD-AGE).passwordAgeSeconds|Should -Be (91*86400)}
 It 'strong resultant PSO overrides default no expiration' {(Find-R LAB-PW-STRICT-AGE).policyId|Should -Be LAB-PSO-STRICT;(Find-R LAB-PW-STRICT-AGE).baseline|Should -Match '7776000'}
 It 'PSO precedence is not guessed from catalog' {$x=Copy-X;$x.psos[1].precedence=1;$r=Get-PWCFinding $script:p $x|Where-Object id -eq LAB-PW-STRICT-RESULT;$r.policyId|Should -Be LAB-PSO-STRICT}
 It 'disabled account flags remain medium-risk findings' {(Find-R LAB-PW-DISABLED-passwordNotRequired).severity|Should -Be Medium;(Find-R LAB-PW-FLAGS-passwordNotRequired).severity|Should -Be High}
 It 'optional rotation cap tests 0 and finite maximum' {$p=Copy-P;$p.baseline.maxAgeDaysLimit=60;$r=@(Get-PWCFinding $p $script:x);($r|Where-Object id -eq DOMAIN-maxAgeSec).status|Should -Be Fail;($r|Where-Object id -eq LAB-PSO-STRICT-maxAgeSec).status|Should -Be Fail;($r|Where-Object id -eq LAB-PSO-MANUAL-maxAgeSec).status|Should -Be Pass}
 It 'allow manual unlock baseline may be disabled' {$p=Copy-P;$p.baseline.allowManualUnlock=$false;(Get-PWCFinding $p $script:x|Where-Object id -eq LAB-PSO-MANUAL-lockoutDurationSec).status|Should -Be Fail}
 It 'never expires flag exception is separately reported' {$p=Copy-P;$p.baseline.allowNeverExpiresFlag=$true;(Get-PWCFinding $p $script:x|Where-Object id -eq LAB-PW-FLAGS-passwordNeverExpires).status|Should -Be NotApplicable}
 It 'complexity can be an explicitly alternative baseline' {$p=Copy-P;$p.baseline.requireComplexity=$false;(Get-PWCFinding $p $script:x|Where-Object id -eq LAB-PSO-WEAK-complexity).status|Should -Be NotApplicable}
 It 'stale or future snapshot <date> never determines compliance' -ForEach @(@{date='2026-12-27T12:00:00Z'},@{date='2026-12-31T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@((Get-PWCFinding $script:p $x)|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete policy inventory blocks resultant and policy findings' {$x=Copy-X;$x.policyInventoryComplete=$false;$r=@(Get-PWCFinding $script:p $x);@($r|Where-Object {$_.rowType -eq 'Policy' -and $_.status -ne 'Unknown'}).Count|Should -Be 0;($r|Where-Object id -eq LAB-PW-STRICT-RESULT).status|Should -Be Unknown;($r|Where-Object id -eq LAB-PW-FLAGS-passwordNotRequired).status|Should -Be Fail}
 It 'incomplete account inventory blocks all account decisions' {$x=Copy-X;$x.accountInventoryComplete=$false;@((Get-PWCFinding $script:p $x)|Where-Object {$_.rowType -eq 'Account' -and $_.status -ne 'Unknown'}).Count|Should -Be 0}
 It 'missing default policy cannot be inferred from PSO' {$x=Copy-X;$x.domainPolicy=$null;$r=@(Get-PWCFinding $script:p $x);($r|Where-Object id -eq LAB-PW-DEFAULT-RESULT).status|Should -Be Unknown;($r|Where-Object id -eq LAB-PW-STRICT-RESULT).status|Should -Be Pass}
 It 'empty complete account inventory is unknown scope' {$x=Copy-X;$x.accounts=@();(Get-PWCFinding $script:p $x|Where-Object id -eq PWC-ACCOUNT-INVENTORY).status|Should -Be Unknown}
 It 'missing reset window blocks finite lockout duration' {$x=Copy-X;$x.domainPolicy.lockoutWindowSec=$null;(Get-PWCFinding $script:p $x|Where-Object id -eq DOMAIN-lockoutDurationSec).status|Should -Be Unknown}
 It 'positive max age with absent minimum is conservative' {$x=Copy-X;$x.psos[0].settings.minAgeSec=$null;(Get-PWCFinding $script:p $x|Where-Object id -eq LAB-PW-STRICT-AGE).status|Should -Be Unknown}
 It 'stable unique rows' {$script:r.Count|Should -Be 176;@($script:r.id|Sort-Object -Unique).Count|Should -Be 176;(@(Get-PWCFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
}
Describe 'Strict input and scope' {
 It 'reject bad policy <key>' -ForEach @(
 @{key='schemaVersion';value=2},@{key='mode';value='Production'},@{key='domain';value='prod.example'},@{key='server';value='prod.corp.example.com'},@{key='server';value='lab-dc.other.example'},@{key='searchBase';value='DC=corp,DC=example,DC=com'},@{key='searchBase';value='OU=Users,DC=corp,DC=example,DC=com'},@{key='maxSnapshotAgeHours';value=0},@{key='fixtureAsOfUtc';value='2026-02-30T00:00:00Z'}
 ) {$p=Copy-P;$p[$key]=$value;{Read-PWCPolicy (Save-J $p)}|Should -Throw}
 It 'reject bad baseline <key>' -ForEach @(
 @{key='minLength';value=0},@{key='minHistory';value=25},@{key='requireComplexity';value='true'},@{key='minAgeDays';value=-1},@{key='maxAgeDaysLimit';value=0},@{key='maxAgeDaysLimit';value=1},@{key='maxLockoutThreshold';value=0},@{key='minLockoutDurationMinutes';value=0},@{key='minLockoutWindowMinutes';value=0},@{key='allowManualUnlock';value='true'},@{key='allowNeverExpiresFlag';value=1}
 ) {$p=Copy-P;$p.baseline[$key]=$value;{Read-PWCPolicy (Save-J $p)}|Should -Throw}
 It 'reject bad snapshot <key>' -ForEach @(@{key='id';value='PROD'},@{key='domain';value='other.example'},@{key='server';value='other.example'},@{key='searchBase';value='DC=corp,DC=example,DC=com'},@{key='capturedUtc';value='bad'},@{key='policyInventoryComplete';value='true'},@{key='accountInventoryComplete';value='true'}) {$x=Copy-X;$x[$key]=$value;{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad settings <key>' -ForEach @(@{key='minLength';value=-1},@{key='minLength';value='14'},@{key='history';value=9999},@{key='complexity';value='false'},@{key='reversible';value=0},@{key='maxAgeSec';value=-1},@{key='lockoutThreshold';value=-1},@{key='lockoutDurationSec';value=-1},@{key='lockoutWindowSec';value=1.5}) {$x=Copy-X;$x.domainPolicy[$key]=$value;{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad PSO <key>' -ForEach @(@{key='id';value='REAL'},@{key='precedence';value=0},@{key='precedence';value='1'}) {$x=Copy-X;$x.psos[0][$key]=$value;{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate PSO' {$x=Copy-X;$x.psos+=@($x.psos[0]);{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad account <key>' -ForEach @(@{key='id';value='REAL'},@{key='name';value='John'},@{key='guid';value='00000000-0000-0000-0000-000000000000'},@{key='enabled';value='true'},@{key='passwordNotRequired';value=1},@{key='passwordNeverExpires';value='false'},@{key='reversible';value=0},@{key='smartcardRequired';value=1},@{key='complete';value='true'},@{key='pwdLastSet';value=-1},@{key='pwdLastSet';value='0'},@{key='resultSource';value='Guess'},@{key='resultSource';value='PSO'},@{key='psoId';value='LAB-PSO-STRICT'}) {$x=Copy-X;$x.accounts[0][$key]=$value;{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate account GUID and ID' -ForEach @(@{key='guid'},@{key='id'}) {$x=Copy-X;$x.accounts[1][$key]=$x.accounts[0][$key];{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject unexpected secret field' {$x=Copy-X;$x.accounts[0].password='synthetic-example';{Read-PWCFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Authorized lab adapter (mocked only)' {
 BeforeEach {
  $script:lab=Copy-P;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example.net';$script:lab.server='lab-dc01.lab.example.net';$script:lab.searchBase='OU=LAB-Users,DC=lab,DC=example,DC=net';$script:lab.fixtureAsOfUtc=$null
  Mock Initialize-PWCAD -ModuleName ADIGT.PasswordCompliance {}
  Mock Read-PWCDomain -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{DNSRoot='lab.example.net';DistinguishedName='DC=lab,DC=example,DC=net'}}
  Mock Read-PWCOU -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{DistinguishedName='OU=LAB-Users,DC=lab,DC=example,DC=net'}}
  Mock Read-PWCDefault -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{MinPasswordLength=14;PasswordHistoryCount=24;ComplexityEnabled=$true;ReversibleEncryptionEnabled=$false;MinPasswordAge=[TimeSpan]::FromDays(1);MaxPasswordAge=[TimeSpan]::Zero;LockoutThreshold=10;LockoutDuration=[TimeSpan]::FromMinutes(15);LockoutObservationWindow=[TimeSpan]::FromMinutes(15)}}
  Mock Read-PWCPSOs -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{ObjectGUID='00000000-0000-4000-8000-000000000099';DistinguishedName='CN=LAB-PSO,CN=Password Settings Container,CN=System,DC=lab,DC=example,DC=net';Precedence=10;MinPasswordLength=16}}
  Mock Read-PWCUsers -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{ObjectGUID='00000000-0000-4000-8000-000000000001';DistinguishedName='CN=LAB-User,OU=LAB-Users,DC=lab,DC=example,DC=net';Enabled=$true;PasswordNotRequired=$false;PasswordNeverExpires=$false;AllowReversiblePasswordEncryption=$false;SmartcardLogonRequired=$false;pwdLastSet=0L;'msDS-ResultantPSO'='CN=LAB-PSO,CN=Password Settings Container,CN=System,DC=lab,DC=example,DC=net'}}
 }
 It 'lab requires explicit switch' {{Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase}|Should -Throw;Should -Invoke Initialize-PWCAD -ModuleName ADIGT.PasswordCompliance -Times 0 -Exactly}
 It 'reject server outside exact allowlist' {{Get-PWCLabSnapshot $script:lab 'lab-dc02.lab.example.net' $script:lab.searchBase -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-PWCAD -ModuleName ADIGT.PasswordCompliance -Times 0 -Exactly}
 It 'reject other OU' {{Get-PWCLabSnapshot $script:lab $script:lab.server 'OU=LAB-Other,DC=lab,DC=example,DC=net' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-PWCAD -ModuleName ADIGT.PasswordCompliance -Times 0 -Exactly}
 It 'reject returned wrong domain before policy query' {Mock Read-PWCDomain -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}};{Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-PWCDefault -ModuleName ADIGT.PasswordCompliance -Times 0 -Exactly}
 It 'reject returned wrong OU before user query' {Mock Read-PWCOU -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{DistinguishedName='OU=Other,DC=lab,DC=example,DC=net'}};{Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-PWCUsers -ModuleName ADIGT.PasswordCompliance -Times 0 -Exactly}
 It 'reads normalized metadata and retains all lab decisions Unknown' {$x=Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead;$x.domainPolicy.minAgeSec|Should -Be 86400;$x.domainPolicy.maxAgeSec|Should -Be 0;$x.accounts[0].psoId|Should -Be '00000000-0000-4000-8000-000000000099';$x.accounts[0].pwdLastSet|Should -Be 0;$x.accounts[0].name|Should -Be $x.accounts[0].guid;@((Get-PWCFinding $script:lab $x)|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-PWCUsers -ModuleName ADIGT.PasswordCompliance -Times 1 -Exactly -ParameterFilter {$SearchBase -eq 'OU=LAB-Users,DC=lab,DC=example,DC=net' -and $Server -eq 'lab-dc01.lab.example.net'}}
 It 'absent resultant attribute never implies default in lab' {Mock Read-PWCUsers -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{ObjectGUID='00000000-0000-4000-8000-000000000001';DistinguishedName='CN=LAB-User,OU=LAB-Users,DC=lab,DC=example,DC=net'}};$x=Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead;$x.accounts[0].resultSource|Should -Be Unknown;$x.accounts[0].pwdLastSet|Should -BeNullOrEmpty}
 It 'default read denial preserves unknown' {Mock Read-PWCDefault -ModuleName ADIGT.PasswordCompliance {throw 'denied'};$x=Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead;$x.domainPolicy|Should -BeNullOrEmpty}
 It 'PSO read denial does not invent default' {Mock Read-PWCPSOs -ModuleName ADIGT.PasswordCompliance {throw 'denied'};$x=Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead;$x.psos.Count|Should -Be 0;$x.accounts[0].resultSource|Should -Be Unknown}
 It 'out of scope account stops collection' {Mock Read-PWCUsers -ModuleName ADIGT.PasswordCompliance {[pscustomobject]@{ObjectGUID='00000000-0000-4000-8000-000000000001';DistinguishedName='CN=LAB-User,OU=OTHER,DC=lab,DC=example,DC=net'}};{Get-PWCLabSnapshot $script:lab $script:lab.server $script:lab.searchBase -AuthorizeLabRead}|Should -Throw}
}
Describe 'CLI evidence' {
 It 'exports all 176 rows with both reports, no duplicate IDs' {
  $out=Join-Path $TestDrive 'report';$r=& (Join-Path $PSScriptRoot '../Get-ADPasswordCompliance.ps1') -OutputDirectory $out
  $r.total|Should -Be 176;$r.pass|Should -Be 113;$r.fail|Should -Be 20;$r.unknown|Should -Be 32;$r.notApplicable|Should -Be 11
  @(Import-Csv (Join-Path $out 'findings.csv')).Count|Should -Be 176
  (Get-Content (Join-Path $out 'report.en.html') -Raw)|Should -Match 'AD password policy audit'
  (Get-Content (Join-Path $out 'report.pt-BR.html') -Raw)|Should -Match 'Auditoria de políticas de senha AD'
  (Get-Content (Join-Path $out 'audit.jsonl') -Raw|ConvertFrom-Json).event|Should -Be fixture_export_complete
  {& (Join-Path $PSScriptRoot '../Get-ADPasswordCompliance.ps1') -OutputDirectory $out}|Should -Throw
 }
 It 'wrong parameter mode fails without output' {$out=Join-Path $TestDrive 'wrong';{& (Join-Path $PSScriptRoot '../Get-ADPasswordCompliance.ps1') -OutputDirectory $out -AuthorizeLabRead -Server 'lab-dc' -SearchBase 'OU=LAB'}|Should -Throw;Test-Path $out|Should -BeFalse}
}
