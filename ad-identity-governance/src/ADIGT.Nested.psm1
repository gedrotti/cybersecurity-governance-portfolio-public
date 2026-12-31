Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-NestedKeys($Object,[string[]]$Keys) {
    if($Object -isnot [System.Collections.IDictionary] -or $Object.Count -ne $Keys.Count){throw 'Invalid keys.'}
    foreach($key in $Keys){if(-not $Object.Contains($key)){throw "Missing key: $key"}}
}
function Test-NestedSid($Sid) {
    $Sid -is [string] -and $Sid -match '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$'
}
function Assert-NestedSidArray($Values) {
    if($Values -isnot [array]){throw 'Expected SID array.'}
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($sid in $Values){if(-not (Test-NestedSid $sid) -or -not $seen.Add($sid)){throw 'Invalid or duplicate SID reference.'}}
}
function Read-NestedFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $data=Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable
    Assert-NestedKeys $data @('groups','accounts')
    if($data.groups -isnot [array] -or $data.accounts -isnot [array] -or $data.groups.Count -gt 5000 -or $data.accounts.Count -gt 20000){throw 'Invalid or oversized fixture.'}
    $groupSids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $accountIds=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($g in $data.groups){
        Assert-NestedKeys $g @('sid','name','category','parents','complete')
        if(-not (Test-NestedSid $g.sid) -or -not $groupSids.Add($g.sid) -or $g.name -isnot [string] -or $g.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or $g.category -cnotin @('Security','Distribution') -or $g.complete -isnot [bool]){throw 'Invalid or duplicate group.'}
        Assert-NestedSidArray $g.parents
    }
    foreach($a in $data.accounts){
        Assert-NestedKeys $a @('id','name','directGroups','complete')
        if($a.id -isnot [string] -or $a.id -cnotmatch '^LAB-U[0-9]{3,8}$' -or -not $accountIds.Add($a.id) -or $a.name -isnot [string] -or $a.name -notmatch '^[a-z0-9][a-z0-9_.-]{0,63}$' -or $a.complete -isnot [bool]){throw 'Invalid or duplicate account.'}
        Assert-NestedSidArray $a.directGroups
    }
    $data
}
function Initialize-NestedAD {
    if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'}
    Import-Module ActiveDirectory -ErrorAction Stop
}
function Read-NestedADDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-NestedADGroups($SearchBase,$Server){Get-ADGroup -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf,GroupCategory -ResultPageSize 500 -ErrorAction Stop}
function Read-NestedADGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -Properties memberOf,GroupCategory -ErrorAction Stop}
function Read-NestedADUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf,primaryGroupID -ResultPageSize 500 -ErrorAction Stop}
function Get-NestedLabGraph {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if($SearchBase -notmatch '^OU=' -or -not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    Initialize-NestedAD
    $d=Read-NestedADDomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $all=@{}
    foreach($g in @(Read-NestedADGroups $SearchBase $Server)){
        $sid=[string]$g.SID;if(-not(Test-NestedSid $sid)){throw 'Invalid group SID.'};$all[$sid]=$g
    }
    foreach($tier in @('ADM0','ADM1','ADM2')){foreach($sid in $Policy.tierGroups[$tier]){
        if(-not $all.ContainsKey($sid)){$all[$sid]=Read-NestedADGroup $sid $Server}
        if([string]$all[$sid].SID -ne $sid -or [string]$all[$sid].GroupCategory -ne 'Security'){throw 'Configured SID is not a matching security group.'}
    }}
    if($all.Count -gt 5000){throw 'Group scope exceeds safety limit.'}
    $dnToSid=@{}
    foreach($sid in $all.Keys){$dn=[string]$all[$sid].DistinguishedName;if([string]::IsNullOrWhiteSpace($dn) -or $dnToSid.ContainsKey($dn)){throw 'Invalid/duplicate group DN.'};$dnToSid[$dn]=$sid}
    $groups=@(foreach($sid in @($all.Keys|Sort-Object)){
        $g=$all[$sid];$category=[string]$g.GroupCategory;if($category -notin @('Security','Distribution')){throw 'Unknown group category.'}
        # Missing/out-of-scope DNs are deliberately unverified; live completeness never assumed.
        $parents=@($g.memberOf|Where-Object {$null -ne $_ -and $dnToSid.ContainsKey([string]$_)}|ForEach-Object {$dnToSid[[string]$_]}|Sort-Object -Unique)
        [ordered]@{sid=$sid;name=[string]$g.Name;category=$category;parents=$parents;complete=$false}
    })
    $users=@(Read-NestedADUsers $SearchBase $Server)
    if($users.Count -gt 20000){throw 'User scope exceeds safety limit.'}
    $accounts=@(foreach($u in $users){
        $s=[string]$u.SID;if($s -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or [string]$u.primaryGroupID -notmatch '^\d+$'){throw 'Invalid account SID or primary group.'}
        $primary=($s -replace '-\d+$','')+'-'+[string]$u.primaryGroupID
        $direct=@($u.memberOf|Where-Object {$null -ne $_ -and $dnToSid.ContainsKey([string]$_)}|ForEach-Object {$dnToSid[[string]$_]})
        if($all.ContainsKey($primary)){$direct+= $primary}
        [ordered]@{id=[string]$u.ObjectGUID;name=[string]$u.SamAccountName;directGroups=@($direct|Sort-Object -Unique);complete=$false}
    })
    @{groups=$groups;accounts=$accounts}
}
function Get-NestedFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Graph,[ValidateRange(2,64)][int]$MaxDepth=16,[ValidateRange(100,200000)][int]$MaxSteps=20000)
    $index=@{};foreach($g in $Graph.groups){$index[$g.sid]=$g}
    $tiers=@{};foreach($tier in @('ADM0','ADM1','ADM2')){foreach($sid in $Policy.tierGroups[$tier]){$tiers[$sid]=$tier;if($index.ContainsKey($sid) -and $index[$sid].category -ne 'Security'){throw 'Mapped tier group is not security.'}}}
    $catalogIncomplete=@($tiers.Keys|Where-Object {-not $index.ContainsKey($_)}).Count -gt 0
    $i=0
    foreach($a in $Graph.accounts){
        $i++;$expected='Standard'
        foreach($tier in @('ADM0','ADM1','ADM2')){if($a.name.StartsWith($Policy.tierPrefixes[$tier],[StringComparison]::OrdinalIgnoreCase)){$expected=$tier;break}}
        $incomplete=(-not $a.complete -or $catalogIncomplete);$cycle=$false;$bounded=$false;$steps=0
        $reachable=@{};$paths=[System.Collections.Generic.List[object]]::new()
        # Per direct root BFS: shortest simple path per mapped destination/root, even when destination also directly assigned.
        foreach($root in @($a.directGroups|Sort-Object)){
            if($bounded){break}
            $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            $queue=[System.Collections.Generic.Queue[object]]::new();$queue.Enqueue([pscustomobject]@{sid=$root;path=@($root)});$null=$seen.Add($root)
            while($queue.Count){
                $entry=$queue.Dequeue();$sid=$entry.sid;$steps++
                if($steps -gt $MaxSteps){$bounded=$true;break}
                if(-not $index.ContainsKey($sid)){$incomplete=$true;continue}
                $g=$index[$sid];if(-not $g.complete){$incomplete=$true}
                if($g.category -ne 'Security'){$incomplete=$true;continue}
                $reachable[$sid]=$g
                if($entry.path.Count -ge 2 -and $tiers.ContainsKey($sid)){
                    $tier=$tiers[$sid]
                    $cross=@($entry.path|Where-Object {$tiers.ContainsKey($_) -and $tiers[$_] -ne $tier}).Count -gt 0
                    $paths.Add([pscustomobject]@{tier=$tier;target=$sid;path=@($entry.path);incompatible=($tier -ne $expected -or $cross)})
                }
                foreach($parent in @($g.parents|Sort-Object)){
                    if($entry.path -contains $parent){$cycle=$true;continue}
                    if($entry.path.Count -ge $MaxDepth){$bounded=$true;continue}
                    if($seen.Add($parent)){$queue.Enqueue([pscustomobject]@{sid=$parent;path=@($entry.path)+@($parent)})}
                }
            }
        }
        # Kahn elimination on reached security graph detects cycles even in converging paths.
        $indegree=@{};foreach($sid in $reachable.Keys){$indegree[$sid]=0}
        foreach($sid in $reachable.Keys){foreach($p in $reachable[$sid].parents){if($indegree.ContainsKey($p)){$indegree[$p]++}}}
        $q=[System.Collections.Generic.Queue[string]]::new();foreach($sid in @($indegree.Keys)){if($indegree[$sid] -eq 0){$q.Enqueue($sid)}}
        $removed=0
        while($q.Count){$sid=$q.Dequeue();$removed++;foreach($p in $reachable[$sid].parents){if($indegree.ContainsKey($p)){$indegree[$p]--;if($indegree[$p] -eq 0){$q.Enqueue($p)}}}}
        if($removed -lt $reachable.Count){$cycle=$true}
        $bad=@($paths|Where-Object incompatible);$critical=@($bad|Where-Object tier -eq 'ADM0')
        $status='Unknown';$sev='Medium';$rule='INCOMPLETE_PATH';$en='Review missing, distribution or incomplete membership evidence.';$pt='Revisar evidências ausentes, de distribuição ou incompletas.'
        if($bad.Count){
            $status='Fail';
            $sev=if($critical.Count){
                'Critical'
            }else{
                'High'
            };
            $rule='INDIRECT_TIER_MISMATCH';
            $en='Validate the membership chain with its owner; remove or redesign incompatible memberships only via approved change.';
            $pt='Validar a cadeia com o responsável; remover ou redesenhar associações incompatíveis somente mediante mudança aprovada.'
        }elseif($cycle){$status='Fail';$sev='Medium';$rule='MEMBERSHIP_CYCLE';$en='Review circular group design and remove redundant links after authorization.';$pt='Revisar o desenho circular e remover vínculos redundantes após autorização.'}
        elseif($bounded -or $incomplete){$status='Unknown';$rule='INCOMPLETE_PATH';$en='Review graph scope and traversal limits before deciding.';$pt='Revisar escopo do grafo e limites de percurso antes de decidir.'}
        elseif($paths.Count){
            $status='Pass';
            $sev='Low';
            $rule='OBSERVED_TIER_MATCH';
            $en='Observed shortest paths match the configured tier; review other access mechanisms separately.';
            $pt='Caminhos mínimos observados coincidem com a camada configurada; avaliar outros mecanismos de acesso separadamente.'
        }
        else{
            $status='NotApplicable';
            $sev='Low';
            $rule='NO_NESTED_TARGET';
            $en='No configured nested security target found in this complete fixture; direct rights are evaluated separately.';
            $pt='Nenhum destino de segurança aninhado configurado encontrado nesta amostra completa; direitos diretos são avaliados separadamente.'
        }
        # Keep the first eight paths, prioritizing observed violations and critical destinations.
        $chosen=@($paths|Sort-Object @{Expression={if($_.incompatible){0}else{1}}},@{Expression={$_.tier}},@{Expression={$_.path -join '>'}}|Select-Object -First 8)
        $evidence=if($chosen.Count){(@($chosen|ForEach-Object {
            $labels=@($_.path|ForEach-Object {"$($index[$_].name) [$_]"})
            "$($_.tier): $($labels -join ' > ')"
        }) -join '; ')}else{'none/nenhum'}
        $contextEn="[$rule] Name=$($a.name); expected=$expected; paths=$($paths.Count); mismatch=$($bad.Count); evidenceIncomplete=$incomplete; cycle=$cycle; limit=$bounded; shown=$($chosen.Count). $evidence"
        $contextPt="[$rule] Conta=$($a.name); esperada=$expected; caminhos=$($paths.Count); incompatíveis=$($bad.Count); evidência incompleta=$incomplete; ciclo=$cycle; limite=$bounded; exibidos=$($chosen.Count). $evidence"
        [pscustomobject][ordered]@{id=('NEST-{0:D4}' -f $i);module='nested-group-audit';subject=$a.id;status=$status;severity=$sev;detailEn=$contextEn;detailPt=$contextPt;recommendationEn=$en;recommendationPt=$pt}
    }
}
Export-ModuleMember -Function Read-NestedFixture,Get-NestedLabGraph,Get-NestedFinding
