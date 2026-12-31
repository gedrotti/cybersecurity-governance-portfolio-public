Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-PrivilegeKeys {
    param([System.Collections.IDictionary]$Object,[string[]]$Keys)
    if ($null -eq $Object -or $Object.Count -ne $Keys.Count) {throw 'Invalid object keys.'}
    foreach($key in $Keys){if(-not $Object.Contains($key)){throw "Missing key: $key"}}
}
function Read-PrivilegePolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable
    Assert-PrivilegeKeys $p @('schemaVersion','mode','domain','tierPrefixes','tierGroups')
    if($p.schemaVersion -isnot [long] -and $p.schemaVersion -isnot [int]){throw 'Invalid schema type.'}
    if($p.schemaVersion -ne 1 -or $p.mode -cnotin @('Fixture','AuthorizedLab')){throw 'Unsupported schema or mode.'}
    if($p.domain -isnot [string] -or $p.domain -notmatch '^[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?\.[a-z0-9]+$'){throw 'Invalid domain.'}
    if($p.mode -ceq 'Fixture' -and $p.domain -cne 'corp.example.com'){throw 'Fixture scope only.'}
    if($p.mode -ceq 'AuthorizedLab' -and $p.domain -eq 'corp.example.com'){throw 'Configure an explicit authorized lab domain.'}
    Assert-PrivilegeKeys $p.tierPrefixes @('ADM0','ADM1','ADM2')
    Assert-PrivilegeKeys $p.tierGroups @('ADM0','ADM1','ADM2')
    $prefixes=[System.Collections.Generic.List[string]]::new()
    $sids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($tier in @('ADM0','ADM1','ADM2')){
        $prefix=$p.tierPrefixes[$tier]
        if($prefix -isnot [string] -or $prefix -notmatch '^[a-z0-9][a-z0-9_-]{1,14}[-_]$'){throw 'Invalid tier prefix.'}
        foreach($old in $prefixes){if($prefix.StartsWith($old,[StringComparison]::OrdinalIgnoreCase) -or $old.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)){throw 'Overlapping tier prefixes.'}}
        $prefixes.Add($prefix)
        $groups=$p.tierGroups[$tier]
        if($groups -isnot [array] -or $groups.Count -eq 0){throw 'Every tier requires a nonempty SID array.'}
        foreach($sid in $groups){
            if($sid -isnot [string] -or $sid -notmatch '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$' -or -not $sids.Add($sid)){throw 'Invalid or duplicate group SID.'}
        }
    }
    $p
}
function Read-PrivilegeFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $raw=Get-Content -LiteralPath $Path -Raw
    if(-not $raw.TrimStart().StartsWith('[')){throw 'Expected array.'}
    $rows=ConvertFrom-Json -InputObject $raw -AsHashtable -NoEnumerate
    $ids=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $names=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($r in $rows){
        Assert-PrivilegeKeys $r @('id','name','enabled','mappedGroupSids','evidenceComplete')
        if($r.id -isnot [string] -or $r.id -cnotmatch '^LAB-U[0-9]{3,8}$' -or -not $ids.Add($r.id)){throw 'Invalid or duplicate fixture ID.'}
        if($r.name -isnot [string] -or $r.name -notmatch '^[a-z0-9][a-z0-9_.-]{0,63}$' -or -not $names.Add($r.name)){throw 'Invalid or duplicate fixture account name.'}
        if($r.enabled -isnot [bool] -or $r.evidenceComplete -isnot [bool] -or $r.mappedGroupSids -isnot [array]){throw 'Invalid fixture data types.'}
        $seen=[System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach($sid in $r.mappedGroupSids){if($sid -isnot [string] -or $sid -notmatch '^S-1-5-(?:21-\d+-\d+-\d+-\d+|32-\d+)$' -or -not $seen.Add($sid)){throw 'Invalid or duplicate observed SID.'}}
        [pscustomobject]$r
    }
}
function Initialize-PrivilegeAD {
    if(-not $IsWindows){throw 'Windows with the ActiveDirectory RSAT module is required.'}
    Import-Module ActiveDirectory -ErrorAction Stop
}
function Read-PrivilegeADDomain($Domain,$Server) {
    Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop
}
function Read-PrivilegeADGroup($Sid,$Server) {
    Get-ADGroup -Identity $Sid -Server $Server -Properties DistinguishedName,GroupCategory -ErrorAction Stop
}
function Read-PrivilegeADUsers($SearchBase,$Server) {
    Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties memberOf,primaryGroupID,Enabled -ResultPageSize 500 -ErrorAction Stop
}
function Get-PrivilegeLabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,
        [Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,
        [switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit lab-only authorization and policy are required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Server must be an explicit FQDN in the configured lab domain.'}
    $suffix=($Policy.domain.Split('.') | ForEach-Object {"DC=$_"}) -join ','
    if($SearchBase -notmatch '^OU=' -or -not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'An explicit OU in the lab domain is required.'}
    Initialize-PrivilegeAD
    $domain=Read-PrivilegeADDomain $Policy.domain $Server
    if($domain.DNSRoot -ne $Policy.domain -or $domain.DistinguishedName -ne $suffix){throw 'Domain validation failed.'}
    $groups=@{}
    foreach($tier in @('ADM0','ADM1','ADM2')){
        foreach($sid in $Policy.tierGroups[$tier]){
            $group=Read-PrivilegeADGroup $sid $Server
            if([string]$group.SID -ne $sid -or $group.GroupCategory -ne 'Security'){throw "Configured SID is not a matching security group: $sid"}
            $groups[$sid]=[string]$group.DistinguishedName
        }
    }
    # Direct memberOf plus primaryGroupID only. Do not infer effective access or recurse.
    $users=@(Read-PrivilegeADUsers $SearchBase $Server)
    foreach($u in $users){
        $matched=[System.Collections.Generic.List[string]]::new()
        $userSid=[string]$u.SID
        if($userSid -notmatch '^S-1-5-21-\d+-\d+-\d+-\d+$' -or [string]$u.primaryGroupID -notmatch '^\d+$' -or $u.Enabled -isnot [bool]){throw 'Incomplete or invalid account identity fields.'}
        $primary=($userSid -replace '-\d+$','') + '-' + [string]$u.primaryGroupID
        foreach($sid in $groups.Keys){if($sid -eq $primary -or @($u.memberOf) -contains $groups[$sid]){$matched.Add($sid)}}
        # Directory attribute visibility is not established by a successful query. Never auto-pass a lab account.
        [pscustomobject]@{id=[string]$u.ObjectGUID;name=[string]$u.SamAccountName;enabled=[bool]$u.Enabled;mappedGroupSids=@($matched | Sort-Object);evidenceComplete=$false}
    }
}
function Invoke-PrivilegeAssessment {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Accounts)
    $map=@{}
    foreach($tier in @('ADM0','ADM1','ADM2')){foreach($sid in $Policy.tierGroups[$tier]){$map[$sid]=$tier}}
    $n=0
    foreach($account in $Accounts){
        $n++;$expected='Standard'
        foreach($tier in @('ADM0','ADM1','ADM2')){if($account.name.StartsWith($Policy.tierPrefixes[$tier],[StringComparison]::OrdinalIgnoreCase)){$expected=$tier;break}}
        $observed=@($account.mappedGroupSids | Where-Object {$map.ContainsKey($_)} | ForEach-Object {$map[$_]} | Sort-Object -Unique)
        $unmapped=@($account.mappedGroupSids | Where-Object {-not $map.ContainsKey($_)})
        $other=@($observed | Where-Object {$_ -ne $expected})
        $status='Unknown';$severity='Medium';$rule='EVIDENCE_INCOMPLETE'
        $en='Evidence is incomplete or contains unmapped SIDs.';$pt='Evidência incompleta ou contém SIDs não mapeados.'
        $recEn='Review source completeness and the approved SID catalog.';$recPt='Revisar a completude da fonte e o catálogo de SIDs aprovado.'
        if($other.Count -gt 0){
            $status='Fail';$severity=if($other -contains 'ADM0'){'Critical'}else{'High'};$rule='TIER_MISMATCH'
            $en='Configured privileged group outside the account naming tier.';$pt='Grupo privilegiado configurado fora da camada nominal da conta.'
            $recEn='Validate authorization and remove or reassign incompatible access through change control.';$recPt='Validar autorização e remover ou reatribuir acesso incompatível mediante gestão de mudanças.'
        }elseif(-not $account.enabled -and $observed.Count -gt 0){
            $status='Fail';$severity=if($observed -contains 'ADM0'){'Critical'}else{'High'};$rule='DISABLED_PRIVILEGE'
            $en='Disabled account retains a configured privileged membership.';$pt='Conta desabilitada mantém associação privilegiada configurada.'
            $recEn='Review retention needs and revoke residual access only after approval.';$recPt='Revisar necessidade de retenção e revogar acesso residual somente após aprovação.'
        }elseif($account.evidenceComplete -and $unmapped.Count -eq 0){
            if($expected -eq 'Standard'){
                $status='NotApplicable';$severity='Low';$rule='NO_MAPPED_PRIVILEGE'
                $en='No configured direct or primary privileged group observed.';$pt='Nenhum grupo privilegiado direto ou primário configurado observado.'
                $recEn='Do not infer absence of effective access; review indirect paths separately.';$recPt='Não inferir ausência de acesso efetivo; avaliar caminhos indiretos separadamente.'
            }elseif($observed.Count -eq 0){
                $status='Fail';$severity='Medium';$rule='NAMED_WITHOUT_GROUP'
                $en='Named tier has no mapped direct or primary group in the complete fixture.';$pt='Camada nominal sem grupo direto ou primário mapeado na amostra completa.'
                $recEn='Confirm ownership and intended role; do not automatically grant access.';$recPt='Confirmar responsável e função pretendida; não conceder acesso automaticamente.'
            }else{
                $status='Pass';$severity='Low';$rule='DIRECT_TIER_MATCH'
                $en='Observed configured memberships match the declared naming tier.';$pt='Associações configuradas observadas coincidem com a camada nominal.'
                $recEn='Retain evidence and validate indirect access and logon restrictions separately.';$recPt='Manter evidência e validar acessos indiretos e restrições de logon separadamente.'
            }
        }
        $obs=if($observed.Count){$observed -join ', '}else{'none/nenhum'}
        $sidEvidence=if(@($account.mappedGroupSids).Count){$account.mappedGroupSids -join ", "}else{"none/nenhum"}
        $context="[$rule] Name=$($account.name); expected=$expected; observed=$obs; enabled=$($account.enabled); complete=$($account.evidenceComplete); unmapped=$($unmapped.Count); SIDs=$sidEvidence."
        [pscustomobject][ordered]@{id=('PRIV-{0:D4}' -f $n);module='privileged-account-audit';subject=$account.id;status=$status;severity=$severity;detailEn="$context $en";detailPt="$context $pt";recommendationEn=$recEn;recommendationPt=$recPt}
    }
}
Export-ModuleMember -Function Read-PrivilegePolicy,Read-PrivilegeFixture,Get-PrivilegeLabSnapshot,Invoke-PrivilegeAssessment
