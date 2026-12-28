class_name MatchEvents
extends Resource

## Contract of the App/Online/Match context (shared `.tres`). Search, Room, Table and Result talk to
## the joined server table only through these signals; the latest view is in `TableView`.

# --- match → screens ---
## Every server update: the new view and the public events that led to it (for animations).
@warning_ignore("unused_signal")
signal ev_view(view: Dictionary, events: Array)
## Let a mounted table finish the last trick before the result replaces it.
@warning_ignore("unused_signal")
signal ev_finish_table
@warning_ignore("unused_signal")
signal ev_table_finished
## {"seat", "kind": emoji|phrase|throw, "id", "target"}
@warning_ignore("unused_signal")
signal ev_reaction(data: Dictionary)
@warning_ignore("unused_signal")
signal ev_error(code: String)
## «Реванш» of the finished game has changed (`TableView.rematch`); the result itself has not.
@warning_ignore("unused_signal")
signal ev_rematch
## Socket to the table lost (false) or back with a fresh snapshot (true).
@warning_ignore("unused_signal")
signal ev_connection(online: bool)

# --- screens → match ---
## The table has played every update it got and shows the last one (the lesson waits for it).
@warning_ignore("unused_signal")
signal ev_table_idle
## An intent for the server (MatchOps opcode + JSON payload).
@warning_ignore("unused_signal")
signal ev_intent(op: int, payload: Dictionary)
## Leave the table / room and go back to the lobby. `window` = lobby window to open ("" = home).
@warning_ignore("unused_signal")
signal ev_leave(window: String)
