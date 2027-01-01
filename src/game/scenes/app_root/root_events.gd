class_name RootEvents
extends Resource

## App-wide events (shared `.tres`, no autoload). AppRoot bridges them into the HFSM.

## Back to the lobby. Payload: {"window": "tournaments" | "friends" | "" (home)}.
@warning_ignore("unused_signal")
signal ev_return_to_menu(data: Dictionary)
## «Назад» on the home window: nowhere to go inside the app. Only the Android context answers.
@warning_ignore("unused_signal")
signal ev_exit
## Content that came after the start is mounted (`LatePack`, web only).
@warning_ignore("unused_signal")
signal ev_late_content

## Presentation only. No card identities or opponents' hands.
@warning_ignore("unused_signal")
signal ev_music_table(cards: int, watching: bool)
@warning_ignore("unused_signal")
signal ev_music_reveal
@warning_ignore("unused_signal")
signal ev_music_leave
