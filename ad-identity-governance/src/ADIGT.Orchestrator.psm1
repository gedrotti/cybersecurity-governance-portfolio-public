Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$script:root=Split-Path -Parent $PSScriptRoot
Import-Module (Join-Path $PSScriptRoot 'ADIGT.RiskScore.psm1') -Force
$script:catalog=[ordered]@{
    'access-review'=@('Get-ADAccessReview.ps1','access-review','access-review.snapshot.json')
    'adminsdholder-audit'=@('Get-ADAdminSDHolderAudit.ps1','adminsdholder','adminsdholder.snapshot.json')
    'computer-compliance'=@('Get-ADComputerCompliance.ps1','computer-compliance','computer-compliance.snapshot.json')
    'cross-department'=@('Get-ADCrossDepartmentAccess.ps1','cross-department','cross-department.snapshot.json')
    'dc-health'=@('Get-ADDomainControllerHealthAudit.ps1','dc-health','dc-health.snapshot.json')
    'delegation-audit'=@('Get-ADDelegationAudit.ps1','delegation','delegation.snapshot.json')
    'disabled-account-access'=@('Get-ADDisabledAccountAccess.ps1','disabled-access','disabled-access.snapshot.json')
    'empty-groups'=@('Get-ADEmptyGroups.ps1','empty-groups','empty-groups.snapshot.json')
    'gpo-audit'=@('Get-ADGPOAudit.ps1','gpo-audit','gpo-audit.snapshot.json')
    'group-ownership'=@('Get-ADGroupOwnership.ps1','group-ownership','group-ownership.snapshot.json')
    'inactive-accounts'=@('Get-ADInactiveAccounts.ps1','inactive','inactive.accounts.json')
    'identity-lifecycle'=@('Get-ADIdentityLifecycleAudit.ps1','lifecycle','lifecycle.snapshot.json')
    'nested-group-audit'=@('Get-ADNestedGroupAudit.ps1','privilege','nested.graph.json')
    'ntfs-audit'=@('Get-ADNTFSAudit.ps1','ntfs','ntfs.snapshot.json')
    'orphan-accounts'=@('Get-ADOrphanAccounts.ps1','orphan','orphan.accounts.json')
    'ou-compliance'=@('Get-ADOUCompliance.ps1','ou-compliance','ou-compliance.snapshot.json')
    'password-compliance'=@('Get-ADPasswordCompliance.ps1','password-compliance','password-compliance.snapshot.json')
    'privileged-account-audit'=@('Get-ADPrivilegeAudit.ps1','privilege','privilege.accounts.json')
    'service-account'=@('Get-ADServiceAccountAudit.ps1','service-accounts','service-accounts.snapshot.json')
    'share-permissions'=@('Get-ADSharePermissions.ps1','share-permissions','share-permissions.snapshot.json')
    'sod'=@('Get-ADSoDViolations.ps1','sod','sod.snapshot.json')
}
$script:derived=[ordered]@{
    'risk'=@('Get-ADRiskScore.ps1','risk.json','risk_export_complete')
    'mapping'=@('Get-ADComplianceMapping.ps1','mapping.json','compliance_mapping_export_complete')
    'remediation'=@('Get-ADRemediationPlan.ps1','remediation.json','remediation_proposal_export_complete')
    'executive'=@('Get-ADExecutiveReport.ps1','executive.json','executive_report_export_complete')
    'dashboard'=@('Get-ADGovernanceDashboard.ps1','dashboard.json','governance_dashboard_export_complete')
    'comparison'=@('Compare-ADAuditSnapshots.ps1','comparison.json','audit_snapshot_comparison_complete')
    'archive'=@('Export-ADAuditEvidence.ps1','receipt.json','audit_evidence_export_complete')
}
function Convert-GADate {
    param([string]$Date)
    $d=[datetime]::MinValue
    if(-not [datetime]::TryParseExact($Date,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$d)){throw 'Date must be yyyy-MM-dd.'}
    $d
}
function Get-GAFile {
    param([string]$Path)
    if([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('\\') -or $Path.StartsWith('//')){throw 'Local file required.'}
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f -isnot [IO.FileInfo] -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Local regular file required.'}
    for($d=$f.Directory;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse points are not accepted.'}}
    $f
}
function Get-GASha {
    param([string]$Path)
    (Get-FileHash -LiteralPath (Get-GAFile $Path).FullName -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Read-GAJson {
    param([string]$Path)
    $f=Get-GAFile $Path
    Get-Content -LiteralPath $f.FullName -Raw|ConvertFrom-Json -AsHashtable -DateKind String
}
function Write-GAJson {
    param([string]$Path,$Data)
    $bytes=[Text.UTF8Encoding]::new($false).GetBytes(($Data|ConvertTo-Json -Depth 20)+"`n")
    $o=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$o.Write($bytes,0,$bytes.Length)}finally{$o.Dispose()}
}
function Invoke-GAScript {
    param([string]$ScriptName,[hashtable]$Arguments)
    # Only static catalogue entries reach this function. Never pass any lab credentials or authorization.
    $path=(Get-GAFile (Join-Path $script:root $ScriptName)).FullName
    & $path @Arguments | Out-Null
}
function Test-GAMarker {
    param([string]$Path,[string]$Event,[long]$Count)
    $m=Read-GAJson $Path
    if($m.mode -cne 'Fixture' -or $m.event -cne $Event -or $m.status -cne 'success' -or $m.count -ne $Count){throw 'Invalid child completion marker.'}
}
function Get-GAAssessment {
    param([string]$PolicyPath,[string[]]$Paths)
    Import-Module (Join-Path $PSScriptRoot 'ADIGT.RiskScore.psm1') -Force
    $policy=Read-RiskPolicy $PolicyPath
    Get-RiskAssessment -Policy $policy -EvidencePath $Paths
}
function Assert-GAModuleEvidence {
    param([object[]]$Rows,$Assessment)
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    if($Rows.Count -ne $Assessment.modules.Count){throw 'Derived module cardinality mismatch.'}
    foreach($m in $Rows){
        if(-not $seen.Add($m.module)){throw 'Duplicate derived module.'}
        $a=@($Assessment.modules|Where-Object module -ceq $m.module)
        if($a.Count -ne 1 -or $m.sourceSha256 -cne $a[0].sourceSha256 -or $m.completionSha256 -cne $a[0].completionSha256){throw 'Derived source hash mismatch.'}
        foreach($k in @('availability','total','pass','fail','unknown','notApplicable')){if($m[$k] -cne $a[0].$k){throw 'Derived module observation mismatch.'}}
    }
}
function Get-GAInventory {
    param([string]$Root)
    @(foreach($f in @(Get-ChildItem -LiteralPath $Root -Recurse -File|Sort-Object FullName -Culture en-US)){
        $p=[IO.Path]::GetRelativePath($Root,$f.FullName).Replace('\','/')
        if($p -cin @('run.json','audit.jsonl')){continue}
        [ordered]@{path=$p;bytes=$f.Length;sha256=Get-GASha $f.FullName}
    })
}
function New-GAStage {
    param([string]$Name,[string]$Kind,[string]$ScriptName,[string]$RelativeOutput,[string]$Status)
    [pscustomobject][ordered]@{name=$Name;kind=$Kind;script=$ScriptName;output=$RelativeOutput;status=$Status;startedUtc=$null;finishedUtc=$null;reason=if($Status -ceq 'Skipped'){'NotSelected'}else{$null}}
}
function Start-GAStage {
    param($Stage)
    $Stage.status='Running';$Stage.startedUtc=[DateTime]::UtcNow.ToString('o')
}
function Complete-GAStage {
    param($Stage)
    $Stage.status='Succeeded';$Stage.finishedUtc=[DateTime]::UtcNow.ToString('o')
}
function Invoke-ADIGTAuditRun {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$OutputDirectory,[string[]]$Module,[Parameter(Mandatory)][string]$AuditDate,[string[]]$BaselineEvidencePath,[string]$BaselineDate)
    $date=Convert-GADate $AuditDate
    $hasBaseline=$PSBoundParameters.ContainsKey('BaselineEvidencePath')
    if($hasBaseline -ne $PSBoundParameters.ContainsKey('BaselineDate')){throw 'Baseline evidence and date must be provided together.'}
    if($hasBaseline -and (Convert-GADate $BaselineDate) -ge $date){throw 'Baseline date must precede audit date.'}
    if(-not $PSBoundParameters.ContainsKey('Module')){$Module=@($script:catalog.Keys)}
    if($Module.Count -lt 1 -or $Module.Count -gt 21){throw 'Select one to 21 modules.'}
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($m in $Module){if($script:catalog.Keys -cnotcontains $m -or -not $seen.Add($m)){throw 'Unknown or duplicate module.'}}
    $selected=@($script:catalog.Keys|Where-Object {$seen.Contains($_)})
    if([string]::IsNullOrWhiteSpace($OutputDirectory) -or $OutputDirectory.StartsWith('\\') -or $OutputDirectory.StartsWith('//')){throw 'New local output directory required.'}
    $full=[IO.Path]::GetFullPath($OutputDirectory)
    $parent=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    if([IO.File]::Exists($full) -or [IO.Directory]::Exists($full) -or -not $parent.Exists){throw 'New output directory with existing local parent required.'}
    for($d=$parent;$null -ne $d;$d=$d.Parent){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Output reparse point rejected.'}}
    $riskPolicy=Join-Path $script:root 'config/risk-score.json';$mapping=Join-Path $script:root 'config/compliance-mapping.json'
    $inputs=[ordered]@{};$sourceArgs=@{}
    foreach($rel in @('config/risk-score.json','config/compliance-mapping.json')){$inputs[$rel]=Get-GASha (Join-Path $script:root $rel)}
    $policy=Read-RiskPolicy $riskPolicy
    if(-not [Collections.Generic.HashSet[string]]::new([string[]]@($policy.expectedModules.Keys),[StringComparer]::Ordinal).SetEquals([string[]]@($script:catalog.Keys))){throw 'Catalogue and policy mismatch.'}
    foreach($m in $selected){
        $c=$script:catalog[$m];$policyRel="config/$($c[1]).lab.json";$fixtureRel="fixtures/$($c[2])"
        foreach($rel in @($c[0],$policyRel,$fixtureRel)){$inputs[$rel]=Get-GASha (Join-Path $script:root $rel)}
        if((Read-GAJson (Join-Path $script:root $policyRel)).mode -cne 'Fixture'){throw 'Fixture policy required.'}
        $p=@{PolicyPath=(Join-Path $script:root $policyRel);FixturePath=(Join-Path $script:root $fixtureRel)}
        if($m -ceq 'access-review'){
            $rel='fixtures/access-review.decisions.json';$inputs[$rel]=Get-GASha (Join-Path $script:root $rel);$p.DecisionPath=Join-Path $script:root $rel
        }
        if($m -ceq 'share-permissions'){
            foreach($rel in @('config/ntfs.lab.json','fixtures/ntfs.snapshot.json')){$inputs[$rel]=Get-GASha (Join-Path $script:root $rel)}
            if((Read-GAJson (Join-Path $script:root 'config/ntfs.lab.json')).mode -cne 'Fixture'){throw 'Fixture NTFS policy required.'}
            $p.NTFSPolicyPath=Join-Path $script:root 'config/ntfs.lab.json';$p.NTFSFixturePath=Join-Path $script:root 'fixtures/ntfs.snapshot.json'
        }
        $sourceArgs[$m]=$p
    }
    foreach($d in $script:derived.Keys){if($d -cne 'comparison' -or $hasBaseline){$rel=$script:derived[$d][0];$inputs[$rel]=Get-GASha (Join-Path $script:root $rel)}}
    # Validate baseline before creating output. No implicit baseline or reuse of checked-in outputs.
    $baseline=$null
    if($hasBaseline){$baseline=Get-GAAssessment $riskPolicy $BaselineEvidencePath}
    $stages=@(foreach($m in $script:catalog.Keys){New-GAStage $m 'Source' $script:catalog[$m][0] "sources/$m" $(if($seen.Contains($m)){'Pending'}else{'Skipped'})}
        foreach($d in $script:derived.Keys){New-GAStage $d 'Derived' $script:derived[$d][0] "derived/$d" $(if($d -ceq 'comparison' -and -not $hasBaseline){'Skipped'}else{'Pending'})})
    if(-not $hasBaseline){($stages|Where-Object name -ceq 'comparison').reason='NoBaseline'}
    $null=New-Item -ItemType Directory -Path $full -ErrorAction Stop
    $null=New-Item -ItemType Directory -Path (Join-Path $full 'sources'),(Join-Path $full 'derived')
    $run=[ordered]@{schemaVersion=1;method='GovernanceAuditRun-v1';mode='Fixture';domain='corp.example.com';status='Running';auditDate=$AuditDate;dateBasis='CallerDeclaredNotCaptureVerified';baselineDate=if($hasBaseline){$BaselineDate}else{$null};
        startedUtc=[DateTime]::UtcNow.ToString('o');finishedUtc=$null;selectedModules=$selected;stages=$stages;summary=$null;inputs=$inputs;files=@();execution='NotPerformed';complianceConclusion='NotAssessed';authenticity='NotEstablished';error=$null}
    $active=$null
    try{
        $evidence=[Collections.Generic.List[string]]::new()
        foreach($m in $selected){
            $active=$stages|Where-Object name -ceq $m;Start-GAStage $active
            $p=$sourceArgs[$m];$p.OutputDirectory=Join-Path $full $active.output
            Invoke-GAScript $active.script $p
            $ep=Join-Path $p.OutputDirectory 'evidence.json'
            # The accepted reader checks schema, status counts, completion marker and module identity.
            $single=Get-GAAssessment $riskPolicy @($ep)
            $actual=@($single.modules|Where-Object availability -ceq 'Present')
            if($actual.Count -ne 1 -or $actual[0].module -cne $m){throw 'Unexpected source module identity.'}
            $evidence.Add($ep);Complete-GAStage $active
        }
        $active=$null
        $assessment=Get-GAAssessment $riskPolicy $evidence.ToArray()
        $s=$assessment.summary
        $proposals=$s.fail+$s.unknown+$s.missingModules.Count
        $run.summary=[ordered]@{expectedModules=$s.expectedModules;presentModules=$s.presentModules;missingModules=$s.missingModules;scope=$s.scope;
            total=$s.total;pass=$s.pass;fail=$s.fail;unknown=$s.unknown;notApplicable=$s.notApplicable;proposals=$proposals;sourceCoverage=$s.sourceCoverage;comparison=if($hasBaseline){'Requested'}else{'SkippedNoBaseline'}}
        foreach($d in $script:derived.Keys){
            $active=$stages|Where-Object name -ceq $d
            if($active.status -ceq 'Skipped'){continue}
            Start-GAStage $active
            $dir=Join-Path $full $active.output
            $p=@{OutputDirectory=$dir;EvidencePath=$evidence.ToArray()}
            switch -CaseSensitive ($d){
                'risk' {$p.PolicyPath=$riskPolicy}
                'mapping' {$p.RiskPolicyPath=$riskPolicy;$p.MappingPath=$mapping}
                {$_ -cin @('remediation','executive','dashboard')} {$p.RiskPolicyPath=$riskPolicy;$p.MappingPath=$mapping;$p.PlanDate=$AuditDate}
                'comparison' {$p=@{OutputDirectory=$dir;RiskPolicyPath=$riskPolicy;BaselineEvidencePath=$BaselineEvidencePath;CurrentEvidencePath=$evidence.ToArray();BaselineDate=$BaselineDate;CurrentDate=$AuditDate}}
                'archive' {$p.RiskPolicyPath=$riskPolicy}
            }
            Invoke-GAScript $active.script $p
            $j=Read-GAJson (Join-Path $dir $script:derived[$d][1])
            if($j.mode -cne 'Fixture'){throw 'Non-fixture derived output.'}
            if($d -cin @('risk','executive','dashboard')){Assert-GAModuleEvidence $j.modules $assessment}
            if($d -cin @('mapping','remediation')){Assert-GAModuleEvidence $j.moduleEvidence $assessment}
            if($d -cin @('mapping','remediation','executive','dashboard')){
                if($j.mappingSha256 -cne $inputs['config/compliance-mapping.json']){throw 'Mapping policy hash mismatch.'}
            }
            if($d -cin @('remediation','executive','dashboard')){
                if($j.planDate -cne $AuditDate -or $j.summary.execution -cne 'NotPerformed'){throw 'Plan date or execution mismatch.'}
            }
            switch -CaseSensitive ($d){
                'risk' {
                    foreach($k in @('total','pass','fail','unknown','notApplicable','presentModules')){if($j.summary[$k] -ne $s[$k]){throw 'Risk total mismatch.'}}
                    Test-GAMarker (Join-Path $dir 'audit.jsonl') $script:derived[$d][2] $s.total
                }
                'mapping' {
                    if($j.summary.uniqueFindings -ne $s.total -or $j.summary.associations -ne 3*$s.total){throw 'Mapping total mismatch.'}
                    Test-GAMarker (Join-Path $dir 'audit.jsonl') $script:derived[$d][2] $s.total
                }
                'remediation' {
                    if($j.summary.totalObservations -ne $s.total -or $j.summary.proposals -ne $proposals){throw 'Remediation total mismatch.'}
                    Test-GAMarker (Join-Path $dir 'audit.jsonl') $script:derived[$d][2] $proposals
                }
                {$_ -cin @('executive','dashboard')} {
                    foreach($k in @('total','pass','fail','unknown','notApplicable','presentModules')){if($j.summary[$k] -ne $s[$k]){throw 'Report total mismatch.'}}
                    if($j.summary.proposals -ne $proposals -or $j.summary.execution -cne 'NotPerformed'){throw 'Report proposal or execution mismatch.'}
                    Test-GAMarker (Join-Path $dir 'audit.jsonl') $script:derived[$d][2] $s.total
                }
                'comparison' {
                    if($j.summary.currentObserved -ne $s.total -or $j.summary.baselineObserved -ne $baseline.summary.total){throw 'Comparison total mismatch.'}
                    foreach($m in $j.modules){
                        $b=$baseline.modules|Where-Object module -ceq $m.module
                        $a=$assessment.modules|Where-Object module -ceq $m.module
                        if($m.baselineSourceSha256 -cne $b.sourceSha256 -or $m.currentSourceSha256 -cne $a.sourceSha256 -or $m.baselineCompletionSha256 -cne $b.completionSha256 -or $m.currentCompletionSha256 -cne $a.completionSha256){throw 'Comparison source hash mismatch.'}
                    }
                    Test-GAMarker (Join-Path $dir 'audit.jsonl') $script:derived[$d][2] $j.summary.rows
                    $run.summary.comparison='Completed'
                }
                'archive' {
                    if($j.event -cne $script:derived[$d][2] -or $j.status -cne 'success' -or $j.observations -ne $s.total -or $j.presentModules -ne $s.presentModules -or $j.payloadFiles -ne 2*$s.presentModules+1){throw 'Archive receipt mismatch.'}
                    $v=& (Join-Path $script:root 'Export-ADAuditEvidence.ps1') -VerifyArchive (Join-Path $dir 'evidence.zip') -ExpectedArchiveSha256 $j.archiveSha256
                    if($v.status -cne 'Verified' -or $v.manifestSha256 -cne $j.manifestSha256){throw 'Archive verification mismatch.'}
                    $z=[IO.Compression.ZipFile]::OpenRead((Join-Path $dir 'evidence.zip'))
                    try{
                        $r=[IO.StreamReader]::new($z.GetEntry('manifest.json').Open())
                        try{$manifest=$r.ReadToEnd()|ConvertFrom-Json -AsHashtable -DateKind String}finally{$r.Dispose()}
                    }finally{$z.Dispose()}
                    if($manifest.policySha256 -cne $inputs['config/risk-score.json']){throw 'Archive policy hash mismatch.'}
                    foreach($m in $manifest.modules){
                        $a=$assessment.modules|Where-Object module -ceq $m.module
                        if($m.sourceSha256 -cne $a.sourceSha256 -or $m.completionSha256 -cne $a.completionSha256){throw 'Archive source hash mismatch.'}
                    }
                }
            }
            Complete-GAStage $active
        }
        $active=$null
        foreach($rel in $inputs.Keys){if((Get-GASha (Join-Path $script:root $rel)) -cne $inputs[$rel]){throw 'Input changed during run.'}}
        foreach($m in $assessment.modules|Where-Object availability -ceq 'Present'){
            if((Get-GASha (Join-Path $full "sources/$($m.module)/evidence.json")) -cne $m.sourceSha256 -or (Get-GASha (Join-Path $full "sources/$($m.module)/audit.jsonl")) -cne $m.completionSha256){throw 'Generated evidence changed during run.'}
        }
        $run.files=Get-GAInventory $full
        $run.finishedUtc=[DateTime]::UtcNow.ToString('o');$run.status='Succeeded'
        Write-GAJson (Join-Path $full 'run.json') $run
        Write-GAJson (Join-Path $full 'audit.jsonl') ([ordered]@{
            event='governance_audit_run_complete';
            utc=$run.finishedUtc;
            mode='Fixture';
            status='success';
            runSha256=Get-GASha (Join-Path $full 'run.json');
            count=$s.total;
            succeededStages=@($stages|Where-Object status -ceq 'Succeeded').Count;
            execution='NotPerformed'
        })
        [pscustomobject]$run.summary
    }catch{
        if($null -ne $active -and $active.status -ceq 'Running'){$active.status='Failed';$active.finishedUtc=[DateTime]::UtcNow.ToString('o');$active.reason='StageError'}
        foreach($st in $stages|Where-Object status -ceq 'Pending'){$st.status='Blocked';$st.reason='UpstreamFailure'}
        $run.status='Failed';$run.finishedUtc=[DateTime]::UtcNow.ToString('o');$run.error=if($null -ne $active){$active.name}else{'RunValidation'}
        # No successful completion marker. If a run manifest was already written, leave it without a success marker.
        if(-not (Test-Path -LiteralPath (Join-Path $full 'run.json'))){Write-GAJson (Join-Path $full 'run.json') $run}
        throw
    }
}
Export-ModuleMember -Function Invoke-ADIGTAuditRun
