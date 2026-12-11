shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#include "res://shaders/neon_glow.gdshaderinc"

// The 3D counterpart of neon_glow.gdshader (the halo branch): the same analytic light of a line segment hovering over
// the ground, see neon_glow.gdshaderinc for the math and the per-vertex encoding (UV, COLOR.a = across coordinate,
// COLOR.rgb = tint). The difference: WorldGlow quads carry the NeonLine.Style per vertex in CUSTOM0 instead of in a
// data texture, as NeonLine.Style.data_color() builds it.
//
// The light is HDR and written unclamped (the viewport renders in HDR with a linear WorldEnvironment tone map); the
// 2D tone mapping pass (neon_tonemap.gdshader) on top turns the hot core white.

varying vec4 vertex_color;
varying vec4 style_data;

// The 2D canvas takes vertex colors as sRGB and lights in linear; a mesh's COLOR is raw, so convert the tint to
// match the 2D look. The alpha (the across coordinate) stays as it is.
vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / vec3(1.055), vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	vertex_color = vec4(srgb_to_linear(COLOR.rgb), COLOR.a);
	style_data = CUSTOM0;
}

void fragment() {
	ALBEDO = vertex_color.rgb * neon_light(style_data, UV, vertex_color.a);
}
