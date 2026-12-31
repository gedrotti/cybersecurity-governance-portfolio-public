#Requires -Version 7.4
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
      [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/inactive.lab.json'),
      [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/inactive.accounts.json'),
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
      [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Inactive.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-IAPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($PSCmdlet.ParameterSetName -eq 'Fixture'){Read-IAFixture $FixturePath}else{Get-IALabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-IAAuditFinding $p $x)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind InactiveAccounts
