# BackHome — agent instructions

## Shared project context

- These are the shared instructions for Claude Code and Codex. Start navigation at [Project map](Docs/ProjectMap.md); read only the documents and code relevant to the task.
- Keep this file focused on rules. System details belong in [Docs/Architecture.md](Docs/Architecture.md), [Docs/Development.md](Docs/Development.md) and [Docs/Decisions/](Docs/Decisions/).
- Read the relevant documentation, decisions and the affected code before changing a system. Verify documentation against the current implementation.

## User preferences

- Respond in Russian. Write code, identifiers, comments and commit messages in English.
- Never commit or push unless the user explicitly requests it. When requested, use `main` and `git push origin main` unless the user specifies another branch. Leave other changes in the working tree untouched.

## Project rules

- Godot 4.7 project (Mobile renderer, GDScript); the editor version and path are in [Development](Docs/Development.md#godot). Edit [project.godot](project.godot) through the editor when possible; `.godot/` and `.idea/` are generated and never committed.
- Keep each script's `.gd.uid` file next to it: move and rename scripts together with their `.uid` files, preferably through the Godot editor. Let Godot create `.uid` and `.import` files for new files.
- Gameplay is built and drawn in code by the root script, with entities as plain data classes ([ADR 0001](Docs/Decisions/0001-code-drawn-single-script-arena.md)). Do not add nodes or scenes per entity without a new decision.
- Input goes through Input Map actions: buttons through `_unhandled_input` / `event.is_action_pressed`, only continuous values (movement) may be read every frame through `Input.get_vector` / `Input.is_action_pressed`. No hard-coded keys in gameplay code ([ADR 0002](Docs/Decisions/0002-input-map-actions.md)).
- Tuning values (speeds, radii, colors, intervals) are named `const`s at the top of the script, not magic numbers in the code.
- Indentation is tabs, as in the existing GDScript. Use static typing (`:=`, typed arrays, return types).

## Code principles

These apply to every change, not only to architecture work. The full version with examples is in
[.claude/skills/game-architect/SKILL.md](.claude/skills/game-architect/SKILL.md); read it when designing a system.

- **Single responsibility.** One reason to change per function and per script. A function that computes damage, spawns particles and updates the HUD is three functions.
- **Open for extension.** A new kind of enemy, bullet or effect is new data or a new class, not another `match` / `if` on a type in existing functions.
- **Substitutable.** A subclass or another implementation works wherever the base is used, without `is` checks.
- **Narrow dependencies, passed in.** A system extracted into its own script gets what it needs as arguments (`player_pos`, `viewport_rect`), and does not reach back into the root script or search the tree with `get_node` / `find_child`.
- **No duplication (DRY).** Search for an existing function before writing one; repeated logic goes into a shared function or script, repeated numbers into a `const`. Copy-paste is a defect fixed in the same change.
- **Composition over inheritance.** Inherit only for a true "is a"; otherwise combine data and small helpers.
- **No over-engineering (YAGNI).** A new script, base class or abstraction needs a reason: several implementations, a second user, or a file that no longer reads well. Not one per function.
- **Keep systems modular.** Sections of the root script stay separated by `# --- Name ---` headers; when one outgrows the file it moves to `scripts/` and the root keeps the frame flow ([Architecture](Docs/Architecture.md#modules)).

## Verification and tools

- Godot is not on PATH; use the executable from [Development](Docs/Development.md#godot). Check that scripts load with `--headless --quit` after every code change.
- Do not close the user's editor or overwrite their unsaved editor changes.
- Run relevant gameplay checks for the change. State clearly what was verified and what still needs a manual check (anything visual or about feel).

## Documentation maintenance

- When a change alters behavior, configuration, assets, commands or verification, update the affected documentation in the same change. Fix stale descriptions you find along the way.
- One home per fact: system boundaries, behavior and dependencies in [Architecture](Docs/Architecture.md), tools and workflows in [Development](Docs/Development.md), significant decisions in a new ADR in [Docs/Decisions/](Docs/Decisions/).
- A new system or entry-point script gets a row in [ProjectMap](Docs/ProjectMap.md). Keep ProjectMap a short router.
- Every new, moved or removed script, scene or tool gets its catalog entry in the same change: [Runtime](Docs/Reference/Runtime.md), [Scenes and assets](Docs/Reference/Assets.md) or [Tools](Docs/Reference/Tools.md).
- Use relative Markdown links with file extensions. Keep historical ADRs; mark superseded ones with a link to the replacement.
- After adding files or changing the docs' structure, run the documentation check ([tools/verify_project_docs.gd](tools/verify_project_docs.gd)); see [Documentation check](Docs/Development.md#documentation-check).
