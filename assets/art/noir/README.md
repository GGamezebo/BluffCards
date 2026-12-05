# Арт «Закрытый клуб» (временный)

Копии из `concept/design/noir-club/art/` (там же описание и скрипт нарезки) для главного меню в стиле noir-club.

- `hero.webp` — шапка главной: трое игроков в полутени.
- `quick_4.webp`, `quick_6.webp` — постеры карточек «4 игрока» и «6 игроков».
- `tournaments_door.webp`, `trophy.webp`, `skyline.webp` — вход в турниры: дама в вуали, кубок, ночной город.
- `deco_frame.svg` — рамка ар-деко (двойная золотая линия со срезанными углами), 9-slice, поля 32.
- `deco_fill.svg` — та же форма залитая белым: фон и маска (`clip_children`) под рамкой, цвет — `self_modulate`.

Портреты игроков — `../portraits/noir_portraits.webp` (атлас 12 × 6 клеток 192 × 240, `cut_portraits.py`).
- `logo_fan.svg` — логотип: веер из трёх карт с пикой (как `.logo-fan` атласа).
