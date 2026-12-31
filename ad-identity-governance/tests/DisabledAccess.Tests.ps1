BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.DisabledAccess.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/disabled-access.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/disabled-access.snapshot.json'
 $script:p=Read-DAPolicy $pp;$script:x=Read-DAFixture $xp;$script:r=@(Get-DAAuditFinding $p $x)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($id){$script:r|Where-Object subject -eq $id}
}
Describe 'Disabled account validation' {
 It 'loads the fixture and policy' {$script:x.accounts.Count|Should -Be 26;$script:x.groups.Count|Should -Be 14;$script:x.directGrants.Count|Should -Be 4}
 It 'rejects duplicate policy SID' {$p=Copy-P;$p.groups[1].sid=$p.groups[0].sid;{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid risk' {$p=Copy-P;$p.groups[0].risk='Low';{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects bad SID' {$p=Copy-P;$p.groups[0].sid='test';{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong mode domain' {$p=Copy-P;$p.domain='lab.example';{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid date' {$p=Copy-P;$p.fixtureAsOfDate='2026-02-30';{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate resource' {$p=Copy-P;$p.resources[1].id=$p.resources[0].id;{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects exception without owner' {$p=Copy-P;$p.exceptions[0].owner='';{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects exception for baseline' {$p=Copy-P;$p.exceptions[0].groupSid=$p.groups[0].sid;{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate exception' {$p=Copy-P;$p.exceptions[1]=$p.exceptions[0];{Read-DAPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate group' {$x=Copy-X;$x.groups[1].sid=$x.groups[0].sid;{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate user SID' {$x=Copy-X;$x.accounts[1].sid=$x.accounts[0].sid;{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate user ID' {$x=Copy-X;$x.accounts[1].id=$x.accounts[0].id;{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects string enabled' {$x=Copy-X;$x.accounts[0].enabled='False';{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects foreign primary SID' {$x=Copy-X;$x.accounts[0].primaryGroupSid='S-1-5-21-1-2-3-513';{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects invalid grant' {$x=Copy-X;$x.directGrants[0].permission='Other';{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects grant outside catalog' {$x=Copy-X;$x.directGrants[0].resourceId='LAB-UNKNOWN';{Get-DAAuditFinding $script:p $x}|Should -Throw}
 It 'rejects nonsecurity policy group' {$x=Copy-X;$x.groups[0].category='Distribution';{Get-DAAuditFinding $script:p $x}|Should -Throw}
 It 'rejects duplicate membership' {$x=Copy-X;$x.accounts[0].directGroups=@($x.groups[0].sid,$x.groups[0].sid);{Read-DAFixture (Save-J $x)}|Should -Throw}
 It 'rejects invalid coverage value' {$x=Copy-X;$x.grantCoverageComplete='true';{Read-DAFixture (Save-J $x)}|Should -Throw}
}
Describe 'Fictional classification' {
 It 'classifies <id> as <status> with <severity>' -ForEach @(
@{id='LAB-D001';status='Pass';severity='Low'}
@{id='LAB-D002';status='Fail';severity='Critical'}
@{id='LAB-D003';status='Fail';severity='Critical'}
@{id='LAB-D004';status='Fail';severity='Critical'}
@{id='LAB-D005';status='Fail';severity='Medium'}
@{id='LAB-D006';status='Pass';severity='Low'}
@{id='LAB-D007';status='Pass';severity='Low'}
@{id='LAB-D008';status='NotApplicable';severity='Medium'}
@{id='LAB-D009';status='Fail';severity='High'}
@{id='LAB-D010';status='Fail';severity='High'}
@{id='LAB-D011';status='Unknown';severity='Medium'}
@{id='LAB-D012';status='Unknown';severity='Medium'}
@{id='LAB-D013';status='Unknown';severity='Medium'}
@{id='LAB-D014';status='NotApplicable';severity='Low'}
@{id='LAB-D015';status='Unknown';severity='Medium'}
@{id='LAB-D016';status='Fail';severity='High'}
@{id='LAB-D017';status='Pass';severity='Low'}
@{id='LAB-D018';status='Fail';severity='Critical'}
@{id='LAB-D019';status='Fail';severity='Critical'}
@{id='LAB-D020';status='Unknown';severity='Medium'}
@{id='LAB-D021';status='Fail';severity='High'}
@{id='LAB-D022';status='Fail';severity='Critical'}
@{id='LAB-D023';status='Fail';severity='Medium'}
@{id='LAB-D024';status='Fail';severity='High'}
@{id='LAB-D025';status='Fail';severity='Critical'}
@{id='LAB-D026';status='Unknown';severity='Medium'}
 ) {$v=Find-R $id;$v.status|Should -Be $status;$v.severity|Should -Be $severity}
 It 'records nested path' {(Find-R LAB-D003).detailEn|Should -Match 'route=Nested'}
 It 'records primary group' {(Find-R LAB-D004).detailEn|Should -Match 'route=Primary'}
 It 'records expired exception' {(Find-R LAB-D009).detailEn|Should -Match 'exception=Expired'}
 It 'records unapproved exception' {(Find-R LAB-D010).detailEn|Should -Match 'exception=Unapproved'}
 It 'records ACL Allow' {(Find-R LAB-D016).detailEn|Should -Match 'DIRECT_ACL_ALLOW'}
 It 'retains Deny without assuming effective access' {(Find-R LAB-D018).detailEn|Should -Match 'directDenyCount=1'}
 It 'deduplicates multiple routes' {(Find-R LAB-D022).detailEn|Should -Match 'residualCount=1'}
 It 'does not cascade retention' {(Find-R LAB-D024).detailEn|Should -Match 'approvedRetained=1'}
 It 'emits unique ids' {@($script:r.id|Sort-Object -Unique).Count|Should -Be 26}
 It 'uses fixed UTC reference' {(Find-R LAB-D001).detailEn|Should -Match '2026-12-30T00:00:00'}
 It 'marks incomplete inventory as Unknown absent positive evidence' {$x=Copy-X;$x.inventoryComplete=$false;$r=@(Get-DAAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-D001').status|Should -Be Unknown;($r|Where-Object subject -eq 'LAB-D002').status|Should -Be Fail}
 It 'marks ACL coverage incomplete' {$x=Copy-X;$x.grantCoverageComplete=$false;$r=@(Get-DAAuditFinding $script:p $x);($r|Where-Object id -eq 'DA-SCOPE').status|Should -Be Unknown}
 It 'marks absent catalog group incomplete' {$x=Copy-X;$x.groups=@($x.groups|Where-Object sid -ne $script:p.groups[1].sid);$r=@(Get-DAAuditFinding $script:p $x);($r|Where-Object subject -eq 'LAB-D001').status|Should -Be Unknown}
 It 'marks empty scope N/A' {$x=Copy-X;$x.accounts=@();$x.directGrants=@();$r=@(Get-DAAuditFinding $script:p $x);$r[0].status|Should -Be NotApplicable}
 It 'limits traversal depth' {$x=Copy-X;$a=$x.accounts[0];$a.directGroups=@($script:p.groups[4].sid);$x.groups[0].parents=@($script:p.groups[5].sid);$g=$x.groups|Where-Object sid -eq $script:p.groups[5].sid;$g.parents=@($script:p.groups[6].sid);$g=$x.groups|Where-Object sid -eq $script:p.groups[6].sid;$g.parents=@($script:p.groups[8].sid);$r=@(Get-DAAuditFinding $script:p $x -MaxDepth 2);($r|Where-Object subject -eq 'LAB-D001').detailEn|Should -Match 'traversalLimited=True'}
 It 'limits traversal steps' {$x=Copy-X;$x.accounts[0].directGroups=@($x.groups.sid);$r=@(Get-DAAuditFinding $script:p $x -MaxSteps 10);($r|Where-Object subject -eq 'LAB-D001').detailEn|Should -Match 'traversalLimited=True'}
}
Describe 'Read-only collector guardrails' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfDate=$null;$script:lp.groups=@($script:lp.groups[0],$script:lp.groups[1])
 }
 It 'requires explicit authorization' {{Get-DALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example'}|Should -Throw}
 It 'rejects foreign DC' {{Get-DALabSnapshot $script:lp 'dc.other.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects domain root' {{Get-DALabSnapshot $script:lp 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects fixture policy for lab' {{Get-DALabSnapshot $script:p 'dc.corp.example.com' 'OU=Lab,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
 It 'collects only scoped objects and exact catalog SID, remains Unknown' {
  Mock -ModuleName ADIGT.DisabledAccess Initialize-DAAD {}
  Mock -ModuleName ADIGT.DisabledAccess Read-DADomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-111111111-222222222-333333333'}}
  Mock -ModuleName ADIGT.DisabledAccess Read-DAGroups {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-513';DistinguishedName='CN=Baseline,OU=Lab,DC=lab,DC=example';Name='Baseline';GroupCategory='Security';memberOf=@()}}
  Mock -ModuleName ADIGT.DisabledAccess Read-DAGroup {[pscustomobject]@{SID=$Sid;DistinguishedName='CN=Admins,CN=Users,DC=lab,DC=example';Name='Admins';GroupCategory='Security';memberOf=@()}}
  Mock -ModuleName ADIGT.DisabledAccess Read-DAUsers {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-3001';DistinguishedName='CN=Test,OU=Lab,DC=lab,DC=example';ObjectGUID='mock-guid';SamAccountName='test';Enabled=$false;primaryGroupID=513;memberOf=@('CN=Admins,CN=Users,DC=lab,DC=example')}}
  $x=Get-DALabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.groups.Count|Should -Be 2;$x.accounts.Count|Should -Be 1;$x.directGrants.Count|Should -Be 0
  $r=@(Get-DAAuditFinding $script:lp $x);($r|Where-Object subject -eq 'mock-guid').status|Should -Be Unknown;($r|Where-Object subject -eq 'mock-guid').severity|Should -Be Critical
  Should -Invoke Read-DAGroup -ModuleName ADIGT.DisabledAccess -Times 1 -Exactly -ParameterFilter {$Sid -eq 'S-1-5-21-111111111-222222222-333333333-512'}
 }
}
