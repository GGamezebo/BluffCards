# Страница на itch.io

https://igorion.itch.io/bluffcards. Вся страница на английском (решение владельца), сама игра пока на русском, и страница об этом говорит.
Загрузка: `butler push <папка сборки без .import> igorion/bluffcards:html5 --userversion <коммит>`.

Картинки: `python concept/store/itch/gen_pictures.py` → `build/itch/`. Сборка: релизный веб-билд (`build/release-src/build/web`), zip с `index.html` в корне.

## Поля
| Поле | Значение |
|---|---|
| Title | BluffCards |
| Project URL | `bluffcards` |
| Short description | An online bluffing card game: lie with style or catch the liar by flipping just one card |
| Classification / Kind | Games / HTML |
| Release status | In development (открытая бета) |
| Pricing | No payments |
| Genre | Card Game |
| Tags | bluffing, card-game, multiplayer, online, casual, noir, art-deco, russian, godot, mobile |
| Embed | Click to launch in fullscreen; 540 × 960; Mobile friendly (Default orientation); Fullscreen button; SharedArrayBuffer выключен |
| Multiplayer | Server-based networked multiplayer, 4–6 игроков |
| Languages | Russian |
| Input | Mouse, Touchscreen |
| Community | Comments |
| AI disclosure | отвечает владелец: честно отметить, как сделаны графика, звук и код |

Тема: фон `#05080a`, панель `#05080a` (края картинок описания в тот же цвет), текст `#f8eed6`, ссылки и кнопки `#d9b366`, шрифт заголовков Georgia-подобный (Playfair Display), баннер `banner.png`, фон `background.png` (по центру, без повтора).

Вёрстка описания для HTML-режима редактора: `description.html`; на месте комментариев `<!-- image: … -->` вставить картинки `build/itch/info-*.jpg`.

## Описание
**Three kings. Do you believe it?**

Low light, green felt, and opponents who lie as well as you do. BluffCards is an online take on the classic game of Cheat (also known as Bluff or I Doubt It), set in a private club of the 1930s. The twist: a challenge flips **just one card**.

### How to play
- **Place cards face down and name a rank.** You can tell the truth. Or not.
- **The next player decides:** add more "of the same" or call the bluff.
- **A challenge flips exactly one card.** Caught lying? You take the whole pile. Told the truth? The doubter takes it.
- **Collect four of a kind and you lose a point.** The fewest penalties wins.

New to the game? Masha teaches you the rules in a one-on-one first match.

### Features
- Quick tables for 4 or 6 players
- Two-stage tournaments: six in the qualifier, four in the final
- Private rooms for friends with a join code
- Reactions, phrases and flying tomatoes instead of chat
- Levels, rewards, daily contracts and leaderboards
- Plays in the browser on phone and desktop, no sign-up needed

When there are not enough people online, bots fill the empty seats. Chips are for play only: they cannot be bought or cashed out.

**Language: the game itself is in Russian for now.**

*This is an open beta. Tell us in the comments what you liked and what broke!*
