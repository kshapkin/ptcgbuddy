param([Parameter(Mandatory)][string]$GameRoot)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath "$GameRoot\Pokemon TCG Live.exe" -PathType Leaf)) {
    throw "Pokemon TCG Live.exe not found in $GameRoot"
}
$loader = Join-Path $GameRoot 'BepInEx\core\BepInEx.dll'
if (-not (Test-Path -LiteralPath $loader -PathType Leaf) -or
    [Reflection.AssemblyName]::GetAssemblyName($loader).Version.Major -ne 5) {
    throw "BepInEx 5 is required. Check $loader before deploying."
}
$gameExe = (Get-Item -LiteralPath "$GameRoot\Pokemon TCG Live.exe").FullName
if (Get-Process -Name 'Pokemon TCG Live' -ErrorAction SilentlyContinue | Where-Object { -not $_.Path -or $_.Path -eq $gameExe }) {
    throw 'Close Pokemon TCG Live before deploying.'
}

$project = Join-Path $PSScriptRoot '..\src\PtcgBuddy'
dotnet build "$project\PtcgBuddy.csproj" -c Release
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$output = Join-Path $project 'bin\Release\net472'
$destination = Join-Path $GameRoot 'BepInEx\plugins\PtcgBuddy'
New-Item -ItemType Directory -Path $destination -Force | Out-Null
Copy-Item -LiteralPath "$output\PtcgBuddy.dll" -Destination $destination -Force
Write-Host "Deployed PtcgBuddy assemblies to $destination"
