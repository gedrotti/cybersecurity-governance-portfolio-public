#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/access-review.lab.json'),
 [string]$DecisionPath=(Join-Path $PSScriptRoot 'fixtures/access-review.decisions.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/access-review.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$Server,
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][string]$SearchBase)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.AccessReview.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-ARPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if($p.mode -eq 'AuthorizedLab' -and -not $PSBoundParameters.ContainsKey('DecisionPath')){throw 'Explicit private decision file required for lab.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$d=Read-ARDecisions $DecisionPath $p
$x=if($PSCmdlet.ParameterSetName -eq 'Fixture'){Read-ARFixture $FixturePath}else{Get-ARLabSnapshot $p $Server $SearchBase -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-ARFinding $p $x $d)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind AccessReview
