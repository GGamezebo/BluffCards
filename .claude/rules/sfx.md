---
paths:
  - "src/features/sfx/**"
  - "src/game/scenes/**"
  - "assets/audio/**"
---
# Sounds
- `SfxCue` = one use of a sound: `takes` (never the same twice in a row), loudness, pitch, jitter, climb per step of a series (`step_semitones`), `min_gap_sec` against a roar. Sound files are normalized per family; a use's loudness lives only in its cue.
- `SfxPlayer` = voice pool + `play(cue, step)`; `UiSfx` (app root: buttons by look, dialogs) and `TableSfx` (`table/table_sfx.tscn`, cues `table_sfx_cues.tres`) extend it; a screen with a few sounds = a plain `SfxPlayer` node `Sfx` + exported cues (search, room, result, lesson).
- Parts of the table hold no sounds: they report moments (`ev_card_landed`, `ev_card_flipped`…), `table.gd` connects them to `TableSfx` in `_connect_sounds()`. A new animation = a new `ev_*` at its visible moment + a cue + a case in `tests/cases/test_table_sfx.gd`.
- Contact sounds start where the eye sees contact (`touch_at` ≈ 0.8 of an eased flight), not at the tween's end.
- No bus effects: the web export plays samples past them. EQ and room are baked in by `assets/audio/sfx/build_sfx.py`; never edit a WAV by hand. Recordings: Kenney «Casino Audio» (CC0) in `assets/audio/sfx/source/`.
- Style: warm paper, clay chips, vibraphone + bass in D (the music's key). Long or dense series use short flicks (`cards/deal_*`): overlapping slides merge into hiss.
- Check: `tests/e2e/table_sound_demo.gd` (listen or record, see CLAUDE.md).
