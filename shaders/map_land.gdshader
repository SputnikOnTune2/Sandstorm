shader_type canvas_item;
// The zone 2 map's land (scripts/map_screen.gd): an old surveyor's chart of
// the desert past the Sunrise Gate. Contour lines over shaded dunes, ridges
// along the north edge, and each road's country painted in: the dry riverbed
// and Holdfast's reservoir, the glass plain, the slag field, the Remnant's
// ruined grid round Lumen Vault, Rustcradle's scrapyards. Burnt, darkened
// edges like a chart that's been carried in a glovebox.
// All positions are in pixels of the map (map_size); the script passes the
// pins and the river's curve.

#include "res://shaders/surface_noise.gdshaderinc"

uniform vec2 map_size = vec2(800.0, 560.0);
uniform vec2 gate;
uniform vec2 dam;
uniform vec2 rust;
uniform vec2 vault;
uniform vec2 river_ctrl;   // the riverbed: a curve gate -> river_ctrl -> dam
uniform vec2 glass_at;     // middle of the glass plain
uniform vec2 slag_at;      // middle of the slag field

const vec3 SAND_LOW = vec3(0.55, 0.40, 0.25);
const vec3 SAND_HIGH = vec3(0.80, 0.66, 0.45);
const vec3 INK = vec3(0.24, 0.16, 0.10);

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return s;
}

float height(vec2 p) {
	vec2 q = p / 150.0;
	float h = fbm(q);
	// Ridges along the north edge.
	float north = smoothstep(0.32, 0.0, p.y / map_size.y);
	h += north * (0.35 + 0.5 * (1.0 - abs(noise(q * 2.2 + 3.0) * 2.0 - 1.0)));
	return h;
}

vec2 bez(vec2 a, vec2 c, vec2 b, float t) {
	return mix(mix(a, c, t), mix(c, b, t), t);
}

// 1 on a line `w` wide at x = c, fading out.
float band(float x, float c, float w) {
	return 1.0 - smoothstep(0.0, w, abs(x - c));
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float river_dist(vec2 p) {
	float d = 1e5;
	vec2 prev = gate;
	for (int i = 1; i <= 16; i++) {
		vec2 cur = bez(gate, river_ctrl, dam, float(i) / 16.0);
		d = min(d, seg(p, prev, cur));
		prev = cur;
	}
	return d;
}

// 1 inside a lumpy blob of radius r round c, 0 outside.
float blob(vec2 p, vec2 c, float r, float soft) {
	float d = length(p - c) + (noise(p / 22.0) - 0.5) * r * 0.5;
	return 1.0 - smoothstep(r - soft, r + soft, d);
}

void fragment() {
	vec2 p = UV * map_size;
	float h = height(p);
	// Light from the north-west over the dunes.
	float hx = height(p + vec2(2.0, 0.0)) - h;
	float hy = height(p + vec2(0.0, 2.0)) - h;
	float shade = clamp(0.5 - (hx + hy) * 28.0, 0.0, 1.0);
	vec3 col = mix(SAND_LOW, SAND_HIGH, smoothstep(0.25, 0.85, h));
	col *= 0.82 + 0.36 * shade;
	// Wind ripples: fine hatching across the dunes.
	float ripple = sin((p.x * 0.8 + p.y * 0.35) * 0.55 + noise(p / 9.0) * 5.0);
	col *= 1.0 - smoothstep(0.75, 1.0, ripple) * 0.05;

	// Contour lines, every fourth one bolder.
	float lines = h * 14.0;
	float w = fwidth(lines);
	float c = abs(fract(lines - 0.5) - 0.5) / max(w, 1e-4);
	float major = step(3.5, mod(floor(lines + 0.5), 4.0));
	col = mix(col, INK, (1.0 - smoothstep(0.0, 1.0 + major * 0.4, c)) * (0.16 + 0.16 * major));

	// The dry riverbed of the Spillway, down to the dam.
	float rd = river_dist(p) + (noise(p / 14.0) - 0.5) * 8.0;
	float bed = 1.0 - smoothstep(9.0, 12.0, rd);
	vec3 pebbles = mix(vec3(0.46, 0.38, 0.29), vec3(0.62, 0.55, 0.45), hash(floor(p / 3.0)));
	col = mix(col, pebbles, bed * 0.85);
	col = mix(col, INK, band(rd, 12.0, 2.5) * 0.35);

	// Holdfast's reservoir, behind the dam.
	vec2 res_c = dam + vec2(72.0, -26.0);
	float water = blob(p, res_c, 46.0, 2.0);
	float shore = blob(p, res_c, 52.0, 3.0) - water;
	float wave = sin(length(p - res_c) * 0.7 - TIME * 1.2) * 0.5 + 0.5;
	vec3 water_col = mix(vec3(0.20, 0.33, 0.40), vec3(0.32, 0.47, 0.53), wave * 0.4 + noise(p / 12.0) * 0.3);
	col = mix(col, vec3(0.86, 0.78, 0.60), shore * 0.8);
	col = mix(col, water_col, water);

	// The glass plain: fused sand, pale and cracked, glinting.
	float glass = blob(p, glass_at, 95.0, 25.0);
	vec4 g = cells(p / 26.0);
	vec3 glass_col = mix(vec3(0.70, 0.78, 0.78), vec3(0.88, 0.92, 0.88), g.y);
	glass_col = mix(glass_col, vec3(0.35, 0.42, 0.44), 1.0 - smoothstep(0.0, 0.06, g.x));
	float glint = step(0.985, hash(floor(p / 4.0))) * (0.6 + 0.4 * sin(TIME * 3.0 + hash(floor(p / 4.0)) * 40.0));
	col = mix(col, glass_col + glint * 0.4, glass * 0.75);

	// The slag field: black crust, glowing seams.
	float slag = blob(p, slag_at, 95.0, 22.0);
	vec4 s = cells(p / 20.0 + 9.0);
	float seam = (1.0 - smoothstep(0.0, 0.08, s.x)) * (0.7 + 0.3 * sin(TIME * 1.5 + s.y * 20.0));
	vec3 slag_col = mix(vec3(0.17, 0.13, 0.11), vec3(0.30, 0.22, 0.17), noise(p / 6.0));
	slag_col = mix(slag_col, vec3(1.0, 0.45, 0.1), seam * smoothstep(0.4, 0.9, slag));
	col = mix(col, slag_col, slag * 0.9);

	// The Remnant's ruined city grid round Lumen Vault.
	float grid_zone = blob(p, vault + vec2(10.0, 10.0), 80.0, 25.0);
	vec2 cell = floor(p / 16.0);
	vec2 inb = abs(fract(p / 16.0) - 0.5);
	float block = step(max(inb.x, inb.y), 0.36) * step(0.35, hash(cell + 4.0));
	vec3 block_col = mix(vec3(0.36, 0.38, 0.42), vec3(0.50, 0.52, 0.55), hash(cell));
	col = mix(col, block_col, block * grid_zone * 0.8);

	// Rustcradle's scrapyards: rusty specks and heaps.
	float yard = blob(p, rust + vec2(-14.0, 6.0), 70.0, 22.0);
	float speck = step(0.72, hash(floor(p / 5.0) + 2.0)) * step(0.45, noise(p / 18.0));
	col = mix(col, mix(vec3(0.45, 0.22, 0.12), vec3(0.30, 0.20, 0.16), hash(floor(p / 5.0))), speck * yard * 0.85);

	// Paper grain and burnt edges.
	col *= 0.96 + 0.08 * hash(floor(p));
	vec2 e = min(p, map_size - p);
	float edge = min(e.x, e.y) + (noise(p / 10.0) - 0.5) * 14.0;
	col *= mix(0.45, 1.0, smoothstep(0.0, 34.0, edge));
	col *= 1.0 - 0.25 * pow(length(UV - 0.5) * 1.25, 2.5);
	COLOR = vec4(col, 1.0);
}
