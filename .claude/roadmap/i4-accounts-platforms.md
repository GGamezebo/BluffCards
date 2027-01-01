# И4. Аккаунты и платформы

Статус: каркас платформ готов, остальное впереди · [план разработки](roadmap.md)

## Задачи
- ✅ Каркас платформ: ветка HFSM, пресет и сборка на каждую (сайт, itch.io, Яндекс Игры, VK, Telegram, APK, Google Play, RuStore, iOS, Windows, Steam); первая загрузка веба 46 → 15 МБ gzip. Правило — `.claude/rules/platforms.md`. План — [platforms](../plans/platforms/README.md).
- Собрать впервые: Google Play и RuStore (ключ подписи, для AAB — Gradle-шаблон), iOS (Apple Team ID и Mac).
- Вход и привязка: Google (Android), Telegram, Apple (вместе с iOS). Восстановление сессии, гость → аккаунт без потери прогресса.
- Платформенные контексты HFSM: Android (Google Play / RuStore), Web (Яндекс Игры: SDK, вход, сохранение).
- Ссылки-приглашения: страница `/r/<код>`, Android App Links и Play Install Referrer, системное «поделиться».
- **Готово, когда:** приглашение по ссылке приводит друга за стол на Android и в вебе.
