class_name TitleLook
extends RewardLook

## Titles: the words are the profile's, putting on = the choice of a title.


func words(id: String) -> String:
	return PlayerProfile.title_name(id)


func apply(online_events: OnlineEvents, id: String, request: RefCounted) -> void:
	online_events.ev_apply_reward_title.emit(id, request)


func is_applied(profile: PlayerProfile, id: String) -> bool:
	return not profile.title_auto and profile.title == id


func is_worn(profile: PlayerProfile, id: String) -> bool:
	return profile.shown_title() == id
