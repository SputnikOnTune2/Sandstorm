// Shared noise for the road and ground shaders (road.gdshader, ground.gdshader).
// Sine-free hashes, so they stay stable on mobile GPUs at large world coordinates.
//
// gfx_detail is the graphics level (GraphicsSettings: 0 Low, 1 Medium, 2 High).
// It is the same for every pixel, so its branches cost nothing on the GPU:
//   Medium: cells() searches 4 neighbours instead of 9, fine detail fades
//           out nearer the camera.
//   Low:    cells() has no borders (no cracks, one cheap lookup), fine detail
//           is gone, no bump: flat colours with the big features.

global uniform float gfx_detail;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + 17.31));
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Two octaves, 0-1.
float noise2(vec2 p) {
	return noise(p) * 0.65 + noise(p * 2.13 + 5.7) * 0.35;
}

// Voronoi cells: x = distance to the nearest border (cracks), y = the cell's id
// (0-1), z/w = offset from the cell's centre.
vec4 cells(vec2 p) {
	vec2 g = floor(p);
	vec2 f = fract(p);
	if (gfx_detail < 0.5) {
		// Low: just this square's point; no borders.
		vec2 c = hash2(g) * 0.8 + 0.1;
		return vec4(1.0, hash(g + 3.7), f - c);
	}
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	vec2 rel = vec2(0.0);
	// Medium: only the 2x2 squares on the side of the nearest corner.
	vec2 start = vec2(-1.0);
	int n = 3;
	if (gfx_detail < 1.5) {
		start = step(0.5, f) - 1.0;
		n = 2;
	}
	for (int y = 0; y < n; y++) {
		for (int x = 0; x < n; x++) {
			vec2 o = start + vec2(float(x), float(y));
			vec2 c = o + hash2(g + o) * 0.8 + 0.1 - f;
			float d = dot(c, c);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash(g + o + 3.7);
				rel = -c;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec4(sqrt(d2) - sqrt(d1), id, rel);
}

// How much of a feature `size` metres across still shows at `mpp` metres per
// pixel: 1 up close, fading to 0 before it would shimmer.
float detail(float size, float mpp) {
	float k = gfx_detail > 1.5 ? 3.0 : (gfx_detail > 0.5 ? 5.0 : 40.0);
	return clamp(size / (mpp * k) - 0.5, 0.0, 1.0);
}

// Bump from a height field without tangents (screen-space derivatives).
// view_pos = VERTEX, n = NORMAL (both view space), h in metres.
vec3 bump_normal(vec3 view_pos, vec3 n, float h) {
	if (gfx_detail < 0.5) {
		return n;
	}
	vec3 dpdx = dFdx(view_pos);
	vec3 dpdy = dFdy(view_pos);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	return normalize(abs(det) * n - grad);
}
