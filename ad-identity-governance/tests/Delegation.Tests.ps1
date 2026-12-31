BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Delegation.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:pp=Join-Path $PSScriptRoot '../config/delegation.lab.json'
    $script:xp=Join-Path $PSScriptRoot '../fixtures/delegation.snapshot.json'
    $script:p=Read-DelPolicy $script:pp
    $script:x=Read-DelFixture $script:xp
    $script:r=@(Get-DelAuditFinding $script:p $script:x)
    function Copy-Policy {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable}
    function Copy-Snapshot {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable}
    function Save-Json($o,$name){$f=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
    function Find-Result($id){$script:r|Where-Object id -eq $id}
}
Describe 'Policy and snapshot contract' {
    It 'loads nine targets and eight observed targets' {$script:p.targets.Count|Should -Be 9;$script:x.targets.Count|Should -Be 8}
    It 'rejects non-fixture domain in fixture mode' {$p=Copy-Policy;$p.domain='lab.example';{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate IDs' {$p=Copy-Policy;$p.targets[1].id=$p.targets[0].id;{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate DNs' {$p=Copy-Policy;$p.targets[1].dn=$p.targets[0].dn;{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects nonfictional fixture DN' {$p=Copy-Policy;$p.targets[0].dn='OU=Finance,DC=corp,DC=example,DC=com';{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects out-of-domain target' {$p=Copy-Policy;$p.targets[0].dn='OU=LAB-X,DC=other,DC=example';{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects escaped or multivalued lab DN' {$p=Copy-Policy;$p.targets[0].dn='OU=LAB-X+CN=Y,DC=corp,DC=example,DC=com';{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects missing owner baseline' {$p=Copy-Policy;$p.targets[0].owners=@();{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate baseline ACE' {$p=Copy-Policy;$p.targets[0].allowedAces+=@($p.targets[0].allowedAces[0]);{Read-DelPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects malformed GUID' {$x=Copy-Snapshot;$x.targets[0].aces[0].objectGuid='bad';{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects string rights mask' {$x=Copy-Snapshot;$x.targets[0].aces[0].mask='32';{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects invalid flags' {$x=Copy-Snapshot;$x.targets[0].aces[0].propagationFlags=4;{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects duplicate target evidence' {$x=Copy-Snapshot;$x.targets[1].id=$x.targets[0].id;{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects complete null DACL' {$x=Copy-Snapshot;$x.targets[6].complete=$true;{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects ACE evidence with unreadable DACL' {$x=Copy-Snapshot;$x.targets[0].daclState='Unreadable';$x.targets[0].complete=$false;{Read-DelFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects snapshot outside policy' {$x=Copy-Snapshot;$x.targets[0].id='LAB-OTHER';{Get-DelAuditFinding $script:p $x}|Should -Throw}
}
Describe 'ACE and target decisions' {
    It 'produces 25 unique assessments' {$script:r.Count|Should -Be 25;@($script:r.id|Sort-Object -Unique).Count|Should -Be 25}
    It 'passes exact scoped write ACE' {(Find-Result DEL-0001-A0001).status|Should -Be Pass}
    It 'passes approved inherited read ACE' {(Find-Result DEL-0001-A0002).status|Should -Be Pass}
    It 'passes exact deny policy without asserting effective access' {(Find-Result DEL-0001-A0003).status|Should -Be Pass}
    It 'excludes nonmutating unmatched allow from mutation scope' {(Find-Result DEL-0001-A0004).status|Should -Be NotApplicable}
    It 'passes finance target with exact scope' {(Find-Result DEL-0001-T).status|Should -Be Pass}
    It 'flags changed object GUID' {(Find-Result DEL-0002-A0002).detailEn|Should -Match 'UNAPPROVED_MUTATION_ACE'}
    It 'does not treat an unapproved deny as an allow violation' {(Find-Result DEL-0002-A0003).status|Should -Be Unknown}
    It 'flags WriteDacl on Tier0 critical' {$v=Find-Result DEL-0003-A0001;$v.severity|Should -Be Critical;$v.detailEn|Should -Match 'WriteDacl'}
    It 'flags WriteOwner on Tier0 critical' {$v=Find-Result DEL-0003-A0002;$v.severity|Should -Be Critical;$v.detailEn|Should -Match 'WriteOwner'}
    It 'flags composite full control' {(Find-Result DEL-0003-A0003).severity|Should -Be Critical}
    It 'recognizes inherited unapproved mutation' {$v=Find-Result DEL-0003-A0004;$v.status|Should -Be Fail;$v.recommendationEn|Should -Match 'parent'}
    It 'flags owner and inheritance drift' {$v=Find-Result DEL-0003-T;$v.detailEn|Should -Match 'OWNER_DRIFT';$v.detailEn|Should -Match 'INHERITANCE_DRIFT'}
    It 'flags altered propagation scope' {(Find-Result DEL-0004-A0001).status|Should -Be Fail}
    It 'marks unsupported mask unknown' {(Find-Result DEL-0004-A0002).status|Should -Be Unknown}
    It 'flags missing baseline in complete fixture' {(Find-Result DEL-0004-T).detailEn|Should -Match 'BASELINE_ACE_MISSING'}
    It 'distinguishes empty present DACL from null DACL' {(Find-Result DEL-0005-T).status|Should -Be Pass;(Find-Result DEL-0008-T).detailEn|Should -Match 'NULL_DACL_REVIEW'}
    It 'marks absent target unknown' {(Find-Result DEL-0006-T).status|Should -Be Unknown}
    It 'marks unreadable descriptor unknown' {(Find-Result DEL-0007-T).status|Should -Be Unknown}
    It 'marks null DACL critical' {(Find-Result DEL-0008-T).severity|Should -Be Critical}
    It 'does not pass exact match on incomplete evidence' {(Find-Result DEL-0009-A0001).status|Should -Be Unknown}
    It 'does not mark incomplete read ACE N/A' {(Find-Result DEL-0009-A0002).status|Should -Be Unknown}
    It 'retains observed unapproved mutation despite incomplete evidence' {(Find-Result DEL-0009-A0003).status|Should -Be Fail}
    It 'does not infer missing baseline on incomplete target' {$x=Copy-Snapshot;$x.targets[-1].aces=@();$v=Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0009-T;$v.status|Should -Be Unknown;$v.detailEn|Should -Not -Match 'BASELINE_ACE_MISSING'}
    It 'flags change of inherited target class GUID' {$x=Copy-Snapshot;$x.targets[0].aces[0].inheritedObjectGuid='00000000-0000-0000-0000-000000000000';$v=Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0001-A0001;$v.status|Should -Be Fail}
    It 'flags change of inherited status' {$x=Copy-Snapshot;$x.targets[0].aces[0].inherited=$true;$v=Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0001-A0001;$v.status|Should -Be Fail}
    It 'flags trustee mismatch' {$x=Copy-Snapshot;$x.targets[0].aces[0].sid='S-1-5-32-545';$v=Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0001-A0001;$v.status|Should -Be Fail}
    It 'does not pass duplicated observed ACE' {$x=Copy-Snapshot;$x.targets[0].aces+=@($x.targets[0].aces[0]);$v=Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0001-A0005;$v.detailEn|Should -Match 'DUPLICATE_ACE_REVIEW';$v.status|Should -Be Unknown}
    It 'flags all mutation bit types' -ForEach @(1,2,8,32,64,256,65536,262144,524288) {
        $x=Copy-Snapshot;$x.targets[2].aces[0].mask=$_
        (Get-DelAuditFinding $script:p $x|Where-Object id -eq DEL-0003-A0001).status|Should -Be Fail
    }
    It 'calculates correct sample metrics' {$s=Get-ADIGTSummary $script:r;$s.total|Should -Be 25;$s.pass|Should -Be 6;$s.fail|Should -Be 12;$s.unknown|Should -Be 6;$s.notApplicable|Should -Be 1;$s.coverage|Should -Be 75}
}
Describe 'Authorized lab adapter guarded read only' {
    BeforeAll {
        $script:lab=Copy-Policy;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example'
        foreach($t in $script:lab.targets){$t.dn=$t.dn -replace 'DC=corp,DC=example,DC=com','DC=lab,DC=example'}
        $script:base='OU=LAB-SCOPE,DC=lab,DC=example'
    }
    It 'requires explicit authorization' {{Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base}|Should -Throw}
    It 'rejects fixture policy' {{Get-DelLabSnapshot $script:p 'dc.corp.example.com' 'OU=LAB-SCOPE,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
    It 'rejects foreign DC' {{Get-DelLabSnapshot $script:lab 'dc.other.example' $script:base -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain root' {{Get-DelLabSnapshot $script:lab 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects target outside authorized OU' {{Get-DelLabSnapshot $script:lab 'dc.lab.example' 'OU=Other,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'requires Windows for real collection on Linux' {if(-not $IsWindows){{Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base -AuthorizeLabRead}|Should -Throw '*Windows*'}else{Set-ItResult -Skipped -Because 'Linux-only gate'}}
    It 'checks returned domain before object reads' {
        Mock Initialize-DelAD {} -ModuleName ADIGT.Delegation
        Mock Read-DelDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.Delegation
        Mock Read-DelObject {throw 'Unexpected read'} -ModuleName ADIGT.Delegation
        {Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base -AuthorizeLabRead}|Should -Throw '*domain differs*'
        Should -Invoke Read-DelObject -ModuleName ADIGT.Delegation -Times 0 -Exactly
    }
    It 'reads exact configured objects only, no lab pass' {
        Mock Initialize-DelAD {} -ModuleName ADIGT.Delegation
        Mock Read-DelDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Delegation
        Mock Read-DelObject {param($DN,$Server);[pscustomobject]@{DistinguishedName=$DN;nTSecurityDescriptor=$null}} -ModuleName ADIGT.Delegation
        $x=Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base -AuthorizeLabRead
        $x.targets.Count|Should -Be 9
        @($x.targets|Where-Object complete).Count|Should -Be 0
        @((Get-DelAuditFinding $script:lab $x)|Where-Object status -eq Pass).Count|Should -Be 0
        Should -Invoke Read-DelObject -ModuleName ADIGT.Delegation -Times 9 -Exactly
    }
    It 'handles denied object read as missing evidence' {
        Mock Initialize-DelAD {} -ModuleName ADIGT.Delegation
        Mock Read-DelDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Delegation
        Mock Read-DelObject {throw 'Denied'} -ModuleName ADIGT.Delegation
        $x=Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base -AuthorizeLabRead
        $x.targets.Count|Should -Be 0
        @((Get-DelAuditFinding $script:lab $x)|Where-Object status -eq Unknown).Count|Should -Be 9
    }
    It 'rejects an unexpected returned DN' {
        Mock Initialize-DelAD {} -ModuleName ADIGT.Delegation
        Mock Read-DelDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Delegation
        Mock Read-DelObject {[pscustomobject]@{DistinguishedName='OU=Other,DC=lab,DC=example'}} -ModuleName ADIGT.Delegation
        {Get-DelLabSnapshot $script:lab 'dc.lab.example' $script:base -AuthorizeLabRead}|Should -Throw '*object differs*'
    }
    It 'leaves missing descriptor unknown' {InModuleScope ADIGT.Delegation {$r=Convert-DelDescriptor $null;$r.daclState|Should -Be Unreadable;$r.aces.Count|Should -Be 0}}
}
Describe 'Evidence export' {
    It 'exports localized five artifacts' {
        $o=Join-Path $TestDrive 'out';$null=Export-ADIGTEvidence $script:r $o $script:p -ReportKind Delegation
        @(Get-ChildItem $o -File).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 25
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'AD delegation audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de delegações AD'
    }
    It 'labels lab report sensitive' {
        $p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';$o=Join-Path $TestDrive 'lab'
        $null=Export-ADIGTEvidence @() $o $p -ReportKind Delegation
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Sensitive evidence'
    }
}
