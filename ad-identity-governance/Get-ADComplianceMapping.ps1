#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$MappingPath=(Join-Path $PSScriptRoot 'config/compliance-mapping.json'),
    [string]$RiskPolicyPath=(Join-Path $PSScriptRoot 'config/risk-score.json'),
    [string[]]$EvidencePath
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.ComplianceMapping.psm1') -Force
if(-not $PSBoundParameters.ContainsKey('EvidencePath')){
    $result=Get-ADComplianceAssessment -MappingPath $MappingPath -RiskPolicyPath $RiskPolicyPath
}else{
    $result=Get-ADComplianceAssessment -MappingPath $MappingPath -RiskPolicyPath $RiskPolicyPath -EvidencePath $EvidencePath
}
Export-ADComplianceAssessment -Assessment $result -OutputDirectory $OutputDirectory
$result.summary
