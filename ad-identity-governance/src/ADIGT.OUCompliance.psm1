Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:roles=[ordered]@{
 EmployeeFinance=@('user');EmployeeHR=@('user');EmployeeIT=@('user')
 PrivilegedTier0=@('user');PrivilegedTier1=@('user');PrivilegedTier2=@('user')
 ServiceAccount=@('user','msDS-ManagedServiceAccount','msDS-GroupManagedServiceAccount')
 DisabledUser=@('user');Workstation=@('computer');Server=@('computer');DomainController=@('computer')
 SecurityGroup=@('group');DistributionGroup=@('group')
}
function Assert-OUCKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-OUCGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-OUCInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Convert-OUCDate($v){
    if($v -isnot [string] -or
        $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){
        throw 'UTC ISO timestamp required.'
    };
    [DateTimeOffset]::ParseExact($v,
        "yyyy-MM-dd'T'HH:mm:ss'Z'",
        [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-OUCText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Get-OUCSuffix($domain){($domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','}
# Only unescaped, single-valued simple RDNs are interpreted. Complex DNs are never split heuristically.
function Test-OUCParent($dn,$suffix,[switch]$OnlyOU){
 if(-not(Test-OUCText $dn 1024)){return $false}
 if(-not $OnlyOU -and $dn -ieq $suffix){return $true}
 if(-not $dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){return $false}
 $prefix=$dn.Substring(0,$dn.Length-$suffix.Length-1)
 if($OnlyOU){return $prefix -match '^OU=[A-Za-z0-9 _.-]+(?:,OU=[A-Za-z0-9 _.-]+)*$'}
 $prefix -match '^(?:OU|CN)=[A-Za-z0-9 _.-]+(?:,(?:OU|CN)=[A-Za-z0-9 _.-]+)*$'
}
function Read-OUCPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-OUCKeys $p @('schemaVersion','mode','domain','domainSid','fixtureAsOfUtc','maxSnapshotAgeHours','placements')
 if(-not(Test-OUCInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.domainSid -isnot [string] -or
     $p.domainSid -notmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}$'){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){if($p.domainSid -cne 'S-1-5-21-100-200-300'){throw 'Invalid fixture SID.'};$null=Convert-OUCDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-OUCInt $p.maxSnapshotAgeHours 1 720)){throw 'Invalid policy freshness.'}
 Assert-OUCKeys $p.placements @($script:roles.Keys)
 $suffix=Get-OUCSuffix $p.domain;$all=@{}
 foreach($role in $script:roles.Keys){
  $list=$p.placements[$role]
  if($list -isnot [array] -or $list.Count -lt 1 -or $list.Count -gt 20){throw 'Invalid placement list.'}
  $seen=@{};foreach($dn in $list){if(-not(Test-OUCParent $dn $suffix -OnlyOU) -or $seen.ContainsKey($dn)){throw 'Invalid or duplicate placement OU.'};$seen[$dn]=1
   if($p.mode -eq 'Fixture' -and $dn -cnotmatch '^OU=LAB-[A-Z0-9-]+(?:,OU=LAB-[A-Z0-9-]+)*,DC=corp,DC=example,DC=com$'){throw 'Nonfixture policy OU.'}
   # Distinct classifications cannot silently share a target in this illustrative separation policy.
   if($all.ContainsKey($dn)){throw 'Placement OU assigned to multiple classifications.'};$all[$dn]=$role
  }
 }
 $p
}
function Read-OUCFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-OUCKeys $x @('id','capturedUtc','inventoryComplete','ouInventoryComplete','knownOUs','objects')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool] -or $x.ouInventoryComplete -isnot [bool] -or $x.objects -isnot [array] -or $x.objects.Count -gt 20000 -or $x.knownOUs -isnot [array] -or $x.knownOUs.Count -gt 20000){throw 'Invalid snapshot.'}
 $null=Convert-OUCDate $x.capturedUtc;$ous=@{};$ids=@{};$dns=@{}
 foreach($dn in $x.knownOUs){if($dn -isnot [string] -or $dn -cnotmatch '^OU=LAB-[A-Z0-9-]+(?:,OU=LAB-[A-Z0-9-]+)*,DC=corp,DC=example,DC=com$' -or $ous.ContainsKey($dn)){throw 'Invalid or duplicate synthetic OU.'};$ous[$dn]=1}
 foreach($o in $x.objects){
  Assert-OUCKeys $o @('guid','name','objectClass','dn','placementReadable','classification','classificationComplete','enabled','privilegedIndicator','dcIndicator','groupCategory','systemReserved')
  if(-not(Test-OUCGuid $o.guid) -or $ids.ContainsKey($o.guid) -or $o.name -isnot [string] -or $o.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or $o.objectClass -cnotin @('user','computer','group','msDS-ManagedServiceAccount','msDS-GroupManagedServiceAccount')){throw 'Invalid object.'};$ids[$o.guid]=1
  if($null -ne $o.dn){
   if($o.dn -isnot [string] -or $o.dn -cnotmatch '^CN=LAB-[A-Z0-9-]+,(?:(?:OU=LAB-[A-Z0-9-]+|CN=Users|CN=Computers|CN=LAB-[A-Z0-9-]+),)*DC=corp,DC=example,DC=com$' -or $dns.ContainsKey($o.dn) -or $o.dn.Split(',')[0] -cne ('CN='+$o.name)){throw 'Invalid or duplicate synthetic DN.'};$dns[$o.dn]=1
  }
  foreach($v in @($o.placementReadable,$o.classificationComplete)){if($v -isnot [bool]){throw 'Invalid completeness flag.'}}
  foreach($v in @($o.enabled,$o.privilegedIndicator,$o.dcIndicator,$o.systemReserved)){if($null -ne $v -and $v -isnot [bool]){throw 'Invalid indicator.'}}
  if($null -ne $o.classification -and ($o.classification -isnot [string] -or $o.classification -cnotin @($script:roles.Keys))){throw 'Invalid classification.'}
  if($null -ne $o.groupCategory -and $o.groupCategory -cnotin @('Security','Distribution')){throw 'Invalid group category.'}
  if(($o.objectClass -eq 'group' -and $null -ne $o.enabled) -or ($o.objectClass -ne 'group' -and $null -ne $o.groupCategory) -or ($o.objectClass -ne 'computer' -and $null -ne $o.dcIndicator)){throw 'Contradictory object attributes.'}
 }
 $x
}
function New-OUCFinding($id,$status,$risk,$code,$o,$x,$parent,$expected,$en,$pt,$action){
 $v=@{};foreach($k in @('guid','name','objectClass','dn','placementReadable','classification','classificationComplete','enabled','privilegedIndicator','dcIndicator','groupCategory','systemReserved')){$v[$k]=if($o){$o[$k]}else{$null}}
 $name=if($o){$o.name}else{'INVENTORY'}
 [pscustomobject][ordered]@{
     id=$id;
     module='ou-compliance';
     subject=$name;
     status=$status;
     severity=$risk;
     detailEn="code=$code; class=$($v.objectClass); registryClass=$($v.classification); actualParent=$parent; allowedParents=$expected; enabled=$($v.enabled); elevatedIndicator=$($v.privilegedIndicator); dcIndicator=$($v.dcIndicator); reserved=$($v.systemReserved); classificationComplete=$($v.classificationComplete); placementReadable=$($v.placementReadable)";
     detailPt="codigo=$code; classe=$($v.objectClass); classificacaoCadastro=$($v.classification); localAtual=$parent; locaisPermitidos=$expected; ativo=$($v.enabled); indicadorPrivilegio=$($v.privilegedIndicator); indicadorDC=$($v.dcIndicator); reservado=$($v.systemReserved); classificacaoCompleta=$($v.classificationComplete); localLegivel=$($v.placementReadable)";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     objectGuid=$v.guid;
     objectName=$name;
     objectClass=$v.objectClass;
     distinguishedName=$v.dn;
     actualParent=$parent;
     allowedParents=$expected;
     classification=$v.classification;
     classificationComplete=$v.classificationComplete;
     placementReadable=$v.placementReadable;
     enabled=$v.enabled;
     privilegedIndicator=$v.privilegedIndicator;
     dcIndicator=$v.dcIndicator;
     groupCategory=$v.groupCategory;
     systemReserved=$v.systemReserved;
     proposal=$action;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc
 }
}
function Get-OUCFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-OUCDate $Policy.fixtureAsOfUtc};$cap=Convert-OUCDate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 if(-not $scope){New-OUCFinding 'OUC-SCOPE' Unknown High 'SCOPE_INCOMPLETE_OR_STALE' $null $Snapshot '' '' 'Refresh inventory and validate classification independently.' 'Atualizar inventário e validar classificação de forma independente.' 'Hold'}
 $suffix=Get-OUCSuffix $Policy.domain;$i=0
 foreach($o in @($Snapshot.objects|Sort-Object guid)){
  $i++;$role=$o.classification;$expected=@();if($null -ne $role -and $Policy.placements.Contains($role)){$expected=@($Policy.placements[$role])}
  $parent='';if($null -ne $o.dn -and $o.dn -match '^CN=[A-Za-z0-9 _.-]+,'){ $candidate=$o.dn.Substring($o.dn.IndexOf(',')+1);if(Test-OUCParent $candidate $suffix){$parent=$candidate}}
  $risk=if($role -like 'PrivilegedTier*' -or $role -in @('DomainController','Server','ServiceAccount') -or $o.privilegedIndicator -ne $false -or $o.dcIndicator -eq $true -or $o.systemReserved -ne $false){'High'}else{'Medium'}
  $status='Unknown';$code='EVIDENCE_INCOMPLETE';$action='Hold';$en='Reconcile classification and location; do not move automatically.';$pt='Conciliar classificação e localização; não mover automaticamente.'
  if($scope){
   if($o.systemReserved -eq $true){$status='NotApplicable';$code='SYSTEM_OBJECT_HOLD';$action='Protect';$en='Preserve reserved/system object and consult directory owner.';$pt='Preservar objeto reservado ou de sistema e consultar responsável pelo diretório.'}
   elseif($null -eq $o.systemReserved){$code='SYSTEM_STATUS_UNVERIFIED'}
   elseif(-not $o.placementReadable -or -not $parent){$code='PLACEMENT_UNVERIFIED'}
   elseif(-not $o.classificationComplete -or $null -eq $role){$code='CLASSIFICATION_UNVERIFIED'}
   elseif($o.objectClass -cnotin $script:roles[$role]){$code='CLASS_CONFLICT'}
   elseif($o.objectClass -eq 'user' -and ($null -eq $o.enabled -or $null -eq $o.privilegedIndicator)){$code='ACCOUNT_STATE_UNVERIFIED'}
   elseif($role -eq 'DisabledUser' -and ($o.enabled -ne $false -or $o.privilegedIndicator -eq $true)){$code='ACCOUNT_CLASS_CONFLICT'}
   elseif($role -like 'Employee*' -and ($o.enabled -ne $true -or $o.privilegedIndicator -eq $true)){$code='ACCOUNT_CLASS_CONFLICT'}
   elseif($role -like 'PrivilegedTier*' -and $o.privilegedIndicator -ne $true){$code='PRIVILEGE_CLASS_CONFLICT'}
   elseif($o.objectClass -eq 'computer' -and ($null -eq $o.dcIndicator -or $null -eq $o.enabled)){$code='COMPUTER_STATE_UNVERIFIED'}
   elseif($o.objectClass -eq 'computer' -and (($role -eq 'DomainController') -ne $o.dcIndicator)){$code='DC_CLASS_CONFLICT'}
   elseif($o.objectClass -eq 'group' -and $null -eq $o.groupCategory){$code='GROUP_CATEGORY_UNVERIFIED'}
   elseif($o.objectClass -eq 'group' -and $role -ne ($o.groupCategory+'Group')){$code='GROUP_CLASS_CONFLICT'}
   elseif(-not $Snapshot.ouInventoryComplete -or @($expected|Where-Object {$_ -notin $Snapshot.knownOUs}).Count -gt 0){$code='TARGET_OU_UNVERIFIED'}
   elseif($parent -match '^OU=' -and $parent -notin $Snapshot.knownOUs){$code='ACTUAL_OU_UNVERIFIED'}
   elseif($parent -in $expected){$status='Pass';$risk='Low';$code='PLACEMENT_MATCH';$action='Retain';$en='Observed immediate parent matches approved synthetic placement.';$pt='Local imediato observado corresponde à classificação fictícia aprovada.'}
   else{
    $status='Fail';$code=if($parent -ieq "CN=Users,$suffix" -or $parent -ieq "CN=Computers,$suffix"){'DEFAULT_CONTAINER'}elseif($parent -ieq $suffix){'DOMAIN_ROOT_PLACEMENT'}else{'PLACEMENT_MISMATCH'}
    $action='ReviewPlacement';$en='Validate owner, target OU, GPO inheritance, delegation and impact; submit an approved change. Never move automatically.';$pt='Validar responsável, OU de destino, herança de GPO, delegação e impacto; submeter mudança aprovada. Nunca mover automaticamente.'
   }
  }
  New-OUCFinding ('OUC-{0:D5}' -f $i) $status $risk $code $o $Snapshot $parent ($expected -join ';') $en $pt $action
 }
 if($i -eq 0 -and $scope){New-OUCFinding 'OUC-SCOPE' NotApplicable Low 'NO_OBJECTS_OBSERVED' $null $Snapshot '' '' 'Confirm intended scope.' 'Confirmar escopo esperado.' 'Hold'}
}
function Initialize-OUCAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-OUCDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-OUCObjects($Base,
    $Server){
    Get-ADObject -LDAPFilter '(|(objectClass=user)(objectClass=computer)(objectClass=group)(objectClass=msDS-ManagedServiceAccount)(objectClass=msDS-GroupManagedServiceAccount))' -SearchBase $Base -SearchScope Subtree -Server $Server -Properties userAccountControl,groupType,adminCount,isCriticalSystemObject,objectSid -ResultPageSize 500 -ResultSetSize 2001 -ErrorAction Stop
}
function Read-OUCOUs($Base,$Server){Get-ADOrganizationalUnit -Filter * -SearchBase $Base -SearchScope Subtree -Server $Server -ResultPageSize 500 -ResultSetSize 2001 -ErrorAction Stop}
function Get-OUCValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-OUCLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=Get-OUCSuffix $Policy.domain
 if(-not(Test-OUCParent $SearchBase $suffix -OnlyOU)){throw 'Explicit simple lab OU required.'}
 Initialize-OUCAD;$d=Read-OUCDomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix -or [string]$d.DomainSID -ne $Policy.domainSid){throw 'Returned domain differs.'}
 $raw=@(Read-OUCObjects $SearchBase $Server);$units=@(Read-OUCOUs $SearchBase $Server)
 if($raw.Count -gt 2000 -or $units.Count -gt 2000){throw 'Inventory limit exceeded.'}
 $seen=@{};$known=@(foreach($u in $units){$dn=[string](Get-OUCValue $u 'DistinguishedName');if(-not(Test-OUCParent $dn $suffix -OnlyOU) -or ($dn -ine $SearchBase -and -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase))){throw 'OU outside simple authorized scope.'};$dn})
 $objects=@(foreach($o in $raw){
  $guid=([string](Get-OUCValue $o 'ObjectGUID')).ToLowerInvariant();$name=[string](Get-OUCValue $o 'Name');$dn=[string](Get-OUCValue $o 'DistinguishedName');$class=[string](Get-OUCValue $o 'ObjectClass')
  if(-not(Test-OUCGuid $guid) -or
      $seen.ContainsKey($guid) -or
      -not(Test-OUCText $name 256) -or
      -not(Test-OUCText $dn 1024) -or
      $dn -notmatch '^CN=[A-Za-z0-9 _.-]+,' -or
      -not(Test-OUCParent ($dn.Substring($dn.IndexOf(',')+1)) $suffix) -or
      -not $dn.EndsWith(','+$SearchBase,
      [StringComparison]::OrdinalIgnoreCase) -or
      $class -notin @('user',
      'computer',
      'group',
      'msDS-ManagedServiceAccount',
      'msDS-GroupManagedServiceAccount')){
      throw 'Invalid or complex scoped object.'
  };
  $seen[$guid]=1
  $u=Get-OUCValue $o 'userAccountControl';$enabled=$null;$dc=$null
  if($class -ne 'group' -and (Test-OUCInt $u 0 2147483647)){$enabled=($u -band 2) -eq 0;if($class -eq 'computer'){$dc=($u -band 8192) -ne 0 -or ($u -band 67108864) -ne 0}}
  $gt=Get-OUCValue $o 'groupType';$category=$null;if($class -eq 'group' -and (Test-OUCInt $gt -2147483648 2147483647)){$category=if(($gt -band -2147483648) -ne 0){'Security'}else{'Distribution'}}
  $admin=Get-OUCValue $o 'adminCount';$priv=if((Test-OUCInt $admin 1 1000000) -or $dc -eq $true){$true}else{$null}
  $critical=Get-OUCValue $o 'isCriticalSystemObject';$sid=[string](Get-OUCValue $o 'objectSid');$reserved=if($critical -eq $true -or $sid -match '^S-1-5-32-' -or ($sid -match '^S-1-5-21-\d+-\d+-\d+-(\d+)$' -and [long]$Matches[1] -lt 1000)){$true}else{$null}
  @{guid=$guid;name=$name;objectClass=$class;dn=$dn;placementReadable=$false;classification=$null;classificationComplete=$false;enabled=$enabled;privilegedIndicator=$priv;dcIndicator=$dc;groupCategory=$category;systemReserved=$reserved}
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;ouInventoryComplete=$false;knownOUs=$known;objects=$objects}
}
Export-ModuleMember -Function Read-OUCPolicy,Read-OUCFixture,Get-OUCFinding,Get-OUCLabSnapshot
