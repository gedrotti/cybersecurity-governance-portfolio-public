Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-ARKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-ARGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-ARSid($v){$v -is [string] -and $v -cmatch '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$'}
function Test-ARText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-ARDate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Assert-ARUnique($v,$kind,$max){
 if($v -isnot [array] -or $v.Count -gt $max){throw 'Invalid reference array.'};$seen=@{}
 foreach($i in $v){$ok=if($kind -eq 'GUID'){Test-ARGuid $i}else{Test-ARSid $i};if(-not $ok -or $seen.ContainsKey($i)){throw 'Invalid or duplicate reference.'};$seen[$i]=1}
}
function Read-ARPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-ARKeys $p @('schemaVersion','mode','domain','fixtureAsOfUtc','campaignId','startUtc','dueUtc','maxSnapshotAgeHours','registryComplete','principals','groups')
 if(($p.schemaVersion -isnot [int] -and
     $p.schemaVersion -isnot [long]) -or
     $p.schemaVersion -ne 1 -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com'))){
     throw 'Invalid policy scope.'
 }
 $fixture=$p.mode -eq 'Fixture'
 if($fixture){$null=Convert-ARDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-ARText $p.campaignId 80) -or
     ($fixture -and
     $p.campaignId -cnotmatch '^LAB-[A-Z0-9-]+$') -or
     (Convert-ARDate $p.startUtc) -ge (Convert-ARDate $p.dueUtc) -or
     ($p.maxSnapshotAgeHours -isnot [int] -and
     $p.maxSnapshotAgeHours -isnot [long]) -or
     $p.maxSnapshotAgeHours -lt 1 -or
     $p.maxSnapshotAgeHours -gt 720 -or
     $p.registryComplete -isnot [bool] -or
     $p.principals -isnot [array] -or
     $p.principals.Count -gt 20000 -or
     $p.groups -isnot [array] -or
     $p.groups.Count -lt 1 -or
     $p.groups.Count -gt 100){
     throw 'Invalid campaign policy.'
 }
 $principals=@{};$people=@{};foreach($r in $p.principals){
  Assert-ARKeys $r @('guid','kind','personId','state')
  if(-not(Test-ARGuid $r.guid) -or $principals.ContainsKey($r.guid) -or $r.kind -cnotin @('Human','Service','Unknown') -or $r.state -cnotin @('Active','Separated','Unknown')){throw 'Invalid principal registry.'}
  if($r.kind -eq 'Human'){if(-not(Test-ARText $r.personId 80) -or ($fixture -and $r.personId -cnotmatch '^LAB-P\d{3,8}$')){throw 'Human identity requires independent person ID.'}}
  elseif($null -ne $r.personId){throw 'Nonhuman mapping cannot contain person ID.'}
  if($r.kind -eq 'Human'){if($people.ContainsKey($r.personId) -and $people[$r.personId] -ne $r.state){throw 'Conflicting person states.'};$people[$r.personId]=$r.state}
  $principals[$r.guid]=$r
 }
 $seen=@{};foreach($g in $p.groups){
  Assert-ARKeys $g @('sid','risk','reviewerGuids')
  if(-not(Test-ARSid $g.sid) -or $seen.ContainsKey($g.sid) -or $g.risk -cnotin @('Critical','High','Medium','Low')){throw 'Invalid group catalog.'}
  Assert-ARUnique $g.reviewerGuids GUID 50
  foreach($r in $g.reviewerGuids){if(-not $principals.ContainsKey($r)){throw 'Reviewer missing from independent registry.'}}
  $seen[$g.sid]=1
 }
 $p
}
function Read-ARFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-ARKeys $x @('id','capturedUtc','inventoryComplete','accounts')
 if($x.id -isnot [string] -or $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $x.inventoryComplete -isnot [bool] -or $x.accounts -isnot [array] -or $x.accounts.Count -gt 20000){throw 'Invalid snapshot.'}
 $null=Convert-ARDate $x.capturedUtc
 $seen=@{};foreach($a in $x.accounts){
  Assert-ARKeys $a @('guid','enabled','groups','complete')
  if(-not(Test-ARGuid $a.guid) -or $seen.ContainsKey($a.guid) -or ($null -ne $a.enabled -and $a.enabled -isnot [bool]) -or $a.complete -isnot [bool]){throw 'Invalid account.'}
  Assert-ARUnique $a.groups SID 100;$seen[$a.guid]=1
 }
 $x
}
function Read-ARDecisions {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 $d=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-ARKeys $d @('decisions')
 if($d.decisions -isnot [array] -or $d.decisions.Count -gt 50000){throw 'Invalid decisions.'}
 $seen=@{};$pairs=@{};foreach($r in $d.decisions){
  Assert-ARKeys $r @('id','campaignId','snapshotId','accountGuid','groupSid','reviewerGuid','decision','decisionUtc','reason','evidenceRef')
  if(-not(Test-ARText $r.id 80) -or
      $seen.ContainsKey($r.id) -or
      -not(Test-ARText $r.campaignId 80) -or
      -not(Test-ARText $r.snapshotId 80) -or
      -not(Test-ARGuid $r.accountGuid) -or
      -not(Test-ARSid $r.groupSid) -or
      -not(Test-ARGuid $r.reviewerGuid) -or
      $r.decision -cnotin @('Keep',
      'Revoke',
      'Unsure') -or
      -not(Test-ARText $r.reason 300) -or
      -not(Test-ARText $r.evidenceRef 120)){
      throw 'Invalid decision.'
  }
  if($Policy.mode -eq 'Fixture'){foreach($v in @($r.id,$r.campaignId,$r.snapshotId,$r.reason,$r.evidenceRef)){if($v -cnotmatch '^LAB-[A-Z0-9-]+$'){throw 'Synthetic decision references required.'}}}
  $null=Convert-ARDate $r.decisionUtc
  $pair="$($r.accountGuid)|$($r.groupSid)"
  if($pairs.ContainsKey($pair)){throw 'Duplicate or conflicting decision for item; supply one final decision only.'}
  $seen[$r.id]=1;$pairs[$pair]=1
 }
 $d
}
function New-ARFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt,$campaign,$snapshot,$account,$group,$decision,$proposal) {
 $d=if($null -ne $decision){$decision.decision}else{'None'}
 $did=if($null -ne $decision){$decision.id}else{''}
 $rev=if($null -ne $decision){$decision.reviewerGuid}else{''}
 $utc=if($null -ne $decision){$decision.decisionUtc}else{''}
 $ref=if($null -ne $decision){$decision.evidenceRef}else{''}
 $reason=if($null -ne $decision){$decision.reason}else{''}
 [pscustomobject][ordered]@{
     id=$id;
     module='access-review';
     subject=$subject;
     status=$status;
     severity=$severity;
     detailEn=$en;
     detailPt=$pt;
     recommendationEn=$recEn;
     recommendationPt=$recPt;
     campaignId=$campaign;
     snapshotId=$snapshot;
     accountGuid=$account;
     groupSid=$group;
     decision=$d;
     decisionId=$did;
     reviewerGuid=$rev;
     decisionUtc=$utc;
     evidenceRef=$ref;
     decisionReason=$reason;
     proposal=$proposal
 }
}
function Get-ARFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,
     [Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,
     [Parameter(Mandatory)][System.Collections.IDictionary]$Decisions,
     [DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow,
     [ValidateRange(1,
     50000)][int]$MaxItems=50000)
 $fixture=$Policy.mode -eq 'Fixture';if($fixture){$AsOf=Convert-ARDate $Policy.fixtureAsOfUtc};$AsOf=$AsOf.ToUniversalTime()
 $start=Convert-ARDate $Policy.startUtc;$due=Convert-ARDate $Policy.dueUtc;$cap=Convert-ARDate $Snapshot.capturedUtc
 $fresh=$cap -ge $start -and $cap -le $AsOf -and ($AsOf-$cap).TotalHours -le $Policy.maxSnapshotAgeHours
 $scope=$fixture -and $fresh -and $Snapshot.inventoryComplete -and $Policy.registryComplete
 $groups=@{};foreach($g in $Policy.groups){$groups[$g.sid]=$g}
 $principals=@{};foreach($p in $Policy.principals){$principals[$p.guid]=$p}
 $dec=@{};foreach($d in $Decisions.decisions){$dec["$($d.accountGuid)|$($d.groupSid)"]=$d}
 $accountIndex=@{};foreach($a in $Snapshot.accounts){$accountIndex[$a.guid]=$a}
 $observed=@{};$items=[System.Collections.Generic.List[object]]::new()
 foreach($a in $Snapshot.accounts){foreach($s in $a.groups){if($groups.ContainsKey($s)){$key="$($a.guid)|$s";if($items.Count -ge $MaxItems){throw 'Campaign item limit exceeded.'};$observed[$key]=1;$items.Add(@{account=$a;guid=$a.guid;sid=$s;decision=$dec[$key]})}}}
 foreach($d in $Decisions.decisions){$key="$($d.accountGuid)|$($d.groupSid)";if(-not $observed.ContainsKey($key)){if($items.Count -ge $MaxItems){throw 'Campaign item limit exceeded.'};$items.Add(@{account=$null;guid=$d.accountGuid;sid=$d.groupSid;decision=$d})}}
 if(-not $scope){
     New-ARFinding 'AR-SCOPE' 'INVENTORY' Unknown Medium 'Campaign snapshot or registry incomplete/stale; no assurance of coverage.' 'Inventário ou cadastro incompleto/desatualizado; cobertura não comprovada.' 'Validate snapshot and registry before decisions.' 'Validar inventário e cadastro antes de decidir.' $Policy.campaignId $Snapshot.id '' '' $null 'Investigate'
 }
 elseif($items.Count -eq 0){New-ARFinding 'AR-SCOPE' 'INVENTORY' NotApplicable Low 'No scoped memberships or decision records.' 'Nenhuma associação ou decisão no escopo.' 'Confirm intended campaign population.' 'Confirmar população da campanha.' $Policy.campaignId $Snapshot.id '' '' $null 'None'}
 $i=0;$rank=@{Critical=3;High=2;Medium=1;Low=0}
 $ordered=@($items|Sort-Object @{Expression={if($groups.ContainsKey($_.sid)){$rank[$groups[$_.sid].risk]}else{1}};Descending=$true},guid,sid)
 foreach($item in $ordered){
  $i++;$a=$item.account;$d=$item.decision;$g=$groups[$item.sid];$p=$principals[$item.guid];$risk=if($null -ne $g){$g.risk}else{'Medium'}
  $status='Unknown';$proposal='Investigate';$codes=[System.Collections.Generic.List[string]]::new()
  $observedItem=$null -ne $a;$complete=$scope -and $observedItem -and $a.complete
  $recEn='Verify evidence and responsible reviewer; no access is changed.';$recPt='Validar evidência e revisor responsável; nenhum acesso é alterado.'
  if(-not $observedItem){$codes.Add('DECISION_WITHOUT_OBSERVED_ITEM');$proposal='Reconcile'}
  elseif(-not $fresh){$codes.Add('SNAPSHOT_STALE_OR_INVALID');$proposal='RefreshEvidence'}
  elseif($AsOf -lt $start){$codes.Add('CAMPAIGN_NOT_STARTED');$status='NotApplicable';$proposal='Wait'}
  else{
   $reviewValid=$false
   if($null -eq $p -or $p.kind -eq 'Unknown' -or $p.state -eq 'Unknown'){$codes.Add('SUBJECT_REGISTRY_UNKNOWN')}
   if($null -eq $a.enabled){$codes.Add('ACCOUNT_STATE_UNKNOWN')}
   if($g.reviewerGuids.Count -eq 0){$codes.Add('NO_ASSIGNED_REVIEWER')}
   if($null -eq $d){
    if($AsOf -ge $due){$codes.Add('REVIEW_OVERDUE');$proposal='Escalate';if($complete){$status='Fail'}}
    else{$codes.Add('REVIEW_PENDING');$proposal='RequestReview'}
   }else{
    $rr=$principals[$d.reviewerGuid];$ra=$accountIndex[$d.reviewerGuid];$dt=Convert-ARDate $d.decisionUtc
    if($d.campaignId -cne $Policy.campaignId -or $d.snapshotId -cne $Snapshot.id){$codes.Add('DECISION_BINDING_MISMATCH')}
    elseif($dt -lt $cap -or $dt -lt $start -or $dt -gt $AsOf -or $dt -gt $due){$codes.Add('DECISION_TIME_INVALID')}
    elseif($d.reviewerGuid -eq $item.guid -or ($null -ne $p -and $null -ne $rr -and $p.kind -eq 'Human' -and $rr.kind -eq 'Human' -and $p.personId -eq $rr.personId)){$codes.Add('SELF_REVIEW');if($complete){$status='Fail'}}
    elseif($null -eq $rr -or $rr.kind -ne 'Human' -or $rr.state -ne 'Active' -or $d.reviewerGuid -notin $g.reviewerGuids -or ($null -ne $ra -and $ra.enabled -ne $true)){$codes.Add('REVIEWER_NOT_ELIGIBLE');if($complete){$status='Fail'}}
    elseif($null -eq $p -or $p.kind -eq 'Unknown' -or $p.state -eq 'Unknown'){$codes.Add('SUBJECT_BINDING_UNVERIFIED')}
    else{$reviewValid=$true}
    if(-not $reviewValid){$proposal='Escalate'}
    elseif($d.decision -eq 'Unsure'){$codes.Add('REVIEWER_UNSURE');$proposal='Investigate'}
    elseif($d.decision -eq 'Revoke'){$codes.Add('REVOKE_DECISION_RECORDED');$proposal='ProposeRevocation';if($complete){$status='Fail'}}
    else{$codes.Add('KEEP_DECISION_RECORDED');$proposal='ValidateRetention';if($complete -and $null -ne $p -and $p.state -eq 'Active' -and $p.kind -ne 'Unknown' -and $a.enabled -eq $true){$status='Pass';$proposal='RetainProposed'}}
   }
   if($a.enabled -eq $false -or ($null -ne $p -and $p.state -eq 'Separated')){$codes.Add('DISABLED_OR_SEPARATED_SUBJECT');$proposal='ProposeRevocation';if($complete){$status='Fail'}}
   if(-not $complete){$codes.Add('EVIDENCE_INCOMPLETE')}
  }
  switch($proposal){
   'ProposeRevocation'{$recEn='Validate current membership, dependencies and decision authority; propose controlled revocation through approved change.';$recPt='Validar associação atual, dependências e autoridade da decisão; propor revogação mediante mudança aprovada.'}
   'RetainProposed'{$recEn='Record proposed retention for this scoped review; repeat review per policy.';$recPt='Registrar proposta de manutenção nesta revisão delimitada; revisar novamente conforme política.'}
   'Escalate'{$recEn='Escalate to campaign owner; obtain independent valid decision. Do not infer approval from silence.';$recPt='Escalar ao responsável pela campanha; obter decisão independente válida. Não inferir aprovação pelo silêncio.'}
  }
  $did=if($null -ne $d){$d.id}else{'None'};$dv=if($null -ne $d){$d.decision}else{'None'};$rt=if($null -ne $d){$d.decisionUtc}else{''}
  $rv=if($null -ne $d){$d.reviewerGuid}else{''};$er=if($null -ne $d){$d.evidenceRef}else{''}
  $c=$codes -join ',';$subject="$($item.guid)|$($item.sid)"
  $en="campaign=$($Policy.campaignId); snapshot=$($Snapshot.id); captured=$($Snapshot.capturedUtc); deadline=$($Policy.dueUtc); observed=$observedItem; complete=$complete; risk=$risk; decision=$dv; decisionId=$did; decisionUtc=$rt; reviewer=$rv; evidenceRef=$er; proposal=$proposal; codes=$c"
  $pt="campanha=$($Policy.campaignId); inventario=$($Snapshot.id); coleta=$($Snapshot.capturedUtc); prazo=$($Policy.dueUtc); observado=$observedItem; completo=$complete; risco=$risk; decisao=$dv; idDecisao=$did; dataDecisao=$rt; revisor=$rv; referenciaEvidencia=$er; proposta=$proposal; codigos=$c"
  New-ARFinding ('AR-{0:D5}' -f $i) $subject $status $risk $en $pt $recEn $recPt $Policy.campaignId $Snapshot.id $item.guid $item.sid $d $proposal
 }
}
function Initialize-ARAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-ARDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-ARGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -ErrorAction Stop}
function Read-ARUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-ARValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-ARLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1) -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
 Initialize-ARAD
 $d=Read-ARDomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $domainSid=[string]$d.DomainSID;if($domainSid -notmatch '^S-1-5-21-\d+-\d+-\d+$'){throw 'Invalid domain SID.'}
 $dns=@{};foreach($g in $Policy.groups){
  if(-not ($g.sid.StartsWith("$domainSid-") -or $g.sid.StartsWith('S-1-5-32-'))){throw 'Catalog SID outside domain.'}
  $o=Read-ARGroup $g.sid $Server;$dn=[string](Get-ARValue $o 'DistinguishedName')
  if([string](Get-ARValue $o 'SID') -ne $g.sid -or [string](Get-ARValue $o 'GroupCategory') -ne 'Security' -or -not $dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $dns.ContainsKey($dn)){throw 'Unexpected catalog group.'}
  $dns[$dn]=$g.sid
 }
 $users=@(Read-ARUsers $SearchBase $Server);if($users.Count -gt 20000){throw 'Inventory exceeds safety limit.'}
 $seen=@{};$accounts=@(foreach($u in $users){
  $guid=([string](Get-ARValue $u 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-ARValue $u 'SID');$dn=[string](Get-ARValue $u 'DistinguishedName')
  if(-not(Test-ARGuid $guid) -or $seen.ContainsKey($guid) -or $sid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or -not $sid.StartsWith("$domainSid-") -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid or duplicate scoped user.'};$seen[$guid]=1
  $enabled=Get-ARValue $u 'Enabled';if($enabled -isnot [bool]){$enabled=$null}
  $members=@(Get-ARValue $u 'memberOf'|Where-Object {$null -ne $_ -and $dns.ContainsKey([string]$_)}|ForEach-Object {$dns[[string]$_]}|Sort-Object -Unique)
  @{guid=$guid;enabled=$enabled;groups=$members;complete=$false}
 })
 @{id=[guid]::NewGuid().ToString();capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-ARPolicy,Read-ARFixture,Read-ARDecisions,Get-ARFinding,Get-ARLabSnapshot
