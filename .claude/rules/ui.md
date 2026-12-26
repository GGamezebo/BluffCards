---
paths:
  - "src/ui/**"
  - "src/game/scenes/**"
  - "src/features/**/*.tscn"
---
# Shared UI (`src/ui/`)
Holds game UI used by ≥2 scenes/features. A widget used by one screen stays next to that screen (`src/game/scenes/lobby/...`); move it here on the second real use.
Folders (each item = `{category}/{name}/` with `{name}.tscn` + `{name}.gd`; create a category only on first use):
- `theme/` — game `Theme` `.tres`: palette, fonts, StyleBoxes, type variations (`Noir*`, listed in `noir-style.md`).
- `components/` — small reusable building blocks: button kinds, chip, badge, icon+label, counter, avatar, progress bar, toggle.
- `dialogs/` — modals and sheets built from components (confirm, settings). Not on the window stack (`menu.md`).
- `overlays/` — full-screen layers above scenes: `loading_screen`, `comic_plate` (Masha's comic plate); later toast, transition, reconnect.
- `backgrounds/` — screen backdrops. Shared base script at the category root once a second backdrop exists.
Components:
- Look first via theme type variations (`theme_type_variation`); a new variant = new type variation in the theme or an inherited scene, never `if kind ==` / style bool flags. Colors follow meaning (defined in `concept/`).
- No per-node theme overrides for colors/fonts/sizes that belong to a type variation.
- Public API = `@export` props with setters that update nodes (`text`, `icon`, `value`), `setup(data)` for dynamic data, signals out. `@tool` when exports must preview in the editor.
- Knows no game state: no `RootEvents`/`OnlineEvents`/`MatchEvents`, HFSM, rules, network. The screen/dialog owning it wires signals and passes data down.
- Bigger UI composes smaller by instancing their `.tscn`; lists = template `.tscn` + `instantiate()`; no `Control.new()` trees.
- Everything touchable inside a `ScrollContainer` (rows, cards, buttons, switches) passes touches on (`mouse_filter` Pass, set in the widget's own scene; Ignore on its inner panels), else a finger drag over it never scrolls (`Tile`, `CupRow`, `ClubTableCard`). `gui/common/default_scroll_deadzone` keeps a shaky tap a tap. `PanelContainer` and `Button` stop touches by default. Check with a real swipe: `swipe_blockers` / `finger` of `TestCase` (`test_lobby_tables.gd`, `test_result_moment.gd`).
- No sound code: a press sounds by its look via `UiSfx` (`src/features/sfx/ui_sfx_cues.tres`, new look = one entry); a button that brings its own sound (cards) is in the group `own_sound`; screen sounds: `sfx.md`.
- Runs alone (F6) with sensible defaults; touch ≥ 88 px. Noir-club buttons take no focus (`focus_mode = 0`, empty focus style): mouse hover lights them (`ButtonFeedback`); old screens keep their keyboard focus.
