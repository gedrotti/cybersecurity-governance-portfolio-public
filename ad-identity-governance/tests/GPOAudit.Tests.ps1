BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.GPOAudit.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/gpo-audit.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/gpo-audit.snapshot.json'
 $script:p=Read-GPAuditPolicy $script:pp;$script:x=Read-GPAuditFixture $script:xp $script:p;$script:r=@(Get-GPAuditFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Expand-ID($id){$id -creplace 'G(\d\d)(?=-|$)','00000000-0000-4000-8000-0000000000$1'}
 function Find-R($id,$rows=$script:r){$rows|Where-Object id -eq (Expand-ID $id)}
}
Describe 'GPO control decisions' {
 It 'control <id> yields <code> / <status>' -ForEach @(
 @{id='G01-SETTING-DomainFirewall';code='CONTROL_MATCH';status='Pass'}
 @{id='G01-SETTING-PrivateFirewall';code='SETTING_DEVIATION';status='Fail'}
 @{id='G01-SETTING-PublicFirewall';code='REQUIRED_SETTING_NOT_CONFIGURED';status='Fail'}
 @{id='G02-WMI';code='WMI_NOT_APPROVED';status='Fail'}
 @{id='G02-FILTER';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='G02-PERM-0003';code='UNAPPROVED_EDIT_DELEGATION';status='Fail'}
 @{id='G02-PERM-0004';code='UNAPPROVED_APPLY_GRANT';status='Fail'}
 @{id='G02-PERM-0005';code='UNAPPROVED_EDIT_DELEGATION';status='Fail'}
 @{id='G02-PERM-0006';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='G03-LINKS';code='UNLINKED_GPO';status='Fail'}
 @{id='G03-REVIEW';code='REVIEW_OVERDUE';status='Fail'}
 @{id='G04-LINKS';code='NO_ENABLED_LINK';status='Fail'}
 @{id='G04-STATUS';code='GPO_DISABLED';status='Fail'}
 @{id='G04-REVIEW';code='REVIEW_NOT_RECORDED';status='Fail'}
 @{id='G04-FILTER';code='NO_APPROVED_APPLY_GRANT';status='Fail'}
 @{id='G05-CONTENT';code='EMPTY_GPO';status='Fail'}
 @{id='G06-STATUS';code='REQUIRED_COMPUTER_SETTINGS_DISABLED';status='Fail'}
 @{id='G06-REVIEW';code='MODIFIED_AFTER_REVIEW';status='Fail'}
 @{id='G06-SETTING-DomainFirewall';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='G07-LINKS';code='ACTIVE_LINK_NOT_REQUIRED';status='NotApplicable'}
 @{id='G07-CONTENT';code='EMPTY_GPO_APPROVED';status='NotApplicable'}
 @{id='G07-WMI';code='WMI_REVIEW';status='NotApplicable'}
 @{id='G08-CONTENT';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='G08-REVIEW';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='G09-STATUS';code='PARTIAL_GPO_DISABLED';status='NotApplicable'}
 @{id='G10-FILTER';code='NO_APPROVED_APPLY_GRANT';status='Fail'}
 @{id='G11-REVIEW';code='CONTROL_MATCH';status='Pass'}
 @{id='G12-INVENTORY';code='EXPECTED_GPO_MISSING';status='Fail'}
 @{id='G13-INVENTORY';code='GPO_NOT_IN_APPROVED_BASELINE';status='Fail'}
 @{id='LAB-DOMAIN-LINK-G01';code='CONTROL_MATCH';status='Pass'}
 @{id='LAB-DOMAIN-LINK-G04';code='REQUIRED_LINK_DISABLED';status='Fail'}
 @{id='LAB-FINANCE-INHERITANCE';code='BLOCK_INHERITANCE_NOT_APPROVED';status='Fail'}
 @{id='LAB-FINANCE-LINK-G02';code='LINK_ORDER_OR_ENFORCEMENT_DEVIATION';status='Fail'}
 @{id='LAB-FINANCE-LINK-G13';code='LINK_NOT_IN_BASELINE';status='Fail'}
 @{id='LAB-HR-LINK-G08';code='REQUIRED_LINK_MISSING';status='Fail'}
 @{id='LAB-HR-LINK-G99';code='LINK_GPO_NOT_IN_INVENTORY';status='Fail'}
 @{id='LAB-IT-ORDER';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-IT-LINK-G05';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='LAB-SITE-INHERITANCE';code='SITE_BLOCK_NOT_APPLICABLE';status='NotApplicable'}
 @{id='LAB-SITE-LINK-G11';code='CONTROL_MATCH';status='Pass'}
 ) {$v=Find-R $id;$v.code|Should -Be $code;$v.status|Should -Be $status}
 It 'stable unique rows' {$script:r.Count|Should -Be 138;@($script:r.id|Sort-Object -Unique).Count|Should -Be 138;(@(Get-GPAuditFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
 It 'future or stale snapshot <date> yields only Unknown' -ForEach @(@{date='2026-12-01T12:00:00Z'},@{date='2027-01-01T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@(Get-GPAuditFinding $script:p $x|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'no global link evidence means unlinked unknown' {$x=Copy-X;$x.allLinksComplete=$false;(Find-R G03-LINKS @(Get-GPAuditFinding $script:p $x)).status|Should -Be Unknown}
 It 'missing site means unlinked unknown' {$x=Copy-X;$x.targets=@($x.targets|Where-Object id -ne LAB-SITE);(Find-R G03-LINKS @(Get-GPAuditFinding $script:p $x)).status|Should -Be Unknown}
 It 'incomplete catalog cannot prove absence or required link match' {$x=Copy-X;$x.gpoInventoryComplete=$false;$r=@(Get-GPAuditFinding $script:p $x);(Find-R G12-INVENTORY $r).status|Should -Be Unknown;(Find-R LAB-DOMAIN-LINK-G01 $r).status|Should -Be Unknown}
 It 'future review cannot pass' {$x=Copy-X;$x.gpos[0].reviewedUtc='2027-01-01T12:00:00Z';(Find-R G01-REVIEW @(Get-GPAuditFinding $script:p $x)).status|Should -Be Unknown}
 It 'missing review registry cannot prove overdue' {$x=Copy-X;$x.reviewRegistryComplete=$false;(Find-R G03-REVIEW @(Get-GPAuditFinding $script:p $x)).status|Should -Be Unknown}
 It 'duplicate order is indeterminate' {$x=Copy-X;$x.targets[0].links[1].order=$x.targets[0].links[0].order;(Find-R LAB-DOMAIN-ORDER @(Get-GPAuditFinding $script:p $x)).status|Should -Be Unknown}
}
Describe 'Strict policy and fixture input' {
 It 'reject invalid policy <key>' -ForEach @(
 @{key='schemaVersion';value=2},@{key='mode';value='Production'},@{key='domain';value='prod.example'},@{key='server';value='lab-dc.other.example'},@{key='reviewMaxDays';value=0},@{key='fixtureAsOfUtc';value='bad'},@{key='maxSnapshotAgeHours';value=0}
 ) {$p=Copy-P;$p[$key]=$value;{Read-GPAuditPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid GPO <key>' -ForEach @(@{key='id';value='bad'},@{key='requireActive';value='true'},@{key='allowEmpty';value=1},@{key='allowWmi';value='false'},@{key='editors';value=@('S-1-5-11')},@{key='settings';value=@{Other=1}},@{key='settings';value=@{DomainFirewall=3}}) {$p=Copy-P;$p.gpos[0][$key]=$value;{Read-GPAuditPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate GPO' {$p=Copy-P;$p.gpos+=@($p.gpos[0]);{Read-GPAuditPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate target' {$p=Copy-P;$p.targets+=@($p.targets[0]);{Read-GPAuditPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate required order' {$p=Copy-P;$p.targets[0].links[1].order=$p.targets[0].links[0].order;{Read-GPAuditPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid fixture <key>' -ForEach @(@{key='id';value='REAL'},@{key='domain';value='other.example'},@{key='server';value='other.example'},@{key='capturedUtc';value='bad'},@{key='gpoInventoryComplete';value='true'},@{key='allLinksComplete';value=1},@{key='reviewRegistryComplete';value=0}) {$x=Copy-X;$x[$key]=$value;{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject invalid GPO evidence <key>' -ForEach @(@{key='name';value='Real'},@{key='status';value='Enabled'},@{key='computerCount';value=$true},@{key='userCount';value=-1},@{key='wmiState';value='Maybe'},@{key='modifiedUtc';value='bad'},@{key='contentComplete';value=1},@{key='permissionsComplete';value='true'}) {$x=Copy-X;$x.gpos[0][$key]=$value;{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate observed GPO' {$x=Copy-X;$x.gpos+=@($x.gpos[0]);{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate observed target' {$x=Copy-X;$x.targets+=@($x.targets[0]);{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate observed link' {$x=Copy-X;$x.targets[0].links+=@($x.targets[0].links[0]);{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject out of scope target DN' {$x=Copy-X;$x.targets[0].dn='DC=other,DC=example';{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject unexpected secret fields' {$x=Copy-X;$x.gpos[0].password='fake';{Read-GPAuditFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Explicit laboratory adapter (mocked)' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example.net';$script:lp.server='lab-dc01.lab.example.net';$script:lp.fixtureAsOfUtc=$null
  $script:lp.targets=@($script:lp.targets|Where-Object kind -ne Site);foreach($t in $script:lp.targets){$t.dn=$t.dn.Replace('DC=corp,DC=example,DC=com','DC=lab,DC=example,DC=net')}
  Mock Initialize-GPAudit {} -ModuleName ADIGT.GPOAudit
  Mock Read-GPADDomain {[pscustomobject]@{DNSRoot='lab.example.net';DistinguishedName='DC=lab,DC=example,DC=net'}} -ModuleName ADIGT.GPOAudit
  Mock Read-GPOCatalog {[pscustomobject]@{Id='00000000-0000-4000-8000-000000000001';GpoStatus='AllSettingsEnabled';ModificationTime=[datetime]::UtcNow;WmiFilter=$null}} -ModuleName ADIGT.GPOAudit
  Mock Read-GPACL {[pscustomobject]@{Trustee=[pscustomobject]@{Sid='S-1-5-11'};Permission='GpoApply';Inherited=$false}} -ModuleName ADIGT.GPOAudit
  Mock Read-GPSetting {[pscustomobject]@{PolicyState='Set';ValueName='EnableFirewall';Type='DWord';Value=1}} -ModuleName ADIGT.GPOAudit
  Mock Read-GPDirectLinks {[pscustomobject]@{Path=$Target;GpoLinks=@();GpoInheritanceBlocked='No'}} -ModuleName ADIGT.GPOAudit
 }
 It 'requires opt-in' {{Get-GPAuditLabSnapshot $script:lp $script:lp.server}|Should -Throw;Should -Invoke Initialize-GPAudit -ModuleName ADIGT.GPOAudit -Times 0 -Exactly}
 It 'rejects mismatched server' {{Get-GPAuditLabSnapshot $script:lp 'lab-other.lab.example.net' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-GPAudit -ModuleName ADIGT.GPOAudit -Times 0 -Exactly}
 It 'rejects returned domain before catalog' {Mock Read-GPADDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.GPOAudit;{Get-GPAuditLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-GPOCatalog -ModuleName ADIGT.GPOAudit -Times 0 -Exactly}
 It 'captures limited metadata without declaring lab compliance' {$x=Get-GPAuditLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;$x.gpos.Count|Should -Be 1;$x.gpos[0].settings.DomainFirewall.value|Should -Be 1;$x.gpos[0].permissions[0].sid|Should -Be 'S-1-5-11';$x.gpos[0].wmiState|Should -Be Unknown;$x.gpoInventoryComplete|Should -BeFalse;@(Get-GPAuditFinding $script:lp $x|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-GPSetting -ModuleName ADIGT.GPOAudit -Times 3 -Exactly;Should -Invoke Read-GPACL -ModuleName ADIGT.GPOAudit -Times 1 -Exactly}
 It 'unknown registry lookup failure is retained' {Mock Read-GPSetting {throw 'denied'} -ModuleName ADIGT.GPOAudit;$x=Get-GPAuditLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;$x.gpos[0].settings.DomainFirewall.state|Should -Be Unknown}
 It 'no detailed queries for unapproved GPO' {Mock Read-GPOCatalog {[pscustomobject]@{Id='00000000-0000-4000-8000-000000000099'}} -ModuleName ADIGT.GPOAudit;$x=Get-GPAuditLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;Should -Invoke Read-GPACL -ModuleName ADIGT.GPOAudit -Times 0 -Exactly;Should -Invoke Read-GPSetting -ModuleName ADIGT.GPOAudit -Times 0 -Exactly}
}
