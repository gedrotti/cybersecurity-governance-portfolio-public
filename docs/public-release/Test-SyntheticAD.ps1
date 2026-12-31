# Run only in an isolated, non-domain-joined, network-disabled Linux test environment.
$ErrorActionPreference = 'Stop'
if (-not $IsLinux) { throw 'This runner requires isolated Linux; never run against a live directory.' }
# The caller must isolate the network. Fail closed when a usable network is present.
$interfaces = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()
if (@($interfaces | Where-Object { $_.NetworkInterfaceType -ne [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback }).Count -ne 0) {
    throw 'Network isolation is required.'
}
Import-Module Pester -RequiredVersion 5.7.1 -ErrorAction Stop
$toolkit = Join-Path $PSScriptRoot '../../ad-identity-governance'
$sourceFiles = @(Get-ChildItem -LiteralPath $toolkit -Recurse -File | Where-Object { $_.Extension -in '.ps1','.psm1' })
foreach ($file in $sourceFiles) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw "Parser errors in $($file.Name): $errors" }
}
Write-Host "Parser pass: $($sourceFiles.Count) PowerShell source files."
$r = Invoke-Pester -Path (Join-Path $toolkit 'tests') -PassThru -Output Normal
$r | Select-Object TotalCount,PassedCount,FailedCount,SkippedCount,NotRunCount,InconclusiveCount | Format-List
if ($r.TotalCount -ne 1988 -or $r.PassedCount -ne $r.TotalCount -or $r.FailedCount -ne 0 -or $r.SkippedCount -ne 0 -or $r.NotRunCount -ne 0 -or $r.InconclusiveCount -ne 0) {
    throw 'Native regression gate failed or test inventory differs from the historical suite.'
}
