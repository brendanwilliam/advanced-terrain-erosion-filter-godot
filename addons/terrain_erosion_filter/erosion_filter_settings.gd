# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at
# https://mozilla.org/MPL/2.0/.
@tool
class_name ErosionFilterSettings
extends Resource
## All parameters of the Advanced Terrain Erosion Filter.
##
## Erosion and base-terrain defaults match Rune Skovbo Johansen's Shadertoy
## (https://www.shadertoy.com/view/wXcfWn, the Buffer A Heightmap() function).
## Save this resource as a .tres to keep presets. See docs/parameters.md for a guide.

#region Mapping
@export_group("Mapping")
## Meters per filter unit. The Shadertoy works in a space roughly 1 unit wide; this maps it to
## your world. Bigger values give bigger mountains and wider gullies.
@export_range(10.0, 100000.0, 1.0, "or_greater", "suffix:m") var world_scale: float = 1000.0
## Vertical exaggeration applied after erosion (Generate mode only). 1.0 keeps the slopes the
## filter was designed for.
@export_range(0.0, 10.0, 0.01, "or_greater") var vertical_scale: float = 1.0
## Added to every generated height (Generate mode only).
@export var height_offset: float = 0.0
## Random seed. Changes the base terrain and the gully layout. 0 matches the Shadertoy.
@export var random_seed: int = 0
## Noise hash. [b]Stable[/b] gives identical results on every GPU, on the CPU fallback and at any
## distance from the origin. [b]Original Shadertoy[/b] uses the float hash from wXcfWn (with seed 0
## it reproduces the Shadertoy exactly), but float rounding makes it differ between machines and
## break down far from the origin.
@export_enum("Stable", "Original Shadertoy") var hash_mode: int = 0
#endregion

#region Base terrain
@export_group("Base Terrain (Generate mode)")
## Frequency of the fractal noise used as the pre-erosion terrain, in cycles per filter unit.
@export var terrain_frequency: float = 3.0
## Height of the pre-erosion terrain, in filter units.
@export var terrain_amplitude: float = 0.125
@export_range(1, 12) var terrain_octaves: int = 3
@export var terrain_lacunarity: float = 2.0
@export var terrain_gain: float = 0.1
## x: constant height offset applied in proportion to the erosion magnitude.
## y: blend from that constant towards an offset that raises valleys and lowers peaks.
@export var terrain_height_offset := Vector2(-0.65, 0.0)
#endregion

#region Erosion
@export_group("Erosion")
## Horizontal size of the largest gullies, in filter units.
@export_range(0.001, 2.0, 0.001, "or_greater") var scale: float = 0.15
## Depth of the gullies relative to their size.
@export_range(0.0, 2.0, 0.001, "or_greater") var strength: float = 0.22
## How much the gullies' own height contributes. Lower values with higher strength give
## pointier peaks (e.g. 0.5 weight, 2x strength).
@export_range(0.0, 2.0, 0.001) var gully_weight: float = 0.5
## How much the smaller octaves are allowed to cut into the creases and ridges of larger ones.
@export_range(0.0, 10.0, 0.01) var detail: float = 1.5
## Rounding of the shapes. x: ridges, y: creases, z: multiplier for the input terrain,
## w: per-octave multiplier (counter-adjusts for lacunarity).
@export var rounding := Vector4(0.1, 0.0, 0.1, 2.0)
## How quickly gullies appear as the slope increases. x: input slope, y: per-octave slope,
## z: ridge-map input, w: ridge-map per octave.
@export var onset := Vector4(1.25, 1.25, 2.8, 1.5)
## Gully direction uses a mix of the real slope and a pretend slope.
## x: pretend slope steepness, y: mix (0 = real slope, 1 = pretend slope).
@export var assumed_slope := Vector2(0.7, 1.0)
## Size of the random cells relative to the stripe wavelength. Keep close to 0.7.
@export_range(0.1, 2.0, 0.01) var cell_scale: float = 0.7
## How strongly the stripes are normalized. Higher values give straighter, sharper gullies.
@export_range(0.0, 1.0, 0.01) var normalization: float = 0.5
## Number of gully octaves (branching levels).
@export_range(0, 12) var octaves: int = 5
@export_range(1.0, 4.0, 0.01) var lacunarity: float = 2.0
@export_range(0.0, 1.0, 0.01) var gain: float = 0.5
#endregion

#region Filter mode
@export_group("Filter Existing Terrain")
## Heights at or below this get the "valley" treatment (gullies fade into flat bottoms).
## Leave both at 0 to use the terrain's own min/max height.
@export var valley_altitude: float = 0.0
## Heights at or above this get the "peak" treatment (gullies fade into sharp ridges).
@export var peak_altitude: float = 0.0
## Blend between the original terrain (0) and the fully eroded result (1).
@export_range(0.0, 2.0, 0.01) var amount: float = 1.0
#endregion

const MODE_GENERATE := 0
const MODE_FILTER := 1
const PARAM_COUNT := 40


## Wavelength in meters of the smallest (last octave) gullies.
func finest_gully_wavelength() -> float:
	return world_scale * scale / pow(lacunarity, maxi(octaves - 1, 0))


## Packs all parameters into the float layout expected by shaders/erosion_filter.glsl.
func pack_params(mode: int, size: Vector2i, origin: Vector2, vertex_spacing: float,
		valley: float, peak: float) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(PARAM_COUNT)
	p[0] = scale
	p[1] = strength
	p[2] = gully_weight
	p[3] = detail
	p[4] = rounding.x
	p[5] = rounding.y
	p[6] = rounding.z
	p[7] = rounding.w
	p[8] = onset.x
	p[9] = onset.y
	p[10] = onset.z
	p[11] = onset.w
	p[12] = assumed_slope.x
	p[13] = assumed_slope.y
	p[14] = cell_scale
	p[15] = normalization
	p[16] = octaves
	p[17] = lacunarity
	p[18] = gain
	p[19] = terrain_frequency
	p[20] = terrain_amplitude
	p[21] = terrain_octaves
	p[22] = terrain_lacunarity
	p[23] = terrain_gain
	p[24] = terrain_height_offset.x
	p[25] = terrain_height_offset.y
	p[26] = random_seed
	p[27] = mode
	p[28] = size.x
	p[29] = size.y
	p[30] = origin.x
	p[31] = origin.y
	p[32] = vertex_spacing
	p[33] = world_scale
	p[34] = vertical_scale
	p[35] = height_offset
	p[36] = valley
	p[37] = peak
	p[38] = amount
	p[39] = hash_mode
	return p


## Copies these settings onto a ShaderMaterial using erosion_preview.gdshader.
func apply_to_preview_material(material: ShaderMaterial) -> void:
	if material == null:
		return
	material.set_shader_parameter("world_scale", world_scale)
	material.set_shader_parameter("vertical_scale", vertical_scale)
	material.set_shader_parameter("seed", float(random_seed))
	material.set_shader_parameter("hash_mode", hash_mode)
	material.set_shader_parameter("terrain_frequency", terrain_frequency)
	material.set_shader_parameter("terrain_amplitude", terrain_amplitude)
	material.set_shader_parameter("terrain_octaves", terrain_octaves)
	material.set_shader_parameter("terrain_lacunarity", terrain_lacunarity)
	material.set_shader_parameter("terrain_gain", terrain_gain)
	material.set_shader_parameter("terrain_height_offset", terrain_height_offset)
	material.set_shader_parameter("erosion_scale", scale)
	material.set_shader_parameter("erosion_strength", strength)
	material.set_shader_parameter("gully_weight", gully_weight)
	material.set_shader_parameter("detail", detail)
	material.set_shader_parameter("rounding", rounding)
	material.set_shader_parameter("onset", onset)
	material.set_shader_parameter("assumed_slope", assumed_slope)
	material.set_shader_parameter("cell_scale", cell_scale)
	material.set_shader_parameter("normalization", normalization)
	material.set_shader_parameter("erosion_octaves", octaves)
	material.set_shader_parameter("erosion_lacunarity", lacunarity)
	material.set_shader_parameter("erosion_gain", gain)
