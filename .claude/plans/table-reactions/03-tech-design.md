# Технический дизайн

Всё в контексте экрана `src/game/scenes/table/` (виджеты одного экрана — рядом с ним). Сервер и протокол (`MatchOps.REACT/REACTION`) не меняются. Показ — по эху сервера.

## Варианты
1. **Выбран:** слой `ReactionFx` над столом рисует эмоции и броски для всех мест; фразы соперников остаются в пузыре `TableSeat` (там уже есть подмена заявки), своя фраза — экземпляр вынесенного `SpeechBubble` в слое. Один код показа на всех, места не знают о бросках.
2. Всё внутри `TableSeat` + отдельный узел для своей плашки: бросок через стол не помещается в одно место, дублирование.
3. Своя реакция сразу при отправке (оптимистично): быстрее на плохой сети, но рисует отклонённое сервером и требует снимать дубль эха. Отклонено.

## Файлы
| Файл | Что |
|---|---|
| `table/reaction_usage.gd` + `.tres` | `ReactionUsage extends Resource`: `save_path`, `decay`, `icon_slots=6`, `phrase_slots=4`, `default_icons`, `default_phrases`; `ensure_loaded()`, `record(kind, id)`, `top_icons()/top_phrases() -> Array[String]` (ключи `kind:id`). `ConfigFile`, как `AudioLevels`. |
| `table/quick_reactions.tscn/.gd` | `QuickReactions`: ряд круглых чипов (`reaction_chip.tscn`, `NoirReactionChip`) + сетка фраз (`reaction_option.tscn`). `setup(icons, phrases, reaction_set)`, `ev_pick(kind, id)`. В окне и в боковой панели ПК. |
| `table/reactions_sheet.tscn/.gd` | Компактное/раскрытое (`expanded`, твин высоты); `QuickReactions`, «Ещё», вкладки, сетка. Без `Targets`/`Note`. `ev_react(kind, id)`, `ev_aim(id)`, `open_sheet(icons, phrases)`. |
| `table/reaction_aim.tscn/.gd` | `ReactionAim`: ловец тапов, кольца `aim_ring.tscn` на портретах, парящий предмет над своей плашкой. `start(id, icon, targets: {seat: Rect2}, from: Rect2)`, `retarget(targets)`, `cancel()`; `ev_aimed(seat)`, `ev_cancelled`. |
| `table/speech_bubble.tscn/.gd` | Вынос `Bubble`+`Tail` и размещения из `TableSeat`; `pop_in/pop_out`. `TableSeat` держит экземпляр; своя фраза в `ReactionFx` — второй экземпляр. |
| `table/reaction_fx/reaction_fx.tscn/.gd` | `ReactionFx` (z 55): `pop_emoji(anchor, icon)`, `say(anchor, text)`, `throw_at(from, to, look, id)`; `ev_popped`, `ev_throw_left(id)`, `ev_throw_hit(id)`. Шаблоны `emoji_pop.tscn`, `throw_missile.tscn`, `impact_bit.tscn`. Числа — `reaction_fx_config.gd/.tres`. |
| `table/reaction_fx/throw_look.gd` + `throws/*.tres` | `ThrowLook`: `icon`, `spin_turns`, `stamp`, `stamp_scale`, `particle`, `particle_count`, `particle_spread`. |
| `table/reaction_set.gd/.tres` | `throws: Array[Texture2D]` → `throw_looks: Array[ThrowLook]`; `icon()` и id не меняются. |
| `table/table.gd/.tscn` | Окно получает `usage.top_*()`; `_send_reaction` → `usage.record`; `_start_aim(id)`; `_on_reaction` → якорь (`_reaction_anchor`: своя плашка или `TableSeat.portrait_rect_global()`) → fx; `motion.shake` цели на `ev_throw_hit`; боковая панель ПК → `QuickReactions` + «Все реакции». |
| `table/table_sfx_cues.gd/.tres` | `throw_launch`, `throw_hits: Array[SfxCue]` (по id броска); `_connect_sounds()`; WAV из `build_sfx.py`. |
| `src/ui/theme/noir_theme.tres` | `NoirReactionChip`, `NoirAimRing`. |
| `assets/art/reactions/` | `stamp_tomato/egg/beer/lips`, `bit_drop/shell/petal/heart` (SVG). |

## Поток данных
Тап → `ReactionsSheet.ev_react / ev_aim` → `table._send_reaction` (антиспам-зеркало, `usage.record`, лог) → `MatchEvents.ev_intent(REACT)` → сервер → `REACTION` всем → `MatchEvents.ev_reaction` → `table._on_reaction` (заглушённые — мимо) → `ReactionFx` / `TableSeat.show_reaction` → `ev_*` → `TableSfx`.

## Риски
- Вынос пузыря из `TableSeat` может сдвинуть заявку «Короли!» → сверка снимками `ui_layout_preview` / `club_table_review` до и после.
- Прицел перекрывает стол: ловец тапов только на время прицела, Esc и тап мимо отменяют, отмена при смене вида.
- Производительность: на эффект ≤ 10 узлов, твины, без шейдеров.

## Проверка
- Headless: `-- --only=reaction,table_sfx,responsive_layout`, затем весь набор.
- `ui_layout_preview.gd` (окно компактное/раскрытое, прицел), `reaction_fx_review.gd` → `build/reaction-fx/`.
- Вживую: `.\tools\run_clients.ps1 -Count 2`.
