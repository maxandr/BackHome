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
& $godot --path . res://emotion_lab.tscn   # run the emotion lab
& $godot --path . res://family_walk.tscn   # run the family walk cartoon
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
- Gameplay check (F5): the player ring moves with WASD / arrows (and a gamepad, if connected) with no walls: the camera follows it
  and the grid scrolls past; it
  auto-fires at the nearest enemy; a hit dart flashes, three hits kill it with a burst, ring and shake;
  touching an enemy breaks the outermost gear layer (a life only with no layers) and the player blinks; Q / LB sheds a layer; Shift / RB dashes forward along the nose, and a dart rammed by the dash flashes and loses 2 of its 3 hp (a second ram or a bullet finishes it) without hurting the player; at zero lives GAME OVER shows the score and R / Enter / Space /
  click restarts with full lives.
  Darts get more numerous and faster over about a minute. From the start lime spinning wireframe cubes also appear among the darts: they fly slowly and straight at the player (a sidestep dodges them), flash on a hit and take 5 hits to kill.
- Map switch check: numpad 1 opens the arena, numpad 2 the emotion lab, numpad 3 the family walk, numpad 4 the neon
  tunnel, numpad 5 the ship gallery, from any map.
- Ship gallery check (`ship_gallery.tscn`, numpad 5): three rows of labeled neon ships (A1–A6, B1–B6, C1–C3), each with the
  player's ring, bobbing, with flickering orange exhaust; nothing hides under the top-right debug readout.
- Neon tunnel check (`neon_tunnel.tscn`, numpad 4): the grid tunnel flies toward the camera without seams and
  winds left, right, up and down, the view banking into turns; colors flow along it, wireframe solids tumble past and sparks streak by; WASD steers the view. Frames: `& $godot --path .
  res://neon_tunnel.tscn --write-movie <dir>/f.png --fixed-fps 10 --quit-after 60`.
- Emotion lab check (`emotion_lab.tscn`, F6): only the ring is on screen, zoomed in; it starts as the plain ring (1);
  2 / 3 / 4 switch fear / joy / anger with a short cross-fade; the ring moves with WASD.
- Family walk check (`family_walk.tscn`, numpad 3): fades in, the family walks (no arms), the child stops at
  about 7 s and sees the ball game, begs its mother with hops, both parents nod (bases stay, tops bend three times), the child turns yellow
  and joins the game; no faces, bubbles or hearts anywhere; at 28 s it fades out and replays; R / Enter / Space replays at once. Frames can
  be rendered without a window watching: `& $godot --path . res://family_walk.tscn --write-movie <dir>/f.png
  --fixed-fps 10 --quit-after 290`.
- Glow tuner check: F1 or the tab at the left edge slides the panel in and out on any map; sliders change the glow
  at once (including `width`); Reset brings back the values of the last save; Save writes `data/glow_styles.cfg`, and the values are back after restarting the game.
- Debug controls check: on any map the top-right readout shows speed, zoom and FPS; the mouse wheel speeds the game up
  and slows it down, a wheel click sets speed 1; Shift + wheel zooms in and out about the screen center (HUD stays put),
  Shift + wheel click sets zoom 1. In the arena, zoomed out, the grid still fills the screen, darts still appear
  beyond the screen edge and the camera keeps following the ring.
- Cheats check: on any map F3 or the tab at the right edge (below the readout) slides the cheats drawer in and out;
  in the arena F2 or the checkbox turns “Player never fires” on (row and tab highlighted, also with the drawer
  closed) and the ring stops firing; F2 again brings firing back.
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
