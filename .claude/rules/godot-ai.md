# Godot AI MCP (editor bridge)
`godot-ai` MCP (addon `addons/godot_ai`, registered with `claude mcp add --scope local`) drives the open Godot editor: scene tree, editor/game errors, run scene, screenshots.
One shared server serves every open editor (GoofyBalls and others may be open at the same time); each editor is a session `<project-slug>@<hex>`.
- First call in a session: `session_list` → take the session whose `project_path` is this repo (`bluffcards@…`).
- Pass that exact `session_id` on every tool call. Never rely on `session_activate` / the active session: it is global, other agents switch it.
- No `bluffcards@…` session listed → BluffCards editor is closed or on another version: say so, don't fall back to another project's editor.
- Edits through the editor land in open, unsaved scenes; before editing a `.tscn` on disk check the editor doesn't hold it modified (or edit through the bridge and save there).
