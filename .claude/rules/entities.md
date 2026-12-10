# Entities & shared components (always)
Ref: GoofyBalls `src/entities/` (`blob`, `ball`, `components/floor_shadow`). In doubt → copy its shape.
Feature vs entity:
- `src/features/{name}/` = isolated feature: everything it needs lives in its folder (duplicated if needed), talks out only via `ev_*` + `initialize`/`setup`. Deletable/movable alone.
- `src/entities/{name}/` = game entity: a game object with its own look and feel (card, chip, seat…), built on purpose from shared components. Entities never import each other; `game` scenes compose them.
- `src/entities/components/{name}/` = reusable game-dependent entity parts. Reserved folder name, not an entity.
Deps (down only): `src/game` → `src/features` / `src/entities` → `src/entities/components` → `core/lib`.
- Components know no entity and no other component; only entities use them.
- Features never import `src/entities/**`. A feature that needs a component is an entity → move it.
Placement (pick the first that fits):
- Works in any project unchanged (pure math/pattern, GoofyBalls `SoftRing`) → `core/lib/{name}/`.
- Shared by ≥2 entities, game-dependent → `src/entities/components/{name}/`.
- Used by one entity → stays inside that entity.
- Shared UI widget or the game theme → `src/ui/`; shared data/presets → `src/common/`.
Entity folder:
- Root = `{name}_view.tscn` + `{name}_view.gd` (`class_name {Name}View`); its `##` header says what the look is and what the script drives.
- Feel config = `{name}_{feel}_config.gd` (`class_name …Config extends Resource`) + default `.tres` next to the view. Tuning a generic `core/lib` part → extend its config (`BlobJellyConfig extends SoftRingConfig`).
- Parts only this entity uses = subfolders `{name}/{part}/` (pure logic `RefCounted` + its config: `blob/idle/` = `BlobIdle` + `BlobIdleConfig`).
- Variants (characters, decks, skins) = one config `.tres` each in a subfolder + a set Resource: id → config, with a default for unknown ids (`blob/jelly/` + `BlobJellySet.for_character(id)`). New variant = new `.tres` + one set entry, no code.
Entity view (look rules: `view.md`):
- Look drawn in the `.tscn` at a design size (`design_*` export); script scales parts by real / design size, moves, reshapes, tints. Shapes rewritten at runtime keep a design-size preview in the `.tscn`.
- Nodes wired by `@export` under `@export_group("Nodes")`, never `$Path`/`get_node`. Runtime colors: parts drawn white, listed in exported `Array[CanvasItem]` (`tinted`, `tinted_light`…), script sets `self_modulate` keeping their alpha.
- API, calls down: `setup(...)` once (variant config, color, size, name); `apply(...)` per update with plain values (a pure function of the server view, never writes it); one-shot verbs for events (`impact`, `pulse`). Signals up only. View-only state (springs, tweens, trails) never feeds back.
- Feel numbers only in the config (`@export_group` + `##`), read live so editor tweaks show at once; export left empty → `Config.new()` defaults; F6 runs on the default `.tres`.
Component shape:
- One responsibility; `class_name`; Node (script put on a node of the entity `.tscn`) or `RefCounted` for pure logic.
- Node component keeps the base look tuned on its node in the editor (caches base scale/alpha in `_ready`) and only offsets it in `apply(...)`; per-entity tuning = its exports set on that node in the entity scene (`FloorShadow`).
- Tuning numbers in a config `Resource` (`@export` + `##`), default `.tres` next to the entity that uses it; runtime state in the component, never written into the shared `.tres`.
- Owner holds it via `@export` / creates it, calls it down; component only emits signals. No `get_parent()`/`owner`.
- Varying behaviour stays in the owner, passed in as data (`SoftRing` springs, each entity computes its target shape); no `if kind ==` inside the component.
- Extract only on a second real use; first use stays in the entity.
