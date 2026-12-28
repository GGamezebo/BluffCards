# Звук

- В игре звучит Night Table. Узел `Music` в `src/game/scenes/app_root/root.tscn` запускает `night_table.tscn` на шине Music. Четыре синхронных OGG по 207 секунд, 32 кГц. При замене сохранять общую длину, начало и настройку импорта Loop.
- `music/night_low.ogg`, `music/night_body.ogg`, `music/night_air.ogg` — три частотные полосы одной основы A02 + A04 (границы 120 и 1200 Гц). `music/night_guitar.ogg` — отдельная гитара A03. Все исходники созданы через Sound в сессии «Музыка». До релиза подтвердить права на эти записи.
- Прослушивание через F6 в `tests/e2e/music_preview.tscn`. Автопроверки через `godot_console --headless --path . --script res://tests/e2e/music_preview_smoke.gd` и `res://tests/e2e/music_rotation.gd` (ускоренная проверка девяти циклов).
- `sfx/` — звуки игры, все WAV собирает `sfx/build_sfx.py` (numpy, scipy, imageio-ffmpeg): `python assets/audio/sfx/build_sfx.py [начало имени…]`. После пересборки — импорт в Godot.
  - `cards/`, `chips/` — настоящие записи карт и фишек: Kenney «Casino Audio» 1.1 (kenney.nl, **CC0**, указание автора не обязательно). Исходники — `sfx/source/kenney_casino/` (Godot их не видит, `.gdignore`); скрипт режет их до удара, греет и убирает шипение.
  - `accents/` (ваш ход, правда, блеф, четвёрка, последние карты, победа…), `ui/` (тик, нажатие, реакция) — свой синтез в том же скрипте, без чужих сэмплов; тональность D — как у фоновой музыки.
  - Файлы одного семейства одинаковы по громкости. Громкость, высота и подъём по серии каждого применения — `SfxCue` там, где звук играет: `src/features/sfx/ui_sfx_cues.tres` (кнопки, диалоги), `src/game/scenes/table/table_sfx_cues.tres` (стол), узел `Sfx` в поиске, комнате и итоге.
  - Эффектов на шинах нет: в вебе Godot играет сэмплы мимо них, поэтому эквалайзер и комната запечены в файлы.
  - Послушать и записать весь стол: `tests/e2e/table_sound_demo.gd`.
- Шины `default_bus_layout.tres`: `Music`, `SFX`.

`sfx/contracts/` — «Контракты дня»: `seal` (печать ломается), `stamp` (цель закрыта), `locked` (закрытый сундук), `chest` (открытие). Синтез: `contracts()` в `sfx/build_sfx.py`.
