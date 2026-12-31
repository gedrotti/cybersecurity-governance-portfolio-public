#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/empty-groups.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/empty-groups.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeDomainPrimaryRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.EmptyGroups.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-EGPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($p.mode -eq 'Fixture'){Read-EGFixture $FixturePath $p}else{Get-EGLabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead -AuthorizeDomainPrimaryRead:$AuthorizeDomainPrimaryRead}
$f=@(Get-EGFinding $p $x)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind EmptyGroups
