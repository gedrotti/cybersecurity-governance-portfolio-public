Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
# Exact ACE tuple comparison; never an effective-access calculation.
$script:KnownMask=0x1F01FF
$script:MutationMask=0x0D016B # create/delete child, validated/property write, delete tree, extended, delete, DACL, owner
$script:SensitiveMask=0xC0000
function Assert-DelKeys($Object,[string[]]$Keys){
    if($Object -isnot [System.Collections.IDictionary] -or $Object.Count -ne $Keys.Count){throw 'Invalid keys.'}
    foreach($k in $Keys){if(-not $Object.Contains($k)){throw "Missing key: $k"}}
}
function Test-DelSid($v){$v -is [string] -and $v -match '^S-1-(?:[0-9]+-){1,15}[0-9]+$'}
function Test-DelInt($v,$min,$max){($v -is [int] -or $v -is [long]) -and $v -ge $min -and $v -le $max}
function Test-DelGuid($v){$v -is [string] -and $v -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'}
function Get-DelAceKey($a){join-String -InputObject @($a.sid,$a.type,$a.mask,$a.objectGuid,$a.inheritedObjectGuid,$a.inheritanceFlags,$a.propagationFlags,$a.inherited) -Separator '|'}
function Assert-DelAce($a){
    Assert-DelKeys $a @('sid','type','mask','objectGuid','inheritedObjectGuid','inheritanceFlags','propagationFlags','inherited')
    if(-not(Test-DelSid $a.sid) -or
        $a.type -cnotin @('Allow',
        'Deny') -or
        -not(Test-DelInt $a.mask 1 4294967295) -or
        -not(Test-DelGuid $a.objectGuid) -or
        -not(Test-DelGuid $a.inheritedObjectGuid) -or
        -not(Test-DelInt $a.inheritanceFlags 0 3) -or
        -not(Test-DelInt $a.propagationFlags 0 3) -or
        $a.inherited -isnot [bool]){
        throw 'Invalid ACE.'
    }
}
function Read-DelPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-DelKeys $p @('schemaVersion','mode','domain','targets')
    if(-not(Test-DelInt $p.schemaVersion 1 1) -or $p.mode -cnotin @('Fixture','AuthorizedLab') -or $p.domain -isnot [string] -or $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$'){throw 'Invalid policy scope.'}
    if(($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')){throw 'Policy mode/domain mismatch.'}
    if($p.targets -isnot [array] -or $p.targets.Count -lt 1 -or $p.targets.Count -gt 1000){throw 'Invalid target catalog.'}
    $suffix=($p.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    $ids=@{};$dns=@{}
    foreach($t in $p.targets){
        Assert-DelKeys $t @('id','dn','tier','owners','inheritanceProtected','allowedAces')
        if($t.id -isnot [string] -or
            $t.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            $ids.ContainsKey($t.id) -or
            $t.dn -isnot [string] -or
            $t.dn -notmatch '^(?:OU|CN)=[A-Za-z0-9 _-]+(?:,(?:OU|CN)=[A-Za-z0-9 _-]+)*,' -or
            -not $t.dn.EndsWith(','+$suffix,
            [StringComparison]::OrdinalIgnoreCase) -or
            $dns.ContainsKey($t.dn) -or
            $t.tier -cnotin @('Tier0',
            'Tier1',
            'Tier2') -or
            $t.inheritanceProtected -isnot [bool]){
            throw 'Invalid target.'
        }
        # Reject ambiguous escaped/multivalued DNs; only simple lab paths supported.
        $prefix=$t.dn.Substring(0,$t.dn.Length-$suffix.Length-1)
        if($prefix -notmatch '^(?:OU|CN)=[A-Za-z0-9 _-]+(?:,(?:OU|CN)=[A-Za-z0-9 _-]+)*$'){throw 'Unsupported DN.'}
        if($p.mode -eq 'Fixture' -and $prefix -cnotmatch '^(?:OU|CN)=LAB-[A-Z0-9-]+(?:,(?:OU|CN)=LAB-[A-Z0-9-]+)*$'){throw 'Synthetic DN required.'}
        $ids[$t.id]=1;$dns[$t.dn]=1
        if($t.owners -isnot [array] -or $t.owners.Count -lt 1 -or @($t.owners|Sort-Object -Unique).Count -ne $t.owners.Count){throw 'Invalid owners.'}
        foreach($s in $t.owners){if(-not(Test-DelSid $s)){throw 'Invalid owner SID.'}}
        if($t.allowedAces -isnot [array] -or $t.allowedAces.Count -gt 1000){throw 'Invalid ACE policy.'}
        $keys=@{}
        foreach($a in $t.allowedAces){Assert-DelAce $a;$k=Get-DelAceKey $a;if($keys.ContainsKey($k)){throw 'Duplicate policy ACE.'};$keys[$k]=1}
    }
    $p
}
function Read-DelFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-DelKeys $x @('targets')
    if($x.targets -isnot [array] -or $x.targets.Count -gt 1000){throw 'Invalid snapshot.'}
    $ids=@{}
    foreach($t in $x.targets){
        Assert-DelKeys $t @('id','ownerSid','inheritanceProtected','daclState','complete','aces')
        if($t.id -isnot [string] -or
            $t.id -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            $ids.ContainsKey($t.id) -or
            ($null -ne $t.ownerSid -and
            -not(Test-DelSid $t.ownerSid)) -or
            ($null -ne $t.inheritanceProtected -and
            $t.inheritanceProtected -isnot [bool]) -or
            $t.daclState -cnotin @('Present',
            'Null',
            'Unreadable') -or
            $t.complete -isnot [bool] -or
            $t.aces -isnot [array] -or
            $t.aces.Count -gt 1000){
            throw 'Invalid target evidence.'
        }
        if($t.daclState -ne 'Present' -and ($t.aces.Count -or $t.complete)){throw 'Inconsistent descriptor evidence.'}
        $ids[$t.id]=1
        foreach($a in $t.aces){Assert-DelAce $a}
    }
    $x
}
function New-DelFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){
    [pscustomobject][ordered]@{id=$id;module='delegation-audit';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}
}
function Get-DelAuditFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
    $index=@{};foreach($x in $Snapshot.targets){$index[$x.id]=$x}
    $policyIds=@{};foreach($t in $Policy.targets){$policyIds[$t.id]=1}
    foreach($id in $index.Keys){if(-not $policyIds.ContainsKey($id)){throw 'Snapshot target outside policy.'}}
    $i=0
    foreach($t in $Policy.targets){
        $i++;$subject=$t.id;$prefix='DEL-{0:D4}' -f $i
        $reviewEn='Review with the directory owner; verify change approval and impact before any manual remediation.'
        $reviewPt='Revisar com o responsável pelo diretório; validar aprovação e impacto antes de qualquer tratamento manual.'
        if(-not $index.ContainsKey($subject)){
            New-DelFinding "$prefix-T" $subject Unknown Medium "[TARGET_MISSING] $($t.dn)" "[TARGET_MISSING] $($t.dn)" $reviewEn $reviewPt
            continue
        }
        $x=$index[$subject];$complete=$x.complete -and $x.daclState -eq 'Present' -and $Policy.mode -eq 'Fixture'
        $allowed=@{};foreach($a in $t.allowedAces){$allowed[(Get-DelAceKey $a)]=1}
        $seen=@{};$issues=[System.Collections.Generic.List[string]]::new()
        if($null -ne $x.ownerSid -and $t.owners -notcontains $x.ownerSid){$issues.Add('OWNER_DRIFT')}
        if($null -ne $x.inheritanceProtected -and $x.inheritanceProtected -ne $t.inheritanceProtected){$issues.Add('INHERITANCE_DRIFT')}
        if($x.daclState -eq 'Null'){$issues.Add('NULL_DACL_REVIEW')}
        $unknown= -not $complete -or $null -eq $x.ownerSid -or $null -eq $x.inheritanceProtected
        $n=0
        foreach($a in $x.aces){
            $n++;$key=Get-DelAceKey $a;$duplicate=$seen.ContainsKey($key);$seen[$key]=1
            $matched=$allowed.ContainsKey($key);$mask=[long]$a.mask
            $unknownBits=($mask -band (-bnot [long]$script:KnownMask)) -ne 0
            $mutation=($mask -band $script:MutationMask) -ne 0
            $sensitive=($mask -band $script:SensitiveMask) -ne 0
            $status='Unknown';$severity='Medium';$code='ACE_UNVERIFIED'
            if($duplicate){$code='DUPLICATE_ACE_REVIEW';$unknown=$true}
            elseif($unknownBits){$code='UNSUPPORTED_MASK';$unknown=$true}
            elseif($matched -and $complete){$status='Pass';$severity='Low';$code='EXACT_POLICY_MATCH'}
            elseif($matched){$code='MATCH_INCOMPLETE';$unknown=$true}
            elseif($a.type -eq 'Deny'){$code='UNAPPROVED_DENY_REVIEW';$unknown=$true}
            elseif($mutation){
                $status='Fail';$severity=if($sensitive -and $t.tier -eq 'Tier0'){'Critical'}elseif($sensitive -or $t.tier -eq 'Tier0'){'High'}else{'Medium'}
                $code=if($sensitive){'UNAPPROVED_CONTROL_ACE'}else{'UNAPPROVED_MUTATION_ACE'}
                $issues.Add('UNAPPROVED_ALLOW')
            }
            elseif($complete){$status='NotApplicable';$severity='Low';$code='NON_MUTATING_ALLOW'}
            else{$code='NON_MUTATING_INCOMPLETE';$unknown=$true}
            $rights=@(foreach($pair in @(@(1,
                'CreateChild'),
                @(2,
                'DeleteChild'),
                @(4,
                'ListChildren'),
                @(8,
                'Self'),
                @(16,
                'ReadProperty'),
                @(32,
                'WriteProperty'),
                @(64,
                'DeleteTree'),
                @(128,
                'ListObject'),
                @(256,
                'ExtendedRight'),
                @(65536,
                'Delete'),
                @(131072,
                'ReadControl'),
                @(262144,
                'WriteDacl'),
                @(524288,
                'WriteOwner'),
                @(1048576,
                'Synchronize'))){
                if(($mask -band $pair[0]) -ne 0){
                    $pair[1]
                }
            })
            $details="SID=$($a.sid); rights=$($rights -join '+'); type=$($a.type); mask=$mask; objectGuid=$($a.objectGuid); inheritedObjectGuid=$($a.inheritedObjectGuid); inheritanceFlags=$($a.inheritanceFlags); propagationFlags=$($a.propagationFlags); inherited=$($a.inherited); tier=$($t.tier)"
            $aceRecEn=$reviewEn;$aceRecPt=$reviewPt
            if($status -eq 'Fail'){
                $aceRecEn=if($a.inherited){'Trace the originating parent delegation; validate scope and replace only through approved change.'}else{'Validate the business need; narrow the ACE to the approved trustee, right and object scope through change control.'}
                $aceRecPt=if($a.inherited){'Rastrear a delegação de origem no contêiner pai; validar escopo e substituir somente por mudança aprovada.'}else{'Validar necessidade de negócio; restringir a ACE ao titular, direito e escopo aprovados mediante controle de mudanças.'}
            }elseif($code -eq 'UNAPPROVED_DENY_REVIEW'){
                $aceRecEn='Review deny precedence, group membership and actual authorization separately; do not remove the deny automatically.';
                $aceRecPt='Revisar precedência de negação, grupos e autorização efetiva separadamente; não remover a negação automaticamente.'
            }
            New-DelFinding ("$prefix-A{0:D4}" -f $n) $subject $status $severity "[$code] $details" "[$code] $details" $aceRecEn $aceRecPt
        }
        $missing=@($allowed.Keys|Where-Object {-not $seen.ContainsKey($_)}|Sort-Object)
        if($complete -and $missing.Count){$issues.Add('BASELINE_ACE_MISSING')}
        $status=if($issues.Count){'Fail'}elseif($unknown){'Unknown'}else{'Pass'}
        $severity=if($x.daclState -eq 'Null'){'Critical'}elseif($issues.Count){'High'}elseif($unknown){'Medium'}else{'Low'}
        $code=if($issues.Count){($issues|Sort-Object -Unique) -join ','}elseif($unknown){'TARGET_EVIDENCE_INCOMPLETE'}else{'TARGET_SCOPED_MATCH'}
        $details="DN=$($t.dn); tier=$($t.tier); owner=$($x.ownerSid); inheritanceProtected=$($x.inheritanceProtected); DACL=$($x.daclState); ACEs=$($x.aces.Count); missingBaseline=$($missing.Count); complete=$complete"
        New-DelFinding "$prefix-T" $subject $status $severity "[$code] $details" "[$code] $details" $reviewEn $reviewPt
    }
}
function Initialize-DelAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-DelDomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-DelObject($DN,$Server){Get-ADObject -Identity $DN -Server $Server -Properties nTSecurityDescriptor -ErrorAction Stop}
function Convert-DelDescriptor($Descriptor){
    $r=@{ownerSid=$null;inheritanceProtected=$null;daclState='Unreadable';complete=$false;aces=@()}
    if($null -eq $Descriptor){return $r}
    try{$r.ownerSid=[string]$Descriptor.GetOwner([Security.Principal.SecurityIdentifier]);$r.inheritanceProtected=[bool]$Descriptor.AreAccessRulesProtected}catch{}
    try{
        $raw=[Security.AccessControl.RawSecurityDescriptor]::new($Descriptor.GetSecurityDescriptorBinaryForm(),0)
        if($null -eq $raw.DiscretionaryAcl){
            # Only label a null DACL when its presence flag is explicit; partial descriptors remain unreadable.
            if(($raw.ControlFlags -band [Security.AccessControl.ControlFlags]::DiscretionaryAclPresent) -ne 0){$r.daclState='Null'}
            return $r
        }
        if($raw.DiscretionaryAcl.Count -gt 1000){throw 'ACL limit exceeded.'}
        $rules=@($Descriptor.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]))
        if($rules.Count -gt 1000){throw 'ACL limit exceeded.'}
        $r.aces=@(foreach($a in $rules){
            $ace=@{
                sid=[string]$a.IdentityReference;
                type=[string]$a.AccessControlType;
                mask=[long]$a.ActiveDirectoryRights;
                objectGuid=$a.ObjectType.ToString();
                inheritedObjectGuid=$a.InheritedObjectType.ToString();
                inheritanceFlags=[int]$a.InheritanceFlags;
                propagationFlags=[int]$a.PropagationFlags;
                inherited=[bool]$a.IsInherited
            }
            Assert-DelAce $ace;$ace
        })
        $r.daclState='Present'
        # Raw/managed view may omit unsupported ACEs; no lab completeness or negative inference.
    }catch{$r.daclState='Unreadable';$r.aces=@()}
    $r
}
function Get-DelLabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    $basePrefix=$SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1)
    if($basePrefix -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
    foreach($t in $Policy.targets){if($t.dn -ne $SearchBase -and -not $t.dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Target outside authorized OU.'}}
    Initialize-DelAD
    $d=Read-DelDomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $targets=@(foreach($t in $Policy.targets){
        try{$o=Read-DelObject $t.dn $Server}catch{continue}
        if($o.DistinguishedName -ne $t.dn){throw 'Returned object differs.'}
        $descriptor=$null;if($null -ne $o.PSObject.Properties["nTSecurityDescriptor"]){$descriptor=$o.nTSecurityDescriptor};$r=Convert-DelDescriptor $descriptor;$r.id=$t.id;$r.complete=$false;$r
    })
    @{targets=$targets}
}
Export-ModuleMember -Function Read-DelPolicy,Read-DelFixture,Get-DelAuditFinding,Get-DelLabSnapshot
