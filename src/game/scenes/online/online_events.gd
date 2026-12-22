class_name OnlineEvents
extends Resource

## Contract of the App/Online context (shared `.tres`): the lobby and the result screen ask for
## tables, rooms and lobby data here; nobody holds a reference to the context.

# --- requests (screens → online) ---
## Public table: mode "quick" | "series", seats 4 | 6, fee 0 = free, > 0 = club of professionals.
@warning_ignore("unused_signal")
signal ev_find_table(mode: String, size: int, fee: int)
## New friends room; `invite_ids` get an in-app invite once it exists.
@warning_ignore("unused_signal")
signal ev_create_room(invite_ids: Array)
@warning_ignore("unused_signal")
signal ev_join_room(code: String)
@warning_ignore("unused_signal")
signal ev_open_company(company_id: String)
## The first mission: no server needed, the app root opens its own branch (App/Lesson).
@warning_ignore("unused_signal")
signal ev_start_lesson
## The mission is played to the end: remember it in the profile.
@warning_ignore("unused_signal")
signal ev_lesson_done
@warning_ignore("unused_signal")
signal ev_refresh_profile
@warning_ignore("unused_signal")
signal ev_mark_visited
## Leaderboard: board "season" | "hall" | "rich", scope "all" | "friends".
@warning_ignore("unused_signal")
signal ev_load_leaders(board: String, scope: String)
@warning_ignore("unused_signal")
signal ev_load_social
## The player's last games («Игры»).
@warning_ignore("unused_signal")
signal ev_load_games
## The result screen of this game opened (id of its record), live or from «Игры».
@warning_ignore("unused_signal")
signal ev_game_seen(game_id: String)
## Back to a running game from the list: to the own seat or to watch, the server decides.
@warning_ignore("unused_signal")
signal ev_open_game(match_id: String)
@warning_ignore("unused_signal")
signal ev_add_friend(user_id: String)
@warning_ignore("unused_signal")
signal ev_create_company(company_name: String, members: Array)
@warning_ignore("unused_signal")
signal ev_invite(code: String, user_ids: Array, company_id: String)
@warning_ignore("unused_signal")
signal ev_report(user_id: String, reason: String)
@warning_ignore("unused_signal")
signal ev_block(user_id: String)
## The player's own name (the server checks it).
@warning_ignore("unused_signal")
signal ev_set_name(player_name: String)
## A random «Хитрый Лис» name for the name field.
@warning_ignore("unused_signal")
signal ev_suggest_name
@warning_ignore("unused_signal")
signal ev_link_account(provider: String)
@warning_ignore("unused_signal")
signal ev_delete_account

## «Контракты дня» (`DailyContracts` gets the answer).
@warning_ignore("unused_signal")
signal ev_load_contracts
## Open the chest of this server day. Answered by `ev_contracts_claimed` or `ev_contracts_failed`.
@warning_ignore("unused_signal")
signal ev_claim_contracts(day: String)

# --- answers (online → screens) ---
## The chest is open and paid; 0 = it had been opened before.
@warning_ignore("unused_signal")
signal ev_contracts_claimed(coins: int)
## The chest did not open: the contracts are read again already.
@warning_ignore("unused_signal")
signal ev_contracts_failed
## `ev_find_table` led to no table: the player may ask again.
@warning_ignore("unused_signal")
signal ev_find_failed
## Progress / waiting line for the lobby ("" hides it).
@warning_ignore("unused_signal")
signal ev_status(text: String)
## Short message for the toast overlay.
@warning_ignore("unused_signal")
signal ev_toast(text: String)
## The answer of bc_leaders with its board and scope; {error} when it failed.
@warning_ignore("unused_signal")
signal ev_leaders(data: Dictionary)
@warning_ignore("unused_signal")
signal ev_social(data: Dictionary)
## Rows of RPC bc_games (GameRecord reads them).
@warning_ignore("unused_signal")
signal ev_games(games: Array)
## A game the player had left is over: its result waits in «Игры».
@warning_ignore("unused_signal")
signal ev_game_finished
@warning_ignore("unused_signal")
signal ev_company_created(company: Dictionary)
## A friend calls you to a room (socket notification).
@warning_ignore("unused_signal")
signal ev_invite_received(code: String, from_name: String)
@warning_ignore("unused_signal")
signal ev_account_deleted
@warning_ignore("unused_signal")
signal ev_name_suggested(player_name: String)
## The name is saved (the profile already has it).
@warning_ignore("unused_signal")
signal ev_name_saved(player_name: String)
## The server refused the name; `message` says why, for the player.
@warning_ignore("unused_signal")
signal ev_name_failed(message: String)
