#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string[]]$BaselineEvidencePath,
    [Parameter(Mandatory)][string[]]$CurrentEvidencePath,
    [Parameter(Mandatory)][string]$BaselineDate,
    [Parameter(Mandatory)][string]$CurrentDate,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$RiskPolicyPath=(Join-Path $PSScriptRoot 'config/risk-score.json')
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.SnapshotComparison.psm1') -Force
$r=Get-ADAuditSnapshotComparison -BaselineEvidencePath $BaselineEvidencePath -CurrentEvidencePath $CurrentEvidencePath -BaselineDate $BaselineDate -CurrentDate $CurrentDate -RiskPolicyPath $RiskPolicyPath
Export-ADAuditSnapshotComparison -Comparison $r -OutputDirectory $OutputDirectory
$r.summary
