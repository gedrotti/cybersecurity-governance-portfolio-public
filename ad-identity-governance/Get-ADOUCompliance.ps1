#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/ou-compliance.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/ou-compliance.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.OUCompliance.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-OUCPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($p.mode -eq 'Fixture'){Read-OUCFixture $FixturePath $p}else{Get-OUCLabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-OUCFinding $p $x)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind OUCompliance
