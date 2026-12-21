# Codex project validation. -Quick checks real MCP discovery without checking out MATLAB.
param(
    [string]$ProjectRoot = '',
    [switch]$Quick
)

$ErrorActionPreference = 'Continue'
if ($ProjectRoot -eq '') { $ProjectRoot = Split-Path -Parent $PSScriptRoot }
$root = (Resolve-Path $ProjectRoot).Path
$fail = 0
$checks = New-Object System.Collections.Generic.List[object]

function Add-Result([string]$name, [bool]$ok, [string]$detail) {
    $script:checks.Add([pscustomobject]@{ Name = $name; Ok = $ok; Detail = $detail })
    if ($ok) { Write-Output ("[PASS] {0}: {1}" -f $name, $detail) }
    else { Write-Output ("[FAIL] {0}: {1}" -f $name, $detail); $script:fail++ }
}

Write-Output '== BioModel-MATLAB check_agent =='
Write-Output "root: $root"

# --- 1. version -------------------------------------------------------------
$version = ''
try { $version = (Get-Content (Join-Path $root 'VERSION') -Raw).Trim() } catch {}
Add-Result 'VERSION file' ($version -match '^\d+\.\d+\.\d+') "VERSION=$version"

$pkgVersion = ''
try {
    $pkg = Get-Content (Join-Path $root 'bridge\package.json') -Raw | ConvertFrom-Json
    $pkgVersion = $pkg.version
} catch {}
Add-Result 'bundle version == agent version' ($pkgVersion -eq $version) "package.json=$pkgVersion VERSION=$version"

# --- 2. integrity manifest --------------------------------------------------
$manifest = Join-Path $root 'MANIFEST.sha256'
if (-not (Test-Path $manifest)) {
    Add-Result 'MANIFEST.sha256' $false 'missing (run scripts\make_manifest.ps1 to seal a release)'
} else {
    $bad = 0
    $missing = 0
    $count = 0
    foreach ($line in (Get-Content $manifest -Encoding UTF8)) {
        if ($line.Trim() -eq '') { continue }
        $parts = $line -split '  ', 2
        if ($parts.Count -ne 2) { continue }
        $expected = $parts[0]
        $rel = $parts[1]
        $abs = Join-Path $root ($rel.Replace('/', '\'))
        if (-not (Test-Path $abs)) { $missing++; continue }
        $actual = (Get-FileHash -Path $abs -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $expected) { $bad++; if ($bad -le 5) { Write-Output "       modified: $rel" } }
        $count++
    }
    Add-Result 'integrity manifest' (($count -gt 0) -and ($bad -eq 0) -and ($missing -eq 0)) "checked=$count modified=$bad missing=$missing"
}

# The Codex app-server check opens an ephemeral local session without a model turn.
Push-Location -LiteralPath $root
try {
    & node --test --test-isolation=none codex/bma.test.mjs codex/mcp.test.mjs codex/workspace.test.mjs codex/overlay-hook.test.mjs
    Add-Result 'MCP lifecycle and adapter' ($LASTEXITCODE -eq 0) 'node --test'
    $python = Join-Path $root '.venv\Scripts\python.exe'
    if (Test-Path -LiteralPath $python -PathType Leaf) {
        & $python -I -B -X utf8 bridge/skills/bio-model-report/test_overlay_report.py
        Add-Result 'Original figure overlays' ($LASTEXITCODE -eq 0) 'offline renderer and sealed runs'
    } else {
        Write-Output '[SKIP] Optional figure overlays require .venv\Scripts\python.exe'
    }
    & node bridge/test/tool-params.test.mjs
    Add-Result 'RPC parameter conversion' ($LASTEXITCODE -eq 0) 'bridge/test/tool-params.test.mjs'
    & node codex/launch.mjs --check
    Add-Result 'Codex MCP client' ($LASTEXITCODE -eq 0) 'discovery and offline status'
    & node codex/launch.mjs --check-workspace
    Add-Result 'Codex independent workspaces' ($LASTEXITCODE -eq 0) 'two folders, no MCP overrides'
    & pwsh -NoProfile -File scripts/check_skills.ps1 -Strict
    Add-Result 'Workflow consistency' ($LASTEXITCODE -eq 0) 'strict checks'
    if ($Quick) {
        Write-Output '[SKIP] MATLAB license, model and simulation (-Quick)'
    } elseif ($fail -eq 0) {
        & node codex/check-matlab.mjs
        Add-Result 'MATLAB live' ($LASTEXITCODE -eq 0) 'health, model, simulation and CSV'
    }
} finally {
    Pop-Location
}
$passed = @($checks | Where-Object Ok).Count
Write-Output ("== {0}/{1} checks passed, {2} failed ==" -f $passed, $checks.Count, $fail)
if ($fail -gt 0) { exit 1 }
exit 0
