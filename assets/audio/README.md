# Звук

- `music/placeholder_bakara.mp3` — Chris Joss «Bakara», **временная** фоновая музыка (зациклена, узел `Music` в `src/game/scenes/app_root/root.tscn`). Лицензии нет: в релиз не идёт. До релиза — своя музыка в том же стиле (задача в `.claude/roadmap/i3-final-ui.md`).
- `sfx/*.wav` — UI sounds: `tap` (обычная кнопка), `chip` (главное действие), `tick` (вкладки, фишки рангов), `card` (карта в руке), `sheet` (диалог). Свои, синтезированы `sfx/generate_sfx.py` (только stdlib), лицензия не нужна. Громкость и высота — там, где звук играет (`src/features/sfx/ui_sfx_cues.tres`, узел `CardSound` руки).
- Шины `default_bus_layout.tres`: `Music`, `SFX`.
