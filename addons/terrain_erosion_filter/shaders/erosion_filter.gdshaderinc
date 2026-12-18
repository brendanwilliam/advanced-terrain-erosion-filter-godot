// =====================================================================================
// Advanced Terrain Erosion Filter - Godot shading language include
//
// GENERATED FILE - do not edit by hand. Edit the shared block in erosion_filter.glsl and
// run `python3 tools/sync_shaders.py`.
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at
// https://mozilla.org/MPL/2.0/.
//
// ErosionFilter + PhacelleNoise:
//   Advanced Terrain Erosion Filter, copyright (c) 2025 Rune Skovbo Johansen (MPL-2.0)
//   https://www.shadertoy.com/view/wXcfWn
//   Ported to Godot via Luke Mitchell's MPL-2.0 C# translation
//   (https://github.com/lpmitchell/AdvancedTerrainErosion).
// noised(): copyright (c) 2017 Inigo Quilez (MIT), https://www.shadertoy.com/view/XdXBRH
//
// Usage in your own shader:
//   #include "res://addons/terrain_erosion_filter/shaders/erosion_filter.gdshaderinc"
//   float ridge;
//   vec4 h = erosion_filter(p, height_and_slope, fade_target, ... , ridge);
// Define HASH_MODE before including to pick the hash (0 = stable, 1 = original Shadertoy).
// =====================================================================================

#ifndef HASH_MODE
#define HASH_MODE 0
#endif

const float EROSION_TAU = 6.28318530717958647692;
const float EROSION_EPSILON = 1e-10;

// ----------------------------------------------------------------------------------------
// Shader-style helpers
// ----------------------------------------------------------------------------------------

float clamp01(float t) { return clamp(t, 0.0, 1.0); }

float pow_inv(float t, float power) {
	return 1.0 - pow(1.0 - clamp01(t), power);
}

float ease_out(float t) {
	float v = 1.0 - clamp01(t);
	return 1.0 - v * v;
}

float smooth_start(float t, float smoothing) {
	if (t >= smoothing) {
		return t - 0.5 * smoothing;
	}
	return 0.5 * t * t / smoothing;
}

// Random gradient / cell offset in [-1, 1] for an integer grid point.
// HASH_MODE 0 (default, "stable"): integer PCG-style hash. Bit-exact on every GPU and on the
//   CPU, works at any distance from the origin, and supports a seed.
// HASH_MODE 1 ("original"): the float hash from the Shadertoy's Common tab
//   (Inigo Quilez). With seed 0 this reproduces wXcfWn exactly, but its float
//   precision makes results vary across GPUs and far from the origin.
vec2 hash2(vec2 x, float seed) {
	if (HASH_MODE == 1) {
		const vec2 k = vec2(0.3183099, 0.3678794);
		x = x + seed * vec2(0.06711056, 0.00583715); // seed offset from Luke Mitchell's port
		x = x * k + k.yx;
		return -1.0 + 2.0 * fract(16.0 * k * fract(x.x * x.y * (x.x + x.y)));
	}
	uint s = uint(int(seed));
	uvec2 v = uvec2(ivec2(floor(x + 0.5))) + uvec2(s * 22695477u, s * 1664525u);
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return vec2(v) * (2.0 / 4294967295.0) - 1.0;
}

// Returns gradient noise (in x) and its derivatives (in yz). Inigo Quilez, MIT.
vec3 noised(vec2 p, float seed) {
	vec2 i = floor(p);
	vec2 f = fract(p);

	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);

	vec2 ga = hash2(i + vec2(0.0, 0.0), seed);
	vec2 gb = hash2(i + vec2(1.0, 0.0), seed);
	vec2 gc = hash2(i + vec2(0.0, 1.0), seed);
	vec2 gd = hash2(i + vec2(1.0, 1.0), seed);

	float va = dot(ga, f - vec2(0.0, 0.0));
	float vb = dot(gb, f - vec2(1.0, 0.0));
	float vc = dot(gc, f - vec2(0.0, 1.0));
	float vd = dot(gd, f - vec2(1.0, 1.0));

	return vec3(
		va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * (va - vb - vc + vd),
		ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd) +
		du * (u.yx * (va - vb - vc + vd) + vec2(vb, vc) - va));
}

vec3 fractal_noise(vec2 p, float freq, int octaves, float lacunarity, float gain, float seed) {
	vec3 n = vec3(0.0);
	float nf = freq;
	float na = 1.0;
	for (int i = 0; i < octaves; i++) {
		vec3 octave = noised(p * nf, seed);
		n.x += octave.x * na;
		n.yz += octave.yz * (na * nf);
		na *= gain;
		nf *= lacunarity;
	}
	return n;
}

// ----------------------------------------------------------------------------------------
// Phacelle Noise - copyright (c) 2025 Rune Skovbo Johansen, MPL-2.0.
// Produces a stripe pattern aligned with normDir. Returns the normalized cosine and sine
// waves (xy) and the side direction (zw), which multiplied onto the sine gives the
// derivatives of the cosine.
// ----------------------------------------------------------------------------------------
vec4 phacelle_noise(vec2 p, vec2 norm_dir, float freq, float offset, float normalization, float seed) {
	vec2 side_dir = norm_dir.yx * vec2(-1.0, 1.0) * freq * EROSION_TAU;
	offset *= EROSION_TAU;

	vec2 p_int = floor(p);
	vec2 p_frac = fract(p);
	vec2 phase_dir = vec2(0.0);
	float weight_sum = 0.0;

	for (int i = -1; i <= 2; i++) {
		for (int j = -1; j <= 2; j++) {
			vec2 grid_offset = vec2(float(i), float(j));
			vec2 grid_point = p_int + grid_offset;
			vec2 random_offset = hash2(grid_point, seed) * 0.5;
			vec2 vector_from_cell_point = p_frac - grid_offset - random_offset;

			float sqr_dist = dot(vector_from_cell_point, vector_from_cell_point);
			float weight = exp(-sqr_dist * 2.0);
			weight = max(0.0, weight - 0.01111);
			weight_sum += weight;

			float wave_input = dot(vector_from_cell_point, side_dir) + offset;
			phase_dir += vec2(cos(wave_input), sin(wave_input)) * weight;
		}
	}

	vec2 interpolated = phase_dir / weight_sum;
	float magnitude = sqrt(dot(interpolated, interpolated));
	magnitude = max(1.0 - normalization, magnitude);
	return vec4(interpolated / magnitude, side_dir);
}

// A div-by-zero-safe replacement for normalize (as in the Shadertoy).
vec2 safe_normalize(vec2 n) {
	float l = length(n);
	return (abs(l) > 1e-10) ? (n / l) : n;
}

// ----------------------------------------------------------------------------------------
// Erosion Filter - copyright (c) 2025 Rune Skovbo Johansen, MPL-2.0.
// Returns height delta (x), slope delta (yz) and magnitude (w).
// ----------------------------------------------------------------------------------------
vec4 erosion_filter(
		vec2 p, vec3 height_and_slope, float fade_target,
		float strength, float gully_weight, float detail, vec4 rounding, vec4 onset, vec2 assumed_slope,
		float scale, int octaves, float lacunarity,
		float gain, float cell_scale, float normalization, float seed,
		out float ridge_map) {
	strength *= scale;
	fade_target = clamp(fade_target, -1.0, 1.0);

	vec3 input_height_and_slope = height_and_slope;
	float freq = 1.0 / (scale * cell_scale);
	float slope_length = max(length(height_and_slope.yz), EROSION_EPSILON);
	float magnitude = 0.0;
	float rounding_mult = 1.0;

	float rounding_for_input = mix(rounding.y, rounding.x, clamp01(fade_target + 0.5)) * rounding.z;
	// The combined accumulating mask, based first on initial slope, and later on slope of each octave too.
	float combi_mask = ease_out(smooth_start(slope_length * onset.x, rounding_for_input * onset.x));

	float ridge_map_combi_mask = ease_out(slope_length * onset.z);
	float ridge_map_fade_target = fade_target;

	// Strength of the initial slope used for gully directions, as a mix of the actual and an assumed slope.
	vec2 gully_slope = mix(height_and_slope.yz, height_and_slope.yz / slope_length * assumed_slope.x, assumed_slope.y);

	for (int i = 0; i < octaves; i++) {
		vec4 phacelle = phacelle_noise(p * freq, safe_normalize(gully_slope), cell_scale, 0.25, normalization, seed);
		// Multiply with freq since p was multiplied with freq. Negate since slope directions point down.
		phacelle.zw *= -freq;
		float sloping = abs(phacelle.y);

		// Add non-masked, normalized slope to gully_slope, for use by subsequent octaves.
		gully_slope += sign(phacelle.y) * phacelle.zw * strength * gully_weight;

		// Gullies have height offset (-1 to 1) in x and derivative in yz.
		vec3 gullies = vec3(phacelle.x, phacelle.y * phacelle.zw);
		// Fade gullies towards fade_target based on combi_mask.
		vec3 faded_gullies = mix(vec3(fade_target, 0.0, 0.0), gullies * gully_weight, combi_mask);

		height_and_slope += faded_gullies * strength;
		magnitude += strength;

		fade_target = faded_gullies.x;

		float rounding_for_octave = mix(rounding.y, rounding.x, clamp01(phacelle.x + 0.5)) * rounding_mult;
		float new_mask = ease_out(smooth_start(sloping * onset.y, rounding_for_octave * onset.y));
		combi_mask = pow_inv(combi_mask, detail) * new_mask;

		ridge_map_fade_target = mix(ridge_map_fade_target, gullies.x, ridge_map_combi_mask);
		float new_ridge_map_mask = ease_out(sloping * onset.w);
		ridge_map_combi_mask *= new_ridge_map_mask;

		strength *= gain;
		freq *= lacunarity;
		rounding_mult *= rounding.w;
	}

	ridge_map = ridge_map_fade_target * (1.0 - ridge_map_combi_mask);
	return vec4(height_and_slope - input_height_and_slope, magnitude);
}
