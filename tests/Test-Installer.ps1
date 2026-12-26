param([string] $Installer = (Join-Path $PSScriptRoot '..\artifacts\installer\PtcgBuddy-Setup.exe'))

$ErrorActionPreference = 'Stop'
$Installer = (Resolve-Path -LiteralPath $Installer).Path
$uninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\com.ptcgbuddy.plugin_is1'
if (Test-Path -LiteralPath "HKCU:\$uninstallKey") {
    throw 'Run the smoke test under a Windows user without a registered PtcgBuddy installation.'
}

$testRoot = Join-Path $env:TEMP ('ptcgbuddy-setup-' + [guid]::NewGuid())
$gameRoot = Join-Path $testRoot 'Pokémon Game Folder'
$pluginDir = Join-Path $gameRoot 'BepInEx\plugins\PtcgBuddy'
$plugin = Join-Path $pluginDir 'PtcgBuddy.dll'
$config = Join-Path $gameRoot 'doorstop_config.ini'
$loader = Join-Path $gameRoot 'BepInEx\core\BepInEx.dll'

function Invoke-Setup([string] $Case) {
    $log = Join-Path $testRoot "$Case.log"
    $arguments = "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=`"$gameRoot`" /LOG=`"$log`""
    $process = Start-Process -FilePath $Installer -ArgumentList $arguments -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        Get-Content -LiteralPath $log -Tail 25 | Write-Host
    }
    $process.ExitCode
}

function Uninstall-Plugin {
    $uninstaller = Get-ChildItem -LiteralPath $pluginDir -Filter 'unins*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($uninstaller) {
        $process = Start-Process -FilePath $uninstaller.FullName -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Uninstall exited with code $($process.ExitCode)." }
    }
}

try {
    foreach ($marker in @(
        'Pokemon TCG Live.exe',
        'UnityPlayer.dll',
        'MonoBleedingEdge\EmbedRuntime\mono-2.0-bdwgc.dll',
        'Pokemon TCG Live_Data\Managed\TPCI.RainierClient.dll'
    )) {
        $markerPath = Join-Path $gameRoot $marker
        New-Item -ItemType Directory -Path (Split-Path -Parent $markerPath) -Force | Out-Null
        New-Item -ItemType File -Path $markerPath | Out-Null
    }

    'Existing bootstrap' | Set-Content -LiteralPath "$gameRoot\winhttp.dll"
    if ((Invoke-Setup 'partial') -eq 0 -or
        (Get-Content -LiteralPath "$gameRoot\winhttp.dll" -Raw).Trim() -ne 'Existing bootstrap' -or
        (Test-Path -LiteralPath $plugin)) {
        throw 'Setup must reject an incomplete loader without overwriting it or installing the plugin.'
    }
    Remove-Item -LiteralPath "$gameRoot\winhttp.dll"

    if ((Invoke-Setup 'fresh') -ne 0) { throw 'Fresh installation failed.' }
    foreach ($file in @($plugin, $config, $loader, "$gameRoot\winhttp.dll", "$gameRoot\BepInEx\core\0Harmony.dll")) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Setup did not install $file." }
    }

    $pluginHash = (Get-FileHash -LiteralPath $plugin).Hash
    $loaderHash = (Get-FileHash -LiteralPath $loader).Hash
    '; User setting' | Add-Content -LiteralPath $config
    $configHash = (Get-FileHash -LiteralPath $config).Hash
    'Old plugin' | Set-Content -LiteralPath $plugin
    if ((Invoke-Setup 'reuse') -ne 0 -or (Get-FileHash -LiteralPath $plugin).Hash -ne $pluginHash -or
        (Get-FileHash -LiteralPath $loader).Hash -ne $loaderHash -or (Get-FileHash -LiteralPath $config).Hash -ne $configHash -or
        (Select-String -LiteralPath (Join-Path $testRoot 'reuse.log') -SimpleMatch 'releases/download/')) {
        throw 'Reinstall must update the plugin without re-downloading or replacing the loader.'
    }

    Uninstall-Plugin
    if ((Test-Path -LiteralPath $plugin) -or (Test-Path -LiteralPath "HKCU:\$uninstallKey") -or
        (Get-FileHash -LiteralPath $loader).Hash -ne $loaderHash -or (Get-FileHash -LiteralPath $config).Hash -ne $configHash) {
        throw 'Uninstall must remove PtcgBuddy and leave the shared loader in place.'
    }
    Write-Host 'Installer smoke test passed.'
} finally {
    Uninstall-Plugin
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
}
