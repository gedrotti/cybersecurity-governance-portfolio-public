Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
# Deliberate allowlist: registry policy values only, not effective endpoint settings.
$script:registry=@{
 DomainFirewall=@{key='HKLM\Software\Policies\Microsoft\WindowsFirewall\DomainProfile';name='EnableFirewall'}
 PrivateFirewall=@{key='HKLM\Software\Policies\Microsoft\WindowsFirewall\PrivateProfile';name='EnableFirewall'}
 PublicFirewall=@{key='HKLM\Software\Policies\Microsoft\WindowsFirewall\PublicProfile';name='EnableFirewall'}
}
$script:levels=@('GpoRead','GpoApply','GpoEdit','GpoEditDeleteModifySecurity','GpoCustom','None','Unknown')
function Assert-GPKeys($o,[string[]]$keys){
 if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
 foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-GPInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-GPGuid($v){$v -is [string] -and $v -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-GPSid($v){
 if($v -isnot [string] -or $v -cnotmatch '^S-1-(?:0|[1-9][0-9]{0,14})(?:-(?:0|[1-9][0-9]{0,9})){1,15}$'){return $false}
 $parts=$v.Split('-');if([long]$parts[2] -gt 281474976710655){return $false};foreach($n in $parts[3..($parts.Count-1)]){if([long]$n -gt 4294967295){return $false}};$true
}
function Test-GPFixtureSid($v){(Test-GPSid $v) -and ($v -match '^S-1-5-21-100-200-300-\d{1,10}$' -or $v -in @('S-1-1-0','S-1-5-11','S-1-5-18','S-1-5-32-544','S-1-5-32-545'))}
function Test-GPBroad($v){$v -in @('S-1-1-0','S-1-5-11','S-1-5-7','S-1-5-32-545','S-1-5-32-546') -or $v -match '^S-1-5-21-\d+-\d+-\d+-(513|514|515)$'}
function Convert-GPDate($v){
 if($v -isnot [string] -or $v -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC timestamp required.'}
 [DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-GPApprovedSidList($list,$mode,$editor){
 if($list -isnot [array] -or $list.Count -gt 200){return $false}
 $seen=@{};foreach($sid in $list){if(-not(Test-GPSid $sid) -or ($mode -eq 'Fixture' -and -not(Test-GPFixtureSid $sid)) -or ($editor -and (Test-GPBroad $sid)) -or $seen.ContainsKey($sid)){return $false};$seen[$sid]=1};$true
}
function Read-GPAuditPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-GPKeys $p @('schemaVersion','mode','domain','server','fixtureAsOfUtc','maxSnapshotAgeHours','reviewMaxDays','targets','gpos')
 if(-not(Test-GPInt $p.schemaVersion 1 1) -or
     $p.mode -cnotin @('Fixture',
     'AuthorizedLab') -or
     $p.domain -isnot [string] -or
     $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
     ($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com') -or
     $p.server -isnot [string] -or
     $p.server -notmatch '^lab-[a-z0-9-]+(?:\.[a-z0-9-]+)+$' -or
     -not $p.server.EndsWith('.'+$p.domain,
     [StringComparison]::OrdinalIgnoreCase)){
     throw 'Invalid scope.'
 }
 if($p.mode -eq 'Fixture'){$null=Convert-GPDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-GPInt $p.maxSnapshotAgeHours 1 720) -or -not(Test-GPInt $p.reviewMaxDays 1 3650) -or $p.gpos -isnot [array] -or $p.gpos.Count -lt 1 -or $p.gpos.Count -gt 200 -or $p.targets -isnot [array] -or $p.targets.Count -lt 1 -or $p.targets.Count -gt 200){throw 'Invalid limits.'}
 $gids=@{}
 foreach($g in $p.gpos){
  Assert-GPKeys $g @('id','requireActive','allowEmpty','allowWmi','editors','apply','settings')
  if(-not(Test-GPGuid $g.id) -or
      $gids.ContainsKey($g.id) -or
      $g.requireActive -isnot [bool] -or
      $g.allowEmpty -isnot [bool] -or
      $g.allowWmi -isnot [bool] -or
      -not(Test-GPApprovedSidList $g.editors $p.mode $true) -or
      -not(Test-GPApprovedSidList $g.apply $p.mode $false) -or
      $g.settings -isnot [System.Collections.IDictionary] -or
      $g.settings.Count -gt $script:registry.Count){
      throw 'Invalid GPO policy.'
  }
  foreach($k in $g.settings.Keys){if($k -cnotin $script:registry.Keys -or -not(Test-GPInt $g.settings[$k] 0 1)){throw 'Invalid baseline setting.'}};$gids[$g.id]=1
 }
 $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ',';$ids=@{};$dns=@{}
 foreach($t in $p.targets){
  Assert-GPKeys $t @('id','kind','dn','allowBlockInheritance','links')
  if($t.id -isnot [string] -or
      $t.id -cnotmatch '^LAB-[A-Z0-9-]{1,80}$' -or
      $ids.ContainsKey($t.id) -or
      $t.kind -cnotin @('Domain',
      'OU',
      'Site') -or
      $t.dn -isnot [string] -or
      $dns.ContainsKey($t.dn) -or
      $t.allowBlockInheritance -isnot [bool] -or
      $t.links -isnot [array] -or
      $t.links.Count -gt 200){
      throw 'Invalid target.'
  }
  switch($t.kind){
   Domain {if($t.dn -cne $suffix){throw 'Invalid domain target.'}}
   OU {if(-not $t.dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $t.dn.Substring(0,$t.dn.Length-$suffix.Length-1) -notmatch '^OU=LAB-[A-Za-z0-9 _-]+(?:,OU=LAB-[A-Za-z0-9 _-]+)*$'){throw 'Explicit lab OU required.'}}
   Site {if($p.mode -ne 'Fixture' -or $t.dn -cnotmatch '^CN=LAB-[A-Z0-9-]+,CN=Sites,CN=Configuration,DC=corp,DC=example,DC=com$' -or $t.allowBlockInheritance){throw 'Only synthetic site targets supported.'}}
  }
  $ids[$t.id]=1;$dns[$t.dn]=1;$seen=@{};$orders=@{}
  foreach($l in $t.links){
      Assert-GPKeys $l @('gpoId',
          'order',
          'enforced');
      if(-not(Test-GPGuid $l.gpoId) -or
          -not $gids.ContainsKey($l.gpoId) -or
          $seen.ContainsKey($l.gpoId) -or
          -not(Test-GPInt $l.order 1 200) -or
          $orders.ContainsKey($l.order) -or
          $l.enforced -isnot [bool]){
          throw 'Invalid required link.'
      };
      $seen[$l.gpoId]=1;
      $orders[$l.order]=1
  }
 }
 $p
}
function Read-GPAuditFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -ne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-GPKeys $x @('id','domain','server','capturedUtc','gpoInventoryComplete','allLinksComplete','reviewRegistryComplete','gpos','targets')
 if($x.id -isnot [string] -or
     $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.domain -cne $Policy.domain -or
     $x.server -cne $Policy.server -or
     $x.gpoInventoryComplete -isnot [bool] -or
     $x.allLinksComplete -isnot [bool] -or
     $x.reviewRegistryComplete -isnot [bool] -or
     $x.gpos -isnot [array] -or
     $x.gpos.Count -gt 500 -or
     $x.targets -isnot [array] -or
     $x.targets.Count -gt 200){
     throw 'Invalid snapshot.'
 };
 $null=Convert-GPDate $x.capturedUtc
 $seen=@{};$total=0
 foreach($g in $x.gpos){
  Assert-GPKeys $g @('id','name','status','modifiedUtc','reviewedUtc','contentComplete','computerCount','userCount','permissionsComplete','permissions','wmiState','settings')
  if(-not(Test-GPGuid $g.id) -or
      $seen.ContainsKey($g.id) -or
      $g.name -isnot [string] -or
      $g.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or
      $g.status -cnotin @('AllSettingsEnabled',
      'AllSettingsDisabled',
      'UserSettingsDisabled',
      'ComputerSettingsDisabled',
      'Unknown') -or
      $g.contentComplete -isnot [bool] -or
      $g.permissionsComplete -isnot [bool] -or
      $g.permissions -isnot [array] -or
      $g.permissions.Count -gt 2000 -or
      $g.wmiState -cnotin @('None',
      'Present',
      'Unknown') -or
      $g.settings -isnot [System.Collections.IDictionary] -or
      $g.settings.Count -gt $script:registry.Count){
      throw 'Invalid GPO snapshot.'
  };
  $seen[$g.id]=1
  foreach($v in @($g.modifiedUtc,$g.reviewedUtc)){if($null -ne $v){$null=Convert-GPDate $v}}
  foreach($v in @($g.computerCount,$g.userCount)){if($null -ne $v -and -not(Test-GPInt $v 0 1000000)){throw 'Invalid content count.'}}
  if($g.contentComplete -and ($null -eq $g.computerCount -or $null -eq $g.userCount)){throw 'Contradictory content evidence.'}
  $total+=$g.permissions.Count;if($total -gt 20000){throw 'Permission limit.'}
  foreach($a in $g.permissions){
   Assert-GPKeys $a @('sid','level','inherited')
   if(($null -ne $a.sid -and -not(Test-GPFixtureSid $a.sid)) -or $a.level -cnotin $script:levels -or ($null -ne $a.inherited -and $a.inherited -isnot [bool])){throw 'Invalid permission.'}
  }
  foreach($k in $g.settings.Keys){
   if($k -cnotin $script:registry.Keys){throw 'Unexpected setting.'};$s=$g.settings[$k];Assert-GPKeys $s @('state','value')
   if($s.state -cnotin @('Configured','NotConfigured','Unknown') -or ($s.state -eq 'Configured' -and -not(Test-GPInt $s.value 0 4294967295L)) -or ($s.state -ne 'Configured' -and $null -ne $s.value)){throw 'Invalid setting evidence.'}
  }
 }
 $known=@{};foreach($t in $Policy.targets){$known[$t.id]=$t};$seen=@{}
 foreach($t in $x.targets){
  Assert-GPKeys $t @('id','dn','linksComplete','blockInheritance','links')
  if($t.id -isnot [string] -or
      -not $known.ContainsKey($t.id) -or
      $seen.ContainsKey($t.id) -or
      $t.dn -cne $known[$t.id].dn -or
      $t.linksComplete -isnot [bool] -or
      ($null -ne $t.blockInheritance -and
      $t.blockInheritance -isnot [bool]) -or
      ($known[$t.id].kind -eq 'Site' -and
      $null -ne $t.blockInheritance) -or
      $t.links -isnot [array] -or
      $t.links.Count -gt 500){
      throw 'Invalid target evidence.'
  };
  $seen[$t.id]=1;
  $links=@{
      }
  foreach($l in $t.links){
      Assert-GPKeys $l @('gpoId',
          'order',
          'enabled',
          'enforced');
      if(-not(Test-GPGuid $l.gpoId) -or
          $links.ContainsKey($l.gpoId) -or
          ($null -ne $l.order -and
          -not(Test-GPInt $l.order 1 500)) -or
          ($null -ne $l.enabled -and
          $l.enabled -isnot [bool]) -or
          ($null -ne $l.enforced -and
          $l.enforced -isnot [bool])){
          throw 'Invalid link.'
      };
      $links[$l.gpoId]=1
  }
 }
 $x
}
function New-GPD($status,$code,$risk,$en,$pt){@{status=$status;code=$code;severity=$risk;en=$en;pt=$pt}}
function New-GPRow($id,$subject,$type,$control,$observed,$expected,$d,$x,$guid,$target,$sid,$order,$enabled,$enforced){
 [pscustomobject][ordered]@{
     id=$id;
     module='gpo-audit';
     subject=$subject;
     status=$d.status;
     severity=$d.severity;
     detailEn="code=$($d.code); control=$control; observed=$observed; baseline=$expected; GPO=$guid; target=$target; SID=$sid; order=$order; enabled=$enabled; enforced=$enforced";
     detailPt="codigo=$($d.code); controle=$control; observado=$observed; referencia=$expected; GPO=$guid; destino=$target; SID=$sid; ordem=$order; habilitado=$enabled; enforced=$enforced";
     recommendationEn=$d.en;
     recommendationPt=$d.pt;
     code=$d.code;
     rowType=$type;
     control=$control;
     observed=$observed;
     baseline=$expected;
     gpoId=$guid;
     targetId=$target;
     trusteeSid=$sid;
     linkOrder=$order;
     linkEnabled=$enabled;
     linkEnforced=$enforced;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc;
     server=$x.server
 }
}
function Get-GPAuditFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
 $capture=Convert-GPDate $Snapshot.capturedUtc;$scope=$false
 if($Policy.mode -eq 'Fixture'){$asOf=Convert-GPDate $Policy.fixtureAsOfUtc;$scope=$Snapshot.domain -eq $Policy.domain -and $Snapshot.server -eq $Policy.server -and $capture -le $asOf -and ($asOf-$capture).TotalHours -le $Policy.maxSnapshotAgeHours}
 $unknown=New-GPD Unknown EVIDENCE_UNVERIFIED Medium 'Reconcile authoritative evidence; do not change GPO.' 'Conciliar evidência autorizada; não alterar GPO.'
 $pass=New-GPD Pass CONTROL_MATCH Low 'Retain observed evidence; not proof of endpoint application.' 'Manter evidência observada; não prova aplicação no endpoint.'
 $catalog=$scope -and $Snapshot.gpoInventoryComplete;$gm=@{};$pm=@{};$tm=@{};$linkIndex=@{}
 foreach($g in $Snapshot.gpos){$gm[$g.id]=$g};foreach($g in $Policy.gpos){$pm[$g.id]=$g};foreach($t in $Snapshot.targets){$tm[$t.id]=$t}
 # Global absence requires attested complete coverage including sites and external scope, plus all enumerated targets.
 $allLinks=$scope -and
     $Snapshot.allLinksComplete -and
     @($Policy.targets|Where-Object kind -eq Domain).Count -eq 1 -and
     @($Policy.targets|Where-Object kind -eq Site).Count -gt 0 -and
     $Snapshot.targets.Count -eq $Policy.targets.Count -and
     -not @($Snapshot.targets|Where-Object {
     -not $_.linksComplete -or
         @($_.links|Where-Object {
         $null -eq $_.enabled
     }).Count -gt 0
 }).Count
 foreach($t in $Snapshot.targets){if($t.linksComplete){foreach($l in $t.links){if(-not $linkIndex.ContainsKey($l.gpoId)){$linkIndex[$l.gpoId]=[System.Collections.Generic.List[object]]::new()};$linkIndex[$l.gpoId].Add($l)}}}
 $d=if($catalog){$pass}else{$unknown};New-GPRow 'GPO-CATALOG' INVENTORY Coverage Catalog $Snapshot.gpoInventoryComplete True $d $Snapshot $null $null $null $null $null $null
 $d=if($allLinks){$pass}else{$unknown};New-GPRow 'GPO-LINK-COVERAGE' INVENTORY Coverage Links $Snapshot.allLinksComplete True $d $Snapshot $null $null $null $null $null $null
 foreach($id in @($pm.Keys + $gm.Keys|Sort-Object -Unique)){
  $g=if($gm.ContainsKey($id)){$gm[$id]};$p=if($pm.ContainsKey($id)){$pm[$id]};$name=if($g){$g.name}else{$id}
  $valid=$catalog -and $g;$governed=$valid -and $p
  $d=$unknown
  if($catalog){
   if(-not $g){$d=New-GPD Fail EXPECTED_GPO_MISSING High 'Confirm approved inventory and restore only through approved change.' 'Confirmar inventário aprovado e restaurar somente via mudança aprovada.'}
   elseif(-not $p){$d=New-GPD Fail GPO_NOT_IN_APPROVED_BASELINE Medium 'Confirm owner and intended policy baseline.' 'Confirmar responsável e linha de base pretendida.'}
   else{$d=$pass}
  }
  New-GPRow "$id-INVENTORY" $name GPO Inventory $(if($g){'Observed'}else{'Missing'}) 'Approved catalog' $d $Snapshot $id $null $null $null $null $null
  if(-not $g){continue}
  $links=@(if($linkIndex.ContainsKey($id)){$linkIndex[$id]});$active=@($links|Where-Object enabled -eq $true).Count
  $d=$unknown
  if($governed){
   if(-not $p.requireActive){$d=New-GPD NotApplicable ACTIVE_LINK_NOT_REQUIRED Low 'Retain documented staging or exception.' 'Manter documentação de preparação ou exceção.'}
   elseif($active -gt 0){$d=New-GPD Pass ENABLED_LINK_OBSERVED Low 'Review filtering and actual resultant policy separately.' 'Revisar filtros e política resultante efetiva separadamente.'}
   elseif($allLinks){
       $d=if($links.Count -eq 0){
           New-GPD Fail UNLINKED_GPO Medium 'Validate purpose and dependencies before retiring or linking.' 'Validar finalidade e dependências antes de retirar ou vincular.'
       }else{
           New-GPD Fail NO_ENABLED_LINK Medium 'Review disabled links with owner.' 'Revisar vínculos desabilitados com responsável.'
       }
   }
  }
  New-GPRow "$id-LINKS" $name GPO Links "observed=$($links.Count); enabled=$active" 'Active link where required' $d $Snapshot $id $null $null $null $null $null
  $d=$unknown
  if($governed -and $g.status -ne 'Unknown'){
   if(-not $p.requireActive){$d=New-GPD NotApplicable ACTIVITY_NOT_REQUIRED Low 'Review intended staging status.' 'Revisar estado de preparação pretendido.'}
   elseif($g.status -eq 'AllSettingsDisabled'){$d=New-GPD Fail GPO_DISABLED High 'Confirm configuration intent and impact before enabling.' 'Confirmar intenção e impacto antes de habilitar.'}
   elseif($g.status -eq 'ComputerSettingsDisabled' -and $p.settings.Count -gt 0){$d=New-GPD Fail REQUIRED_COMPUTER_SETTINGS_DISABLED High 'Review disabled computer section against required settings.' 'Revisar seção de computador desabilitada frente aos controles exigidos.'}
   elseif($g.status -in @('UserSettingsDisabled','ComputerSettingsDisabled')){$d=New-GPD NotApplicable PARTIAL_GPO_DISABLED Low 'Review intentional section disablement; not necessarily a defect.' 'Revisar desativação parcial intencional; não necessariamente falha.'}
   else{$d=$pass}
  }
  New-GPRow "$id-STATUS" $name GPO Status $g.status 'Enabled where required' $d $Snapshot $id $null $null $null $null $null
  $d=$unknown
  if($governed -and $g.contentComplete){
   if(($g.computerCount+$g.userCount) -gt 0){$d=$pass}
   elseif($p.allowEmpty){$d=New-GPD NotApplicable EMPTY_GPO_APPROVED Low 'Document approved placeholder.' 'Documentar GPO reservada aprovada.'}
   else{$d=New-GPD Fail EMPTY_GPO Medium 'Validate complete content evidence; review purpose and dependencies.' 'Validar evidência de conteúdo completa; revisar finalidade e dependências.'}
  }
  New-GPRow "$id-CONTENT" $name GPO Content "computer=$($g.computerCount); user=$($g.userCount); complete=$($g.contentComplete)" 'Nonempty unless approved' $d $Snapshot $id $null $null $null $null $null
  $d=$unknown;$reviewAge=$null;$modifiedAge=$null
  if($g.modifiedUtc){$modifiedAge=[math]::Floor(($capture-(Convert-GPDate $g.modifiedUtc)).TotalDays)}
  if($g.reviewedUtc){$reviewAge=[math]::Floor(($capture-(Convert-GPDate $g.reviewedUtc)).TotalDays)}
  if($governed -and $Snapshot.reviewRegistryComplete){
   if($null -ne $modifiedAge -and $modifiedAge -lt 0 -or $null -ne $reviewAge -and $reviewAge -lt 0){$d=$unknown}
   elseif($null -eq $reviewAge){$d=New-GPD Fail REVIEW_NOT_RECORDED Medium 'Obtain independent governance review evidence.' 'Obter evidência independente de revisão de governança.'}
   elseif($reviewAge -ge $Policy.reviewMaxDays){$d=New-GPD Fail REVIEW_OVERDUE Medium 'Schedule owner recertification; age alone does not justify deletion.' 'Agendar recertificação pelo responsável; idade não justifica exclusão.'}
   elseif($g.modifiedUtc -and (Convert-GPDate $g.modifiedUtc) -gt (Convert-GPDate $g.reviewedUtc)){$d=New-GPD Fail MODIFIED_AFTER_REVIEW Medium 'Revalidate the changed policy against approved baseline.' 'Revalidar política modificada frente à linha de base aprovada.'}
   elseif($g.modifiedUtc){$d=$pass}
  }
  New-GPRow "$id-REVIEW" $name GPO Review "modifiedDays=$modifiedAge; reviewedDays=$reviewAge" "Review within $($Policy.reviewMaxDays) days and after latest modification" $d $Snapshot $id $null $null $null $null $null
  $d=$unknown
  if($governed -and $g.wmiState -ne 'Unknown'){
   if($g.wmiState -eq 'Present' -and -not $p.allowWmi){$d=New-GPD Fail WMI_NOT_APPROVED Medium 'Review WMI filter scope and authorization; do not execute filter.' 'Revisar escopo e autorização do filtro WMI; não executar filtro.'}
   elseif($g.wmiState -eq 'Present'){$d=New-GPD NotApplicable WMI_REVIEW Low 'Validate actual filter logic and applicability separately.' 'Validar lógica e aplicabilidade real do filtro separadamente.'}
   else{$d=$pass}
  }
  New-GPRow "$id-WMI" $name GPO WMI $g.wmiState 'Approved filter only' $d $Snapshot $id $null $null $null $null $null
  $d=$unknown
  if($governed -and $g.permissionsComplete){
   if(@($g.permissions|Where-Object {$null -eq $_.sid -or $_.level -in @('Unknown','GpoCustom')}).Count){$d=$unknown}
   elseif(@($g.permissions|Where-Object {$_.level -eq 'GpoApply' -and $_.sid -in $p.apply}).Count){$d=$pass}
   elseif($p.requireActive){$d=New-GPD Fail NO_APPROVED_APPLY_GRANT High 'Verify read/apply authorization and raw ACL before changing filtering.' 'Verificar autorização de leitura/aplicação e ACL bruta antes de mudar filtro.'}
   else{$d=New-GPD NotApplicable APPLY_NOT_REQUIRED Low 'Review staging access.' 'Revisar acesso de preparação.'}
  }
  New-GPRow "$id-FILTER" $name GPO SecurityFilter "permissionsComplete=$($g.permissionsComplete)" 'Approved apply grant; not effective access' $d $Snapshot $id $null $null $null $null $null
  $i=0
  foreach($a in $g.permissions){
   $i++;$d=$unknown
   if($governed -and $g.permissionsComplete -and $a.sid -and $null -ne $a.inherited -and $a.level -notin @('GpoCustom','Unknown')){
    if($a.level -in @('GpoEdit','GpoEditDeleteModifySecurity')){
     if((Test-GPBroad $a.sid) -or $a.sid -notin $p.editors){$d=New-GPD Fail UNAPPROVED_EDIT_DELEGATION High 'Review delegated edit/delete/security rights and approved least privilege.' 'Revisar direitos delegados de edição/exclusão/segurança e menor privilégio aprovado.'}else{$d=$pass}
    }elseif($a.level -eq 'GpoApply'){
     if($a.sid -notin $p.apply){$d=New-GPD Fail UNAPPROVED_APPLY_GRANT High 'Confirm filtering audience; validate read/apply and deny ACEs separately.' 'Confirmar público do filtro; validar leitura/aplicação e negações separadamente.'}
     else{$d=$pass}
    }else{$d=New-GPD NotApplicable READ_OR_NONE_REVIEW Low 'Read-only or no standard grant; review raw ACL if needed.' 'Leitura ou sem concessão padrão; revisar ACL bruta quando necessário.'}
   }
   New-GPRow ("$id-PERM-{0:D4}" -f $i) $name Permission Delegation "$($a.level); inherited=$($a.inherited)" 'SID-based approved level' $d $Snapshot $id $null $a.sid $null $null $null
  }
  if($p){foreach($k in @($p.settings.Keys|Sort-Object)){
   $s=if($g.settings.Contains($k)){$g.settings[$k]};$d=$unknown
   if($governed -and $s -and $s.state -ne 'Unknown'){
    if($s.state -eq 'NotConfigured'){$d=New-GPD Fail REQUIRED_SETTING_NOT_CONFIGURED High 'Review configured setting against approved GPO baseline; not endpoint state.' 'Revisar configuração frente à linha de base da GPO; não estado do endpoint.'}
    elseif($s.value -ne $p.settings[$k]){$d=New-GPD Fail SETTING_DEVIATION High 'Validate approved configuration and change impact.' 'Validar configuração aprovada e impacto da mudança.'}
    else{$d=$pass}
   }
   New-GPRow "$id-SETTING-$k" $name Setting $k $(if($s){"$($s.state):$($s.value)"}else{'Unknown'}) $p.settings[$k] $d $Snapshot $id $null $null $null $null $null
  }}
 }
 foreach($p in @($Policy.targets|Sort-Object id)){
  $t=if($tm.ContainsKey($p.id)){$tm[$p.id]};$valid=$scope -and $t -and $t.linksComplete
  $d=$unknown
  if($scope -and $t){
   if($p.kind -eq 'Site'){$d=New-GPD NotApplicable SITE_BLOCK_NOT_APPLICABLE Low 'Inspect site link metadata separately.' 'Inspecionar vínculos de site separadamente.'}
   elseif($null -ne $t.blockInheritance){
    if($t.blockInheritance -and -not $p.allowBlockInheritance){$d=New-GPD Fail BLOCK_INHERITANCE_NOT_APPROVED High 'Validate inherited policy impact and enforced links; no effective-result claim.' 'Validar impacto de herança e vínculos enforced; sem afirmar resultado efetivo.'}
    else{$d=$pass}
   }
  }
  New-GPRow "$($p.id)-INHERITANCE" $p.id Target Inheritance $(if($t){$t.blockInheritance}) "allowed=$($p.allowBlockInheritance)" $d $Snapshot $null $p.id $null $null $null $null
  $obs=@{};$req=@{};if($t){foreach($l in $t.links){$obs[$l.gpoId]=$l}}
  foreach($l in $p.links){$req[$l.gpoId]=$l}
  $orderValid=$valid -and -not @($t.links|Where-Object {$null -eq $_.order}).Count -and -not @($t.links|Group-Object order|Where-Object Count -gt 1).Count
  $d=if($orderValid){$pass}else{$unknown}
  New-GPRow "$($p.id)-ORDER" $p.id Target LinkOrder $(if($t){$t.links.Count}) 'Unique observed direct link order' $d $Snapshot $null $p.id $null $null $null $null
  foreach($id in @($obs.Keys + $req.Keys|Sort-Object -Unique)){
   $l=if($obs.ContainsKey($id)){$obs[$id]};$r=if($req.ContainsKey($id)){$req[$id]};$d=$unknown
   if($valid){
    if($r -and -not $l){$d=New-GPD Fail REQUIRED_LINK_MISSING High 'Verify approved link target and change record.' 'Verificar destino aprovado e registro de mudança.'}
    elseif($l -and $catalog -and -not $gm.ContainsKey($id)){$d=New-GPD Fail LINK_GPO_NOT_IN_INVENTORY High 'Verify foreign-domain or missing GPO; do not remove link automatically.' 'Verificar GPO de outro domínio ou ausente; não retirar vínculo automaticamente.'}
    elseif($l -and -not $r){$d=New-GPD Fail LINK_NOT_IN_BASELINE Medium 'Review unexpected link; could be legitimate approved change.' 'Revisar vínculo fora da linha de base; pode ser mudança legítima.'}
    elseif($l -and $r -and $catalog -and $orderValid -and $null -ne $l.enabled -and $null -ne $l.enforced){
     if(-not $l.enabled){$d=New-GPD Fail REQUIRED_LINK_DISABLED High 'Review disabled required link and impact.' 'Revisar vínculo obrigatório desabilitado e impacto.'}
     elseif($l.order -ne $r.order -or
         $l.enforced -ne $r.enforced){
         $d=New-GPD Fail LINK_ORDER_OR_ENFORCEMENT_DEVIATION High 'Validate direct order and enforcement against baseline; do not infer resultant policy.' 'Validar ordem direta e enforced frente à linha de base; não inferir política resultante.'
     }
     else{$d=$pass}
    }
   }
   New-GPRow "$($p.id)-LINK-$id" $p.id Link DirectLink $(if($l){"order=$($l.order); enabled=$($l.enabled); enforced=$($l.enforced)"}) $(if($r){"order=$($r.order); enabled=True; enforced=$($r.enforced)"}) $d $Snapshot $id $p.id $null $(if($l){$l.order}) $(if($l){$l.enabled}) $(if($l){$l.enforced})
  }
 }
}
function Initialize-GPAudit {if(-not $IsWindows){throw 'Windows RSAT GroupPolicy and ActiveDirectory required.'};Import-Module GroupPolicy -ErrorAction Stop;Import-Module ActiveDirectory -ErrorAction Stop}
function Read-GPADDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-GPOCatalog($Domain,$Server){Get-GPO -All -Domain $Domain -Server $Server -ErrorAction Stop}
function Read-GPDirectLinks($Target,$Domain,$Server){Get-GPInheritance -Target $Target -Domain $Domain -Server $Server -ErrorAction Stop}
function Read-GPACL($Id,$Domain,$Server){Get-GPPermission -Guid $Id -All -DomainName $Domain -Server $Server -ErrorAction Stop}
function Read-GPSetting($Id,$Key,$Name,$Domain,$Server){Get-GPRegistryValue -Guid $Id -Key $Key -ValueName $Name -Domain $Domain -Server $Server -ErrorAction Stop}
function Get-GPProp($o,$k){if($o -and $null -ne $o.PSObject.Properties[$k]){$o.$k}}
function Get-GPAuditLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -ne 'AuthorizedLab' -or $Server -cne $Policy.server){throw 'Explicit matching lab authorization required.'}
 Initialize-GPAudit
 $domain=$Policy.domain;$suffix=($domain.Split('.')|ForEach-Object {"DC=$_"}) -join ',';$d=Read-GPADDomain $domain $Server
 if($d.DNSRoot -ne $domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $raw=@(Read-GPOCatalog $domain $Server);if($raw.Count -gt 500){throw 'Catalog limit.'}
 $seen=@{};$pm=@{};foreach($p in $Policy.gpos){$pm[$p.id]=$p}
 $total=0;$gpos=@(foreach($obj in $raw){
  $id=([string](Get-GPProp $obj Id)).ToLowerInvariant()
  if(-not(Test-GPGuid $id) -or $seen.ContainsKey($id)){throw 'Unexpected or duplicate GPO.'};$seen[$id]=1
  $status=[string](Get-GPProp $obj GpoStatus);if($status -notin @('AllSettingsEnabled','AllSettingsDisabled','UserSettingsDisabled','ComputerSettingsDisabled')){$status='Unknown'}
  $modified=$null;$v=Get-GPProp $obj ModificationTime;if($v -is [DateTime] -and $v.Kind -ne [DateTimeKind]::Unspecified){$modified=$v.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")}
  $perms=@();$settings=@{};$wmi='Unknown';if($null -ne (Get-GPProp $obj WmiFilter)){$wmi='Present'}
  # Only approved GPO GUIDs receive detailed queries; no raw reports or arbitrary registry values.
  if($pm.ContainsKey($id)){
   try{
    $entries=@(Read-GPACL $id $domain $Server);if($entries.Count -gt 2000 -or ($total+$entries.Count) -gt 20000){throw 'Permission cap.'};$total+=$entries.Count
    $perms=@(foreach($a in $entries){
     $tr=Get-GPProp $a Trustee;$sid=[string](Get-GPProp $tr Sid);if(-not(Test-GPSid $sid)){$sid=$null}
     $level=[string](Get-GPProp $a Permission);if($level -notin $script:levels){$level='Unknown'}
     $inh=Get-GPProp $a Inherited;if($inh -isnot [bool]){$inh=$null}
     @{sid=$sid;level=$level;inherited=$inh}
    })
   }catch{$perms=@()}
   foreach($k in $pm[$id].settings.Keys){
    $settings[$k]=@{state='Unknown';value=$null}
    try{
     $entry=@(Read-GPSetting $id $script:registry[$k].key $script:registry[$k].name $domain $Server)
     if($entry.Count -eq 1 -and (Get-GPProp $entry[0] PolicyState) -eq 'Set' -and (Get-GPProp $entry[0] ValueName) -eq $script:registry[$k].name -and [string](Get-GPProp $entry[0] Type) -eq 'DWord'){
      $v=Get-GPProp $entry[0] Value;if(Test-GPInt $v 0 4294967295L){$settings[$k]=@{state='Configured';value=$v}}
     }
    }catch{}
   }
  }
  @{id=$id;name=$id;status=$status;modifiedUtc=$modified;reviewedUtc=$null;contentComplete=$false;computerCount=$null;userCount=$null;permissionsComplete=$false;permissions=$perms;wmiState=$wmi;settings=$settings}
 })
 $targets=@(foreach($p in $Policy.targets){
  if($p.kind -eq 'Site'){continue}
  try{
   $v=Read-GPDirectLinks $p.dn $domain $Server
   if((Get-GPProp $v Path) -ne $p.dn){continue}
   $rawLinks=@(Get-GPProp $v GpoLinks);if($rawLinks.Count -gt 500){throw 'Link cap.'}
   $links=@(foreach($l in $rawLinks){
    $id=([string](Get-GPProp $l GpoId)).ToLowerInvariant();if(-not(Test-GPGuid $id)){continue}
    $order=Get-GPProp $l Order;if(-not(Test-GPInt $order 1 500)){$order=$null}
    $enabled=Get-GPProp $l Enabled;if($enabled -isnot [bool]){$enabled=$null}
    $enforced=Get-GPProp $l Enforced;if($enforced -isnot [bool]){$enforced=$null}
    @{gpoId=$id;order=$order;enabled=$enabled;enforced=$enforced}
   })
   $block=[string](Get-GPProp $v GpoInheritanceBlocked);$b=if($block -in @('Yes','True')){$true}elseif($block -in @('No','False')){$false}else{$null}
   @{id=$p.id;dn=$p.dn;linksComplete=$false;blockInheritance=$b;links=$links}
  }catch{continue}
 })
 @{id='LAB-GPO-LOCAL';domain=$domain;server=$Server;capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");gpoInventoryComplete=$false;allLinksComplete=$false;reviewRegistryComplete=$false;gpos=$gpos;targets=$targets}
}
Export-ModuleMember -Function Read-GPAuditPolicy,Read-GPAuditFixture,Get-GPAuditFinding,Get-GPAuditLabSnapshot
