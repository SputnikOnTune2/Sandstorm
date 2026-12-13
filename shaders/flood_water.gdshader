shader_type spatial;
render_mode cull_disabled;
// The Spillway's flood (mission_spillway.gd): muddy brown-grey water that
// pours over the crest of the wave and down its face, churning white foam
// at the crest and the toe, foam streaks down the face and drifting
// foam rafts and silt swirls on the water behind.
//
// The mesh carries:
//   UV.x = metres across.
//   UV.y = metres along the profile, from the toe up the face and back.
//   COLOR.r = 1 on the front face, 0 on the water behind.
//   COLOR.g = 1 at the crest.
//   COLOR.b = 1 in the middle, falling to 0 at the tapered ends.
// The torrent around a caught car uses r = g = 0, b = 1.
// The pattern scrolls towards the front (lower UV.y), so the water seems to
// rush over the crest while the mesh itself moves along the riverbed.

#include "res://shaders/surface_noise.gdshaderinc"

uniform vec3 water : source_color = vec3(0.34, 0.35, 0.31);
uniform vec3 silt : source_color = vec3(0.42, 0.35, 0.25);
uniform vec3 foam : source_color = vec3(0.86, 0.88, 0.84);
uniform float flow_speed = 9.0;      // metres a second over the crest
uniform float swell = 1.0;           // height of the moving swells, metres
// Added to UV: the torrent quad follows the car, so it sets this to keep the
// water's pattern fixed to the riverbed (then flowing on top of that).
uniform vec2 offset = vec2(0.0);

varying vec3 local;
varying vec4 tag;

void vertex() {
	float t = TIME;
	float a = UV.x + offset.x;
	float along = UV.y + offset.y;
	float face = COLOR.r;
	float mid = COLOR.b;
	// Rolling swells on the water behind, travelling with the flow, and
	// a front that bulges and lags along its width.
	float roll = noise(vec2(a * 0.05, along * 0.08 + t * 0.6)) - 0.5;
	float chop = noise(vec2(a * 0.25 + 7.0, along * 0.3 + t * 1.7)) - 0.5;
	VERTEX.y += (roll * 1.6 + chop * 0.5) * swell * mid * (1.0 - face * 0.6);
	// Along its width the wave rises and sags and the front bulges ahead
	// or lags, so its top edge isn't a ruler line.
	float rise = noise(vec2(a * 0.025 + 3.0, t * 0.25)) - 0.5;
	VERTEX.y *= 1.0 + rise * 0.45 * mid;
	VERTEX.z += (noise(vec2(a * 0.03, t * 0.35)) - 0.5) * 5.0 * mid * (face + (1.0 - face) * smoothstep(20.0, 8.0, VERTEX.z));
	local = vec3(a, along, VERTEX.y);
	tag = COLOR;
}

void fragment() {
	float face = tag.r;
	float crest = tag.g;
	float t = TIME;
	vec2 q = vec2(local.x, local.y + t * flow_speed);
	float mpp = max(sqrt(length(dFdx(local.xy)) * length(dFdy(local.xy))), 1e-4);
	float fine = detail(0.3, mpp);
	float mid = detail(2.0, mpp);

	// Body: grey-green water with brown silt swirls.
	float swirl = noise2(vec2(q.x * 0.04 + noise(q * 0.02) * 2.0, q.y * 0.025));
	vec3 col = mix(water, silt, smoothstep(0.35, 0.8, swirl) * 0.7);
	// The face is thin water over the curl: a touch lighter and greener up top.
	col = mix(col, water * 1.25 + vec3(0.0, 0.03, 0.02), face * smoothstep(5.0, 11.0, local.z) * 0.5);

	// Foam streaks down the face, stretched along the flow.
	float streak = noise(vec2(q.x * 0.6, q.y * 0.07)) * 0.7 + noise(vec2(q.x * 1.7, q.y * 0.2)) * 0.3;
	float f = face * smoothstep(0.6, 0.78, streak) * mix(0.4, 1.0, mid) * 0.85;
	// The underside of the curling lip is in its own shadow.
	col *= 1.0 - face * smoothstep(8.0, 10.0, local.z) * (1.0 - smoothstep(10.5, 11.8, local.z)) * 0.45;
	// The crest: a ragged white band of breaking water.
	float rag = noise2(vec2(q.x * 0.35, q.y * 0.25));
	f = max(f, crest * smoothstep(0.25, 0.6, rag + crest * 0.3));
	// The toe: churning white where the wave hits the ground.
	f = max(f, face * smoothstep(3.5, 0.5, local.z) * smoothstep(0.2, 0.5, rag));
	// Behind: drifting foam rafts, broken up by cells, and lines along the flow.
	vec4 c = cells(q * vec2(0.12, 0.06));
	float raft = smoothstep(0.58, 0.8, noise2(q * vec2(0.05, 0.025) + 13.0)) * smoothstep(0.04, 0.2, c.x);
	float lines = smoothstep(0.75, 0.9, noise(vec2(q.x * 0.9, q.y * 0.12) + 31.0)) * 0.45;
	f = max(f, (1.0 - face) * max(raft * 0.85, lines * mid));
	// Bubbles and specks so the foam doesn't look painted on.
	f *= 0.8 + 0.4 * noise(q * 3.0) * fine + 0.2 * (1.0 - fine);
	f = clamp(f, 0.0, 1.0);

	col = mix(col, foam, f);
	ALBEDO = col;
	ROUGHNESS = mix(0.5, 0.85, f);
	SPECULAR = 0.25;
	float h = (noise(q * vec2(0.8, 0.5)) - 0.5) * 0.08 * mid
		+ (noise(q * 4.0) - 0.5) * 0.02 * fine + f * 0.06;
	NORMAL = bump_normal(VERTEX, NORMAL, h);
}
