#Requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
      [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/disabled-access.lab.json'),
      [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/disabled-access.snapshot.json'),
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase,
      [ValidateRange(2,64)][int]$MaxDepth=16,[ValidateRange(10,200000)][int]$MaxSteps=20000)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.DisabledAccess.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-DAPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($PSCmdlet.ParameterSetName -eq 'Fixture'){Read-DAFixture $FixturePath}else{Get-DALabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-DAAuditFinding $p $x -MaxDepth $MaxDepth -MaxSteps $MaxSteps)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind DisabledAccountAccess
