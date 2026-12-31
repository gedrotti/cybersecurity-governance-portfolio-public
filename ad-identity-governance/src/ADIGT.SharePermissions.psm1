Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:mask=@{Read=1179817L;Change=1245631L;Full=2032127L}
$script:dept=@('Finance','HR','IT','Shared','Operations')
function Assert-SMBKeys($o,[string[]]$keys){
 if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
 foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-SMBInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-SMBSid($v,$domainSid){
 if($v -isnot [string] -or $v -cnotmatch '^S-1-5-(?:[0-9]{1,10}-){0,14}[0-9]{1,10}$' -and $v -cne 'S-1-1-0'){return $false}
 foreach($n in $v.Split('-')[2..($v.Split('-').Count-1)]){if([long]$n -gt 4294967295){return $false}}
 $v -match ('^'+[regex]::Escape($domainSid)+'-(?:0|[1-9][0-9]{0,9})$') -or $v -in @('S-1-1-0','S-1-5-7','S-1-5-11','S-1-5-18','S-1-5-19','S-1-5-20','S-1-5-32-544','S-1-5-32-545','S-1-5-32-546')
}
function Test-SMBBroad($sid,$d){$sid -in @('S-1-1-0','S-1-5-7','S-1-5-11','S-1-5-32-545','S-1-5-32-546',"$d-513","$d-514","$d-515")}
function Convert-SMBDate($v){
 if($v -isnot [string] -or $v -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC timestamp required.'}
 [DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-SMBFresh($v,$asOf,$max){$d=Convert-SMBDate $v;$d -le $asOf -and ($asOf-$d).TotalHours -le $max}
function Test-SMBPath($v){
 if($v -isnot [string] -or $v.Length -gt 240 -or $v -notmatch '^[A-Za-z]:\\[A-Za-z0-9 _-]+(?:\\[A-Za-z0-9 _-]+)*$'){return $false}
 foreach($part in $v.Substring(3).Split('\')){if($part.Trim() -ne $part -or $part -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){return $false}}
 $true
}
function Read-SMBPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SMBKeys $p @('schemaVersion','mode','domain','domainSid','server','fixtureAsOfUtc','maxSnapshotAgeHours','targets')
 if(-not(Test-SMBInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     $p.domainSid -isnot [string] -or
     $p.domainSid -notmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}$' -or
     -not(Test-SMBSid ($p.domainSid+'-1') $p.domainSid) -or
     $p.server -isnot [string] -or
     $p.server -cnotmatch '^LAB-[A-Z0-9-]{1,11}$'){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){
  if($p.domain -cne 'corp.example.com' -or $p.domainSid -cne 'S-1-5-21-100-200-300' -or $p.server -cne 'LAB-FS01'){throw 'Synthetic scope required.'}
  $null=Convert-SMBDate $p.fixtureAsOfUtc
 }elseif($null -ne $p.fixtureAsOfUtc -or $p.domain -eq 'corp.example.com'){throw 'Lab requires distinct domain and current UTC.'}
 if(-not(Test-SMBInt $p.maxSnapshotAgeHours 1 720) -or $p.targets -isnot [array] -or $p.targets.Count -lt 1 -or $p.targets.Count -gt 100){throw 'Invalid policy limits.'}
 $ids=@{};$names=@{}
 foreach($t in $p.targets){
  Assert-SMBKeys $t @('id','name','path','department','sensitive','approvedOwnerSid','grants','requireEncryption')
  if($t.id -isnot [string] -or
      $t.id -cnotmatch '^LAB-[A-Z0-9-]{1,80}$' -or
      $ids.ContainsKey($t.id) -or
      $t.name -isnot [string] -or
      $t.name -cnotmatch '^LAB-[A-Z0-9-]{1,60}\$?$' -or
      $names.ContainsKey($t.name) -or
      -not(Test-SMBPath $t.path) -or
      $t.department -cnotin $script:dept -or
      $t.sensitive -isnot [bool] -or
      $t.requireEncryption -isnot [bool] -or
      -not(Test-SMBSid $t.approvedOwnerSid $p.domainSid) -or
      (Test-SMBBroad $t.approvedOwnerSid $p.domainSid)){
      throw 'Invalid or duplicate share policy.'
  }
  if($p.mode -eq 'Fixture' -and $t.path -cnotmatch '^X:\\LAB\\LAB-[A-Z0-9-]+$'){throw 'Nonfixture path.'}
  $ids[$t.id]=1;$names[$t.name]=1
  if($t.grants -isnot [array] -or $t.grants.Count -gt 200){throw 'Invalid grants.'}
  $seen=@{}
  foreach($g in $t.grants){
   Assert-SMBKeys $g @('sid','maxRight')
   if(-not(Test-SMBSid $g.sid $p.domainSid) -or (Test-SMBBroad $g.sid $p.domainSid) -or $seen.ContainsKey($g.sid) -or $g.maxRight -cnotin @('Read','Change','Full')){throw 'Invalid grant.'};$seen[$g.sid]=1
  }
 }
 $p
}
function Read-SMBFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SMBKeys $x @('id','server','capturedUtc','inventoryComplete','ownerRegistryComplete','ntfsSnapshotId','shares')
 if($x.id -isnot [string] -or
     $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.server -cne $Policy.server -or
     $x.inventoryComplete -isnot [bool] -or
     $x.ownerRegistryComplete -isnot [bool] -or
     $x.ntfsSnapshotId -isnot [string] -or
     $x.ntfsSnapshotId -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.shares -isnot [array] -or
     $x.shares.Count -gt 100){
     throw 'Invalid share snapshot.'
 }
 $null=Convert-SMBDate $x.capturedUtc
 $known=@{};foreach($t in $Policy.targets){$known[$t.id]=$t}
 $seen=@{};$total=0
 foreach($s in $x.shares){
  Assert-SMBKeys $s @('id','name','path','aclReadable','special','encryptData','ownerSid','aces')
  if($s.id -isnot [string] -or
      -not $known.ContainsKey($s.id) -or
      $seen.ContainsKey($s.id) -or
      $s.name -cne $known[$s.id].name -or
      -not(Test-SMBPath $s.path) -or
      $s.path -cnotmatch '^X:\\LAB\\LAB-[A-Z0-9-]+$' -or
      $s.aclReadable -isnot [bool] -or
      $s.special -isnot [bool] -or
      ($null -ne $s.encryptData -and
      $s.encryptData -isnot [bool]) -or
      ($null -ne $s.ownerSid -and
      -not(Test-SMBSid $s.ownerSid $Policy.domainSid)) -or
      $s.aces -isnot [array] -or
      $s.aces.Count -gt 2000 -or
      (-not $s.aclReadable -and
      $s.aces.Count -gt 0)){
      throw 'Invalid share evidence.'
  }
  $seen[$s.id]=1;$total+=$s.aces.Count;if($total -gt 20000){throw 'ACE limit.'}
  foreach($a in $s.aces){
   Assert-SMBKeys $a @('sid','accountName','type','right')
   if(($null -ne $a.sid -and
       -not(Test-SMBSid $a.sid $Policy.domainSid)) -or
       ($null -ne $a.accountName -and
       ($a.accountName -isnot [string] -or
       $a.accountName -cnotmatch '^LAB-[A-Z0-9-]{1,100}$')) -or
       $a.type -cnotin @('Allow',
       'Deny',
       'Unknown') -or
       $a.right -cnotin @('Read',
       'Change',
       'Full',
       'Unknown')){
       throw 'Invalid ACE.'
   }
  }
 }
 $x
}
function New-SMBRow($id,$status,$severity,$code,$t,$s,$a,$p,$x,$rowType,$max,$ntfsMask,$en,$pt){
 $sid=if($a){$a.sid};$name=if($a){$a.accountName};$type=if($a){$a.type};$right=if($a){$a.right}
 $owner=if($s){$s.ownerSid};$observed=if($s){$s.path};$enc=if($s){$s.encryptData};$department=if($p){$p.department};$resolution=if($p){$p.resolution}else{'Unknown'}
 [pscustomobject][ordered]@{
     id=$id;
     module='share-permissions';
     subject="$($x.server)/$($t.name)";
     status=$status;
     severity=$severity;
     detailEn="code=$code; share=$($t.name); expectedPath=$($t.path); observedPath=$observed; ownerRegistrySid=$owner; encryption=$enc; SID=$sid; account=$name; type=$type; right=$right; maxRight=$max; dept=$department; resolution=$resolution; sameSidNtfsAllowMask=$ntfsMask";
     detailPt="codigo=$code; compartilhamento=$($t.name); caminhoEsperado=$($t.path); caminhoObservado=$observed; SIDResponsavelRegistro=$owner; criptografia=$enc; SID=$sid; conta=$name; tipo=$type; direito=$right; direitoMax=$max; dept=$department; resolucao=$resolution; mascaraNtfsMesmoSid=$ntfsMask";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     rowType=$rowType;
     server=$x.server;
     targetId=$t.id;
     shareName=$t.name;
     expectedPath=$t.path;
     observedPath=$observed;
     resourceDepartment=$t.department;
     ownerRegistrySid=$owner;
     approvedOwnerSid=$t.approvedOwnerSid;
     encryptData=$enc;
     principalSid=$sid;
     accountName=$name;
     aceType=$type;
     shareRight=$right;
     policyMaxRight=$max;
     principalDepartment=$department;
     principalResolution=$resolution;
     ntfsSameSidAllowMask=$ntfsMask;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc
 }
}
function Get-SMBFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[System.Collections.IDictionary]$NTFS)
 $scope=$false;$ntfScope=$false;$identityScope=$false;$principals=@{};$shares=@{};$folders=@{}
 if($Policy.mode -eq 'Fixture'){
  $asOf=Convert-SMBDate $Policy.fixtureAsOfUtc
  $scope=$Snapshot.inventoryComplete -and $Snapshot.server -eq $Policy.server -and (Test-SMBFresh $Snapshot.capturedUtc $asOf $Policy.maxSnapshotAgeHours)
  if($NTFS){
   $ntfScope=$NTFS.id -ceq $Snapshot.ntfsSnapshotId -and $NTFS.inventoryComplete -and (Test-SMBFresh $NTFS.capturedUtc $asOf $Policy.maxSnapshotAgeHours) -and [math]::Abs(((Convert-SMBDate $NTFS.capturedUtc)-(Convert-SMBDate $Snapshot.capturedUtc)).TotalMinutes) -le 60
   $identityScope=$ntfScope -and $NTFS.principalInventoryComplete
   foreach($p in $NTFS.principals){$principals[$p.sid]=$p}
   foreach($f in $NTFS.folders){if($folders.ContainsKey($f.path)){$folders[$f.path]=$null}else{$folders[$f.path]=$f}}
  }
 }
 foreach($s in $Snapshot.shares){$shares[$s.id]=$s}
 foreach($t in @($Policy.targets|Sort-Object id)){
  $s=if($shares.ContainsKey($t.id)){$shares[$t.id]}else{$null}
  $risk=if($t.sensitive){'High'}else{'Medium'}
  $valid=$scope -and $s -and -not $s.special -and $s.path -eq $t.path
  $acl=$valid -and $s.aclReadable
  $st='Unknown';$co='SCOPE_UNVERIFIED';$en='Reconcile share inventory and scope.';$pt='Conciliar inventário e escopo.'
  if($scope -and $s){
   if($s.special){$co='SPECIAL_SHARE_REVIEW';$st='NotApplicable';$en='Review admin/system shares separately; do not alter.';$pt='Revisar compartilhamentos de sistema separadamente; não alterar.'}
   elseif($s.path -ne $t.path){$co='PATH_MISMATCH';$st='Fail';$en='Verify target path and approved change.';$pt='Validar caminho e mudança aprovada.'}
   elseif(-not $s.aclReadable){$co='ACL_UNREADABLE'}
   elseif($s.aces.Count -eq 0){$co='EMPTY_ACL_UNVERIFIED';$en='Verify raw security descriptor; empty collection is not proof of empty DACL.';$pt='Validar descritor bruto; coleção vazia não prova DACL vazia.'}
   else{$st='Pass';$co='SHARE_SCOPE_MATCH';$en='Retain scope evidence; evaluate each control separately.';$pt='Manter evidência de escopo; avaliar controles separadamente.'}
  }
  New-SMBRow "$($t.id)-SHARE" $st $risk $co $t $s $null $null $Snapshot Share $null $null $en $pt
  $st='Unknown';$co='OWNER_UNVERIFIED';$en='Confirm accountable business owner in independent registry.';$pt='Confirmar responsável de negócio em registro independente.'
  if($valid -and $identityScope -and $Snapshot.ownerRegistryComplete){
   $o=if($s.ownerSid -and $principals.ContainsKey($s.ownerSid)){$principals[$s.ownerSid]}else{$null}
   if(-not $s.ownerSid){$st='Fail';$co='OWNER_NOT_RECORDED'}
   elseif($s.ownerSid -ne $t.approvedOwnerSid){$st='Fail';$co='OWNER_NOT_APPROVED'}
   elseif($o -and $o.resolution -eq 'VerifiedMissing'){$st='Fail';$co='OWNER_VERIFIED_MISSING'}
   elseif($o -and $o.resolution -eq 'Resolved' -and $o.kind -in @('User','Service') -and $o.enabled -eq $false){$st='Fail';$co='OWNER_DISABLED'}
   elseif($o -and $o.resolution -eq 'Resolved' -and $o.kind -in @('User','Group') -and ($o.kind -eq 'Group' -or $o.enabled -eq $true)){$st='Pass';$co='OWNER_REGISTRY_MATCH'}
  }
  New-SMBRow "$($t.id)-OWNER" $st $risk $co $t $s $null $null $Snapshot Owner $null $null $en $pt
  $st='Unknown';$co='ENCRYPTION_UNVERIFIED';$en='Verify SMB encryption baseline; assess compatibility before change.';$pt='Validar linha de base de criptografia SMB; avaliar compatibilidade antes de mudar.'
  if($valid){
   if(-not $t.requireEncryption){$st='NotApplicable';$co='ENCRYPTION_NOT_REQUIRED'}
   elseif($s.encryptData -eq $true){$st='Pass';$co='ENCRYPTION_REQUIRED_MATCH'}
   elseif($s.encryptData -eq $false){$st='Fail';$co='ENCRYPTION_REQUIRED_MISSING'}
  }
  New-SMBRow "$($t.id)-ENCRYPTION" $st $risk $co $t $s $null $null $Snapshot Encryption $null $null $en $pt
  if(-not $s){continue};$i=0
  foreach($a in $s.aces){
   $i++;$id=('{0}-ACE-{1:D4}' -f $t.id,$i)
   $p=if($a.sid -and $principals.ContainsKey($a.sid)){$principals[$a.sid]}else{$null}
   $g=@($t.grants|Where-Object sid -eq $a.sid);$max=if($g.Count -eq 1){$g[0].maxRight}else{$null}
   $st='Unknown';$co='ACE_UNVERIFIED';$en='Reconcile ACE and identity; never infer effective access.';$pt='Conciliar ACE e identidade; nunca inferir acesso efetivo.'
   if($acl -and $a.type -in @('Allow','Deny') -and $a.right -in @('Read','Change','Full')){
    if($a.type -eq 'Deny'){$st='NotApplicable';$co='DENY_REVIEW';$en='Review deny semantics separately.';$pt='Revisar negações separadamente.'}
    elseif(-not $a.sid){$co='SID_UNRESOLVED'}
    elseif(Test-SMBBroad $a.sid $Policy.domainSid){$st='Fail';$co='BROAD_ALLOW';$en='Review broad grant; confirm least privilege and business need.';$pt='Revisar concessão abrangente; confirmar menor privilégio e necessidade.'}
    elseif(-not $identityScope -or -not $p -or $p.resolution -eq 'Unknown'){$co='SID_UNRESOLVED'}
    elseif($p.resolution -eq 'VerifiedMissing'){$st='Fail';$co='ORPHAN_SID';$en='Reconfirm authoritative identity evidence and approved removal.';$pt='Reconfirmar identidade em fonte autorizada e aprovar eventual retirada.'}
    elseif($p.kind -in @('User','Service') -and $null -eq $p.enabled){$co='ACCOUNT_STATE_UNVERIFIED'}
    elseif($p.kind -in @('User','Service') -and $p.enabled -eq $false){$st='Fail';$co='DISABLED_PRINCIPAL_ALLOW';$en='Review residual grant with identity owner.';$pt='Revisar concessão residual com responsável.'}
    elseif($p.kind -eq 'User'){$st='Fail';$co='DIRECT_USER_ALLOW';$en='Evaluate group-based role provisioning.';$pt='Avaliar provisionamento por grupos de função.'}
    elseif($p.kind -eq 'Group' -and $null -eq $p.department){$co='DEPARTMENT_UNVERIFIED'}
    elseif(-not $max){$st='Fail';$co=if($p.department -and $p.department -ne $t.department){'CROSS_DEPARTMENT_ALLOW'}else{'UNAPPROVED_ALLOW'};$en='Validate business exception and approved grant.';$pt='Validar exceção de negócio e concessão aprovada.'}
    elseif(($script:mask[$a.right] -band (-bnot $script:mask[$max])) -ne 0){$st='Fail';$co='EXCESSIVE_ALLOW';$en='Review observed right against approved maximum.';$pt='Revisar direito observado versus máximo aprovado.'}
    else{$st='Pass';$co='ALLOW_WITHIN_POLICY';$en='Retain observed grant; not proof of effective access.';$pt='Manter concessão observada; não prova acesso efetivo.'}
   }
   New-SMBRow $id $st $risk $co $t $s $a $p $Snapshot ACE $max $null $en $pt
   if($a.type -ne 'Allow'){continue}
   $st='Unknown';$co='NTFS_COMPARISON_UNVERIFIED';$mask=$null;$en='Collect complete, contemporaneous root NTFS evidence; compare same SID only.';$pt='Coletar evidência NTFS contemporânea e completa da raiz; comparar apenas mesmo SID.'
   $f=if($ntfScope -and $folders.ContainsKey($t.path)){$folders[$t.path]}else{$null}
   if($acl -and
       $a.sid -and
       $a.right -in @('Read',
       'Change',
       'Full') -and
       $f -and
       $f.aclReadable -and
       $f.daclState -eq 'Present' -and
       $f.canonical -eq $true -and
       $f.aces.Count -gt 0 -and
       -not @($f.aces|Where-Object {
       -not $_.supported -or
           $_.type -ne 'Allow' -or
           ($_.flags -band 8) -ne 0 -or
           (($_.flags -band 4) -ne 0 -and
           ($_.flags -band 3) -eq 0) -or
           $_.mask -le 0 -or
           ($_.mask -band (-bnot 2032127L)) -ne 0
   }).Count){
    $same=@($f.aces|Where-Object sid -eq $a.sid)
    if($same.Count){
     $mask=0L;foreach($entry in $same){$mask=$mask -bor $entry.mask}
     if(($script:mask[$a.right] -band (-bnot $mask)) -ne 0){$st='Fail';$co='SMB_BROADER_THAN_NTFS';$en='Review layer mismatch; a broader SMB grant does not establish effective access.';$pt='Revisar divergência de camadas; SMB mais amplo não comprova acesso efetivo.'}
     elseif($mask -eq $script:mask[$a.right]){$st='Pass';$co='SAME_SID_MASK_MATCH';$en='Observed same-SID masks align; not effective access.';$pt='Máscaras observadas do mesmo SID alinhadas; não acesso efetivo.'}
     else{$st='NotApplicable';$co='SMB_NARROWER_THAN_NTFS';$en='More restrictive SMB mask may be intentional; validate design.';$pt='Máscara SMB mais restritiva pode ser intencional; validar desenho.'}
    }else{$co='NTFS_SAME_SID_NOT_OBSERVED'}
   }
   New-SMBRow "$id-NTFS" $st $risk $co $t $s $a $p $Snapshot Comparison $max $mask $en $pt
  }
 }
}
function Test-SMBLocalHost($server){$IsWindows -and $env:COMPUTERNAME -eq $server}
function Initialize-SMBModule {Import-Module SmbShare -ErrorAction Stop}
function Read-SMBLocalShare($name){Get-SmbShare -Name $name -IncludeHidden -ErrorAction Stop}
function Read-SMBLocalAccess($share){Get-SmbShareAccess -InputObject $share -ErrorAction Stop}
function Get-SMBLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[switch]$AuthorizeLabRead)
 if($Policy.mode -ne 'AuthorizedLab' -or -not $AuthorizeLabRead -or -not(Test-SMBLocalHost $Policy.server)){throw 'Explicit authorization, Windows and matching local lab host required.'}
 Initialize-SMBModule
 $total=0;$shares=@(foreach($t in $Policy.targets){
  try{
   $found=@(Read-SMBLocalShare $t.name|Where-Object {$_.Name -eq $t.name -and $_.ScopeName -eq '*'})
   if($found.Count -ne 1){continue}
   $s=$found[0];$aces=@();$read=$false
   if(-not $s.Special -and $s.Path -eq $t.path){
    try{
     $entries=@(Read-SMBLocalAccess $s)
     if($entries.Count -gt 2000 -or ($total+$entries.Count) -gt 20000){throw 'ACE cap.'}
     $total+=$entries.Count;$aces=@(foreach($a in $entries){
      @{sid=$null;accountName=[string]$a.AccountName;type=$(if([string]$a.AccessControlType -in @('Allow','Deny')){[string]$a.AccessControlType}else{'Unknown'});right=$(if([string]$a.AccessRight -in @('Read','Change','Full')){[string]$a.AccessRight}else{'Unknown'})}
     });$read=$true
    }catch{$aces=@()}
   }
   @{id=$t.id;name=$t.name;path=[string]$s.Path;aclReadable=$read;special=[bool]$s.Special;encryptData=$s.EncryptData;ownerSid=$null;aces=$aces}
  }catch{continue}
 })
 @{id='LAB-SMB-LOCAL';server=$Policy.server;capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;ownerRegistryComplete=$false;ntfsSnapshotId=$null;shares=$shares}
}
Export-ModuleMember -Function Read-SMBPolicy,Read-SMBFixture,Get-SMBFinding,Get-SMBLabSnapshot
