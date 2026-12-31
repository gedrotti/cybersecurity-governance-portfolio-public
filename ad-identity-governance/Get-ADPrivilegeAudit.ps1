#Requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Fixture')]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/privilege.lab.json'),
    [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/privilege.accounts.json'),
    [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
    [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
    [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Privilege.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$policy=Read-PrivilegePolicy -Path $PolicyPath
if($policy.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$accounts=if($PSCmdlet.ParameterSetName -eq 'Fixture'){@(Read-PrivilegeFixture -Path $FixturePath)}else{@(Get-PrivilegeLabSnapshot -Policy $policy -Server $Server -SearchBase $SearchBase -AuthorizeLabRead:$AuthorizeLabRead)}
$findings=@(Invoke-PrivilegeAssessment -Policy $policy -Accounts @($accounts | Where-Object {$null -ne $_}))
Export-ADIGTEvidence -Findings $findings -OutputDirectory $OutputDirectory -Config $policy -ReportKind PrivilegedAccess
