# Project layout (always)
- `main.tscn` → `src/game/main.gd` HFSM bootstrap · `src/game/hfsm/app_hfsm.json` app phases:
  `App` → `Platform` (router → WEB/Android/Desktop) · `Online` (session, socket, lobby RPCs) → `Match` (one server table: join → views → leave) · screens `Lobby` | `Search` | `Room` | `Table` | `Result`.
- `src/game/scenes/{app_root,online,match_session,lobby,search,room,table,result}` — contexts / screens. `match_session` routes the screen by the server view (`ev.open_search|room|table|result`); screens never pick each other.
- Contracts between contexts: `OnlineEvents` (lobby ↔ online), `MatchEvents` (screens ↔ match), `RootEvents`; live data `TableView` (last server view), `PlayerProfile`, `OnlineLink` (socket for the match context).
- Screen-local widgets stay next to the screen (`lobby/*_window.gd`, `table/table_seat`, `table/hand_view`, …); shared UI in `src/ui/{theme,components,dialogs,overlays}`; `src/common/` = shared data (`Cards` wording, `MatchOps`, `TableView`, `PlayerProfile`, `PlatformCaps`).
- `src/features/online/` Nakama client/config/link. `core/lib/` copied from GoofyBalls/quizmatik (`hfsm`, `log`, `window_stack_manager`, `event_listener`, `ResourceUtils`, `center_column`) + own `button_feedback` (hover / press glow for a button).
- `server/` Nakama + Postgres (Docker) · `server/ts/` TypeScript sources → `server/nakama/modules/index.js` (`npm run build`), rules tests `npm test`.
- `assets/` fonts (Nunito, OFL) and art (`club_lobby.webp`, generated SVG suits / card back / icons / reactions; noir-club restyle: `art/noir/`, portrait atlas `art/portraits/`).
- Noir-club restyle goes screen by screen: `src/ui/theme/noir_theme.tres` (`Noir*` variations) is set on the restyled subtrees only (loading, app bar, lobby home + dock, search, game table without its dialogs); other screens keep `bluff_theme.tres`. Style recipe: `noir-style.md`.
- `tests/` headless suite `godot --headless --path . --script res://tests/run_all.gd` (`-- --only=<part>` for a subset); `tests/e2e/play_smoke.gd` live run against a local server, `tests/e2e/ui_layout_preview.gd` offline shots of every screen (screenshots).
- `concept/` design docs + HTML atlas (Godot-ignored) — the source of truth for screens and rules.
- `.claude/` agent workspace: `rules/` (these rules), `roadmap/` + `plans/` (`planning.md`), `agents/` (`agents.md`), `utils/` Python CLI utilities (`utils.md`), `mods/`. `tools/` = PowerShell for people (clients, deploy, live server settings, host access); the `manager` mod calls them.
Must:
- Every screen runs alone (F6) on its `demo_view.tres`; in the app it reads the live `TableView`.
- Client keeps no rules: it renders the server view and sends intents (`server.md`).
- Local server for dev: `online_local.tres` (git-ignored, see `online_local.tres.example`).
