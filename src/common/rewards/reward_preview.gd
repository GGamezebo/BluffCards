class_name RewardPreview
extends Control

## A reaction shown as it looks at the table, for its owner's eyes only: nothing is sent. A phrase is said over the
## portrait, an emotion plays large, a throw flies from the player to somebody else. Repeats while it is on screen.

## The reactions of the game and which reward opens which (`ReactionSet.rewards`).
@export var reaction_set: ReactionSet
## Portrait of the one who gets the throw.
@export var target_portrait: int = 7
## Pause before the first show and between the shows.
@export var first_sec: float = 0.25
@export var again_sec: float = 3.4
@export_group("Nodes")
@export var fx: ReactionFx
## The speaker of a phrase.
@export var single: Control
@export var single_face: Portrait
@export var pair: Control
@export var pair_me: Portrait
@export var pair_other: Portrait
## Room of an animated emotion.
@export var medal_box: Control

var _kind: String = ""
var _id: int = -1
var _medal: Control
var _show: Tween


func _ready() -> void:
	visibility_changed.connect(_watch)


func _exit_tree() -> void:
	_stop()


## `reward` = key of the reward; an unknown one shows nothing.
func setup(reward: String, portrait_id: int) -> void:
	_stop()
	if _medal != null:
		_medal.queue_free()
		_medal = null
	_kind = reward.get_slice(":", 0)
	_id = reaction_set.id_of_reward(reward)
	single_face.portrait_id = portrait_id
	pair_me.portrait_id = portrait_id
	pair_other.portrait_id = target_portrait if target_portrait != portrait_id else target_portrait + 1
	single.visible = _kind == "phrase"
	pair.visible = _kind == "throw"
	if reaction_set.medals.has(_id) and _kind == "emoji":
		_medal = reaction_set.medals[_id].instantiate() as Control
		medal_box.add_child(_medal)
		_medal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_watch()


func _watch() -> void:
	_stop()
	if not is_visible_in_tree() or _id < 0:
		return
	_show = create_tween().set_loops()
	_show.tween_interval(first_sec)
	_show.tween_callback(_play)
	_show.tween_interval(again_sec - first_sec)


func _play() -> void:
	match _kind:
		"phrase":
			fx.say(single_face.get_global_rect(), reaction_set.text(_kind, _id))
		"throw":
			fx.throw_at(pair_me.get_global_rect(), pair_other.get_global_rect(), reaction_set.throw_look(_id), _id, 0)
		"emoji":
			if _medal != null:
				_medal.call(&"play")
			else:
				fx.pop_emoji(medal_box.get_global_rect(), reaction_set.icon("emoji", _id))


func _stop() -> void:
	if _show != null:
		_show.kill()
		_show = null
	fx.clear()
