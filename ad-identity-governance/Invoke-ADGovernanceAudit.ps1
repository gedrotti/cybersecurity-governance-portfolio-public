#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string[]]$Module,
    [string]$AuditDate=([DateTime]::UtcNow.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)),
    [string[]]$BaselineEvidencePath,
    [string]$BaselineDate
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Orchestrator.psm1') -Force
$p=@{OutputDirectory=$OutputDirectory;AuditDate=$AuditDate}
foreach($k in @('Module','BaselineEvidencePath','BaselineDate')){if($PSBoundParameters.ContainsKey($k)){$p[$k]=$PSBoundParameters[$k]}}
Invoke-ADIGTAuditRun @p
