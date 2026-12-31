#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [string]$PolicyPath=(Join-Path $PSScriptRoot 'config/risk-score.json'),
    [string[]]$EvidencePath,
    [string]$EvidenceRoot
)
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'src/ADIGT.RiskScore.psm1') -Force
$policy = Read-RiskPolicy $PolicyPath
if ($PSBoundParameters.ContainsKey('EvidenceRoot')) {
    if ($PSBoundParameters.ContainsKey('EvidencePath')) { throw 'Choose EvidenceRoot or EvidencePath, not both.' }
    if($EvidenceRoot.StartsWith('\\') -or $EvidenceRoot.StartsWith('//')){throw 'EvidenceRoot must be local.'}
    $root=Get-Item -LiteralPath $EvidenceRoot -ErrorAction Stop
    if($root -isnot [IO.DirectoryInfo]){throw 'EvidenceRoot must be a local directory.'}
    $EvidencePath=@(foreach($relative in $policy.expectedModules.Values){
        $path=Join-Path $root.FullName ($relative.Substring('evidence/'.Length))
        $marker=Join-Path (Split-Path -Parent $path) 'audit.jsonl'
        $hasFile=Test-Path -LiteralPath $path -PathType Leaf
        $hasMarker=Test-Path -LiteralPath $marker -PathType Leaf
        if($hasFile -ne $hasMarker){throw 'Incomplete evidence/marker pair.'}
        if($hasFile){$path}
    })
} elseif (-not $PSBoundParameters.ContainsKey('EvidencePath')) {
    # Default demonstration uses only checked-in synthetic evidence.
    $EvidencePath = @(Get-RiskDemoPath -Root $PSScriptRoot)
}
$result = Get-RiskAssessment -Policy $policy -EvidencePath $EvidencePath
Export-RiskAssessment -Assessment $result -OutputDirectory $OutputDirectory
$result.summary
