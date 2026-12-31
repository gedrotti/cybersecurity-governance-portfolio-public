#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/lifecycle.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/lifecycle.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Lifecycle.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-LCPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($PSCmdlet.ParameterSetName -eq 'Fixture'){Read-LCFixture $FixturePath}else{Get-LCLabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-LCAuditFinding $p $x)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind IdentityLifecycle
