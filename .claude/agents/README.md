# Субагенты проекта (`.claude/agents/`)

Каждый агент — файл `<имя>.md` в формате Claude Code: frontmatter (`name`, `description`, `tools`, `model`, `effort`) и системный промпт.
У этого README нет поля `name`, поэтому Claude Code пропускает его как документацию.

Принципы (полностью — `.claude/rules/agents.md`):
- **Одна маленькая конкретная задача** с понятным входом и ответом. Широкая роль вроде «разработчик игры» — не агент.
- **Модель и effort под задачу:** механическое и детерминированное → `haiku` + `low`; поиск, пересказ, простые правки → `sonnet` + `medium`; проектирование, ревью, сложные баги → `opus` + `high`.
- **Детерминированное — через утилиту.** Агент вызывает Python-утилиту из `.claude/utils/` и читает её `--json`. Подходящей нет — сначала пишет её туда, потом вызывает. Утилитой может пользоваться и человек.
- **Ответ — вызывающему**, коротко: результат, пути, прошло / не прошло.

## Список
| Агент | Задача | model / effort | Утилиты |
|---|---|---|---|
| — | пока нет | | |

## Пример файла
Такого агента пока нет — это образец формы.

```markdown
---
name: client-tests
description: Run the Godot client test suite and report failing cases. Use after GDScript or scene changes.
tools: PowerShell, Read
model: haiku
effort: low
---
Run `python .claude/utils/run_client_tests.py --json` from the project root.
Reply in at most 10 lines: total / passed / failed, then each failing case as `file:line — message`.
Do not edit any files.
```
