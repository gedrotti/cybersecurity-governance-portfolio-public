Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:fullMask=2032127L
$script:departments=@('Finance','HR','IT','Shared','Operations')
function Assert-NTFKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-NTFInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-NTFSid($v){
    if($v -isnot [string] -or
        $v -cnotmatch '^S-1-(?:0|[1-9][0-9]{0,14})(?:-(?:0|[1-9][0-9]{0,9})){1,15}$'){
        return $false
    };
    $parts=$v.Split('-');
    if([long]$parts[2] -gt 281474976710655){
        return $false
    };
    foreach($n in $parts[3..($parts.Count-1)]){
        if([long]$n -gt 4294967295){
            return $false
        }
    };
    $true
}
function Test-NTFFixtureSid($v){(Test-NTFSid $v) -and ($v -match '^S-1-5-21-100-200-300-[0-9]{1,10}$' -or $v -in @('S-1-1-0','S-1-5-7','S-1-5-11','S-1-5-18','S-1-5-19','S-1-5-20','S-1-5-32-544','S-1-5-32-545','S-1-5-32-546'))}
function Convert-NTFDate($v){
    if($v -isnot [string] -or
        $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){
        throw 'UTC ISO timestamp required.'
    };
    [DateTimeOffset]::ParseExact($v,
        "yyyy-MM-dd'T'HH:mm:ss'Z'",
        [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-NTFPath($v){
    if($v -isnot [string] -or
        $v.Length -gt 240 -or
        $v -notmatch '^[A-Za-z]:\\[A-Za-z0-9 _-]+(?:\\[A-Za-z0-9 _-]+)*$'){
        return $false
    };
    foreach($part in $v.Substring(3).Split('\')){
        if($part.Trim() -ne $part -or
            $part -match '^(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$'){
            return $false
        }
    };
    $true
}
function Test-NTFBroad($sid,$domainSid){$sid -in @('S-1-1-0','S-1-5-11','S-1-5-7','S-1-5-32-545','S-1-5-32-546',"$domainSid-513","$domainSid-514","$domainSid-515")}
function Test-NTFMask($v){(Test-NTFInt $v 1 4294967295) -and (($v -band (-bnot $script:fullMask)) -eq 0)}
function Read-NTFPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-NTFKeys $p @('schemaVersion','mode','domain','domainSid','fixtureAsOfUtc','maxSnapshotAgeHours','targets')
 if(-not(Test-NTFInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.domainSid -isnot [string] -or
     $p.domainSid -notmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}$' -or
     -not(Test-NTFSid ($p.domainSid+'-1'))){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){if($p.domainSid -cne 'S-1-5-21-100-200-300'){throw 'Invalid fixture SID.'};$null=Convert-NTFDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-NTFInt $p.maxSnapshotAgeHours 1 720) -or $p.targets -isnot [array] -or $p.targets.Count -lt 1 -or $p.targets.Count -gt 100){throw 'Invalid policy limits.'}
 $ids=@{};$paths=@{}
 foreach($t in $p.targets){
  Assert-NTFKeys $t @('id','path','department','sensitive','inheritanceRequired','allowedOwners','grants')
  if($t.id -isnot [string] -or
      $t.id -cnotmatch '^LAB-[A-Z0-9-]{1,80}$' -or
      $ids.ContainsKey($t.id) -or
      -not(Test-NTFPath $t.path) -or
      $paths.ContainsKey($t.path) -or
      $t.department -cnotin $script:departments -or
      $t.sensitive -isnot [bool] -or
      $t.inheritanceRequired -isnot [bool]){
      throw 'Invalid or duplicate target.'
  }
  if($p.mode -eq 'Fixture' -and $t.path -cnotmatch '^X:\\LAB(?:\\LAB-[A-Z0-9-]+)+$'){throw 'Nonfixture path.'}
  $ids[$t.id]=1;$paths[$t.path]=1
  if($t.allowedOwners -isnot [array] -or $t.allowedOwners.Count -lt 1 -or $t.allowedOwners.Count -gt 100 -or $t.grants -isnot [array] -or $t.grants.Count -gt 200){throw 'Invalid ACL policy list.'}
  $seen=@{};foreach($sid in $t.allowedOwners){if(-not(Test-NTFSid $sid) -or ($p.mode -eq 'Fixture' -and -not(Test-NTFFixtureSid $sid)) -or (Test-NTFBroad $sid $p.domainSid) -or $seen.ContainsKey($sid)){throw 'Invalid owner policy SID.'};$seen[$sid]=1}
  $seen=@{
      };
  foreach($g in $t.grants){
      Assert-NTFKeys $g @('sid',
          'maxMask');
      if(-not(Test-NTFSid $g.sid) -or
          ($p.mode -eq 'Fixture' -and
          -not(Test-NTFFixtureSid $g.sid)) -or
          (Test-NTFBroad $g.sid $p.domainSid) -or
          $seen.ContainsKey($g.sid) -or
          -not(Test-NTFMask $g.maxMask)){
          throw 'Invalid grant policy.'
      };
      $seen[$g.sid]=1
  }
 }
 $p
}
function Read-NTFFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-NTFKeys $x @('id','capturedUtc','inventoryComplete','principalInventoryComplete','principals','folders')
 if($x.id -isnot [string] -or
     $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.inventoryComplete -isnot [bool] -or
     $x.principalInventoryComplete -isnot [bool] -or
     $x.principals -isnot [array] -or
     $x.principals.Count -gt 10000 -or
     $x.folders -isnot [array] -or
     $x.folders.Count -gt 100){
     throw 'Invalid snapshot.'
 };
 $null=Convert-NTFDate $x.capturedUtc
 $seen=@{}
 foreach($a in $x.principals){
  Assert-NTFKeys $a @('sid','name','resolution','kind','department','enabled')
  if(-not(Test-NTFFixtureSid $a.sid) -or $seen.ContainsKey($a.sid) -or $a.resolution -cnotin @('Resolved','VerifiedMissing','Unknown')){throw 'Invalid principal.'};$seen[$a.sid]=1
  if($a.resolution -eq 'Resolved'){
   if($a.name -isnot [string] -or
       $a.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or
       $a.kind -cnotin @('User',
       'Group',
       'Service',
       'System') -or
       ($null -ne $a.department -and
       $a.department -cnotin $script:departments) -or
       ($null -ne $a.enabled -and
       $a.enabled -isnot [bool]) -or
       ($a.kind -in @('Group',
       'System') -and
       $null -ne $a.enabled)){
       throw 'Invalid resolved principal.'
   }
  }elseif($null -ne $a.name -or $null -ne $a.kind -or $null -ne $a.department -or $null -ne $a.enabled){throw 'Contradictory principal evidence.'}
 }
 $known=@{};foreach($t in $Policy.targets){$known[$t.id]=$t};$seen=@{};$totalAces=0
 foreach($f in $x.folders){
  Assert-NTFKeys $f @('id','path','aclReadable','daclState','canonical','inheritanceProtected','ownerSid','aces')
  if($f.id -isnot [string] -or
      -not $known.ContainsKey($f.id) -or
      $seen.ContainsKey($f.id) -or
      $f.path -cne $known[$f.id].path -or
      $f.aclReadable -isnot [bool] -or
      $f.daclState -cnotin @('Null',
      'Empty',
      'Present',
      'Unknown') -or
      $f.aces -isnot [array] -or
      $f.aces.Count -gt 2000){
      throw 'Invalid folder or scope.'
  };
  $seen[$f.id]=1
  foreach($v in @($f.canonical,$f.inheritanceProtected)){if($null -ne $v -and $v -isnot [bool]){throw 'Invalid ACL flag.'}}
  if($null -ne $f.ownerSid -and -not(Test-NTFFixtureSid $f.ownerSid)){throw 'Invalid owner SID.'}
  if(($f.daclState -eq 'Present' -and $f.aces.Count -eq 0) -or ($f.daclState -ne 'Present' -and $f.aces.Count -gt 0) -or (-not $f.aclReadable -and $f.daclState -ne 'Unknown')){throw 'Contradictory DACL evidence.'}
  $totalAces+=$f.aces.Count;if($totalAces -gt 20000){throw 'Total ACE limit exceeded.'}
  foreach($a in $f.aces){
   Assert-NTFKeys $a @('sid','type','mask','flags','supported')
   if($a.type -cnotin @('Allow',
       'Deny',
       'Other') -or
       $a.supported -isnot [bool] -or
       -not(Test-NTFInt $a.flags 0 255) -or
       -not(Test-NTFInt $a.mask 0 4294967295) -or
       ($null -ne $a.sid -and
       -not(Test-NTFFixtureSid $a.sid)) -or
       ($a.supported -and
       ($null -eq $a.sid -or
       $a.type -eq 'Other' -or
       ($a.flags -band 224) -ne 0))){
       throw 'Invalid ACE.'
   }
  }
 }
 $x
}
function New-NTFFinding($id,$status,$risk,$code,$t,$f,$a,$p,$x,$index,$en,$pt,$action){
 $sid=if($a){$a.sid}else{$null};$mask=if($a){$a.mask}else{$null};$flags=if($a){$a.flags}else{$null};$type=if($a){$a.type}else{$null};$support=if($a){$a.supported}else{$null}
 $name=if($p){$p.name}else{$null};$kind=if($p){$p.kind}else{$null};$dept=if($p){$p.department}else{$null};$enabled=if($p){$p.enabled}else{$null};$resolution=if($p){$p.resolution}else{'Unknown'}
 $path=if($t){
     $t.path
 }else{
     ''
 };
 $target=if($t){
     $t.id
 }else{
     'INVENTORY'
 };
 $resourceDept=if($t){
     $t.department
 }else{
     ''
 };
 $sensitive=if($t){
     $t.sensitive
 }else{
     $null
 };
 $owner=if($f){
     $f.ownerSid
 }else{
     $null
 };
 $dacl=if($f){
     $f.daclState
 }else{
     'Unknown'
 };
 $canonical=if($f){
     $f.canonical
 }else{
     $null
 };
 $protected=if($f){
     $f.inheritanceProtected
 }else{
     $null
 };
 $readable=if($f){
     $f.aclReadable
 }else{
     $false
 }
 $owners=if($t){$t.allowedOwners -join ';'}else{''};$inheritRequired=if($t){$t.inheritanceRequired}else{$null};$grant=@(if($a -and $t){$t.grants|Where-Object sid -eq $sid});$maxMask=if($grant.Count -eq 1){$grant[0].maxMask}else{$null}
 [pscustomobject][ordered]@{
     id=$id;
     module='ntfs-audit';
     subject=$target;
     status=$status;
     severity=$risk;
     detailEn="code=$code; path=$path; resourceDept=$resourceDept; DACL=$dacl; owner=$owner; canonical=$canonical; inheritanceProtected=$protected; ACE=$index; SID=$sid; type=$type; mask=$mask; flags=$flags; principal=$name; principalDept=$dept; resolution=$resolution; policyMaxMask=$maxMask";
     detailPt="codigo=$code; caminho=$path; deptRecurso=$resourceDept; DACL=$dacl; proprietario=$owner; canonica=$canonical; herancaProtegida=$protected; ACE=$index; SID=$sid; tipo=$type; mascara=$mask; flags=$flags; principal=$name; deptPrincipal=$dept; resolucao=$resolution; mascaraMaxPolitica=$maxMask";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     rowType=$(if($a){
         'ACE'
     }else{
         'Folder'
     });
     targetId=$target;
     path=$path;
     resourceDepartment=$resourceDept;
     sensitive=$sensitive;
     aclReadable=$readable;
     daclState=$dacl;
     canonical=$canonical;
     inheritanceProtected=$protected;
     inheritanceRequired=$inheritRequired;
     ownerSid=$owner;
     allowedOwners=$owners;
     aceIndex=$index;
     principalSid=$sid;
     aceType=$type;
     accessMask=$mask;
     aceFlags=$flags;
     inherited=$(if($a){
         ($flags -band 16) -ne 0
     }else{
         $null
     });
     inheritOnly=$(if($a){
         ($flags -band 8) -ne 0
     }else{
         $null
     });
     supported=$support;
     principalName=$name;
     principalKind=$kind;
     principalDepartment=$dept;
     principalEnabled=$enabled;
     principalResolution=$resolution;
     policyMaxMask=$maxMask;
     principalInventoryComplete=$x.principalInventoryComplete;
     proposal=$action;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc
 }
}
function Get-NTFFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-NTFDate $Policy.fixtureAsOfUtc};$cap=Convert-NTFDate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 $folders=@{};foreach($f in $Snapshot.folders){$folders[$f.id]=$f};$principals=@{};foreach($p in $Snapshot.principals){$principals[$p.sid]=$p}
 foreach($t in @($Policy.targets|Sort-Object id)){
  $f=if($folders.ContainsKey($t.id)){$folders[$t.id]}else{$null};$id=$t.id;$risk=if($t.sensitive){'High'}else{'Medium'}
  $status='Unknown';$code='SCOPE_OR_ACL_UNVERIFIED';$action='Hold';$en='Reconcile scope and ACL evidence; no permission change.';$pt='Conciliar escopo e evidência ACL; sem alterar permissões.'
  if($scope -and $f -and $f.aclReadable -and $f.daclState -ne 'Unknown'){
   if($f.daclState -eq 'Null'){$status='Fail';$risk='Critical';$code='NULL_DACL';$action='EscalateReview';$en='Urgently review unrestricted DACL with owner and approved containment plan.';$pt='Revisar urgentemente DACL irrestrita com responsável e plano de contenção aprovado.'}
   elseif($f.daclState -eq 'Empty'){$status='Fail';$risk='High';$code='EMPTY_DACL';$action='ReviewAvailability';$en='Review unintended access denial and approved baseline; do not reset ACL.';$pt='Revisar possível bloqueio de acesso e linha de base aprovada; não redefinir ACL.'}
   elseif($f.canonical -eq $false){$status='Fail';$risk='High';$code='NONCANONICAL_DACL';$action='ReviewOrder';$en='Review ACE order with Windows authorization tools.';$pt='Revisar ordem das ACEs com ferramentas de autorização Windows.'}
   elseif($t.inheritanceRequired -and $f.inheritanceProtected -eq $true){$status='Fail';$code='INHERITANCE_BLOCKED';$action='ReviewInheritance';$en='Validate approved inheritance exception and impact before change.';$pt='Validar exceção de herança aprovada e impacto antes de alteração.'}
   elseif($null -eq $f.ownerSid -or $null -eq $f.canonical -or $null -eq $f.inheritanceProtected){$code='ACL_METADATA_UNVERIFIED'}
   elseif($f.ownerSid -notin $t.allowedOwners){$status='Fail';$risk='High';$code='OWNER_NOT_APPROVED';$action='ReviewOwner';$en='Validate ownership and approved policy; never take ownership automatically.';$pt='Validar proprietário e política aprovada; nunca assumir propriedade automaticamente.'}
   elseif(-not $Snapshot.principalInventoryComplete -or -not $principals.ContainsKey($f.ownerSid) -or $principals[$f.ownerSid].resolution -ne 'Resolved'){$code='OWNER_RESOLUTION_UNVERIFIED'}
   elseif($principals[$f.ownerSid].kind -in @('User','Service') -and $null -eq $principals[$f.ownerSid].enabled){$code='OWNER_STATE_UNVERIFIED'}
   elseif($principals[$f.ownerSid].kind -in @('User',
       'Service') -and
       $principals[$f.ownerSid].enabled -eq $false){
       $status='Fail';
       $risk='High';
       $code='OWNER_DISABLED';
       $action='ReviewOwner';
       $en='Validate disabled owner with governance and approved reassignment.';
       $pt='Validar proprietário desativado com governança e reatribuição aprovada.'
   }
   else{$status='Pass';$risk='Low';$code='FOLDER_BASELINE_MATCH';$action='Retain';$en='Observed folder-level baseline matches policy; review ACE findings separately.';$pt='Linha de base observada da pasta corresponde à política; revisar ACEs separadamente.'}
  }
  New-NTFFinding "$id-FOLDER" $status $risk $code $t $f $null $null $Snapshot $null $en $pt $action
  if(-not $f){continue};$i=0
  foreach($a in $f.aces){
   $i++;$p=if($a.sid -and $principals.ContainsKey($a.sid)){$principals[$a.sid]}else{$null};$risk=if($t.sensitive){'High'}else{'Medium'}
   $status='Unknown';$code='ACE_UNVERIFIED';$action='Hold';$en='Reconcile ACE and identity evidence; do not infer effective access.';$pt='Conciliar ACE e identidade; não inferir acesso efetivo.'
   if($scope -and $f.aclReadable -and $f.daclState -eq 'Present'){
    if(-not $a.supported -or -not(Test-NTFMask $a.mask) -or ($a.flags -band 8) -ne 0 -or (($a.flags -band 4) -ne 0 -and ($a.flags -band 3) -eq 0)){$code='ACE_SEMANTICS_UNVERIFIED'}
    elseif($a.type -eq 'Deny'){$status='NotApplicable';$code='DENY_REVIEW';$action='ReviewDeny';$en='Review deny ACE and ordering separately; no effective-access conclusion.';$pt='Revisar ACE de negação e sua ordem separadamente; sem conclusão de acesso efetivo.'}
    elseif(Test-NTFBroad $a.sid $Policy.domainSid){
        $status='Fail';
        $risk='High';
        $code='BROAD_ALLOW';
        $action='ReviewBroadGrant';
        $en='Review broad principal against least privilege; validate business need and entitlement.';
        $pt='Revisar identidade abrangente conforme menor privilégio; validar necessidade e autorização.'
    }
    elseif(-not $Snapshot.principalInventoryComplete -or -not $p -or $p.resolution -eq 'Unknown'){$code='SID_UNRESOLVED'}
    elseif($p.resolution -eq 'VerifiedMissing'){
        $status='Fail';
        $risk='High';
        $code='ORPHAN_SID';
        $action='ReviewStaleSid';
        $en='Reconfirm SID across authoritative domains, local accounts and SIDHistory; approve any removal.';
        $pt='Reconfirmar SID nos domínios autorizados, contas locais e SIDHistory; aprovar eventual retirada.'
    }
    elseif($p.kind -in @('User','Service') -and $null -eq $p.enabled){$code='ACCOUNT_STATE_UNVERIFIED'}
    elseif($p.kind -in @('User',
        'Service') -and
        $p.enabled -eq $false){
        $status='Fail';
        $risk='High';
        $code='DISABLED_PRINCIPAL_ALLOW';
        $action='ReviewResidualAccess';
        $en='Validate residual grant with identity owner and approved review.';
        $pt='Validar concessão residual com responsável pela identidade e revisão aprovada.'
    }
    else{
     $g=@($t.grants|Where-Object sid -eq $a.sid)
     if($p.kind -ne 'System' -and $null -eq $p.department -and $g.Count -eq 0){$code='DEPARTMENT_UNVERIFIED'}
     elseif($g.Count -eq 0 -and
         $p.kind -ne 'System' -and
         $p.department -ne $t.department){
         $status='Fail';
         $risk='High';
         $code='CROSS_DEPARTMENT_ALLOW';
         $action='ReviewBusinessAccess';
         $en='Validate cross-department business approval and approved role group.';
         $pt='Validar aprovação de acesso entre departamentos e grupo de função autorizado.'
     }
     elseif($p.kind -eq 'User'){$status='Fail';$code='DIRECT_USER_ALLOW';$action='ReviewRoleGroup';$en='Review direct user assignment and approved role-based group model.';$pt='Revisar atribuição direta ao usuário e modelo de grupo por função aprovado.'}
     elseif($g.Count -eq 0){$status='Fail';$code='UNAPPROVED_ALLOW';$action='ReviewGrant';$en='Validate owner approval and policy grant.';$pt='Validar aprovação do responsável e concessão prevista na política.'}
     elseif(($a.mask -band (-bnot [long]$g[0].maxMask)) -ne 0){
         $status='Fail';
         if(($a.mask -band 786432) -ne 0){
             $risk='High'
         };
         $code='EXCESSIVE_ALLOW';
         $action='ReviewLeastPrivilege';
         $en='Review rights exceeding approved mask and validate required access.';
         $pt='Revisar direitos superiores à máscara aprovada e validar acesso necessário.'
     }
     else{$status='Pass';$risk='Low';$code='ALLOW_WITHIN_POLICY';$action='Retain';$en='Observed individual allow ACE lies within approved mask; not effective-access proof.';$pt='ACE de permissão individual observada dentro da máscara aprovada; não comprova acesso efetivo.'}
    }
   }
   New-NTFFinding ("$id-ACE-{0:D4}" -f $i) $status $risk $code $t $f $a $p $Snapshot $i $en $pt $action
  }
 }
}
function Initialize-NTFWindows {if(-not $IsWindows){throw 'Windows NTFS required.'}}
function Read-NTFDrive($Root){$d=[System.IO.DriveInfo]::new($Root);if($d.DriveType -ne [System.IO.DriveType]::Fixed -or $d.DriveFormat -ne 'NTFS'){throw 'Only fixed local NTFS drive allowed.'}}
function Read-NTFItem($Path){Get-Item -LiteralPath $Path -Force -ErrorAction Stop}
function Assert-NTFLocalFolder($Path){
 if(-not(Test-NTFPath $Path)){throw 'Only explicit simple local folder paths allowed.'}
 $root=$Path.Substring(0,3);Read-NTFDrive $root;$prefix=$root
 foreach($part in $Path.Substring(3).Split('\')){
  $prefix=$prefix.TrimEnd('\')+'\'+$part;$item=Read-NTFItem $prefix
  if(-not $item.PSIsContainer -or $item.FullName -ine $prefix -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw 'Non-directory, redirected or reparse path rejected.'}
 }
}
function Read-NTFDescriptor($Path){
 $acl=Get-Acl -LiteralPath $Path -ErrorAction Stop
 $raw=[System.Security.AccessControl.RawSecurityDescriptor]::new($acl.GetSecurityDescriptorBinaryForm(),0)
 $dacl=$raw.DiscretionaryAcl;$state=if($null -eq $dacl){'Null'}elseif($dacl.Count -eq 0){'Empty'}else{'Present'}
 $aces=@(if($null -ne $dacl){foreach($a in $dacl){
  $known=$a -is [System.Security.AccessControl.KnownAce];$sid=if($known){$a.SecurityIdentifier.Value}else{$null};$mask=if($known){([long]$a.AccessMask -band 4294967295L)}else{0L}
  $type=if($a.AceType -eq [System.Security.AccessControl.AceType]::AccessAllowed){'Allow'}elseif($a.AceType -eq [System.Security.AccessControl.AceType]::AccessDenied){'Deny'}else{'Other'}
  @{sid=$sid;mask=$mask;flags=[int]$a.AceFlags;type=$type;supported=($known -and $type -ne 'Other')}
 }})
 @{daclState=$state;canonical=[bool]$acl.AreAccessRulesCanonical;inheritanceProtected=[bool]$acl.AreAccessRulesProtected;ownerSid=$(if($raw.Owner){$raw.Owner.Value}else{$null});aces=$aces}
}
function Get-NTFLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 # Policy is validated again at the path boundary; no discovery, UNC, recursion or AD lookup.
 Initialize-NTFWindows
 $totalAces=0;$folders=@(foreach($t in $Policy.targets){
  Assert-NTFLocalFolder $t.path
  try{
   $a=Read-NTFDescriptor $t.path
   if($a.aces.Count -gt 2000){throw 'ACE limit exceeded.'};$totalAces+=$a.aces.Count
   @{id=$t.id;path=$t.path;aclReadable=$true;daclState=$a.daclState;canonical=$a.canonical;inheritanceProtected=$a.inheritanceProtected;ownerSid=$a.ownerSid;aces=@($a.aces)}
  }catch{
   @{id=$t.id;path=$t.path;aclReadable=$false;daclState='Unknown';canonical=$null;inheritanceProtected=$null;ownerSid=$null;aces=@()}
  }
  if($totalAces -gt 20000){throw 'Total ACE limit exceeded.'}
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;principalInventoryComplete=$false;principals=@();folders=$folders}
}
Export-ModuleMember -Function Read-NTFPolicy,Read-NTFFixture,Get-NTFFinding,Get-NTFLabSnapshot
