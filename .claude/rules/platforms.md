---
paths:
  - "src/game/contexts/**"
  - "src/common/platform_caps.*"
  - "addons/platform_export/**"
  - "platforms/**"
  - "export_presets.cfg"
  - "tools/build*"
  - "tools/package_check.py"
  - "tools/precompress.py"
---
# Platforms
- `App/Platform` = shared states `Web` | `Mobile` | `Desktop`, the real platform inside: `Web` → Site, Itch, YandexGames, Vk, Telegram · `Mobile` → `Android` (GooglePlay, RuStore), Ios · `Desktop` → Steam. Each level picks its child once (`PlatformContext.open_branch`, `BRANCHES`: feature → event); no feature = `Site`, a plain APK, a plain exe.
- What several platforms share goes into the state above them, never copied into siblings.
- Feature of a store = `custom_features` of its preset. The game never asks `OS.has_feature` about a store: it reads `PlatformCaps` (`platform`, `store`, abilities) or answers an event.
- New platform: state in `app_hfsm.json` + context + line in `platform_contexts.gd` + preset with the feature + target in `tools/build_targets.ps1` (+ `platforms/web/<feature>.html` for a web SDK) + a line in `tests/cases/test_platforms.gd`.
- Web SDK: only on the page of its store, hidden behind `window.bcStore` (`ready()`, `onPause`); `WebStoreContext` is the only one to talk to it. `ready` goes out at the first playable screen; a pause silences the Master bus (an online game cannot stop).
- Exporters `addons/platform_export/`, one per family: page (`platforms/web/head.html` + store), version from `project.godot` (never in a preset), light textures, late packs. Folders of tools are cut by `exclude_filter`, the same in every preset (a plugin cannot skip scripts).
## Web weight: first load ≤ 15 MB gzip (`build.ps1` fails above it)
- `lean_textures.gd`: lossy only where brightness ≥ 40 dB and colour ≥ 38 dB stay, on black and on white; cached in `.godot/lean_textures`. Raise `VERSION` after changing its rules. Sources and other platforms stay lossless.
- Web only: the other platforms ship everything in full (`test_platforms` checks). Web presets export scripts with `script_export_mode=1` (not packed one by one): the gzip / Brotli of the host packs them tighter, so a host without compression sends ~1.7 MB more.
- Pictures from 12 KB start at half resolution, those of windows opened later (`LATER_SEEN`) at a quarter (the real size is kept in the header), game sounds start silent; `LatePack` brings `first.pck` (menu, sounds) → `art.pck` → `music.pck` after the first playable screen and swaps them in place. Seen in the first seconds → `FIRST_SEEN`, heard at once → `FIRST_HEARD` (but `LATER_HEARD`).
- The page keeps the packs in Cache Storage (`bcKept`, `bcTake`, `bcFetch` of `head.html`) under `<file>?v=<md5>`; the engine starts after they are read (≤ 3 s), `LatePack.open` mounts them before the first screen. Only a pack whose md5 matches `late.json` is mounted; a changed one is fetched whole and replaces the old. No storage → a usual download.
- `Brotli = $true` of a target (itch, yandex, vk): `tools/precompress.py` puts `index.wasm.br` and `index.pck.br` beside the plain files and lists them in `PACKED` of `head.html`; the page takes a copy only when its first bytes show that the browser has unpacked it, else the plain file. 10.7 MB instead of 14.1. Own sites pack by themselves (`deploy_host.ps1`).
- Never `get_image()` a texture in the game: on the web it may still be a stand-in.
- Over the budget → `python tools/package_check.py build/packages/<target> --top 30`.
