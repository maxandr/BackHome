shader_type canvas_item;

// Full-screen tone mapping for an HDR 2D viewport (after Tim Gott, "Neon Integrals"): exposure 1 - exp(-k x)
// per channel. Strong colored light saturates its own channel first and then spills into the others, so the core
// of a neon line turns white while its halo keeps the color. Values stay linear; the engine converts to sRGB.

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform float exposure = 1.6;    // Set from NeonLine.EXPOSURE or the glow tuner.

void fragment() {
	vec3 light = texture(screen_texture, SCREEN_UV).rgb;
	COLOR = vec4(1.0 - exp(-light * exposure), 1.0);
}
