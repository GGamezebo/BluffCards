class_name RewardLook
extends Resource

## One kind of level reward for the player's eyes: what it is called and what the window «Новый уровень» can do
## with it. The base = something to look at only. A kind that can be put on overrides the methods (`TitleLook`) and
## gets a `.tres` in `reward_set.tres`; the window and the screens stay as they are.

## `kind` of the server's catalogue (`LEVEL_REWARDS`).
@export var kind: String = ""
## Small line over the name: «Новый титул».
@export var caption: String = ""
## Main button; empty = nothing to put on, only «Дальше».
@export var action: String = ""
## Id → words. An id without words is unknown to this version: not shown, not confirmed, a later one tells of it.
@export var names: Dictionary[String, String] = {}
## Id → own picture in place of the player's portrait.
@export var pictures: Dictionary[String, Texture2D] = {}


func words(id: String) -> String:
	return TranslationServer.translate(names[id]) if names.has(id) else ""


func picture(id: String) -> Texture2D:
	return pictures.get(id)


## Ask the server to put it on; answered by the `ev_*` of that request.
func apply(_online_events: OnlineEvents, _id: String, _request: RefCounted) -> void:
	pass


## The profile already wears it by the player's own choice.
func is_applied(_profile: PlayerProfile, _id: String) -> bool:
	return false
