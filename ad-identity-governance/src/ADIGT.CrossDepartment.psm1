Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-CDKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-CDGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-CDSid($v){$v -is [string] -and $v -cmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}-\d{1,10}$'}
function Test-CDText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-CDDate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Assert-CDArray($v,$max){if($v -isnot [array] -or $v.Count -gt $max){throw 'Invalid array or size.'}}
function Read-CDPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-CDKeys $p @('schemaVersion','mode','domain','fixtureAsOfUtc','maxSnapshotAgeHours','registryComplete','departments','principals','groups','exceptions')
 if($p.schemaVersion -isnot [long] -and $p.schemaVersion -isnot [int]){throw 'Invalid version.'}
 if($p.schemaVersion -ne 1 -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.registryComplete -isnot [bool]){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){$null=Convert-CDDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(($p.maxSnapshotAgeHours -isnot [long] -and $p.maxSnapshotAgeHours -isnot [int]) -or $p.maxSnapshotAgeHours -lt 1 -or $p.maxSnapshotAgeHours -gt 720){throw 'Invalid freshness threshold.'}
 Assert-CDArray $p.departments 100;Assert-CDArray $p.principals 20000;Assert-CDArray $p.groups 500;Assert-CDArray $p.exceptions 50000
 if($p.departments.Count -eq 0 -or $p.groups.Count -eq 0){throw 'Empty policy catalog.'}
 $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 $dept=@{};$ous=@{};$attrs=@{}
 foreach($d in $p.departments){
  Assert-CDKeys $d @('id','adDepartment','ou')
  if($d.id -isnot [string] -or
      $d.id -cnotmatch '^[A-Z][A-Z0-9_]{0,29}$' -or
      $dept.ContainsKey($d.id) -or
      -not(Test-CDText $d.adDepartment 80) -or
      $attrs.ContainsKey($d.adDepartment) -or
      -not(Test-CDText $d.ou 300) -or
      $ous.ContainsKey($d.ou) -or
      -not $d.ou.EndsWith(','+$suffix,
      [StringComparison]::OrdinalIgnoreCase) -or
      $d.ou.Substring(0,
      $d.ou.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){
      throw 'Invalid or ambiguous department mapping.'
  }
  $dept[$d.id]=$d;$ous[$d.ou]=1;$attrs[$d.adDepartment]=1
 }
 $people=@{}
 foreach($r in $p.principals){
  Assert-CDKeys $r @('guid','department')
  if(-not(Test-CDGuid $r.guid) -or $people.ContainsKey($r.guid) -or $r.department -isnot [string] -or -not $dept.ContainsKey($r.department)){throw 'Invalid independent registry.'}
  $people[$r.guid]=$r
 }
 $groups=@{}
 foreach($g in $p.groups){
  Assert-CDKeys $g @('sid','label','ownerDepartment','allowedDepartments','risk','ownerGuid')
  if(-not(Test-CDSid $g.sid) -or
      $groups.ContainsKey($g.sid) -or
      -not(Test-CDText $g.label 80) -or
      ($p.mode -eq 'Fixture' -and
      $g.label -cnotmatch '^LAB-[A-Z0-9-]+$') -or
      $g.ownerDepartment -isnot [string] -or
      -not $dept.ContainsKey($g.ownerDepartment) -or
      $g.risk -cnotin @('Critical',
      'High',
      'Medium',
      'Low') -or
      -not(Test-CDGuid $g.ownerGuid) -or
      -not $people.ContainsKey($g.ownerGuid) -or
      $people[$g.ownerGuid].department -ne $g.ownerDepartment){
      throw 'Invalid resource catalog.'
  }
  Assert-CDArray $g.allowedDepartments 100;$seen=@{}
  foreach($a in $g.allowedDepartments){if($a -isnot [string] -or -not $dept.ContainsKey($a) -or $seen.ContainsKey($a)){throw 'Invalid allowed department.'};$seen[$a]=1}
  $groups[$g.sid]=$g
 }
 $pairs=@{};$ids=@{}
 foreach($e in $p.exceptions){
  Assert-CDKeys $e @('id','accountGuid','groupSid','department','approverGuid','approvedUtc','expiresUtc','reference')
  if(-not(Test-CDText $e.id 80) -or
      $ids.ContainsKey($e.id) -or
      -not(Test-CDGuid $e.accountGuid) -or
      -not(Test-CDSid $e.groupSid) -or
      -not $groups.ContainsKey($e.groupSid) -or
      $e.department -isnot [string] -or
      -not $dept.ContainsKey($e.department) -or
      -not(Test-CDGuid $e.approverGuid) -or
      -not(Test-CDText $e.reference 120) -or
      ($p.mode -eq 'Fixture' -and
      ($e.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
      $e.reference -cnotmatch '^LAB-[A-Z0-9-]+$')) -or
      (Convert-CDDate $e.approvedUtc) -ge (Convert-CDDate $e.expiresUtc)){
      throw 'Invalid exception record.'
  }
  $pair="$($e.accountGuid)|$($e.groupSid)"
  if($pairs.ContainsKey($pair)){throw 'Ambiguous exception; one record per account/group.'};$pairs[$pair]=1;$ids[$e.id]=1
 }
 $p
}
function Read-CDFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-CDKeys $x @('id','capturedUtc','inventoryComplete','accounts')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool]){throw 'Invalid snapshot.'};$null=Convert-CDDate $x.capturedUtc
 Assert-CDArray $x.accounts 20000;$seen=@{}
 foreach($a in $x.accounts){
  Assert-CDKeys $a @('guid','enabled','adDepartment','ou','memberships','complete')
  if(-not(Test-CDGuid $a.guid) -or
      $seen.ContainsKey($a.guid) -or
      ($null -ne $a.enabled -and
      $a.enabled -isnot [bool]) -or
      ($null -ne $a.adDepartment -and
      -not(Test-CDText $a.adDepartment 80)) -or
      ($null -ne $a.ou -and
      -not(Test-CDText $a.ou 300)) -or
      $a.complete -isnot [bool]){
      throw 'Invalid account.'
  }
  Assert-CDArray $a.memberships 500;$seen[$a.guid]=1;$ms=@{};$primary=0
  foreach($m in $a.memberships){
   Assert-CDKeys $m @('sid','source')
   if(-not(Test-CDSid $m.sid) -or $m.source -cnotin @('Direct','Primary') -or $ms.ContainsKey($m.sid)){throw 'Invalid or duplicate group membership.'};$ms[$m.sid]=1
   if($m.source -eq 'Primary'){$primary++}
  }
  if($primary -gt 1){throw 'Multiple primary groups.'}
 }
 $x
}
function New-CDFinding($id,$status,$risk,$code,$a,$g,$m,$dept,$e,$x,$en,$pt){
 $guid=if($null -ne $a){$a.guid}else{''};$sid=if($null -ne $m){$m.sid}else{''};$source=if($null -ne $m){$m.source}else{''}
 $label=if($null -ne $g){$g.label}else{''};$owner=if($null -ne $g){$g.ownerDepartment}else{''}
 $ref=if($null -ne $e){$e.reference}else{''};$eid=if($null -ne $e){$e.id}else{''};$expires=if($null -ne $e){$e.expiresUtc}else{''}
 $ad=if($null -ne $a){$a.adDepartment}else{''};$ou=if($null -ne $a){$a.ou}else{''}
 $detail="code=$code; registry=$dept; department=$ad; OU=$ou; resource=$label; owner=$owner; membership=$source; SID=$sid; exception=$eid; reference=$ref; expires=$expires; snapshot=$($x.id); captured=$($x.capturedUtc)"
 [pscustomobject][ordered]@{
     id=$id;
     module='cross-department';
     subject=if($guid){
         "$guid | $sid"
     }else{
         'INVENTORY'
     };
     status=$status;
     severity=$risk;
     detailEn=$detail;
     detailPt="codigo=$code; cadastro=$dept; departamento=$ad; OU=$ou; recurso=$label; responsavel=$owner; associacao=$source; SID=$sid; excecao=$eid; referencia=$ref; vencimento=$expires; inventario=$($x.id); coleta=$($x.capturedUtc)";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     accountGuid=$guid;
     groupSid=$sid;
     membershipSource=$source;
     registryDepartment=$dept;
     adDepartment=$ad;
     ou=$ou;
     resource=$label;
     ownerDepartment=$owner;
     exceptionId=$eid;
     exceptionReference=$ref;
     exceptionExpiryUtc=$expires;
     snapshotId=$x.id
 }
}
function Get-CDFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow,[ValidateRange(1,50000)][int]$MaxItems=50000)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-CDDate $Policy.fixtureAsOfUtc}
 $cap=Convert-CDDate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $Policy.registryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 $dept=@{};$reg=@{};$groups=@{};$exc=@{}
 foreach($d in $Policy.departments){$dept[$d.id]=$d};foreach($r in $Policy.principals){$reg[$r.guid]=$r.department};foreach($g in $Policy.groups){$groups[$g.sid]=$g};foreach($e in $Policy.exceptions){$exc["$($e.accountGuid)|$($e.groupSid)"]=$e}
 $count=0
 if(-not $scope){New-CDFinding 'CD-SCOPE' Unknown Medium 'SCOPE_INCOMPLETE_OR_STALE' $null $null $null '' $null $Snapshot 'Validate inventory, freshness and registry; no coverage assurance.' 'Validar inventário, prazo e cadastro; cobertura não comprovada.'}
 foreach($a in @($Snapshot.accounts|Sort-Object guid)){
  $d=$reg[$a.guid];$mapping=if($d){$dept[$d]}else{$null}
  $identity=$null -ne $mapping -and $a.adDepartment -eq $mapping.adDepartment -and $a.ou -eq $mapping.ou
  if($a.memberships.Count -eq 0 -and (-not $a.complete -or -not $identity -or $null -eq $a.enabled)){
   if(++$count -gt $MaxItems){throw 'Item limit exceeded.'}
   New-CDFinding ('CD-{0:D5}' -f $count) Unknown Medium 'ACCOUNT_EVIDENCE_INCOMPLETE' $a $null $null $d $null $Snapshot 'Reconcile identity and membership inventory.' 'Conciliar identidade e inventário de associações.'
  }
  foreach($m in @($a.memberships|Sort-Object sid)){
   if(++$count -gt $MaxItems){throw 'Item limit exceeded.'}
   $g=$groups[$m.sid];$e=$exc["$($a.guid)|$($m.sid)"];$risk=if($null -ne $g){$g.risk}else{'Medium'}
   $status='Unknown';$code='EVIDENCE_INCOMPLETE';$en='Refresh evidence and reconcile with the resource owner.';$pt='Atualizar evidências e conciliar com o responsável pelo recurso.'
   if($null -eq $g){$code='GROUP_NOT_CATALOGED';$en='Classify resource and approved departments; no access conclusion.';$pt='Classificar recurso e departamentos autorizados; sem conclusão de acesso.'}
   elseif(-not $scope -or -not $a.complete){$code='EVIDENCE_INCOMPLETE'}
   elseif(-not $identity){$code='DEPARTMENT_UNVERIFIED';$en='Reconcile HR registry, AD department and OU; do not revoke based on OU alone.';$pt='Conciliar cadastro, atributo department e OU; não revogar somente pela OU.'}
   elseif($null -eq $a.enabled){$code='ACCOUNT_STATE_UNKNOWN'}
   elseif(-not $a.enabled){$status='Fail';$code='DISABLED_ACCOUNT_MEMBERSHIP';$en='Review residual membership, retention and dependencies; propose controlled removal.';$pt='Revisar associação residual, retenção e dependências; propor remoção controlada.'}
   elseif($d -in $g.allowedDepartments){$status='Pass';$code='DEPARTMENT_ALLOWED';$en='Retain subject to periodic review and least privilege.';$pt='Manter sujeito à revisão periódica e menor privilégio.'}
   else{
    $status='Fail';$code='DEPARTMENT_NOT_ALLOWED';$en='Confirm business need and actual access with owner; propose approved removal or formal exception.';$pt='Confirmar necessidade e acesso real com responsável; propor remoção aprovada ou exceção formal.'
    if($null -ne $e){
     if($e.department -ne $d -or $e.approverGuid -ne $g.ownerGuid -or $e.approverGuid -eq $a.guid){$code='EXCEPTION_INVALID_BINDING'}
     elseif((Convert-CDDate $e.approvedUtc) -gt $cap -or (Convert-CDDate $e.approvedUtc) -gt $AsOf){$code='EXCEPTION_NOT_YET_APPROVED'}
     elseif((Convert-CDDate $e.expiresUtc) -le $AsOf){$code='EXCEPTION_EXPIRED'}
     else{$status='Pass';$code='AUTHORIZED_EXCEPTION';$en='Validate approval reference independently and review before expiration.';$pt='Validar referência da aprovação de forma independente e revisar antes do vencimento.'}
    }
   }
   New-CDFinding ('CD-{0:D5}' -f $count) $status $risk $code $a $g $m $d $e $Snapshot $en $pt
  }
 }
 if($count -eq 0 -and $scope){New-CDFinding 'CD-SCOPE' NotApplicable Low 'NO_OBSERVED_MEMBERSHIPS' $null $null $null '' $null $Snapshot 'Confirm intended inventory; no effective access tested.' 'Confirmar inventário esperado; acesso efetivo não testado.'}
}
function Initialize-CDAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-CDDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-CDGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -ErrorAction Stop}
function Read-CDUsers($Base,$Server){Get-ADUser -Filter * -SearchBase $Base -SearchScope Subtree -Server $Server -Properties department,memberOf,primaryGroupID -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-CDValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-CDLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
 Initialize-CDAD
 $domain=Read-CDDomain $Policy.domain $Server
 if($domain.DNSRoot -ne $Policy.domain -or $domain.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $ds=[string]$domain.DomainSID;if($ds -notmatch '^S-1-5-21-\d+-\d+-\d+$'){throw 'Invalid domain SID.'}
 $dns=@{};$sids=@{}
 foreach($g in $Policy.groups){
  if(-not $g.sid.StartsWith("$ds-")){throw 'Catalog group outside domain.'}
  $o=Read-CDGroup $g.sid $Server;$dn=[string](Get-CDValue $o 'DistinguishedName')
  if([string](Get-CDValue $o 'SID') -ne $g.sid -or [string](Get-CDValue $o 'GroupCategory') -ne 'Security' -or -not $dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $dns.ContainsKey($dn)){throw 'Unexpected catalog group.'}
  $dns[$dn]=$g.sid;$sids[$g.sid]=1
 }
 $users=@(Read-CDUsers $SearchBase $Server);if($users.Count -gt 20000){throw 'Inventory limit exceeded.'}
 $seen=@{};$accounts=@(foreach($u in $users){
  $guid=([string](Get-CDValue $u 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-CDValue $u 'SID');$dn=[string](Get-CDValue $u 'DistinguishedName')
  if(-not(Test-CDGuid $guid) -or $seen.ContainsKey($guid) -or -not(Test-CDSid $sid) -or -not $sid.StartsWith("$ds-") -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid scoped user.'};$seen[$guid]=1
  $ou=if($dn -match '^CN=[^,\\+]+,(OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*,DC=.+)$'){$Matches[1]}else{$null}
  $ad=Get-CDValue $u 'department';if(-not(Test-CDText $ad 80)){$ad=$null}
  $enabled=Get-CDValue $u 'Enabled';if($enabled -isnot [bool]){$enabled=$null}
  $ms=@{};foreach($m in @(Get-CDValue $u 'memberOf')){if($null -ne $m -and $dns.ContainsKey([string]$m)){$ms[$dns[[string]$m]]='Direct'}}
  $rid=Get-CDValue $u 'primaryGroupID';if(($rid -is [int] -or $rid -is [long]) -and $rid -gt 0 -and $rid -le 4294967295){$psid="$ds-$rid";if($sids.ContainsKey($psid)){$ms[$psid]='Primary'}}
  $memberships=@(foreach($k in $ms.Keys){@{sid=$k;source=$ms[$k]}})
  @{guid=$guid;enabled=$enabled;adDepartment=$ad;ou=$ou;memberships=$memberships;complete=$false}
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-CDPolicy,Read-CDFixture,Get-CDFinding,Get-CDLabSnapshot
