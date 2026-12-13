shader_type spatial;
render_mode cull_disabled;
// The road surface (Track._build_road): one material per section.
// UV = (metres right of the centre line, metres along the track), UV2.x = half
// the road's width there. Everything is painted here, no textures:
// worn wheel paths, cracks, patches, potholes, oil stains, washboard, pebbles,
// salt ridges, glass glitter, slag embers, mud puddles, and sand blown in from
// the edges in the ground's colour (the global `ground_tint`, set by World).

#include "res://shaders/surface_noise.gdshaderinc"

global uniform vec3 ground_tint;

uniform vec3 base_color : source_color = vec3(0.23, 0.2, 0.19);
// 0 asphalt, 1 dirt, 2 salt, 3 glass, 4 slag, 5 mud
uniform int surface = 0;
// Sand blown in from the edges (0 none, 1 normal, more for a dusty road).
uniform float drift = 1.0;
uniform float bump = 1.0;

varying vec2 road;
varying float half_width;

void vertex() {
	road = UV;
	half_width = UV2.x;
}

// 1 on a band `w` wide around `c`, soft edges.
float band(float x, float c, float w) {
	return 1.0 - smoothstep(w * 0.35, w * 0.5, abs(x - c));
}

// Where tyres run: a few pairs of wheel tracks, each wandering on its own and
// fading in and out along the road (people don't all drive the same line).
float wheel_paths(vec2 p, float hw) {
	float w = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float lane = (fi == 0.0) ? 0.0 : (fi == 1.0 ? 4.2 : 8.6);
		if (lane + 2.0 > hw) break;
		float wander = (noise(vec2(p.y * 0.011, 3.1 + fi * 7.0)) - 0.5) * 3.0;
		float strength = smoothstep(0.25, 0.6, noise(vec2(p.y * 0.008, 11.0 + fi * 5.0))) * (1.0 - fi * 0.25);
		float x = abs(p.x - wander * sign(p.x + 0.001) * step(0.5, fi));
		float pair = max(band(x, lane + 0.95, 0.6), band(x, abs(lane - 0.95), 0.6));
		if (fi == 0.0) pair = band(abs(p.x - wander), 0.95, 0.6);
		w = max(w, pair * strength);
	}
	return w;
}

void fragment() {
	vec2 p = road;
	// Metres per pixel (geometric mean of the two screen directions, so a
	// grazing view still keeps detail across the road).
	float mpp = max(sqrt(length(dFdx(p)) * length(dFdy(p))), 1e-4);
	float fine = detail(0.08, mpp);     // pebbles, hairline cracks
	float mid = detail(0.4, mpp);       // cracks, ruts
	float d_edge = half_width - abs(p.x);

	vec3 col = base_color;
	float h = 0.0;
	float rough = 0.92;
	float spec = 0.3;
	vec3 emit = vec3(0.0);
	vec3 facet = vec3(0.0);              // world-space tilt for glass shards

	// Broad tone: the surface is never one flat colour.
	float tone = noise2(p * vec2(0.11, 0.035));
	float blot = noise2(p * 0.32 + 31.0);
	col *= 0.86 + 0.24 * tone + (blot - 0.5) * 0.14 * mid;
	float grain = hash(floor(p * 18.0));
	col *= 1.0 + (grain - 0.5) * 0.1 * fine;

	float wheel = wheel_paths(p, half_width);

	if (surface == 0) {
		// --- Asphalt: old, cracked, patched. ---
		// Old asphalt is sun-bleached grey (the base colour is the fresh tar),
		// in big pale areas; tyres keep their tracks dark.
		float bleach = smoothstep(0.25, 0.75, noise2(p * vec2(0.08, 0.025) + 50.0));
		vec3 worn = mix(base_color, vec3(0.24, 0.225, 0.2), 0.6) * (0.8 + 0.4 * tone);
		col = mix(col, worn, (0.25 + 0.65 * bleach) * (1.0 - wheel * 0.8));
		rough -= wheel * 0.2;
		// Patches: fresher, darker rectangles, square to the road.
		vec2 pg = vec2(p.x / 5.0, p.y / 9.0);
		vec2 pc = floor(pg);
		float ph = hash(pc + 41.0);
		if (ph < 0.3) {
			vec2 f = fract(pg) - 0.5;
			vec2 size = vec2(0.2, 0.22) + hash2(pc + 7.0) * vec2(0.22, 0.2);
			float in_patch = step(abs(f.x), size.x) * step(abs(f.y), size.y);
			col = mix(col, base_color * (0.75 + 0.3 * hash(pc)), in_patch);
			rough = mix(rough, 0.8, in_patch);
			h += in_patch * 0.012;
		}
		// Cracks: network over some stretches, denser (alligator) in the wheel paths.
		vec4 c = cells(p * 0.3);
		float crack_zone = smoothstep(0.2, 0.45, noise(p * 0.045 + 9.0));
		float crack = (1.0 - smoothstep(0.0, 0.05 + mpp * 0.2, c.x + (noise(p * 4.0) - 0.5) * 0.04)) * crack_zone * mid;
		vec4 c2 = cells(p * 1.4 + 3.0);
		float gator = (1.0 - smoothstep(0.0, 0.06 + mpp * 0.6, c2.x)) * wheel * smoothstep(0.45, 0.7, noise(p * 0.08)) * fine;
		crack = max(crack, gator * 0.8);
		// A long crack down the middle.
		float centre_crack = (1.0 - smoothstep(0.02, 0.05 + mpp * 0.3, abs(p.x - (noise(vec2(p.y * 0.3, 0.0)) - 0.5) * 0.5)));
		crack = max(crack, centre_crack * smoothstep(0.5, 0.65, noise(vec2(p.y * 0.02, 7.0))) * mid);
		col = mix(col, base_color * 0.25, crack);
		h -= crack * 0.02;
		// Potholes: rare, ragged, with gravel in the bottom and a crumbled rim.
		vec2 hg = vec2(p.x / 5.0, p.y / 19.0);
		vec2 hc = floor(hg);
		if (hash(hc + 5.0) < 0.22) {
			vec2 centre = (hc + 0.25 + hash2(hc) * 0.5) * vec2(5.0, 19.0);
			float r = 0.45 + hash(hc + 2.0) * 0.75;
			float d = length((p - centre) * vec2(1.0, 0.8)) + (noise(p * 3.0) - 0.5) * 0.35;
			float hole = 1.0 - smoothstep(r - 0.06, r, d);
			float rim = band(d, r + 0.12, 0.3);
			vec3 gravel = mix(ground_tint * 0.55, base_color * 0.5, hash(floor(p * 10.0)));
			col = mix(col, gravel, hole);
			col = mix(col, col * 1.18, rim * (1.0 - hole));
			h -= hole * 0.07;
			rough = mix(rough, 1.0, hole);
		}
		// Oil stains.
		vec2 og = vec2(p.x / 4.0, p.y / 13.0);
		vec2 oc = floor(og);
		if (hash(oc + 77.0) < 0.18) {
			vec2 centre = (oc + 0.3 + hash2(oc + 9.0) * 0.4) * vec2(4.0, 13.0);
			float d = length((p - centre) * vec2(1.0, 0.6)) + noise(p * 1.7) * 0.5;
			float oil = 1.0 - smoothstep(0.4, 1.1 + hash(oc) * 0.6, d);
			col *= 1.0 - oil * 0.45;
			rough = mix(rough, 0.35, oil);
			spec = mix(spec, 0.55, oil);
		}
		// The edge crumbles away into the verge.
		float ragged = d_edge - (noise(vec2(p.y * 0.7, sign(p.x))) - 0.3) * 0.9;
		float broken = 1.0 - smoothstep(0.0, 0.12, ragged);
		col = mix(col, ground_tint * 0.8, broken);
		h -= broken * 0.03;
	} else if (surface == 1) {
		// --- Packed dirt: ruts, washboard, pebbles. ---
		col *= 1.0 - wheel * 0.14;
		col = mix(col, col * 1.12, (1.0 - wheel) * smoothstep(0.4, 0.8, tone));
		h -= wheel * 0.05;
		float wash = sin(p.y * 2.4 + noise(p * vec2(0.3, 0.1)) * 5.0) * 0.5 + 0.5;
		float wash_zone = smoothstep(0.45, 0.7, noise(vec2(p.x * 0.05, p.y * 0.012) + 2.0));
		h += wash * wash_zone * 0.025 * mid;
		col *= 1.0 + (wash - 0.5) * wash_zone * 0.08 * mid;
		// Pebbles.
		vec4 c = cells(p * 1.5);
		float stone = step(0.78, c.y) * (1.0 - smoothstep(0.1, 0.2, length(c.zw) + (noise(p * 9.0) - 0.5) * 0.06)) * detail(0.12, mpp);
		col = mix(col, base_color * (0.6 + 0.6 * hash(vec2(c.y, 1.0))), stone);
		h += stone * 0.02;
		// Dried, cracked crust off the tracks.
		vec4 dc = cells(p * 0.8 + 11.0);
		float dried = smoothstep(0.55, 0.7, noise(p * 0.06 + 4.0)) * (1.0 - wheel);
		float dcrack = (1.0 - smoothstep(0.0, 0.03 + mpp * 0.3, dc.x)) * dried * mid;
		col = mix(col, col * 1.1, dried * 0.6);
		col = mix(col, base_color * 0.55, dcrack);
		h -= dcrack * 0.015;
	} else if (surface == 2) {
		// --- Salt crust: white polygon ridges, grey tracks through it. ---
		// Ridges of uneven height and width; some have crumbled away.
		vec2 wp = p + (vec2(noise(p * 0.7), noise(p * 0.7 + 9.0)) - 0.5) * 0.9;
		vec4 c = cells(wp * 0.45);
		float rn = noise(p * 0.9 + 3.0);
		float ridge = (1.0 - smoothstep(0.0, 0.03 + rn * 0.07 + mpp * 0.2, c.x)) * smoothstep(0.15, 0.5, rn) * mid;
		col = mix(col * (0.92 + c.y * 0.08), vec3(0.97, 0.96, 0.92), ridge * 0.8);
		h += ridge * 0.03;
		col = mix(col, col * vec3(0.72, 0.7, 0.68), wheel * 0.7);
		h -= wheel * 0.02;
		rough = mix(rough, 0.7, wheel * 0.5);
	} else if (surface == 3) {
		// --- Glass: fused sand, cracked sheets, glittering shards. ---
		vec2 wp = p + (vec2(noise(p * 0.4), noise(p * 0.4 + 9.0)) - 0.5) * 1.6;
		vec4 c = cells(wp * 0.22);
		float sn = noise(p * 0.5 + 5.0);
		float seam = (1.0 - smoothstep(0.0, 0.02 + sn * 0.05 + mpp * 0.15, c.x)) * smoothstep(0.2, 0.55, sn) * mid;
		float sheet = step(0.55, c.y) * smoothstep(0.08, 0.2, c.x);
		col = mix(col, col * vec3(0.9, 1.0, 1.04) * 1.08, sheet * 0.6);
		rough = mix(rough, 0.25, sheet);
		spec = mix(spec, 0.7, sheet);
		col = mix(col, vec3(0.88, 0.97, 1.0), seam * 0.55);
		h += seam * 0.015;
		col *= 1.0 - wheel * 0.1;
		// Shards: each a little mirror at its own angle, so the sun glints off
		// different ones as the car moves.
		vec4 s = cells(p * 3.0);
		float shard = step(0.88, s.y) * (1.0 - smoothstep(0.1, 0.2, length(s.zw))) * fine * (1.0 - wheel * 0.7);
		vec2 tilt = hash2(vec2(s.y * 91.0, 3.0)) - 0.5;
		facet = vec3(tilt.x, 0.0, tilt.y) * 1.1 * shard;
		col = mix(col, vec3(0.8, 0.95, 1.0), shard * 0.7);
		rough = mix(rough, 0.04, shard);
		spec = mix(spec, 1.0, shard);
		emit += vec3(0.5, 0.85, 1.0) * shard * 0.08;
	} else if (surface == 4) {
		// --- Slag: black cinder crust, a few embers still glowing. ---
		vec4 c = cells(p * 0.7);
		float plate_edge = (1.0 - smoothstep(0.0, 0.05 + mpp * 0.2, c.x)) * mid;
		col *= 0.85 + c.y * 0.3;
		col = mix(col, col * 1.5, plate_edge * 0.5);
		h += plate_edge * 0.02 - wheel * 0.02;
		col = mix(col, col * 1.25, wheel * 0.4);     // tracks polished grey
		rough = mix(rough, 0.6, wheel * 0.6);
		vec4 e = cells(p * 1.6 + 4.0);
		float ember = step(0.93, e.y) * (1.0 - smoothstep(0.04, 0.12, length(e.zw))) * (1.0 - wheel);
		float flicker = 0.6 + 0.4 * sin(TIME * (1.5 + e.y * 2.0) + e.y * 40.0);
		emit += vec3(1.0, 0.38, 0.08) * ember * flicker * 1.6 * detail(0.12, mpp);
	} else {
		// --- Mud: wet ruts with water standing in them, puddles, dry crust. ---
		float low = noise2(p * vec2(0.09, 0.05) + 13.0);
		float puddle = smoothstep(0.6, 0.66, low + wheel * 0.12);
		float damp = smoothstep(0.35, 0.6, low + wheel * 0.25);
		col = mix(col, col * 0.62, damp);
		rough = mix(rough, 0.55, damp);
		h -= wheel * 0.05;
		// Standing water: dark, a mirror, sky in it.
		col = mix(col, base_color * 0.38, puddle);
		rough = mix(rough, 0.04, puddle);
		spec = mix(spec, 0.6, puddle);
		h = mix(h, -0.05, puddle);
		vec4 dc = cells(p * 0.9);
		float dry = 1.0 - damp;
		float dcrack = (1.0 - smoothstep(0.0, 0.04 + mpp * 0.3, dc.x)) * dry * mid;
		col = mix(col, col * 1.12, dry * 0.5);
		col = mix(col, base_color * 0.5, dcrack);
		h -= dcrack * 0.02;
	}

	// Sand blown in from the verges in lumpy drifts, and now and then a
	// patch of it out on the road.
	float dn = noise(vec2(p.y * 0.07, sign(p.x) * 7.0)) * 0.7 + noise(p * vec2(0.6, 0.35)) * 0.3;
	float sand = 1.0 - smoothstep(0.0, 1.0, d_edge - dn * 2.6 + 0.2);
	float tongue = smoothstep(0.7, 0.8, noise2(p * vec2(0.07, 0.045) + 70.0));
	sand = max(sand, tongue * 0.7 * (1.0 - wheel * 0.7)) * drift;
	sand *= 0.8 + 0.2 * noise(p * 1.1);
	sand = clamp(sand, 0.0, 1.0);
	vec3 sand_col = ground_tint * (0.94 + 0.12 * noise(p * 1.3));
	col = mix(col, sand_col, sand);
	rough = mix(rough, 0.98, sand);
	spec = mix(spec, 0.25, sand);
	emit *= 1.0 - sand;
	facet *= 1.0 - sand;
	h += sand * 0.02 * sin(p.y * 1.7 + p.x * 0.4 + noise(p * 0.5) * 4.0);

	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	SPECULAR = spec;
	EMISSION = emit;
	vec3 n = bump_normal(VERTEX, NORMAL, h * bump * detail(0.25, mpp));
	if (length(facet) > 0.0) {
		vec3 tilt = (VIEW_MATRIX * vec4(facet, 0.0)).xyz;
		n = normalize(n + tilt);
	}
	NORMAL = n;
}
