Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
function Assert-OAKeys($o,[string[]]$keys){
    if($o -isnot [System.Collections.IDictionary] -or $o.Count -ne $keys.Count){throw 'Invalid keys.'}
    foreach($k in $keys){if(-not $o.Contains($k)){throw "Missing key: $k"}}
}
function Test-OAGuid($v){$v -is [string] -and $v -match '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' -and $v -ne '00000000-0000-0000-0000-000000000000'}
function Test-OAText($v,$max){$null -eq $v -or ($v -is [string] -and -not [string]::IsNullOrWhiteSpace($v) -and $v.Length -le $max)}
function Read-OAPolicy {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $p=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-OAKeys $p @('schemaVersion','mode','domain','registryComplete','registry')
    if(($p.schemaVersion -isnot [int] -and
        $p.schemaVersion -isnot [long]) -or
        $p.schemaVersion -ne 1 -or
        $p.mode -cnotin @('Fixture',
        'AuthorizedLab') -or
        $p.domain -isnot [string] -or
        $p.domain -notmatch '^[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9]+(?:[a-z0-9-]*[a-z0-9])?)+$' -or
        (($p.mode -eq 'Fixture') -ne ($p.domain -ceq 'corp.example.com')) -or
        $p.registryComplete -isnot [bool] -or
        $p.registry -isnot [array] -or
        $p.registry.Count -gt 20000){
        throw 'Invalid policy or registry.'
    }
    $ids=@{};$employmentByPerson=@{}
    foreach($r in $p.registry){
        Assert-OAKeys $r @('guid','kind','employeeId','employment','ownerGuid','department','approvedNoManager')
        if(-not(Test-OAGuid $r.guid) -or
            $ids.ContainsKey($r.guid) -or
            $r.kind -cnotin @('Human',
            'Service',
            'Shared',
            'Emergency') -or
            -not(Test-OAText $r.employeeId 64) -or
            -not(Test-OAText $r.department 128) -or
            ($null -ne $r.ownerGuid -and
            -not(Test-OAGuid $r.ownerGuid)) -or
            $r.approvedNoManager -isnot [bool]){
            throw 'Invalid or duplicate registry record.'
        }
        if($r.kind -eq 'Human'){
            if($r.employment -cnotin @('Active','Leave','Separated','Unknown') -or $null -eq $r.employeeId -or ($r.approvedNoManager -and $null -ne $r.ownerGuid)){throw 'Invalid human registry record.'}
            if($employmentByPerson.ContainsKey($r.employeeId) -and $employmentByPerson[$r.employeeId] -cne $r.employment){throw 'Conflicting employment states for same employee ID.'}
            $employmentByPerson[$r.employeeId]=$r.employment
        }elseif($r.employment -cne 'NotApplicable' -or $null -ne $r.employeeId -or $r.approvedNoManager){throw 'Invalid nonhuman registry record.'}
        if($p.mode -eq 'Fixture' -and (($null -ne $r.employeeId -and $r.employeeId -cnotmatch '^LAB-[A-Z0-9-]+$') -or ($null -ne $r.department -and $r.department -cnotmatch '^LAB-[A-Z0-9-]+$'))){throw 'Synthetic registry data required.'}
        $ids[$r.guid]=1
    }
    $p
}
function Read-OAFixture {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Path)
    $x=Get-Content -LiteralPath $Path -Raw|ConvertFrom-Json -AsHashtable
    Assert-OAKeys $x @('inventoryComplete','accounts')
    if($x.inventoryComplete -isnot [bool] -or $x.accounts -isnot [array] -or $x.accounts.Count -gt 20000){throw 'Invalid inventory.'}
    $ids=@{};$guids=@{}
    foreach($a in $x.accounts){
        Assert-OAKeys $a @('id','guid','name','enabled','employeeId','employeeIdRead','department','departmentRead','managerState','managerGuid','complete')
        if($a.id -isnot [string] -or
            $a.id -cnotmatch '^LAB-O\d{3,8}$' -or
            $ids.ContainsKey($a.id) -or
            -not(Test-OAGuid $a.guid) -or
            $guids.ContainsKey($a.guid) -or
            $a.name -isnot [string] -or
            $a.name -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            ($null -ne $a.enabled -and
            $a.enabled -isnot [bool]) -or
            $a.employeeIdRead -isnot [bool] -or
            $a.departmentRead -isnot [bool] -or
            $a.complete -isnot [bool] -or
            $a.managerState -cnotin @('Resolved',
            'Absent',
            'Unresolved',
            'Unreadable')){
            throw 'Invalid account.'
        }
        if(-not(Test-OAText $a.employeeId 64) -or
            -not(Test-OAText $a.department 128) -or
            ($null -ne $a.employeeId -and
            ($a.employeeId -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            -not $a.employeeIdRead)) -or
            ($null -ne $a.department -and
            ($a.department -cnotmatch '^LAB-[A-Z0-9-]+$' -or
            -not $a.departmentRead))){
            throw 'Invalid employee/department evidence.'
        }
        if(($a.managerState -eq 'Resolved' -and -not(Test-OAGuid $a.managerGuid)) -or ($a.managerState -ne 'Resolved' -and $null -ne $a.managerGuid)){throw 'Invalid manager evidence.'}
        $ids[$a.id]=1;$guids[$a.guid]=1
    }
    $x
}
function New-OAFinding($id,$subject,$status,$severity,$en,$pt,$recEn,$recPt){
    [pscustomobject][ordered]@{id=$id;module='orphan-accounts';subject=$subject;status=$status;severity=$severity;detailEn=$en;detailPt=$pt;recommendationEn=$recEn;recommendationPt=$recPt}
}
function Get-OAAuditFinding {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][System.Collections.IDictionary]$Snapshot)
    $registry=@{};foreach($r in $Policy.registry){$registry[$r.guid]=$r}
    $inventory=@{};foreach($a in $Snapshot.accounts){$inventory[$a.guid]=$a}
    $scopeComplete=$Policy.mode -eq 'Fixture' -and $Policy.registryComplete -and $Snapshot.inventoryComplete
    if(-not $scopeComplete){
        New-OAFinding 'OA-SCOPE' 'INVENTORY' Unknown Medium 'Registry/inventory completeness is unverified.' 'Completude do cadastro/inventário não comprovada.' 'Verify authoritative identity records and scope.' 'Validar cadastro autorizado de identidades e escopo.'
    }elseif($Snapshot.accounts.Count -eq 0){
        New-OAFinding 'OA-SCOPE' 'INVENTORY' NotApplicable Low 'Empty complete synthetic inventory.' 'Inventário fictício completo e vazio.' 'Confirm expected population.' 'Confirmar população esperada.'
    }
    $i=0
    foreach($a in $Snapshot.accounts){
        $i++;$r=$registry[$a.guid];$issues=[System.Collections.Generic.List[string]]::new();$unknown=[System.Collections.Generic.List[string]]::new()
        $complete=$scopeComplete -and $a.complete;$status='Unknown';$severity='Medium'
        $kind=if($null -ne $r){$r.kind}else{'Unclassified'};$emp=if($null -ne $r){$r.employment}else{'Unknown'}
        $owner=if($null -ne $r){$r.ownerGuid}else{$null}
        $recEn='Validate the authoritative registry and evidence with IAM and the business owner before any treatment.'
        $recPt='Validar o cadastro autorizado e evidências com IAM e o responsável de negócio antes de qualquer tratamento.'
        if($a.enabled -eq $false){$status='NotApplicable';$severity='Low';$issues.Add('DISABLED_OUT_OF_SCOPE')}
        elseif($null -eq $a.enabled){$unknown.Add('ENABLED_UNREADABLE')}
        else{
            if($null -eq $r){
                if($Policy.registryComplete){$issues.Add('UNREGISTERED_IDENTITY')}else{$unknown.Add('REGISTRY_UNVERIFIED')}
            }else{
                if($r.kind -eq 'Human'){
                    if($r.employment -eq 'Separated'){$issues.Add('SEPARATED_PERSON')}
                    elseif($r.employment -in @('Unknown','Leave')){$unknown.Add('EMPLOYMENT_REVIEW')}
                    if(-not $a.employeeIdRead){$unknown.Add('EMPLOYEE_ID_UNREADABLE')}
                    elseif($null -eq $a.employeeId){$issues.Add('EMPLOYEE_ID_MISSING')}
                    elseif($a.employeeId -cne $r.employeeId){$issues.Add('EMPLOYEE_ID_MISMATCH')}
                    if($a.managerState -eq 'Absent'){
                        if(-not $r.approvedNoManager){$issues.Add('MANAGER_MISSING')}
                    }elseif($a.managerState -in @('Unresolved','Unreadable')){$unknown.Add('MANAGER_UNVERIFIED')}
                    elseif($a.managerGuid -eq $a.guid){$issues.Add('SELF_MANAGER')}
                    elseif($a.managerGuid -ne $owner){$issues.Add('MANAGER_MISMATCH')}
                }
                if($null -ne $r.department){
                    if(-not $a.departmentRead){$unknown.Add('DEPARTMENT_UNREADABLE')}
                    elseif($null -eq $a.department){$issues.Add('DEPARTMENT_MISSING')}
                    elseif($a.department -ine $r.department){$issues.Add('DEPARTMENT_MISMATCH')}
                }else{$unknown.Add('REGISTRY_DEPARTMENT_UNSET')}
                if($null -eq $owner){
                    if(-not ($r.kind -eq 'Human' -and $r.approvedNoManager)){$issues.Add('OWNER_NOT_REGISTERED')}
                }elseif($owner -eq $a.guid){$issues.Add('SELF_OWNER')}
                elseif(-not $inventory.ContainsKey($owner)){$unknown.Add('OWNER_OUTSIDE_CAPTURE')}
                else{
                    $o=$inventory[$owner];$or=$registry[$owner]
                    if(-not $o.complete -or $null -eq $o.enabled){$unknown.Add('OWNER_STATE_UNVERIFIED')}
                    elseif($o.enabled -eq $false){$issues.Add('OWNER_DISABLED')}
                    if($null -eq $or){$unknown.Add('OWNER_REGISTRY_UNVERIFIED')}
                    elseif($or.kind -ne 'Human'){$issues.Add('OWNER_NOT_HUMAN')}
                    elseif($or.employment -eq 'Separated'){$issues.Add('OWNER_SEPARATED')}
                    elseif($or.employment -ne 'Active'){$unknown.Add('OWNER_EMPLOYMENT_REVIEW')}
                    if($null -ne $or -and $or.kind -eq 'Human'){
                        if(-not $o.complete -or -not $o.employeeIdRead){$unknown.Add('OWNER_EMPLOYEE_ID_UNVERIFIED')}
                        elseif($o.employeeId -cne $or.employeeId){$issues.Add('OWNER_EMPLOYEE_ID_MISMATCH')}
                    }
                }
                # A resolved observed manager different from the registered owner may itself be disabled.
                if($r.kind -eq 'Human' -and $a.managerState -eq 'Resolved' -and $a.managerGuid -ne $owner -and $a.managerGuid -ne $a.guid){
                    if(-not $inventory.ContainsKey($a.managerGuid)){$unknown.Add('MANAGER_OUTSIDE_CAPTURE')}
                    elseif(-not $inventory[$a.managerGuid].complete -or $null -eq $inventory[$a.managerGuid].enabled){$unknown.Add('MANAGER_STATE_UNVERIFIED')}
                    elseif($inventory[$a.managerGuid].enabled -eq $false){$issues.Add('MANAGER_DISABLED')}
                }
            }
            if(-not $complete){$unknown.Add('SCOPE_OR_ACCOUNT_INCOMPLETE')}
            if($issues.Count){
                $severity=if($issues.Contains('SEPARATED_PERSON')){
                    'Critical'
                }elseif(@($issues|Where-Object {
                    $_ -in @('UNREGISTERED_IDENTITY',
                        'OWNER_NOT_REGISTERED',
                        'OWNER_DISABLED',
                        'OWNER_SEPARATED',
                        'OWNER_NOT_HUMAN',
                        'OWNER_EMPLOYEE_ID_MISMATCH',
                        'SELF_OWNER',
                        'SELF_MANAGER',
                        'MANAGER_DISABLED')
                }).Count){
                    'High'
                }else{
                    'Medium'
                }
                if($complete){$status='Fail'}
                if($issues.Contains('SEPARATED_PERSON')){
                    $recEn='Confirm separation with HR, validate alternate identity or retention requirements, and initiate approved offboarding review.';
                    $recPt='Confirmar desligamento com RH, validar identidade alternativa ou requisitos de retenção e iniciar revisão autorizada de offboarding.'
                }
                elseif($issues.Contains('OWNER_NOT_REGISTERED') -or
                    $issues.Contains('OWNER_DISABLED') -or
                    $issues.Contains('OWNER_SEPARATED')){
                    $recEn='Assign or revalidate an accountable human owner via approved change; confirm dependencies before treatment.';
                    $recPt='Atribuir ou revalidar responsável humano mediante mudança aprovada; confirmar dependências antes do tratamento.'
                }
            }elseif($unknown.Count -eq 0){$status='Pass';$severity='Low';$issues.Add('SCOPED_REGISTRY_MATCH')}
        }
        $rules=@($issues)+@($unknown);if($status -eq 'Unknown' -and $rules.Count -eq 0){$rules=@('EVIDENCE_INCOMPLETE')}
        $code=$rules -join ','
        $expectedEmployee=if($null -ne $r){$r.employeeId}else{''};$expectedDept=if($null -ne $r){$r.department}else{''}
        $details="name=$($a.name); GUID=$($a.guid); enabled=$($a.enabled); kind=$kind; employment=$emp; employeeId=$($a.employeeId); expectedEmployeeId=$expectedEmployee; employeeIdRead=$($a.employeeIdRead); department=$($a.department); expectedDepartment=$expectedDept; departmentRead=$($a.departmentRead); managerState=$($a.managerState); managerGuid=$($a.managerGuid); registeredOwner=$owner; complete=$complete"
        New-OAFinding ('OA-{0:D5}' -f $i) $a.id $status $severity "[$code] $details" "[$code] $details" $recEn $recPt
    }
}
function Initialize-OAAD {if(-not $IsWindows){throw 'Windows with ActiveDirectory RSAT required.'};Import-Module ActiveDirectory -ErrorAction Stop}
function Read-OADomain($Domain,$Server){Get-ADDomain -Identity $Domain -Server $Server -ErrorAction Stop}
function Read-OAUsers($SearchBase,$Server){Get-ADUser -Filter * -SearchBase $SearchBase -SearchScope Subtree -Server $Server -Properties employeeID,department,manager -ResultPageSize 500 -ResultSetSize 20001 -ErrorAction Stop}
function Get-OALabSnapshot {
    [CmdletBinding()]param([Parameter(Mandatory)][System.Collections.IDictionary]$Policy,[Parameter(Mandatory)][string]$Server,[Parameter(Mandatory)][string]$SearchBase,[switch]$AuthorizeLabRead)
    if(-not $AuthorizeLabRead -or $Policy.mode -cne 'AuthorizedLab'){throw 'Explicit authorized lab policy and switch required.'}
    if($Server -notmatch '^[a-z0-9][a-z0-9.-]*$' -or -not $Server.EndsWith('.'+$Policy.domain,[StringComparison]::OrdinalIgnoreCase)){throw 'Invalid lab DC FQDN.'}
    $suffix=($Policy.domain.Split('.')|ForEach-Object {"DC=$_"}) -join ','
    if(-not $SearchBase.EndsWith(','+$suffix,[StringComparison]::OrdinalIgnoreCase)){throw 'Explicit lab OU required.'}
    $prefix=$SearchBase.Substring(0,$SearchBase.Length-$suffix.Length-1)
    if($prefix -notmatch '^OU=[A-Za-z0-9 _-]+(?:,OU=[A-Za-z0-9 _-]+)*$'){throw 'Explicit simple lab OU required.'}
    Initialize-OAAD
    $d=Read-OADomain $Policy.domain $Server
    if($d.DNSRoot -ne $Policy.domain -or $d.DistinguishedName -ne $suffix){throw 'Returned domain differs.'}
    $users=@(Read-OAUsers $SearchBase $Server)
    if($users.Count -gt 20000){throw 'Inventory exceeds safety limit.'}
    $ids=@{};$dns=@{}
    foreach($u in $users){
        $guid=[string]$u.ObjectGUID;$dn=[string]$u.DistinguishedName
        if(-not(Test-OAGuid $guid) -or $ids.ContainsKey($guid) -or $dns.ContainsKey($dn) -or -not $dn.EndsWith(','+$SearchBase,[StringComparison]::OrdinalIgnoreCase)){throw 'Unexpected/duplicate scoped identity.'}
        $ids[$guid]=1;$dns[$dn]=$guid
    }
    $accounts=@(foreach($u in $users){
        $guid=[string]$u.ObjectGUID;$enabled=$null;$employee=$null;$dept=$null;$manager=$null;$mstate='Unreadable'
        if($null -ne $u.PSObject.Properties['Enabled'] -and $u.Enabled -is [bool]){$enabled=$u.Enabled}
        if($null -ne $u.PSObject.Properties['employeeID'] -and (Test-OAText $u.employeeID 64) -and $null -ne $u.employeeID){$employee=$u.employeeID}
        if($null -ne $u.PSObject.Properties['department'] -and (Test-OAText $u.department 128) -and $null -ne $u.department){$dept=$u.department}
        if($null -ne $u.PSObject.Properties['manager'] -and $u.manager -is [string] -and -not [string]::IsNullOrWhiteSpace($u.manager)){
            if($dns.ContainsKey($u.manager)){$mstate='Resolved';$manager=$dns[$u.manager]}else{$mstate='Unresolved'}
        }
        @{id=$guid;guid=$guid;name=[string]$u.SamAccountName;enabled=$enabled;employeeId=$employee;employeeIdRead=($null -ne $employee);department=$dept;departmentRead=($null -ne $dept);managerState=$mstate;managerGuid=$manager;complete=$false}
    })
    @{inventoryComplete=$false;accounts=$accounts}
}
Export-ModuleMember -Function Read-OAPolicy,Read-OAFixture,Get-OAAuditFinding,Get-OALabSnapshot
