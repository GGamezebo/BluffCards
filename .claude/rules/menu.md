---
paths:
  - "src/game/scenes/lobby/**"
  - "src/ui/dialogs/**"
  - "core/lib/window_stack_manager/**"
---
# Lobby & navigation
- Lobby windows (`lobby/*_window.gd`: home, tournaments, friends, games, join, leaders, account) switch only via the one `WindowStackManager` (`lobby_navigation.gd`): forward = `open_stacked_window` / `ButtonWindowTransition`, back = pop (`ButtonWindowBack`/`ui_cancel`), never "open home" as a fresh page.
- Dialogs (`src/ui/dialogs/modal_dialog`: fee, name, company, delete…) are not on the stack; Escape closes an open dialog before the stack pops.
- Dock buttons go in the order of `destinations` in `lobby.gd` (home, games, friends, leaders): a new tab = the node in the dock + the window at the same index.
- Windows only emit `ev_*`; `lobby.gd` wires them to `OnlineEvents` (find table, rooms, lesson, social, leaders, account). The lobby never opens Search/Room/Table: the server view decides, `match_session` routes (`project.md`). The mission needs no server: `ev_start_lesson` → the app root fires `ev.start_lesson` → `App/Lesson`.
- «Лидеры» (`lobby/leaders/`): a board = `LeaderboardStyle` `.tres` + its podium scene in `leaders_window.tscn`; the window asks with `ev_request(board, scope)`, shows the last answer at once, ignores answers for another tab. Low windows shrink the podium and keep ±1 neighbours; wide ones put the podium left of the list. Loaded ahead: the first table 1.5 s into the quiet menu (`LeadersAhead` timer), the other boards one by one once the window is open, portraits of each podium by `BustPreload` into the cache of `ClubBust` (web only, `CACHE_SIZE`).
- Back from a match: `MatchEvents.ev_leave(window)` → `match_session` fires HFSM `ev.open_menu {"window"}` → the lobby opens that window ("" = home). `RootEvents.ev_return_to_menu` does the same from outside the match.
