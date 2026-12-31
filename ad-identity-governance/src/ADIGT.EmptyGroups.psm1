Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-EGKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-EGGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-EGSid($v){$v -is [string] -and $v -cmatch '^S-1-5-(?:21-\d{1,10}-\d{1,10}-\d{1,10}-\d{1,10}|32-\d{1,10})$'}
function Test-EGText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-EGDate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Assert-EGArray($v,$max){if($v -isnot [array] -or $v.Count -gt $max){throw 'Invalid array or size.'}}
function Test-EGInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-EGGroupSid($sid,$domainSid){(Test-EGSid $sid) -and ($sid.StartsWith("$domainSid-") -or $sid.StartsWith('S-1-5-32-')) -and (Test-EGInt ([long]($sid.Split('-')[-1])) 1 4294967295)}
function Read-EGPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-EGKeys $p @('schemaVersion','mode','domain','domainSid','fixtureAsOfUtc','minimumAgeDays','minimumUnchangedDays','maxSnapshotAgeHours','protectedSids')
 if(-not(Test-EGInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.domainSid -isnot [string] -or
     $p.domainSid -notmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}$'){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){if($p.domainSid -cne 'S-1-5-21-100-200-300'){throw 'Invalid fixture SID.'};$null=Convert-EGDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-EGInt $p.minimumAgeDays 1 3650) -or -not(Test-EGInt $p.minimumUnchangedDays 1 3650) -or -not(Test-EGInt $p.maxSnapshotAgeHours 1 720)){throw 'Invalid policy threshold.'}
 Assert-EGArray $p.protectedSids 1000;$seen=@{}
 foreach($sid in $p.protectedSids){if(-not(Test-EGGroupSid $sid $p.domainSid) -or $seen.ContainsKey($sid)){throw 'Invalid or duplicate protected SID.'};$seen[$sid]=1}
 $p
}
function Read-EGFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-EGKeys $x @('id','capturedUtc','inventoryComplete','groups')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool]){throw 'Invalid snapshot.'};$null=Convert-EGDate $x.capturedUtc
 Assert-EGArray $x.groups 20000;$ids=@{};$sids=@{}
 foreach($g in $x.groups){
  Assert-EGKeys $g @('guid','sid','name','category','scope','createdUtc','changedUtc','adminCount','protectedFromAccidentalDeletion','criticalSystemObject','directCount','primaryCount','parentCount','membersComplete','dependenciesComplete','references')
  if(-not(Test-EGGuid $g.guid) -or
      $ids.ContainsKey($g.guid) -or
      -not(Test-EGGroupSid $g.sid $Policy.domainSid) -or
      $sids.ContainsKey($g.sid) -or
      $g.name -isnot [string] -or
      $g.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or
      $g.category -cnotin @('Security',
      'Distribution') -or
      $g.scope -cnotin @('Global',
      'Universal',
      'DomainLocal') -or
      $g.membersComplete -isnot [bool] -or
      $g.dependenciesComplete -isnot [bool]){
      throw 'Invalid group.'
  }
  $ids[$g.guid]=1;$sids[$g.sid]=1
  foreach($v in @($g.adminCount,$g.directCount,$g.primaryCount,$g.parentCount)){if($null -ne $v -and -not(Test-EGInt $v 0 1000000)){throw 'Invalid count.'}}
  foreach($v in @($g.protectedFromAccidentalDeletion,$g.criticalSystemObject)){if($null -ne $v -and $v -isnot [bool]){throw 'Invalid protection flag.'}}
  foreach($v in @($g.createdUtc,$g.changedUtc)){if($null -ne $v){$null=Convert-EGDate $v}}
  Assert-EGArray $g.references 1000;$refs=@{}
  foreach($r in $g.references){
   Assert-EGKeys $r @('kind','reference')
   if($r.kind -cnotin @('ACL','GPO','Application','Mail','Business','Other') -or $r.reference -isnot [string] -or $r.reference -cnotmatch '^LAB-[A-Z0-9-]{1,120}$' -or $refs.ContainsKey("$($r.kind)|$($r.reference)")){throw 'Invalid reference.'};$refs["$($r.kind)|$($r.reference)"]=1
  }
 }
 $x
}
function New-EGFinding($id,$status,$risk,$code,$g,$x,$en,$pt,$action){
 $sid=if($g){$g.sid}else{''};$guid=if($g){$g.guid}else{''};$name=if($g){$g.name}else{'INVENTORY'}
 $direct=if($g){$g.directCount}else{$null};$primary=if($g){$g.primaryCount}else{$null};$parents=if($g){$g.parentCount}else{$null}
 $category=if($g){$g.category}else{''};$scope=if($g){$g.scope}else{''};$created=if($g){$g.createdUtc}else{''};$changed=if($g){$g.changedUtc}else{''}
 $ref=if($g){(@($g.references|ForEach-Object {"$($_.kind):$($_.reference)"})|Sort-Object) -join ';'}else{''}
 $admin=if($g){$g.adminCount}else{$null};$protect=if($g){$g.protectedFromAccidentalDeletion}else{$null};$critical=if($g){$g.criticalSystemObject}else{$null}
 $mc=if($g){$g.membersComplete}else{$false};$dc=if($g){$g.dependenciesComplete}else{$false}
 [pscustomobject][ordered]@{
     id=$id;
     module='empty-groups';
     subject="$name";
     status=$status;
     severity=$risk;
     detailEn="code=$code; SID=$sid; category=$category; scope=$scope; direct=$direct; primary=$primary; parents=$parents; memberEvidenceComplete=$mc; dependencyEvidenceComplete=$dc; created=$created; changed=$changed; adminCount=$admin; protected=$protect; critical=$critical; knownReferences=$ref; action=$action";
     detailPt="codigo=$code; SID=$sid; categoria=$category; escopo=$scope; diretos=$direct; primarios=$primary; gruposPai=$parents; membrosCompletos=$mc; dependenciasCompletas=$dc; criacao=$created; alteracao=$changed; adminCount=$admin; protegido=$protect; critico=$critical; referenciasConhecidas=$ref; acao=$action";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     groupGuid=$guid;
     groupSid=$sid;
     groupName=$name;
     category=$category;
     groupScope=$scope;
     directMemberCount=$direct;
     primaryMemberCount=$primary;
     parentGroupCount=$parents;
     createdUtc=$created;
     changedUtc=$changed;
     adminCount=$admin;
     protectedFromAccidentalDeletion=$protect;
     criticalSystemObject=$critical;
     membersComplete=$mc;
     dependenciesComplete=$dc;
     knownReferences=$ref;
     proposal=$action;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc
 }
}
function Get-EGFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-EGDate $Policy.fixtureAsOfUtc}
 $cap=Convert-EGDate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 if(-not $scope){New-EGFinding 'EG-SCOPE' Unknown Medium 'SCOPE_INCOMPLETE_OR_STALE' $null $Snapshot 'Refresh evidence; no group is cleared for retirement.' 'Atualizar evidências; nenhum grupo liberado para retirada.' 'Hold'}
 $i=0
 foreach($g in @($Snapshot.groups|Sort-Object sid)){
  $i++;$risk='Medium';$status='Unknown';$code='EVIDENCE_INCOMPLETE';$action='Hold';$en='Reconcile membership, protection and dependencies before any change.';$pt='Conciliar membros, proteção e dependências antes de qualquer mudança.'
  $protected=$g.sid -in $Policy.protectedSids -or $g.sid.StartsWith('S-1-5-32-') -or [long]($g.sid.Split('-')[-1]) -lt 1000 -or $g.adminCount -gt 0 -or $g.protectedFromAccidentalDeletion -eq $true -or $g.criticalSystemObject -eq $true
  $positive=$g.directCount -gt 0 -or $g.primaryCount -gt 0
  $knownDependency=$g.parentCount -gt 0 -or $g.references.Count -gt 0
  if($scope){
   if($positive){$status='Pass';$risk='Low';$code='NONEMPTY_OBSERVED';$action='Retain';$en='Membership observed; not an empty-group candidate.';$pt='Associação observada; não é candidato a grupo vazio.'}
   elseif($protected){$status='NotApplicable';$risk='High';$code='PROTECTED_GROUP_HOLD';$action='Protect';$en='Protected, reserved or sensitive group; preserve and consult owner.';$pt='Grupo protegido, reservado ou sensível; preservar e consultar responsável.'}
   elseif(-not $g.membersComplete -or $null -eq $g.directCount -or $null -eq $g.primaryCount){$code='MEMBERSHIP_UNVERIFIED'}
   elseif($knownDependency){$status='Fail';$risk='High';$code='EMPTY_WITH_DEPENDENCY';$action='ReviewDependency';$en='Empty group retains known references; preserve and assess impact with owner.';$pt='Grupo vazio possui referências conhecidas; preservar e avaliar impacto com responsável.'}
   elseif(-not $g.dependenciesComplete -or $null -eq $g.parentCount){$code='DEPENDENCIES_UNVERIFIED'}
   elseif($null -eq $g.adminCount -or $null -eq $g.protectedFromAccidentalDeletion -or $null -eq $g.criticalSystemObject){$code='PROTECTION_UNVERIFIED'}
   elseif($null -eq $g.createdUtc -or $null -eq $g.changedUtc){$code='AGE_UNVERIFIED'}
   else{
    $created=Convert-EGDate $g.createdUtc;$changed=Convert-EGDate $g.changedUtc
    if($created -gt $changed -or $changed -gt $cap){$code='AGE_UNVERIFIED'}
    elseif(($cap-$created).TotalDays -lt $Policy.minimumAgeDays -or
        ($cap-$changed).TotalDays -lt $Policy.minimumUnchangedDays){
        $status='NotApplicable';
        $risk='Low';
        $code='RECENT_GROUP_HOLD';
        $action='Wait';
        $en='Recently created or changed; review again after policy window.';
        $pt='Criado ou alterado recentemente; revisar após prazo de política.'
    }
    else{
        $status='Fail';
        $risk='Medium';
        $code='EMPTY_REVIEW_CANDIDATE';
        $action='ReviewOnly';
        $en='Candidate for owner review only; independently verify ACLs, GPOs, applications, mail, dependencies and recovery before approved retirement.';
        $pt='Candidato somente à revisão; validar ACLs, GPOs, aplicações, e-mail, dependências e recuperação antes de retirada aprovada.'
    }
   }
  }
  New-EGFinding ('EG-{0:D5}' -f $i) $status $risk $code $g $Snapshot $en $pt $action
 }
 if($i -eq 0 -and $scope){New-EGFinding 'EG-SCOPE' NotApplicable Low 'NO_GROUPS_OBSERVED' $null $Snapshot 'Confirm intended group scope.' 'Confirmar escopo de grupos esperado.' 'Hold'}
}
function Initialize-EGAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-EGDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-EGGroups($Base,$Server){Get-ADGroup -Filter * -SearchBase $Base -SearchScope Subtree -Server $Server -Properties member,memberOf,whenCreated,whenChanged,adminCount,ProtectedFromAccidentalDeletion,isCriticalSystemObject -ResultPageSize 500 -ResultSetSize 2001 -ErrorAction Stop}
function Read-EGPrimary($DomainDN,$Server,$Rid){Get-ADObject -LDAPFilter "(primaryGroupID=$Rid)" -SearchBase $DomainDN -SearchScope Subtree -Server $Server -ResultSetSize 1 -ErrorAction Stop}
function Get-EGValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-EGDateProperty($o,$n){$v=Get-EGValue $o $n;if($v -is [DateTime] -or $v -is [DateTimeOffset]){$v.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")}}
function Get-EGLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead,[switch]$AuthorizeDomainPrimaryRead)
 if(-not $AuthorizeLabRead -or -not $AuthorizeDomainPrimaryRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab and domain primary lookup required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
 Initialize-EGAD
 $d=Read-EGDomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix -or [string]$d.DomainSID -ne $Policy.domainSid){throw 'Returned domain differs.'}
 $objects=@(Read-EGGroups $SearchBase $Server);if($objects.Count -gt 2000){throw 'Group inventory limit exceeded.'}
 $seen=@{};$sids=@{};$groups=@(foreach($o in $objects){
  $guid=([string](Get-EGValue $o 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-EGValue $o 'SID');$dn=[string](Get-EGValue $o 'DistinguishedName')
  if(-not(Test-EGGuid $guid) -or $seen.ContainsKey($guid) -or -not(Test-EGGroupSid $sid $Policy.domainSid) -or $sids.ContainsKey($sid) -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid scoped group.'};$seen[$guid]=1;$sids[$sid]=1
  $rid=[long]($sid.Split('-')[-1]);$name=[string](Get-EGValue $o 'Name')
  $category=[string](Get-EGValue $o 'GroupCategory');$gs=[string](Get-EGValue $o 'GroupScope')
  if(-not(Test-EGText $name 256) -or $category -notin @('Security','Distribution') -or $gs -notin @('Global','Universal','DomainLocal')){throw 'Invalid group attributes.'}
  $primary=if($sid.StartsWith("$($Policy.domainSid)-")){@(Read-EGPrimary $suffix $Server $rid).Count}else{$null}
  $member=@(Get-EGValue $o 'member'|Where-Object {$null -ne $_}).Count
  $parents=@(Get-EGValue $o 'memberOf'|Where-Object {$null -ne $_}).Count
  $admin=Get-EGValue $o 'adminCount';if(-not(Test-EGInt $admin 0 1000000)){$admin=$null}
  $protected=Get-EGValue $o 'ProtectedFromAccidentalDeletion';if($protected -isnot [bool]){$protected=$null}
  $critical=Get-EGValue $o 'isCriticalSystemObject';if($critical -isnot [bool]){$critical=$null}
  @{
      guid=$guid;
      sid=$sid;
      name=$name;
      category=$category;
      scope=$gs;
      createdUtc=(Get-EGDateProperty $o 'whenCreated');
      changedUtc=(Get-EGDateProperty $o 'whenChanged');
      adminCount=$admin;
      protectedFromAccidentalDeletion=$protected;
      criticalSystemObject=$critical;
      directCount=$member;
      primaryCount=$primary;
      parentCount=$parents;
      membersComplete=$false;
      dependenciesComplete=$false;
      references=@()
  }
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;groups=$groups}
}
Export-ModuleMember -Function Read-EGPolicy,Read-EGFixture,Get-EGFinding,Get-EGLabSnapshot
