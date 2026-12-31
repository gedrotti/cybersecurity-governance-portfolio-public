BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Orphan.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:pp=Join-Path $PSScriptRoot '../config/orphan.lab.json';$script:xp=Join-Path $PSScriptRoot '../fixtures/orphan.accounts.json'
    $script:p=Read-OAPolicy $script:pp;$script:x=Read-OAFixture $script:xp;$script:r=@(Get-OAAuditFinding $script:p $script:x)
    function Copy-Policy {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable}
    function Copy-Snapshot {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable}
    function Save-Json($o,$name){$f=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
    function Find-Result($id){$script:r|Where-Object subject -eq $id}
}
Describe 'Registry and fixture validation' {
    It 'loads 27 registry entries and 28 accounts' {$script:p.registry.Count|Should -Be 27;$script:x.accounts.Count|Should -Be 28}
    It 'rejects foreign fixture domain' {$p=Copy-Policy;$p.domain='lab.example';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate registry GUID' {$p=Copy-Policy;$p.registry[1].guid=$p.registry[0].guid;{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects unrecognized identity type' {$p=Copy-Policy;$p.registry[0].kind='Unknown';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'requires human ID' {$p=Copy-Policy;$p.registry[0].employeeId=$null;{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects nonhuman employee ID' {$p=Copy-Policy;$p.registry[12].employeeId='LAB-E123';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects nonhuman no-manager exemption' {$p=Copy-Policy;$p.registry[12].approvedNoManager=$true;{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects approved no-manager with registered manager' {$p=Copy-Policy;$p.registry[1].approvedNoManager=$true;{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects invalid employment state' {$p=Copy-Policy;$p.registry[0].employment='Terminated';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects contradictory states for same employee' {$p=Copy-Policy;$p.registry[1].employment='Separated';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw '*Conflicting*'}
    It 'rejects real-looking fixture identifier' {$p=Copy-Policy;$p.registry[0].employeeId='123';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects invalid GUID' {$p=Copy-Policy;$p.registry[0].guid='bad';{Read-OAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate account GUID' {$x=Copy-Snapshot;$x.accounts[1].guid=$x.accounts[0].guid;{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects duplicate fixture ID' {$x=Copy-Snapshot;$x.accounts[1].id=$x.accounts[0].id;{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects string enabled state' {$x=Copy-Snapshot;$x.accounts[0].enabled='true';{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects nonfictional name' {$x=Copy-Snapshot;$x.accounts[0].name='Real';{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects populated unread employee ID' {$x=Copy-Snapshot;$x.accounts[0].employeeIdRead=$false;{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects populated unread department' {$x=Copy-Snapshot;$x.accounts[0].departmentRead=$false;{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'requires resolved manager GUID' {$x=Copy-Snapshot;$x.accounts[1].managerGuid=$null;{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects absent manager with GUID' {$x=Copy-Snapshot;$x.accounts[1].managerState='Absent';{Read-OAFixture (Save-Json $x 'x.json')}|Should -Throw}
}
Describe 'Governance classification' {
    It 'produces 28 unique account evaluations' {$script:r.Count|Should -Be 28;@($script:r.id|Sort-Object -Unique).Count|Should -Be 28}
    It 'respects explicitly approved no-manager executive' {(Find-Result LAB-O001).status|Should -Be Pass}
    It 'passes human with matching independent record' {(Find-Result LAB-O002).status|Should -Be Pass}
    It 'flags missing manager' {$v=Find-Result LAB-O003;$v.status|Should -Be Fail;$v.detailEn|Should -Match 'MANAGER_MISSING'}
    It 'flags enabled separated person critical' {$v=Find-Result LAB-O004;$v.status|Should -Be Fail;$v.severity|Should -Be Critical}
    It 'flags readable missing employee ID' {(Find-Result LAB-O005).detailEn|Should -Match 'EMPLOYEE_ID_MISSING'}
    It 'flags employee-ID mismatch' {(Find-Result LAB-O006).detailEn|Should -Match 'EMPLOYEE_ID_MISMATCH'}
    It 'flags misaligned disabled manager' {$v=Find-Result LAB-O007;$v.detailEn|Should -Match 'MANAGER_MISMATCH';$v.detailEn|Should -Match 'MANAGER_DISABLED'}
    It 'flags self management and ownership' {$v=Find-Result LAB-O008;$v.detailEn|Should -Match 'SELF_MANAGER';$v.detailEn|Should -Match 'SELF_OWNER'}
    It 'excludes disabled users' {(Find-Result LAB-O009).status|Should -Be NotApplicable}
    It 'flags disabled registered owner' {(Find-Result LAB-O010).detailEn|Should -Match 'OWNER_DISABLED'}
    It 'does not infer owner absent from limited capture' {$v=Find-Result LAB-O011;$v.status|Should -Be Unknown;$v.detailEn|Should -Match 'OWNER_OUTSIDE_CAPTURE'}
    It 'does not infer separation from leave' {(Find-Result LAB-O012).status|Should -Be Unknown}
    It 'passes explicit service account with accountable owner despite absent manager' {(Find-Result LAB-O013).status|Should -Be Pass}
    It 'flags ownerless service account' {$v=Find-Result LAB-O014;$v.detailEn|Should -Match 'OWNER_NOT_REGISTERED';$v.severity|Should -Be High}
    It 'flags shared account with separated owner' {(Find-Result LAB-O015).detailEn|Should -Match 'OWNER_SEPARATED'}
    It 'flags emergency account with nonhuman owner' {(Find-Result LAB-O016).detailEn|Should -Match 'OWNER_NOT_HUMAN'}
    It 'flags department mismatch' {(Find-Result LAB-O017).detailEn|Should -Match 'DEPARTMENT_MISMATCH'}
    It 'flags identity not in complete registry' {(Find-Result LAB-O018).detailEn|Should -Match 'UNREGISTERED_IDENTITY'}
    It 'marks unreadable attributes unknown, not missing' {$v=Find-Result LAB-O019;$v.status|Should -Be Unknown;$v.detailEn|Should -Match 'EMPLOYEE_ID_UNREADABLE';$v.detailEn|Should -Not -Match 'EMPLOYEE_ID_MISSING'}
    It 'does not infer enabled status' {(Find-Result LAB-O020).status|Should -Be Unknown}
    It 'does not pass incomplete account' {(Find-Result LAB-O021).status|Should -Be Unknown}
    It 'permits explicitly registered second account for same person' {(Find-Result LAB-O022).status|Should -Be Pass}
    It 'flags absent unapproved manager and owner' {$v=Find-Result LAB-O023;$v.detailEn|Should -Match 'OWNER_NOT_REGISTERED';$v.detailEn|Should -Match 'MANAGER_MISSING'}
    It 'flags readable missing department' {(Find-Result LAB-O024).detailEn|Should -Match 'DEPARTMENT_MISSING'}
    It 'keeps unresolved manager unknown' {(Find-Result LAB-O025).status|Should -Be Unknown}
    It 'keeps unknown employment unknown' {(Find-Result LAB-O026).status|Should -Be Unknown}
    It 'flags mismatch against otherwise enabled manager' {(Find-Result LAB-O027).detailEn|Should -Match 'MANAGER_MISMATCH'}
    It 'flags self-owned service account' {(Find-Result LAB-O028).detailEn|Should -Match 'SELF_OWNER'}
    It 'checks employee identity of registered owner' {$x=Copy-Snapshot;$x.accounts[0].employeeId='LAB-OTHER';$v=Get-OAAuditFinding $script:p $x|Where-Object subject -eq LAB-O013;$v.detailEn|Should -Match 'OWNER_EMPLOYEE_ID_MISMATCH';$v.status|Should -Be Fail}
    It 'keeps unreadable owner employee binding unknown' {$x=Copy-Snapshot;$x.accounts[0].employeeId=$null;$x.accounts[0].employeeIdRead=$false;$v=Get-OAAuditFinding $script:p $x|Where-Object subject -eq LAB-O013;$v.status|Should -Be Unknown}
    It 'does not flag unregistered identity with incomplete registry' {$p=Copy-Policy;$p.registryComplete=$false;$v=Get-OAAuditFinding $p $script:x|Where-Object subject -eq LAB-O018;$v.status|Should -Be Unknown;$v.detailEn|Should -Not -Match 'UNREGISTERED_IDENTITY'}
    It 'does not assert Pass or Fail on incomplete inventory' {$x=Copy-Snapshot;$x.inventoryComplete=$false;$r=@(Get-OAAuditFinding $script:p $x);$r.Count|Should -Be 29;@($r|Where-Object status -in @('Pass','Fail')).Count|Should -Be 0}
    It 'returns N/A for empty complete fixture' {$x=Copy-Snapshot;$x.accounts=@();$r=@(Get-OAAuditFinding $script:p $x);$r[0].status|Should -Be NotApplicable}
    It 'returns unknown for empty incomplete fixture' {$x=Copy-Snapshot;$x.accounts=@();$x.inventoryComplete=$false;$r=@(Get-OAAuditFinding $script:p $x);$r[0].status|Should -Be Unknown}
    It 'computes expected summary' {$s=Get-ADIGTSummary $script:r;$s.total|Should -Be 28;$s.pass|Should -Be 4;$s.fail|Should -Be 16;$s.unknown|Should -Be 7;$s.notApplicable|Should -Be 1;$s.coverage|Should -Be 74.07}
}
Describe 'Guarded lab collector' {
    BeforeAll {$script:lab=Copy-Policy;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example';$script:base='OU=Lab,DC=lab,DC=example'}
    It 'requires explicit authorization' {{Get-OALabSnapshot $script:lab dc.lab.example $script:base}|Should -Throw}
    It 'rejects fixture policy' {{Get-OALabSnapshot $script:p dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw}
    It 'rejects foreign DC' {{Get-OALabSnapshot $script:lab dc.other.example $script:base -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain root' {{Get-OALabSnapshot $script:lab dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects ambiguous scope' {{Get-OALabSnapshot $script:lab dc.lab.example 'OU=Lab+CN=X,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'blocks real collection on Linux' {if(-not $IsWindows){{Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*Windows*'}else{Set-ItResult -Skipped -Because 'Linux-only gate'}}
    It 'checks returned domain' {
        Mock Initialize-OAAD {} -ModuleName ADIGT.Orphan
        Mock Read-OADomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.Orphan
        Mock Read-OAUsers {throw 'Unexpected read'} -ModuleName ADIGT.Orphan
        {Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*domain differs*'
        Should -Invoke Read-OAUsers -ModuleName ADIGT.Orphan -Times 0 -Exactly
    }
    It 'resolves a manager only inside captured OU, no lab pass' {
        Mock Initialize-OAAD {} -ModuleName ADIGT.Orphan
        Mock Read-OADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        Mock Read-OAUsers {
            [pscustomobject]@{ObjectGUID='22222222-3333-4444-5555-000000000001';DistinguishedName='CN=Boss,OU=Lab,DC=lab,DC=example';SamAccountName='boss';Enabled=$true;employeeID='LAB-E001';department='LAB-EXEC';manager=$null}
            [pscustomobject]@{ObjectGUID='22222222-3333-4444-5555-000000000002';DistinguishedName='CN=User,OU=Lab,DC=lab,DC=example';SamAccountName='user';Enabled=$true;employeeID='LAB-E002';department='LAB-FINANCE';manager='CN=Boss,OU=Lab,DC=lab,DC=example'}
        } -ModuleName ADIGT.Orphan
        $x=Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead
        $x.accounts.Count|Should -Be 2;$x.accounts[1].managerState|Should -Be Resolved;$x.accounts[0].managerState|Should -Be Unreadable
        $r=@(Get-OAAuditFinding $script:lab $x);$r.Count|Should -Be 3;@($r|Where-Object status -eq Unknown).Count|Should -Be 3
        Should -Invoke Read-OAUsers -ModuleName ADIGT.Orphan -Times 1 -Exactly
    }
    It 'keeps outside-manager reference and absent attributes unknown' {
        Mock Initialize-OAAD {} -ModuleName ADIGT.Orphan
        Mock Read-OADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        Mock Read-OAUsers {[pscustomobject]@{ObjectGUID='22222222-3333-4444-5555-000000000001';DistinguishedName='CN=Mock,OU=Lab,DC=lab,DC=example';SamAccountName='mock';Enabled=$true;employeeID=$null;department=$null;manager='CN=Other,OU=Other,DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        $x=Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead
        $x.accounts[0].managerState|Should -Be Unresolved;$x.accounts[0].employeeIdRead|Should -BeFalse;$x.accounts[0].departmentRead|Should -BeFalse
    }
    It 'rejects returned object outside scope' {
        Mock Initialize-OAAD {} -ModuleName ADIGT.Orphan
        Mock Read-OADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        Mock Read-OAUsers {[pscustomobject]@{ObjectGUID='22222222-3333-4444-5555-000000000001';DistinguishedName='CN=Mock,OU=Other,DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        {Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*scoped identity*'
    }
    It 'fails closed on retrieval errors' {
        Mock Initialize-OAAD {} -ModuleName ADIGT.Orphan
        Mock Read-OADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Orphan
        Mock Read-OAUsers {throw 'Denied'} -ModuleName ADIGT.Orphan
        {Get-OALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*Denied*'
    }
}
Describe 'Evidence export' {
    It 'exports five localized artifacts' {
        $o=Join-Path $TestDrive 'out';$null=Export-ADIGTEvidence $script:r $o $script:p -ReportKind OrphanAccounts
        @(Get-ChildItem $o -File).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 28
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Orphan account audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de contas órfãs'
    }
    It 'marks live evidence sensitive' {
        $p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';$o=Join-Path $TestDrive 'lab'
        $null=Export-ADIGTEvidence @() $o $p -ReportKind OrphanAccounts
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Sensitive evidence'
    }
}
