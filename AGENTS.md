# PtcgBuddy

PtcgBuddy is a plugin that extends Pokémon TCG Live with player-facing features. Pokémon TCG Live is the host game.

## Project boundaries

Keep Unity integration, UI and configuration in `src/PtcgBuddy` (`net472`). BepInEx 5 supplies HarmonyX transitively.

## Build and test

Run from the repository root with the .NET 10 SDK. The build restores dependencies using `NuGet.Config`.

```powershell
dotnet build PtcgBuddy.sln -c Release
```

## Windows installer

Close Pokémon TCG Live, run `PtcgBuddy-Setup.exe`, and select the installed Windows game folder (the one containing `Pokemon TCG Live.exe`). Setup installs PtcgBuddy and, on a fresh game installation, downloads and verifies the official BepInEx 5 Windows x64 runtime, which includes HarmonyX. First-time loader installation needs Internet access; players do not need PowerShell or the .NET SDK. Setup reuses a complete, enabled BepInEx 5.4.21 or newer 5.x installation with the standard Doorstop entry point. It will not overwrite an incompatible or incomplete loader; repair that installation before retrying. Uninstall PtcgBuddy via Windows Installed Apps; the shared loader remains installed for other plugins.

To build the installer on Windows, use the .NET 10 SDK, PowerShell 7, and Inno Setup 6.5.4 or later. The build script finds `ISCC.exe` on `PATH` or in a standard installation directory; use `-IsccPath` to override it.

```powershell
pwsh -NoProfile -File .\installer\Build-Installer.ps1
```

The output is `artifacts\installer\PtcgBuddy-Setup.exe`. Run the smoke test with `pwsh -NoProfile -File .\tests\Test-Installer.ps1` under a user without a registered PtcgBuddy install, with the game closed and Internet access available. It uses disposable game fixtures; it does not start or modify the installed game.

## Local integration testing

Use the locally installed Windows game for integration testing. With BepInEx 5 installed and the game closed, select **Tasks: Run Task → Deploy PtcgBuddy to Pokémon TCG Live** in VS Code. The task uses PowerShell 7, builds Release and copies the plugin DLL into `BepInEx\plugins\PtcgBuddy`. It does not install the loader or start the game. For a non-default installation, change `-GameRoot` in [.vscode/tasks.json](.vscode/tasks.json).

After a successful Release build and deployment, start the game in an authorized test environment and check `BepInEx\LogOutput.log` in the game folder. `Loading [PtcgBuddy ...]` confirms discovery and `[Info : PtcgBuddy] PtcgBuddy initialized.` confirms startup.

## Inferred Prizes

In a local-player deck search, PtcgBuddy uses the cards available in the search’s **All** view, even if the game starts on the eligible-cards filter. It checks those options against the number of cards in the local deck pile, then counts them and the player's known cards outside the deck and Prize zone against the starting decklist. If the counts reconcile, opening the player's Prize inspection drawer in landscape shows an **Inferred Prizes (order unknown)** section below the real slots. The section shows card art without assigning cards to slots. Incomplete searches cannot populate it. Taking a known Prize removes one matching copy from the inferred list. Adding a Prize or removing one that cannot be reconciled clears the list until the next qualifying search. The game’s actual Prize cards and reveal effects are unchanged. The portrait Prize view does not use the drawer and remains unchanged.

Run the deduction checks with `pwsh -NoProfile -File .\tests\Test-PrizeInference.ps1`. To verify in-game, use landscape mode in an authorized match, open a full-deck search, close it, then open your Prize pile. Check that the inferred cards are separate from the numbered slots, that the opponent's Prize view is unchanged, and that taking a known Prize leaves the remaining inferred cards visible without another deck search.

If the section is missing, reproduce the full-deck search and Prize inspection and filter the BepInEx console or `LogOutput.log` for `[Inferred Prizes]`. The messages show whether the tracker initialized, the search qualified, the counts reconciled, and the drawer accepted the inferred card grid. To show the console, set `Enabled = true` under `[Logging.Console]` in `BepInEx\config\BepInEx.cfg` and restart the game.

## Development references

- [`references/IronTracks`](references/IronTracks) is the upstream IronTracks source, kept as a separate GPL-3.0 Git submodule for reference. Initialize it with `git submodule update --init --recursive`; preserve its license and attribution.
- [`references/game-api/assembly-inventory.md`](references/game-api/assembly-inventory.md) contains selected Pokémon TCG Live managed assembly identities and public type/member metadata signatures. Game binaries and decompiled implementation are not stored in this repository.
- See [`references/README.md`](references/README.md) for reference provenance and update notes.
