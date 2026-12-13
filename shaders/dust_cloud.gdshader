shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert_wrap, specular_disabled;
// Billowing dust for a sandstorm front (the title picture): lumpy spheres
// whose edges thin out, so overlapping ones read as rolling, cauliflower
// billows, not as rocks. Light passes through the thin edges (backlight),
// so against a low sun the billows get glowing rims.

#include "res://shaders/surface_noise.gdshaderinc"

uniform vec3 dust_color : source_color = vec3(0.42, 0.25, 0.16);
uniform vec3 lit_color : source_color = vec3(0.95, 0.55, 0.3);
uniform float density = 0.92;
// How far in from the edge a billow takes to turn solid (0-1 of facing).
uniform float softness = 0.55;
// How much low sun glows through the thin edges.
uniform float backlight = 0.8;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = noise2(wpos.xy * 0.025 + vec2(wpos.z * 0.013, 0.0));
	float streak = noise(vec2(wpos.x * 0.004 + wpos.z * 0.002, wpos.y * 0.05));
	ALBEDO = mix(dust_color, dust_color * 1.35, n) * (0.85 + 0.3 * streak);
	ALPHA = clamp(smoothstep(0.0, softness, facing) * density * (0.75 + 0.45 * n), 0.0, 1.0);
	ROUGHNESS = 1.0;
	BACKLIGHT = lit_color * (1.0 - facing) * backlight;
}
