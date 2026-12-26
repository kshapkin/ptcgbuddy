param([string] $IsccPath)

$ErrorActionPreference = 'Stop'

if (-not $IsccPath) {
    $IsccPath = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
    if (-not $IsccPath) {
        $IsccPath = @(
            "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
            "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
        ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    }
}
if (-not $IsccPath -or -not (Test-Path -LiteralPath $IsccPath -PathType Leaf)) {
    throw 'Install Inno Setup 6.5.4 or newer, or supply -IsccPath with the path to ISCC.exe.'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$pluginSource = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'src\PtcgBuddy\Plugin.cs')
if ($pluginSource -notmatch '\[BepInPlugin\("com\.ptcgbuddy\.plugin",\s*"PtcgBuddy",\s*"(?<version>\d+\.\d+\.\d+)"\)\]') {
    throw 'Could not read the PtcgBuddy plugin version from its BepInPlugin attribute.'
}
$version = $Matches['version']

dotnet build (Join-Path $repoRoot 'PtcgBuddy.sln') -c Release
if ($LASTEXITCODE -ne 0) { throw "Release build failed (exit $LASTEXITCODE)." }

& $IsccPath "/DPluginVersion=$version" (Join-Path $PSScriptRoot 'PtcgBuddy.iss')
if ($LASTEXITCODE -ne 0) { throw "Installer build failed (exit $LASTEXITCODE)." }
