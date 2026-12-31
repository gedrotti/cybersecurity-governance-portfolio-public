#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Export')]
param(
    [Parameter(Mandatory,ParameterSetName='Export')][string]$OutputDirectory,
    [Parameter(ParameterSetName='Export')][string[]]$EvidencePath,
    [Parameter(ParameterSetName='Export')][string]$RiskPolicyPath=(Join-Path $PSScriptRoot 'config/risk-score.json'),
    [Parameter(Mandatory,ParameterSetName='Verify')][string]$VerifyArchive,
    [Parameter(ParameterSetName='Verify')][ValidatePattern('^[a-fA-F0-9]{64}$')][string]$ExpectedArchiveSha256
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.EvidenceExport.psm1') -Force
if($PSCmdlet.ParameterSetName -eq 'Verify'){
    $p=@{ArchivePath=$VerifyArchive}
    if($PSBoundParameters.ContainsKey('ExpectedArchiveSha256')){$p.ExpectedArchiveSha256=$ExpectedArchiveSha256}
    Test-ADAuditEvidenceArchive @p
}else{
    $p=@{OutputDirectory=$OutputDirectory;RiskPolicyPath=$RiskPolicyPath}
    if($PSBoundParameters.ContainsKey('EvidencePath')){$p.EvidencePath=$EvidencePath}
    Export-ADAuditEvidenceArchive @p
}
