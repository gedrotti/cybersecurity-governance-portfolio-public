BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Privilege.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:policyPath=Join-Path $PSScriptRoot '../config/privilege.lab.json'
    $script:fixturePath=Join-Path $PSScriptRoot '../fixtures/privilege.accounts.json'
    $script:policy=Read-PrivilegePolicy $script:policyPath
    $script:accounts=@(Read-PrivilegeFixture $script:fixturePath)
    $script:results=@(Invoke-PrivilegeAssessment $script:policy $script:accounts)
    function Save-Json($o,$name){$p=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 10 | Set-Content -LiteralPath $p;$p}
    function Copy-Policy {Get-Content $script:policyPath -Raw | ConvertFrom-Json -AsHashtable}
    function Copy-Accounts {Get-Content $script:fixturePath -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate}
}
Describe 'Policy validation' {
    It 'accepts the synthetic policy' {$script:policy.mode | Should -Be 'Fixture'}
    It 'rejects another fixture domain' {$p=Copy-Policy;$p.domain='other.example';{Read-PrivilegePolicy (Save-Json $p 'domain.json')}|Should -Throw}
    It 'rejects duplicate mapped SID' {$p=Copy-Policy;$p.tierGroups.ADM2=@($p.tierGroups.ADM0[0]);{Read-PrivilegePolicy (Save-Json $p 'dup.json')}|Should -Throw}
    It 'rejects overlapping prefixes' {$p=Copy-Policy;$p.tierPrefixes.ADM2='adm0-x-';{Read-PrivilegePolicy (Save-Json $p 'overlap.json')}|Should -Throw}
    It 'rejects empty tier group mapping' {$p=Copy-Policy;$p.tierGroups.ADM2=@();{Read-PrivilegePolicy (Save-Json $p 'empty.json')}|Should -Throw}
    It 'rejects malformed SID' {$p=Copy-Policy;$p.tierGroups.ADM2=@('Domain Admins');{Read-PrivilegePolicy (Save-Json $p 'sid.json')}|Should -Throw}
    It 'rejects unapproved mode' {$p=Copy-Policy;$p.mode='Production';{Read-PrivilegePolicy (Save-Json $p 'mode.json')}|Should -Throw}
    It 'rejects duplicate account IDs' {$a=Copy-Accounts;$a[1].id=$a[0].id;{Read-PrivilegeFixture (Save-Json $a 'dup-account.json')}|Should -Throw}
    It 'rejects string booleans' {$a=Copy-Accounts;$a[0].enabled='true';{Read-PrivilegeFixture (Save-Json $a 'typed.json')}|Should -Throw}
    It 'rejects duplicate membership' {$a=Copy-Accounts;$a[0].mappedGroupSids=@($script:policy.tierGroups.ADM0[0],$script:policy.tierGroups.ADM0[0]);{Read-PrivilegeFixture (Save-Json $a 'dup-member.json')}|Should -Throw}
}
Describe 'Tier assessment' {
    It 'produces one distinct result per account' {$script:results.Count|Should -Be 12;@($script:results.id|Sort-Object -Unique).Count|Should -Be 12}
    It 'passes each matching tier' {foreach($i in 0..2){$script:results[$i].status|Should -Be 'Pass'}}
    It 'flags ADM2 with ADM0 direct membership as critical' {$script:results[3].status|Should -Be 'Fail';$script:results[3].severity|Should -Be 'Critical'}
    It 'flags ADM0 with ADM1 as incompatible' {$script:results[4].detailEn|Should -Match 'TIER_MISMATCH';$script:results[4].severity|Should -Be 'High'}
    It 'flags standard account with Tier 0 rights' {$script:results[5].severity|Should -Be 'Critical';$script:results[5].status|Should -Be 'Fail'}
    It 'never recommends granting missing privilege automatically' {$script:results[6].detailEn|Should -Match 'NAMED_WITHOUT_GROUP';$script:results[6].recommendationEn|Should -Match 'do not automatically grant'}
    It 'flags disabled residual privilege' {$script:results[7].detailEn|Should -Match 'DISABLED_PRIVILEGE'}
    It 'reports incomplete evidence as unknown' {$script:results[8].status|Should -Be 'Unknown'}
    It 'does not infer standard account effective access' {$script:results[9].status|Should -Be 'NotApplicable';$script:results[9].recommendationEn|Should -Match 'Do not infer'}
    It 'does not pass a matching group with incomplete evidence' {$script:results[10].status|Should -Be 'Unknown'}
    It 'retains observed mismatch despite incomplete evidence' {$script:results[11].status|Should -Be 'Fail';$script:results[11].severity|Should -Be 'Critical'}
    It 'does not pass unmapped evidence' {$a=[pscustomobject]@{id='LAB-U999';name='adm1-z';enabled=$true;mappedGroupSids=@($script:policy.tierGroups.ADM1[0],'S-1-5-32-555');evidenceComplete=$true};(Invoke-PrivilegeAssessment $script:policy @($a)).status|Should -Be 'Unknown'}
    It 'handles lowercase and uppercase naming consistently' {$a=[pscustomobject]@{id='LAB-U999';name='ADM1-Z';enabled=$true;mappedGroupSids=@($script:policy.tierGroups.ADM1[0]);evidenceComplete=$true};(Invoke-PrivilegeAssessment $script:policy @($a)).status|Should -Be 'Pass'}
    It 'calculates counts and coverage without counting unknown as pass' {$s=Get-ADIGTSummary $script:results;$s.pass|Should -Be 3;$s.fail|Should -Be 6;$s.unknown|Should -Be 2;$s.notApplicable|Should -Be 1;$s.coverage|Should -Be 81.82}
    It 'handles empty inventory' {@(Invoke-PrivilegeAssessment $script:policy @()).Count|Should -Be 0}
}
Describe 'Lab collector gates and mocked read path' {
    BeforeAll {
        $script:lab=Copy-Policy
        $script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example'
    }
    It 'rejects absent explicit authorization' {{Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'OU=Test,DC=lab,DC=example'}|Should -Throw}
    It 'rejects fixture policy even with authorization' {{Get-PrivilegeLabSnapshot $script:policy 'dc01.corp.example.com' 'OU=Test,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
    It 'rejects out-of-scope server' {{Get-PrivilegeLabSnapshot $script:lab 'dc01.other.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain-root scope' {{Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects missing Windows RSAT on Linux' {if(-not $IsWindows){{Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Windows*'}else{ Set-ItResult -Skipped -Because 'Linux-only gate' }}
    It 'maps observed direct and primary-group SIDs in mocked collection without passing evidence' {
        Mock Initialize-PrivilegeAD {} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;DistinguishedName="CN=$Sid,OU=Test,DC=lab,DC=example";GroupCategory='Security'}} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADUsers {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-2200';primaryGroupID=512;memberOf=@('CN=S-1-5-21-111111111-222222222-333333333-1102,OU=Test,DC=lab,DC=example');Enabled=$true;ObjectGUID='mock-guid';SamAccountName='adm2-test'}} -ModuleName ADIGT.Privilege
        $r=@(Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead)
        $r.Count|Should -Be 1;$r[0].mappedGroupSids.Count|Should -Be 2;$r[0].evidenceComplete|Should -BeFalse
        (Invoke-PrivilegeAssessment $script:lab $r).severity|Should -Be 'Critical'
        Should -Invoke Read-PrivilegeADUsers -ModuleName ADIGT.Privilege -Times 1 -Exactly
    }
    It 'fails closed when the returned domain differs' {
        Mock Initialize-PrivilegeAD {} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.Privilege
        {Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Domain validation*'
    }
    It 'fails closed when a group is not a security group' {
        Mock Initialize-PrivilegeAD {} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Privilege
        Mock Read-PrivilegeADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;DistinguishedName='CN=Wrong,DC=lab,DC=example';GroupCategory='Distribution'}} -ModuleName ADIGT.Privilege
        {Get-PrivilegeLabSnapshot $script:lab 'dc01.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*security group*'
    }
}
Describe 'Evidence integration' {
    It 'exports five artifacts with correct privilege titles and 12 rows' {
        $o=Join-Path $TestDrive 'priv';$null=Export-ADIGTEvidence $script:results $o $script:policy -ReportKind PrivilegedAccess
        @(Get-ChildItem -LiteralPath $o).Count|Should -Be 5
        @(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 12
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Privileged account audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de contas privilegiadas'
    }
    It 'marks synthetic report scope' {$o=Join-Path $TestDrive 'scope';$null=Export-ADIGTEvidence $script:results $o $script:policy -ReportKind PrivilegedAccess;(Get-Content (Join-Path $o 'evidence.json') -Raw|ConvertFrom-Json).mode|Should -Be 'Fixture'}
    It 'labels authorized lab evidence sensitive and does not label it synthetic' {
        $p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';$o=Join-Path $TestDrive 'lab';$null=Export-ADIGTEvidence @() $o $p -ReportKind PrivilegedAccess
        $html=Get-Content (Join-Path $o 'report.en.html') -Raw;$html|Should -Match 'Sensitive evidence';$html|Should -Not -Match 'Synthetic data'
    }
    It 'rejects lab mode in foundation report' {$p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';{Export-ADIGTEvidence @() (Join-Path $TestDrive 'forbidden') $p}|Should -Throw}
}
