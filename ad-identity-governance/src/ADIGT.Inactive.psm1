Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-IAKeys($o,[string[]]$keys){
    if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
    foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-IAInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-IAGuid($v){$v -is [string] -and $v -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Convert-IADate($v){
    if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}$'){throw 'Expected UTC date YYYY-MM-DD.'}
    [DateTimeOffset]::ParseExact($v,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)
}
function Test-IAFileTime($v){$null -eq $v -or (Test-IAInt $v 0 2650467743999999999)}
function Read-IAPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-IAKeys $p @('schemaVersion','mode','domain','thresholdDays','lagDays','newAccountGraceDays','fixtureAsOfDate','exceptions')
    if(-not(Test-IAInt $p.schemaVersion 1 1) -or
        $p.mode -cnotin @('Fixture',
        'AuthorizedLab') -or
        $p.domain -isnot [string] -or
        $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
        (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com'))){
        throw 'Invalid policy scope.'
    }
    if($p.thresholdDays -isnot [array] -or $p.thresholdDays.Count -ne 4){throw 'Four ascending thresholds required.'}
    $prev=0;foreach($n in $p.thresholdDays){if(-not(Test-IAInt $n 1 3650) -or $n -le $prev){throw 'Invalid thresholds.'};$prev=$n}
    if(-not(Test-IAInt $p.lagDays 0 365) -or -not(Test-IAInt $p.newAccountGraceDays 0 365)){throw 'Invalid lag/grace.'}
    if($p.mode -eq 'Fixture'){$null=Convert-IADate $p.fixtureAsOfDate}else{if($null -ne $p.fixtureAsOfDate){throw 'Lab reference must be current UTC.'}}
    if($p.exceptions -isnot [array] -or $p.exceptions.Count -gt 10000){throw 'Invalid exception catalog.'}
    $ids=@{};foreach($e in $p.exceptions){
        Assert-IAKeys $e @('guid','owner','reason','approved','expiresDate')
        if(-not(Test-IAGuid $e.guid) -or
            $ids.ContainsKey($e.guid) -or
            $e.approved -isnot [bool] -or
            $e.owner -isnot [string] -or
            [string]::IsNullOrWhiteSpace($e.owner) -or
            $e.owner.Length -gt 120 -or
            $e.reason -isnot [string] -or
            [string]::IsNullOrWhiteSpace($e.reason) -or
            $e.reason.Length -gt 300){
            throw 'Invalid exception.'
        }
        if($p.mode -eq 'Fixture' -and ($e.owner -cnotmatch '^LAB-[A-Z0-9-]+$' -or $e.reason -cnotmatch '^LAB-[A-Z0-9-]+$')){throw 'Synthetic exception required.'}
        $null=Convert-IADate $e.expiresDate;$ids[$e.guid]=1
    }
    $p
}
function Read-IAFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-IAKeys $x @('inventoryComplete','accounts')
    if($x.inventoryComplete -isnot [bool] -or $x.accounts -isnot [array] -or $x.accounts.Count -gt 20000){throw 'Invalid inventory.'}
    $ids=@{};$guids=@{}
    foreach($a in $x.accounts){
        Assert-IAKeys $a @('id','guid','name','enabled','createdFileTime','logonFileTime','logonRead','complete')
        if($a.id -isnot [string] -or
            $a.id -cnotmatch '^LAB-I\d{3,8}$' -or
            $ids.ContainsKey($a.id) -or
            -not(Test-IAGuid $a.guid) -or
            $guids.ContainsKey($a.guid) -or
            $a.name -isnot [string] -or
            $a.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            ($null -ne $a.enabled -and
            $a.enabled -isnot [bool]) -or
            -not(Test-IAFileTime $a.createdFileTime) -or
            -not(Test-IAFileTime $a.logonFileTime) -or
            $a.logonRead -isnot [bool] -or
            $a.complete -isnot [bool] -or
            (-not $a.logonRead -and
            $null -ne $a.logonFileTime) -or
            ($a.logonRead -and
            $null -eq $a.logonFileTime)){
            throw 'Invalid account.'
        }
        $ids[$a.id]=1;$guids[$a.guid]=1
    }
    $x
}
function New-IAFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){
    [pscustomobject][ordered]@{id=$id;module='inactive-accounts';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}
}
function Get-IAAuditFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow)
    if($Policy.mode -eq 'Fixture'){$AsOf=Convert-IADate $Policy.fixtureAsOfDate}
    $AsOf=$AsOf.ToUniversalTime()
    $exceptions=@{};foreach($e in $Policy.exceptions){$exceptions[$e.guid]=$e}
    if(-not $Snapshot.inventoryComplete -or $Policy.mode -eq 'AuthorizedLab'){
        New-IAFinding 'IA-SCOPE' 'INVENTORY' Unknown Medium 'Inventory completeness is unverified.' 'Completude do inventário não comprovada.' 'Confirm authorized scope and collection coverage.' 'Confirmar escopo autorizado e cobertura da coleta.'
    }elseif($Snapshot.accounts.Count -eq 0){
        New-IAFinding 'IA-SCOPE' 'INVENTORY' NotApplicable Low 'Empty complete synthetic inventory.' 'Inventário fictício completo e vazio.' 'Verify expected population before relying on results.' 'Verificar população esperada antes de usar os resultados.'
    }
    $i=0
    foreach($a in $Snapshot.accounts){
        $i++;$code='EVIDENCE_INCOMPLETE';$status='Unknown';$severity='Medium';$observed=$null;$conservative=$null;$band=$null;$created=$null;$last=$null;$exception='None';$exceptionOwner='';$exceptionReason='';$exceptionExpiry=''
        $recEn='Verify account state, timestamps and authorized scope before deciding.';$recPt='Verificar estado da conta, datas e escopo autorizado antes de decidir.'
        $complete=$a.complete -and $Snapshot.inventoryComplete -and $Policy.mode -eq 'Fixture'
        if($null -ne $a.createdFileTime -and $a.createdFileTime -gt 0){$created=[DateTimeOffset]::new([DateTime]::FromFileTimeUtc($a.createdFileTime))}
        if($null -ne $a.logonFileTime -and $a.logonFileTime -gt 0){$last=[DateTimeOffset]::new([DateTime]::FromFileTimeUtc($a.logonFileTime))}
        if($exceptions.ContainsKey($a.guid)){
            $e=$exceptions[$a.guid];$exceptionOwner=$e.owner;$exceptionReason=$e.reason;$exceptionExpiry=$e.expiresDate
            $exception=if(-not $e.approved){'Unapproved'}elseif((Convert-IADate $e.expiresDate) -le $AsOf){'Expired'}else{'Active'}
        }
        if($a.enabled -eq $false){$status='NotApplicable';$severity='Low';$code='DISABLED_OUT_OF_SCOPE';$recEn='Review residual access in the dedicated disabled-account audit.';$recPt='Revisar acesso residual no módulo específico de contas desabilitadas.'}
        elseif($null -eq $a.enabled -or $null -eq $created -or -not $a.logonRead){$code='EVIDENCE_INCOMPLETE'}
        elseif($created -gt $AsOf -or ($null -ne $last -and ($last -gt $AsOf -or $last -lt $created))){$code='TIMESTAMP_INCONSISTENT'}
        else{
            $basis=if($null -ne $last){$last}else{$created}
            $observed=[math]::Floor(($AsOf-$basis).TotalDays)
            # Lag is a policy buffer, not a mathematical proof of actual inactivity.
            $conservative=[math]::Max(0,$observed-$Policy.lagDays)
            foreach($t in $Policy.thresholdDays){if($conservative -ge $t){$band=$t}}
            if($null -eq $last -and $observed -lt $Policy.newAccountGraceDays){$code='NEW_ACCOUNT_GRACE';if($complete){$status='NotApplicable';$severity='Low'}}
            elseif($null -ne $last -and $observed -lt $Policy.thresholdDays[0]){
                $code='RECENT_REPLICATED_LOGON';if($complete){$status='Pass';$severity='Low'}
            }elseif($null -ne $band){
                $code=if($null -eq $last){'NO_RECORDED_LOGON_CANDIDATE'}else{'STALE_TIMESTAMP_CANDIDATE'}
                $severity=switch([array]::IndexOf([object[]]$Policy.thresholdDays,$band)){0{'Low'}1{'Medium'}2{'High'}3{'Critical'}default{'High'}}
                $recEn='Confirm with owner, per-DC logon evidence and approved business exceptions; propose controlled treatment only.'
                $recPt='Confirmar com o responsável, evidências de logon por DC e exceções aprovadas; propor tratamento controlado.'
                if($complete){
                    if($exception -eq 'Active'){$status='NotApplicable';$code='APPROVED_EXCEPTION';$recEn='Review the approved exception before expiry; retain evidence.';$recPt='Revisar a exceção aprovada antes do vencimento; preservar evidências.'}
                    else{$status='Fail'}
                }else{$code+=';UNVERIFIED'}
            }else{$code=if($null -eq $last){'NO_RECORDED_LOGON_WAIT'}else{'LAG_BOUNDARY_REVIEW'}}
        }
        $createdText=if($null -ne $created){$created.ToString('o')}else{''}
        $lastText=if($null -ne $last){$last.ToString('o')}else{''}
        $details="name=$($a.name); GUID=$($a.guid); enabled=$($a.enabled); asOf=$($AsOf.ToString('o')); created=$createdText; replicatedLogon=$lastText; observedDays=$observed; adjustedDays=$conservative; bandDays=$band; bufferDays=$($Policy.lagDays); exception=$exception; owner=$exceptionOwner; reason=$exceptionReason; expiryUTC=$exceptionExpiry; complete=$complete"
        New-IAFinding ('IA-{0:D5}' -f $i) $a.id $status $severity "[$code] $details" "[$code] $details" $recEn $recPt
    }
}
function Initialize-IAAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-IADomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-IAUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties lastLogonTimestamp,whenCreated -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-IALabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    $prefix=$SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1)
    if($prefix -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
    Initialize-IAAD
    $d=Read-IADomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $users=@(Read-IAUsers $SearchBase $Server)
    if($users.Count -gt 20000){throw 'Inventory exceeds safety limit.'}
    $ids=@{};$accounts=@(foreach($u in $users){
        $guid=[string]$u.ObjectGUID
        if(-not(Test-IAGuid $guid) -or $ids.ContainsKey($guid) -or -not ([string]$u.DistinguishedName).EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Unexpected/duplicate scoped identity.'}
        $ids[$guid]=1
        $enabled=$null;$created=$null;$logon=$null;$read=$false
        if($null -ne $u.PSObject.Properties['Enabled'] -and $u.Enabled -is [bool]){$enabled=$u.Enabled}
        if($null -ne $u.PSObject.Properties['whenCreated'] -and $u.whenCreated -is [DateTime] -and $u.whenCreated.Kind -ne [DateTimeKind]::Unspecified){try{$created=$u.whenCreated.ToUniversalTime().ToFileTimeUtc()}catch{}}
        if($null -ne $u.PSObject.Properties['lastLogonTimestamp'] -and $null -ne $u.lastLogonTimestamp -and (Test-IAFileTime $u.lastLogonTimestamp) -and $u.lastLogonTimestamp -gt 0){$logon=[long]$u.lastLogonTimestamp;$read=$true}
        @{id=$guid;guid=$guid;name=[string]$u.SamAccountName;enabled=$enabled;createdFileTime=$created;logonFileTime=$logon;logonRead=$read;complete=$false}
    })
    @{inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-IAPolicy,Read-IAFixture,Get-IAAuditFinding,Get-IALabSnapshot
