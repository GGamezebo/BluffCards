# Project layout (always)
- `main.tscn` → `src/game/main.gd` HFSM bootstrap · `src/game/hfsm/app_hfsm.json` app phases:
  `App` → `Platform` (router → WEB/Android/Desktop) · `Online` (session, socket, lobby RPCs) → `Match` (one server table: join → views → leave) · screens `Lobby` | `Search` | `Room` | `Table` | `Result`.
- `src/game/scenes/{app_root,online,match_session,lobby,search,room,table,result}` — contexts / screens. `match_session` routes the screen by the server view (`ev.open_search|room|table|result`); screens never pick each other.
- Contracts between contexts: `OnlineEvents` (lobby ↔ online), `MatchEvents` (screens ↔ match), `RootEvents`; live data `TableView` (last server view), `PlayerProfile`, `OnlineLink` (socket for the match context).
- Screen-local widgets stay next to the screen (`lobby/*_window.gd`, `table/table_seat`, `table/hand_view`, `table/club_room`, …); shared UI in `src/ui/{theme,components,dialogs,overlays}`; `src/common/` = shared data (`Cards` wording, `MatchOps`, `TableView`, `PlayerProfile`, `PlatformCaps`).
- Sound settings: `src/common/audio_levels.tres` (`core/systems/audio_levels`: Music / SFX level, mute, last level → `AudioServer`, `user://audio.cfg`), loaded in the app root before the music starts; lobby and table share `SettingsButton` (gear in their top bar) + `SettingsDialog`.
- `src/features/online/` Nakama client/config/link; `src/features/sfx/` UI sounds (`UiSfx` in the app root: button presses by look, dialogs). `assets/audio/` music + generated sfx, buses `Music`/`SFX` (`default_bus_layout.tres`). `core/lib/` copied from GoofyBalls/quizmatik (`hfsm`, `log`, `window_stack_manager`, `event_listener`, `ResourceUtils`, `center_column`) + own `button_feedback` (hover / press glow for a button), `web_text_fields` (native browser inputs over `LineEdit`s on touch web; the `WEB` context turns it on).
- `server/` Nakama + Postgres (Docker) · `server/ts/` TypeScript sources → `server/nakama/modules/index.js` (`npm run build`), rules tests `npm test`.
- `assets/` fonts (Nunito, OFL) and art (`club_lobby.webp`, generated SVG suits / card back / icons / reactions; noir-club restyle: `art/noir/`, portrait atlas `art/portraits/`).
- UI style «Закрытый клуб»: `src/ui/theme/noir_theme.tres` (`Noir*` variations) is the project theme and every screen root's theme. Style recipe: `noir-style.md`.
- `tests/` headless suite `godot --headless --path . --script res://tests/run_all.gd` (`-- --only=<part>` for a subset); `tests/e2e/play_smoke.gd` live run against a local server, `tests/e2e/ui_layout_preview.gd` offline shots of every screen (screenshots), `tests/e2e/table_motion_frames.gd` a table move frame by frame (animation bugs), `tests/e2e/club_table_review.gd` club room tables of 4 and 6 in the states to check (`--classic` = the old layout).
- `concept/` design docs + HTML atlas (Godot-ignored) — the source of truth for screens and rules.
- `.claude/` agent workspace: `rules/` (these rules), `roadmap/` + `plans/` (`planning.md`), `agents/` (`agents.md`), `utils/` Python CLI utilities (`utils.md`), `mods/`. `tools/` = PowerShell for people (clients, deploy, live server settings, host access); the `manager` mod calls them.
Must:
- Every screen runs alone (F6) on its `demo_view.tres`; in the app it reads the live `TableView`.
- Client keeps no rules: it renders the server view and sends intents (`server.md`).
- Local server for dev: `online_local.tres` (git-ignored, see `online_local.tres.example`).
