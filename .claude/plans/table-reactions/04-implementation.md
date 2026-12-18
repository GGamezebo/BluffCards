# Имплементация

Статусы: ⬜ не начат · 🔄 в работе · ✅ готово.

0. ✅ План в `.claude/plans/table-reactions/`, ссылка в `i3-final-ui.md`.
1. ✅ `ReactionUsage` + `.tres` + `tests/cases/test_reaction_usage.gd` (затухание, ранжирование, стартовый набор, сохранение/загрузка через временный `save_path`). — 8 тестов, 33 проверки.
2. ✅ Свой показ: `SpeechBubble` (вынос из `TableSeat` + pop), `ReactionFx.pop_emoji/say`, якорь своей плашки. Проверка: `test_reactions`, `test_responsive_layout`, снимки. — `SpeechBubble` вынесен из `TableSeat`; `ReactionFx` (z 55), `own_plate` берётся из параллельной фичи four-spotlight.
3. ✅ Броски: `ThrowLook` + 5 `.tres` + арт; `ReactionFx.throw_at`; `ReactionSet.throw_looks`; `test_reactions`. — арт отпечатков/частиц в `assets/art/reactions/`; `svg/scale=2` у эмодзи и бросков для чёткости медальона.
4. ✅ `QuickReactions` + `reaction_chip.tscn` + вариация темы; компактное/раскрытое окно; боковая панель ПК. — чипы 88 px (6 в ряд на телефоне); подсказок (tooltip) нет — правило «без поясняющих текстов».
5. ✅ `ReactionAim` + `aim_ring.tscn`; убрать «Кому»; прицел в `table.gd`. — `test_reaction_window.gd` (окно, «Ещё», прицел, рост «Частых»).
6. ✅ Звуки: cues, синтез в `build_sfx.py`, `_connect_sounds()`, кейсы в `test_table_sfx.gd`. — `throws/whoosh_1..2`, `throws/hit_*`; `throw_launch`, `throw_hits[id]`; `test_throw_sounds_on_leaving_and_landing`.
7. ✅ Превью: `ui_layout_preview.gd` (окно, «Ещё», прицел), `tests/e2e/reaction_fx_review.gd` → `build/reaction-fx/`. — состояния `table-reactions`, `table-reactions-more`, `table-aim`; кадры бросков 390x844 и 1920x1080 просмотрены.
8. ✅ Документы (`concept/reactions.md`, `noir-style.md`, `project.md`), ревью `feature-dev:code-reviewer`, сверка с критериями.

## Ревью
Агент `feature-dev:code-reviewer` (opus), 2026-12-18. Исправлено:
- Очередь целей бросков (`_throw_targets`) ломалась на неизвестном броске → цель едет с полётом: `throw_at(..., id, target)`, `ev_throw_hit(id, target)`.
- Наложенные встряски оставляли портрет со сдвигом → `TableMotion.shake` убивает идущую встряску и возвращает к месту покоя.
- Удар звучал в конце твина → в момент видимого касания (`throw_touch_at` = 0.8, `sfx.md`).
- Звуки эмоций и своей фразы — через `ev_emoji_popped` / `ev_said` в `_connect_sounds()`.
- Магические числа удара → `ReactionFxConfig` (`stamp_from/peak/peak_at`, `bit_*`); доступ `ReactionFx.feel()`.
- Затемнение окна и прицела — ночной цвет палитры.
- Колесо мыши больше не закрывает окно и прицел; кольца прицела и окно встают на место при ресайзе; «Частые» пропускают ключи удалённых реакций (`ReactionSet.has_key`).
Тесты: `test_reaction_window` (+2 регрессии), `test_reaction_usage` (+1).

## Критерии приёмки
1. ✅ своя эмоция/фраза над своей плашкой (кадры `reaction_fx_review`); у соперника — как у любого места.
2. ✅ бросок дугой с ударом; в тебя — на плашку (`throw_in`).
3. ✅ окно: 6 иконок + 4 фразы, 1 тап (`test_quick_emoji_sends_at_once`).
4. ✅ «Ещё» раскрывает вкладки; три отправки 😱 (emoji:2) ставят её первой (`test_used_reactions_climb_into_quick`).
5. ✅ «Частые» переживают перезапуск (`test_survives_restart`).
6. ✅ прицел из «Частых» и из вкладки, отмена Esc/тапом мимо (`test_throw_is_aimed_at_a_portrait`).
7. ✅ ПК: боковая панель с «Частыми» и «Все реакции» (снимок 1920x1080).
8. ✅ заглушённые не видны (проверка в `_on_reaction`), у наблюдателя нет кнопки, тост антиспама — без изменений.
9. 🔄 60 fps на слабом телефоне не мерили; только твины и TextureRect, без `_draw()`.
Не проверено: живая игра двух клиентов против сервера, звук на слух.
