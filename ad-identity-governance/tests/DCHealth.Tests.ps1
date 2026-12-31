BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.DCHealth.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/dc-health.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/dc-health.snapshot.json'
 $script:p=Read-DHPolicy $script:pp;$script:x=Read-DHFixture $script:xp $script:p;$script:r=@(Get-DHFinding $script:p $script:x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 30|Set-Content -LiteralPath $f;$f}
 function Find-R($id,$rows=$script:r){$key=$id -creplace '^DC(\d\d)-','lab-dc$1.corp.example.com-';$rows|Where-Object id -eq $key}
}
Describe 'Fixture decisions and coverage' {
 It 'control <id> yields <code> / <status>' -ForEach @(
 @{id='DH-COVERAGE';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-INVENTORY';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-site';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-gc';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-OS';code='INVENTORY_METADATA';status='NotApplicable'}
 @{id='DC01-UPTIME';code='INVENTORY_METADATA';status='NotApplicable'}
 @{id='DC01-DISK';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-ipv4';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-ipv6';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-gateway4';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-gateway6';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-dns4';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-dns6';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-dhcp4';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-NIC-1-dhcp6';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-SVC-NTDS';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-SHARE-SYSVOL';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-TIME-SOURCE';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-TIME-OFFSET';code='CONTROL_MATCH';status='Pass'}
 @{id='DC01-REPL-COVERAGE';code='CONTROL_MATCH';status='Pass'}
 @{id='DC02-site';code='DC_ROLE_OR_SITE_DEVIATION';status='Fail'}
 @{id='DC02-gc';code='DC_ROLE_OR_SITE_DEVIATION';status='Fail'}
 @{id='DC02-DISK';code='SYSTEM_DISK_LOW';status='Fail'}
 @{id='DC02-NIC-1';code='NIC_INVENTORY_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-ipv4';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-gateway4';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-dns4';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-dns6';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-dnsSuffix';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-registerAddresses';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-NIC-2-dhcp4';code='NETWORK_BASELINE_DEVIATION';status='Fail'}
 @{id='DC02-SVC-DNS';code='ESSENTIAL_SERVICE_NOT_RUNNING';status='Fail'}
 @{id='DC02-SVC-DFSR';code='ESSENTIAL_SERVICE_NOT_RUNNING';status='Fail'}
 @{id='DC02-SHARE-NETLOGON';code='ESSENTIAL_SHARE_MISSING';status='Fail'}
 @{id='DC02-TIME-MODE';code='TIME_MODE_DEVIATION';status='Fail'}
 @{id='DC02-TIME-SOURCE';code='TIME_SOURCE_DEVIATION';status='Fail'}
 @{id='DC02-TIME-OFFSET';code='CLOCK_OFFSET_DEVIATION';status='Fail'}
 @{id='DC02-REPL-FAILURES';code='REPLICATION_FAILURES';status='Fail'}
 @{id='DC02-REPL-COVERAGE';code='REPLICATION_TOPOLOGY_DEVIATION';status='Fail'}
 @{id='DC02-REPL-1';code='STALE_REPLICATION';status='Fail'}
 @{id='DC02-REPL-2';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC02-REPL-3';code='PARTNER_REPLICATION_ERROR';status='Fail'}
 @{id='DC02-REPL-5';code='EXPECTED_PARTNER_MISSING';status='Fail'}
 @{id='DC02-REPL-6';code='UNEXPECTED_PARTNER';status='Fail'}
 @{id='DC03-rodc';code='CONTROL_MATCH';status='Pass'}
 @{id='DC03-NIC-1';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC03-SVC-NTDS';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC03-SHARE-SYSVOL';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC03-TIME-SOURCE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC03-REPL-COVERAGE';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='DC04-INVENTORY';code='DC_MISSING';status='Fail'}
 @{id='DC99-INVENTORY';code='DC_UNAPPROVED';status='Fail'}
 @{id='DNS-LAB-R1-LDAP';code='CONTROL_MATCH';status='Pass'}
 @{id='DNS-LAB-R2-LDAP';code='DNS_RECORD_DEVIATION';status='Fail'}
 @{id='DNS-LAB-R2-KERBEROS';code='DNS_RECORD_DEVIATION';status='Fail'}
 @{id='DNS-LAB-R2-PDC';code='DNS_RECORD_DEVIATION';status='Fail'}
 @{id='DNS-LAB-R2-A-2';code='DNS_RECORD_DEVIATION';status='Fail'}
 @{id='DNS-LAB-R2-PTR-2';code='DNS_RECORD_DEVIATION';status='Fail'}
 @{id='DNS-LAB-R2-AAAA-3';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='FSMO-PDCEmulator';code='FSMO_HOLDER_DEVIATION';status='Fail'}
 @{id='FSMO-InfrastructureMaster';code='FSMO_HOLDER_DEVIATION';status='Fail'}
 @{id='FSMO-SchemaMaster';code='EVIDENCE_UNVERIFIED';status='Unknown'}
 @{id='FSMO-RIDMaster';code='CONTROL_MATCH';status='Pass'}
 ) {$r=Find-R $id;$r.code|Should -Be $code;$r.status|Should -Be $status}
 It 'unique deterministic rows' { $script:r.Count|Should -Be 164;@($script:r.id|Sort-Object -Unique).Count|Should -Be 164;(@(Get-DHFinding $script:p $script:x).id -join ',')|Should -Be ($script:r.id -join ',')}
 It 'stale or future capture <date> invalidates all conclusions' -ForEach @(@{date='2026-12-01T12:00:00Z'},@{date='2027-01-01T12:00:00Z'}) {$x=Copy-X;$x.capturedUtc=$date;@(Get-DHFinding $script:p $x|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete DC inventory cannot infer missing DC or FSMO but independent DNS can be evaluated' {$x=Copy-X;$x.inventoryComplete=$false;$r=@(Get-DHFinding $script:p $x);(Find-R DC04-INVENTORY $r).status|Should -Be Unknown;(Find-R FSMO-PDCEmulator $r).status|Should -Be Unknown;(Find-R DNS-LAB-R1-LDAP $r).status|Should -Be Pass}
 It 'DNS order matters even when same servers' {$x=Copy-X;[array]::Reverse($x.controllers[0].interfaces[0].dns4);(Find-R DC01-NIC-1-dns4 @(Get-DHFinding $script:p $x)).status|Should -Be Fail}
 It 'empty array differs from unknown DNS configuration' {$x=Copy-X;$x.controllers[0].interfaces[0].dns4=@();(Find-R DC01-NIC-1-dns4 @(Get-DHFinding $script:p $x)).status|Should -Be Fail;$x.controllers[0].interfaces[0].dns4=$null;(Find-R DC01-NIC-1-dns4 @(Get-DHFinding $script:p $x)).status|Should -Be Unknown}
 It 'IPv6 addresses normalized before comparison' {$x=Copy-X;$x.controllers[0].interfaces[0].ipv6=@('2001:0db8:0000:0000:0000:0000:0000:0011/64');$s=Read-DHFixture (Save-J $x) $script:p;(Find-R DC01-NIC-1-ipv6 @(Get-DHFinding $script:p $s)).status|Should -Be Pass}
 It 'offset boundary accepted and negative offset evaluated absolute' {$x=Copy-X;$x.controllers[0].clockOffsetSeconds=-30;(Find-R DC01-TIME-OFFSET @(Get-DHFinding $script:p $x)).status|Should -Be Pass;$x.controllers[0].clockOffsetSeconds=-31;(Find-R DC01-TIME-OFFSET @(Get-DHFinding $script:p $x)).status|Should -Be Fail}
 It 'extra interface details retained without approved baseline' {(Find-R DC02-NIC-1-ipv4).observed|Should -Be '198.51.100.8/24';(Find-R DC02-NIC-1-ipv4).status|Should -Be Unknown;(Find-R DC03-NIC-1-ipv4).status|Should -Be Unknown}
 It 'missing clock offset never becomes zero' {$x=Copy-X;$x.controllers[0].clockOffsetSeconds=$null;(Find-R DC01-TIME-OFFSET @(Get-DHFinding $script:p $x)).status|Should -Be Unknown}
 It 'replication success exactly at threshold passes' {$x=Copy-X;$x.controllers[0].replication[0].lastSuccessUtc='2026-12-29T12:00:00Z';$r=Get-DHFinding $script:p $x|Where-Object {$_.subject -eq 'lab-dc01.corp.example.com' -and $_.control -eq 'lab-dc02.corp.example.com|DC=corp,DC=example,DC=com'};$r.status|Should -Be Pass}
 It 'empty expected and observed topology is not applicable' {$p=Copy-P;$x=Copy-X;$p.controllers[0].replication=@();$x.controllers[0].replication=@();(Find-R DC01-REPL-COVERAGE @(Get-DHFinding $p $x)).status|Should -Be NotApplicable}
 It 'unknown share coverage never treats absence as fail' {$x=Copy-X;$x.controllers[0].sharesComplete=$false;$x.controllers[0].shares=@();(Find-R DC01-SHARE-SYSVOL @(Get-DHFinding $script:p $x)).status|Should -Be Unknown}
 It 'missing DC FSMO observation remains unknown' {$x=Copy-X;$x.fsmo.PDCEmulator='lab-dc04.corp.example.com';(Find-R FSMO-PDCEmulator @(Get-DHFinding $script:p $x)).status|Should -Be Unknown}
 It 'DNS SRV response ordering does not matter' {$x=Copy-X;[array]::Reverse($x.dns[0].answers);(Find-R DNS-LAB-R1-LDAP @(Get-DHFinding $script:p $x)).status|Should -Be Pass}
 It 'report escapes untrusted HTML and generates bilingual grouped dashboard' {$x=Copy-X;$x.controllers[0].ntpSource='<script>alert(1)</script>';$rows=@(Get-DHFinding $script:p $x);Export-DHDashboard $rows $script:p $x $TestDrive;$en=Get-Content (Join-Path $TestDrive 'health.en.html') -Raw;$pt=Get-Content (Join-Path $TestDrive 'health.pt-BR.html') -Raw;$en|Should -Match '&lt;script&gt;';$en|Should -Not -Match '<script>'; [Net.WebUtility]::HtmlDecode($pt)|Should -Match 'Diagnóstico';$en|Should -Match 'lab-dc01.corp.example.com'}
}
Describe 'Strict input and authorized query boundary' {
 It 'reject bad policy <key>' -ForEach @(@{key='schemaVersion';v=2},@{key='mode';v='Production'},@{key='domain';v='other.example'},@{key='server';v='lab-unknown.corp.example.com'},@{key='fixtureAsOfUtc';v='bad'},@{key='maxSnapshotAgeHours';v=0},@{key='maxReplicationAgeHours';v=721},@{key='maxClockOffsetSeconds';v=301},@{key='minSystemFreePercent';v=0}) {$p=Copy-P;$p[$key]=$v;{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate controller' {$p=Copy-P;$p.controllers+=@($p.controllers[0]);{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject external controller host' {$p=Copy-P;$p.controllers[0].host='lab-dc01.external.example';{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject RODC baseline FSMO holder' {$p=Copy-P;$p.fsmo.PDCEmulator=$p.controllers[2].host;{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject public resolver' {$p=Copy-P;$p.resolvers=@('8.8.8.8');{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject arbitrary external DNS lookup' {$p=Copy-P;$p.dnsQueries[0].name='_ldap._tcp.example.net';{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject unapproved A lookup' {$p=Copy-P;$q=$p.dnsQueries|Where-Object id -eq LAB-R1-A-1;$q.name='lab-foreign.corp.example.com';{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject unapproved private PTR lookup' {$p=Copy-P;$q=$p.dnsQueries|Where-Object id -eq LAB-R1-PTR-1;$q.name='200.2.0.192.in-addr.arpa';{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject invalid IP and prefix <key>' -ForEach @(@{key='ipv4';v=@('192.0.2.11/33')},@{key='ipv4';v=@('not-ip/24')},@{key='ipv6';v=@('192.0.2.1/24')},@{key='dns4';v=@('2001:db8::1')},@{key='dns6';v=@('fe80::1%3')},@{key='dhcp4';v='false'}) {$p=Copy-P;$p.controllers[0].interfaces[0][$key]=$v;{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject duplicate resolver and duplicate interface' {$p=Copy-P;$p.resolvers+=@($p.resolvers[0]);{Read-DHPolicy (Save-J $p)}|Should -Throw;$p=Copy-P;$p.controllers[0].interfaces+=@($p.controllers[0].interfaces[0]);{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject unknown service and missing core service' {$p=Copy-P;$p.controllers[0].services+=@('AnyService');{Read-DHPolicy (Save-J $p)}|Should -Throw;$p=Copy-P;$p.controllers[0].services=@('NTDS');{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject wrong replication partition and unauthorized partner' {$p=Copy-P;$p.controllers[0].replication[0].partition='DC=foreign,DC=example';{Read-DHPolicy (Save-J $p)}|Should -Throw;$p=Copy-P;$p.controllers[0].replication[0].partner='lab-dc99.corp.example.com';{Read-DHPolicy (Save-J $p)}|Should -Throw}
 It 'reject bad snapshot <key>' -ForEach @(@{key='id';v='REAL'},@{key='domain';v='other.example'},@{key='server';v='lab-dc99.corp.example.com'},@{key='capturedUtc';v='bad'},@{key='inventoryComplete';v='true'}) {$x=Copy-X;$x[$key]=$v;{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject bad controller <key>' -ForEach @(@{key='gc';v='true'},@{key='rodc';v=1},@{key='site';v='REAL'},@{key='networkComplete';v=1},@{key='sharesComplete';v='false'},@{key='ntpMode';v='Other'},@{key='clockOffsetSeconds';v=100000},@{key='systemFreePercent';v=101},@{key='replicationFailures';v=-1},@{key='bootUtc';v='bad'}) {$x=Copy-X;$x.controllers[0][$key]=$v;{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject contradictory DNS response' {$x=Copy-X;$x.dns[0].state='NoData';{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject unknown query ID' {$x=Copy-X;$x.dns[0].id='LAB-UNKNOWN';{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject duplicate partner row' {$x=Copy-X;$x.controllers[0].replication+=@($x.controllers[0].replication[0]);{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
 It 'reject secret field and unknown shares' {$x=Copy-X;$x.controllers[0].password='fake';{Read-DHFixture (Save-J $x) $script:p}|Should -Throw;$x=Copy-X;$x.controllers[0].shares+=@('C$');{Read-DHFixture (Save-J $x) $script:p}|Should -Throw}
}
Describe 'Read-only Windows lab adapter mocked' {
 BeforeEach {
  $p=Copy-P;$json=ConvertTo-Json -InputObject $p -Depth 30
  $script:lp=$json.Replace('corp.example.com','lab.example.net').Replace('DC=corp,DC=example,DC=com','DC=lab,DC=example,DC=net').Replace('192.0.2.','10.0.0.').Replace('.2.0.192.in-addr.arpa','.0.0.10.in-addr.arpa')|ConvertFrom-Json -AsHashtable -DateKind String
  $script:lp.mode='AuthorizedLab';$script:lp.fixtureAsOfUtc=$null
  Mock Initialize-DHLab {} -ModuleName ADIGT.DCHealth
  Mock Read-DHDomain {[pscustomobject]@{DNSRoot='lab.example.net';Forest='lab.example.net';PDCEmulator='lab-dc01.lab.example.net';RIDMaster='lab-dc01.lab.example.net';InfrastructureMaster='lab-dc01.lab.example.net'}} -ModuleName ADIGT.DCHealth
  Mock Read-DHForest {[pscustomobject]@{RootDomain='lab.example.net';Domains=@('lab.example.net');SchemaMaster='lab-dc02.lab.example.net';DomainNamingMaster='lab-dc02.lab.example.net'}} -ModuleName ADIGT.DCHealth
  Mock Read-DHDCs {@([pscustomobject]@{HostName='lab-dc01.lab.example.net';Domain='lab.example.net';Site='LAB-HQ';IsGlobalCatalog=$true;IsReadOnly=$false;NTDSSettingsObjectDN='CN=NTDS Settings,CN=LAB-DC01'},[pscustomobject]@{HostName='lab-dc99.lab.example.net';Domain='lab.example.net';Site='LAB-HQ';IsGlobalCatalog=$false;IsReadOnly=$false})} -ModuleName ADIGT.DCHealth
  Mock Read-DHRemote {@{networkComplete=$false;interfaces=@(@{alias='LAB-LAN';ipv4=@('10.0.0.11/24');ipv6=@();gateway4=@('10.0.0.1');gateway6=@();dns4=@('10.0.0.12');dns6=@();dhcp4=$false;dhcp6=$null;dnsSuffix='lab.example.net';registerAddresses=$true});services=@{NTDS='Running';DNS='Stopped';Netlogon='Running';KDC='Running';W32Time='Running';DFSR='Running';ADWS='Running'};sharesComplete=$false;shares=@('SYSVOL');ntpMode='NTP';ntpSource='time.lab.example';clockOffsetSeconds=$null;os='Windows Server';build='26100';systemFreePercent=50;bootUtc='2026-12-28T00:00:00Z'}} -ModuleName ADIGT.DCHealth
  Mock Read-DHPartners {[pscustomobject]@{Partner='CN=NTDS Settings,CN=LAB-DC02';Partition='DC=lab,DC=example,DC=net';LastReplicationSuccess=[datetime]::UtcNow;LastReplicationResult=0;ConsecutiveReplicationFailures=0}} -ModuleName ADIGT.DCHealth
  Mock Read-DHFailures {} -ModuleName ADIGT.DCHealth
  Mock Read-DHDns {if($Query.type -eq 'A'){[pscustomobject]@{Type='A';Section='Answer';Name=$Query.name;IPAddress='10.0.0.11'}}else{throw 'DNS unavailable'}} -ModuleName ADIGT.DCHealth
 }
 It 'explicit opt-in required' {{Get-DHLabSnapshot $script:lp $script:lp.server}|Should -Throw;Should -Invoke Initialize-DHLab -ModuleName ADIGT.DCHealth -Times 0 -Exactly}
 It 'reject mismatching server' {{Get-DHLabSnapshot $script:lp 'lab-other.lab.example.net' -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-DHLab -ModuleName ADIGT.DCHealth -Times 0 -Exactly}
 It 'direct adapter rejects public resolver before RSAT' {$script:lp.resolvers=@('8.8.8.8');{Get-DHLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Initialize-DHLab -ModuleName ADIGT.DCHealth -Times 0 -Exactly}
 It 'reject multi-domain forest before enumerating DCs' {Mock Read-DHForest {[pscustomobject]@{RootDomain='lab.example.net';Domains=@('lab.example.net','child.lab.example.net')}} -ModuleName ADIGT.DCHealth;{Get-DHLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-DHDCs -ModuleName ADIGT.DCHealth -Times 0 -Exactly}
 It 'reject foreign returned controller before remote reads' {Mock Read-DHDCs {[pscustomobject]@{HostName='lab-dc01.other.example';Domain='other.example'}} -ModuleName ADIGT.DCHealth;{Get-DHLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead}|Should -Throw;Should -Invoke Read-DHRemote -ModuleName ADIGT.DCHealth -Times 0 -Exactly}
 It 'collect approved hosts only, explicit DNS queries and unknown conclusions' {$p=Read-DHPolicy (Save-J $script:lp);$x=Get-DHLabSnapshot $p $p.server -AuthorizeLabRead;$x.controllers.Count|Should -Be 2;$x.controllers[0].interfaces[0].dns4[0]|Should -Be '10.0.0.12';$x.controllers[0].services.DNS|Should -Be Stopped;$x.controllers[0].replication[0].result|Should -Be 0;$x.controllers[0].replicationFailures|Should -Be 0;$x.controllers[0].clockOffsetSeconds|Should -BeNullOrEmpty;$x.dns.Count|Should -Be 34;($x.dns|Where-Object id -eq LAB-R1-A-1).state|Should -Be Answered;($x.dns|Where-Object id -eq LAB-R1-LDAP).state|Should -Be Unknown;@(Get-DHFinding $p $x|Where-Object status -ne Unknown).Count|Should -Be 0;Should -Invoke Read-DHRemote -ModuleName ADIGT.DCHealth -Times 1 -Exactly -ParameterFilter {$Computer -eq 'lab-dc01.lab.example.net'};Should -Invoke Read-DHRemote -ModuleName ADIGT.DCHealth -Times 0 -Exactly -ParameterFilter {$Computer -eq 'lab-dc99.lab.example.net'};Should -Invoke Read-DHDns -ModuleName ADIGT.DCHealth -Times 34 -Exactly}
 It 'remote failures remain unknown, no substitutes' {Mock Read-DHRemote {throw 'Access denied'} -ModuleName ADIGT.DCHealth;$x=Get-DHLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;$x.controllers[0].interfaces.Count|Should -Be 0;$x.controllers[0].services.NTDS|Should -Be Unknown}
 It 'replication failure collection error not zero' {Mock Read-DHFailures {throw 'Denied'} -ModuleName ADIGT.DCHealth;$x=Get-DHLabSnapshot $script:lp $script:lp.server -AuthorizeLabRead;$x.controllers[0].replicationFailures|Should -BeNullOrEmpty}
}
