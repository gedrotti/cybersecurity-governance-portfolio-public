Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-DAKeys($o,[string[]]$keys){if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'};foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}}
function Test-DASid($v){$v -is [string] -and $v -match '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$'}
function Test-DAUserSid($v){$v -is [string] -and $v -match '^S-1-5-21-\d+-\d+-\d+-\d+$'}
function Assert-DASids($items){if($items -isnot [array]){throw 'SID array required.'};$seen=@{};foreach($s in $items){if(-not(Test-DASid $s) -or $seen.ContainsKey($s)){throw 'Invalid/duplicate SID reference.'};$seen[$s]=1}}
function Convert-DADate($v){if($v -isnot [string] -or $v -notmatch '^\d{4}-\d{2}-\d{2}$'){throw 'Expected UTC date YYYY-MM-DD.'};[DateTimeOffset]::ParseExact($v,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::AssumeUniversal)}
function Read-DAPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-DAKeys $p @('schemaVersion','mode','domain','fixtureAsOfDate','groups','resources','exceptions')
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
    if($p.mode -eq 'Fixture'){$null=Convert-DADate $p.fixtureAsOfDate}elseif($null -ne $p.fixtureAsOfDate){throw 'Lab reference must be current UTC.'}
    if($p.groups -isnot [array] -or $p.groups.Count -lt 1 -or $p.groups.Count -gt 5000 -or $p.resources -isnot [array] -or $p.resources.Count -gt 1000 -or $p.exceptions -isnot [array] -or $p.exceptions.Count -gt 10000){throw 'Invalid catalog.'}
    $g=@{};foreach($x in $p.groups){Assert-DAKeys $x @('sid','risk');if(-not(Test-DASid $x.sid) -or $g.ContainsKey($x.sid) -or $x.risk -cnotin @('Baseline','Medium','High','Critical')){throw 'Invalid group catalog.'};$g[$x.sid]=$x.risk}
    $resources=@{};foreach($r in $p.resources){Assert-DAKeys $r @('id','risk');if($r.id -isnot [string] -or $r.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or $resources.ContainsKey($r.id) -or $r.risk -cnotin @('Medium','High','Critical')){throw 'Invalid resource catalog.'};$resources[$r.id]=1}
    $ex=@{};foreach($e in $p.exceptions){
        Assert-DAKeys $e @('accountSid','groupSid','approved','expiresDate','owner','reason')
        $k="$($e.accountSid)|$($e.groupSid)"
        if(-not(Test-DAUserSid $e.accountSid) -or
            -not(Test-DASid $e.groupSid) -or
            $ex.ContainsKey($k) -or
            -not $g.ContainsKey($e.groupSid) -or
            $g[$e.groupSid] -eq 'Baseline' -or
            $e.approved -isnot [bool] -or
            $e.owner -isnot [string] -or
            [string]::IsNullOrWhiteSpace($e.owner) -or
            $e.owner.Length -gt 120 -or
            $e.reason -isnot [string] -or
            [string]::IsNullOrWhiteSpace($e.reason) -or
            $e.reason.Length -gt 300){
            throw 'Invalid group exception.'
        }
        if($p.mode -eq 'Fixture' -and ($e.owner -cnotmatch '^LAB-[A-Z0-9-]+$' -or $e.reason -cnotmatch '^LAB-[A-Z0-9-]+$')){throw 'Synthetic exception required.'}
        $null=Convert-DADate $e.expiresDate;$ex[$k]=1
    }
    $p
}
function Read-DAFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-DAKeys $x @('inventoryComplete','grantCoverageComplete','groups','accounts','directGrants')
    if($x.inventoryComplete -isnot [bool] -or
        $x.grantCoverageComplete -isnot [bool] -or
        $x.groups -isnot [array] -or
        $x.groups.Count -gt 5000 -or
        $x.accounts -isnot [array] -or
        $x.accounts.Count -gt 20000 -or
        $x.directGrants -isnot [array] -or
        $x.directGrants.Count -gt 50000){
        throw 'Invalid inventory.'
    }
    $gids=@{};foreach($g in $x.groups){
        Assert-DAKeys $g @('sid','name','category','parents','complete')
        if(-not(Test-DASid $g.sid) -or $gids.ContainsKey($g.sid) -or $g.name -isnot [string] -or $g.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or $g.category -cnotin @('Security','Distribution') -or $g.complete -isnot [bool]){throw 'Invalid group.'}
        Assert-DASids $g.parents;$gids[$g.sid]=1
    }
    $ids=@{};$sids=@{};foreach($a in $x.accounts){
        Assert-DAKeys $a @('id','sid','name','enabled','directGroups','primaryGroupSid','complete')
        if($a.id -isnot [string] -or
            $a.id -cnotmatch '^LAB-D\d{3,8}$' -or
            $ids.ContainsKey($a.id) -or
            -not(Test-DAUserSid $a.sid) -or
            $sids.ContainsKey($a.sid) -or
            $a.name -isnot [string] -or
            $a.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            ($null -ne $a.enabled -and
            $a.enabled -isnot [bool]) -or
            $a.complete -isnot [bool]){
            throw 'Invalid account.'
        }
        if($null -ne $a.primaryGroupSid -and (-not(Test-DAUserSid $a.primaryGroupSid) -or ($a.primaryGroupSid -replace '-\d+$','') -ne ($a.sid -replace '-\d+$',''))){throw 'Invalid primary group SID.'}
        Assert-DASids $a.directGroups;$ids[$a.id]=1;$sids[$a.sid]=1
    }
    $gr=@{};foreach($a in $x.directGrants){
        Assert-DAKeys $a @('id','accountSid','resourceId','accessType','permission')
        if($a.id -isnot [string] -or
            $a.id -cnotmatch '^LAB-GR\d{3,8}$' -or
            $gr.ContainsKey($a.id) -or
            -not(Test-DAUserSid $a.accountSid) -or
            -not $sids.ContainsKey($a.accountSid) -or
            $a.resourceId -isnot [string] -or
            $a.resourceId -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            $a.accessType -cnotin @('Allow',
            'Deny') -or
            $a.permission -cnotin @('Read',
            'Write',
            'Modify',
            'FullControl')){
            throw 'Invalid direct ACL evidence.'
        };
        $gr[$a.id]=1
    }
    $x
}
function New-DAFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){[pscustomobject][ordered]@{id=$id;module='disabled-account-access';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}}
function Get-DAAuditFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[DateTimeOffset]$AsOf=[DateTimeOffset]::UtcNow,[ValidateRange(2,64)][int]$MaxDepth=16,[ValidateRange(10,200000)][int]$MaxSteps=20000)
    if($Policy.mode -eq 'Fixture'){$AsOf=Convert-DADate $Policy.fixtureAsOfDate};$AsOf=$AsOf.ToUniversalTime()
    $index=@{};foreach($g in $Snapshot.groups){$index[$g.sid]=$g}
    $risk=@{};foreach($g in $Policy.groups){$risk[$g.sid]=$g.risk;if($index.ContainsKey($g.sid) -and $index[$g.sid].category -ne 'Security'){throw 'Catalog group is not security.'}}
    $resources=@{};foreach($r in $Policy.resources){$resources[$r.id]=$r.risk}
    $grants=@{};foreach($gr in $Snapshot.directGrants){
        if(-not $resources.ContainsKey($gr.resourceId)){throw 'Grant outside resource catalog.'}
        if(-not $grants.ContainsKey($gr.accountSid)){$grants[$gr.accountSid]=[System.Collections.Generic.List[object]]::new()};$grants[$gr.accountSid].Add($gr)
    }
    $exceptions=@{};foreach($e in $Policy.exceptions){$exceptions["$($e.accountSid)|$($e.groupSid)"]=$e}
    $catalogMissing=@($risk.Keys|Where-Object {-not $index.ContainsKey($_)}).Count -gt 0
    $scopeComplete=$Policy.mode -eq 'Fixture' -and $Snapshot.inventoryComplete -and $Snapshot.grantCoverageComplete -and -not $catalogMissing
    if(-not $scopeComplete){
        New-DAFinding 'DA-SCOPE' 'INVENTORY' Unknown Medium 'Inventory, catalog or scoped ACL evidence incomplete.' 'Inventário, catálogo ou evidência ACL delimitada incompletos.' 'Confirm scope, group resolution and independent ACL evidence.' 'Confirmar escopo, resolução de grupos e evidência ACL independente.'
    }
    elseif($Snapshot.accounts.Count -eq 0){New-DAFinding 'DA-SCOPE' 'INVENTORY' NotApplicable Low 'Empty complete synthetic inventory.' 'Inventário fictício completo e vazio.' 'Confirm expected population.' 'Confirmar população esperada.'}
    $rank=@{Low=0;Medium=1;High=2;Critical=3}
    $i=0
    foreach($a in $Snapshot.accounts){
        $i++;$complete=$scopeComplete -and $a.complete;$status='Unknown';$severity='Medium';$code='STATE_UNKNOWN'
        $hits=[System.Collections.Generic.List[object]]::new();$retained=[System.Collections.Generic.List[string]]::new();$denies=0;$steps=0;$bounded=$false;$distribution=0;$baseline=0
        $recEn='Verify state, scoped memberships, permissions and dependencies with the owner before change.'
        $recPt='Verificar estado, associações, permissões e dependências com o responsável antes de mudança.'
        if($a.enabled -eq $true){$status='NotApplicable';$severity='Low';$code='ENABLED_OUT_OF_SCOPE'}
        elseif($a.enabled -eq $false){
            $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $queue=[System.Collections.Generic.Queue[object]]::new()
            if($null -eq $a.primaryGroupSid){$complete=$false}
            $roots=@($a.directGroups);if($null -ne $a.primaryGroupSid){$roots+=@($a.primaryGroupSid)}
            foreach($s in @($roots|Sort-Object -Unique)){
                $origin=if($s -eq $a.primaryGroupSid -and $a.directGroups -contains $s){'Primary+Direct'}elseif($s -eq $a.primaryGroupSid){'Primary'}else{'Direct'}
                if($seen.Add($s)){$queue.Enqueue(@{sid=$s;path=@($s);origin=$origin})}
            }
            while($queue.Count){
                $node=$queue.Dequeue();$steps++;if($steps -gt $MaxSteps){$bounded=$true;$complete=$false;break}
                $s=$node.sid
                if(-not $index.ContainsKey($s)){$complete=$false;continue}
                $g=$index[$s]
                if($g.category -ne 'Security'){$distribution++;if($s -eq $a.primaryGroupSid){$complete=$false};continue}
                if(-not $g.complete){$complete=$false}
                $r=if($risk.ContainsKey($s)){$risk[$s]}else{'Medium'}
                $exceptionKey="$($a.sid)|$s"
                $e=$exceptions[$exceptionKey]
                if($r -eq 'Baseline'){$baseline++}
                elseif($null -ne $e -and $e.approved -and (Convert-DADate $e.expiresDate) -gt $AsOf){
                    $retained.Add("$s; owner=$($e.owner); reason=$($e.reason); expiryUTC=$($e.expiresDate)")
                }else{
                    $exState=if($null -eq $e){'None'}elseif(-not $e.approved){'Unapproved'}else{'Expired'}
                    $label=if($node.path.Count -gt 1){'Nested'}else{$node.origin}
                    $hits.Add([pscustomobject]@{risk=$r;detail="GROUP $s ($($g.name)); route=$label; root=$($node.origin); path=$($node.path -join ' > '); exception=$exState"})
                }
                foreach($p in @($g.parents|Sort-Object)){
                    if($seen.Contains($p)){continue}
                    if($node.path.Count -ge $MaxDepth){$bounded=$true;$complete=$false;continue}
                    if($seen.Add($p)){$queue.Enqueue(@{sid=$p;path=@($node.path)+@($p);origin=$node.origin})}
                }
            }
            if($grants.ContainsKey($a.sid)){foreach($gr in $grants[$a.sid]){
                if($gr.accessType -eq 'Deny'){$denies++;continue}
                $hits.Add([pscustomobject]@{risk=$resources[$gr.resourceId];detail="DIRECT_ACL_ALLOW $($gr.id); resource=$($gr.resourceId); permission=$($gr.permission)"})
            }}
            if($hits.Count){
                $severity=($hits|Sort-Object @{Expression={$rank[$_.risk]};Descending=$true}|Select-Object -First 1).risk
                $code=if($Policy.mode -eq 'Fixture'){'RESIDUAL_ASSIGNMENT_REVIEW'}else{'RESIDUAL_ASSIGNMENT_UNVERIFIED'}
                if($Policy.mode -eq 'Fixture'){$status='Fail'}
                $recEn='Validate retained memberships/explicit allows, session or ticket exposure and dependencies; propose revocation via approval, never automatically.'
                $recPt='Validar grupos/Allows explícitos, exposição de sessões ou tickets e dependências; propor revogação mediante aprovação, nunca automaticamente.'
            }elseif(-not $complete){$code='EVIDENCE_INCOMPLETE'}
            elseif($retained.Count){$status='NotApplicable';$severity='Medium';$code='APPROVED_RETENTION_REVIEW';$recEn='Review each approved retention before expiry; retain evidence.';$recPt='Revisar cada retenção aprovada antes do vencimento; preservar evidências.'}
            else{$status='Pass';$severity='Low';$code='SCOPED_BASELINE_ONLY'}
        }
        # Retain counts; limit evidence text to 12 highest-priority distinct observed assignments and 12 retention entries.
        $ordered=@($hits|Sort-Object @{Expression={$rank[$_.risk]};Descending=$true},detail)
        $details="name=$($a.name); SID=$($a.sid); enabled=$($a.enabled); asOf=$($AsOf.ToString('o')); primary=$($a.primaryGroupSid); residualCount=$($hits.Count); baselineGroups=$baseline; approvedRetained=$($retained.Count); directDenyCount=$denies; distributionSkipped=$distribution; complete=$complete; traversalLimited=$bounded; details=$((@($ordered|Select-Object -First 12|ForEach-Object {$_.detail})) -join ' || '); retention=$((@($retained|Select-Object -First 12)) -join ' || ')"
        New-DAFinding ('DA-{0:D5}' -f $i) $a.id $status $severity "[$code] $details" "[$code] $details" $recEn $recPt
    }
}
function Initialize-DAAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-DADomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-DAGroups($SearchBase,$Server){Get-ADGroup -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf,GroupCategory -ResultPageSize 500 -ResultSetSize 5001 -ErrorAction Stop}
function Read-DAGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -Properties memberOf,GroupCategory -ErrorAction Stop}
function Read-DAUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf,primaryGroupID -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-DALabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    $prefix=$SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1)
    if($prefix -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
    Initialize-DAAD
    $d=Read-DADomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $domainSid=[string]$d.DomainSID
    if($domainSid -notmatch '^S-1-5-21-\d+-\d+-\d+$'){throw 'Invalid domain SID.'}
    $all=@{};$dns=@{}
    foreach($g in @(Read-DAGroups $SearchBase $Server)){
        $s=[string]$g.SID;$dn=[string]$g.DistinguishedName
        if(-not(Test-DASid $s) -or $all.ContainsKey($s) -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid scoped group.'}
        $all[$s]=$g
    }
    foreach($c in $Policy.groups){
        if(-not ($c.sid.StartsWith("$domainSid-") -or $c.sid.StartsWith('S-1-5-32-'))){throw 'Catalog SID outside authorized domain.'}
        if(-not $all.ContainsKey($c.sid)){$all[$c.sid]=Read-DAGroup $c.sid $Server}
        if([string]$all[$c.sid].SID -ne $c.sid -or [string]$all[$c.sid].GroupCategory -ne 'Security'){throw 'Catalog SID is not matching security group.'}
    }
    if($all.Count -gt 5000){throw 'Group scope exceeds safety limit.'}
    foreach($s in $all.Keys){
        $dn=[string]$all[$s].DistinguishedName
        if($dns.ContainsKey($dn) -or -not $dn.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase) -or -not ($s.StartsWith("$domainSid-") -or $s.StartsWith('S-1-5-32-'))){throw 'Invalid/duplicate group DN or SID.'}
        $dns[$dn]=$s
    }
    $groups=@(foreach($s in @($all.Keys|Sort-Object)){
        $g=$all[$s];$category=[string]$g.GroupCategory;if($category -notin @('Security','Distribution')){throw 'Unknown group category.'}
        $parents=@($g.memberOf|Where-Object {$null -ne $_ -and $dns.ContainsKey([string]$_)}|ForEach-Object {$dns[[string]$_]}|Sort-Object -Unique)
        @{sid=$s;name=[string]$g.Name;category=$category;parents=$parents;complete=$false}
    })
    $users=@(Read-DAUsers $SearchBase $Server);if($users.Count -gt 20000){throw 'User scope exceeds safety limit.'}
    $seen=@{};$accounts=@(foreach($u in $users){
        $s=[string]$u.SID;if(-not(Test-DAUserSid $s) -or -not $s.StartsWith("$domainSid-") -or $seen.ContainsKey($s) -or -not ([string]$u.DistinguishedName).EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Unexpected/duplicate scoped user.'};$seen[$s]=1
        $primary=$null;if([string]$u.primaryGroupID -match '^\d+$'){$primary="$domainSid-$($u.primaryGroupID)"}
        $direct=@($u.memberOf|Where-Object {$null -ne $_ -and $dns.ContainsKey([string]$_)}|ForEach-Object {$dns[[string]$_]}|Sort-Object -Unique)
        $enabled=$null;if($null -ne $u.PSObject.Properties['Enabled'] -and $u.Enabled -is [bool]){$enabled=$u.Enabled}
        @{id=[string]$u.ObjectGUID;sid=$s;name=[string]$u.SamAccountName;enabled=$enabled;primaryGroupSid=$primary;directGroups=$direct;complete=$false}
    })
    @{inventoryComplete=$false;grantCoverageComplete=$false;groups=$groups;accounts=$accounts;directGrants=@()}
}
Export-ModuleMember -Function Read-DAPolicy,Read-DAFixture,Get-DAAuditFinding,Get-DALabSnapshot
