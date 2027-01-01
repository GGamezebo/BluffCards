# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## BluffCards
Godot 4.8 card bluff game («Верю — не верю: Одна карта»): one card of the last packet is checked. Mobile first, then web/PC.
Client: Godot (HFSM, isolated scenes, Resource events, editor-first UI — same approach as `GoofyBalls` / `GGamezebo/quizmatik`).
Server: Nakama authoritative match in TypeScript (`server/`); the client holds no rules (but for the first mission's duel).
Agent workspace `.claude/`:
- `rules/` all coding rules: architecture, project layout (`project.md`), conventions (auto-loaded; path-scoped ones load only for matching files).
- `roadmap/` development plan: `roadmap.md` (state, iteration list) + `i<N>-<slug>.md` per iteration · `plans/<feature>/` plan of a feature in progress, deleted when it is done (`planning.md`; the `new-feature` skill's `.claude/plan/` = `.claude/plans/` here).
- `agents/` project subagents · `utils/` Python CLI utilities for repeated tasks (agents and people) · before adding one, read `rules/agents.md` / `rules/utils.md`.
- `mods/` Claude app mods (`manager`).
Commands:
- client tests: `godot --headless --path . --script res://tests/run_all.gd` — whole suite (~1 min); append `-- --only=table,hand_input` to run only tests whose `test_<file>.gd::test_<method>` contains a part (seconds; matching nothing fails). A case = `tests/cases/test_*.gd` extending `TestCase` (`expect`, `expect_eq`); its `test_*` methods are picked up automatically.
- Windows: `godot` / `godot_console` are WinGet `.cmd` shims; call them from PowerShell (Git Bash doesn't resolve them).
- server: `cd server/ts && npm install && npm run build && npm test` (`npm test`: rule scenarios + bot-vs-bot deals, seconds); `cd server && docker compose up -d` needs `server/.env` (copy `.env.example`). After a TS change: `npm run build` + `docker compose restart nakama`. Balance numbers: `server/ts/src/config.ts`; live ones (`TUNING`: search time, turn timer, bot delays…) change without a deploy: `.\tools\server_settings.ps1` (`-Target host`, `-Set key=value`, `-Reset`).
- live smoke vs local server: `godot --path . --script res://tests/e2e/play_smoke.gd -- --shots=<dir>` (`--series`, `--skip-friends`); offline screenshots of every screen (lobby windows, search, room, table, result) at phone / tablet / PC sizes, no server: `res://tests/e2e/ui_layout_preview.gd` → `build/ui-layout/<screen>-<w>x<h>.png` (~30 s, opens a window); club room tables of 4 and 6 in every state to check (turn at the edge, picker, chosen cards, flight, reveal, 39 cards): `res://tests/e2e/club_table_review.gd` → `build/club-table-review/after/` (`-- --out=<dir>`, `--sizes=390x844,1920x1080`, `--states=base,take`).
- first mission (duel against Masha) played by a beginner bot with real taps, no server, prints the length of each deal: `res://tests/e2e/lesson_review.gd` → `build/lesson-review/` (`-- --size=1920x1080 --seed=5 --out=<dir>`, `--moves=2` stops after the first moves, `--web-font` = the font of a phone's browser); set `BLUFF_NAKAMA_HOST=127.0.0.1`, `BLUFF_NAKAMA_PORT=1` to stay offline.
- hints and Masha's plates of the first two real games: `res://tests/e2e/first_games_review.gd` → `build/first-games/`; first-launch welcome (smoke, light, lean) and the newcomer's home window: `res://tests/e2e/welcome_review.gd` → `build/welcome/` (`-- --home` = only the home window, `--web-font`) (both offline, `-- --sizes=390x844,1280x800`).
- tables of the six tournaments in one game state + a sheet of all six: `res://tests/e2e/tournament_halls_review.gd` → `build/tournament-halls/` (offline, `-- --sizes=390x844 --cloth=blue --final --out=<dir>`; `--final --watch` = watched by an eliminated player).
- leaders window in every state, offline: `res://tests/e2e/leaders_review.gd` → `build/leaders-review/` (`-- --sizes=390x844,1280x800`).
- animation bugs (blinks, jumps): `res://tests/e2e/table_motion_frames.gd -- --slow=4` records a table move frame by frame → `build/motion-frames/*.png` + `frames.log` (what is visible on the cloth per frame).
- table sounds by ear (every table event in a row, offline): `res://tests/e2e/table_sound_demo.gd`; add `--write-movie build/table-sound.avi --fixed-fps 60` before `--script` to record picture + sound, `-- --music` with the music; `build/table-sound.log` = when each cue played.
- bonuses for good moves: `res://tests/e2e/awards_review.gd` → `build/awards/` (offline, `-- --sizes=390x844,1280x800`); live by two clients at one local table: `res://tests/e2e/awards_smoke.gd -- --profile=a|b`; their balance on bot crowds: `cd server/ts && npm run balance` (~10 000 games).
- experience of a game on the result, in the record and in the account: `res://tests/e2e/xp_review.gd` → `build/xp-review/` (offline, `-- --sizes=390x844 --only=up,late,record,account`).
- club card of a player in every state and the choice of a title: `res://tests/e2e/club_card_review.gd` → `build/club-card/` (offline, `-- --sizes=390x844 --only=card,menu,title`).
- «Новый уровень» in every shape, frame by frame, over the result: `res://tests/e2e/level_up_review.gd` → `build/level-up/` (offline, `-- --sizes=390x844 --only=mock,show,many`, `--web-font`); against the approved picture: `--sizes=852x1846 --only=mock`, then `python .claude/utils/compare_level_up.py`.
- «Мой профиль» in every state and the choice of the character: `res://tests/e2e/profile_review.gd` → `build/profile-review/` (offline, `-- --sizes=390x844,852x1846 --only=masha,veteran,guest,top,tilt,avatars`).
- «Путь игрока» in every state: `res://tests/e2e/player_path_review.gd` → `build/player-path/` (offline, `-- --sizes=390x844 --only=mock,range,choice`); against the approved picture: `--sizes=934x1684 --only=mock`, then `python .claude/utils/compare_player_path.py`; live at a local server with `BC_DEV=1`: `res://tests/e2e/player_path_smoke.gd -- --profile=p1` (`--again` = after a restart), earned reactions by two clients: `res://tests/e2e/reactions_smoke.gd -- --role=owner|witness --profile=…`.
- «Реванш»: the dock offline in every state `res://tests/e2e/rematch_review.gd` → `build/rematch/` (`-- --sizes=390x844`); live by several clients at a local server: `res://tests/e2e/rematch_smoke.gd -- --profile=<own> --role=yes|late|drop|dropstart|cancel|read|alone` (`--six`; start the copies of one table 2–3 s apart).
- «Контракты дня» offline (menu, window, chest, rows of the result): `res://tests/e2e/contracts_review.gd` → `build/contracts/shots/` (`-- --sizes=390x844 --only=menu,window,result`); live at a local server: `res://tests/e2e/contracts_smoke.gd -- --profile=a|b` (`--chest` opens a ready chest); balance: `cd server/ts && npm run balance:contracts`.
- dev window (chips, level, experience, prestige, contracts, rewards of the own account; tab of the hall colours): debug build or preset `Web Dev` + `BC_DEV=1` in `server/.env`, then `cd server && docker compose up -d`; live check at a local server: `res://tests/e2e/dev_tools_smoke.gd -- --profile=dev1 --shots=<dir>`; offline shots: `res://tests/e2e/dev_tools_review.gd` → `build/dev-tools/`.
- several clients on separate guest accounts (to match against each other): `.\tools\run_clients.ps1 -Count N` (PowerShell; `-Server`/`-Port`/`-Ssl` override the server, `-Close` stops them).
- deploy to the test host (web export + Nakama module, restart when the module changed, health check; for a slow uplink only changed files go, `index.pck` as a patch by `tools/web_patch.py`): `.\tools\deploy_host.ps1` (`-DryRun`, `-SkipWeb`, `-SkipServer`); the `manager` mod (`.claude/mods`) has buttons for clients and deploy in its «Клиенты и деплой BluffCards» pane (`/manager`, old alias `/clients`; opens itself at session start); its «Сервер BluffCards» pane (`/bluff-server`) edits live settings and opens the host: Nakama console via ssh tunnel, host shell, Nakama container (`.\tools\host_access.ps1`).
- exports (`export_presets.cfg`): `Web` → `build/web/index.html` (an HTTPS page needs a WSS server), `Android`, `Windows Desktop`. No linter is configured.
Read docs ONLY when the task needs them:
- first release scope, screens, transitions → chosen style «Закрытый клуб» `concept/design/noir-club/index.html` (catalog.js, map.js, atlas.js) + `concept/README.md`; archived «Яркая настолка» → `concept/design/bright-tabletop/`
- HTML atlas internals → `concept/design/noir-club/README.md` («Устройство»); its classic scripts share one global scope, so `let`/`const` globals are not `window` props (harnesses read them via `iframe.contentWindow.eval('name')`)
- development plan, current iteration, what's done / missing → `.claude/roadmap/roadmap.md` (+ the iteration's `i<N>-*.md`)
- game rules, table types → `concept/rules.md`
- game formats (lesson, friends, matchmaking, timer) → `concept/formats.md`
- chips economy, paid club, leaderboard → `concept/economy.md`
- table reactions, phrases, drama moments → `concept/reactions.md`
- target audience, markets, platforms → `concept/audience.md`
- technical requirements (server, protocol, bots, platforms) → `concept/tech.md`
- visual style («Яркая настолка»), table layout, cards → `concept/art-direction.md`
- server setup, ports, local run → `server/README.md`
