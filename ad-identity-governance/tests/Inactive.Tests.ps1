BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Inactive.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.Foundation.psm1') -Force
    $script:pp=Join-Path $PSScriptRoot '../config/inactive.lab.json'
    $script:xp=Join-Path $PSScriptRoot '../fixtures/inactive.accounts.json'
    $script:p=Read-IAPolicy $script:pp
    $script:x=Read-IAFixture $script:xp
    $script:r=@(Get-IAAuditFinding $script:p $script:x)
    function Copy-Policy {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable}
    function Copy-Snapshot {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable}
    function Save-Json($o,$name){$f=Join-Path $TestDrive $name;ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
    function Find-Result($id){$script:r|Where-Object subject -eq $id}
}
Describe 'Policy and fixture validation' {
    It 'loads four thresholds and 22 accounts' {$script:p.thresholdDays.Count|Should -Be 4;$script:x.accounts.Count|Should -Be 22}
    It 'rejects non-fictional fixture domain' {$p=Copy-Policy;$p.domain='lab.example';{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects unordered thresholds' {$p=Copy-Policy;$p.thresholdDays=@(30,90,60,180);{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects equal thresholds' {$p=Copy-Policy;$p.thresholdDays=@(30,60,60,180);{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects string threshold' {$p=Copy-Policy;$p.thresholdDays=@('30',60,90,180);{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects fewer thresholds' {$p=Copy-Policy;$p.thresholdDays=@(30,60);{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects negative lag' {$p=Copy-Policy;$p.lagDays=-1;{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects bad date' {$p=Copy-Policy;$p.fixtureAsOfDate='2026-02-30';{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'requires current clock for lab' {$p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate exception GUID' {$p=Copy-Policy;$p.exceptions+=@($p.exceptions[0]);{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'requires exception owner and reason' {$p=Copy-Policy;$p.exceptions[0].owner='';{Read-IAPolicy (Save-Json $p 'p.json')}|Should -Throw}
    It 'rejects duplicate account GUID' {$x=Copy-Snapshot;$x.accounts[1].guid=$x.accounts[0].guid;{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects duplicate fixture ID' {$x=Copy-Snapshot;$x.accounts[1].id=$x.accounts[0].id;{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects non-fixture account name' {$x=Copy-Snapshot;$x.accounts[0].name='Real';{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects invalid filetime' {$x=Copy-Snapshot;$x.accounts[0].logonFileTime=-1;{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects string filetime' {$x=Copy-Snapshot;$x.accounts[0].logonFileTime='123';{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects populated unread timestamp' {$x=Copy-Snapshot;$x.accounts[0].logonRead=$false;{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects readable null timestamp' {$x=Copy-Snapshot;$x.accounts[0].logonFileTime=$null;{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
    It 'rejects string enabled state' {$x=Copy-Snapshot;$x.accounts[0].enabled='true';{Read-IAFixture (Save-Json $x 'x.json')}|Should -Throw}
}
Describe 'Inactivity classification' {
    It 'produces 22 unique rows' {$script:r.Count|Should -Be 22;@($script:r.id|Sort-Object -Unique).Count|Should -Be 22}
    It 'passes recent replicated logon' {(Find-Result LAB-I001).status|Should -Be Pass}
    It 'uses an explicit conservative buffer at threshold' {$v=Find-Result LAB-I002;$v.status|Should -Be Unknown;$v.detailEn|Should -Match 'LAG_BOUNDARY_REVIEW'}
    It 'assigns low risk after 30 day band plus lag' {$v=Find-Result LAB-I003;$v.status|Should -Be Fail;$v.severity|Should -Be Low;$v.detailEn|Should -Match 'bandDays=30'}
    It 'assigns medium at 60 band' {(Find-Result LAB-I004).severity|Should -Be Medium}
    It 'assigns high at 90 band' {(Find-Result LAB-I005).severity|Should -Be High}
    It 'assigns critical at 180 band' {(Find-Result LAB-I006).severity|Should -Be Critical}
    It 'exempts new account without recorded logon temporarily' {$v=Find-Result LAB-I007;$v.status|Should -Be NotApplicable;$v.detailEn|Should -Match 'NEW_ACCOUNT_GRACE'}
    It 'flags no recorded logon as candidate only' {$v=Find-Result LAB-I008;$v.status|Should -Be Fail;$v.detailEn|Should -Match 'NO_RECORDED_LOGON_CANDIDATE'}
    It 'distinguishes unreadable timestamp from zero' {(Find-Result LAB-I009).status|Should -Be Unknown}
    It 'excludes disabled account without claiming safety' {$v=Find-Result LAB-I010;$v.status|Should -Be NotApplicable;$v.detailEn|Should -Match 'DISABLED_OUT_OF_SCOPE'}
    It 'does not infer enabled state' {(Find-Result LAB-I011).status|Should -Be Unknown}
    It 'honors approved unexpired exception only for complete candidate' {$v=Find-Result LAB-I012;$v.status|Should -Be NotApplicable;$v.detailEn|Should -Match 'APPROVED_EXCEPTION';$v.detailEn|Should -Match 'expiryUTC=2027-01-31'}
    It 'treats expiration at reference date as expired' {$v=Find-Result LAB-I013;$v.status|Should -Be Fail;$v.detailEn|Should -Match 'exception=Expired'}
    It 'does not honor unapproved exception' {$v=Find-Result LAB-I014;$v.status|Should -Be Fail;$v.detailEn|Should -Match 'exception=Unapproved'}
    It 'flags future logon as inconsistent not recent' {(Find-Result LAB-I015).detailEn|Should -Match 'TIMESTAMP_INCONSISTENT'}
    It 'flags logon before creation' {(Find-Result LAB-I016).detailEn|Should -Match 'TIMESTAMP_INCONSISTENT'}
    It 'requires creation date' {(Find-Result LAB-I017).status|Should -Be Unknown}
    It 'does not allow exception to mask incomplete evidence' {$v=Find-Result LAB-I018;$v.status|Should -Be Unknown;$v.detailEn|Should -Match 'UNVERIFIED'}
    It 'marks no recorded logon between grace and threshold unknown' {(Find-Result LAB-I019).status|Should -Be Unknown}
    It 'passes one day below first threshold' {(Find-Result LAB-I020).status|Should -Be Pass}
    It 'marks one day below adjusted threshold unknown' {(Find-Result LAB-I021).status|Should -Be Unknown}
    It 'marks future creation inconsistent' {(Find-Result LAB-I022).detailEn|Should -Match 'TIMESTAMP_INCONSISTENT'}
    It 'respects custom threshold and buffer' {$p=Copy-Policy;$p.thresholdDays=@(10,20,30,40);$p.lagDays=0;$v=Get-IAAuditFinding $p $script:x|Where-Object subject -eq LAB-I002;$v.status|Should -Be Fail;$v.severity|Should -Be High}
    It 'uses fixed fixture date independent of actual clock' {$v=Get-IAAuditFinding $script:p $script:x -AsOf ([DateTimeOffset]'2030-01-01')|Where-Object subject -eq LAB-I001;$v.status|Should -Be Pass;$v.detailEn|Should -Match '2026-12-30'}
    It 'does not pass incomplete recent account' {$x=Copy-Snapshot;$x.accounts[0].complete=$false;$v=Get-IAAuditFinding $script:p $x|Where-Object subject -eq LAB-I001;$v.status|Should -Be Unknown}
    It 'does not assert pass or fail if scope incomplete' {$x=Copy-Snapshot;$x.inventoryComplete=$false;$r=@(Get-IAAuditFinding $script:p $x);$r.Count|Should -Be 23;@($r|Where-Object status -in @('Pass','Fail')).Count|Should -Be 0}
    It 'marks empty complete inventory N/A' {$x=Copy-Snapshot;$x.accounts=@();$r=@(Get-IAAuditFinding $script:p $x);$r.Count|Should -Be 1;$r[0].status|Should -Be NotApplicable}
    It 'marks empty incomplete inventory unknown' {$x=Copy-Snapshot;$x.accounts=@();$x.inventoryComplete=$false;$r=@(Get-IAAuditFinding $script:p $x);$r.Count|Should -Be 1;$r[0].status|Should -Be Unknown}
    It 'computes expected summary' {$s=Get-ADIGTSummary $script:r;$s.total|Should -Be 22;$s.pass|Should -Be 2;$s.fail|Should -Be 7;$s.unknown|Should -Be 10;$s.notApplicable|Should -Be 3;$s.coverage|Should -Be 47.37}
}
Describe 'Guarded lab read-only collector' {
    BeforeAll {$script:lab=Copy-Policy;$script:lab.mode='AuthorizedLab';$script:lab.domain='lab.example';$script:lab.fixtureAsOfDate=$null;$script:base='OU=Lab,DC=lab,DC=example'}
    It 'requires explicit authorization' {{Get-IALabSnapshot $script:lab dc.lab.example $script:base}|Should -Throw}
    It 'rejects fixture policy' {{Get-IALabSnapshot $script:p dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw}
    It 'rejects foreign DC' {{Get-IALabSnapshot $script:lab dc.other.example $script:base -AuthorizeLabRead}|Should -Throw}
    It 'rejects domain root' {{Get-IALabSnapshot $script:lab dc.lab.example 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'rejects ambiguous DN' {{Get-IALabSnapshot $script:lab dc.lab.example 'OU=Lab+CN=X,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
    It 'blocks real collection on Linux' {if(-not $IsWindows){{Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*Windows*'}else{Set-ItResult -Skipped -Because 'Linux-only gate'}}
    It 'verifies domain before collection' {
        Mock Initialize-IAAD {} -ModuleName ADIGT.Inactive
        Mock Read-IADomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}} -ModuleName ADIGT.Inactive
        Mock Read-IAUsers {throw 'Unexpected read'} -ModuleName ADIGT.Inactive
        {Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*domain differs*'
        Should -Invoke Read-IAUsers -ModuleName ADIGT.Inactive -Times 0 -Exactly
    }
    It 'normalizes positive filetime but does not pass lab evidence' {
        Mock Initialize-IAAD {} -ModuleName ADIGT.Inactive
        Mock Read-IADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Inactive
        Mock Read-IAUsers {[pscustomobject]@{ObjectGUID='11111111-2222-3333-4444-000000000001';DistinguishedName='CN=Mock,OU=Lab,DC=lab,DC=example';SamAccountName='mock';Enabled=$true;whenCreated=[datetime]::UtcNow.AddDays(-400);lastLogonTimestamp=[datetime]::UtcNow.AddDays(-200).ToFileTimeUtc()}} -ModuleName ADIGT.Inactive
        $x=Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead
        $x.accounts.Count|Should -Be 1;$x.accounts[0].logonRead|Should -BeTrue;$x.accounts[0].complete|Should -BeFalse
        $r=@(Get-IAAuditFinding $script:lab $x);$r.Count|Should -Be 2;@($r|Where-Object status -eq Unknown).Count|Should -Be 2
        Should -Invoke Read-IAUsers -ModuleName ADIGT.Inactive -Times 1 -Exactly
    }
    It 'treats zero live filetime and unspecified creation as unknown' {
        Mock Initialize-IAAD {} -ModuleName ADIGT.Inactive
        Mock Read-IADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Inactive
        Mock Read-IAUsers {[pscustomobject]@{ObjectGUID='11111111-2222-3333-4444-000000000001';DistinguishedName='CN=Mock,OU=Lab,DC=lab,DC=example';SamAccountName='mock';Enabled=$true;whenCreated=[DateTime]::SpecifyKind([datetime]::Now,[DateTimeKind]::Unspecified);lastLogonTimestamp=[long]0}} -ModuleName ADIGT.Inactive
        $x=Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead
        $x.accounts[0].logonRead|Should -BeFalse;$x.accounts[0].createdFileTime|Should -BeNullOrEmpty
    }
    It 'rejects returned object outside scope' {
        Mock Initialize-IAAD {} -ModuleName ADIGT.Inactive
        Mock Read-IADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Inactive
        Mock Read-IAUsers {[pscustomobject]@{ObjectGUID='11111111-2222-3333-4444-000000000001';DistinguishedName='CN=Mock,OU=Other,DC=lab,DC=example'}} -ModuleName ADIGT.Inactive
        {Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*scoped identity*'
    }
    It 'fails closed on retrieval errors' {
        Mock Initialize-IAAD {} -ModuleName ADIGT.Inactive
        Mock Read-IADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example'}} -ModuleName ADIGT.Inactive
        Mock Read-IAUsers {throw 'Denied'} -ModuleName ADIGT.Inactive
        {Get-IALabSnapshot $script:lab dc.lab.example $script:base -AuthorizeLabRead}|Should -Throw '*Denied*'
    }
}
Describe 'Evidence export' {
    It 'exports five artifacts and localized report titles' {
        $o=Join-Path $TestDrive 'out';$null=Export-ADIGTEvidence $script:r $o $script:p -ReportKind InactiveAccounts
        @(Get-ChildItem $o -File).Count|Should -Be 5;@(Import-Csv (Join-Path $o 'findings.csv')).Count|Should -Be 22
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Inactive account audit'
        Get-Content (Join-Path $o 'report.pt-BR.html') -Raw|Should -Match 'Auditoria de contas inativas'
    }
    It 'labels lab report sensitive' {
        $p=Copy-Policy;$p.mode='AuthorizedLab';$p.domain='lab.example';$o=Join-Path $TestDrive 'lab'
        $null=Export-ADIGTEvidence @() $o $p -ReportKind InactiveAccounts
        Get-Content (Join-Path $o 'report.en.html') -Raw|Should -Match 'Sensitive evidence'
    }
}
