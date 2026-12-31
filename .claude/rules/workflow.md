# Workflow (always)
- Docs in Russian; code, identifiers, commits in English.
- Commits: imperative, ≤ 72 chars subject (`Add single-card check resolution`); one logical change per commit, no refactor + feature mix.
- Branches: `main` stable (PR only), `develop` integration; short-lived `feature/…`, `fix/…`, `docs/…`, `chore/…`.
- Web startup size is a priority. Keep optional artwork outside the initial PCK, measure the exported bytes, and use the existing fallback while loading.
- Mobile + Steam + HTML5: touch and KBM/gamepad; platform code only in platform HFSM contexts (`architecture.md`).
- No pay-to-win: cosmetics never touch game rules.
- Finding and fixing bugs: use any tool or approach you judge most effective (code reading, logs, headless tests, temporary debug scripts, screenshots, live runs, subagents, browser, computer use) without asking first; pick by speed and certainty.
- `concept/` = design docs and art, Godot-ignored (`.gdignore`).
- Structural/convention change → update matching rule + doc in same commit; rules ≤ ~50 lines, one concern each; path-scope rules that apply only to some folders.
