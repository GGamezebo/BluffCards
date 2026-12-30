class_name RewardLook
extends Resource

## One kind of level reward for the player's eyes: the only description of its sign, name, preview and action, shared
## by «Новый уровень» and «Путь игрока». A new kind = an entry in `reward_set.tres`; a kind that can be put on overrides
## `apply` and `is_applied` (`TitleLook`), one with an amount `words_of` (`AmountLook`). No screen asks for a kind.

## `kind` of the server's catalogue (`LEVEL_REWARDS`).
@export var kind: String = ""
## Small line over the name in «Новый уровень»: «Новый титул».
@export var caption: String = ""
## The kind in one word, in the preview: «Титул», «Эмоция».
@export var kind_name: String = ""
## The word stands over the name on the card of the path too: the name alone would not tell what it is.
@export var names_kind: bool = false
## One line under the name in the preview, once it is owned.
@export var note: String = ""
@export_group("Slot")
## Main button; empty = nothing to put on: a permanent ability, it works at once.
@export var action: String = ""
## The same button at what is worn already; empty = it cannot be taken off.
@export var action_off: String = ""
## Seen on the player: the windows show the portrait with it, the picture stays its sign in lists.
@export var on_portrait: bool = false
@export_group("Entries")
## Id → words. An id without words is unknown to this version: not shown, not confirmed, a later one tells of it.
@export var names: Dictionary[String, String] = {}
## Id → its sign: a card of the path, a token of a choice, the big picture of a window without a preview.
@export var pictures: Dictionary[String, Texture2D] = {}
## Shows it at work, local only (`RewardPreview`); null = the picture is enough.
@export var preview: PackedScene


func words(id: String) -> String:
	return TranslationServer.translate(names[id]) if names.has(id) else ""


## Words of a row of the server's catalogue, "" = unknown to this version.
func words_of(item: Dictionary) -> String:
	return words(str(item.get("id", "")))


func picture(id: String) -> Texture2D:
	return pictures.get(id)


## Something to put on and to choose from: it has a slot on the server.
func has_slot() -> bool:
	return not action.is_empty()


## Ask the server to put it on; `id` "" = take off what is worn. Answered by the `ev_*` of that request.
func apply(_online_events: OnlineEvents, _id: String, _request: RefCounted) -> void:
	pass


## The profile already wears it by the player's own choice.
func is_applied(_profile: PlayerProfile, _id: String) -> bool:
	return false


## What the others see now, chosen or given by default.
func is_worn(profile: PlayerProfile, id: String) -> bool:
	return is_applied(profile, id)
