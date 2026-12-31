#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/dc-health.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/dc-health.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.DCHealth.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-DHPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($p.mode -eq 'Fixture'){Read-DHFixture $FixturePath $p}else{Get-DHLabSnapshot $p $Server -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-DHFinding $p $x)
$summary=Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind DCHealth
Export-DHDashboard $f $p $x $OutputDirectory
$summary
