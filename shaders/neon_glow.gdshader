shader_type canvas_item;
render_mode blend_add;

// Additive glow layer. Ordinary draw calls pass through unchanged; NeonLine halo quads are lit analytically: the
// light of a line segment hovering over the wall is the closed-form integral of point-light falloff 1 / d^2 along
// the segment (after Tim Gott, "Neon Integrals", https://timgott.github.io/neon/).
//
// A halo quad is drawn with its NeonLine.Style's 1x1 float data texture: (core, fade, brightness, half width *
// BAND_SCALE); an alpha below 0.5 marks it as a halo (an ordinary draw call samples an opaque texture). The quad
// covers one segment plus the extent E = half width + reach around it, lengths in units of E. Per vertex:
//   UV.x = (L/2 - x) / E, UV.y = (L/2 + x) / E   x: along the segment from its midpoint, L: its length
//   COLOR.a = 0.5 + 0.5 * y / E                  y: across the segment
// The line light is a band of the given width: inside it the light is at its peak, outside it falls off from the
// band's edge.
//   COLOR.rgb = tint, already scaled by strength
// All three are affine in the position, so interpolation keeps them exact; segment sums equal the polyline's integral.
//
// The light is HDR (far above 1 near the line) and is not clamped here: the viewport renders 2D in HDR and the
// tone mapping pass (neon_tonemap.gdshader) turns the hot core white, as in the article.

const float BAND_SCALE = 0.25; // NeonLine.BAND_SCALE

varying vec4 vertex_color; // fragment COLOR is already multiplied by the texture

void vertex() {
	vertex_color = COLOR;
}

void fragment() {
	vec4 style = texture(TEXTURE, UV);
	if (style.a < 0.5) {
		float z = style.r;
		float fade_start = style.g;
		float brightness = style.b;
		float band = style.a / BAND_SCALE;
		float u1 = UV.x;
		float u2 = UV.y;
		// Across distance from the band's edge.
		float y = max(abs(vertex_color.a * 2.0 - 1.0) - band, 0.0);
		float h = sqrt(y * y + z * z);
		// Integral of z / (t^2 + h^2) over the segment, normalized so an endless line peaks at 1.
		float light = (atan(u1 / h) + atan(u2 / h)) * z / (h * PI);
		float beyond = max(max(-u1, -u2), 0.0);
		// Distance in reach units (the halo beyond the band), for the fade.
		float dist = length(vec2(beyond, y)) / (1.0 - band);
		float fade = 1.0 - smoothstep(fade_start, 1.0, dist);
		COLOR = vec4(vertex_color.rgb * light * brightness * fade, 1.0);
	}
}
