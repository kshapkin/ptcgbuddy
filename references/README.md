# Development references

These are isolated development references, not build inputs for PtcgBuddy.

## IronTracks

[`IronTracks`](./IronTracks) is the upstream Git submodule at `Bratah123/IronTracks`, pinned to commit `4c3c7991c123daf8952347232a533a463fc7f411`. The upstream repository is archived and licensed under GPL-3.0; its license and attribution remain with the submodule. Treat it as a separate reference project and do not copy its code into PtcgBuddy without reviewing the license obligations.

Initialize it after cloning this repository with:

```powershell
git submodule update --init --recursive
```

## Pokémon TCG Live metadata

[`game-api/assembly-inventory.md`](./game-api/assembly-inventory.md) records managed assembly identities and a comprehensive metadata inventory of Harmony-patchable declared methods from the local game installation. It contains no game binaries or decompiled implementation.

The local game assemblies are not included here. Regenerate or verify the metadata against the locally installed game version when that installation changes.
