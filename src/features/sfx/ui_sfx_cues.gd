class_name UiSfxCues
extends Resource

## Which sound each UI event plays. A button sounds by its look (`theme_type_variation`):
## a new look = one entry in `press_by_look`, no code; a look missing there uses its base look's sound.

@export_group("Buttons")
## Look (`theme_type_variation`) → its press sound.
@export var press_by_look: Dictionary[StringName, SfxCue] = {}
## Press sound of a look found neither in `press_by_look` nor through its base looks.
@export var press_default: SfxCue

@export_group("Dialogs")
## A `ModalDialog` appears.
@export var dialog_open: SfxCue
## A `ModalDialog` goes away.
@export var dialog_close: SfxCue


## Press sound of `look`; walks the variation bases of `theme` (if given) before the default.
func press_cue(look: StringName, theme: Theme = null) -> SfxCue:
	var seen: Array[StringName] = []
	while look != &"" and not seen.has(look):
		if press_by_look.has(look):
			return press_by_look[look]
		seen.append(look)
		look = theme.get_type_variation_base(look) if theme != null else &""
	return press_default
