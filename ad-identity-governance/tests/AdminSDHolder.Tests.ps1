BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.AdminSDHolder.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:policyPath=Join-Path $PSScriptRoot '../config/adminsdholder.lab.json'
    $script:path=Join-Path $PSScriptRoot '../fixtures/adminsdholder.snapshot.json'
    $script:p=Read-SDPolicy $script:policyPath
    $script:x=Read-SDFixture $script:path
    $script:r=@(Get-SDAuditFinding $script:p $script:x)
    function Copy-Policy {Get-Content $script:policyPath -Raw|ConvertFrom-Json -AsHashtable}
    function Copy-Snapshot {Get-Content $script:path -Raw|ConvertFrom-Json -AsHashtable}
    function Save-Json($o,$name){$p=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $p;$p}
    function Find-Result($Id){$script:r|Where-Object subject -eq $Id}
}
Describe 'Protected catalog and snapshot validation' {
    It 'loads 8 groups and 16 objects' {$script:x.groups.Count|Should -Be 8;$script:x.objects.Count|Should -Be 16}
    It 'rejects another fixture domain' {$p=Copy-Policy;$p.domain='other.example';{Read-SDPolicy (Save-Json $p 'domain.json')}|Should -Throw}
    It 'rejects missing baseline hash' {$p=Copy-Policy;$p.approvedTemplateHash=$null;{Read-SDPolicy (Save-Json $p 'hash.json')}|Should -Throw}
    It 'rejects empty protected group catalog' {$p=Copy-Policy;$p.protectedGroupSids=@();{Read-SDPolicy (Save-Json $p 'empty.json')}|Should -Throw}
    It 'rejects overlap of account and group catalogs' {$p=Copy-Policy;$p.protectedAccountSids=@($p.protectedGroupSids[0]);{Read-SDPolicy (Save-Json $p 'overlap.json')}|Should -Throw}
    It 'rejects duplicate group SID' {$x=Copy-Snapshot;$x.groups[1].sid=$x.groups[0].sid;{Read-SDFixture (Save-Json $x 'duplicate.json')}|Should -Throw}
    It 'rejects duplicate object SID' {$x=Copy-Snapshot;$x.objects[1].sid=$x.objects[0].sid;{Read-SDFixture (Save-Json $x 'dupobj.json')}|Should -Throw}
    It 'rejects inconsistent unread adminCount value' {$x=Copy-Snapshot;$x.objects[0].adminCountRead=$false;{Read-SDFixture (Save-Json $x 'unread.json')}|Should -Throw}
    It 'rejects string adminCount' {$x=Copy-Snapshot;$x.objects[0].adminCount='1';{Read-SDFixture (Save-Json $x 'string.json')}|Should -Throw}
    It 'rejects malformed DACL fingerprint' {$x=Copy-Snapshot;$x.objects[0].daclHash='invalid';{Read-SDFixture (Save-Json $x 'dacl.json')}|Should -Throw}
    It 'rejects invalid inheritance type' {$x=Copy-Snapshot;$x.objects[0].inheritanceProtected='true';{Read-SDFixture (Save-Json $x 'inheritance.json')}|Should -Throw}
    It 'rejects catalog containing a distribution root' {$x=Copy-Snapshot;$x.groups[0].category='Distribution';{Get-SDAuditFinding $script:p $x}|Should -Throw '*not security*'}
}
Describe 'Template and object assessment' {
    It 'outputs 17 evaluations including template' {$script:r.Count|Should -Be 17;@($script:r.id|Sort-Object -Unique).Count|Should -Be 17}
    It 'passes the approved synthetic template' {(Find-Result LAB-TEMPLATE).status|Should -Be 'Pass'}
    It 'flags changed template fingerprint' {$x=Copy-Snapshot;$x.template.daclHash='b'*64;$v=Get-SDAuditFinding $script:p $x|Select-Object -First 1;$v.status|Should -Be 'Fail';$v.detailEn|Should -Match 'TEMPLATE_HASH_DRIFT'}
    It 'flags owner outside approved template owner catalog' {$x=Copy-Snapshot;$x.template.ownerSid='S-1-5-32-544';$v=Get-SDAuditFinding $script:p $x|Select-Object -First 1;$v.detailEn|Should -Match 'TEMPLATE_OWNER_DRIFT'}
    It 'flags template inheritance enabled' {$x=Copy-Snapshot;$x.template.inheritanceProtected=$false;$v=Get-SDAuditFinding $script:p $x|Select-Object -First 1;$v.detailEn|Should -Match 'TEMPLATE_INHERITS'}
    It 'does not pass missing template descriptor' {$x=Copy-Snapshot;$x.template.daclHash=$null;$v=Get-SDAuditFinding $script:p $x|Select-Object -First 1;$v.status|Should -Be 'Unknown'}
    It 'passes directly protected object in complete fixture' {(Find-Result LAB-O001).status|Should -Be 'Pass'}
    It 'flags protected object adminCount zero' {(Find-Result LAB-O002).detailEn|Should -Match 'PROTECTED_FLAG_NOT_1'}
    It 'flags protected transitive object with inheritance enabled' {$v=Find-Result LAB-O003;$v.status|Should -Be 'Fail';$v.detailEn|Should -Match 'PROTECTED_INHERITS'}
    It 'includes distribution membership for SDProp protection' {$v=Find-Result LAB-O004;$v.status|Should -Be 'Pass';$v.detailEn|Should -Match 'membership=Protected'}
    It 'flags possible residual protection without calling it current privileged membership' {$v=Find-Result LAB-O005;$v.detailEn|Should -Match 'POSSIBLE_RESIDUAL_PROTECTION';$v.detailEn|Should -Match 'membership=NotProtected'}
    It 'flags residual adminCount even if inheritance enabled' {(Find-Result LAB-O006).detailEn|Should -Match 'POSSIBLE_RESIDUAL_ADMINCOUNT'}
    It 'does not infer residual protection solely from blocked inheritance' {(Find-Result LAB-O007).status|Should -Be 'Unknown'}
    It 'treats readable unset adminCount on standard account as N/A' {(Find-Result LAB-O008).status|Should -Be 'NotApplicable'}
    It 'does not call adminCount residual if membership incomplete' {$v=Find-Result LAB-O009;$v.status|Should -Be 'Unknown';$v.detailEn|Should -Match 'membership=Unknown'}
    It 'does not pass unreadable ACL' {(Find-Result LAB-O010).status|Should -Be 'Unknown'}
    It 'flags protected DACL fingerprint drift for review' {(Find-Result LAB-O011).detailEn|Should -Match 'PROTECTED_DACL_DRIFT'}
    It 'terminates on cycle without inventing protection' {(Find-Result LAB-O012).status|Should -Be 'NotApplicable'}
    It 'recognizes explicitly protected account SID' {(Find-Result LAB-O013).status|Should -Be 'Pass'}
    It 'recognizes protected group itself' {(Find-Result LAB-O014).status|Should -Be 'Pass'}
    It 'combines observed issues for protected computer' {$v=Find-Result LAB-O015;$v.detailEn|Should -Match 'PROTECTED_FLAG_NOT_1,PROTECTED_INHERITS,PROTECTED_DACL_DRIFT'}
    It 'does not treat unreadable adminCount as zero' {(Find-Result LAB-O016).status|Should -Be 'Unknown'}
    It 'does not pass protected object if template baseline has drifted' {$x=Copy-Snapshot;$x.template.ownerSid='S-1-5-32-544';$v=Get-SDAuditFinding $script:p $x|Where-Object subject -eq LAB-O001;$v.status|Should -Be 'Unknown'}
    It 'treats missing root catalog as unknown' {$x=Copy-Snapshot;$x.groups=@($x.groups|Where-Object sid -ne $script:p.protectedGroupSids[1]);$v=Get-SDAuditFinding $script:p $x|Where-Object subject -eq LAB-O005;$v.status|Should -Be 'Unknown'}
    It 'keeps observed protected deviation when other evidence incomplete' {$x=Copy-Snapshot;$x.objects[2].complete=$false;$v=Get-SDAuditFinding $script:p $x|Where-Object subject -eq LAB-O003;$v.status|Should -Be 'Fail'}
    It 'marks bounded traversal unknown' {
        $x=Copy-Snapshot;$base='S-1-5-21-111111111-222222222-333333333-';$gs=@(1..120|ForEach-Object {@{sid="$base$(4000+$_)";name="LAB-WIDE-$_";category='Security';parents=@();complete=$true}})
        $x.groups+=$gs;$x.objects[4].parents=@($gs.sid)
        $v=Get-SDAuditFinding $script:p $x -MaxSteps 100|Where-Object subject -eq LAB-O005;$v.status|Should -Be 'Unknown';$v.detailEn|Should -Match 'limit=True'
    }
    It 'calculates summary' {$s=Get-ADIGTSummary $script:r;$s.total|Should -Be 17;$s.pass|Should -Be 5;$s.fail|Should -Be 6;$s.unknown|Should -Be 4;$s.notApplicable|Should -Be 2;$s.coverage|Should -Be 73.33}
}
Describe 'Lab guard and read wrappers' {
    BeforeAll {$script:lab=Copy-Policy;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example'}
    It 'requires explicit lab authorization' {{Get-SDLabSnapshot $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example'}|Should -Throw}
    It 'rejects fixture policy on live adapter' {{Get-SDLabSnapshot $script:p 'dc.corp.example.com' 'OU=Test,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
    It 'rejects out-of-scope domain controller' {{Get-SDLabSnapshot $script:lab 'dc.other.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain-root scope' {{Get-SDLabSnapshot $script:lab 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'blocks real collection without Windows on Linux' {if(-not $IsWindows){{Get-SDLabSnapshot $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*Windows*'}else{Set-ItResult -Skipped -Because 'Linux-only gate'}}
    It 'rejects mismatched returned domain' {
        Mock Initialize-SDAD {} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.AdminSDHolder
        {Get-SDLabSnapshot $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*domain differs*'
    }
    It 'reads scoped mocked inventory and template and identifies observed missing protection without passing lab data' {
        Mock Initialize-SDAD {} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADTemplate {[pscustomobject]@{nTSecurityDescriptor='template'}} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADObjects {[pscustomobject]@{ObjectClass='user';objectSid='S-1-5-21-111111111-222222222-333333333-3333';ObjectGUID='mock-id';Name='Mock';memberOf=@();primaryGroupID=512;adminCount=0;nTSecurityDescriptor='object'}} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;Name=$Sid;GroupCategory='Security';DistinguishedName="CN=$Sid,DC=lab,DC=example";memberOf=@()}} -ModuleName ADIGT.AdminSDHolder
        Mock Convert-SDDescriptor {param($Descriptor);@{inheritanceProtected=$true;daclHash='a'*64;ownerSid='S-1-5-21-111111111-222222222-333333333-512'}} -ModuleName ADIGT.AdminSDHolder
        $x=Get-SDLabSnapshot $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead
        $x.objects[0].complete|Should -BeFalse;$x.objects[0].parents[0]|Should -Be $script:lab.protectedGroupSids[0]
        $v=@(Get-SDAuditFinding $script:lab $x);$v[0].status|Should -Be 'Unknown';$v[1].status|Should -Be 'Fail';$v[1].detailEn|Should -Match 'PROTECTED_FLAG_NOT_1'
        Should -Invoke Read-SDADObjects -ModuleName ADIGT.AdminSDHolder -Times 1 -Exactly
    }
    It 'fails closed when mapped group is distribution' {
        Mock Initialize-SDAD {} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADTemplate {[pscustomobject]@{nTSecurityDescriptor=$null}} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADObjects {} -ModuleName ADIGT.AdminSDHolder
        Mock Read-SDADGroup {param($Sid,$Server);[pscustomobject]@{SID=$Sid;GroupCategory='Distribution'}} -ModuleName ADIGT.AdminSDHolder
        {Get-SDLabSnapshot $script:lab 'dc.lab.example' 'OU=Test,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw '*security group*'
    }
    It 'keeps unknown descriptor fields null' {
        InModuleScope ADIGT.AdminSDHolder {$v=Convert-SDDescriptor $null;$v.daclHash|Should -BeNullOrEmpty;$v.inheritanceProtected|Should -BeNullOrEmpty}
    }
}
Describe 'Evidence export' {
    It 'exports five artifacts and localized titles' {
        $o=Join-Path $TestDrive 'sd';$null=Export-ADIGTEvidence $script:r $o $script:p -ReportKind AdminSDHolder
        @(Get-ChildItem $o -File).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 17
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'AdminSDHolder audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria AdminSDHolder'
    }
    It 'labels live exports sensitive' {
        $p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';$o=Join-Path $TestDrive 'lab'
        $null=Export-ADIGTEvidence @() $o $p -ReportKind AdminSDHolder
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Sensitive evidence'
    }
}
