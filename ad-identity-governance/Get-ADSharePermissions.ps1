#Requires -Version 7.5
[CmdletBinding(DefaultParameterSetName='Fixture')]
param([Parameter(Mandatory)][string]$OutputDirectory,
 [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/share-permissions.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$FixturePath=(Join-Path $PSScriptRoot 'fixtures/share-permissions.snapshot.json'),
 [Parameter(ParameterSetName='Fixture')][string]$NTFSPolicyPath=(Join-Path $PSScriptRoot 'config/ntfs.lab.json'),
 [Parameter(ParameterSetName='Fixture')][string]$NTFSFixturePath=(Join-Path $PSScriptRoot 'fixtures/ntfs.snapshot.json'),
 [Parameter(Mandatory,ParameterSetName='AuthorizedLab')][switch]$AuthorizeLabRead)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.SharePermissions.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.Foundation.psm1') -Force
$p=Read-SMBPolicy $PolicyPath
if($p.mode -cne $PSCmdlet.ParameterSetName){throw 'Policy and parameter mode must agree.'}
if(Test-Path -LiteralPath $OutputDirectory){throw 'Output directory must be new.'}
$n=$null
if($p.mode -eq 'Fixture'){
 Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.NTFS.psm1') -Force
 $np=Read-NTFPolicy $NTFSPolicyPath
 if($np.mode -ne 'Fixture'){throw 'Synthetic NTFS evidence required.'}
 $n=Read-NTFFixture $NTFSFixturePath $np
 $x=Read-SMBFixture $FixturePath $p
}else{$x=Get-SMBLabSnapshot $p -AuthorizeLabRead:$AuthorizeLabRead}
$f=@(Get-SMBFinding $p $x $n)
Export-ADIGTEvidence $f $OutputDirectory $p -ReportKind SharePermissions
