#Requires -Version 7.4
[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputDirectory,
      [string]$ConfigPath = (Join-Path $PSScriptRoot 'config/lab.json'),
      [string]$FixturePath = (Join-Path $PSScriptRoot 'fixtures/findings.json'))
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$config = Read-ADIGTConfig -Path $ConfigPath
$findings = @(Read-ADIGTFindings -Path $FixturePath)
Export-ADIGTEvidence -Findings $findings -OutputDirectory $OutputDirectory -Config $config
