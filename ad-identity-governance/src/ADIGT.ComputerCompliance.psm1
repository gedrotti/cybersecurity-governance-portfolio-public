Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-CCKeys($o,[string[]]$keys){
 if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
 foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-CCInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-CCGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Convert-CCDate($v){
 if($v -isnot [string] -or $v -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC timestamp required.'}
 [DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-CCText($v,$max){$v -is [string] -and $v.Length -le $max -and $v.Length -gt 0 -and $v -notmatch '[\x00-\x1f\x7f]'}
function Test-CCFileTime($v){$null -eq $v -or (Test-CCInt $v 0 2650467743999999999L)}
function Test-CCScopeDN($dn,$base){$dn -is [string] -and ($dn -ieq $base -or ($dn.EndsWith(','+$base,[StringComparison]::OrdinalIgnoreCase) -and $dn.Substring(0,$dn.Length-$base.Length-1) -match '^(?:OU=LAB-[A-Za-z0-9 _-]+,)*(?:OU=LAB-[A-Za-z0-9 _-]+)$'))}
function Read-CCPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-CCKeys $p @('schemaVersion','mode','domain','server','searchBase','fixtureAsOfUtc','maxSnapshotAgeHours','inactiveDays','logonLagDays','passwordAgeDays','newGraceDays','roles','approved')
 if(-not(Test-CCInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.server -isnot [string] -or
     $p.server -notmatch '^lab-[a-z0-9-]+(?:\.[a-z0-9-]+)+$' -or
     -not $p.server.EndsWith('.'+$p.domain,
     [StringComparison]::OrdinalIgnoreCase)){
     throw 'Invalid scope.'
 }
 $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if($p.searchBase -isnot [string] -or $p.searchBase -cne "OU=LAB-MANAGED,$suffix"){throw 'Explicit LAB-MANAGED search base required.'}
 if($p.mode -eq 'Fixture'){$null=Convert-CCDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 foreach($k in @('maxSnapshotAgeHours','inactiveDays','passwordAgeDays','newGraceDays')){if(-not(Test-CCInt $p[$k] 1 3650)){throw 'Invalid threshold.'}}
 if(-not(Test-CCInt $p.logonLagDays 0 365) -or $p.maxSnapshotAgeHours -gt 720 -or $p.approved -isnot [array] -or $p.approved.Count -lt 1 -or $p.approved.Count -gt 20000){throw 'Invalid policy limits.'}
 Assert-CCKeys $p.roles @('Workstation','Server','DomainController')
 foreach($role in $p.roles.Keys){
  $r=$p.roles[$role];Assert-CCKeys $r @('ous','osVersions')
  if($r.ous -isnot [array] -or $r.ous.Count -lt 1 -or $r.ous.Count -gt 100 -or $r.osVersions -isnot [array] -or $r.osVersions.Count -lt 1 -or $r.osVersions.Count -gt 100){throw 'Invalid role rule.'}
  $seen=@{};foreach($ou in $r.ous){if(-not(Test-CCScopeDN $ou $p.searchBase) -or $seen.ContainsKey($ou)){throw 'Invalid role OU.'};$seen[$ou]=1}
  $seen=@{};foreach($os in $r.osVersions){Assert-CCKeys $os @('name','version');if(-not(Test-CCText $os.name 120) -or -not(Test-CCText $os.version 40) -or $seen.ContainsKey($os.name+'|'+$os.version)){throw 'Invalid OS baseline.'};$seen[$os.name+'|'+$os.version]=1}
 }
 $seen=@{};foreach($a in $p.approved){Assert-CCKeys $a @('guid','role','enabled');if(-not(Test-CCGuid $a.guid) -or $seen.ContainsKey($a.guid) -or $a.role -cnotin @('Workstation','Server','DomainController') -or $a.enabled -isnot [bool]){throw 'Invalid approved asset.'};$seen[$a.guid]=1}
 $p
}
function Read-CCFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -ne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-CCKeys $x @('id','domain','server','searchBase','capturedUtc','inventoryComplete','computers')
 if($x.id -isnot [string] -or
     $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.domain -cne $Policy.domain -or
     $x.server -cne $Policy.server -or
     $x.searchBase -cne $Policy.searchBase -or
     $x.inventoryComplete -isnot [bool] -or
     $x.computers -isnot [array] -or
     $x.computers.Count -gt 20000){
     throw 'Invalid snapshot.'
 };
 $null=Convert-CCDate $x.capturedUtc
 $seen=@{};foreach($a in $x.computers){
  Assert-CCKeys $a @('guid','name','parentDN','enabled','isDC','os','osVersion','dnsHostName','createdUtc','logonFileTime','pwdLastSet','complete')
  if(-not(Test-CCGuid $a.guid) -or
      $seen.ContainsKey($a.guid) -or
      $a.name -isnot [string] -or
      $a.name -cnotmatch '^LAB-[A-Z0-9-]{1,50}$' -or
      -not(Test-CCScopeDN $a.parentDN $Policy.searchBase) -or
      $a.complete -isnot [bool] -or
      ($null -ne $a.enabled -and
      $a.enabled -isnot [bool]) -or
      ($null -ne $a.isDC -and
      $a.isDC -isnot [bool]) -or
      -not(Test-CCFileTime $a.logonFileTime) -or
      -not(Test-CCFileTime $a.pwdLastSet)){
      throw 'Invalid computer.'
  };
  $seen[$a.guid]=1
  foreach($k in @('os','osVersion','dnsHostName')){if($null -ne $a[$k] -and -not(Test-CCText $a[$k] 253)){throw 'Invalid computer metadata.'}}
  if($null -ne $a.dnsHostName -and $a.dnsHostName -notmatch '^lab-[a-z0-9-]+\.(?:corp\.example\.com|other\.example\.com)$'){throw 'Synthetic DNS name required.'}
  if($null -ne $a.createdUtc){$null=Convert-CCDate $a.createdUtc}
 }
 $x
}
function New-CCD($status,$code,$severity,$en,$pt){@{status=$status;code=$code;severity=$severity;en=$en;pt=$pt}}
function New-CCRow($id,$subject,$control,$observed,$baseline,$d,$x,$guid){
 [pscustomobject][ordered]@{
     id=$id;
     module='computer-compliance';
     subject=$subject;
     status=$d.status;
     severity=$d.severity;
     detailEn="code=$($d.code); control=$control; observed=$observed; baseline=$baseline";
     detailPt="codigo=$($d.code); controle=$control; observado=$observed; referencia=$baseline";
     recommendationEn=$d.en;
     recommendationPt=$d.pt;
     code=$d.code;
     control=$control;
     observed=$observed;
     baseline=$baseline;
     computerGuid=$guid;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc;
     server=$x.server
 }
}
function Get-CCFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
 $capture=Convert-CCDate $Snapshot.capturedUtc
 $scope=$false;
 if($Policy.mode -eq 'Fixture'){
     $asOf=Convert-CCDate $Policy.fixtureAsOfUtc;
     $scope=$Snapshot.domain -eq $Policy.domain -and
         $Snapshot.server -eq $Policy.server -and
         $Snapshot.searchBase -eq $Policy.searchBase -and
         $capture -le $asOf -and
         ($asOf-$capture).TotalHours -le $Policy.maxSnapshotAgeHours
 }
 $valid=$scope -and $Snapshot.inventoryComplete
 $u=New-CCD Unknown EVIDENCE_UNVERIFIED Medium 'Reconcile evidence with authorized inventory; do not change the account.' 'Conciliar evidência com inventário autorizado; não alterar a conta.'
 $ok=New-CCD Pass CONTROL_MATCH Low 'Retain evidence and schedule review.' 'Manter evidência e agendar revisão.'
 $na=New-CCD NotApplicable DISABLED_ACTIVITY_REVIEW Low 'Review disabled asset lifecycle separately.' 'Revisar ciclo de vida do ativo desabilitado separadamente.'
 New-CCRow CC-INVENTORY INVENTORY Coverage $Snapshot.inventoryComplete True $(if($valid){$ok}else{$u}) $Snapshot $null
 $pm=@{};$am=@{};$dns=@{}
 foreach($a in $Policy.approved){$pm[$a.guid]=$a}
 foreach($a in $Snapshot.computers){$am[$a.guid]=$a;if($a.complete -and $a.dnsHostName){if(-not $dns.ContainsKey($a.dnsHostName)){$dns[$a.dnsHostName]=0};$dns[$a.dnsHostName]++}}
 $dnsComplete=$valid -and -not @($Snapshot.computers|Where-Object {-not $_.complete -or $null -eq $_.dnsHostName}).Count
 foreach($id in @($pm.Keys+$am.Keys|Sort-Object -Unique)){
  $p=if($pm.ContainsKey($id)){$pm[$id]};$a=if($am.ContainsKey($id)){$am[$id]};$name=if($a){$a.name}else{$id};$d=$u
  if($valid){
      if(-not $a){
          $d=New-CCD Fail EXPECTED_ASSET_MISSING High 'Reconcile approved inventory and scope before any recovery.' 'Conciliar inventário aprovado e escopo antes de recuperar.'
      }elseif(-not $p){
          $d=New-CCD Fail UNREGISTERED_COMPUTER Medium 'Confirm owner, intended role and enrollment.' 'Confirmar responsável, função e cadastro.'
      }else{
          $d=$ok
      }
  }
  New-CCRow "$id-INVENTORY" $name Inventory $(if($a){'Observed'}else{'Missing'}) 'Approved GUID' $d $Snapshot $id
  if(-not $a){continue}
  $g=$valid -and $a.complete -and $p;$role=if($p){$Policy.roles[$p.role]};$d=$u
  if($g -and $null -ne $a.enabled){$d=if($a.enabled -eq $p.enabled){$ok}else{New-CCD Fail ENABLEMENT_DEVIATION High 'Verify lifecycle authorization before changing enablement.' 'Verificar autorização do ciclo de vida antes de alterar habilitação.'}}
  New-CCRow "$id-ENABLED" $name Enabled $a.enabled $(if($p){$p.enabled}) $d $Snapshot $id
  $d=$u;if($g -and $a.parentDN){$d=if($a.parentDN -in $role.ous){$ok}else{New-CCD Fail OU_DEVIATION High 'Review role placement and GPO impact before approved move.' 'Revisar OU e impacto de GPO antes de movimentação aprovada.'}}
  New-CCRow "$id-OU" $name Placement $a.parentDN $(if($p){$role.ous -join '; '}) $d $Snapshot $id
  $d=$u;if($g -and $null -ne $a.isDC){$d=if($a.isDC -eq ($p.role -eq 'DomainController')){$ok}else{New-CCD Fail DC_ROLE_DEVIATION High 'Confirm directory account role with infrastructure team.' 'Confirmar função da conta com equipe de infraestrutura.'}}
  New-CCRow "$id-ROLE" $name Role $a.isDC $(if($p){$p.role}) $d $Snapshot $id
  $d=$u;
  if($g -and
      $a.os -and
      $a.osVersion){
      $d=if(@($role.osVersions|Where-Object {
          $_.name -ceq $a.os -and
              $_.version -ceq $a.osVersion
      }).Count){
          $ok
      }else{
          New-CCD Fail OS_BASELINE_DEVIATION Medium 'Confirm actual OS and vendor lifecycle in endpoint inventory.' 'Confirmar SO real e ciclo de suporte no inventário de endpoints.'
      }
  }
  New-CCRow "$id-OS" $name OS "$($a.os); $($a.osVersion)" $(if($p){($role.osVersions|ForEach-Object {"$($_.name); $($_.version)"}) -join ' | '}) $d $Snapshot $id
  $d=$u;if($g -and $a.dnsHostName){$d=if($a.dnsHostName -ieq "$($a.name).$($Policy.domain)"){$ok}else{New-CCD Fail DNS_NAME_DEVIATION Medium 'Verify registered hostname and DNS ownership; no DNS resolution performed.' 'Verificar nome registrado e responsabilidade DNS; sem consulta DNS.'}}
  New-CCRow "$id-DNS" $name DNSName $a.dnsHostName $(if($p){"$($a.name).$($Policy.domain)"}) $d $Snapshot $id
  $d=$u;if($g -and $a.dnsHostName){if($dns[$a.dnsHostName] -gt 1){$d=New-CCD Fail DUPLICATE_DNS_NAME High 'Reconcile duplicate directory names before changing DNS or objects.' 'Conciliar nomes duplicados no AD antes de alterar DNS ou objetos.'}elseif($dnsComplete){$d=$ok}}
  New-CCRow "$id-DNS-UNIQUE" $name DNSUniqueness $(if($a.dnsHostName){$dns[$a.dnsHostName]}) 'Unique within covered scope' $d $Snapshot $id
  $created=$null;if($a.createdUtc){$created=Convert-CCDate $a.createdUtc}
  foreach($control in @('LOGON','PASSWORD')){
   $v=if($control -eq 'LOGON'){$a.logonFileTime}else{$a.pwdLastSet};$age=$null;$d=$u
   $limit=if($control -eq 'LOGON'){$Policy.inactiveDays+$Policy.logonLagDays}else{$Policy.passwordAgeDays}
   if($g -and $null -ne $a.enabled){
    if(-not $a.enabled){$d=$na}
    elseif($null -ne $v -and $created -and $created -le $capture){
     if($v -eq 0){
         if(($capture-$created).TotalDays -lt $Policy.newGraceDays){
             $d=New-CCD NotApplicable NEW_ASSET_GRACE Low 'Review after onboarding grace period.' 'Revisar após período de entrada.'
         }else{
             $d=New-CCD Fail NO_TIMESTAMP_RECORDED Medium 'Corroborate with enrollment, activity and device inventory.' 'Corroborar com cadastro, atividade e inventário de dispositivos.'
         }
     }
     else{
         $dt=[DateTimeOffset]::new([datetime]::FromFileTimeUtc($v));
         if($dt -le $capture -and
             $dt -ge $created){
             $age=[math]::Floor(($capture-$dt).TotalDays);
             if(($capture-$dt).TotalDays -ge $limit){
                 $d=if($control -eq 'LOGON'){
                     New-CCD Fail STALE_LOGON_METADATA Medium 'Validate activity using endpoint and identity telemetry; never disable automatically.' 'Validar atividade com telemetria de endpoint e identidade; não desabilitar automaticamente.'
                 }else{
                     New-CCD Fail STALE_MACHINE_PASSWORD_METADATA Medium 'Review machine password age and secure channel with infrastructure team.' 'Revisar idade da senha da máquina e canal seguro com infraestrutura.'
                 }
             }else{
                 $d=$ok
             }
         }
     }
    }
   }
   New-CCRow "$id-$control" $name $control "filetime=$v; ageDays=$age" "Review at $limit days" $d $Snapshot $id
  }
 }
}
function Initialize-CCLab {if(-not $IsWindows){throw 'Windows RSAT ActiveDirectory required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-CCDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-CCComputers($Base,
    $Server){
    Get-ADComputer -Filter * -SearchBase $Base -SearchScope Subtree -Server $Server -ResultPageSize 256 -ResultSetSize 20001 -Properties Enabled,DistinguishedName,ObjectGUID,Name,dNSHostName,OperatingSystem,OperatingSystemVersion,whenCreated,lastLogonTimestamp,pwdLastSet,userAccountControl -ErrorAction Stop
}
function Get-CCProp($o,$k){if($o -and $null -ne $o.PSObject.Properties[$k]){$o.$k}}
function Get-CCLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -ne 'AuthorizedLab' -or $Server -cne $Policy.server){throw 'Explicit matching lab authorization required.'}
 $domain=$Policy.domain
 if($domain -isnot [string] -or
     $domain -ceq 'corp.example.com' -or
     $domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     $Server -notmatch '^lab-[a-z0-9-]+(?:\.[a-z0-9-]+)+$' -or
     -not $Server.EndsWith('.'+$domain,
     [StringComparison]::OrdinalIgnoreCase)){
     throw 'Invalid laboratory domain/server.'
 }
 $suffix=($domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if($Policy.searchBase -cne "OU=LAB-MANAGED,$suffix"){throw 'Explicit LAB-MANAGED search base required.'}
 Initialize-CCLab
 $d=Read-CCDomain $domain $Server
 if($d.DNSRoot -ne $domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $raw=@(Read-CCComputers $Policy.searchBase $Server);if($raw.Count -gt 20000){throw 'Inventory limit exceeded; no partial export.'}
 $seen=@{};$rows=@(foreach($o in $raw){
  $id=([string](Get-CCProp $o ObjectGUID)).ToLowerInvariant();$dn=[string](Get-CCProp $o DistinguishedName);$name=[string](Get-CCProp $o Name)
  if(-not(Test-CCGuid $id) -or $seen.ContainsKey($id) -or $dn -notmatch '^CN=LAB-[A-Za-z0-9-]+,' -or $name -notmatch '^LAB-[A-Za-z0-9-]+$' -or -not $dn.StartsWith("CN=$name,",[StringComparison]::OrdinalIgnoreCase)){throw 'Unexpected, duplicate or out-of-scope computer.'};$seen[$id]=1
  $parent=$dn.Substring($dn.IndexOf(',')+1);if(-not(Test-CCScopeDN $parent $Policy.searchBase)){throw 'Returned object outside approved scope.'}
  $en=Get-CCProp $o Enabled;if($en -isnot [bool]){$en=$null};$uac=Get-CCProp $o userAccountControl;$dc=if(Test-CCInt $uac 0 2147483647){[bool]($uac -band (8192 -bor 67108864))}else{$null}
  $created=Get-CCProp $o whenCreated;$date=if($created -is [DateTime] -and $created.Kind -ne [DateTimeKind]::Unspecified){$created.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")}else{$null}
  $lg=Get-CCProp $o lastLogonTimestamp;if(-not(Test-CCFileTime $lg)){$lg=$null};$pw=Get-CCProp $o pwdLastSet;if(-not(Test-CCFileTime $pw)){$pw=$null}
  $os=Get-CCProp $o OperatingSystem;if(-not(Test-CCText $os 120)){$os=$null};$ver=Get-CCProp $o OperatingSystemVersion;if(-not(Test-CCText $ver 40)){$ver=$null};$dns=Get-CCProp $o dNSHostName;if(-not(Test-CCText $dns 253)){$dns=$null}
  @{guid=$id;name=$name;parentDN=$parent;enabled=$en;isDC=$dc;os=$os;osVersion=$ver;dnsHostName=$dns;createdUtc=$date;logonFileTime=$lg;pwdLastSet=$pw;complete=$false}
 })
 @{id='LAB-CC-LOCAL';domain=$domain;server=$Server;searchBase=$Policy.searchBase;capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;computers=$rows}
}
Export-ModuleMember -Function Read-CCPolicy,Read-CCFixture,Get-CCFinding,Get-CCLabSnapshot
