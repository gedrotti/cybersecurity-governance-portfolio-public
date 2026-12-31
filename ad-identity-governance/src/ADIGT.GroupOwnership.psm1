Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-GOKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-GOGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-GOInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-GOSid($s,$domain){$s -is [string] -and $s -cmatch ('^(?:'+[regex]::Escape($domain)+'|S-1-5-32)-[0-9]{1,10}$') -and (Test-GOInt ([long]$s.Split('-')[-1]) 1 4294967295)}
function Convert-GODate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Test-GOText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Test-GOLabDN($dn,$suffix){(Test-GOText $dn 1024) -and $dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -and $dn.Substring(0,$dn.Length-$suffix.Length-1) -match '^CN=[A-Za-z0-9 _.-]+(?:(?:,OU=|,CN=)[A-Za-z0-9 _.-]+)*$'}
function Read-GOPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-GOKeys $p @('schemaVersion','mode','domain','domainSid','fixtureAsOfUtc','maxSnapshotAgeHours','maxAttestationAgeDays','privilegedSids')
 if(-not(Test-GOInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.domainSid -isnot [string] -or
     $p.domainSid -notmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}$'){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){if($p.domainSid -cne 'S-1-5-21-100-200-300'){throw 'Invalid fixture SID.'};$null=Convert-GODate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-GOInt $p.maxSnapshotAgeHours 1 720) -or -not(Test-GOInt $p.maxAttestationAgeDays 1 3650) -or $p.privilegedSids -isnot [array] -or $p.privilegedSids.Count -gt 1000){throw 'Invalid policy threshold.'}
 $seen=@{};foreach($s in $p.privilegedSids){if(-not(Test-GOSid $s $p.domainSid) -or $seen.ContainsKey($s)){throw 'Invalid or duplicate privileged SID.'};$seen[$s]=1}
 $p
}
function Read-GOFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-GOKeys $x @('id','capturedUtc','inventoryComplete','groups')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool] -or $x.groups -isnot [array] -or $x.groups.Count -gt 20000){throw 'Invalid snapshot.'};$null=Convert-GODate $x.capturedUtc
 $ids=@{};$sids=@{}
 foreach($g in $x.groups){
  Assert-GOKeys $g @('guid','sid','name','category','adminCount','privilegeEvidenceComplete','managedByReadable','managedBy','lookup','ownerGuid','ownerClass','ownerEnabled','registryComplete','expectedOwnerGuid','attestedUtc')
  if(-not(Test-GOGuid $g.guid) -or
      $ids.ContainsKey($g.guid) -or
      -not(Test-GOSid $g.sid $Policy.domainSid) -or
      $sids.ContainsKey($g.sid) -or
      $g.name -isnot [string] -or
      $g.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or
      $g.category -cnotin @('Security',
      'Distribution') -or
      $g.lookup -cnotin @('NotAttempted',
      'Found',
      'NotFound',
      'Unknown')){
      throw 'Invalid group.'
  }
  $ids[$g.guid]=1;$sids[$g.sid]=1
  foreach($v in @($g.privilegeEvidenceComplete,$g.managedByReadable,$g.registryComplete)){if($v -isnot [bool]){throw 'Invalid completeness flag.'}}
  if($null -ne $g.adminCount -and -not(Test-GOInt $g.adminCount 0 1000000)){throw 'Invalid adminCount.'}
  if($null -ne $g.managedBy -and ($g.managedBy -isnot [string] -or $g.managedBy -cnotmatch '^CN=LAB-[A-Z0-9-]+,OU=LAB-(?:USERS|GROUPS),DC=corp,DC=example,DC=com$')){throw 'Nonfixture owner DN.'}
  if($null -ne $g.ownerGuid -and -not(Test-GOGuid $g.ownerGuid)){throw 'Invalid owner GUID.'}
  if($null -ne $g.expectedOwnerGuid -and -not(Test-GOGuid $g.expectedOwnerGuid)){throw 'Invalid registry GUID.'}
  if($null -ne $g.ownerClass -and $g.ownerClass -cnotin @('user','group','computer','contact','serviceAccount','other')){throw 'Invalid owner class.'}
  if($null -ne $g.ownerEnabled -and $g.ownerEnabled -isnot [bool]){throw 'Invalid owner enabled.'}
  if($null -ne $g.attestedUtc){$null=Convert-GODate $g.attestedUtc}
  if(($g.lookup -eq 'Found' -and
      ($null -eq $g.managedBy -or
      $null -eq $g.ownerGuid -or
      $null -eq $g.ownerClass)) -or
      ($g.lookup -ne 'Found' -and
      ($null -ne $g.ownerGuid -or
      $null -ne $g.ownerClass -or
      $null -ne $g.ownerEnabled)) -or
      ($null -eq $g.managedBy -and
      $g.lookup -ne 'NotAttempted') -or
      ($null -ne $g.managedBy -and
      $g.lookup -eq 'NotAttempted') -or
      ($g.ownerClass -ne 'user' -and
      $null -ne $g.ownerEnabled) -or
      ($null -eq $g.expectedOwnerGuid -and
      $null -ne $g.attestedUtc)){
      throw 'Contradictory owner evidence.'
  }
 }
 $x
}
function New-GOFinding($id,$status,$risk,$code,$g,$x,$sensitive,$en,$pt,$action){
 $name=if($g){$g.name}else{'INVENTORY'}
 $v=@{};foreach($k in @('guid','sid','category','adminCount','privilegeEvidenceComplete','managedByReadable','managedBy','lookup','ownerGuid','ownerClass','ownerEnabled','registryComplete','expectedOwnerGuid','attestedUtc')){$v[$k]=if($g){$g[$k]}else{$null}}
 [pscustomobject][ordered]@{
     id=$id;
     module='group-ownership';
     subject=$name;
     status=$status;
     severity=$risk;
     detailEn="code=$code; SID=$($v.sid); elevatedIndicator=$sensitive; managedBy=$($v.managedBy); lookup=$($v.lookup); ownerGuid=$($v.ownerGuid); class=$($v.ownerClass); enabled=$($v.ownerEnabled); registryOwner=$($v.expectedOwnerGuid); attested=$($v.attestedUtc); readable=$($v.managedByReadable); registryComplete=$($v.registryComplete)";
     detailPt="codigo=$code; SID=$($v.sid); indicadorPrivilegio=$sensitive; managedBy=$($v.managedBy); consulta=$($v.lookup); GUIDResponsavel=$($v.ownerGuid); classe=$($v.ownerClass); ativo=$($v.ownerEnabled); cadastro=$($v.expectedOwnerGuid); atestado=$($v.attestedUtc); leitura=$($v.managedByReadable); cadastroCompleto=$($v.registryComplete)";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     groupGuid=$v.guid;
     groupSid=$v.sid;
     groupName=$name;
     category=$v.category;
     adminCount=$v.adminCount;
     privilegeEvidenceComplete=$v.privilegeEvidenceComplete;
     elevatedIndicator=$sensitive;
     managedByReadable=$v.managedByReadable;
     managedBy=$v.managedBy;
     ownerLookup=$v.lookup;
     ownerGuid=$v.ownerGuid;
     ownerClass=$v.ownerClass;
     ownerEnabled=$v.ownerEnabled;
     registryComplete=$v.registryComplete;
     expectedOwnerGuid=$v.expectedOwnerGuid;
     attestedUtc=$v.attestedUtc;
     proposal=$action;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc
 }
}
function Get-GOFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-GODate $Policy.fixtureAsOfUtc}
 $cap=Convert-GODate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 if(-not $scope){New-GOFinding 'GO-SCOPE' Unknown High 'SCOPE_INCOMPLETE_OR_STALE' $null $Snapshot $null 'Refresh scope and independently validate ownership evidence.' 'Atualizar escopo e validar evidência de responsabilidade.' 'Hold'}
 $i=0
 foreach($g in @($Snapshot.groups|Sort-Object sid)){
  $i++;$sensitive=$g.sid -in $Policy.privilegedSids -or $g.sid.StartsWith('S-1-5-32-') -or [long]$g.sid.Split('-')[-1] -lt 1000 -or $g.adminCount -gt 0
  $risk=if($sensitive -or -not $g.privilegeEvidenceComplete -or $null -eq $g.adminCount){'High'}else{'Medium'}
  $status='Unknown';$code='EVIDENCE_INCOMPLETE';$action='Hold';$en='Reconcile directory and governance registry; do not assign automatically.';$pt='Conciliar diretório e cadastro de governança; não atribuir automaticamente.'
  if($scope){
   if(-not $g.managedByReadable){$code='MANAGEDBY_UNVERIFIED'}
   elseif($null -eq $g.managedBy){$status='Fail';$code='OWNER_MISSING';$action='AssignViaApproval';$en='Identify accountable business owner and obtain approved assignment.';$pt='Identificar responsável de negócio e obter aprovação da atribuição.'}
   elseif($g.lookup -eq 'NotFound'){$status='Fail';$code='OWNER_NOT_FOUND';$action='ReconcileOwner';$en='Validate stale reference and nominate replacement through change control.';$pt='Validar referência desatualizada e indicar substituto por mudança aprovada.'}
   elseif($g.lookup -ne 'Found'){$code='OWNER_LOOKUP_UNVERIFIED'}
   elseif($g.ownerGuid -eq $g.guid){$status='Fail';$code='SELF_REFERENCE';$action='ReconcileOwner';$en='Resolve inconsistent identity evidence.';$pt='Corrigir evidência inconsistente de identidade.'}
   elseif($g.ownerClass -ne 'user'){
       $status='Fail';
       $code='OWNER_TYPE_REVIEW';
       $action='ReviewOwnerType';
       $en='Policy requires an accountable individual; verify approved group or nonhuman ownership model.';
       $pt='Política exige pessoa responsável; validar modelo aprovado de grupo ou identidade não humana.'
   }
   elseif($null -eq $g.ownerEnabled){$code='OWNER_STATE_UNVERIFIED'}
   elseif(-not $g.ownerEnabled){$status='Fail';$code='OWNER_DISABLED';$action='ReassignViaApproval';$en='Confirm transition and appoint active owner through approval.';$pt='Confirmar transição e designar responsável ativo mediante aprovação.'}
   elseif(-not $g.registryComplete){$code='REGISTRY_UNVERIFIED'}
   elseif($null -eq $g.expectedOwnerGuid){$status='Fail';$code='REGISTRY_OWNER_MISSING';$action='RegisterOwner';$en='Record accountable owner with approval.';$pt='Registrar responsável com aprovação.'}
   elseif($g.expectedOwnerGuid -ne $g.ownerGuid){$status='Fail';$code='OWNER_MISMATCH';$action='ReconcileOwner';$en='Reconcile managedBy with approved registry using immutable GUID.';$pt='Conciliar managedBy com cadastro aprovado usando GUID imutável.'}
   elseif($null -eq $g.attestedUtc){$status='Fail';$code='ATTESTATION_MISSING';$action='RequestAttestation';$en='Obtain documented ownership attestation.';$pt='Obter confirmação documentada do responsável.'}
   else{
    $att=Convert-GODate $g.attestedUtc
    if($att -gt $cap){$code='ATTESTATION_FUTURE'}
    elseif(($cap-$att).TotalDays -gt $Policy.maxAttestationAgeDays){$status='Fail';$code='ATTESTATION_EXPIRED';$action='RequestAttestation';$en='Recertify accountable ownership.';$pt='Recertificar responsabilidade.'}
    elseif(-not $g.privilegeEvidenceComplete -or $null -eq $g.adminCount){$code='PRIVILEGE_UNVERIFIED'}
    else{$status='Pass';$risk='Low';$code='OWNER_ATTESTED';$action='Retain';$en='Observed owner matches current synthetic attestation; continue periodic review.';$pt='Responsável observado coincide com atestado fictício vigente; manter revisão periódica.'}
   }
  }
  New-GOFinding ('GO-{0:D5}' -f $i) $status $risk $code $g $Snapshot $sensitive $en $pt $action
 }
 if($i -eq 0 -and $scope){New-GOFinding 'GO-SCOPE' NotApplicable Low 'NO_GROUPS_OBSERVED' $null $Snapshot $null 'Confirm intended scope.' 'Confirmar escopo esperado.' 'Hold'}
}
function Initialize-GOAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-GODomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-GOGroups($Base,$Server){Get-ADGroup -Filter * -SearchBase $Base -SearchScope Subtree -Server $Server -Properties managedBy,adminCount -ResultPageSize 500 -ResultSetSize 2001 -ErrorAction Stop}
function Read-GOOwner($DN,$Server){Get-ADObject -Identity $DN -Server $Server -Properties userAccountControl -ErrorAction Stop}
function Get-GOValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-GOLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead,[switch]$AuthorizeOwnerLookup)
 if(-not $AuthorizeLabRead -or -not $AuthorizeOwnerLookup -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab and owner lookup required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
 Initialize-GOAD
 $d=Read-GODomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix -or [string]$d.DomainSID -ne $Policy.domainSid){throw 'Returned domain differs.'}
 $objects=@(Read-GOGroups $SearchBase $Server);if($objects.Count -gt 2000){throw 'Group inventory limit exceeded.'}
 $seen=@{};$sids=@{};$cache=@{}
 $groups=@(foreach($o in $objects){
  $guid=([string](Get-GOValue $o 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-GOValue $o 'SID');$dn=[string](Get-GOValue $o 'DistinguishedName');$name=[string](Get-GOValue $o 'Name');$category=[string](Get-GOValue $o 'GroupCategory')
  if(-not(Test-GOGuid $guid) -or
      $seen.ContainsKey($guid) -or
      -not(Test-GOSid $sid $Policy.domainSid) -or
      $sids.ContainsKey($sid) -or
      -not(Test-GOLabDN $dn $suffix) -or
      -not $dn.EndsWith(','+$SearchBase,
      [StringComparison]::OrdinalIgnoreCase) -or
      -not(Test-GOText $name 256) -or
      $category -notin @('Security',
      'Distribution')){
      throw 'Invalid scoped group.'
  };
  $seen[$guid]=1;
  $sids[$sid]=1
  $admin=Get-GOValue $o 'adminCount';if(-not(Test-GOInt $admin 0 1000000)){$admin=$null}
  $mb=Get-GOValue $o 'managedBy';$lookup='NotAttempted';$ownerGuid=$null;$class=$null;$enabled=$null
  if($null -ne $mb){
   $lookup='Unknown'
   if(Test-GOLabDN $mb $suffix){
    if(-not $cache.ContainsKey($mb)){try{$res=@(Read-GOOwner $mb $Server);$cache[$mb]=if($res.Count -eq 1){$res[0]}else{$null}}catch{$cache[$mb]=$null}}
    $r=$cache[$mb]
    if($null -ne $r -and [string](Get-GOValue $r 'DistinguishedName') -eq $mb){
     $candidate=([string](Get-GOValue $r 'ObjectGUID')).ToLowerInvariant();$c=[string](Get-GOValue $r 'ObjectClass')
     if((Test-GOGuid $candidate) -and (Test-GOText $c 64)){$ownerGuid=$candidate;$class=$c;$lookup='Found';$u=Get-GOValue $r 'userAccountControl';if($class -eq 'user' -and (Test-GOInt $u 0 2147483647)){$enabled=($u -band 2) -eq 0}}
    }
   }else{$mb=$null}
  }
  @{guid=$guid;sid=$sid;name=$name;category=$category;adminCount=$admin;privilegeEvidenceComplete=$false;managedByReadable=$false;managedBy=$mb;lookup=$lookup;ownerGuid=$ownerGuid;ownerClass=$class;ownerEnabled=$enabled;registryComplete=$false;expectedOwnerGuid=$null;attestedUtc=$null}
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;groups=$groups}
}
Export-ModuleMember -Function Read-GOPolicy,Read-GOFixture,Get-GOFinding,Get-GOLabSnapshot
