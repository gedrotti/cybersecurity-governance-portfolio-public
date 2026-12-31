BeforeAll {
 Import-Module (Join-Path $PSScriptRoot '../src/ADIGT.AccessReview.psm1') -Force
 $script:pp=Join-Path $PSScriptRoot '../config/access-review.lab.json'
 $script:xp=Join-Path $PSScriptRoot '../fixtures/access-review.snapshot.json'
 $script:dp=Join-Path $PSScriptRoot '../fixtures/access-review.decisions.json'
 $script:p=Read-ARPolicy $script:pp;$script:x=Read-ARFixture $script:xp;$script:d=Read-ARDecisions $script:dp $script:p;$script:r=@(Get-ARFinding $script:p $script:x $script:d)
 function Copy-P {Get-Content $script:pp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-X {Get-Content $script:xp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Copy-D {Get-Content $script:dp -Raw|ConvertFrom-Json -AsHashtable -DateKind String}
 function Save-J($o){$f=Join-Path $TestDrive 'input.json';ConvertTo-Json -InputObject $o -Depth 20|Set-Content -LiteralPath $f;$f}
 function Find-R($n,$sid=2201){$g='30000000-0000-4000-8000-{0:D12}' -f $n;$script:r|Where-Object {$_.accountGuid -eq $g -and $_.groupSid.EndsWith("-$sid")}}
}
Describe 'Access review schema' {
 It 'loads campaign sample' {$script:x.accounts.Count|Should -Be 28;$script:d.decisions.Count|Should -Be 25;$script:p.groups.Count|Should -Be 4}
 It 'rejects duplicate subject GUID' {$p=Copy-P;$p.principals[1].guid=$p.principals[0].guid;{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid principal type' {$p=Copy-P;$p.principals[0].kind='Other';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'requires human person ID' {$p=Copy-P;$p.principals[0].personId=$null;{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects conflicting person state' {$p=Copy-P;$p.principals[1].personId=$p.principals[0].personId;$p.principals[1].state='Separated';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects nonhuman with person ID' {$p=Copy-P;$p.principals[0].kind='Service';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate catalog SID' {$p=Copy-P;$p.groups[1].sid=$p.groups[0].sid;{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid risk' {$p=Copy-P;$p.groups[0].risk='Other';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects missing reviewer registry' {$p=Copy-P;$p.groups[0].reviewerGuids=@('30000000-0000-4000-8000-000000009999');{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate reviewers' {$p=Copy-P;$p.groups[0].reviewerGuids+=@($p.groups[0].reviewerGuids[0]);{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects wrong domain' {$p=Copy-P;$p.domain='lab.example';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid campaign window' {$p=Copy-P;$p.startUtc=$p.dueUtc;{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects invalid timestamp' {$p=Copy-P;$p.dueUtc='2026-02-30T00:00:00Z';{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects stale threshold outside limit' {$p=Copy-P;$p.maxSnapshotAgeHours=721;{Read-ARPolicy (Save-J $p)}|Should -Throw}
 It 'rejects duplicate account' {$x=Copy-X;$x.accounts[1].guid=$x.accounts[0].guid;{Read-ARFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate group on account' {$x=Copy-X;$x.accounts[0].groups+=@($x.accounts[0].groups[0]);{Read-ARFixture (Save-J $x)}|Should -Throw}
 It 'rejects string account state' {$x=Copy-X;$x.accounts[0].enabled='true';{Read-ARFixture (Save-J $x)}|Should -Throw}
 It 'rejects nonfixture snapshot ID' {$x=Copy-X;$x.id='real';{Read-ARFixture (Save-J $x)}|Should -Throw}
 It 'rejects duplicate decision ID' {$d=Copy-D;$d.decisions[1].id=$d.decisions[0].id;{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
 It 'rejects competing decision on same pair' {$d=Copy-D;$d.decisions[1].accountGuid=$d.decisions[0].accountGuid;$d.decisions[1].groupSid=$d.decisions[0].groupSid;{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
 It 'rejects blank justification' {$d=Copy-D;$d.decisions[0].reason='';{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
 It 'rejects nonfixture evidence reference' {$d=Copy-D;$d.decisions[0].evidenceRef='real';{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
 It 'rejects invalid decision type' {$d=Copy-D;$d.decisions[0].decision='Delete';{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
 It 'rejects malformed reviewer GUID' {$d=Copy-D;$d.decisions[0].reviewerGuid='bad';{Read-ARDecisions (Save-J $d) $script:p}|Should -Throw}
}
Describe 'Fictional decision classification' {
 It 'classifies account <n> group <sid> as <status> and <severity>' -ForEach @(
@{n=2;sid=512;status='Fail';severity='Critical'}
@{n=4;sid=512;status='Fail';severity='Critical'}
@{n=7;sid=512;status='Fail';severity='Critical'}
@{n=9;sid=512;status='Fail';severity='Critical'}
@{n=11;sid=512;status='Fail';severity='Critical'}
@{n=12;sid=512;status='Fail';severity='Critical'}
@{n=29;sid=512;status='Fail';severity='Critical'}
@{n=1;sid=2201;status='Pass';severity='High'}
@{n=3;sid=2201;status='Unknown';severity='High'}
@{n=6;sid=2201;status='Fail';severity='High'}
@{n=8;sid=2201;status='Fail';severity='High'}
@{n=10;sid=2201;status='Fail';severity='High'}
@{n=13;sid=2201;status='Unknown';severity='High'}
@{n=14;sid=2201;status='Unknown';severity='High'}
@{n=15;sid=2201;status='Unknown';severity='High'}
@{n=16;sid=2201;status='Unknown';severity='High'}
@{n=17;sid=2201;status='Unknown';severity='High'}
@{n=18;sid=2201;status='Unknown';severity='High'}
@{n=19;sid=2201;status='Unknown';severity='High'}
@{n=22;sid=2201;status='Unknown';severity='High'}
@{n=25;sid=2201;status='Unknown';severity='High'}
@{n=26;sid=2201;status='Fail';severity='High'}
@{n=27;sid=2201;status='Fail';severity='High'}
@{n=28;sid=2201;status='Fail';severity='High'}
@{n=5;sid=2202;status='Fail';severity='Medium'}
@{n=20;sid=2202;status='Pass';severity='Medium'}
@{n=23;sid=9999;status='Unknown';severity='Medium'}
@{n=24;sid=2202;status='Pass';severity='Medium'}
@{n=26;sid=2202;status='Pass';severity='Medium'}
@{n=21;sid=2203;status='Fail';severity='Low'}
 ) {$v=Find-R $n $sid;$v.status|Should -Be $status;$v.severity|Should -Be $severity}
 It 'records decision ID and reference separately' {$v=Find-R 1;$v.decisionId|Should -Be 'LAB-D001';$v.evidenceRef|Should -Be 'LAB-TICKET-001'}
 It 'retention only for valid Keep' {(Find-R 1).proposal|Should -Be RetainProposed}
 It 'revoke is proposal, never remediation' {(Find-R 2 512).proposal|Should -Be ProposeRevocation}
 It 'does not retain separated user after Keep' {(Find-R 7 512).detailEn|Should -Match 'DISABLED_OR_SEPARATED_SUBJECT'}
 It 'blocks self review via different GUID' {(Find-R 9 512).detailEn|Should -Match 'SELF_REVIEW'}
 It 'blocks self review same GUID' {(Find-R 8).detailEn|Should -Match 'SELF_REVIEW'}
 It 'blocks disabled reviewer account when observed' {(Find-R 29 512).detailEn|Should -Match 'REVIEWER_NOT_ELIGIBLE'}
 It 'does not validate unobserved decision' {(Find-R 22).proposal|Should -Be Reconcile}
 It 'does not approve if unresolved identity' {(Find-R 18).detailEn|Should -Match 'SUBJECT_BINDING_UNVERIFIED'}
 It 'does not infer approval from no response' {(Find-R 4 512).proposal|Should -Be Escalate}
 It 'marks pending before deadline' {$p=Copy-P;$p.fixtureAsOfUtc='2026-12-29T18:00:00Z';$r=@(Get-ARFinding $p $script:x $script:d);($r|Where-Object {$_.accountGuid.EndsWith('000004')}).proposal|Should -Be RequestReview}
 It 'marks stale snapshot Unknown' {$p=Copy-P;$p.maxSnapshotAgeHours=1;$r=@(Get-ARFinding $p $script:x $script:d);@($r|Where-Object status -eq Pass).Count|Should -Be 0;($r|Where-Object id -eq 'AR-SCOPE').status|Should -Be Unknown}
 It 'future snapshot cannot be trusted' {$x=Copy-X;$x.capturedUtc='2026-12-31T00:00:00Z';$r=@(Get-ARFinding $script:p $x $script:d);@($r|Where-Object status -eq Fail).Count|Should -Be 0}
 It 'campaign before start with snapshot invalid has no decisions' {$p=Copy-P;$p.fixtureAsOfUtc='2026-12-27T00:00:00Z';$r=@(Get-ARFinding $p $script:x $script:d);@($r|Where-Object status -eq Pass).Count|Should -Be 0}
 It 'incomplete registry cannot pass' {$p=Copy-P;$p.registryComplete=$false;$r=@(Get-ARFinding $p $script:x $script:d);@($r|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'incomplete inventory cannot pass' {$x=Copy-X;$x.inventoryComplete=$false;$r=@(Get-ARFinding $script:p $x $script:d);@($r|Where-Object status -ne Unknown).Count|Should -Be 0}
 It 'empty campaign scope N/A' {$x=Copy-X;$x.accounts=@();$d=Copy-D;$d.decisions=@();(Get-ARFinding $script:p $x $d).status|Should -Be NotApplicable}
 It 'preserves distinct group items per account' {@($script:r|Where-Object accountGuid -eq '30000000-0000-4000-8000-000000000026').Count|Should -Be 2}
 It 'rejects excessive campaign item count' {{Get-ARFinding $script:p $script:x $script:d -MaxItems 2}|Should -Throw}
 It 'does not include noncatalog observed membership' {$x=Copy-X;$x.accounts[0].groups+=@('S-1-5-21-111111111-222222222-333333333-9998');$r=@(Get-ARFinding $script:p $x $script:d);$r.Count|Should -Be 30}
 It 'uses unique stable item IDs' {@($script:r.id|Sort-Object -Unique).Count|Should -Be 30}
 It 'prioritizes critical catalog items' {$script:r[0].severity|Should -Be Critical}
}
Describe 'Guarded lab collector' {
 BeforeEach {
  $script:lp=Copy-P;$script:lp.mode='AuthorizedLab';$script:lp.domain='lab.example';$script:lp.fixtureAsOfUtc=$null
  $script:lp.groups=@($script:lp.groups[0])
  Mock -ModuleName ADIGT.AccessReview Initialize-ARAD {}
  Mock -ModuleName ADIGT.AccessReview Read-ARDomain {[pscustomobject]@{DNSRoot='lab.example';DistinguishedName='DC=lab,DC=example';DomainSID='S-1-5-21-111111111-222222222-333333333'}}
  Mock -ModuleName ADIGT.AccessReview Read-ARGroup {[pscustomobject]@{SID=$Sid;GroupCategory='Security';DistinguishedName='CN=Group,OU=Groups,DC=lab,DC=example'}}
  Mock -ModuleName ADIGT.AccessReview Read-ARUsers {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-1001';DistinguishedName='CN=Test,OU=Lab,DC=lab,DC=example';ObjectGUID='30000000-0000-4000-8000-000000000001';Enabled=$true;memberOf=@('CN=Group,OU=Groups,DC=lab,DC=example')}}
 }
 It 'requires authorization' {{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example'}|Should -Throw}
 It 'rejects wrong DC' {{Get-ARLabSnapshot $script:lp 'dc.other.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects domain root' {{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects fixture mode' {{Get-ARLabSnapshot $script:p 'dc.corp.example.com' 'OU=Lab,DC=corp,DC=example,DC=com' -AuthorizeLabRead}|Should -Throw}
 It 'collects exact group and scoped users, no lab Pass' {
  $x=Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead
  $x.accounts.Count|Should -Be 1;$x.accounts[0].groups[0]|Should -Be $script:lp.groups[0].sid;$x.accounts[0].complete|Should -BeFalse
  $d=@{decisions=@()};$r=@(Get-ARFinding $script:lp $x $d);@($r|Where-Object status -eq Pass).Count|Should -Be 0
  Should -Invoke Read-ARGroup -ModuleName ADIGT.AccessReview -Times 1 -Exactly;Should -Invoke Read-ARUsers -ModuleName ADIGT.AccessReview -Times 1 -Exactly
 }
 It 'rejects foreign catalog SID' {$script:lp.groups[0].sid='S-1-5-21-1-2-3-512';{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects distribution group' {Mock -ModuleName ADIGT.AccessReview Read-ARGroup {[pscustomobject]@{SID=$Sid;GroupCategory='Distribution';DistinguishedName='CN=Group,DC=lab,DC=example'}};{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects wrong returned domain' {Mock -ModuleName ADIGT.AccessReview Read-ARDomain {[pscustomobject]@{DNSRoot='other.example';DistinguishedName='DC=other,DC=example'}};{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'rejects outside OU' {Mock -ModuleName ADIGT.AccessReview Read-ARUsers {[pscustomobject]@{SID='S-1-5-21-111111111-222222222-333333333-1001';DistinguishedName='CN=Test,OU=Other,DC=lab,DC=example';ObjectGUID='30000000-0000-4000-8000-000000000001'}};{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
 It 'fails closed on query error' {Mock -ModuleName ADIGT.AccessReview Read-ARUsers {throw 'query error'};{Get-ARLabSnapshot $script:lp 'dc.lab.example' 'OU=Lab,DC=lab,DC=example' -AuthorizeLabRead}|Should -Throw}
}
