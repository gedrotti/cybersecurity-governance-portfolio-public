BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Nested.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Privilege.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:policy=Read-PrivilegePolicy (Join-Path $PSScriptRoot '../config/privilege.lab.json')
    $script:path=Join-Path $PSScriptRoot '../fixtures/nested.graph.json'
    $script:g=Read-NestedFixture $script:path
    $script:r=@(Get-NestedFinding $script:policy $script:g)
    function Copy-Graph {Get-Content $script:path -Raw|ConvertFrom-Json -AsHashtable}
    function Save-Graph($o,$name){$p=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $p;$p}
    function Find-Result($Id){$script:r|Where-Object subject -eq $Id}
}
Describe 'Graph validation' {
    It 'loads 15 accounts and 18 groups' {$script:g.accounts.Count|Should -Be 15;$script:g.groups.Count|Should -Be 18}
    It 'rejects duplicate group SID' {$x=Copy-Graph;$x.groups[1].sid=$x.groups[0].sid;{Read-NestedFixture (Save-Graph $x 'dup.json')}|Should -Throw}
    It 'rejects duplicate account ID' {$x=Copy-Graph;$x.accounts[1].id=$x.accounts[0].id;{Read-NestedFixture (Save-Graph $x 'aid.json')}|Should -Throw}
    It 'rejects malformed SID' {$x=Copy-Graph;$x.groups[0].sid='bad';{Read-NestedFixture (Save-Graph $x 'sid.json')}|Should -Throw}
    It 'rejects duplicate edges' {$x=Copy-Graph;$x.groups[0].parents=@($x.groups[1].sid,$x.groups[1].sid);{Read-NestedFixture (Save-Graph $x 'edge.json')}|Should -Throw}
    It 'rejects non-boolean completeness' {$x=Copy-Graph;$x.accounts[0].complete='true';{Read-NestedFixture (Save-Graph $x 'type.json')}|Should -Throw}
    It 'rejects unexpected properties' {$x=Copy-Graph;$x.extra=1;{Read-NestedFixture (Save-Graph $x 'extra.json')}|Should -Throw}
    It 'allows unresolved references to be assessed as unknown' {$x=Copy-Graph;$x.accounts[0].directGroups=@('S-1-5-21-111111111-222222222-333333333-9998');$v=Read-NestedFixture (Save-Graph $x 'missing.json');(Get-NestedFinding $script:policy $v|Select-Object -First 1).status|Should -Be 'Unknown'}
    It 'rejects tier mapping to distribution group' {$x=Copy-Graph;$x.groups[0].category='Distribution';{Get-NestedFinding $script:policy $x}|Should -Throw '*not security*'}
}
Describe 'Nested membership traversal' {
    It 'returns one result per account' {$script:r.Count|Should -Be 15;@($script:r.id|Sort-Object -Unique).Count|Should -Be 15}
    It 'passes matching ADM2 nested membership' {(Find-Result LAB-U001).status|Should -Be 'Pass'}
    It 'passes matching ADM1 nested membership' {(Find-Result LAB-U002).status|Should -Be 'Pass'}
    It 'detects ADM2 to ADM0 through multiple levels' {$v=Find-Result LAB-U003;$v.severity|Should -Be 'Critical';$v.detailEn|Should -Match 'LAB-BRIDGE.*LAB-DANGEROUS.*LAB-TIER0'}
    It 'detects ordinary account with inherited ADM0' {(Find-Result LAB-U004).severity|Should -Be 'Critical'}
    It 'flags incompatible lower tier reached by ADM0' {(Find-Result LAB-U005).severity|Should -Be 'High'}
    It 'does not treat diamond convergence as circular' {$v=Find-Result LAB-U006;$v.status|Should -Be 'Pass';$v.detailEn|Should -Match 'cycle=False';$v.detailEn|Should -Match 'paths=1'}
    It 'detects circular group membership' {$v=Find-Result LAB-U007;$v.status|Should -Be 'Fail';$v.detailEn|Should -Match 'MEMBERSHIP_CYCLE'}
    It 'does not follow distribution-only path as security evidence' {$v=Find-Result LAB-U009;$v.status|Should -Be 'Unknown';$v.detailEn|Should -Match 'paths=0'}
    It 'reports direct-only target as not applicable' {(Find-Result LAB-U010).status|Should -Be 'NotApplicable'}
    It 'reports nested path even when target is also directly assigned' {$v=Find-Result LAB-U011;$v.status|Should -Be 'Pass';$v.detailEn|Should -Match 'paths=1'}
    It 'does not pass an incomplete group path' {(Find-Result LAB-U012).status|Should -Be 'Unknown'}
    It 'retains observed failure despite incomplete account' {$v=Find-Result LAB-U013;$v.status|Should -Be 'Fail';$v.detailEn|Should -Match 'evidenceIncomplete=True'}
    It 'reports complete empty standard account as not applicable' {(Find-Result LAB-U014).status|Should -Be 'NotApplicable'}
    It 'marks depth-limited traversal unknown rather than pass' {$v=Get-NestedFinding $script:policy $script:g -MaxDepth 2|Where-Object subject -eq 'LAB-U003';$v.status|Should -Be 'Unknown';$v.detailEn|Should -Match 'limit=True'}
    It 'handles empty graph without inventing findings' {@(Get-NestedFinding $script:policy @{groups=@();accounts=@()}).Count|Should -Be 0}
    It 'counts findings and coverage correctly' {$s=Get-ADIGTSummary $script:r;$s.pass|Should -Be 5;$s.fail|Should -Be 5;$s.unknown|Should -Be 3;$s.notApplicable|Should -Be 2;$s.coverage|Should -Be 76.92}
    It 'detects a reachable cycle hidden by convergence' {
        $x=Copy-Graph;$x.groups[11].parents=@($x.groups[12].sid);$x.groups[12].parents=@($x.groups[11].sid);$v=Get-NestedFinding $script:policy $x|Where-Object subject -eq 'LAB-U006';$v.detailEn|Should -Match 'cycle=True'
    }
    It 'treats missing mapped policy groups as incomplete' {$x=Copy-Graph;$x.groups=@($x.groups|Where-Object sid -ne $script:policy.tierGroups.ADM0[1]);$v=Get-NestedFinding $script:policy $x|Where-Object subject -eq 'LAB-U001';$v.status|Should -Be 'Unknown'}
    It 'bounds traversal by step count' {
        $base='S-1-5-21-111111111-222222222-333333333-';$x=Copy-Graph
        $extra=@(1..120|ForEach-Object {@{sid="$base$(3000+$_)";name="LAB-WIDE-$_";category='Security';parents=@();complete=$true}})
        $x.groups+= $extra;$x.accounts=@(@{id='LAB-U999';name='adm2-test';directGroups=@($extra.sid);complete=$true})
        $v=Get-NestedFinding $script:policy $x -MaxSteps 100;$v.status|Should -Be 'Unknown';$v.detailEn|Should -Match 'limit=True'
    }
    It 'does not invent indirect route from a self loop' {$x=Copy-Graph;$x.groups[3].parents=@($x.groups[3].sid);$v=Get-NestedFinding $script:policy $x|Where-Object subject -eq 'LAB-U010';$v.detailEn|Should -Match 'paths=0';$v.detailEn|Should -Match 'cycle=True'}
}
Describe 'Read-only lab guard and mocks' {
    BeforeAll {
        $script:lab=Get-Content (Join-Path $PSScriptRoot '../config/privilege.lab.json') -Raw|ConvertFrom-Json -AsHashtable
        $script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example'
    }
    It 'rejects no lab authorization' {{Get-NestedLabGraph $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example'}|Should -Throw}
    It 'rejects fixture policy even with switch' {{Get-NestedLabGraph $script:policy 'dc.corp.example.com' 'OU=Test,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
    It 'rejects out-of-domain DC' {{Get-NestedLabGraph $script:lab 'dc.other.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain-root scope' {{Get-NestedLabGraph $script:lab 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects unavailable Windows RSAT on Linux' {if(-not $IsWindows){{Get-NestedLabGraph $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Windows*'}else{Set-ItResult -Skipped -Because 'Linux-only gate'}}
    It 'refuses mismatched returned domain' {
        Mock Initialize-NestedAD {} -ModuleName ADIGT.Nested
        Mock Read-NestedADDomain {[pscustomobject]@{DNSRoot='wrong.example';DistinguishedName='DC=wrong,DC=example'}} -ModuleName ADIGT.Nested
        {Get-NestedLabGraph $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*domain differs*'
    }
    It 'maps group-parent and primary edges in a mocked scoped graph' {
        Mock Initialize-NestedAD {} -ModuleName ADIGT.Nested
        Mock Read-NestedADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Nested
        Mock Read-NestedADGroups {
            [pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-2201';Name='Bridge';DistinguishedName='CN=Bridge,OU=Test,DC=lab,DC=example';GroupCategory='Security';memberOf=@('CN=S-1-5-21-111111111-222222222-333333333-512,DC=lab,DC=example')}
        } -ModuleName ADIGT.Nested
        Mock Read-NestedADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;Name=$Sid;DistinguishedName="CN=$Sid,DC=lab,DC=example";GroupCategory='Security';memberOf=@()}} -ModuleName ADIGT.Nested
        Mock Read-NestedADUsers {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-3000';primaryGroupID=2201;memberOf=@();ObjectGUID='mock-id';SamAccountName='adm2-test'}} -ModuleName ADIGT.Nested
        $x=Get-NestedLabGraph $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead
        $x.accounts[0].complete|Should -BeFalse;$x.accounts[0].directGroups.Count|Should -Be 1
        $v=Get-NestedFinding $script:lab $x;$v.severity|Should -Be 'Critical';$v.detailEn|Should -Match 'evidenceIncomplete=True'
        Should -Invoke Read-NestedADUsers -ModuleName ADIGT.Nested -Times 1 -Exactly
    }
    It 'stops on mapped distribution group' {
        Mock Initialize-NestedAD {} -ModuleName ADIGT.Nested
        Mock Read-NestedADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Nested
        Mock Read-NestedADGroups {} -ModuleName ADIGT.Nested
        Mock Read-NestedADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;GroupCategory='Distribution'}} -ModuleName ADIGT.Nested
        {Get-NestedLabGraph $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*security group*'
    }
}
Describe 'Evidence integration' {
    It 'creates five artifacts and correct bilingual report' {
        $o=Join-Path $TestDrive 'nested';$null=Export-ADIGTEvidence $script:r $o $script:policy -ReportKind NestedGroups
        @(Get-ChildItem $o -File).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 15
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Nested group audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de grupos aninhados'
    }
    It 'labels authorized lab sensitive' {
        $p=Get-Content (Join-Path $PSScriptRoot '../config/privilege.lab.json') -Raw|ConvertFrom-Json -AsHashtable;$p.mode='AuthorizedLab';$p.domain='lab.example'
        $o=Join-Path $TestDrive 'lab';$null=Export-ADIGTEvidence @() $o $p -ReportKind NestedGroups
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Sensitive evidence'
    }
}
