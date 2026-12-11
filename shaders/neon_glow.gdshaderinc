// Shared halo math of neon_glow.gdshader (2D) and neon_glow_3d.gdshader (3D).
//
// The light of a line segment hovering over the wall is the closed-form integral of point-light falloff 1 / d^2 along
// the segment (after Tim Gott, "Neon Integrals", https://timgott.github.io/neon/).
//
// A halo quad carries its NeonLine.Style as (core, fade, brightness, half width * BAND_SCALE): in a 1x1 float data
// texture in 2D, per vertex in CUSTOM0 in 3D. The quad covers one segment plus the extent E = half width + reach
// around it, lengths in units of E. Per vertex:
//   UV.x = (L/2 - x) / E, UV.y = (L/2 + x) / E   x: along the segment from its midpoint, L: its length
//   COLOR.a = 0.5 + 0.5 * y / E                  y: across the segment
// The line light is a band of the given width: inside it the light is at its peak, outside it falls off from the
// band's edge.
//   COLOR.rgb = tint, already scaled by strength
// All three are affine in the position, so interpolation keeps them exact; segment sums equal the polyline's integral.
//
// The light is HDR (far above 1 near the line) and is not clamped: the viewport renders in HDR and the tone mapping
// pass (neon_tonemap.gdshader) turns the hot core white, as in the article.

const float BAND_SCALE = 0.25; // NeonLine.BAND_SCALE

// Brightness of the halo at a fragment: `style` is (core, fade, brightness, half width * BAND_SCALE), `uv` the
// along-segment coordinates, `across` the 0..1 across coordinate (COLOR.a). Multiply the tint by it.
float neon_light(vec4 style, vec2 uv, float across) {
	float z = style.r;
	float fade_start = style.g;
	float brightness = style.b;
	float band = style.a / BAND_SCALE;
	float u1 = uv.x;
	float u2 = uv.y;
	// Across distance from the band's edge.
	float y = max(abs(across * 2.0 - 1.0) - band, 0.0);
	float h = sqrt(y * y + z * z);
	// Integral of z / (t^2 + h^2) over the segment, normalized so an endless line peaks at 1.
	float light = (atan(u1 / h) + atan(u2 / h)) * z / (h * PI);
	float beyond = max(max(-u1, -u2), 0.0);
	// Distance in reach units (the halo beyond the band), for the fade.
	float dist = length(vec2(beyond, y)) / (1.0 - band);
	float fade = 1.0 - smoothstep(fade_start, 1.0, dist);
	return light * brightness * fade;
}
