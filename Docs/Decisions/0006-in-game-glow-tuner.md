# 0006. In-game glow tuner with saved overrides

## Context
Every neon element has its own `NeonLine.Style` preset ([ADR 0005](0005-analytic-neon-glow-shader.md)), a `const`
in its script. Finding good values meant editing a const and restarting the map for each try; glow needs to be
judged by eye, in motion.

## Decision
- Styles are named: elements get theirs from the registry `GlowStyles.style(name, PRESET)`
  ([glow_styles.gd](../../scripts/glow_styles.gd)). The `const` preset stays the default; one shared `Style` per name.
- The `GlowTuner` autoload ([glow_tuner.gd](../../scripts/glow_tuner.gd)) is a drawer on the left of the screen,
  opened by its edge tab or the `toggle_glow_tuner` action (F1). On opening and after a map switch it lists a slider
  per field (`brightness`, `core`, `reach`, `fade`, `width`) of every registered style, plus the tone mapping `exposure`;
  sliders change the styles live (`Style.refresh` updates the shader data, `NeonLine.draw_halo` rebuilds cached halo
  shapes whose reach changed). `brightness`, `core`, `reach` and `exposure` slide logarithmically (every tenfold
  takes the same slider length), so values below 1 are as easy to set as large ones; `fade` and `width` are linear.
- Reset (`GlowStyles.reset`) undoes the changes since the last save: every registered style and the exposure go
  back to their saved values, or to the const preset where nothing was saved.
- Save writes all registered styles and the exposure to `data/glow_styles.cfg`
  (`ConfigFile`, one section per style name, `[tonemap]` for the exposure); styles of maps not loaded keep their
  saved values. On first use the registry loads the file, and saved values override the const presets.
- `GlowStyles` is an autoload (no static state, so Godot frees the registry at exit). It owns the tone mapping material shared by all maps (`tonemap_material()`, `exposure()` / `set_exposure`, default
  `NeonLine.EXPOSURE`), which maps pass to `NeonLine.add_glow`. A style registers when the first instance using it is created, so the tuner lists the styles of the elements created so far.

## Consequences
- A saved value wins over its const: after saving, the const is only the fallback. To return to a const, delete its
  keys (or the whole file).
- Saving writes into `res://`, which works when the game runs from the editor or the project folder; an exported
  build cannot save (the panel shows the error).
- The panel lists only styles whose scripts are loaded; a style shared by several maps (e.g. `player`) appears on
  each.
- `CRESCENT_STRENGTH` and colors are not in the panel; they stay plain consts.

## Status
Accepted and implemented.

## Rejected
- Rewriting the const presets in the scripts on Save: fragile text editing of code.
- Saving to `user://`: the tuned values would not live in the project and its history.
