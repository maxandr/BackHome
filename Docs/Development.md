# Development and verification

## Godot

- Engine: Godot 4.7 (installed 4.7.2), Mobile renderer, D3D12 on Windows; settings in [project.godot](../project.godot).
- Executable (not on PATH): `D:\Engines\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe`; use the
  `_console.exe` next to it from scripts and the terminal, it prints to stdout.
- Open the project in the Godot editor (or Rider with the Godot plugin) and run it with F5. There is no build
  step, linter or test suite.
- From the terminal (PowerShell):

```
$godot = "D:\Engines\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"
& $godot --path .                     # run the game
& $godot --path . --headless --quit   # check that scripts load
```

## AI agents

- Shared rules for Claude Code and Codex: [AGENTS.md](../AGENTS.md).
- Claude Code subagents live in [.claude/agents/](../.claude/agents/): `godot-coder` (Sonnet executor) and
  `godot-reviewer` (Opus, read-only). When the main session delegates to them is defined in
  [CLAUDE.md](../CLAUDE.md#team-workflow-claude-code-only). The `game-architect` skill is in
  [.claude/skills/](../.claude/skills/game-architect/SKILL.md).

## Verification

- After every code change run the headless load check above; it must print no `SCRIPT ERROR` / parse errors.
- Gameplay check (F5): the orb moves with WASD / arrows (and a gamepad, if connected) and stays on screen; it
  auto-fires at the nearest snake; hit snakes flash and lose tail segments, short ones die with a ring and shake;
  touching a snake costs a life and the orb blinks; at zero lives GAME OVER shows the score and R / Enter / Space /
  click restarts with full lives.
  Snakes get more numerous, faster and longer over about a minute.
- Visuals and feel (glow, shake, tuning) need a manual look; say so in the report.

## Documentation check

Every `.gd` script and `.tscn` scene in the project (outside `.godot/`) must be linked from a document reachable
from [ProjectMap](ProjectMap.md) — normally its row in a [catalog](ProjectMap.md#catalogs). After adding, moving or
removing such files, or changing the docs' structure, run:

```
& $godot --path . --headless --script res://tools/verify_project_docs.gd
```

It reports broken file links, missing `#sections` and files without a catalog entry, and exits with code 1 if
anything is wrong.
