Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-SAKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-SAGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Convert-SADate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Test-SABool($v){$null -eq $v -or $v -is [bool]}
function Read-SAPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SAKeys $p @('schemaVersion','mode','domain','fixtureAsOfUtc','maxPasswordAgeDays','candidatePrefixes','registryComplete','registry')
 if($p.schemaVersion -ne 1 -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com'))){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){$null=Convert-SADate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(($p.maxPasswordAgeDays -isnot [int] -and
     $p.maxPasswordAgeDays -isnot [long]) -or
     $p.maxPasswordAgeDays -lt 1 -or
     $p.maxPasswordAgeDays -gt 3650 -or
     $p.registryComplete -isnot [bool] -or
     $p.candidatePrefixes -isnot [array] -or
     $p.candidatePrefixes.Count -gt 20 -or
     $p.registry -isnot [array] -or
     $p.registry.Count -gt 20000){
     throw 'Invalid policy catalog.'
 }
 $prefix=@{};foreach($v in $p.candidatePrefixes){if($v -isnot [string] -or $v -cnotmatch '^[A-Za-z0-9_-]{2,20}$' -or $prefix.ContainsKey($v)){throw 'Invalid/duplicate prefix.'};$prefix[$v]=1}
 $seen=@{};foreach($e in $p.registry){
  Assert-SAKeys $e @('guid','type','ownerId','ownerState','rotation','migration')
  if(-not(Test-SAGuid $e.guid) -or
      $seen.ContainsKey($e.guid) -or
      $e.type -cnotin @('Service',
      'Human') -or
      $e.ownerState -cnotin @('Active',
      'Disabled',
      'Missing',
      'Unknown') -or
      $e.rotation -cnotin @('Vault',
      'Manual',
      'Managed',
      'Unknown') -or
      $e.migration -cnotin @('Compatible',
      'Incompatible',
      'Unknown')){
      throw 'Invalid registry entry.'
  }
  if($e.ownerState -eq 'Missing'){if($null -ne $e.ownerId){throw 'Missing owner cannot have ID.'}}elseif($e.ownerState -in @('Active','Disabled') -and ($e.ownerId -isnot [string] -or [string]::IsNullOrWhiteSpace($e.ownerId))){throw 'Known owner requires ID.'}
  if($null -ne $e.ownerId -and ($e.ownerId -isnot [string] -or $e.ownerId.Length -gt 120 -or ($p.mode -eq 'Fixture' -and $e.ownerId -cnotmatch '^LAB-[A-Z0-9-]+$'))){throw 'Invalid owner ID.'}
  $seen[$e.guid]=1
 }
 $p
}
function Read-SAFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SAKeys $x @('inventoryComplete','accounts')
 if($x.inventoryComplete -isnot [bool] -or $x.accounts -isnot [array] -or $x.accounts.Count -gt 20000){throw 'Invalid snapshot.'}
 $ids=@{};$guids=@{};foreach($a in $x.accounts){
  Assert-SAKeys $a @('id','guid','name','kind','enabled','passwordNeverExpires','passwordLastSetUtc','spnCount','privilege','adminCount','retrievalScope','complete')
  if($a.id -isnot [string] -or
      $a.id -cnotmatch '^LAB-S\d{3,8}$' -or
      $ids.ContainsKey($a.id) -or
      -not(Test-SAGuid $a.guid) -or
      $guids.ContainsKey($a.guid) -or
      $a.name -isnot [string] -or
      $a.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
      $a.kind -cnotin @('User',
      'gMSA',
      'sMSA',
      'dMSA',
      'Other') -or
      -not(Test-SABool $a.enabled) -or
      -not(Test-SABool $a.passwordNeverExpires) -or
      -not(Test-SABool $a.adminCount) -or
      $a.privilege -cnotin @('Critical',
      'High',
      'None',
      'Unknown') -or
      $a.retrievalScope -cnotin @('Approved',
      'Excessive',
      'Unknown',
      'NotApplicable') -or
      $a.complete -isnot [bool]){
      throw 'Invalid account.'
  }
  if($null -ne $a.spnCount -and (($a.spnCount -isnot [int] -and $a.spnCount -isnot [long]) -or $a.spnCount -lt 0 -or $a.spnCount -gt 100000)){throw 'Invalid SPN count.'}
  if($null -ne $a.passwordLastSetUtc){$null=Convert-SADate $a.passwordLastSetUtc}
  if(($a.kind -eq 'gMSA' -and $a.retrievalScope -eq 'NotApplicable') -or ($a.kind -ne 'gMSA' -and $a.retrievalScope -ne 'NotApplicable')){throw 'Invalid retrieval scope for account class.'}
  $ids[$a.id]=1;$guids[$a.guid]=1
 }
 $x
}
function New-SAFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){[pscustomobject][ordered]@{id=$id;module='service-account';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}}
function Get-SAAuditFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-SADate $Policy.fixtureAsOfUtc};$AsOf=$AsOf.ToUniversalTime()
 $complete=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $Policy.registryComplete
 $registry=@{};foreach($r in $Policy.registry){$registry[$r.guid]=$r}
 if(-not $complete){New-SAFinding 'SA-SCOPE' 'INVENTORY' Unknown Medium 'Registry or inventory coverage incomplete.' 'Cobertura do cadastro ou inventário incompleta.' 'Validate independent registry and authorized scope.' 'Validar cadastro independente e escopo autorizado.'}
 elseif($Snapshot.accounts.Count -eq 0){New-SAFinding 'SA-SCOPE' 'INVENTORY' NotApplicable Low 'Empty synthetic inventory.' 'Inventário fictício vazio.' 'Confirm expected population.' 'Confirmar população esperada.'}
 $rank=@{Low=0;Medium=1;High=2;Critical=3};$i=0
 foreach($a in $Snapshot.accounts){
  $i++;$r=$registry[$a.guid];$managed=$a.kind -in @('gMSA','sMSA','dMSA')
  $hint=$null -ne $a.spnCount -and $a.spnCount -gt 0
  foreach($prefix in $Policy.candidatePrefixes){if($a.name.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){$hint=$true}}
  $confirmed=$managed -or ($null -ne $r -and $r.type -eq 'Service')
  $status='Unknown';$sev='Medium';$age=$null;$unknown=[System.Collections.Generic.List[string]]::new();$hits=[System.Collections.Generic.List[object]]::new()
  $recEn='Validate service purpose, accountable owner, collected evidence and dependencies before changing anything.'
  $recPt='Validar finalidade, responsável, evidências e dependências antes de qualquer mudança.'
  if($a.kind -eq 'Other'){$status=if($confirmed){'Unknown'}else{'NotApplicable'};$sev='Low';$unknown.Add('UNSUPPORTED_CLASS')}
  elseif($managed -and $null -ne $r -and $r.type -eq 'Human'){$unknown.Add('REGISTRY_CLASS_CONFLICT')}
  elseif(-not $confirmed){
   if($null -ne $r -and $r.type -eq 'Human' -and -not $hint){$status='NotApplicable';$sev='Low'}
   elseif($hint){$unknown.Add('SERVICE_CANDIDATE_ONLY')}
   elseif($null -ne $a.spnCount -and $complete -and $a.complete){$status='NotApplicable';$sev='Low'}
   else{$unknown.Add('SERVICE_IDENTITY_UNCONFIRMED')}
  }elseif($a.enabled -eq $false){$status='NotApplicable';$sev='Low';$unknown.Add('DISABLED_REVIEW_DEPENDENCIES')}
  else{
   if($null -eq $a.enabled){$unknown.Add('ENABLED_UNKNOWN')}
   if(-not $complete -or -not $a.complete){$unknown.Add('EVIDENCE_INCOMPLETE')}
   if($null -eq $r){if($Policy.mode -eq 'Fixture' -and $Policy.registryComplete){$hits.Add(@{code='UNREGISTERED_MANAGED';risk='High'})}else{$unknown.Add('REGISTRY_UNKNOWN')}}
   else{
    switch($r.ownerState){'Missing'{$hits.Add(@{code='OWNER_MISSING';risk='High'})};'Disabled'{$hits.Add(@{code='OWNER_DISABLED';risk='High'})};'Unknown'{$unknown.Add('OWNER_UNKNOWN')}}
    if($r.rotation -eq 'Unknown'){$unknown.Add('ROTATION_UNKNOWN')}
    if(($managed -and $r.rotation -in @('Vault','Manual')) -or (-not $managed -and $r.rotation -eq 'Managed')){$unknown.Add('ROTATION_CLASS_CONFLICT')}
   }
   if($a.privilege -in @('High','Critical')){$hits.Add(@{code='PRIVILEGED_ASSIGNMENT';risk=$a.privilege})}elseif($a.privilege -eq 'Unknown'){$unknown.Add('PRIVILEGE_UNKNOWN')}
   if($a.adminCount -eq $true){$unknown.Add('ADMINCOUNT_REVIEW')}elseif($null -eq $a.adminCount){$unknown.Add('ADMINCOUNT_UNKNOWN')}
   if($a.kind -eq 'User'){
    if($a.passwordNeverExpires -eq $true){$hits.Add(@{code='PASSWORD_NEVER_EXPIRES';risk='High'})}elseif($null -eq $a.passwordNeverExpires){$unknown.Add('EXPIRATION_UNKNOWN')}
    if($null -eq $a.passwordLastSetUtc){$unknown.Add('PASSWORD_AGE_UNKNOWN')}
    else{$t=Convert-SADate $a.passwordLastSetUtc;if($t -gt $AsOf){$unknown.Add('PASSWORD_DATE_FUTURE')}else{$age=[math]::Floor(($AsOf-$t).TotalDays);if(($AsOf-$t).TotalDays -gt $Policy.maxPasswordAgeDays){$hits.Add(@{code='PASSWORD_AGE_EXCEEDED';risk='High'})}}}
    if($null -ne $r -and $r.migration -eq 'Compatible'){$recEn+=' Assess gMSA migration with application owner; test compatibility.';$recPt+=' Avaliar migração para gMSA com responsável e testar compatibilidade.'}
   }elseif($a.kind -eq 'gMSA'){
    if($a.retrievalScope -eq 'Excessive'){$hits.Add(@{code='RETRIEVAL_SCOPE_EXCESSIVE';risk='High'})}elseif($a.retrievalScope -eq 'Unknown'){$unknown.Add('RETRIEVAL_SCOPE_UNKNOWN')}
   }elseif($a.kind -eq 'dMSA'){$unknown.Add('DMSA_NOT_VALIDATED')}
   if($hits.Count){
       $sev=($hits|Sort-Object @{
           Expression={
               $rank[$_.risk]
           };
           Descending=$true
       }|Select-Object -First 1).risk;
       if($Policy.mode -eq 'Fixture' -and
           $a.enabled -eq $true){
           $status='Fail'
       };
       $recEn+=' Review and approve least-privilege, ownership or credential lifecycle treatment; no automatic changes.';
       $recPt+=' Revisar e aprovar tratamento de privilégio mínimo, titularidade ou ciclo de credenciais; sem alteração automática.'
   }
   elseif($unknown.Count -eq 0){$status='Pass';$sev='Low'}
  }
  $codes=@($hits|ForEach-Object {$_.code}) -join ',';$unc=@($unknown) -join ','
  $owner=if($null -ne $r){$r.ownerState}else{'NotRegistered'};$rotation=if($null -ne $r){$r.rotation}else{'Unknown'}
  $en="kind=$($a.kind); confirmed=$confirmed; name=$($a.name); enabled=$($a.enabled); ownerState=$owner; rotationClaim=$rotation; passwordAgeDays=$age; spnCount=$($a.spnCount); privilege=$($a.privilege); retrievalScope=$($a.retrievalScope); findings=$codes; uncertainty=$unc"
  $pt="tipo=$($a.kind); confirmado=$confirmed; nome=$($a.name); habilitada=$($a.enabled); estadoResponsavel=$owner; rotacaoDeclarada=$rotation; idadeSenhaDias=$age; quantidadeSPN=$($a.spnCount); privilegio=$($a.privilege); escopoRecuperacao=$($a.retrievalScope); achados=$codes; incerteza=$unc"
  New-SAFinding ('SA-{0:D5}' -f $i) $a.id $status $sev $en $pt $recEn $recPt
 }
}
function Initialize-SAAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-SADomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-SAUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties PasswordNeverExpires,PasswordLastSet,servicePrincipalName,adminCount,memberOf,primaryGroupID -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Read-SAManaged($SearchBase,$Server){Get-ADServiceAccount -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties servicePrincipalName,adminCount,memberOf,primaryGroupID -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Read-SAGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -ErrorAction Stop}
function Get-SAValue($o,$name){$p=$o.PSObject.Properties[$name];if($null -ne $p){$p.Value}}
function Get-SALabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
 if($SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
 Initialize-SAAD
 $d=Read-SADomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $domainSid=[string]$d.DomainSID;if($domainSid -notmatch '^S-1-5-21-\d+-\d+-\d+$'){throw 'Invalid domain SID.'}
 $criticalDNs=@{}
 foreach($criticalSid in @("$domainSid-512",'S-1-5-32-544')){
  $g=Read-SAGroup $criticalSid $Server
  $gdn=[string](Get-SAValue $g 'DistinguishedName')
  if([string](Get-SAValue $g 'SID') -ne $criticalSid -or -not $gdn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $criticalDNs.ContainsKey($gdn)){throw 'Unexpected critical group.'}
  $criticalDNs[$gdn]=1
 }
 $users=@(Read-SAUsers $SearchBase $Server);$managed=@(Read-SAManaged $SearchBase $Server)
 if($users.Count+$managed.Count -gt 20000){throw 'Account scope exceeds safety limit.'}
 $seen=@{};$accounts=@(foreach($u in @($users+$managed)){
  $guid=([string](Get-SAValue $u 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-SAValue $u 'SID');$dn=[string](Get-SAValue $u 'DistinguishedName')
  if(-not(Test-SAGuid $guid) -or $seen.ContainsKey($guid) -or $sid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or -not $sid.StartsWith("$domainSid-") -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid/duplicate scoped account.'};$seen[$guid]=1
  $kind=switch([string](Get-SAValue $u 'ObjectClass')){'user'{'User'};'msDS-GroupManagedServiceAccount'{'gMSA'};'msDS-ManagedServiceAccount'{'sMSA'};'msDS-DelegatedManagedServiceAccount'{'dMSA'};default{'Other'}}
  $enabled=Get-SAValue $u 'Enabled';if($enabled -isnot [bool]){$enabled=$null}
  $pne=Get-SAValue $u 'PasswordNeverExpires';if($pne -isnot [bool]){$pne=$null}
  $date=Get-SAValue $u 'PasswordLastSet';$pwd=$null;if($date -is [datetime] -and $date.Kind -ne [DateTimeKind]::Unspecified -and $date -gt [datetime]'1601-01-01'){$pwd=$date.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")}
  $admin=Get-SAValue $u 'adminCount';$ac=$null;if($admin -is [int] -or $admin -is [long]){$ac=$admin -eq 1}
  $spn=Get-SAValue $u 'servicePrincipalName';$count=$null;if($null -ne $spn){$count=@($spn).Count}
  $priv='Unknown'
  $primary=Get-SAValue $u 'primaryGroupID'
  if([string]$primary -eq '512'){$priv='Critical'}
  foreach($dnMember in @(Get-SAValue $u 'memberOf')){if($null -ne $dnMember -and $criticalDNs.ContainsKey([string]$dnMember)){$priv='Critical'}}
  @{id=$guid;guid=$guid;name=[string](Get-SAValue $u 'SamAccountName');kind=$kind;enabled=$enabled;passwordNeverExpires=$pne;passwordLastSetUtc=$pwd;spnCount=$count;privilege=$priv;adminCount=$ac;retrievalScope=$(if($kind -eq 'gMSA'){'Unknown'}else{'NotApplicable'});complete=$false}
 })
 @{inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-SAPolicy,Read-SAFixture,Get-SAAuditFinding,Get-SALabSnapshot
