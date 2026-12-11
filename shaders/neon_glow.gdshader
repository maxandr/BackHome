shader_type canvas_item;
render_mode blend_add;

#include "res://shaders/neon_glow.gdshaderinc"

// Additive glow layer. Ordinary draw calls pass through unchanged; NeonLine halo quads are lit analytically, see
// neon_glow.gdshaderinc for the math and the per-vertex encoding.
//
// A halo quad is drawn with its NeonLine.Style's 1x1 float data texture; an alpha below 0.5 marks it as a halo (an
// ordinary draw call samples an opaque texture).

varying vec4 vertex_color; // fragment COLOR is already multiplied by the texture

void vertex() {
	vertex_color = COLOR;
}

void fragment() {
	vec4 style = texture(TEXTURE, UV);
	if (style.a < 0.5) {
		COLOR = vec4(vertex_color.rgb * neon_light(style, UV, vertex_color.a), 1.0);
	}
}
