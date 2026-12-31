Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:fields=@('minLength','history','complexity','reversible','minAgeSec','maxAgeSec','lockoutThreshold','lockoutDurationSec','lockoutWindowSec')
$script:limits=@{minLength=255;history=1024;minAgeSec=3153600000L;maxAgeSec=3153600000L;lockoutThreshold=65535;lockoutDurationSec=6048000000L;lockoutWindowSec=6048000000L}
function Assert-PWCKeys($o,[string[]]$keys){
 if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
 foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-PWCInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-PWCGuid($v){$v -is [string] -and $v -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Convert-PWCDate($v){
 if($v -isnot [string] -or $v -cnotmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$'){throw 'UTC timestamp required.'}
 [DateTimeOffset]::ParseExact($v,"yyyy-MM-dd'T'HH:mm:ss'Z'",[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Read-PWCPolicy {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
 $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-PWCKeys $p @('schemaVersion','mode','domain','server','searchBase','fixtureAsOfUtc','maxSnapshotAgeHours','baseline')
 if(-not(Test-PWCInt $p.schemaVersion 1 1) -or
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
 $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 if($p.searchBase -isnot [string] -or -not $p.searchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or $p.searchBase.Substring(0,$p.searchBase.Length-$suffix.Length-1) -notmatch '^OU=LAB-[A-Za-z0-9 _-]+(?:,OU=LAB-[A-Za-z0-9 _-]+)*$'){throw 'Explicit lab OU required.'}
 if($p.mode -eq 'Fixture'){$null=Convert-PWCDate $p.fixtureAsOfUtc}elseif($null -ne $p.fixtureAsOfUtc){throw 'Lab requires current UTC.'}
 if(-not(Test-PWCInt $p.maxSnapshotAgeHours 1 720)){throw 'Invalid snapshot age.'}
 $b=$p.baseline
 Assert-PWCKeys $b @('minLength','minHistory','requireComplexity','minAgeDays','maxAgeDaysLimit','maxLockoutThreshold','minLockoutDurationMinutes','minLockoutWindowMinutes','allowManualUnlock','allowNeverExpiresFlag')
 foreach($k in @('requireComplexity','allowManualUnlock','allowNeverExpiresFlag')){if($b[$k] -isnot [bool]){throw "Invalid baseline: $k"}}
 if(-not(Test-PWCInt $b.minLength 1 255) -or
     -not(Test-PWCInt $b.minHistory 0 24) -or
     -not(Test-PWCInt $b.minAgeDays 0 998) -or
     ($null -ne $b.maxAgeDaysLimit -and
     (-not(Test-PWCInt $b.maxAgeDaysLimit 1 999) -or
     $b.maxAgeDaysLimit -le $b.minAgeDays)) -or
     -not(Test-PWCInt $b.maxLockoutThreshold 1 999) -or
     -not(Test-PWCInt $b.minLockoutDurationMinutes 1 99999) -or
     -not(Test-PWCInt $b.minLockoutWindowMinutes 1 99999)){
     throw 'Invalid baseline limits.'
 }
 $p
}
function Assert-PWCSettings($s){
 Assert-PWCKeys $s $script:fields
 foreach($k in $script:fields){
  $v=$s[$k];if($null -eq $v){continue}
  if($k -in @('complexity','reversible')){if($v -isnot [bool]){throw "Invalid setting $k"}}
  elseif(-not(Test-PWCInt $v 0 $script:limits[$k])){throw "Invalid setting $k"}
 }
}
function Read-PWCFixture {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][System.Collections.IDictionary]$Policy)
 if($Policy.mode -ne 'Fixture'){throw 'Fixture policy required.'}
 $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable -DateKind String
 Assert-PWCKeys $x @('id','domain','server','searchBase','capturedUtc','policyInventoryComplete','accountInventoryComplete','domainPolicy','psos','accounts')
 if($x.id -isnot [string] -or
     $x.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
     $x.domain -cne $Policy.domain -or
     $x.server -cne $Policy.server -or
     $x.searchBase -cne $Policy.searchBase -or
     $x.policyInventoryComplete -isnot [bool] -or
     $x.accountInventoryComplete -isnot [bool] -or
     $x.psos -isnot [array] -or
     $x.psos.Count -gt 200 -or
     $x.accounts -isnot [array] -or
     $x.accounts.Count -gt 20000){
     throw 'Invalid snapshot.'
 }
 $null=Convert-PWCDate $x.capturedUtc
 if($null -ne $x.domainPolicy){Assert-PWCSettings $x.domainPolicy}
 $seen=@{}
 foreach($pso in $x.psos){
  Assert-PWCKeys $pso @('id','precedence','settings')
  if($pso.id -isnot [string] -or $pso.id -cnotmatch '^LAB-PSO-[A-Z0-9-]{1,70}$' -or $seen.ContainsKey($pso.id) -or -not(Test-PWCInt $pso.precedence 1 2147483647)){throw 'Invalid PSO.'}
  $seen[$pso.id]=1;Assert-PWCSettings $pso.settings
 }
 $ids=@{};$guids=@{}
 foreach($a in $x.accounts){
  Assert-PWCKeys $a @('id','guid','name','complete','enabled','passwordNotRequired','passwordNeverExpires','reversible','smartcardRequired','pwdLastSet','resultSource','psoId')
  if($a.id -isnot [string] -or
      $a.id -cnotmatch '^LAB-PW-[A-Z0-9-]{1,70}$' -or
      $ids.ContainsKey($a.id) -or
      -not(Test-PWCGuid $a.guid) -or
      $guids.ContainsKey($a.guid) -or
      $a.name -isnot [string] -or
      $a.name -cnotmatch '^LAB-[A-Z0-9-]{1,100}$' -or
      $a.complete -isnot [bool] -or
      ($null -ne $a.pwdLastSet -and
      -not(Test-PWCInt $a.pwdLastSet 0 2650467743999999999L)) -or
      $a.resultSource -cnotin @('Default',
      'PSO',
      'Unknown') -or
      ($a.resultSource -eq 'PSO' -and
      ($a.psoId -isnot [string] -or
      $a.psoId -cnotmatch '^LAB-PSO-[A-Z0-9-]{1,70}$')) -or
      ($a.resultSource -ne 'PSO' -and
      $null -ne $a.psoId)){
      throw 'Invalid account.'
  }
  foreach($k in @('enabled','passwordNotRequired','passwordNeverExpires','reversible','smartcardRequired')){if($null -ne $a[$k] -and $a[$k] -isnot [bool]){throw 'Invalid account flag.'}}
  $ids[$a.id]=1;$guids[$a.guid]=1
 }
 $x
}
function New-PWCDecision($status,$code,$risk,$en,$pt){@{status=$status;code=$code;severity=$risk;en=$en;pt=$pt}}
function Get-PWCSettingDecision($k,$s,$b,$scope){
 $unknown=New-PWCDecision Unknown SETTING_UNVERIFIED Medium 'Collect authoritative policy evidence.' 'Coletar evidência autorizada da política.'
 if(-not $scope -or -not $s -or $null -eq $s[$k]){return $unknown}
 $v=$s[$k];$ok=$false;$risk='High'
 switch($k){
  minLength {$ok=$v -ge $b.minLength}
  history {$ok=$v -ge $b.minHistory;$risk='Medium'}
  complexity {if(-not $b.requireComplexity){return (New-PWCDecision NotApplicable COMPLEXITY_NOT_REQUIRED Low 'Review alternative approved controls.' 'Revisar controles alternativos aprovados.')};$ok=$v}
  reversible {$ok=-not $v}
  minAgeSec {$ok=$v -ge ($b.minAgeDays*86400L);$risk='Medium'}
  maxAgeSec {
   if($null -ne $s.minAgeSec -and $v -gt 0 -and $s.minAgeSec -ge $v){return (New-PWCDecision Fail AGE_POLICY_INCONSISTENT High 'Review minimum and maximum age consistency.' 'Revisar consistência das idades mínima e máxima.')}
   if($null -eq $s.minAgeSec -and $v -gt 0){return $unknown}
   if($null -eq $b.maxAgeDaysLimit){return (New-PWCDecision NotApplicable ROTATION_LIMIT_NOT_DEFINED Low 'Record configured age; validate modern mitigations and approved lifecycle policy.' 'Registrar idade configurada; validar mitigadores modernos e política aprovada.')}
   $ok=$v -gt 0 -and $v -le ($b.maxAgeDaysLimit*86400L)
  }
  lockoutThreshold {$ok=$v -gt 0 -and $v -le $b.maxLockoutThreshold}
  lockoutDurationSec {
   if($null -eq $s.lockoutThreshold){return $unknown}
   if($s.lockoutThreshold -eq 0){return (New-PWCDecision NotApplicable LOCKOUT_DISABLED Low 'Review threshold separately.' 'Revisar limiar de bloqueio separadamente.')}
   if($v -eq 0){$ok=$b.allowManualUnlock}
   else{
    if($null -eq $s.lockoutWindowSec){return $unknown}
    $ok=$v -ge ($b.minLockoutDurationMinutes*60L) -and $v -ge $s.lockoutWindowSec
   }
  }
  lockoutWindowSec {
   if($null -eq $s.lockoutThreshold){return $unknown}
   if($s.lockoutThreshold -eq 0){return (New-PWCDecision NotApplicable LOCKOUT_DISABLED Low 'Review threshold separately.' 'Revisar limiar de bloqueio separadamente.')}
   $ok=$v -ge ($b.minLockoutWindowMinutes*60L)
  }
 }
 if($ok){New-PWCDecision Pass SETTING_MATCH Low 'Retain evidence; verify actual enforcement separately.' 'Manter evidência; verificar aplicação efetiva separadamente.'}
 else{New-PWCDecision Fail SETTING_DEVIATION $risk 'Review deviation, compensating controls, operational impact and approved baseline.' 'Revisar desvio, controles compensatórios, impacto operacional e linha de base aprovada.'}
}
function New-PWCRow($id,$subject,$rowType,$control,$value,$expected,$d,$x,$a,$source,$policyId,$ageSeconds){
 $enabled=if($a){$a.enabled};$guid=if($a){$a.guid};$name=if($a){$a.name};$last=if($a){$a.pwdLastSet};$smart=if($a){$a.smartcardRequired}
 [pscustomobject][ordered]@{
     id=$id;
     module='password-compliance';
     subject=$subject;
     status=$d.status;
     severity=$d.severity;
     detailEn="code=$($d.code); control=$control; observed=$value; baseline=$expected; policySource=$source; policyId=$policyId; GUID=$guid; enabled=$enabled; pwdLastSet=$last; ageSeconds=$ageSeconds; smartcardRequired=$smart";
     detailPt="codigo=$($d.code); controle=$control; observado=$value; referencia=$expected; fontePolitica=$source; idPolitica=$policyId; GUID=$guid; ativa=$enabled; pwdLastSet=$last; idadeSegundos=$ageSeconds; smartcardObrigatorio=$smart";
     recommendationEn=$d.en;
     recommendationPt=$d.pt;
     code=$d.code;
     rowType=$rowType;
     control=$control;
     observed=$value;
     baseline=$expected;
     policySource=$source;
     policyId=$policyId;
     accountGuid=$guid;
     accountName=$name;
     enabled=$enabled;
     smartcardRequired=$smart;
     pwdLastSet=$last;
     passwordAgeSeconds=$ageSeconds;
     snapshotId=$x.id;
     capturedUtc=$x.capturedUtc;
     server=$x.server
 }
}
function Get-PWCExpected($k,$b){
 switch($k){
  minLength {"at least $($b.minLength)"}
  history {"at least $($b.minHistory)"}
  complexity {"required=$($b.requireComplexity)"}
  reversible {'False'}
  minAgeSec {"at least $($b.minAgeDays*86400L) seconds"}
  maxAgeSec {if($null -eq $b.maxAgeDaysLimit){'No mandatory rotation limit'}else{"1..$($b.maxAgeDaysLimit*86400L) seconds"}}
  lockoutThreshold {"1..$($b.maxLockoutThreshold)"}
  lockoutDurationSec {"at least $($b.minLockoutDurationMinutes*60L) seconds and reset window; manual unlock allowed=$($b.allowManualUnlock)"}
  lockoutWindowSec {"at least $($b.minLockoutWindowMinutes*60L) seconds"}
 }
}
function Get-PWCFinding {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
 $b=$Policy.baseline;$captured=Convert-PWCDate $Snapshot.capturedUtc;$scope=$false
 if($Policy.mode -eq 'Fixture'){
  $asOf=Convert-PWCDate $Policy.fixtureAsOfUtc
  $scope=$Snapshot.domain -eq $Policy.domain -and $Snapshot.server -eq $Policy.server -and $Snapshot.searchBase -eq $Policy.searchBase -and $captured -le $asOf -and ($asOf-$captured).TotalHours -le $Policy.maxSnapshotAgeHours
 }
 $psos=@{};foreach($pso in $Snapshot.psos){$psos[$pso.id]=$pso.settings}
 $pScope=$scope -and $Snapshot.policyInventoryComplete
 $aScope=$scope -and $Snapshot.accountInventoryComplete
 $unknown=New-PWCDecision Unknown EVIDENCE_UNVERIFIED Medium 'Reconcile scope and metadata; no account change.' 'Conciliar escopo e metadados; sem alteração de conta.'
 $pInv=if($pScope -and $Snapshot.domainPolicy){New-PWCDecision Pass POLICY_INVENTORY_RECORDED Low 'Retain authoritative scope evidence.' 'Manter evidência de escopo autorizada.'}else{$unknown}
 $aInv=if($aScope -and $Snapshot.accounts.Count -gt 0){New-PWCDecision Pass ACCOUNT_INVENTORY_RECORDED Low 'Retain scope evidence; not proof of password strength.' 'Manter evidência de escopo; não comprova força de senha.'}else{$unknown}
 New-PWCRow PWC-POLICY-INVENTORY INVENTORY Coverage PolicyInventory $Snapshot.policyInventoryComplete True $pInv $Snapshot $null None $null $null
 New-PWCRow PWC-ACCOUNT-INVENTORY INVENTORY Coverage AccountInventory $Snapshot.accountInventoryComplete True $aInv $Snapshot $null None $null $null
 $policies=@(@{id='DOMAIN';source='Default';settings=$Snapshot.domainPolicy})+@($Snapshot.psos|Sort-Object id|ForEach-Object {@{id=$_.id;source='PSO';settings=$_.settings}})
 foreach($p in $policies){
  foreach($k in $script:fields){
   $v=if($p.settings){$p.settings[$k]};$d=Get-PWCSettingDecision $k $p.settings $b $pScope
   New-PWCRow "$($p.id)-$k" $p.id Policy $k $v (Get-PWCExpected $k $b) $d $Snapshot $null $p.source $p.id $null
  }
 }
 foreach($a in @($Snapshot.accounts|Sort-Object id)){
  $valid=$aScope -and $a.complete
  $effective=$null;$source='Unknown';$pId=$null
  if($valid -and $pScope){
   if($a.resultSource -eq 'Default' -and $Snapshot.domainPolicy){$effective=$Snapshot.domainPolicy;$source='Default';$pId='DOMAIN'}
   elseif($a.resultSource -eq 'PSO' -and $psos.ContainsKey($a.psoId)){$effective=$psos[$a.psoId];$source='PSO';$pId=$a.psoId}
  }
  $d=if($effective){New-PWCDecision Pass RESULTANT_POLICY_RESOLVED Low 'Review the resultant policy controls; no membership inference.' 'Revisar controles da política resultante; sem inferir associação.'}else{$unknown}
  New-PWCRow "$($a.id)-RESULT" $a.id Account ResultantPolicy $a.resultSource 'Authoritative resultant evidence' $d $Snapshot $a $source $pId $null
  $d=$unknown;$failed=@();$missing=@()
  if($effective){
   foreach($k in $script:fields){
    $decision=Get-PWCSettingDecision $k $effective $b $true
    if($decision.status -eq 'Fail'){$failed+=$k}
    elseif($decision.status -eq 'Unknown'){$missing+=$k}
   }
   if($failed.Count){$d=New-PWCDecision Fail RESULTANT_POLICY_DEVIATION High 'Review linked policy controls and approved mitigation; do not change the policy automatically.' 'Revisar controles da política vinculada e mitigação aprovada; não alterar a política automaticamente.'}
   elseif($missing.Count){$d=$unknown}
   else{$d=New-PWCDecision Pass RESULTANT_POLICY_BASELINE_MATCH Low 'Policy settings match evaluated baseline; not proof of enforcement or password quality.' 'Configurações correspondem à linha de base avaliada; não comprovam aplicação ou qualidade da senha.'}
  }
  New-PWCRow "$($a.id)-BASELINE" $a.id Account ResultantBaseline "failed=$($failed -join ','); unknown=$($missing -join ',')" 'No observed policy deviations; complete evidence' $d $Snapshot $a $source $pId $null
  foreach($k in @('passwordNotRequired','passwordNeverExpires','reversible')){
   $v=$a[$k];$d=$unknown
   if($valid -and $null -ne $a.enabled -and $null -ne $v){
    if(-not $v){$d=New-PWCDecision Pass FLAG_NOT_SET Low 'Retain metadata evidence.' 'Manter evidência de metadados.'}
    elseif($k -eq 'passwordNeverExpires' -and $b.allowNeverExpiresFlag){$d=New-PWCDecision NotApplicable NONEXPIRY_FLAG_ALLOWED Low 'Confirm approved exception and compensating controls; record separately.' 'Confirmar exceção aprovada e controles compensatórios; registrar separadamente.'}
    else{
     $risk=if($a.enabled){'High'}else{'Medium'}
     $code=switch($k){passwordNotRequired{'PASSWORD_NOT_REQUIRED_FLAG'}passwordNeverExpires{'PASSWORD_NEVER_EXPIRES_FLAG'}reversible{'REVERSIBLE_ACCOUNT_FLAG'}}
     $d=New-PWCDecision Fail $code $risk 'Review account purpose and approved configuration; flag does not establish password content.' 'Revisar finalidade e configuração aprovada; atributo não comprova conteúdo de senha.'
    }
   }
   New-PWCRow "$($a.id)-$k" $a.id Account $k $v 'False (unless expressly allowed by policy)' $d $Snapshot $a $source $pId $null
  }
  $d=$unknown;$age=$null;$expected='Resultant maximum age where configured'
  if($valid -and $null -ne $a.enabled){
   if(-not $a.enabled){$d=New-PWCDecision NotApplicable DISABLED_AGE_REVIEW Low 'Review residual access separately.' 'Revisar acesso residual separadamente.'}
   elseif($null -eq $a.pwdLastSet -or $null -eq $a.passwordNeverExpires -or $null -eq $a.smartcardRequired){$d=$unknown}
   elseif($a.pwdLastSet -eq 0){
    if($a.passwordNeverExpires){$d=New-PWCDecision Unknown CONFLICTING_PASSWORD_FLAGS Medium 'Verify zero pwdLastSet and non-expiry conflict.' 'Verificar conflito entre pwdLastSet zero e não expiração.'}
    else{$d=New-PWCDecision NotApplicable CHANGE_AT_NEXT_LOGON Low 'Validate onboarding or reset workflow; zero is not proof of no password.' 'Validar fluxo de admissão ou redefinição; zero não prova ausência de senha.'}
   }else{
    try{$last=[DateTimeOffset]::new([DateTime]::FromFileTimeUtc($a.pwdLastSet));if($last -gt $captured){$d=New-PWCDecision Unknown FUTURE_PWD_TIMESTAMP Medium 'Verify timestamp and clock.' 'Verificar data e relógio.'}
     else{
      $age=[math]::Floor(($captured-$last).TotalSeconds)
      if($a.passwordNeverExpires){$d=New-PWCDecision NotApplicable NONEXPIRY_FLAG_AGE Low 'Review account non-expiry flag separately.' 'Revisar atributo de não expiração separadamente.'}
      elseif($a.smartcardRequired){$d=New-PWCDecision Unknown SMARTCARD_AGE_REVIEW Medium 'Validate smartcard-specific lifecycle and enforcement.' 'Validar ciclo de vida e aplicação específicos de smartcard.'}
      elseif($effective -and $null -ne $effective.maxAgeSec -and ($effective.maxAgeSec -eq 0 -or ($null -ne $effective.minAgeSec -and $effective.minAgeSec -lt $effective.maxAgeSec))){
       $expected="$($effective.maxAgeSec) seconds (0=no configured expiration)"
       if($effective.maxAgeSec -eq 0){$d=New-PWCDecision NotApplicable NO_CONFIGURED_EXPIRATION Low 'Record age; verify modern mitigations and approved policy.' 'Registrar idade; validar mitigadores modernos e política aprovada.'}
       elseif($age -ge $effective.maxAgeSec){$d=New-PWCDecision Fail PASSWORD_AGE_AT_OR_OVER_LIMIT High 'Verify computed expiration, replication and approved lifecycle; no forced reset.' 'Verificar expiração calculada, replicação e ciclo de vida aprovado; sem redefinição forçada.'}
       else{$d=New-PWCDecision Pass AGE_WITHIN_CONFIGURED_LIMIT Low 'Retain timestamp; not proof of password quality.' 'Manter data; não comprova qualidade da senha.'}
      }
     }
    }catch{$d=$unknown}
   }
  }
  New-PWCRow "$($a.id)-AGE" $a.id Account PasswordAge $age $expected $d $Snapshot $a $source $pId $age
 }
}
function Initialize-PWCAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-PWCDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-PWCOU($SearchBase,$Server){Get-ADOrganizationalUnit -Identity $SearchBase -Server $Server -ErrorAction Stop}
function Read-PWCDefault($Domain,$Server){Get-ADDefaultDomainPasswordPolicy -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-PWCPSOs($Server){Get-ADFineGrainedPasswordPolicy -Filter * -Server $Server -ResultSetSize 201 -ErrorAction Stop}
function Read-PWCUsers($SearchBase,
    $Server){
    Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties pwdLastSet,PasswordNotRequired,PasswordNeverExpires,AllowReversiblePasswordEncryption,SmartcardLogonRequired,msDS-ResultantPSO -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop
}
function Get-PWCProperty($o,$key){if($o -and $null -ne $o.PSObject.Properties[$key]){$o.$key}}
function Convert-PWCObservedPolicy($o){
 if(-not $o){return $null}
 $s=@{}
 $map=@{
     minLength='MinPasswordLength';
     history='PasswordHistoryCount';
     complexity='ComplexityEnabled';
     reversible='ReversibleEncryptionEnabled';
     minAgeSec='MinPasswordAge';
     maxAgeSec='MaxPasswordAge';
     lockoutThreshold='LockoutThreshold';
     lockoutDurationSec='LockoutDuration';
     lockoutWindowSec='LockoutObservationWindow'
 }
 foreach($k in $script:fields){
  $v=Get-PWCProperty $o $map[$k];$s[$k]=$null
  if($k -in @('complexity','reversible')){if($v -is [bool]){$s[$k]=$v}}
  elseif($k -like '*Sec'){if($v -is [TimeSpan] -and $v.TotalSeconds -ge 0 -and $v.TotalSeconds -le $script:limits[$k] -and $v.TotalSeconds -eq [math]::Floor($v.TotalSeconds)){$s[$k]=[long]$v.TotalSeconds}}
  elseif(Test-PWCInt $v 0 $script:limits[$k]){$s[$k]=[long]$v}
 }
 $s
}
function Get-PWCLabSnapshot {
 [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
 if(-not $AuthorizeLabRead -or $Policy.mode -ne 'AuthorizedLab' -or $Server -cne $Policy.server -or $SearchBase -cne $Policy.searchBase){throw 'Explicit matching lab scope and authorization required.'}
 Initialize-PWCAD
 $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
 $d=Read-PWCDomain $Policy.domain $Server
 if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
 $ou=Read-PWCOU $SearchBase $Server
 if($ou.DistinguishedName -ne $SearchBase){throw 'Returned OU differs.'}
 $default=$null;$psos=@();$psoMap=@{};$users=@()
 try{$default=Convert-PWCObservedPolicy (Read-PWCDefault $Policy.domain $Server)}catch{}
 try{
  $raw=@(Read-PWCPSOs $Server);if($raw.Count -gt 200){throw 'PSO limit.'}
  $psos=@(foreach($p in $raw){
   $guid=[string](Get-PWCProperty $p ObjectGUID);$dn=[string](Get-PWCProperty $p DistinguishedName);$precedence=Get-PWCProperty $p Precedence
   if(-not(Test-PWCGuid $guid) -or -not $dn.EndsWith(",CN=Password Settings Container,CN=System,$suffix",[StringComparison]::OrdinalIgnoreCase) -or $psoMap.ContainsKey($dn) -or $guid -in $psoMap.Values -or -not(Test-PWCInt $precedence 1 2147483647)){throw 'Unexpected PSO.'}
   $psoMap[$dn]=$guid;@{id=$guid;precedence=$precedence;settings=(Convert-PWCObservedPolicy $p)}
  })
 }catch{$psos=@();$psoMap=@{}}
 $users=@(Read-PWCUsers $SearchBase $Server);if($users.Count -gt 20000){throw 'Account limit.'}
 $seen=@{};$accounts=@(foreach($u in $users){
  $guid=[string](Get-PWCProperty $u ObjectGUID);$dn=[string](Get-PWCProperty $u DistinguishedName)
  if(-not(Test-PWCGuid $guid) -or $seen.ContainsKey($guid) -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Unexpected scoped account.'};$seen[$guid]=1
  $a=@{id=$guid;guid=$guid;name=$guid;complete=$false;resultSource='Unknown';psoId=$null;pwdLastSet=$null}
  $map=@{enabled='Enabled';passwordNotRequired='PasswordNotRequired';passwordNeverExpires='PasswordNeverExpires';reversible='AllowReversiblePasswordEncryption';smartcardRequired='SmartcardLogonRequired'}
  foreach($k in $map.Keys){$v=Get-PWCProperty $u $map[$k];$a[$k]=if($v -is [bool]){$v}else{$null}}
  $v=Get-PWCProperty $u pwdLastSet;if(Test-PWCInt $v 0 2650467743999999999L){$a.pwdLastSet=[long]$v}
  $r=Get-PWCProperty $u 'msDS-ResultantPSO';if($r -is [string] -and $psoMap.ContainsKey($r)){$a.resultSource='PSO';$a.psoId=$psoMap[$r]}
  $a
 })
 @{id='LAB-PWC-LOCAL';domain=$Policy.domain;server=$Server;searchBase=$SearchBase;capturedUtc=[DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'");policyInventoryComplete=$false;accountInventoryComplete=$false;domainPolicy=$default;psos=$psos;accounts=$accounts}
}
Export-ModuleMember -Function Read-PWCPolicy,Read-PWCFixture,Get-PWCFinding,Get-PWCLabSnapshot
