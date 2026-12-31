# Verify a formatting-only change against an explicitly selected public baseline.
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{40}$')][string]$Baseline)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$source = Join-Path $root 'ad-identity-governance/src'
$modules = @(Get-ChildItem -LiteralPath $source -Filter '*.psm1' -File)
$beforeLong = 0
$afterLong = 0
$failures = [System.Collections.Generic.List[string]]::new()

foreach ($module in $modules) {
    $path = "ad-identity-governance/src/$($module.Name)"
    $original = (& git -C $root show "${Baseline}:$path") -join "`n"
    if ($LASTEXITCODE -ne 0) { throw "Unable to read baseline: $path" }
    $previousTokens = $null
    $previousErrors = $null
    $currentTokens = $null
    $currentErrors = $null
    $previousAst = [System.Management.Automation.Language.Parser]::ParseInput(
        $original, [ref]$previousTokens, [ref]$previousErrors
    )
    $currentAst = [System.Management.Automation.Language.Parser]::ParseFile(
        $module.FullName, [ref]$currentTokens, [ref]$currentErrors
    )
    $beforeLong += @($original -split "`n" | Where-Object Length -gt 300).Count
    $afterLong += @(Get-Content -LiteralPath $module.FullName | Where-Object Length -gt 300).Count
    if ($previousErrors.Count -or $currentErrors.Count) {
        $failures.Add("$path parser errors: $currentErrors")
        continue
    }

    # All significant tokens, including comments, literals and delimiters, must match.
    $before = @($previousTokens | Where-Object Kind -notin 'NewLine','EndOfInput')
    $after = @($currentTokens | Where-Object Kind -notin 'NewLine','EndOfInput')
    if ($before.Count -ne $after.Count) {
        $failures.Add("$path token count differs: $($before.Count) / $($after.Count)")
        continue
    }
    for ($i = 0; $i -lt $before.Count; $i++) {
        if ($before[$i].Kind -ne $after[$i].Kind -or
            $before[$i].Text -cne $after[$i].Text) {
            $failures.Add("$path token $i differs: $($before[$i].Kind) / $($after[$i].Kind)")
            break
        }
    }

    # Reject any change to the parser's syntax tree structure.
    $beforeNodes = @($previousAst.FindAll({param($node) $true}, $true))
    $afterNodes = @($currentAst.FindAll({param($node) $true}, $true))
    if ($beforeNodes.Count -ne $afterNodes.Count) {
        $failures.Add("$path AST node count differs")
        continue
    }
    for ($i = 0; $i -lt $beforeNodes.Count; $i++) {
        if ($beforeNodes[$i].GetType() -ne $afterNodes[$i].GetType()) {
            $failures.Add("$path AST node $i differs")
            break
        }
    }
}

if ($failures.Count) { throw ($failures -join "`n") }
if ($modules.Count -ne 30 -or $afterLong -ge $beforeLong) {
    throw 'Module inventory or readability gate failed.'
}
Write-Host "Formatting pass: $($modules.Count) modules, identical significant tokens and AST node types."
Write-Host "Lines longer than 300 characters: $beforeLong -> $afterLong."
