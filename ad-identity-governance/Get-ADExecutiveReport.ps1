#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$PlanDate=([DateTime]::UtcNow.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)),
    [string]$MappingPath=(Join-Path $PSScriptRoot 'config/compliance-mapping.json'),
    [string]$RiskPolicyPath=(Join-Path $PSScriptRoot 'config/risk-score.json'),
    [string[]]$EvidencePath
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.ExecutiveReport.psm1') -Force
$params=@{PlanDate=$PlanDate;MappingPath=$MappingPath;RiskPolicyPath=$RiskPolicyPath}
if($PSBoundParameters.ContainsKey('EvidencePath')){$params.EvidencePath=$EvidencePath}
$report=Get-ADExecutiveSummary @params
Export-ADExecutiveSummary -Report $report -OutputDirectory $OutputDirectory
$report.summary
