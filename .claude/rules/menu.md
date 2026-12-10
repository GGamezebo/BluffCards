---
paths:
  - "src/game/scenes/lobby/**"
  - "src/ui/dialogs/**"
  - "core/lib/window_stack_manager/**"
---
# Lobby & navigation
- Lobby windows (`lobby/*_window.gd`: home, tournaments, friends, join, leaders, account) switch only via the one `WindowStackManager` (`lobby_navigation.gd`): forward = `open_stacked_window` / `ButtonWindowTransition`, back = pop (`ButtonWindowBack`/`ui_cancel`), never "open home" as a fresh page.
- Dialogs (`src/ui/dialogs/modal_dialog`: fee, name, company, delete…) are not on the stack; Escape closes an open dialog before the stack pops.
- Windows only emit `ev_*`; `lobby.gd` wires them to `OnlineEvents` (find table, rooms, lesson, social, leaders, account). The lobby never opens Search/Room/Table: the server view decides, `match_session` routes (`project.md`).
- Back from a match: `MatchEvents.ev_leave(window)` → `match_session` fires HFSM `ev.open_menu {"window"}` → the lobby opens that window ("" = home). `RootEvents.ev_return_to_menu` does the same from outside the match.
