# 0005. Analytic neon glow in a shader

## Context
Neon halos were drawn as three stacked filled strokes of growing width on an additive layer. A closed line's
stroke outline has holes that `draw_colored_polygon` cannot draw, so they were cut out by halving polygons; the
result still had visible steps between the strokes. Tim Gott's "Neon Integrals" (https://timgott.github.io/neon/)
shows that the light of a line segment hovering over a wall, with point-light falloff 1 / d², has a closed form.

## Decision
- Maps set up their glow with `NeonLine.add_glow(root, draw_glow, tonemap)` (`tonemap` is the shared material of `GlowStyles`): it turns on HDR 2D for the viewport
  (`use_hdr_2d`), adds the glow layer with [neon_glow.gdshader](../../shaders/neon_glow.gdshader) (`blend_add`) and
  a full-screen tone mapping pass ([neon_tonemap.gdshader](../../shaders/neon_tonemap.gdshader), exposure
  `1 - exp(-k x)` as in the article) on CanvasLayer `NeonLine.TONEMAP_LAYER`. Plain draw calls on the glow layer
  pass through, so circles and lines keep working as with the old additive `CanvasItemMaterial`.
- Halo light is HDR and unclamped; the tone mapping saturates a strong color channel and spills it into the others,
  so a line's core turns white and its halo keeps the color. Neon lines are drawn only as this light, with no
  solid stroke on top (`NeonLine.tube` / `stroke` were removed).
- Every element glows with its own `NeonLine.Style`, built from a preset dictionary kept as a `const` next to the
  element's other tuning (`{"brightness": 4.0, "core": 1.5, "reach": 60.0}`, optional `"fade"`): `brightness` is
  the HDR light over a long line, `core` (px) the light's height over the wall (thinner, sharper core when
  smaller), `reach` (px) how far the halo goes, `fade` where it starts fading out. A style carries itself to the
  shader as a 1x1 float texture `(core, fade, brightness, band)` with alpha below 0.5, which also marks the draw call
  as a halo (ordinary draw calls sample an opaque texture). A float texture is not sRGB-converted, so the values arrive
  exactly; a uniform could not differ per draw call on one layer.
- `NeonLine.halo` draws one quad per segment, reaching the style's extent around it. Its UVs and vertex alpha carry the
  pixel's coordinates relative to the segment (in extent units); the shader evaluates the integral there. Light
  adds, so the quads of a polyline sum to the polyline's glow without seams at joints or corners. `strength` scales
  the vertex color for fading and dimming.
- A style's optional `width` (px) makes the line light a band: inside it the light is at its peak, outside it
  falls off from the band's edge. Quads reach the extent `width / 2 + reach`; the shader gets lengths in extent units
  and the half width in the data texture's alpha (scaled by `BAND_SCALE` to stay below the 0.5 halo marker). The band
  only widens across a segment, so sharp outer corners of wide lines show a notch.
- Global tuning: only `exposure` in the tone mapping shader.
- Later the styles became named and tunable in the game, with saved overrides
  ([ADR 0006](0006-in-game-glow-tuner.md)).

## Consequences
- The halo needs no polygon clipping; shapes are cheap to build and still cached for static lines.
- The tone mapping applies to the whole map, solid shapes included; HUD CanvasLayers must sit above
  `TONEMAP_LAYER` to keep their colors.
- `use_hdr_2d` is set on the root viewport and stays on after switching maps; maps without `add_glow` render the
  same colors, only without tone mapping.
- Halos are wide (`reach`), so many overlapping halo quads cost fill rate.
- A halo drawn on a layer without the glow material shows nothing (the style texture is transparent).
- The glow layer's `modulate` alpha must stay 1: the vertex alpha of halo quads is data, not opacity.

## Status
Accepted and implemented in the arena (everything is light: grid, player, darts, bullets, particles, rings) and
the family walk (trees, ground, moon, characters).

## Rejected
- A full-screen pass summing every segment per pixel (as in the article's demos): cost grows with pixels × segments.
- Blur of an off-screen layer: needs viewports and extra passes, and gives a less defined tube.
