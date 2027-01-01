Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:services=@('NTDS','DNS','Netlogon','KDC','W32Time','DFSR','ADWS')
$script:roles=@('PDCEmulator','RIDMaster','InfrastructureMaster','SchemaMaster','DomainNamingMaster')
$script:families=@('ipv4','ipv6','gateway4','gateway6','dns4','dns6')
function Assert-DHKeys($o,[string[]]$keys){
 if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
 foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-DHInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-DHText($v,$max=250){$v -is [string] -and $v.Length -gt 0 -and $v.Length -le $max -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-DHDate($v){
 if($v -isnot [string] -or $v -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC timestamp required.'}
 [DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-DHHost($v,$domain){$v -is [string] -and $v -cmatch ('^lab-[a-z0-9-]+\.'+[regex]::Escape($domain)+'$')}
function Test-DHDomain($v){$v -is [string] -and $v -cmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$'}
function Convert-DHIP($v,$family,$prefix=$false){
 if($v -isnot [string]){throw 'Invalid IP.'}
 $parts=$v.Split('/');if($parts.Count -ne $(if($prefix){2}else{1})){throw 'Invalid IP/prefix.'}
 $ip=$null;
 if(-not [ipaddress]::TryParse($parts[0],
     [ref]$ip) -or
     ($family -eq 4 -and
     $parts[0] -notmatch '^\d{1,3}(?:\.\d{1,3}){3}$') -or
     $ip.AddressFamily -ne $(if($family -eq 4){
     'InterNetwork'
 }else{
     'InterNetworkV6'
 }) -or
     $parts[0].Contains('%') -or
     $ip.IsIPv4MappedToIPv6){
     throw 'Invalid IP family.'
 }
 if($prefix){$max=if($family -eq 4){32}else{128};if($parts[1] -notmatch '^\d{1,3}$' -or [int]$parts[1] -gt $max){throw 'Invalid prefix.'};return "$ip/$([int]$parts[1])"}
 [string]$ip
}
function Test-DHResolver($v,$mode){
 try{
     $ip=[ipaddress]::Parse($v);
     if($ip.AddressFamily -ne 'InterNetwork'){
         return $false
     };
     $b=$ip.GetAddressBytes();
     if($mode -eq 'Fixture'){
         return (($b[0] -eq 192 -and
             $b[1] -eq 0 -and
             $b[2] -eq 2) -or
             ($b[0] -eq 198 -and
             $b[1] -eq 51 -and
             $b[2] -eq 100) -or
             ($b[0] -eq 203 -and
             $b[1] -eq 0 -and
             $b[2] -eq 113))
     };
     return ($b[0] -eq 10 -or
         ($b[0] -eq 172 -and
         $b[1] -ge 16 -and
         $b[1] -le 31) -or
         ($b[0] -eq 192 -and
         $b[1] -eq 168))
 }catch{
     return $false
 }
}
function Assert-DHArray($a,$max=100){if($a -isnot [array] -or $a.Count -gt $max){throw 'Invalid array.'}}
function Assert-DHUnique($a){if(@($a|Sort-Object -Unique).Count -ne $a.Count){throw 'Duplicate values.'}}
function Normalize-DHNIC($n,$observed){
 Assert-DHKeys $n @('alias','ipv4','ipv6','gateway4','gateway6','dns4','dns6','dhcp4','dhcp6','dnsSuffix','registerAddresses')
 if(-not(Test-DHText $n.alias 80)){throw 'Invalid interface alias.'}
 foreach($k in $script:families){
  if($null -eq $n[$k] -and $observed){continue}
  Assert-DHArray $n[$k] 40
  $f=if($k.EndsWith('4')){4}else{6};$n[$k]=@(foreach($ip in $n[$k]){Convert-DHIP $ip $f ($k.StartsWith('ip'))});Assert-DHUnique $n[$k]
 }
 if(($null -eq $n.dnsSuffix -and -not $observed) -or ($null -ne $n.dnsSuffix -and ($n.dnsSuffix -isnot [string] -or $n.dnsSuffix.Length -gt 253 -or ($n.dnsSuffix -ne '' -and -not(Test-DHDomain $n.dnsSuffix))))){throw 'Invalid DNS connection suffix.'}
 foreach($k in @('dhcp4','dhcp6','registerAddresses')){if(($null -eq $n[$k] -and -not $observed) -or ($null -ne $n[$k] -and $n[$k] -isnot [bool])){throw 'Invalid DHCP state.'}}
}
function Get-DHQueryName($q,$domain,$hosts){
 if($q.type -ceq 'A' -or $q.type -ceq 'AAAA'){if($q.name -cnotin $hosts){throw 'Address query outside approved host list.'};return}
 if($q.type -ceq 'PTR'){
  if($q.name -cnotmatch '^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\.in-addr\.arpa$'){throw 'Invalid IPv4 PTR query.'};$a=$q.name.Split('.')[0..3];[array]::Reverse($a);if(-not(Test-DHResolver ($a -join '.') $q.mode)){throw 'PTR outside approved lab address space.'};return
 }
 if($q.type -cne 'SRV' -or $q.name -cnotmatch ('^_(?:ldap|kerberos|gc|kpasswd)\._(?:tcp|udp)\.(?:(?:lab-[a-z0-9-]+\._sites\.)?(?:dc\._msdcs\.|gc\._msdcs\.|pdc\._msdcs\.)?)'+[regex]::Escape($domain)+'$')){throw 'DNS name outside approved domain.'}
}
function Normalize-DHAnswers($q,$answers,$hosts,$observed){
 Assert-DHArray $answers 100
 $out=@(foreach($a in $answers){
  if($q.type -eq 'A'){Convert-DHIP $a 4}
  elseif($q.type -eq 'AAAA'){Convert-DHIP $a 6}
  elseif($q.type -eq 'PTR'){if(-not(Test-DHText $a 253) -or (-not $observed -and $a -cnotin $hosts)){throw 'Invalid PTR answer.'};$a.ToLowerInvariant().TrimEnd('.')}
  else{if($a -isnot [string] -or $a -notmatch '^([a-z0-9][a-z0-9.-]+)\|([0-9]{1,5})$' -or [int]$Matches[2] -gt 65535 -or (-not $observed -and $Matches[1] -cnotin $hosts)){throw 'Invalid SRV target/port.'};$a.ToLowerInvariant()}
 });Assert-DHUnique $out;return ,$out
}
function Read-DHPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Confirm-DHPolicy $p
}
function Confirm-DHPolicy($p){
 Assert-DHKeys $p @('schemaVersion','mode','domain','server','fixtureAsOfUtc','maxSnapshotAgeHours','maxReplicationAgeHours','maxClockOffsetSeconds','minSystemFreePercent','controllers','resolvers','dnsQueries','fsmo')
 if(-not(Test-DHInt $p.schemaVersion 1 1) -or $p.mode -cnotin @('Fixture','AuthorizedLab') -or -not(Test-DHDomain $p.domain) -or (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or -not(Test-DHHost $p.server $p.domain)){throw 'Invalid scope.'}
 if($p.mode -eq 'Fixture'){$null=Convert-DHDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab uses current UTC.'}
 foreach($k in @('maxSnapshotAgeHours','maxReplicationAgeHours')){if(-not(Test-DHInt $p[$k] 1 720)){throw 'Invalid age threshold.'}}
 if(-not(Test-DHInt $p.maxClockOffsetSeconds 1 300) -or -not(Test-DHInt $p.minSystemFreePercent 1 99)){throw 'Invalid thresholds.'}
 Assert-DHArray $p.controllers 30;Assert-DHArray $p.resolvers 10;Assert-DHArray $p.dnsQueries 200
 if(-not $p.controllers.Count -or -not $p.resolvers.Count -or -not $p.dnsQueries.Count){throw 'Explicit controllers, resolvers and DNS queries required.'}
 $hosts=@($p.controllers|ForEach-Object {$_.host});Assert-DHUnique $hosts;if($p.server -cnotin $hosts){throw 'Enumeration server must be approved.'}
 $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 $partitions=@($suffix,"CN=Configuration,$suffix","CN=Schema,CN=Configuration,$suffix","DC=DomainDnsZones,$suffix","DC=ForestDnsZones,$suffix")
 foreach($c in $p.controllers){
  Assert-DHKeys $c @('host','site','gc','rodc','interfaces','services','ntpMode','ntpSources','replication')
  if(-not(Test-DHHost $c.host $p.domain) -or $c.site -isnot [string] -or $c.site -cnotmatch '^LAB-[A-Z0-9-]+$' -or $c.gc -isnot [bool] -or $c.rodc -isnot [bool] -or $c.ntpMode -cnotin @('NT5DS','NTP','AllSync','NoSync')){throw 'Invalid controller policy.'}
  Assert-DHArray $c.interfaces 20;if(-not $c.interfaces.Count){throw 'Approved interface required.'};foreach($n in $c.interfaces){Normalize-DHNIC $n $false};Assert-DHUnique @($c.interfaces|ForEach-Object {$_.alias})
  Assert-DHArray $c.services 7;Assert-DHUnique $c.services
  foreach($s in $c.services){if($s -cnotin $script:services){throw 'Invalid service.'}}
  foreach($s in @('NTDS','Netlogon','KDC','W32Time','DFSR','ADWS')){if($s -cnotin $c.services){throw 'Required service baseline missing.'}}
  Assert-DHArray $c.ntpSources 10;Assert-DHUnique $c.ntpSources;if(-not $c.ntpSources.Count){throw 'Explicit NTP source baseline required.'}
  foreach($s in $c.ntpSources){if(-not(Test-DHText $s 120) -or $s -notmatch '^[a-zA-Z0-9][a-zA-Z0-9.-]+$'){throw 'Invalid time source.'}}
  Assert-DHArray $c.replication 150;
  $keys=@();
  foreach($r in $c.replication){
      Assert-DHKeys $r @('partner',
          'partition');
      if($r.partner -cnotin $hosts -or
          $r.partner -ceq $c.host -or
          $r.partition -cnotin $partitions){
          throw 'Invalid scoped partner/partition.'
      };
      $keys+=($r.partner+'|'+$r.partition)
  };
  Assert-DHUnique $keys
 }
 $p.resolvers=@(foreach($r in $p.resolvers){$ip=Convert-DHIP $r 4;if(-not(Test-DHResolver $ip $p.mode)){throw 'Resolver outside lab IP range.'};$ip});Assert-DHUnique $p.resolvers
 $keys=@();foreach($q in $p.dnsQueries){Assert-DHKeys $q @('id','resolver','name','type','expected');if($q.id -isnot [string] -or $q.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $q.resolver -cnotin $p.resolvers -or -not(Test-DHText $q.name 253)){throw 'Invalid DNS query.'}
  $temp=@{name=$q.name;type=$q.type;mode=$p.mode};Get-DHQueryName $temp $p.domain $hosts
  if($q.type -eq 'PTR'){$a=$q.name.Split('.')[0..3];[array]::Reverse($a);$ip=$a -join '.';if(-not @($p.controllers.interfaces.ipv4|Where-Object {($_ -split '/')[0] -eq $ip}).Count){throw 'PTR not for an approved controller address.'}}
  $q.expected=Normalize-DHAnswers $q $q.expected $hosts $false;if(-not $q.expected.Count){throw 'Expected answer required.'};$keys+=$q.id
 };Assert-DHUnique $keys
 Assert-DHKeys $p.fsmo $script:roles;foreach($r in $script:roles){if($p.fsmo[$r] -cnotin $hosts -or ($p.controllers|Where-Object host -ceq $p.fsmo[$r]).rodc){throw 'FSMO holder must be approved writable DC.'}}
 $p
}
function Read-DHFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -ne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-DHKeys $x @('id','domain','server','capturedUtc','inventoryComplete','controllers','dns','fsmo')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.domain -cne $Policy.domain -or $x.server -cne $Policy.server -or $x.inventoryComplete -isnot [bool]){throw 'Invalid snapshot.'};$null=Convert-DHDate $x.capturedUtc
 Assert-DHArray $x.controllers 60;Assert-DHArray $x.dns 200;Assert-DHUnique @($x.controllers|ForEach-Object {$_.host});Assert-DHUnique @($x.dns|ForEach-Object {$_.id})
 $hosts=@($Policy.controllers|ForEach-Object {$_.host});$suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 $partitions=@($suffix,"CN=Configuration,$suffix","CN=Schema,CN=Configuration,$suffix","DC=DomainDnsZones,$suffix","DC=ForestDnsZones,$suffix")
 foreach($c in $x.controllers){
  Assert-DHKeys $c @('host','site','gc','rodc','networkComplete','interfaces','services','sharesComplete','shares','ntpMode','ntpSource','clockOffsetSeconds','replicationComplete','replication','replicationFailures','os','build','systemFreePercent','bootUtc')
  if(-not(Test-DHHost $c.host $Policy.domain) -or ($null -ne $c.site -and ($c.site -isnot [string] -or $c.site -cnotmatch '^LAB-[A-Z0-9-]+$'))){throw 'Invalid controller identity.'}
  foreach($k in @('gc','rodc')){if($null -ne $c[$k] -and $c[$k] -isnot [bool]){throw 'Invalid controller flag.'}}
  foreach($k in @('networkComplete','sharesComplete','replicationComplete')){if($c[$k] -isnot [bool]){throw 'Invalid coverage flag.'}}
  Assert-DHArray $c.interfaces 30;foreach($n in $c.interfaces){Normalize-DHNIC $n $true};Assert-DHUnique @($c.interfaces|ForEach-Object {$_.alias})
  Assert-DHKeys $c.services $script:services;foreach($k in $script:services){if($c.services[$k] -cnotin @('Running','Stopped','Missing','Unknown')){throw 'Invalid observed service.'}}
  Assert-DHArray $c.shares 2;Assert-DHUnique $c.shares;foreach($s in $c.shares){if($s -cnotin @('SYSVOL','NETLOGON')){throw 'Invalid share.'}}
  if($null -ne $c.ntpMode -and $c.ntpMode -cnotin @('NT5DS','NTP','AllSync','NoSync')){throw 'Invalid time mode.'}
  foreach($k in @('ntpSource','os','build')){if($null -ne $c[$k] -and -not(Test-DHText $c[$k])){throw 'Invalid metadata.'}}
  if($null -ne $c.clockOffsetSeconds -and -not(Test-DHInt $c.clockOffsetSeconds -86400 86400)){throw 'Invalid offset.'}
  if($null -ne $c.systemFreePercent -and -not(Test-DHInt $c.systemFreePercent 0 100)){throw 'Invalid free percentage.'}
  if($null -ne $c.bootUtc){$null=Convert-DHDate $c.bootUtc}
  if($null -ne $c.replicationFailures -and -not(Test-DHInt $c.replicationFailures 0 100000)){throw 'Invalid replication failures.'}
  Assert-DHArray $c.replication 300;
  $keys=@();
  foreach($r in $c.replication){
      Assert-DHKeys $r @('partner',
          'partition',
          'lastSuccessUtc',
          'result',
          'consecutiveFailures');
      if(-not(Test-DHHost $r.partner $Policy.domain) -or
          $r.partner -ceq $c.host -or
          $r.partition -cnotin $partitions -or
          ($null -ne $r.result -and
          -not(Test-DHInt $r.result 0 4294967295L)) -or
          ($null -ne $r.consecutiveFailures -and
          -not(Test-DHInt $r.consecutiveFailures 0 100000))){
          throw 'Invalid replication row.'
      };
      if($null -ne $r.lastSuccessUtc){
          $null=Convert-DHDate $r.lastSuccessUtc
      };
      $keys+=($r.partner+'|'+$r.partition)
  };
  Assert-DHUnique $keys
 }
 foreach($q in $x.dns){
     Assert-DHKeys $q @('id',
         'state',
         'answers');
     $p=@($Policy.dnsQueries|Where-Object id -ceq $q.id);
     if($p.Count -ne 1 -or
         $q.state -cnotin @('Answered',
         'NoData',
         'Unknown')){
         throw 'Invalid DNS observation.'
     };
     $q.answers=Normalize-DHAnswers $p[0] $q.answers $hosts $true;
     if(($q.state -eq 'Answered') -ne ($q.answers.Count -gt 0)){
         throw 'Contradictory DNS evidence.'
     }
 }
 Assert-DHKeys $x.fsmo $script:roles;foreach($k in $script:roles){if($null -ne $x.fsmo[$k] -and -not(Test-DHHost $x.fsmo[$k] $Policy.domain)){throw 'Invalid FSMO evidence.'}}
 $x
}
function New-DHD($status,$code,$severity,$en,$pt){@{status=$status;code=$code;severity=$severity;en=$en;pt=$pt}}
function New-DHRow($id,$subject,$category,$control,$obs,$exp,$d,$x){
 [pscustomobject][ordered]@{
     id=$id;
     module='dc-health';
     subject=$subject;
     status=$d.status;
     severity=$d.severity;
     detailEn="code=$($d.code); $control; observed=$obs; baseline=$exp";
     detailPt="codigo=$($d.code); $control; observado=$obs; referencia=$exp";
     recommendationEn=$d.en;
     recommendationPt=$d.pt;
     code=$d.code;
     category=$category;
     control=$control;
     observed=$obs;
     baseline=$exp;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc;
     server=$x.server
 }
}
function Test-DHSet($a,$b){$aa=@($a|Sort-Object);$bb=@($b|Sort-Object);$aa.Count -eq $bb.Count -and ($aa -join '|') -ceq ($bb -join '|')}
function Get-DHFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
 $capture=Convert-DHDate $Snapshot.capturedUtc;$scope=$false
 if($Policy.mode -eq 'Fixture'){$asOf=Convert-DHDate $Policy.fixtureAsOfUtc;$scope=$Snapshot.domain -eq $Policy.domain -and $Snapshot.server -eq $Policy.server -and $capture -le $asOf -and ($asOf-$capture).TotalHours -le $Policy.maxSnapshotAgeHours}
 $valid=$scope -and $Snapshot.inventoryComplete
 $u=New-DHD Unknown EVIDENCE_UNVERIFIED Medium 'Reconcile collection coverage and approved reference; no automatic change.' 'Conciliar cobertura da coleta e referência aprovada; sem alteração automática.'
 $ok=New-DHD Pass CONTROL_MATCH Low 'Retain evidence and review periodically.' 'Manter evidência e revisar periodicamente.'
 $info=New-DHD NotApplicable INVENTORY_METADATA Low 'Informational metadata; verify support and uptime separately.' 'Metadado informativo; verificar suporte e uptime separadamente.'
 $nopeer=New-DHD NotApplicable NO_EXPECTED_PARTNERS Low 'No inbound partner is expected in this scoped topology.' 'Nenhum parceiro de entrada esperado nesta topologia delimitada.'
 New-DHRow DH-COVERAGE DOMAIN Inventory Coverage $Snapshot.inventoryComplete True $(if($valid){$ok}else{$u}) $Snapshot
 $pm=@{};$am=@{};foreach($c in $Policy.controllers){$pm[$c.host]=$c};foreach($c in $Snapshot.controllers){$am[$c.host]=$c}
 foreach($hostName in @($pm.Keys+$am.Keys|Sort-Object -Unique)){
  $p=if($pm.ContainsKey($hostName)){$pm[$hostName]};$a=if($am.ContainsKey($hostName)){$am[$hostName]};$id=$hostName;$d=$u
  if($valid){
      if(-not $a){
          $d=New-DHD Fail DC_MISSING High 'Reconcile approved topology and directory inventory.' 'Conciliar topologia aprovada e inventário do diretório.'
      }elseif(-not $p){
          $d=New-DHD Fail DC_UNAPPROVED High 'Validate unexpected DC registration with infrastructure.' 'Validar registro de DC inesperado com infraestrutura.'
      }else{
          $d=$ok
      }
  }
  New-DHRow "$id-INVENTORY" $id Inventory Presence $(if($a){'Observed'}else{'Missing'}) 'Approved DC' $d $Snapshot
  if(-not $a -or -not $p){continue}
  foreach($k in @('site',
      'gc',
      'rodc')){
      $d=$u;
      if($valid -and
          $null -ne $a[$k]){
          $d=if($a[$k] -ceq $p[$k]){
              $ok
          }else{
              New-DHD Fail DC_ROLE_OR_SITE_DEVIATION High 'Verify site/subnet or DC role with approved topology.' 'Verificar site/sub-rede ou função DC com topologia aprovada.'
          }
      };
      New-DHRow "$id-$k" $id Inventory $k $a[$k] $p[$k] $d $Snapshot
  }
  New-DHRow "$id-OS" $id Inventory OSBuild "$($a.os); $($a.build)" 'Informational' $(if($valid -and $a.os -and $a.build){$info}else{$u}) $Snapshot
  $up=$null;if($a.bootUtc){$b=Convert-DHDate $a.bootUtc;if($b -le $capture){$up=[math]::Floor(($capture-$b).TotalHours)}}
  New-DHRow "$id-UPTIME" $id Inventory UptimeHours $up 'Informational' $(if($valid -and $null -ne $up){$info}else{$u}) $Snapshot
  $d=$u;
  if($valid -and
      $null -ne $a.systemFreePercent){
      $d=if($a.systemFreePercent -ge $Policy.minSystemFreePercent){
          $ok
      }else{
          New-DHD Fail SYSTEM_DISK_LOW High 'Review system volume capacity and growth; do not delete files automatically.' 'Revisar capacidade e crescimento do volume do sistema; não excluir arquivos automaticamente.'
      }
  }
  New-DHRow "$id-DISK" $id Capacity SystemFreePercent $a.systemFreePercent $Policy.minSystemFreePercent $d $Snapshot
  $pn=@{};$an=@{};foreach($n in $p.interfaces){$pn[$n.alias]=$n};foreach($n in $a.interfaces){$an[$n.alias]=$n}
  $idx=0;foreach($alias in @($pn.Keys+$an.Keys|Sort-Object -Unique)){
   $idx++;$n=if($pn.ContainsKey($alias)){$pn[$alias]};$o=if($an.ContainsKey($alias)){$an[$alias]};$d=$u
   if($valid -and $a.networkComplete){$d=if($n -and $o){$ok}else{New-DHD Fail NIC_INVENTORY_DEVIATION High 'Review approved active interfaces and network design.' 'Revisar interfaces ativas aprovadas e desenho de rede.'}}
   New-DHRow "$id-NIC-$idx" $id Network "Interface $alias" $(if($o){'Observed'}else{'Missing'}) $(if($n){'Approved'}else{'Not approved'}) $d $Snapshot
   foreach($k in @($script:families+@('dhcp4','dhcp6','dnsSuffix','registerAddresses'))){
    $d=$u;if($valid -and $a.networkComplete -and $n -and $o -and $null -ne $o[$k]){
     $match=if($k -in @('dns4','dns6')){($o[$k] -join '|') -ceq ($n[$k] -join '|')}elseif($k -eq 'dnsSuffix'){$o[$k] -ieq $n[$k]}elseif($k.StartsWith('dhcp') -or $k -eq 'registerAddresses'){$o[$k] -eq $n[$k]}else{Test-DHSet $o[$k] $n[$k]}
     $d=if($match){$ok}else{New-DHD Fail NETWORK_BASELINE_DEVIATION High 'Check approved IP/prefix, routes or ordered DNS client settings; validate change impact.' 'Conferir IP/prefixo, rotas ou ordem DNS do cliente; validar impacto de mudança.'}
    }
    New-DHRow "$id-NIC-$idx-$k" $id $(if($k.StartsWith('dns') -or $k -eq 'registerAddresses'){'DNS client'}else{'Network'}) "$alias $k" $(if($o -and $null -ne $o[$k]){$o[$k] -join ', '}else{'Unknown'}) $(if($n){$n[$k] -join ', '}else{'Not approved'}) $d $Snapshot
   }
  }
  foreach($s in $p.services){
      $d=$u;
      $v=$a.services[$s];
      if($valid -and
          $v -ne 'Unknown'){
          $d=if($v -eq 'Running'){
              $ok
          }else{
              New-DHD Fail ESSENTIAL_SERVICE_NOT_RUNNING High 'Investigate service state, dependencies and Windows events; do not restart automatically.' 'Investigar estado, dependências e eventos Windows; não reiniciar automaticamente.'
          }
      };
      New-DHRow "$id-SVC-$s" $id Services $s $v Running $d $Snapshot
  }
  foreach($s in @('SYSVOL',
      'NETLOGON')){
      $d=$u;
      if($valid -and
          $a.sharesComplete){
          $d=if($s -in $a.shares){
              $ok
          }else{
              New-DHD Fail ESSENTIAL_SHARE_MISSING High 'Review SYSVOL/NETLOGON publication and DFSR health; do not recreate shares.' 'Revisar publicação SYSVOL/NETLOGON e saúde DFSR; não recriar shares.'
          }
      };
      New-DHRow "$id-SHARE-$s" $id Shares $s $(if($s -in $a.shares){
          'Present'
      }else{
          'Not observed'
      }) Present $d $Snapshot
  }
  $d=$u;
  if($valid -and
      $a.ntpMode){
      $d=if($a.ntpMode -ceq $p.ntpMode){
          $ok
      }else{
          New-DHD Fail TIME_MODE_DEVIATION High 'Validate intended domain time hierarchy and policy.' 'Validar hierarquia de tempo do domínio e política.'
      }
  };
  New-DHRow "$id-TIME-MODE" $id Time NTPMode $a.ntpMode $p.ntpMode $d $Snapshot
  $d=$u;
  if($valid -and
      $a.ntpSource){
      $d=if($a.ntpSource -in $p.ntpSources){
          $ok
      }else{
          New-DHD Fail TIME_SOURCE_DEVIATION High 'Verify trusted source and time service configuration.' 'Verificar fonte confiável e configuração de tempo.'
      }
  };
  New-DHRow "$id-TIME-SOURCE" $id Time NTPSource $a.ntpSource ($p.ntpSources -join ', ') $d $Snapshot
  $d=$u;
  if($valid -and
      $null -ne $a.clockOffsetSeconds){
      $d=if([math]::Abs($a.clockOffsetSeconds) -le $Policy.maxClockOffsetSeconds){
          $ok
      }else{
          New-DHD Fail CLOCK_OFFSET_DEVIATION High 'Corroborate skew against trusted reference before correction.' 'Corroborar desvio com referência confiável antes de corrigir.'
      }
  };
  New-DHRow "$id-TIME-OFFSET" $id Time ClockOffsetSeconds $a.clockOffsetSeconds "Absolute <= $($Policy.maxClockOffsetSeconds)" $d $Snapshot
  $d=$u;
  if($valid -and
      $null -ne $a.replicationFailures){
      $d=if($a.replicationFailures -eq 0){
          $ok
      }else{
          New-DHD Fail REPLICATION_FAILURES High 'Investigate recorded replication failures and dependencies.' 'Investigar falhas de replicação registradas e dependências.'
      }
  };
  New-DHRow "$id-REPL-FAILURES" $id Replication FailureCount $a.replicationFailures 0 $d $Snapshot
  $pr=@{};$ar=@{};foreach($r in $p.replication){$pr[$r.partner+'|'+$r.partition]=$r};foreach($r in $a.replication){$ar[$r.partner+'|'+$r.partition]=$r}
  $d=$u;
  if($valid -and
      $a.replicationComplete){
      $d=if(-not $pr.Count -and
          -not $ar.Count){
          $nopeer
      }elseif(Test-DHSet @($pr.Keys) @($ar.Keys)){
          $ok
      }else{
          New-DHD Fail REPLICATION_TOPOLOGY_DEVIATION High 'Compare scoped inbound partners and naming contexts with approved topology.' 'Comparar parceiros de entrada e partições do escopo com topologia aprovada.'
      }
  }
  New-DHRow "$id-REPL-COVERAGE" $id Replication InboundTopology $ar.Count $pr.Count $d $Snapshot
  $i=0;foreach($key in @($pr.Keys+$ar.Keys|Sort-Object -Unique)){
   $i++;$r=if($ar.ContainsKey($key)){$ar[$key]};$d=$u;$age=$null
   if($valid -and $a.replicationComplete){
    if(-not $r){$d=New-DHD Fail EXPECTED_PARTNER_MISSING High 'Verify expected inbound replication connection.' 'Verificar conexão de replicação de entrada esperada.'}
    elseif(-not $pr.ContainsKey($key)){$d=New-DHD Fail UNEXPECTED_PARTNER Medium 'Verify topology and naming context authorization.' 'Verificar topologia e autorização da partição.'}
    elseif(($null -ne $r.result -and $r.result -ne 0) -or ($null -ne $r.consecutiveFailures -and $r.consecutiveFailures -gt 0)){$d=New-DHD Fail PARTNER_REPLICATION_ERROR High 'Investigate recorded result and consecutive failures.' 'Investigar resultado registrado e falhas consecutivas.'}
    elseif($r.lastSuccessUtc -and
        $null -ne $r.result -and
        $null -ne $r.consecutiveFailures){
        $dt=Convert-DHDate $r.lastSuccessUtc;
        if($dt -le $capture){
            $age=[math]::Round(($capture-$dt).TotalHours,
                2);
            $d=if(($capture-$dt).TotalHours -gt $Policy.maxReplicationAgeHours){
                New-DHD Fail STALE_REPLICATION High 'Investigate latest successful inbound replication relative to schedule.' 'Investigar última replicação de entrada frente ao agendamento.'
            }else{
                $ok
            }
        }
    }
   }
   $obs=if($r){"result=$($r.result); failures=$($r.consecutiveFailures); lastSuccess=$($r.lastSuccessUtc); ageHours=$age"}else{'Missing'}
   New-DHRow "$id-REPL-$i" $id Replication $key $obs "Success within $($Policy.maxReplicationAgeHours)h; result 0" $d $Snapshot
  }
 }
 $dq=@{};foreach($q in $Snapshot.dns){$dq[$q.id]=$q}
 foreach($p in $Policy.dnsQueries){
     $q=if($dq.ContainsKey($p.id)){
         $dq[$p.id]
     };
     $d=$u;
     if($scope -and
         $q -and
         $q.state -ne 'Unknown'){
         $d=if($q.state -eq 'Answered' -and
             (Test-DHSet $q.answers $p.expected)){
             $ok
         }else{
             New-DHD Fail DNS_RECORD_DEVIATION High 'Validate DNS registration, zone data and resolver response; do not modify records.' 'Validar registro DNS, dados da zona e resposta do resolvedor; não alterar registros.'
         }
     }
  New-DHRow "DNS-$($p.id)" "DNS $($p.resolver)" 'DNS records' "$($p.type) $($p.name)" $(if($q){"$($q.state): $($q.answers -join ', ')"}) ($p.expected -join ', ') $d $Snapshot
 }
 foreach($r in $script:roles){
     $d=$u;
     if($valid -and
         $Snapshot.fsmo[$r]){
         $v=$Snapshot.fsmo[$r];
         if($am.ContainsKey($v) -and
             $null -ne $am[$v].rodc){
             $d=if($v -ceq $Policy.fsmo[$r] -and
                 -not $am[$v].rodc){
                 $ok
             }else{
                 New-DHD Fail FSMO_HOLDER_DEVIATION High 'Verify role holder and topology; never transfer or seize automatically.' 'Verificar detentor da função e topologia; nunca transferir ou tomar automaticamente.'
             }
         }
     };
     New-DHRow "FSMO-$r" DOMAIN FSMO $r $Snapshot.fsmo[$r] $Policy.fsmo[$r] $d $Snapshot
 }
}
function Initialize-DHLab {if(-not $IsWindows){throw 'Windows RSAT ActiveDirectory, DNSClient and WinRM required.'};Import-Module ActiveDirectory -ErrorAction Stop;Import-Module DnsClient -ErrorAction Stop}
function Read-DHDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-DHForest($Domain,$Server){Get-ADForest -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-DHDCs($Server){Get-ADDomainController -Filter * -Server $Server -ErrorAction Stop}
function Read-DHPartners($Computer,$Server){Get-ADReplicationPartnerMetadata -Target $Computer -EnumerationServer $Server -PartnerType Inbound -Partition '*' -ErrorAction Stop}
function Read-DHFailures($Computer,$Server){Get-ADReplicationFailure -Target $Computer -EnumeratingServer $Server -ErrorAction Stop}
function Read-DHDns($Query){Resolve-DnsName -Name $Query.name -Type $Query.type -Server $Query.resolver -DnsOnly -NoHostsFile -NoRecursion -QuickTimeout -ErrorAction Stop}
function Get-DHProp($o,$k){if($o -and $null -ne $o.PSObject.Properties[$k]){$o.$k}}
function Convert-DHObservedDate($v){if($v -is [datetime] -and $v.Kind -ne [DateTimeKind]::Unspecified -and $v.Year -gt 1601){$v.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")}}
function Read-DHRemote($Computer){
 # Fixed read-only remote block, Kerberos only, no supplied command or credential, bounded job.
 $job=Invoke-Command -ComputerName $Computer -Authentication Kerberos -AsJob -ErrorAction Stop -SessionOption (New-PSSessionOption -OpenTimeout 10000 -OperationTimeout 30000) -ScriptBlock {
  $ErrorActionPreference='Stop'
  $result=@{networkComplete=$false;interfaces=@();services=@{};sharesComplete=$false;shares=@();ntpMode=$null;ntpSource=$null;clockOffsetSeconds=$null;os=$null;build=$null;systemFreePercent=$null;bootUtc=$null}
  try{
   $result.interfaces=@(foreach($n in @(Get-NetAdapter -ErrorAction Stop|Where-Object Status -eq Up)){
    $idx=$n.ifIndex;$row=@{alias=[string]$n.Name;ipv4=$null;ipv6=$null;gateway4=$null;gateway6=$null;dns4=$null;dns6=$null;dhcp4=$null;dhcp6=$null;dnsSuffix=$null;registerAddresses=$null}
    foreach($f in @('IPv4','IPv6')){
     $k=if($f -eq 'IPv4'){'4'}else{'6'}
     try{$row["ipv$k"]=@(Get-NetIPAddress -InterfaceIndex $idx -AddressFamily $f -ErrorAction Stop|Where-Object { $_.IPAddress -notmatch '^fe[89ab][0-9a-f]:' }|ForEach-Object {"$($_.IPAddress)/$($_.PrefixLength)"})}catch{}
     try{$prefix=if($k -eq '4'){'0.0.0.0/0'}else{'::/0'};$row["gateway$k"]=@(Get-NetRoute -InterfaceIndex $idx -AddressFamily $f -ErrorAction Stop|Where-Object DestinationPrefix -eq $prefix|ForEach-Object NextHop|Sort-Object -Unique)}catch{}
     try{$dns=@(Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily $f -ErrorAction Stop);if($dns.Count -eq 1){$row["dns$k"]=@($dns[0].ServerAddresses|Where-Object {$_})}}catch{}
     try{$nic=@(Get-NetIPInterface -InterfaceIndex $idx -AddressFamily $f -ErrorAction Stop);if($nic.Count -eq 1 -and [string]$nic[0].Dhcp -in @('Enabled','Disabled')){$row["dhcp$k"]=([string]$nic[0].Dhcp -eq 'Enabled')}}catch{}
    }
    try{$cli=@(Get-DnsClient -InterfaceIndex $idx -ErrorAction Stop);if($cli.Count -eq 1){$row.dnsSuffix=[string]$cli[0].ConnectionSpecificSuffix;if($cli[0].RegisterThisConnectionsAddress -is [bool]){$row.registerAddresses=$cli[0].RegisterThisConnectionsAddress}}}catch{}
    $row
   })
  }catch{$result.interfaces=@()}
  foreach($s in @('NTDS','DNS','Netlogon','KDC','W32Time','DFSR','ADWS')){$result.services[$s]='Unknown'}
  try{$all=@(Get-Service -ErrorAction Stop);foreach($s in @('NTDS','DNS','Netlogon','KDC','W32Time','DFSR','ADWS')){$v=@($all|Where-Object Name -eq $s);$result.services[$s]=if($v.Count -eq 0){'Missing'}elseif($v.Count -eq 1){[string]$v[0].Status}else{'Unknown'}}}catch{}
  try{$result.shares=@(Get-SmbShare -ErrorAction Stop|Where-Object Name -in @('SYSVOL','NETLOGON')|ForEach-Object Name)}catch{}
  try{$v=(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters' -Name Type -ErrorAction Stop).Type;if($v -in @('NT5DS','NTP','AllSync','NoSync')){$result.ntpMode=$v}}catch{}
  try{$v=@(& "$env:SystemRoot\System32\w32tm.exe" /query /source 2>$null);if($LASTEXITCODE -eq 0 -and $v.Count -eq 1){$result.ntpSource=[string]$v[0]}}catch{}
  try{
      $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop;
      $result.os=[string]$os.Caption;
      $result.build=[string]$os.BuildNumber;
      if($os.LastBootUpTime -is [datetime] -and
          $os.LastBootUpTime.Kind -ne [DateTimeKind]::Unspecified){
          $result.bootUtc=$os.LastBootUpTime.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")
      }
   $disk=Get-CimInstance Win32_LogicalDisk -ErrorAction Stop|Where-Object DeviceID -eq $os.SystemDrive;if(@($disk).Count -eq 1 -and $disk.Size -gt 0 -and $null -ne $disk.FreeSpace){$result.systemFreePercent=[int][math]::Floor(100*$disk.FreeSpace/$disk.Size)}
  }catch{}
  ConvertTo-Json -InputObject $result -Depth 12 -Compress
 }
 try{
     if(-not (Wait-Job $job -Timeout 75) -or
         $job.State -ne 'Completed'){
         throw 'Remote read did not complete.'
     };
     $raw=@(Receive-Job $job -ErrorAction Stop);
     if($raw.Count -ne 1 -or
         $raw[0] -isnot [string]){
         throw 'Unexpected remote output.'
     };
     $raw[0]|ConvertFrom-Json -AsHashtable -DateKind String
 }finally{
     if($job.State -notin @('Completed',
         'Failed',
         'Stopped')){
         Stop-Job $job -ErrorAction SilentlyContinue
     };
     Remove-Job $job -Force -ErrorAction SilentlyContinue
 }
}
function Get-DHLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -ne 'AuthorizedLab' -or $Server -cne $Policy.server){throw 'Explicit matching lab authorization required.'}
 $p=Confirm-DHPolicy $Policy
 Initialize-DHLab
 $domain=$p.domain;$d=Read-DHDomain $domain $Server;$forest=Read-DHForest $domain $Server
 if($d.DNSRoot -cne $domain -or $d.Forest -cne $domain -or $forest.RootDomain -cne $domain -or @($forest.Domains).Count -ne 1 -or @($forest.Domains)[0] -cne $domain){throw 'Single-domain laboratory identity mismatch.'}
 $raw=@(Read-DHDCs $Server);if($raw.Count -gt 60){throw 'Controller limit; no partial export.'}
 $seen=@{};$approved=@($p.controllers|ForEach-Object {$_.host});$dnMap=@{}
 foreach($dc in $raw){
     $h=([string](Get-DHProp $dc HostName)).ToLowerInvariant();
     if(-not(Test-DHHost $h $domain) -or
         $seen.ContainsKey($h) -or
         (Get-DHProp $dc Domain) -ne $domain){
         throw 'Unexpected controller identity; no remote queries.'
     };
     $seen[$h]=1;
     $n=Get-DHProp $dc NTDSSettingsObjectDN;
     if($n -and
         (Test-DHText $n 1000)){
         $dnMap[$n]=$h
     }
 }
 $rows=@(foreach($dc in $raw){
  $h=([string](Get-DHProp $dc HostName)).ToLowerInvariant()
  $svc=@{};foreach($s in $script:services){$svc[$s]='Unknown'}
  $site=Get-DHProp $dc Site;if(-not(Test-DHText $site 100)){$site=$null};$gc=Get-DHProp $dc IsGlobalCatalog;if($gc -isnot [bool]){$gc=$null};$rodc=Get-DHProp $dc IsReadOnly;if($rodc -isnot [bool]){$rodc=$null}
  $r=@{
      host=$h;
      site=$site;
      gc=$gc;
      rodc=$rodc;
      networkComplete=$false;
      interfaces=@();
      services=$svc;
      sharesComplete=$false;
      shares=@();
      ntpMode=$null;
      ntpSource=$null;
      clockOffsetSeconds=$null;
      replicationComplete=$false;
      replication=@();
      replicationFailures=$null;
      os=$null;
      build=$null;
      systemFreePercent=$null;
      bootUtc=$null
  }
  if($h -cin $approved){
   try{
    $v=Read-DHRemote $h
    foreach($k in @('ntpMode','ntpSource','os','build')){if(Test-DHText $v[$k]){$r[$k]=$v[$k]}}
    if(Test-DHInt $v.systemFreePercent 0 100){$r.systemFreePercent=$v.systemFreePercent}
    if($v.bootUtc){$null=Convert-DHDate $v.bootUtc;$r.bootUtc=$v.bootUtc}
    Assert-DHArray $v.interfaces 30;foreach($n in $v.interfaces){Normalize-DHNIC $n $true};Assert-DHUnique @($v.interfaces|ForEach-Object {$_.alias});$r.interfaces=$v.interfaces
    foreach($s in $script:services){if($v.services[$s] -in @('Running','Stopped','Missing')){$r.services[$s]=$v.services[$s]}}
    $r.shares=@($v.shares|Where-Object {$_ -in @('SYSVOL','NETLOGON')})
   }catch{}
   try{
    $repl=@(Read-DHPartners $h $Server);if($repl.Count -gt 300){throw 'Replication row limit.'}
    $r.replication=@(foreach($a in $repl){
     $partner=[string](Get-DHProp $a Partner);if($dnMap.ContainsKey($partner)){$partner=$dnMap[$partner]};if(-not(Test-DHText $partner 1000)){$partner='Unknown'}
     $partition=[string](Get-DHProp $a Partition);if(-not(Test-DHText $partition 1000)){$partition='Unknown'}
     $rc=Get-DHProp $a LastReplicationResult;if(-not(Test-DHInt $rc 0 4294967295L)){$rc=$null}
     $f=Get-DHProp $a ConsecutiveReplicationFailures;if(-not(Test-DHInt $f 0 100000)){$f=$null}
     @{partner=$partner;partition=$partition;lastSuccessUtc=(Convert-DHObservedDate (Get-DHProp $a LastReplicationSuccess));result=$rc;consecutiveFailures=$f}
    })
   }catch{$r.replication=@()}
   try{$fail=@(Read-DHFailures $h $Server);if($fail.Count -le 100000){$r.replicationFailures=$fail.Count}}catch{}
  }
  $r
 })
 $dns=@(foreach($q in $p.dnsQueries){
  $state='Unknown';$answers=@()
  try{
   $raw=@(Read-DHDns $q);if($raw.Count -gt 100){throw 'DNS row limit.'}
   $a=@(foreach($v in $raw){
    if([string](Get-DHProp $v Type) -ne $q.type -or [string](Get-DHProp $v Section) -ne 'Answer' -or ([string](Get-DHProp $v Name)).TrimEnd('.') -ine $q.name){continue}
    switch($q.type){
     A {Get-DHProp $v IPAddress}
     AAAA {Get-DHProp $v IPAddress}
     PTR {([string](Get-DHProp $v NameHost)).TrimEnd('.').ToLowerInvariant()}
     SRV {"$(([string](Get-DHProp $v NameTarget)).TrimEnd('.').ToLowerInvariant())|$(Get-DHProp $v Port)"}
    }
   });$a=@($a|Sort-Object -Unique);if($a.Count){$answers=Normalize-DHAnswers $q $a $approved $true;$state='Answered'}
  }catch{}
  @{id=$q.id;state=$state;answers=$answers}
 })
 $fsmo=@{};foreach($k in $script:roles){$source=if($k -in @('SchemaMaster','DomainNamingMaster')){$forest}else{$d};$v=([string](Get-DHProp $source $k)).ToLowerInvariant();$fsmo[$k]=if(Test-DHHost $v $domain){$v}else{$null}}
 @{id='LAB-DH-LOCAL';domain=$domain;server=$Server;capturedUtc=[datetime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;controllers=$rows;dns=$dns;fsmo=$fsmo}
}
function Export-DHDashboard {
 [CmdletBinding()]param([Parameter(Mandatory)][object[]]$Findings,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[Parameter(Mandatory)][string]$OutputDirectory)
 function Escape-DHHtml($v){[System.Net.WebUtility]::HtmlEncode([string]$v)}
 $summary=@{};foreach($s in @('Pass','Fail','Unknown','NotApplicable')){$summary[$s]=@($Findings|Where-Object status -eq $s).Count}
 foreach($lang in @('en','pt-BR')){
  $pt=$lang -eq 'pt-BR';$title=if($pt){'Diagnóstico de controladores de domínio'}else{'Domain controller health audit'}
  $note=if($pt){'Avaliação pontual de referência aprovada. Dados fictícios ou coleta de laboratório não validada. Não equivale a certificação operacional.'}else{'Point-in-time comparison to approved baseline. Synthetic or unvalidated laboratory collection. Not operational certification.'}
  $labels=if($pt){@('Total','Dentro do critério','Inconformidades','Indeterminadas','Não aplicáveis')}else{@('Total','Pass','Fail','Unknown','Not applicable')}
  $states=@('Total','Pass','Fail','Unknown','NotApplicable');$values=@($Findings.Count,$summary.Pass,$summary.Fail,$summary.Unknown,$summary.NotApplicable)
  $map=@{Pass=$(if($pt){'Dentro do critério'}else{'Pass'});Fail=$(if($pt){'Inconformidade'}else{'Fail'});Unknown=$(if($pt){'Indeterminado'}else{'Unknown'});NotApplicable=$(if($pt){'Não aplicável'}else{'Not applicable'})}
  $cards=@(for($i=0;$i -lt 5;$i++){"<div class='card $($states[$i])'><div>$(Escape-DHHtml $labels[$i])</div><strong>$($values[$i])</strong></div>"}) -join ''
  $categories=@{Inventory='Inventário';Capacity='Capacidade';Network='Rede';'DNS client'='Cliente DNS';'DNS records'='Registros DNS';Services='Serviços';Shares='Compartilhamentos';Time='Horário';Replication='Replicação';FSMO='FSMO'}
  $severity=@{High='Alta';Medium='Média';Low='Baixa';Critical='Crítica'}
  $sections=@(foreach($grp in @($Findings|Group-Object subject|Sort-Object Name)){
   $f=@($grp.Group|Where-Object status -eq Fail).Count;$un=@($grp.Group|Where-Object status -eq Unknown).Count
   $summaryText=if($pt){"$f inconformidades, $un indeterminadas"}else{"$f failures, $un unknown"}
   $table=@(foreach($row in @($grp.Group|Sort-Object category,
       control)){
       $rec=if($pt){
           $row.recommendationPt
       }else{
           $row.recommendationEn
       };
       $cat=if($pt){
           $categories[$row.category]
       }else{
           $row.category
       };
       $sev=if($pt){
           $severity[$row.severity]
       }else{
           $row.severity
       };
       "<tr><td>$(Escape-DHHtml $cat)<br><b>$(Escape-DHHtml $row.control)</b></td><td><span class='pill $($row.status)'>$(Escape-DHHtml $map[$row.status])</span><br>$(Escape-DHHtml $sev)</td><td>$(Escape-DHHtml $row.observed)</td><td>$(Escape-DHHtml $row.baseline)</td><td>$(Escape-DHHtml $rec)</td></tr>"
   }) -join ''
   $headers=if($pt){@('Controle','Situação','Observado','Referência','Tratamento recomendado')}else{@('Control','Status','Observed','Baseline','Recommended treatment')}
   "<details open><summary>$(Escape-DHHtml $grp.Name) <small>$(Escape-DHHtml $summaryText)</small></summary><div class='scroll'><table><thead><tr>$(@($headers|ForEach-Object {"<th>$(Escape-DHHtml $_)</th>"}) -join '')</tr></thead><tbody>$table</tbody></table></div></details>"
  }) -join ''
  $html=@"
<!doctype html><html lang="$lang"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>$(Escape-DHHtml $title)</title>
<style>body{margin:0;background:#f1f5f9;font:15px system-ui;color:#172b40}main{max-width:1450px;margin:auto;padding:28px}header{background:#102841;color:white;border-radius:16px;padding:28px}h1{margin:.25em 0}header p{max-width:900px;color:#d5e3f0}a{color:#0c5c9b}header a{color:#b6e1fc}.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(145px,1fr));gap:12px;margin:20px 0}.card{background:white;border-radius:12px;padding:18px;border-left:5px solid #1d4e79}.card strong{font-size:32px;display:block}.Pass{color:#166534}.Fail{color:#991b1b}.Unknown{color:#92400e}.NotApplicable{color:#475569}.card.Pass{border-color:#16a34a}.card.Fail{border-color:#dc2626}.card.Unknown{border-color:#d97706}.card.NotApplicable{border-color:#94a3b8}details{background:white;border:1px solid #dce5ee;border-radius:12px;margin:12px 0;overflow:hidden}summary{cursor:pointer;font-size:18px;font-weight:700;padding:16px;color:#153d5b}small{font-weight:400;color:#536579;margin-left:12px}.scroll{overflow:auto}table{border-collapse:collapse;width:100%;min-width:850px;table-layout:fixed}th,td{text-align:left;vertical-align:top;padding:10px 14px;overflow-wrap:anywhere;border-top:1px solid #e2e8f0}th{background:#edf4fa}th:nth-child(1){width:20%}th:nth-child(2){width:13%}th:nth-child(5){width:25%}.pill{font-weight:700}tr:nth-child(even){background:#f8fafc}footer{color:#51677e;margin:18px 0}@media print{main{padding:0}details{break-inside:auto}tr{break-inside:avoid}header{background:white;color:#172b40}header p,header a{color:#172b40}}</style></head>
<body><main><header><div>AD Identity Governance Toolkit / DC Health</div><h1>$(Escape-DHHtml $title)</h1><p>$(Escape-DHHtml $Policy.domain) · $(Escape-DHHtml $Snapshot.capturedUtc) · $(Escape-DHHtml $Policy.mode)</p><p>$(Escape-DHHtml $note)</p><nav><a href="health.en.html">English</a> · <a href="health.pt-BR.html">Português</a> · <a href="findings.csv">CSV</a> · <a href="evidence.json">JSON</a></nav></header><div class="cards">$cards</div>$sections<footer>AD-IGT · Read only / Somente leitura</footer></main></body></html>
"@
  $html|Set-Content -LiteralPath (Join-Path $OutputDirectory "health.$lang.html") -Encoding utf8
 }
}
Export-ModuleMember -Function Read-DHPolicy,Read-DHFixture,Get-DHFinding,Get-DHLabSnapshot,Export-DHDashboard
