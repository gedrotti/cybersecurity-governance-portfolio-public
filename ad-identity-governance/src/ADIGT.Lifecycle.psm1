Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-LCKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-LCGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-LCText($v,$max){$v -is [string] -and $v.Length -le $max -and -not [string]::IsNullOrWhiteSpace($v) -and $v -notmatch '[\x00-\x1f\x7f]'}
function Convert-LCDate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC ISO timestamp required.'};[DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Get-LCSuffix($domain){($domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','}
function Test-LCOU($v,$suffix){
 (Test-LCText $v 1024) -and $v.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -and $v.Substring(0,$v.Length-$suffix.Length-1) -match '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'
}
function Test-LCGroup($v,$suffix,$synthetic){
 if(-not(Test-LCText $v 1024)){return $false}
 if(-not $v.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){return $false}
 if($synthetic){return $v -cmatch '^CN=LAB-[A-Z0-9-]+,OU=LAB-GROUPS,DC=corp,DC=example,DC=com$'}
 $v -match '^CN=(?:\\.|[^,\\])+,.+'
}
function Assert-LCGroups($v,$suffix,$synthetic){
 if($v -isnot [array] -or $v.Count -gt 500){throw 'Invalid group array.'};$seen=@{}
 foreach($g in $v){if(-not(Test-LCGroup $g $suffix $synthetic) -or $seen.ContainsKey($g)){throw 'Invalid or duplicate group DN.'};$seen[$g]=1}
}
function Read-LCPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-LCKeys $p @('schemaVersion','mode','domain','fixtureAsOfUtc','slaHours','registryComplete','records')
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
 $fixture=$p.mode -eq 'Fixture';$suffix=Get-LCSuffix $p.domain
 if($fixture){$null=Convert-LCDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 Assert-LCKeys $p.slaHours @('Joiner','Mover','Leaver')
 foreach($v in $p.slaHours.Values){if(($v -isnot [int] -and $v -isnot [long]) -or $v -lt 0 -or $v -gt 720){throw 'Invalid SLA hours.'}}
 if($p.registryComplete -isnot [bool] -or $p.records -isnot [array] -or $p.records.Count -gt 20000){throw 'Invalid registry.'}
 $seen=@{};$people=@{};$pendingPeople=@{}
 foreach($r in $p.records){
  Assert-LCKeys $r @('id','guid','employeeId','event','effectiveUtc','department','ou','requiredGroups','allowedGroups','previousGroups')
  if(($null -eq $r.guid -and $r.event -ne 'Joiner') -or ($null -ne $r.guid -and (-not(Test-LCGuid $r.guid) -or $seen.ContainsKey($r.guid))) -or -not(Test-LCText $r.id 80) -or -not(Test-LCText $r.employeeId 80) -or $r.event -cnotin @('Joiner','Mover','Leaver')){throw 'Invalid lifecycle record.'}
  if($fixture -and ($r.id -cnotmatch '^LAB-L\d{3,8}$' -or $r.employeeId -cnotmatch '^LAB-E\d{3,8}$')){throw 'Synthetic registry identifiers required.'}
  $null=Convert-LCDate $r.effectiveUtc
  if($r.event -eq 'Leaver'){if($null -ne $r.department -or $null -ne $r.ou){throw 'Leaver role must be empty.'}}
  elseif(-not(Test-LCText $r.department 128) -or -not(Test-LCOU $r.ou $suffix) -or ($fixture -and ($r.department -cnotmatch '^LAB-[A-Z0-9-]+$' -or $r.ou -cnotmatch '^OU=LAB-[A-Z0-9-]+(?:,OU=LAB-[A-Z0-9-]+)*,DC=corp,DC=example,DC=com$'))){throw 'Invalid expected role.'}
  foreach($prop in @('requiredGroups','allowedGroups','previousGroups')){Assert-LCGroups $r[$prop] $suffix $fixture}
  if(($r.event -eq 'Leaver' -and $r.requiredGroups.Count -gt 0) -or ($r.event -ne 'Mover' -and $r.previousGroups.Count -gt 0)){throw 'Invalid lifecycle group rule.'}
  foreach($g in $r.requiredGroups){if($g -notin $r.allowedGroups){throw 'Required group not in allowlist.'}}
  $key="$($r.event)|$($r.effectiveUtc)"
  if($people.ContainsKey($r.employeeId) -and $people[$r.employeeId] -ne $key){throw 'Conflicting employee lifecycle events.'}
  if($null -eq $r.guid){
   if($people.ContainsKey($r.employeeId)){throw 'Unbound Joiner must be the only record for this employee.'}
   $pendingPeople[$r.employeeId]=1
  }elseif($pendingPeople.ContainsKey($r.employeeId)){throw 'Unbound Joiner must be the only record for this employee.'}
  else{$seen[$r.guid]=1}
  $people[$r.employeeId]=$key
 }
 if(@($p.records|ForEach-Object {$_.id}|Sort-Object -Unique).Count -ne $p.records.Count){throw 'Duplicate record identifier.'}
 $p
}
function Read-LCFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-LCKeys $x @('inventoryComplete','accounts')
 if($x.inventoryComplete -isnot [bool] -or $x.accounts -isnot [array] -or $x.accounts.Count -gt 20000){throw 'Invalid snapshot.'}
 $seen=@{};$ids=@{};$suffix='DC=corp,DC=example,DC=com'
 foreach($a in $x.accounts){
  Assert-LCKeys $a @('id','guid','name','enabled','employeeId','department','ou','directGroups','groupsComplete','complete')
  if(-not(Test-LCGuid $a.guid) -or
      $seen.ContainsKey($a.guid) -or
      $a.id -isnot [string] -or
      $a.id -cnotmatch '^LAB-A\d{3,8}$' -or
      $ids.ContainsKey($a.id) -or
      $a.name -isnot [string] -or
      $a.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
      ($null -ne $a.enabled -and
      $a.enabled -isnot [bool]) -or
      $a.groupsComplete -isnot [bool] -or
      $a.complete -isnot [bool]){
      throw 'Invalid account.'
  }
  if($null -ne $a.employeeId -and ($a.employeeId -isnot [string] -or $a.employeeId -cnotmatch '^LAB-E\d{3,8}$')){throw 'Invalid employee identifier.'}
  if($null -ne $a.department -and ($a.department -isnot [string] -or $a.department -cnotmatch '^LAB-[A-Z0-9-]+$')){throw 'Invalid department.'}
  if($null -ne $a.ou -and (-not(Test-LCOU $a.ou $suffix) -or $a.ou -cnotmatch '^OU=LAB-[A-Z0-9-]+(?:,OU=LAB-[A-Z0-9-]+)*,DC=corp,DC=example,DC=com$')){throw 'Invalid OU.'}
  Assert-LCGroups $a.directGroups $suffix $true;$seen[$a.guid]=1;$ids[$a.id]=1
 }
 $x
}
function New-LCFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){[pscustomobject][ordered]@{id=$id;module='identity-lifecycle';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}}
function Get-LCAuditFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
 if($Policy.mode -eq 'Fixture'){$AsOf=Convert-LCDate $Policy.fixtureAsOfUtc};$AsOf=$AsOf.ToUniversalTime()
 $fixture=$Policy.mode -eq 'Fixture';$coverage=$fixture -and $Snapshot.inventoryComplete -and $Policy.registryComplete
 $data=@{};$byEmployee=@{};foreach($a in $Snapshot.accounts){$data[$a.guid]=$a;if($null -ne $a.employeeId){if(-not $byEmployee.ContainsKey($a.employeeId)){$byEmployee[$a.employeeId]=[System.Collections.Generic.List[object]]::new()};$byEmployee[$a.employeeId].Add($a)}}
 $registered=@{};$employees=@{};$pendingPeople=@{};foreach($r in $Policy.records){if($null -ne $r.guid){$registered[$r.guid]=1}else{$pendingPeople[$r.employeeId]=1};$employees[$r.employeeId]=1}
 if(-not $coverage){New-LCFinding 'LC-SCOPE' 'INVENTORY' Unknown Medium 'Registry or inventory coverage incomplete.' 'Cobertura de cadastro ou inventário incompleta.' 'Validate authoritative HR records and scope.' 'Validar eventos de RH e escopo.'}
 elseif($Policy.records.Count -eq 0 -and $Snapshot.accounts.Count -eq 0){New-LCFinding 'LC-SCOPE' 'INVENTORY' NotApplicable Low 'Empty synthetic inventory.' 'Inventário fictício vazio.' 'Confirm expected scope.' 'Confirmar escopo esperado.'}
 $i=0;$rank=@{Low=0;Medium=1;High=2;Critical=3}
 foreach($r in $Policy.records){
  $i++;
  $a=$null;
  if($null -ne $r.guid){
      $a=$data[$r.guid]
  };
  $candidateCount=0;
  if($null -eq $r.guid -and
      $byEmployee.ContainsKey($r.employeeId)){
      $candidateCount=$byEmployee[$r.employeeId].Count
  };
  $effective=Convert-LCDate $r.effectiveUtc;
  $deadline=$effective.AddHours($Policy.slaHours[$r.event]);
  $due=$AsOf -ge $deadline;
  $started=$AsOf -ge $effective
  $hits=[System.Collections.Generic.List[object]]::new();$unknown=[System.Collections.Generic.List[string]]::new();$pending=[System.Collections.Generic.List[string]]::new()
  $status='Unknown';$severity='Medium';$complete=$coverage -and $null -ne $a -and $a.complete -and $a.groupsComplete
  $recEn=switch($r.event){
      'Joiner'{
          'Confirm start date and approve provisioning of only required role access.'
      };
      'Mover'{
          'Confirm new role, approve removal of obsolete access and assignment of required access.'
      };
      'Leaver'{
          'Confirm separation, verify dependencies and approve offboarding or retention; validate sessions and other systems separately.'
      }
  }
  $recPt=switch($r.event){
      'Joiner'{
          'Confirmar admissão e aprovar provisionamento apenas do acesso necessário.'
      };
      'Mover'{
          'Confirmar nova função, aprovar remoção de acessos obsoletos e concessão dos necessários.'
      };
      'Leaver'{
          'Confirmar desligamento, dependências e aprovar revogação ou retenção; validar sessões e outros sistemas separadamente.'
      }
  }
  if($candidateCount -gt 0){$unknown.Add('JOINER_GUID_BINDING_UNVERIFIED')}
  elseif(-not $started){
   if($r.event -eq 'Joiner' -and $null -ne $a -and $a.enabled -eq $true){$hits.Add(@{code='EARLY_ENABLED';risk='High'})}
   elseif($r.event -eq 'Joiner' -and $null -ne $a -and $null -eq $a.enabled){$unknown.Add('ENABLED_UNKNOWN')}
   else{$status='NotApplicable';$severity='Low';$pending.Add('FUTURE_EVENT')}
  }elseif($null -eq $a){
   if($r.event -eq 'Joiner' -and $coverage -and $due){$hits.Add(@{code='EXPECTED_ACCOUNT_NOT_OBSERVED';risk='High'})}
   elseif($r.event -eq 'Joiner' -and $coverage){$pending.Add('PROVISIONING_WINDOW')}
   else{$unknown.Add('ACCOUNT_NOT_OBSERVED')}
  }else{
   if(-not $complete){$unknown.Add('EVIDENCE_INCOMPLETE')}
   if($null -eq $a.employeeId){$unknown.Add('EMPLOYEE_ID_UNKNOWN')}
   elseif($a.employeeId -ne $r.employeeId){$hits.Add(@{code='EMPLOYEE_ID_MISMATCH';risk='High'})}
   if($null -eq $a.enabled){$unknown.Add('ENABLED_UNKNOWN')}
   elseif($r.event -eq 'Leaver' -and $a.enabled){if($due){$hits.Add(@{code='LEAVER_ENABLED';risk='Critical'})}else{$pending.Add('DISABLE_WINDOW')}}
   elseif($r.event -ne 'Leaver' -and -not $a.enabled){if($due){$hits.Add(@{code='ACTIVE_EXPECTED_DISABLED';risk='High'})}else{$pending.Add('ENABLE_WINDOW')}}
   if($r.event -ne 'Leaver'){
    foreach($attribute in @('department','ou')){
     if($null -eq $a[$attribute]){$unknown.Add($attribute.ToUpperInvariant()+'_UNKNOWN')}
     elseif($a[$attribute] -ne $r[$attribute]){if($due){$hits.Add(@{code=$attribute.ToUpperInvariant()+'_MISMATCH';risk='Medium'})}else{$pending.Add($attribute.ToUpperInvariant()+'_WINDOW')}}
    }
    if($a.groupsComplete){foreach($g in $r.requiredGroups){if($g -notin $a.directGroups){if($due){$hits.Add(@{code="REQUIRED_DIRECT_GROUP_MISSING:$g";risk='Medium'})}else{$pending.Add('REQUIRED_GROUP_WINDOW')}}}}
   }
   foreach($g in $a.directGroups){
    if($g -in $r.allowedGroups){continue}
    if($r.event -eq 'Leaver'){if($due){$hits.Add(@{code="LEAVER_RESIDUAL_DIRECT_GROUP:$g";risk='High'})}else{$pending.Add('REVOKE_WINDOW')}}
    elseif($r.event -eq 'Mover' -and $g -in $r.previousGroups){if($due){$hits.Add(@{code="OBSOLETE_DIRECT_GROUP:$g";risk='High'})}else{$pending.Add('MOVER_REMOVAL_WINDOW')}}
    else{$hits.Add(@{code="UNAPPROVED_DIRECT_GROUP:$g";risk='High'})}
   }
   if($hits.Count -eq 0 -and $unknown.Count -eq 0 -and $pending.Count -eq 0){$status='Pass';$severity='Low'}
  }
  if($hits.Count){$severity=($hits|Sort-Object @{Expression={$rank[$_.risk]};Descending=$true}|Select-Object -First 1).risk;if($fixture){$status='Fail'}else{$status='Unknown'}}
  $details=@($hits|Sort-Object @{Expression={$rank[$_.risk]};Descending=$true}|Select-Object -First 12|ForEach-Object {$_.code}) -join ' || '
  $unc=@($unknown|Sort-Object -Unique) -join ',';$wait=@($pending|Sort-Object -Unique) -join ','
  $enabled=if($null -ne $a){$a.enabled}else{$null};$actual=if($null -ne $a){$a.id}else{'NotObserved'}
  $actualDept=if($null -ne $a){$a.department}else{$null};$actualOu=if($null -ne $a){$a.ou}else{$null}
  $directCount=if($null -ne $a){$a.directGroups.Count}else{$null}
  $en="event=$($r.event); effective=$($effective.ToString('o')); deadline=$($deadline.ToString('o')); observed=$actual; enabled=$enabled; complete=$complete; unboundCandidates=$candidateCount; expectedDepartment=$($r.department); observedDepartment=$actualDept; expectedOU=$($r.ou); observedOU=$actualOu; directGroupCount=$directCount; findings=$($hits.Count); details=$details; uncertainty=$unc; pending=$wait"
  $pt="evento=$($r.event); vigencia=$($effective.ToString('o')); prazo=$($deadline.ToString('o')); observado=$actual; habilitado=$enabled; completo=$complete; candidatosSemVinculo=$candidateCount; departamentoEsperado=$($r.department); departamentoObservado=$actualDept; ouEsperada=$($r.ou); ouObservada=$actualOu; quantidadeGruposDiretos=$directCount; achados=$($hits.Count); detalhes=$details; incerteza=$unc; pendencias=$wait"
  New-LCFinding ('LC-{0:D5}' -f $i) $r.id $status $severity $en $pt $recEn $recPt
 }
 foreach($a in $Snapshot.accounts){
  if($registered.ContainsKey($a.guid)){continue}
  $i++;$status='Unknown';$sev='Medium';$code='NOT_LINKED_TO_HR_EVENT'
  if($null -ne $a.employeeId -and $employees.ContainsKey($a.employeeId)){
   if($pendingPeople.ContainsKey($a.employeeId)){$code='PENDING_JOINER_BINDING'}
   else{$code='UNEXPECTED_ADDITIONAL_ACCOUNT';$sev='High';if($coverage -and $a.complete -and $a.enabled -eq $true){$status='Fail'}}
  }
  New-LCFinding ('LC-{0:D5}' -f $i) $a.id $status $sev "[$code] Observed account without matching GUID record." "[$code] Conta observada sem registro correspondente por GUID." 'Confirm identity type and independent approved account mapping; do not assume orphan or automatically disable.' 'Confirmar tipo de identidade e cadastro independente aprovado; não presumir conta órfã nem desabilitar automaticamente.'
 }
}
function Initialize-LCAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-LCDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-LCUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties employeeID,department,memberOf -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-LCValue($o,$n){$p=$o.PSObject.Properties[$n];if($null -ne $p){$p.Value}}
function Get-LCLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab required.'}
 if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
 $suffix=Get-LCSuffix $Policy.domain
 if(-not(Test-LCOU $SearchBase $suffix)){throw 'Explicit simple lab OU required.'}
 Initialize-LCAD
 $d=Read-LCDomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $domainSid=[string]$d.DomainSID;if($domainSid -notmatch '^S-1-5-21-\d+-\d+-\d+$'){throw 'Invalid domain SID.'}
 $users=@(Read-LCUsers $SearchBase $Server);if($users.Count -gt 20000){throw 'Inventory exceeds safety limit.'}
 $seen=@{};$dns=@{};$accounts=@(foreach($u in $users){
  $guid=([string](Get-LCValue $u 'ObjectGUID')).ToLowerInvariant();$sid=[string](Get-LCValue $u 'SID');$dn=[string](Get-LCValue $u 'DistinguishedName')
  if(-not(Test-LCGuid $guid) -or $seen.ContainsKey($guid) -or $dns.ContainsKey($dn) -or $sid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or -not $sid.StartsWith("$domainSid-") -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid or duplicate scoped account.'}
  $seen[$guid]=1;$dns[$dn]=1
  $enabled=Get-LCValue $u 'Enabled';if($enabled -isnot [bool]){$enabled=$null}
  $employee=Get-LCValue $u 'employeeID';if(-not(Test-LCText $employee 80)){$employee=$null}
  $dept=Get-LCValue $u 'department';if(-not(Test-LCText $dept 128)){$dept=$null}
  $ou=$null;$m=[regex]::Match($dn,'^CN=(?:\\.|[^,\\])+,(?<parent>.+)$','IgnoreCase');if($m.Success -and (Test-LCOU $m.Groups['parent'].Value $suffix)){$ou=$m.Groups['parent'].Value}
  $groups=@(Get-LCValue $u 'memberOf'|Where-Object {Test-LCGroup $_ $suffix $false}|Sort-Object -Unique)
  if($groups.Count -gt 500){$groups=@($groups|Select-Object -First 500)}
  @{id=$guid;guid=$guid;name=[string](Get-LCValue $u 'SamAccountName');enabled=$enabled;employeeId=$employee;department=$dept;ou=$ou;directGroups=$groups;groupsComplete=$false;complete=$false}
 })
 @{inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-LCPolicy,Read-LCFixture,Get-LCAuditFinding,Get-LCLabSnapshot
