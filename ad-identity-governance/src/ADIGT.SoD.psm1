Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-SoDKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-SoDGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-SoDSid($v){$v -is [string] -and $v -cmatch '^S-1-5-21-\d{1,10}-\d{1,10}-\d{1,10}-\d{1,10}$'}
function Test-SoDText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-SoDDate($v){
    if($v -isnot [string] -or
        $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){
        throw 'UTC ISO timestamp required.'
    };
    [DateTimeOffset]::ParseExact($v,
        "yyyy-MM-dd'T'HH:mm:ss'Z'",
        [Globalization.CultureInfo]::InvariantCulture,
        [Globalization.DateTimeStyles]::AssumeUniversal)
}
function Assert-SoDArray($v,$max){if($v -isnot [array] -or $v.Count -gt $max){throw 'Invalid array or size.'}}
function Test-SoDId($v){$v -is [string] -and $v -cmatch '^[A-Z0-9][A-Z0-9_-]{0,79}$'}
function Read-SoDPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SoDKeys $p @('schemaVersion','mode','domain','fixtureAsOfUtc','maxSnapshotAgeHours','registryComplete','principals','groups','rules','exceptions')
 if(($p.schemaVersion -isnot [long] -and
     $p.schemaVersion -isnot [int]) -or
     $p.schemaVersion -ne 1 -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
     $p.registryComplete -isnot [bool]){
     throw 'Invalid policy scope.'
 }
 if($p.mode -eq 'Fixture'){$null=Convert-SoDDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(($p.maxSnapshotAgeHours -isnot [long] -and $p.maxSnapshotAgeHours -isnot [int]) -or $p.maxSnapshotAgeHours -lt 1 -or $p.maxSnapshotAgeHours -gt 720){throw 'Invalid freshness threshold.'}
 Assert-SoDArray $p.principals 20000;Assert-SoDArray $p.groups 500;Assert-SoDArray $p.rules 500;Assert-SoDArray $p.exceptions 50000
 if($p.groups.Count -lt 2 -or $p.rules.Count -lt 1){throw 'Empty conflict matrix.'}
 $guids=@{};$persons=@{}
 foreach($r in $p.principals){
  Assert-SoDKeys $r @('guid','personId')
  if(-not(Test-SoDGuid $r.guid) -or $guids.ContainsKey($r.guid) -or -not(Test-SoDId $r.personId) -or ($p.mode -eq 'Fixture' -and $r.personId -cnotmatch '^LAB-P[0-9]{3,8}$')){throw 'Invalid principal mapping.'}
  $guids[$r.guid]=1;$persons[$r.personId]=1
 }
 $groups=@{}
 foreach($g in $p.groups){
  Assert-SoDKeys $g @('sid','label')
  if(-not(Test-SoDSid $g.sid) -or $groups.ContainsKey($g.sid) -or -not(Test-SoDText $g.label 80) -or ($p.mode -eq 'Fixture' -and $g.label -cnotmatch '^LAB-[A-Z0-9-]+$')){throw 'Invalid group catalog.'}
  $groups[$g.sid]=$g
 }
 $rules=@{};$pairs=@{}
 foreach($r in $p.rules){
  Assert-SoDKeys $r @('id','leftSid','rightSid','risk','ownerPersonId')
  if(-not(Test-SoDId $r.id) -or
      $rules.ContainsKey($r.id) -or
      ($p.mode -eq 'Fixture' -and
      $r.id -cnotmatch '^LAB-SOD-[A-Z0-9-]+$') -or
      -not(Test-SoDSid $r.leftSid) -or
      -not(Test-SoDSid $r.rightSid) -or
      $r.leftSid -eq $r.rightSid -or
      -not $groups.ContainsKey($r.leftSid) -or
      -not $groups.ContainsKey($r.rightSid) -or
      $r.risk -cnotin @('Critical',
      'High',
      'Medium',
      'Low') -or
      -not(Test-SoDId $r.ownerPersonId) -or
      -not $persons.ContainsKey($r.ownerPersonId)){
      throw 'Invalid conflict rule.'
  }
  $pair=(@($r.leftSid,$r.rightSid)|Sort-Object) -join '|'
  if($pairs.ContainsKey($pair)){throw 'Duplicate unordered conflict pair.'}
  $pairs[$pair]=1;$rules[$r.id]=$r
 }
 $ep=@{};$ids=@{}
 foreach($e in $p.exceptions){
  Assert-SoDKeys $e @('id','ruleId','personId','approverPersonId','approvedUtc','expiresUtc','reference','compensatingControlRef')
  if(-not(Test-SoDId $e.id) -or
      $ids.ContainsKey($e.id) -or
      -not(Test-SoDId $e.ruleId) -or
      -not $rules.ContainsKey($e.ruleId) -or
      -not(Test-SoDId $e.personId) -or
      -not $persons.ContainsKey($e.personId) -or
      -not(Test-SoDId $e.approverPersonId) -or
      -not(Test-SoDText $e.reference 120) -or
      -not(Test-SoDText $e.compensatingControlRef 120) -or
      (Convert-SoDDate $e.approvedUtc) -ge (Convert-SoDDate $e.expiresUtc)){
      throw 'Invalid exception record.'
  }
  if($p.mode -eq 'Fixture'){foreach($v in @($e.id,$e.reference,$e.compensatingControlRef)){if($v -cnotmatch '^LAB-[A-Z0-9-]+$'){throw 'Synthetic exception references required.'}}}
  $key="$($e.personId)|$($e.ruleId)";if($ep.ContainsKey($key)){throw 'Ambiguous exception per person and rule.'};$ep[$key]=1;$ids[$e.id]=1
 }
 $p
}
function Read-SoDFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -cne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-SoDKeys $x @('id','capturedUtc','inventoryComplete','accounts')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool]){throw 'Invalid snapshot.'};$null=Convert-SoDDate $x.capturedUtc
 Assert-SoDArray $x.accounts 20000;$seen=@{}
 foreach($a in $x.accounts){
  Assert-SoDKeys $a @('guid','enabled','memberships','complete')
  if(-not(Test-SoDGuid $a.guid) -or $seen.ContainsKey($a.guid) -or ($null -ne $a.enabled -and $a.enabled -isnot [bool]) -or $a.complete -isnot [bool]){throw 'Invalid account.'}
  Assert-SoDArray $a.memberships 500;$seen[$a.guid]=1;$ms=@{};$primary=0
  foreach($m in $a.memberships){
   Assert-SoDKeys $m @('sid','source')
   if(-not(Test-SoDSid $m.sid) -or $m.source -cnotin @('Direct','Primary') -or $ms.ContainsKey($m.sid)){throw 'Invalid or duplicate group membership.'};$ms[$m.sid]=1
   if($m.source -eq 'Primary'){$primary++}
  }
  if($primary -gt 1){throw 'Multiple primary groups.'}
 }
 $x
}
function New-SoDFinding($id,$status,$risk,$code,$person,$rule,$left,$right,$exception,$snapshot,$en,$pt){
 $ruleId=if($rule){$rule.id}else{''};$ls=if($rule){$rule.leftSid}else{''};$rs=if($rule){$rule.rightSid}else{''}
 $lid=if($rule){$rule.leftLabel}else{''};$rid=if($rule){$rule.rightLabel}else{''}
 $l=(@($left|ForEach-Object {"$($_.guid):$($_.source):enabled=$($_.enabled)"})|Sort-Object) -join ';'
 $r=(@($right|ForEach-Object {"$($_.guid):$($_.source):enabled=$($_.enabled)"})|Sort-Object) -join ';'
 $eid=if($exception){$exception.id}else{''};$ref=if($exception){$exception.reference}else{''};$cc=if($exception){$exception.compensatingControlRef}else{''};$expiry=if($exception){$exception.expiresUtc}else{''}
 $owner=if($rule){$rule.ownerPersonId}else{''};$approver=if($exception){$exception.approverPersonId}else{''}
 [pscustomobject][ordered]@{
     id=$id;
     module='sod';
     subject=if($person){
         "$person | $ruleId"
     }else{
         'INVENTORY'
     };
     status=$status;
     severity=$risk;
     detailEn="code=$code; rule=$ruleId; left=$lid ($ls) [$l]; right=$rid ($rs) [$r]; owner=$owner; exception=$eid; approver=$approver; reference=$ref; compensatingControl=$cc; expires=$expiry; snapshot=$($snapshot.id)";
     detailPt="codigo=$code; regra=$ruleId; ladoA=$lid ($ls) [$l]; ladoB=$rid ($rs) [$r]; responsavel=$owner; excecao=$eid; aprovador=$approver; referencia=$ref; controleCompensatorio=$cc; vencimento=$expiry; inventario=$($snapshot.id)";
     recommendationEn=$en;
     recommendationPt=$pt;
     code=$code;
     personId=$person;
     ruleId=$ruleId;
     leftSid=$ls;
     rightSid=$rs;
     leftGroup=$lid;
     rightGroup=$rid;
     leftEvidence=$l;
     rightEvidence=$r;
     ownerPersonId=$owner;
     exceptionId=$eid;
     approverPersonId=$approver;
     exceptionReference=$ref;
     compensatingControlRef=$cc;
     exceptionExpiryUtc=$expiry;
     snapshotId=$snapshot.id;
     capturedUtc=$snapshot.capturedUtc
 }
}
function Get-SoDFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow,[ValidateRange(1,50000)][int]$MaxItems=50000)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-SoDDate $Policy.fixtureAsOfUtc}
 $cap=Convert-SoDDate $Snapshot.capturedUtc
 $scope=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $Policy.registryComplete -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 $reg=@{};$persons=@{};$accounts=@{};$groups=@{};$exc=@{}
 foreach($p in $Policy.principals){$reg[$p.guid]=$p.personId;if(-not $persons.ContainsKey($p.personId)){$persons[$p.personId]=[System.Collections.Generic.List[string]]::new()};$persons[$p.personId].Add($p.guid)}
 foreach($g in $Policy.groups){$groups[$g.sid]=$g.label};foreach($e in $Policy.exceptions){$exc["$($e.personId)|$($e.ruleId)"]=$e}
 foreach($a in $Snapshot.accounts){$accounts[$a.guid]=$a;if(-not $reg.ContainsKey($a.guid)){$scope=$false}}
 if(([long]$persons.Count * $Policy.rules.Count) -gt $MaxItems){throw 'Person/rule evaluation limit exceeded.'}
 $states=@{}
 foreach($person in $persons.Keys){
  $complete=$true;$active=$false;$members=@{}
  foreach($guid in $persons[$person]){
   $a=$accounts[$guid];if($null -eq $a){$complete=$false;continue}
   if(-not $a.complete -or $null -eq $a.enabled){$complete=$false}
   if($a.enabled -eq $true){$active=$true}
   foreach($m in $a.memberships){
    if(-not $groups.ContainsKey($m.sid)){continue}
    if(-not $members.ContainsKey($m.sid)){$members[$m.sid]=[System.Collections.Generic.List[object]]::new()}
    $members[$m.sid].Add(@{guid=$guid;source=$m.source;enabled=$a.enabled})
   }
  }
  $states[$person]=@{complete=$complete;active=$active;members=$members}
 }
 $i=0
 if(-not $scope){New-SoDFinding 'SOD-SCOPE' Unknown Medium 'SCOPE_INCOMPLETE_OR_STALE' '' $null @() @() $null $Snapshot 'Refresh inventory and independent person mapping; no coverage assurance.' 'Atualizar inventário e vínculo independente de pessoas; cobertura não comprovada.'}
 foreach($person in @($persons.Keys|Sort-Object)){
  $st=$states[$person]
  foreach($r in @($Policy.rules|Sort-Object id)){
   $left=if($st.members.ContainsKey($r.leftSid)){@($st.members[$r.leftSid].ToArray())}else{@()}
   $right=if($st.members.ContainsKey($r.rightSid)){@($st.members[$r.rightSid].ToArray())}else{@()}
   # Wrap empty pipeline output explicitly for consistent count under strict mode.
   $left=@($left|Where-Object {$null -ne $_});$right=@($right|Where-Object {$null -ne $_})
   $e=$exc["$person|$($r.id)"]
   $rule=@{id=$r.id;leftSid=$r.leftSid;rightSid=$r.rightSid;risk=$r.risk;ownerPersonId=$r.ownerPersonId;leftLabel=$groups[$r.leftSid];rightLabel=$groups[$r.rightSid]}
   if($scope -and $st.complete -and $left.Count -eq 0 -and $right.Count -eq 0 -and $null -eq $e){continue}
   $i++;$status='Unknown';$code='EVIDENCE_INCOMPLETE';$en='Reconcile all accounts and refresh evidence before deciding.';$pt='Conciliar todas as contas e atualizar evidências antes de decidir.'
   if($scope -and $st.complete){
    if($left.Count -gt 0 -and $right.Count -gt 0){
     $status='Fail';$code='SOD_CONFLICT';$en='Confirm business duties and actual permissions; propose separation through approved change.';$pt='Confirmar funções e permissões reais; propor segregação por mudança aprovada.'
     $disabled=@(@($left)+@($right)|Where-Object enabled -eq $false).Count -gt 0
     if($disabled){$code='SOD_RESIDUAL_CONFLICT';$en='Review residual memberships, including disabled accounts and retention; propose controlled removal.';$pt='Revisar associações residuais, inclusive contas desabilitadas e retenção; propor remoção controlada.'}
     elseif($null -ne $e){
      $approver=$states[$e.approverPersonId]
      if($e.approverPersonId -ne $r.ownerPersonId -or $e.approverPersonId -eq $person -or $null -eq $approver -or -not $approver.complete -or -not $approver.active){$code='EXCEPTION_INVALID_APPROVER'}
      elseif((Convert-SoDDate $e.approvedUtc) -gt $cap -or (Convert-SoDDate $e.approvedUtc) -gt $AsOf){$code='EXCEPTION_NOT_YET_APPROVED'}
      elseif((Convert-SoDDate $e.expiresUtc) -le $AsOf){$code='EXCEPTION_EXPIRED'}
      else{$status='Pass';$code='EXCEPTION_RECORDED';$en='Independently validate approval and compensating control; recertify before expiration.';$pt='Validar aprovação e controle compensatório de forma independente; recertificar antes do vencimento.'}
     }
    }elseif($null -ne $e){$code='EXCEPTION_WITHOUT_OBSERVED_CONFLICT';$en='Reconcile exception with observed memberships; do not assume a conflict or approval.';$pt='Conciliar exceção com associações observadas; não presumir conflito ou aprovação.'}
    else{$status='Pass';$code='NO_OBSERVED_CONFLICT';$en='No conflicting pair observed within the configured evidence; review periodically.';$pt='Nenhum par conflitante observado na evidência configurada; revisar periodicamente.'}
   }
   New-SoDFinding ('SOD-{0:D5}' -f $i) $status $r.risk $code $person $rule $left $right $e $Snapshot $en $pt
  }
 }
 if($i -eq 0 -and $scope){New-SoDFinding 'SOD-SCOPE' NotApplicable Low 'NO_SCOPED_ENTITLEMENTS' '' $null @() @() $null $Snapshot 'Confirm matrix scope; no configured entitlement observed.' 'Confirmar escopo da matriz; nenhuma associação configurada observada.'}
}
function Read-SoDScopedMembership($Policy,$Server,$SearchBase){
 Import-Module (Join-Path $PSScriptRoot 'ADIGT.CrossDepartment.psm1') -Force
 ADIGT.CrossDepartment\Get-CDLabSnapshot -Policy $Policy -Server $Server -SearchBase $SearchBase -AuthorizeLabRead
}
function Get-SoDLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 # The reused collector enforces FQDN, explicit OU, same-domain security group and inventory limits.
 $x=Read-SoDScopedMembership $Policy $Server $SearchBase
 @{id=$x.id;capturedUtc=$x.capturedUtc;inventoryComplete=$false;accounts=@(foreach($a in $x.accounts){@{guid=$a.guid;enabled=$a.enabled;memberships=$a.memberships;complete=$false}})}
}
Export-ModuleMember -Function Read-SoDPolicy,Read-SoDFixture,Get-SoDFinding,Get-SoDLabSnapshot
