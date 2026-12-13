shader_type spatial;
// The open ground around the road (World.add_ground), painted in world space:
// broad light and dark patches, wind ripples, gravel, scrub and stones.
// Detail fades with distance, so far away only the broad patches remain and
// the ground meets the horizon silhouettes and the dust fog cleanly.

#include "res://shaders/surface_noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.79, 0.65, 0.42);
// 0 sand, 1 rubble (dead city), 2 glass plain, 3 slag, 4 river silt
uniform int style = 0;
uniform float roughness = 1.0;
uniform float bump = 1.0;
// Wind direction for the ripples (xz).
uniform vec2 wind = vec2(0.8, 0.6);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	// Metres per pixel (geometric mean of the two screen directions, so a
	// grazing view still keeps detail across the road).
	float mpp = max(sqrt(length(dFdx(p)) * length(dFdy(p))), 1e-4);
	float fine = detail(0.1, mpp);
	float mid = detail(0.6, mpp);

	vec3 col = base_color;
	float h = 0.0;
	float rough = roughness;
	float spec = 0.25;
	vec3 emit = vec3(0.0);
	vec3 facet = vec3(0.0);

	// Broad patches: big pale and dark areas, then smaller blotches.
	float big = noise2(p * 0.006);
	float blot = noise2(p * 0.035 + 21.0);
	col *= 0.84 + 0.22 * big + 0.12 * (blot - 0.5) * 2.0 * detail(3.0, mpp);
	float grain = hash(floor(p * 14.0));
	col *= 1.0 + (grain - 0.5) * 0.08 * fine;

	vec2 wd = normalize(wind);
	vec2 across = vec2(-wd.y, wd.x);

	if (style == 0 || style == 4) {
		// Wind ripples, only where the sand is loose (patchy), bending a little.
		float loose = smoothstep(0.4, 0.65, noise2(p * 0.02 + 3.0));
		float phase = dot(p, wd) * 2.6 + noise(p * 0.15) * 6.0 + noise(p * 0.6) * 1.2;
		float ripple = sin(phase);
		// Ripples are sharp-crested: steep lee side.
		float rh = pow(ripple * 0.5 + 0.5, 1.6);
		float rip = rh * loose * mid;
		h += rip * 0.025;
		col *= 1.0 + (rh - 0.5) * 0.12 * loose * mid;
		// Gravel pans: darker, speckled stones.
		float pan = smoothstep(0.55, 0.7, noise2(p * 0.03 + 40.0)) * (1.0 - loose);
		vec4 c = cells(p * 3.2);
		float stone = step(0.55, c.y) * (1.0 - smoothstep(0.07, 0.15, length(c.zw))) * pan * fine;
		col = mix(col, col * 0.86, pan * 0.6);
		col = mix(col, base_color * (0.45 + 0.4 * hash(vec2(c.y, 2.0))), stone);
		h += stone * 0.02;
		// Scrub: dry dark tufts, alone or in little groups.
		vec4 s = cells(p * 0.35 + 7.0);
		float tuft_r = 0.35 + s.y * 0.5;
		float tuft_d = length(s.zw) * (1.0 / 0.35) + (noise(p * 6.0) - 0.5) * 0.35;
		float tuft = step(0.86, s.y) * (1.0 - smoothstep(tuft_r * 0.6, tuft_r, tuft_d)) * detail(0.3, mpp);
		col = mix(col, vec3(0.28, 0.24, 0.16), tuft * 0.75);
		h += tuft * 0.06;
		// Rocks: rare, bigger, dark.
		vec4 r = cells(p * 0.12 + 1.0);
		float rock_d = length(r.zw) * (1.0 / 0.12);
		float rock = step(0.94, r.y) * (1.0 - smoothstep(0.6, 0.9, rock_d + noise(p * 2.5) * 0.3)) * detail(0.5, mpp);
		col = mix(col, base_color * 0.55, rock);
		h += rock * 0.12 * (1.0 - rock_d);
		if (style == 4) {
			// River silt: dried mud plates, damp dark hollows.
			vec4 m = cells(p * 0.7);
			float crack = (1.0 - smoothstep(0.0, 0.035 + mpp * 0.2, m.x)) * mid;
			float damp = smoothstep(0.55, 0.75, noise2(p * 0.025 + 60.0));
			col = mix(col, col * 0.7, damp);
			rough = mix(rough, 0.55, damp);
			col = mix(col, base_color * 0.55, crack * (1.0 - damp));
			h -= crack * 0.02;
		}
	} else if (style == 1) {
		// Rubble: cracked concrete slabs, dust, chunks of debris.
		vec4 slab = cells(p * 0.16);
		float seam = (1.0 - smoothstep(0.0, 0.04 + mpp * 0.12, slab.x)) * mid;
		col *= 0.88 + slab.y * 0.24;
		col = mix(col, col * 0.45, seam);
		h -= seam * 0.03;
		vec4 c = cells(p * 1.8);
		float chunk = step(0.7, c.y) * (1.0 - smoothstep(0.12, 0.22, length(c.zw))) * fine;
		col = mix(col, base_color * (0.6 + 0.7 * hash(vec2(c.y, 4.0))), chunk);
		h += chunk * 0.04;
		float dust = smoothstep(0.5, 0.75, noise2(p * 0.04 + 8.0));
		col = mix(col, base_color * 1.35, dust * 0.5);
	} else if (style == 2) {
		// Glass plain: sand fused into sheets, cracked, glittering.
		vec4 c = cells(p * 0.12);
		float seam = (1.0 - smoothstep(0.0, 0.04 + mpp * 0.1, c.x)) * mid;
		float sheet = step(0.45, c.y) * smoothstep(0.05, 0.2, c.x);
		col = mix(col, col * vec3(0.92, 1.0, 1.05) * 1.06, sheet * 0.6);
		rough = mix(rough, 0.25, sheet);
		spec = mix(spec, 0.65, sheet);
		col = mix(col, vec3(0.86, 0.96, 1.0), seam * 0.5);
		h += seam * 0.02;
		vec4 s = cells(p * 2.2);
		float shard = step(0.9, s.y) * (1.0 - smoothstep(0.1, 0.2, length(s.zw))) * fine;
		vec2 tilt = hash2(vec2(s.y * 57.0, 1.0)) - 0.5;
		facet = vec3(tilt.x, 0.0, tilt.y) * 1.1 * shard;
		col = mix(col, vec3(0.82, 0.95, 1.0), shard * 0.7);
		rough = mix(rough, 0.04, shard);
		spec = mix(spec, 1.0, shard);
		emit += vec3(0.5, 0.85, 1.0) * shard * 0.06;
	} else {
		// Slag: black crust, cold flows, a few embers.
		vec4 c = cells(p * 0.25);
		float edge = (1.0 - smoothstep(0.0, 0.06 + mpp * 0.15, c.x)) * mid;
		col *= 0.8 + c.y * 0.45;
		col = mix(col, col * 1.6, edge * 0.5);
		h += edge * 0.04;
		float flow = sin(dot(p, across) * 0.9 + noise(p * 0.05) * 9.0) * 0.5 + 0.5;
		col *= 0.92 + flow * 0.16 * mid;
		vec4 e = cells(p * 0.9 + 5.0);
		float ember = step(0.965, e.y) * (1.0 - smoothstep(0.05, 0.14, length(e.zw)));
		float flicker = 0.55 + 0.45 * sin(TIME * (1.2 + e.y * 2.0) + e.y * 50.0);
		emit += vec3(1.0, 0.36, 0.07) * ember * flicker * 1.4 * detail(0.15, mpp);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	SPECULAR = spec;
	EMISSION = emit;
	vec3 n = bump_normal(VERTEX, NORMAL, h * bump * detail(0.3, mpp));
	if (length(facet) > 0.0) {
		n = normalize(n + (VIEW_MATRIX * vec4(facet, 0.0)).xyz);
	}
	NORMAL = n;
}
