Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-SDKeys($Object,[string[]]$Keys){
    if($Object -isnot [System.Collections.IDictionary] -or $Object.Count -ne $Keys.Count){throw 'Invalid keys.'}
    foreach($k in $Keys){if(-not $Object.Contains($k)){throw "Missing key: $k"}}
}
function Test-SDSid($Value){$Value -is [string] -and $Value -match '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$'}
function Assert-SDSidArray($Items,[switch]$RequireItems){
    if($Items -isnot [array] -or ($RequireItems -and $Items.Count -eq 0)){throw 'Invalid SID array.'}
    $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($s in $Items){if(-not(Test-SDSid $s) -or -not $seen.Add($s)){throw 'Invalid or duplicate SID.'}}
}
function Test-SDHash($Value){$null -eq $Value -or ($Value -is [string] -and $Value -cmatch '^[a-f0-9]{64}$')}
function Read-SDPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-SDKeys $p @('schemaVersion','mode','domain','protectedGroupSids','protectedAccountSids','approvedTemplateHash','approvedTemplateOwners')
    if(($p.schemaVersion -isnot [long] -and $p.schemaVersion -isnot [int]) -or $p.schemaVersion -ne 1 -or $p.mode -cnotin @('Fixture','AuthorizedLab')){throw 'Invalid schema or mode.'}
    if($p.domain -isnot [string] -or $p.domain -notmatch '^[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?\.[a-z0-9]+$'){throw 'Invalid domain.'}
    if(($p.mode -eq 'Fixture' -and $p.domain -cne 'corp.example.com') -or ($p.mode -eq 'AuthorizedLab' -and $p.domain -eq 'corp.example.com')){throw 'Policy scope mismatch.'}
    Assert-SDSidArray $p.protectedGroupSids -RequireItems
    Assert-SDSidArray $p.protectedAccountSids
    Assert-SDSidArray $p.approvedTemplateOwners -RequireItems
    foreach($s in $p.protectedGroupSids){if($p.protectedAccountSids -contains $s){throw 'Conflicting protected object kinds.'}}
    if($null -eq $p.approvedTemplateHash -or -not(Test-SDHash $p.approvedTemplateHash)){throw 'Approved template hash required.'}
    $p
}
function Read-SDFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-SDKeys $x @('template','groups','objects')
    Assert-SDKeys $x.template @('id','inheritanceProtected','daclHash','ownerSid')
    if($x.template.id -cne 'LAB-TEMPLATE' -or ($null -ne $x.template.inheritanceProtected -and $x.template.inheritanceProtected -isnot [bool]) -or -not(Test-SDHash $x.template.daclHash) -or ($null -ne $x.template.ownerSid -and -not(Test-SDSid $x.template.ownerSid))){throw 'Invalid template.'}
    if($x.groups -isnot [array] -or $x.objects -isnot [array] -or $x.groups.Count -gt 5000 -or $x.objects.Count -gt 20000){throw 'Invalid/oversized snapshot.'}
    $gs=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($g in $x.groups){
        Assert-SDKeys $g @('sid','name','category','parents','complete')
        if(-not(Test-SDSid $g.sid) -or -not $gs.Add($g.sid) -or $g.name -isnot [string] -or $g.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or $g.category -cnotin @('Security','Distribution') -or $g.complete -isnot [bool]){throw 'Invalid group.'}
        Assert-SDSidArray $g.parents
    }
    $ids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $sids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($o in $x.objects){
        Assert-SDKeys $o @('id','sid','name','kind','parents','adminCount','adminCountRead','inheritanceProtected','daclHash','complete')
        if($o.id -isnot [string] -or
            $o.id -cnotmatch '^LAB-O\d{3,8}$' -or
            -not $ids.Add($o.id) -or
            -not(Test-SDSid $o.sid) -or
            -not $sids.Add($o.sid) -or
            $o.name -isnot [string] -or
            $o.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            $o.kind -cnotin @('User',
            'Group',
            'Computer') -or
            $o.complete -isnot [bool] -or
            $o.adminCountRead -isnot [bool]){
            throw 'Invalid or duplicate object.'
        }
        if(($null -ne $o.adminCount -and
            (($o.adminCount -isnot [long] -and
            $o.adminCount -isnot [int]) -or
            $o.adminCount -notin @(0,
            1))) -or
            (-not $o.adminCountRead -and
            $null -ne $o.adminCount) -or
            ($null -ne $o.inheritanceProtected -and
            $o.inheritanceProtected -isnot [bool]) -or
            -not(Test-SDHash $o.daclHash)){
            throw 'Invalid adminCount or ACL evidence.'
        }
        Assert-SDSidArray $o.parents
    }
    $x
}
function Initialize-SDAD {
    if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'}
    Import-Module ActiveDirectory -ErrorAction Stop
}
function Read-SDADDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-SDADTemplate($DN,$Server){Get-ADObject -Identity $DN -Server $Server -Properties nTSecurityDescriptor -ErrorAction Stop}
function Read-SDADObjects($SearchBase,
    $Server){
    Get-ADObject -LDAPFilter '(|(objectClass=user)(objectClass=group)(objectClass=computer))' -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties objectSid,memberOf,primaryGroupID,adminCount,nTSecurityDescriptor,groupType -ResultPageSize 500 -ErrorAction Stop
}
function Read-SDADGroup($Sid,$Server){Get-ADGroup -Identity $Sid -Server $Server -Properties memberOf,GroupCategory -ErrorAction Stop}
function Convert-SDSidValue($Value){
    if($Value -is [byte[]]){return [string][Security.Principal.SecurityIdentifier]::new($Value,0)}
    [string]$Value
}
function Convert-SDDescriptor($Descriptor){
    $result=@{inheritanceProtected=$null;daclHash=$null;ownerSid=$null}
    if($null -eq $Descriptor){return $result}
    try{
        # Exact SDDL access-section fingerprint, not a semantic effective-access evaluation.
        $sddl=$Descriptor.GetSecurityDescriptorSddlForm([System.Security.AccessControl.AccessControlSections]::Access)
        $result.daclHash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($sddl))).ToLowerInvariant()
        $result.inheritanceProtected=[bool]$Descriptor.AreAccessRulesProtected
    }catch{}
    try{$result.ownerSid=[string]$Descriptor.GetOwner([Security.Principal.SecurityIdentifier])}catch{}
    $result
}
function Get-SDLabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if($SearchBase -notmatch '^OU=' -or -not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    Initialize-SDAD
    $d=Read-SDADDomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $t=Read-SDADTemplate "CN=AdminSDHolder,CN=System,$suffix" $Server
    $template=Convert-SDDescriptor $t.nTSecurityDescriptor
    $template.id='AdminSDHolder'
    $inventory=@(Read-SDADObjects $SearchBase $Server)
    if($inventory.Count -gt 20000){throw 'Object scope exceeds safety limit.'}
    $gMap=@{};$dnToSid=@{}
    foreach($o in $inventory){
        if($o.ObjectClass -eq 'group'){
            $sid=Convert-SDSidValue $o.objectSid
            if(-not(Test-SDSid $sid) -or $gMap.ContainsKey($sid)){throw 'Invalid/duplicate group SID.'}
            # Security-enabled bit in AD groupType; distribution groups still participate in SDProp membership.
            if($null -eq $o.groupType){throw 'Group type missing.'}
            $category=if(([int64]$o.groupType -band 2147483648) -ne 0){'Security'}else{'Distribution'}
            $gMap[$sid]=@{name=[string]$o.Name;dn=[string]$o.DistinguishedName;category=$category;memberOf=@($o.memberOf)}
        }
    }
    foreach($sid in $Policy.protectedGroupSids){
        if(-not $gMap.ContainsKey($sid)){
            $g=Read-SDADGroup $sid $Server
            if([string]$g.SID -ne $sid -or $g.GroupCategory -ne 'Security'){throw 'Configured protected SID not a matching security group.'}
            $gMap[$sid]=@{name=[string]$g.Name;dn=[string]$g.DistinguishedName;category='Security';memberOf=@($g.memberOf)}
        }elseif($gMap[$sid].category -ne 'Security'){throw 'Configured protected SID not security.'}
    }
    if($gMap.Count -gt 5000){throw 'Group scope exceeds safety limit.'}
    foreach($sid in $gMap.Keys){$dn=$gMap[$sid].dn;if([string]::IsNullOrWhiteSpace($dn) -or $dnToSid.ContainsKey($dn)){throw 'Invalid group DN.'};$dnToSid[$dn]=$sid}
    $groups=@(foreach($sid in ($gMap.Keys|Sort-Object)){
        $g=$gMap[$sid]
        @{sid=$sid;name=$g.name;category=$g.category;parents=@($g.memberOf|Where-Object {$null -ne $_ -and $dnToSid.ContainsKey([string]$_)}|ForEach-Object {$dnToSid[[string]$_]}|Sort-Object -Unique);complete=$false}
    })
    $objects=@(foreach($o in $inventory){
        $sid=Convert-SDSidValue $o.objectSid;if(-not(Test-SDSid $sid)){throw 'Invalid object SID.'}
        $kind=switch([string]$o.ObjectClass){'user'{'User'}'group'{'Group'}'computer'{'Computer'}default{throw 'Unexpected object type.'}}
        $parents=@($o.memberOf|Where-Object {$null -ne $_ -and $dnToSid.ContainsKey([string]$_)}|ForEach-Object {$dnToSid[[string]$_]})
        if($kind -ne 'Group' -and $sid -match '^S-1-5-21-' -and [string]$o.primaryGroupID -match '^\d+$'){
            $primary=($sid -replace '-\d+$','')+'-'+[string]$o.primaryGroupID
            if($gMap.ContainsKey($primary)){$parents+=$primary}
        }
        $acl=Convert-SDDescriptor $o.nTSecurityDescriptor
        $count=$null;$read=$false
        if($null -ne $o.adminCount -and [string]$o.adminCount -match '^[01]$'){$count=[int]$o.adminCount;$read=$true}
        @{id=[string]$o.ObjectGUID;sid=$sid;name=[string]$o.Name;kind=$kind;parents=@($parents|Sort-Object -Unique);adminCount=$count;adminCountRead=$read;inheritanceProtected=$acl.inheritanceProtected;daclHash=$acl.daclHash;complete=$false}
    })
    @{template=$template;groups=$groups;objects=$objects}
}
function New-SDFinding($Id,$Subject,$Status,$Severity,$DetailEn,$DetailPt,$RecEn,$RecPt){
    [pscustomobject][ordered]@{id=$Id;module='adminsdholder-audit';subject=$Subject;status=$Status;severity=$Severity;detailEn=$DetailEn;detailPt=$DetailPt;recommendationEn=$RecEn;recommendationPt=$RecPt}
}
function Get-SDAuditFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot,[ValidateRange(100,200000)][int]$MaxSteps=20000)
    $t=$Snapshot.template
    $templateIssues=[System.Collections.Generic.List[string]]::new()
    if($null -ne $t.inheritanceProtected -and -not $t.inheritanceProtected){$templateIssues.Add('TEMPLATE_INHERITS')}
    if($null -ne $t.daclHash -and $t.daclHash -cne $Policy.approvedTemplateHash){$templateIssues.Add('TEMPLATE_HASH_DRIFT')}
    if($null -ne $t.ownerSid -and $Policy.approvedTemplateOwners -notcontains $t.ownerSid){$templateIssues.Add('TEMPLATE_OWNER_DRIFT')}
    $tUnknown=($null -eq $t.inheritanceProtected -or $null -eq $t.daclHash -or $null -eq $t.ownerSid)
    $ts=if($templateIssues.Count){'Fail'}elseif($tUnknown -or $Policy.mode -eq 'AuthorizedLab'){'Unknown'}else{'Pass'}
    $tv=if($templateIssues.Count){'High'}elseif($ts -eq 'Unknown'){'Medium'}else{'Low'}
    $tr=if($templateIssues.Count){$templateIssues -join ','}elseif($ts -eq 'Unknown'){'TEMPLATE_UNVERIFIED'}else{'TEMPLATE_BASELINE_MATCH'}
    New-SDFinding 'SD-TEMPLATE' $t.id $ts $tv "[$tr] DACL fingerprint=$($t.daclHash); inheritance protected=$($t.inheritanceProtected); owner=$($t.ownerSid)." "[$tr] Impressão digital DACL=$($t.daclHash); herança protegida=$($t.inheritanceProtected); proprietário=$($t.ownerSid)." 'Review the approved template baseline and authorized change history; do not edit automatically.' 'Revisar linha de base aprovada e histórico de mudanças; não editar automaticamente.'
    $index=@{};foreach($g in $Snapshot.groups){$index[$g.sid]=$g}
    $missingRoot=@($Policy.protectedGroupSids|Where-Object {-not $index.ContainsKey($_)}).Count -gt 0
    foreach($sid in $Policy.protectedGroupSids){if($index.ContainsKey($sid) -and $index[$sid].category -ne 'Security'){throw 'Configured protected group is not security.'}}
    $i=0
    foreach($o in $Snapshot.objects){
        $i++
        $incomplete=(-not $o.complete -or $missingRoot -or $Policy.mode -eq 'AuthorizedLab');$bounded=$false
        $protected=($Policy.protectedAccountSids -contains $o.sid -or $Policy.protectedGroupSids -contains $o.sid)
        $root=if($protected){$o.sid}else{''}
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $queue=[System.Collections.Generic.Queue[string]]::new()
        foreach($s in $o.parents){if($seen.Add($s)){$queue.Enqueue($s)}}
        $steps=0
        while($queue.Count -and -not $protected){
            $s=$queue.Dequeue();$steps++;if($steps -gt $MaxSteps){$bounded=$true;break}
            if(-not $index.ContainsKey($s)){$incomplete=$true;continue}
            $g=$index[$s];if(-not $g.complete){$incomplete=$true}
            # Unlike access-token path checks, AdminSDHolder protection also follows distribution membership.
            if($Policy.protectedGroupSids -contains $s){$protected=$true;$root=$s;break}
            foreach($p in $g.parents){if($seen.Add($p)){$queue.Enqueue($p)}}
        }
        $membership=if($protected){'Protected'}elseif($incomplete -or $bounded){'Unknown'}else{'NotProtected'}
        $issues=[System.Collections.Generic.List[string]]::new()
        $status='Unknown';$sev='Medium';$rule='EVIDENCE_INCOMPLETE'
        $recEn='Verify the current protected-membership scope and security descriptor visibility before deciding.';$recPt='Verificar o escopo de associação protegida e a visibilidade do descritor antes de decidir.'
        if($protected){
            if($o.adminCountRead -and $o.adminCount -ne 1){$issues.Add('PROTECTED_FLAG_NOT_1')}
            if($null -ne $o.inheritanceProtected -and -not $o.inheritanceProtected){$issues.Add('PROTECTED_INHERITS')}
            if($null -ne $o.daclHash -and $null -ne $t.daclHash -and $o.daclHash -cne $t.daclHash){$issues.Add('PROTECTED_DACL_DRIFT')}
            if($issues.Count){
                $status='Fail';
                $sev='High';
                $rule=$issues -join ',';
                $recEn='Review current protection, replication/SDProp timing and authorized ACL changes with the directory owner.';
                $recPt='Revisar proteção, tempo de replicação/SDProp e mudanças autorizadas de ACL com o responsável pelo diretório.'
            }
            elseif(-not $incomplete -and
                -not $bounded -and
                $ts -eq 'Pass' -and
                $o.adminCountRead -and
                $o.adminCount -eq 1 -and
                $o.inheritanceProtected -eq $true -and
                $null -ne $o.daclHash){
                $status='Pass';
                $sev='Low';
                $rule='PROTECTED_BASELINE_MATCH';
                $recEn='Retain evidence; do not restore inheritance on protected objects.';
                $recPt='Manter evidência; não restaurar herança em objetos protegidos.'
            }
        }elseif($membership -eq 'NotProtected'){
            if($o.adminCountRead -and
                $o.adminCount -eq 1){
                $status='Fail';
                $sev='Medium';
                $rule=if($o.inheritanceProtected -eq $true){
                    'POSSIBLE_RESIDUAL_PROTECTION'
                }else{
                    'POSSIBLE_RESIDUAL_ADMINCOUNT'
                };
                $recEn='Verify former membership, delegated access and approved exceptions; review remediation with the owner, not automatically.';
                $recPt='Verificar associação anterior, delegações e exceções aprovadas; revisar tratamento com o responsável, sem automatizar.'
            }
            elseif($o.inheritanceProtected -eq $true){$status='Unknown';$rule='BLOCKED_INHERITANCE_REVIEW';$recEn='Blocked inheritance may be intentional; verify approved exceptions.';$recPt='Herança bloqueada pode ser intencional; verificar exceções aprovadas.'}
            elseif($o.adminCountRead -and
                $o.inheritanceProtected -eq $false){
                $status='NotApplicable';
                $sev='Low';
                $rule='NO_PROTECTED_INDICATOR';
                $recEn='No indicator in this complete fixture; do not infer absence of administrative access.';
                $recPt='Sem indicador nesta amostra completa; não inferir ausência de acesso administrativo.'
            }
        }
        $detail="[$rule] Object=$($o.name); type=$($o.kind); SID=$($o.sid); membership=$membership; root=$root; adminCount=$($o.adminCount); read=$($o.adminCountRead); inheritanceProtected=$($o.inheritanceProtected); DACL=$($o.daclHash); limit=$bounded."
        $pt="[$rule] Objeto=$($o.name); tipo=$($o.kind); SID=$($o.sid); associação=$membership; raiz=$root; adminCount=$($o.adminCount); lido=$($o.adminCountRead); herança protegida=$($o.inheritanceProtected); DACL=$($o.daclHash); limite=$bounded."
        New-SDFinding ('SD-{0:D4}' -f $i) $o.id $status $sev $detail $pt $recEn $recPt
    }
}
Export-ModuleMember -Function Read-SDPolicy,Read-SDFixture,Get-SDLabSnapshot,Get-SDAuditFinding
