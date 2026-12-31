#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/gpo-audit.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/gpo-audit.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.GPOAudit.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-GPAuditPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$x=if($p.mode -eq 'Fixture'){Read-GPAuditFixture $FixturePath $p}else{Get-GPAuditLabSnapshot $p $Server -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-GPAuditFinding $p $x)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind GPOAudit
