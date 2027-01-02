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
@warning_ignore("unused_signal")
signal ev_gather_company(company_id: String, invite_ids: Array)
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
## «Реванш» has started: the new table that keeps a seat for this player.
@warning_ignore("unused_signal")
signal ev_open_rematch(match_id: String)
## Friend request, or the consent to theirs. Answered by `ev_friend_answer`.
@warning_ignore("unused_signal")
signal ev_add_friend(user_id: String)
## What this player is to me. Answered by `ev_relation` with the same `ask` (the asker's number of the
## question, so it can drop an answer that came too late).
@warning_ignore("unused_signal")
signal ev_load_relation(user_id: String, ask: int)
@warning_ignore("unused_signal")
signal ev_create_company(company_name: String, members: Array)
@warning_ignore("unused_signal")
signal ev_edit_company(request: Dictionary)
@warning_ignore("unused_signal")
signal ev_invite(code: String, user_ids: Array, company_id: String)
## A complaint; `block` = never meet again in random games. `seen` = {name, avatar} as the table showed them.
@warning_ignore("unused_signal")
signal ev_report(user_id: String, reason: String, block: bool, seen: Dictionary)
## The players this one has blocked. Answered by `ev_blocked`.
@warning_ignore("unused_signal")
signal ev_load_blocked
## Answered by `ev_unblocked`.
@warning_ignore("unused_signal")
signal ev_unblock(user_id: String)
## The player's own name (the server checks it).
@warning_ignore("unused_signal")
signal ev_set_name(player_name: String)
## The title shown to the others, "" = none. Answered by `ev_title_saved` or `ev_title_failed`.
@warning_ignore("unused_signal")
signal ev_equip(slot: String, key: String)
signal ev_set_title(title_id: String)
## The picture of the player's character, a number of the portrait atlas. Answered by `ev_avatar_saved` or `ev_avatar_failed`.
@warning_ignore("unused_signal")
signal ev_set_avatar(avatar: int, request: RefCounted)
signal ev_apply_reward_title(title_id: String, request: RefCounted)
signal ev_reward_title_result(request: RefCounted, saved: bool)
## These rewards (`kind:id`) were on the player's screen: they are not announced again on any device.
@warning_ignore("unused_signal")
signal ev_rewards_seen(keys: Array[String])
## A random «Хитрый Лис» name for the name field.
@warning_ignore("unused_signal")
signal ev_suggest_name
@warning_ignore("unused_signal")
signal ev_link_account(provider: String)
@warning_ignore("unused_signal")
signal ev_delete_account

## «Контракты дня» (`DailyContracts` gets the answer).
@warning_ignore("unused_signal")
signal ev_load_club_gift
signal ev_claim_club_gift(day: String, schedule_id: String, total: int, request: RefCounted)
signal ev_club_gift_result(request: RefCounted, credited: int)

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
signal ev_season_seen(owner: String, season: int)
signal ev_leaders(data: Dictionary)
@warning_ignore("unused_signal")
signal ev_social(data: Dictionary)
## Let a mounted lobby reload the list without interrupting a match.
signal ev_social_changed
## Empty ID clears every online status on disconnect.
signal ev_friend_presence(user_id: String, connected: bool)
## Rows of RPC bc_games (GameRecord reads them).
@warning_ignore("unused_signal")
signal ev_games(games: Array)
## A game the player had left is over: its result waits in «Игры».
@warning_ignore("unused_signal")
signal ev_game_finished
## `state` = none | sent | incoming | friend (`ClubCard`), "" = the server did not say.
@warning_ignore("unused_signal")
signal ev_relation(user_id: String, state: String, ask: int)
## The end of `ev_add_friend`: the relation as the server has it now, "" = it did not work, may be tried again.
@warning_ignore("unused_signal")
signal ev_friend_answer(user_id: String, state: String)
## {players: [{id, name, avatar}]}, {error} when it failed.
@warning_ignore("unused_signal")
signal ev_blocked(data: Dictionary)
@warning_ignore("unused_signal")
signal ev_unblocked(user_id: String, done: bool)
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
## The picture is saved (the profile already has it).
@warning_ignore("unused_signal")
signal ev_avatar_saved(request: RefCounted)
@warning_ignore("unused_signal")
signal ev_avatar_failed(request: RefCounted)
## The title is saved (the profile already has it).
@warning_ignore("unused_signal")
signal ev_title_saved
@warning_ignore("unused_signal")
signal ev_title_failed
