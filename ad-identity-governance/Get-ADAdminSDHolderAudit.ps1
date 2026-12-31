#Requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
      [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/adminsdholder.lab.json'),
      [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/adminsdholder.snapshot.json'),
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase,
      [ValidateRange(100,200000)][int]$MaxSteps=20000)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.AdminSDHolder.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-SDPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($PSCmdlet.ParameterSetName -eq 'Fixture'){Read-SDFixture $FixturePath}else{Get-SDLabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-SDAuditFinding $p $x -MaxSteps $MaxSteps)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind AdminSDHolder
