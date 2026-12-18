// Live preview of the Advanced Terrain Erosion Filter on a subdivided PlaneMesh.
// Works in every renderer (Forward+, Mobile, Compatibility) and does not need Terrain3D.
// It is the closest equivalent of the original Shadertoy: the terrain is generated and
// eroded entirely on the GPU every frame, so you can scrub parameters and see the result.
//
// This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
// If a copy of the MPL was not distributed with this file, You can obtain one at
// https://mozilla.org/MPL/2.0/.
shader_type spatial;

/** 0 = stable integer hash (same result everywhere), 1 = original Shadertoy float hash. */
uniform int hash_mode : hint_range(0, 1) = 0;
#define HASH_MODE hash_mode
#include "res://addons/terrain_erosion_filter/shaders/erosion_filter.gdshaderinc"

group_uniforms mapping;
/** Meters per filter unit. Larger values make bigger mountains. */
uniform float world_scale = 1000.0;
/** Vertical exaggeration applied after erosion (1.0 keeps the slopes the filter was tuned for). */
uniform float vertical_scale = 1.0;
uniform float seed = 0.0;
/** Offsets the sampled area in meters, so you can pan around the infinite terrain. */
uniform vec2 pan = vec2(0.0);

group_uniforms base_terrain;
uniform float terrain_frequency = 3.0;
uniform float terrain_amplitude = 0.125;
uniform int terrain_octaves : hint_range(1, 8) = 3;
uniform float terrain_lacunarity = 2.0;
uniform float terrain_gain = 0.1;
uniform vec2 terrain_height_offset = vec2(-0.65, 0.0);

group_uniforms erosion;
uniform float erosion_scale = 0.15;
uniform float erosion_strength = 0.22;
uniform float gully_weight = 0.5;
uniform float detail = 1.5;
uniform vec4 rounding = vec4(0.1, 0.0, 0.1, 2.0);
uniform vec4 onset = vec4(1.25, 1.25, 2.8, 1.5);
uniform vec2 assumed_slope = vec2(0.7, 1.0);
uniform float cell_scale = 0.7;
uniform float normalization : hint_range(0.0, 1.0) = 0.5;
uniform int erosion_octaves : hint_range(0, 10) = 5;
uniform float erosion_lacunarity = 2.0;
uniform float erosion_gain = 0.5;

group_uniforms look;
// Linear colors, taken from the Shadertoy's Image tab (CLIFF/DIRT/GRASS colors).
uniform vec3 cliff_color = vec3(0.22, 0.2, 0.2);
uniform vec3 dirt_color = vec3(0.6, 0.5, 0.4);
uniform vec3 grass_color_low = vec3(0.15, 0.3, 0.1);
uniform vec3 grass_color_high = vec3(0.4, 0.5, 0.2);
/** Height (0 = lowest, 1 = highest) below which grass grows on gentle slopes. */
uniform float grass_line : hint_range(0.0, 1.0) = 0.55;
/** Draws light drainage lines along creases using the ridge map, like the Shadertoy's DRAINAGE. */
uniform bool drainage = true;
uniform float drainage_width : hint_range(0.01, 1.0) = 0.3;
uniform bool show_ridge_map = false;

varying float v_ridge;
varying float v_height01;
varying vec3 v_normal_ws;

// Returns eroded height in meters (x) and ridge map (y) at world xz.
vec2 eroded_height(vec2 world_xz) {
	vec2 p = world_xz / world_scale;
	vec3 n = fractal_noise(p, terrain_frequency, terrain_octaves, terrain_lacunarity, terrain_gain, seed);
	n *= terrain_amplitude;
	float fade_target = clamp(n.x / (terrain_amplitude * 0.6), -1.0, 1.0);
	n = n * 0.5 + vec3(0.5, 0.0, 0.0);
	float ridge;
	vec4 h = erosion_filter(
			p, n, fade_target,
			erosion_strength, gully_weight, detail, rounding, onset, assumed_slope,
			erosion_scale, erosion_octaves, erosion_lacunarity,
			erosion_gain, cell_scale, normalization, seed,
			ridge);
	float offset = mix(terrain_height_offset.x, -fade_target, terrain_height_offset.y) * h.w;
	float eroded = n.x + h.x + offset;
	return vec2((eroded - 0.5) * world_scale * vertical_scale, ridge);
}

void vertex() {
	vec2 xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + pan;
	float e = 0.5 * world_scale / 512.0;
	vec2 c = eroded_height(xz);
	float hx = eroded_height(xz + vec2(e, 0.0)).x;
	float hz = eroded_height(xz + vec2(0.0, e)).x;
	VERTEX.y += c.x;
	v_normal_ws = normalize(vec3(c.x - hx, e, c.x - hz));
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(v_normal_ws, 0.0)).xyz);
	v_ridge = c.y;
	v_height01 = clamp(c.x / (terrain_amplitude * world_scale * vertical_scale) + 0.5, 0.0, 1.0);
}

void fragment() {
	float ridge01 = clamp(v_ridge * 0.5 + 0.5, 0.0, 1.0);
	if (show_ridge_map) {
		ALBEDO = vec3(ridge01 * ridge01);
	} else {
		float flatness = clamp(v_normal_ws.y, 0.0, 1.0);
		// Cliffs, with dirt on the convex (ridge) side of gullies.
		vec3 col = mix(cliff_color, dirt_color, smoothstep(0.55, 0.9, ridge01) * 0.6);
		// Grass on gentle, lower slopes.
		vec3 grass = mix(grass_color_low, grass_color_high, smoothstep(0.2, 0.7, v_height01));
		float grass_amount = smoothstep(grass_line + 0.05, grass_line - 0.05, v_height01) * smoothstep(0.8, 0.95, flatness);
		col = mix(col, grass, grass_amount);
		if (drainage) {
			float d = clamp((1.0 - clamp(ridge01 / drainage_width, 0.0, 1.0)) * 1.5, 0.0, 1.0);
			col = mix(col, vec3(0.85), d * 0.8);
		}
		ALBEDO = col;
	}
	ROUGHNESS = 0.95;
}
