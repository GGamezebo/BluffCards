---
paths:
  - "src/game/scenes/**"
  - "src/ui/**"
  - "assets/art/noir/**"
---
# Noir club style (every restyled context)
Target look for all screens: «Закрытый клуб» (`concept/design/noir-club/`, sketches in `concept/style-studies/noir-club/`). Every screen, window and dialog uses it; `noir_theme.tres` is also the project default theme (the cream `bluff_theme` is gone).
Theme:
- Screen root `theme = noir_theme.tres`; looks only via `Noir*` type variations, no per-node colour/font/size overrides. A missing look = new `Noir*` variation in the theme.
- Fonts: serif (`SystemFont` Playfair → Georgia → Noto Serif, Nunito fallback) for titles, numbers in Nunito.
Palette (`Color(...)` in theme/scenes, no other hues):
- night `#05080a` screen bg, bar `#091013`; felt teal `0.11,0.294,0.294` (glows, 4-seat tone); navy `0.141,0.235,0.376` (6-seat tone).
- Club room only (`table/club_room`): its look is the approved concept itself (`concept/style-studies/noir-club/club-table.webp`); its layers are cut from it (`assets/art/noir/club/`), never repainted.
- gold `0.851,0.702,0.4` lines/frames/icons, gold hi `0.973,0.91,0.69` values/hover; cream `0.973,0.933,0.839` text, dim `0.733,0.663,0.541` captions; ink `0.118,0.086,0.059` on paper; paper `0.906,0.839,0.694`.
Screen recipe:
- Background `ColorRect` night + one soft teal radial glow (`GradientTexture2D` fill radial); no flat cream panels.
- Top: shared `AppBar` (noir). Content in `CenterColumn`; portrait first, landscape keeps the phone column.
- Art on top (hero / illustration / composed scene) fading into night: a mask parent (`clip_children = 1` + alpha gradient) or a night gradient over it; never a hard image edge.
- Headings: `NoirPlaque` + `NoirPlaqueLabel` (paper banner) or `NoirTitle`/`NoirHeadline` on art; section lines = gold fade lines + `NoirOrnament`/`NoirSubtitle`.
- Panels: cut-corner `NoirFrame` over a `NoirFill` shape (clip art inside, tint via `self_modulate`); notes in `NoirHint`; ornate full-screen frame (`NoirOrnate`) only on splash-like screens.
- Buttons: main action `NoirGoldButton`, secondary/cancel `NoirGhostButton` (gold pill, may sit between gold lines) or outlined `NoirLineButton` in docks and lists, risky action `NoirDangerButton` (claret), round icon buttons `NoirIconButton` (thin rim: settings gear), in dialogs `NoirDialogIconButton` (bold bright rim, glyph ≈ half the disc): `NoirMuteButton` (toggle, grey struck icon while pressed), `NoirCloseButton` (SVG cross, centred), list rows `NoirRowButton` (`Tile`), back/close/± round `NoirRoundButton` «‹ × − +», big art doors `NoirFlat` with the round `NoirGo` arrow, tabs `NoirTab`, segment switch `NoirSegments` + `NoirSegment`, reaction phrases `NoirPhraseButton`. Touch ≥ 88 px.
- Windows and secondary screens: header = round «‹» + `NoirWindowTitle`; content panel `NoirScreen` (transparent), bottom actions in `NoirDock`; waiting table = oval `NoirFelt`; text `NoirName`/`NoirCaption`/`NoirNote` (italic hints, empty states)/`NoirError`; code entry `NoirCodeField`.
- Dialogs (`ModalDialog`): `NoirScrim` + `NoirPanel`; `risky_button` turns the panel `NoirPanelRed` and that button red, the other stays the safe way out. Sound settings (`dialogs/settings_dialog`): teal `NoirSettingsPanel` with corner rays, rows of `NoirSlider` (`NoirSliderMuted` grey while silent); its gear = `components/settings_button` (size of «…»), first in the lobby `AppBar` row (emblem off) and at the table mirrored to «…».
- Progress `NoirProgress`; chips = chip icon + `NoirValue`; prestige = crown + `NoirPrestige`.
- People = `Portrait` (atlas `art/portraits/noir_portraits.webp`, id = avatar); unknown seat = stranger silhouette on an ornate card (`search/suspect_card`).
- Game table (`table/`, HTML `#table`): tables of 4 and 6 (size of the first view, fixed for the match) sit in the club room (`ClubRoom` behind `Layout`: room, rail + felt and side wall layers cut from the concept by `cut_club_plates.py`, one plate scale with the seats; decor only, no input, no rays or sparks; hand in `NoirClubHandFrame`): the opponents' plates stand on the rail as in the concept (`table.gd` `_place_seats_club`, numbers in plate px, passes the rail apex and scale to `ClubRoom.apply`). Other sizes: city band + pointed `NoirTitlePlate`; opponents = arched `TableSeat` on an arc; one cloth (`NoirClothFill` mask + `NoirClothFrame`) with the deck low left, the packet as a fan (`TrickView.fan_shape`, two rows from 14 cards) over the earlier packets lying crosswise (`PileView`), and the hand clipped by `NoirHandMask` inside `NoirHandFrame`; face-down cards show one deck back picked per table (`DeckBacks`: green «Классика», black leather, art deco, casino; same outline as the face card, stretched to the slot like it; art + import: `assets/art/noir/README.md`); flights and stamps sit above the seats (z order); bottom bar chat · turn plate · own cards, the plate gives way to `NoirActionButton` once cards are chosen. Turn time = `TurnGlow` only (no bars), a glowing gold outline melting clockwise from the top middle: the acting seat's arch and the bottom turn plate / action button. No rank strip or claim text: the claimant's bubble says it; ranks show in the picker and in the burn strip only while a four flies in.
Motion and input:
- Hover lights buttons with `ButtonFeedback` (brightness, gold arrow, press shrink). No keyboard focus on noir buttons (`focus_mode = 0`, focus style empty).
- Idle motion only where waiting is the point (search fan, loading); slow, cheap (tween / `_process` on transforms), Compatibility-safe.
Art:
- Glamour first: put luxurious, captivating women in art often, like the main menu (`hero.webp`, the veiled lady of `tournaments_door.webp`): evening gowns, pearls, veils, a sly look, warm half-light. Every hero/door/empty-state/result illustration considers one; she should charm at first glance. Elegant, not explicit (store age ratings).
- New art in `assets/art/noir/` (+ line in its `README.md`): SVG drawn in gold/cream or white for tinting; raster cut from the atlas art. Big SVG shown large → raise its import `svg/scale`.
