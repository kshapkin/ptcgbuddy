#define LoaderArchive "BepInEx_win_x64_5.4.23.6.zip"
#define LoaderUrl "https://github.com/BepInEx/BepInEx/releases/download/v5.4.23.6/" + LoaderArchive
#define LoaderHash "6c57a714a892efb4e9e1fef63d608a3391f30ec984031c465404e4ee381a0755"

[Setup]
AppId=com.ptcgbuddy.plugin
AppName=PtcgBuddy
AppVersion={#PluginVersion}
VersionInfoVersion={#PluginVersion}
DefaultDirName={%USERPROFILE}\The Pokémon Company International\Pokémon Trading Card Game Live
DirExistsWarning=no
AppendDefaultDirName=no
DisableDirPage=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchiveExtraction=full
CloseApplications=no
UninstallFilesDir={app}\BepInEx\plugins\PtcgBuddy
OutputDir=..\artifacts\installer
OutputBaseFilename=PtcgBuddy-Setup
WizardStyle=modern

[Files]
Source: "{tmp}\loader\BepInEx\core\*"; DestDir: "{app}\BepInEx\core"; Flags: external ignoreversion onlyifdoesntexist uninsneveruninstall; Check: NeedsLoader
Source: "{tmp}\loader\doorstop_config.ini"; DestDir: "{app}"; Flags: external onlyifdoesntexist uninsneveruninstall; Check: NeedsLoader
Source: "{tmp}\loader\.doorstop_version"; DestDir: "{app}"; Flags: external onlyifdoesntexist uninsneveruninstall; Check: NeedsLoader
Source: "{tmp}\loader\winhttp.dll"; DestDir: "{app}"; Flags: external ignoreversion onlyifdoesntexist uninsneveruninstall; Check: NeedsLoader
Source: "..\src\PtcgBuddy\bin\Release\net472\PtcgBuddy.dll"; DestDir: "{app}\BepInEx\plugins\PtcgBuddy"; Flags: ignoreversion

[Code]
var
  InstallLoader: Boolean;
  DownloadPage: TDownloadWizardPage;

function NeedsLoader: Boolean;
begin
  Result := InstallLoader;
end;

function HasMonoGame(const Root: String): Boolean;
begin
  Result := FileExists(Root + '\Pokemon TCG Live.exe') and
    FileExists(Root + '\UnityPlayer.dll') and
    FileExists(Root + '\MonoBleedingEdge\EmbedRuntime\mono-2.0-bdwgc.dll') and
    FileExists(Root + '\Pokemon TCG Live_Data\Managed\TPCI.RainierClient.dll');
end;

function HasLoaderFiles(const Root: String): Boolean;
var
  Core: String;
begin
  Core := Root + '\BepInEx\core\';
  Result := FileExists(Root + '\winhttp.dll') and
    FileExists(Root + '\doorstop_config.ini') and
    FileExists(Core + 'BepInEx.dll') and
    FileExists(Core + 'BepInEx.Preloader.dll') and
    FileExists(Core + 'BepInEx.Harmony.dll') and
    FileExists(Core + '0Harmony.dll') and
    FileExists(Core + '0Harmony20.dll') and
    FileExists(Core + 'HarmonyXInterop.dll') and
    FileExists(Core + 'Mono.Cecil.dll') and
    FileExists(Core + 'Mono.Cecil.Mdb.dll') and
    FileExists(Core + 'Mono.Cecil.Pdb.dll') and
    FileExists(Core + 'Mono.Cecil.Rocks.dll') and
    FileExists(Core + 'MonoMod.RuntimeDetour.dll') and
    FileExists(Core + 'MonoMod.Utils.dll');
end;

function HasCompatibleLoader(const Root: String): Boolean;
var
  MajorMinor, BuildRevision: Cardinal;
  Config, Enabled, Target: String;
begin
  Result := False;
  if not HasLoaderFiles(Root) then
    Exit;
  if not GetVersionNumbers(Root + '\BepInEx\core\BepInEx.dll', MajorMinor, BuildRevision) then
    Exit;
  if ((MajorMinor shr 16) <> 5) or ((MajorMinor and $FFFF) < 4) or
     (((MajorMinor and $FFFF) = 4) and ((BuildRevision shr 16) < 21)) then
    Exit;

  Config := Root + '\doorstop_config.ini';
  Target := GetIniString('General', 'target_assembly', '', Config);
  Enabled := GetIniString('General', 'enabled', '', Config);
  if Target = '' then begin
    Target := GetIniString('UnityDoorstop', 'targetAssembly', '', Config);
    Enabled := GetIniString('UnityDoorstop', 'enabled', '', Config);
  end;
  StringChangeEx(Target, '/', '\', True);
  Result := (CompareText(Enabled, 'true') = 0) and
    ((CompareText(Target, 'BepInEx\core\BepInEx.Preloader.dll') = 0) or
     (CompareText(Target, Root + '\BepInEx\core\BepInEx.Preloader.dll') = 0));
end;

function HasLoaderFootprint(const Root: String): Boolean;
begin
  Result := DirExists(Root + '\BepInEx') or FileExists(Root + '\BepInEx') or
    FileExists(Root + '\winhttp.dll') or DirExists(Root + '\winhttp.dll') or
    FileExists(Root + '\doorstop_config.ini') or DirExists(Root + '\doorstop_config.ini') or
    FileExists(Root + '\.doorstop_version') or DirExists(Root + '\.doorstop_version');
end;

function IsGameRunning: Boolean;
var
  Locator, Service, Processes: Variant;
begin
  Locator := CreateOleObject('WbemScripting.SWbemLocator');
  Service := Locator.ConnectServer('.', 'root\CIMV2');
  Processes := Service.ExecQuery('SELECT ProcessId FROM Win32_Process WHERE Name = ''Pokemon TCG Live.exe''');
  Result := Processes.Count > 0;
end;

procedure InitializeWizard;
begin
  WizardForm.SelectDirLabel.Caption := 'Select the folder where Pokémon TCG Live is already installed.';
  DownloadPage := CreateDownloadPage('Downloading BepInEx',
    'Setup is downloading and verifying the required BepInEx 5 runtime.', nil);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpSelectDir) and not HasMonoGame(WizardDirValue) then begin
    SuppressibleMsgBox('Select the installed Pokémon TCG Live Windows game folder, not its launcher or updater.', mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Root, Stage: String;
begin
  Root := WizardDirValue;
  if not HasMonoGame(Root) then begin
    Result := 'The selected folder is not an installed Pokémon TCG Live Windows Mono game.';
    Exit;
  end;

  InstallLoader := not HasCompatibleLoader(Root);
  if InstallLoader and HasLoaderFootprint(Root) then begin
    Result := 'Setup found an incomplete, disabled, or incompatible loader. Repair or remove it before running Setup. No loader files were changed.';
    Exit;
  end;

  try
    if IsGameRunning then begin
      Result := 'Close Pokémon TCG Live before installing PtcgBuddy.';
      Exit;
    end;

    if InstallLoader then begin
      DownloadPage.Clear;
      DownloadPage.Add('{#LoaderUrl}', '{#LoaderArchive}', '{#LoaderHash}');
      DownloadPage.Show;
      try
        DownloadPage.Download;
        Stage := ExpandConstant('{tmp}\loader');
        ExtractArchive(ExpandConstant('{tmp}\{#LoaderArchive}'), Stage, '', True, nil);
        if not HasCompatibleLoader(Stage) then
          RaiseException('The downloaded loader does not have the expected Windows BepInEx 5 layout.');
      finally
        DownloadPage.Hide;
      end;
      if IsGameRunning then begin
        Result := 'Close Pokémon TCG Live before installing PtcgBuddy.';
        Exit;
      end;
      if HasLoaderFootprint(Root) then begin
        Result := 'Loader files appeared while Setup was downloading BepInEx. Close Setup and try again.';
        Exit;
      end;
    end;
  except
    Result := GetExceptionMessage;
  end;
end;
