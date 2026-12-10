---
paths:
  - "src/game/scenes/table/**"
  - "src/game/scenes/search/**"
  - "src/game/scenes/room/**"
  - "src/game/scenes/result/**"
  - "src/entities/**"
  - "src/ui/**"
---
# View / table screens
- Views = pure function of the server view (`TableView`) + local animation/interpolation; never write to it.
- Look = nodes in the view's `.tscn` (Sprite2D, TextureRect, Line2D, materials), drawn at a design size and tuned in the editor; script only moves/scales/rotates/tints them. No `_draw()` art. Runtime colors: parts drawn white, script tints listed nodes (`self_modulate`). Repeated parts = template `.tscn` + `instantiate()`.
- `match_session` joins the server match, keeps the latest view in `TableView` and routes the screen; `table` only composes its widgets (`table_seat`, `hand_view`, `pile_view`, …) and listens to `MatchEvents`.
- Server updates (move, check reveal, pile taken, four burned, player out) → `MatchEvents.ev_view(view, events)` → the table replays `events` as animations (`table_motion`); queue them so fast updates never skip a reveal.
- Player actions → `MatchEvents.ev_intent(MatchOps…, payload)`; leaving → `MatchEvents.ev_leave(window)`.
- Keep 60fps on low-end phones; Compatibility-renderer-safe effects.
