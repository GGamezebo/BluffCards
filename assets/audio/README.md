# Звук

- `music/placeholder_bakara.mp3` — Chris Joss «Bakara», **временная** фоновая музыка (зациклена, узел `Music` в `src/game/scenes/app_root/root.tscn`). Лицензии нет: в релиз не идёт. До релиза — своя музыка в том же стиле (задача в `.claude/roadmap/i3-final-ui.md`).
- `sfx/` — звуки игры, все WAV собирает `sfx/build_sfx.py` (numpy, scipy, imageio-ffmpeg): `python assets/audio/sfx/build_sfx.py [начало имени…]`. После пересборки — импорт в Godot.
  - `cards/`, `chips/` — настоящие записи карт и фишек: Kenney «Casino Audio» 1.1 (kenney.nl, **CC0**, указание автора не обязательно). Исходники — `sfx/source/kenney_casino/` (Godot их не видит, `.gdignore`); скрипт режет их до удара, греет и убирает шипение.
  - `accents/` (ваш ход, правда, блеф, четвёрка, последние карты, победа…), `ui/` (тик, нажатие, реакция) — свой синтез в том же скрипте, без чужих сэмплов; тональность D — как у фоновой музыки.
  - Файлы одного семейства одинаковы по громкости. Громкость, высота и подъём по серии каждого применения — `SfxCue` там, где звук играет: `src/features/sfx/ui_sfx_cues.tres` (кнопки, диалоги), `src/game/scenes/table/table_sfx_cues.tres` (стол), узел `Sfx` в поиске, комнате и итоге.
  - Эффектов на шинах нет: в вебе Godot играет сэмплы мимо них, поэтому эквалайзер и комната запечены в файлы.
  - Послушать и записать весь стол: `tests/e2e/table_sound_demo.gd`.
- Шины `default_bus_layout.tres`: `Music`, `SFX`.

`sfx/contracts/` — «Контракты дня»: `seal` (печать ломается), `stamp` (цель закрыта), `locked` (закрытый сундук), `chest` (открытие). Синтез: `contracts()` в `sfx/build_sfx.py`.
