# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at
# https://mozilla.org/MPL/2.0/.
#
# CPU (GDScript) version of shaders/erosion_filter.glsl. Same math, line for line.
# ErosionFilter + PhacelleNoise: copyright (c) 2025 Rune Skovbo Johansen (MPL-2.0),
#   https://www.shadertoy.com/view/wXcfWn, via Luke Mitchell's C# port.
# noised(): copyright (c) 2017 Inigo Quilez (MIT), https://www.shadertoy.com/view/XdXBRH
@tool
class_name ErosionFilterCPU
extends RefCounted
## Slow but works everywhere (Compatibility renderer, headless, exported games).
## Roughly 50-200x slower than the GPU path; fine for a few 256x256 regions.

const TAU_F := TAU
const EPSILON := 1e-10
const M32 := 0xFFFFFFFF

# Set from params[39] at the start of run(); shared by the static noise helpers.
static var _hash_mode := 0

var _p: PackedFloat32Array
var _size: Vector2i
var _padded: PackedFloat32Array
var _rows_h: Array = []
var _rows_r: Array = []


## Same contract as ErosionFilterGPU.run(). Uses all CPU cores.
func run(params: PackedFloat32Array, size: Vector2i, padded_heights := PackedFloat32Array()) -> Dictionary:
	_p = params
	_hash_mode = int(params[39])
	_size = size
	_padded = padded_heights
	_rows_h.resize(size.y)
	_rows_r.resize(size.y)
	var task := WorkerThreadPool.add_group_task(_process_row, size.y, -1, true, "Erosion filter (CPU)")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var heights := PackedFloat32Array()
	var ridge := PackedFloat32Array()
	for y in size.y:
		heights.append_array(_rows_h[y])
		ridge.append_array(_rows_r[y])
	_rows_h.clear()
	_rows_r.clear()
	return {"heights": heights, "ridge": ridge}


func _process_row(y: int) -> void:
	var row_h := PackedFloat32Array()
	var row_r := PackedFloat32Array()
	row_h.resize(_size.x)
	row_r.resize(_size.x)
	for x in _size.x:
		var out := sample_pixel(x, y)
		row_h[x] = out.x
		row_r[x] = out.y
	_rows_h[y] = row_h
	_rows_r[y] = row_r


func _read_padded(x: int, y: int) -> float:
	return _padded[(y + 1) * (_size.x + 2) + (x + 1)]


## Returns (height in meters, ridge map) for one output pixel. Mirrors main() in the shader.
func sample_pixel(x: int, y: int) -> Vector2:
	var p := _p
	var world_scale := maxf(p[33], EPSILON)
	var world_xz := Vector2(p[30], p[31]) + Vector2(x, y) * p[32]
	var pos := world_xz / world_scale
	var rseed := p[26]
	var mode := int(p[27])

	var n: Vector3
	var fade_target: float
	var original_m := 0.0
	if mode == 0:
		n = fractal_noise(pos, p[19], int(p[21]), p[22], p[23], rseed)
		n *= p[20]
		fade_target = clampf(n.x / (p[20] * 0.6), -1.0, 1.0)
		n = n * 0.5 + Vector3(0.5, 0.0, 0.0)
	else:
		original_m = _read_padded(x, y)
		var slope := Vector2(_read_padded(x + 1, y) - _read_padded(x - 1, y),
				_read_padded(x, y + 1) - _read_padded(x, y - 1)) / (2.0 * maxf(p[32], EPSILON))
		n = Vector3(original_m / world_scale, slope.x, slope.y)
		var t := (original_m - p[36]) / maxf(p[37] - p[36], EPSILON)
		fade_target = clampf(t * 2.0 - 1.0, -1.0, 1.0)

	var result := erosion_filter(pos, n, fade_target,
			p[1], p[2], p[3], Vector4(p[4], p[5], p[6], p[7]), Vector4(p[8], p[9], p[10], p[11]),
			Vector2(p[12], p[13]), p[0], int(p[16]), p[17], p[18], p[14], p[15], rseed)
	var h: Vector4 = result[0]
	var ridge: float = result[1]
	var offset := lerpf(p[24], -fade_target, p[25]) * h.w
	var out_m: float
	if mode == 0:
		out_m = (n.x + h.x + offset - 0.5) * world_scale * p[34] + p[35]
	else:
		out_m = original_m + (h.x + offset) * world_scale * p[38]
	return Vector2(out_m, ridge)


static func _fract(v: float) -> float:
	return v - floorf(v)


static func hash2(v: Vector2, rseed: float) -> Vector2:
	if _hash_mode == 1:
		var x := float(v.x) + rseed * 0.06711056
		var y := float(v.y) + rseed * 0.00583715
		x = x * 0.3183099 + 0.3678794
		y = y * 0.3678794 + 0.3183099
		var t := _fract(x * y * (x + y))
		return Vector2(-1.0 + 2.0 * _fract(16.0 * 0.3183099 * t), -1.0 + 2.0 * _fract(16.0 * 0.3678794 * t))
	var s := int(rseed) & M32
	var hx := (int(floorf(v.x + 0.5)) + s * 22695477) & M32
	var hy := (int(floorf(v.y + 0.5)) + s * 1664525) & M32
	hx = (hx * 1664525 + 1013904223) & M32
	hy = (hy * 1664525 + 1013904223) & M32
	hx = (hx + hy * 1664525) & M32
	hy = (hy + hx * 1664525) & M32
	hx ^= hx >> 16
	hy ^= hy >> 16
	hx = (hx + hy * 1664525) & M32
	hy = (hy + hx * 1664525) & M32
	hx ^= hx >> 16
	hy ^= hy >> 16
	return Vector2(hx * (2.0 / 4294967295.0) - 1.0, hy * (2.0 / 4294967295.0) - 1.0)


static func noised(pos: Vector2, rseed: float) -> Vector3:
	var i := pos.floor()
	var f := pos - i
	var u := f * f * f * (f * (f * 6.0 - Vector2(15.0, 15.0)) + Vector2(10.0, 10.0))
	var du := 30.0 * f * f * (f * (f - Vector2(2.0, 2.0)) + Vector2.ONE)
	var ga := hash2(i, rseed)
	var gb := hash2(i + Vector2(1, 0), rseed)
	var gc := hash2(i + Vector2(0, 1), rseed)
	var gd := hash2(i + Vector2(1, 1), rseed)
	var va := ga.dot(f)
	var vb := gb.dot(f - Vector2(1, 0))
	var vc := gc.dot(f - Vector2(0, 1))
	var vd := gd.dot(f - Vector2(1, 1))
	var k := va - vb - vc + vd
	var d := ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd) \
			+ du * (Vector2(u.y, u.x) * k + Vector2(vb, vc) - Vector2(va, va))
	return Vector3(va + u.x * (vb - va) + u.y * (vc - va) + u.x * u.y * k, d.x, d.y)


static func fractal_noise(pos: Vector2, freq: float, octaves: int, lacunarity: float, gain: float, rseed: float) -> Vector3:
	var n := Vector3.ZERO
	var nf := freq
	var na := 1.0
	for i in octaves:
		var o := noised(pos * nf, rseed)
		n.x += o.x * na
		n.y += o.y * na * nf
		n.z += o.z * na * nf
		na *= gain
		nf *= lacunarity
	return n


static func phacelle_noise(pos: Vector2, norm_dir: Vector2, freq: float, offset: float, normalization: float, rseed: float) -> Vector4:
	var side_dir := Vector2(-norm_dir.y, norm_dir.x) * freq * TAU_F
	offset *= TAU_F
	var p_int := pos.floor()
	var p_frac := pos - p_int
	var phase_dir := Vector2.ZERO
	var weight_sum := 0.0
	for i in range(-1, 3):
		for j in range(-1, 3):
			var grid_offset := Vector2(i, j)
			var random_offset := hash2(p_int + grid_offset, rseed) * 0.5
			var v := p_frac - grid_offset - random_offset
			var weight := maxf(0.0, exp(-v.dot(v) * 2.0) - 0.01111)
			weight_sum += weight
			var wave_input := v.dot(side_dir) + offset
			phase_dir += Vector2(cos(wave_input), sin(wave_input)) * weight
	var interpolated := phase_dir / weight_sum
	var magnitude := maxf(1.0 - normalization, interpolated.length())
	var r := interpolated / magnitude
	return Vector4(r.x, r.y, side_dir.x, side_dir.y)


static func _ease_out(t: float) -> float:
	var v := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - v * v


static func _smooth_start(t: float, smoothing: float) -> float:
	if t >= smoothing:
		return t - 0.5 * smoothing
	return 0.5 * t * t / smoothing


static func _pow_inv(t: float, power: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), power)


## Returns [Vector4(height delta, slope delta x, slope delta y, magnitude), ridge_map].
static func erosion_filter(pos: Vector2, height_and_slope: Vector3, fade_target: float,
		strength: float, gully_weight: float, detail: float, rounding: Vector4, onset: Vector4,
		assumed_slope: Vector2, scale: float, octaves: int, lacunarity: float,
		gain: float, cell_scale: float, normalization: float, rseed: float) -> Array:
	strength *= scale
	fade_target = clampf(fade_target, -1.0, 1.0)
	var input := height_and_slope
	var hs := height_and_slope
	var freq := 1.0 / (scale * cell_scale)
	var slope := Vector2(hs.y, hs.z)
	var slope_length := maxf(slope.length(), EPSILON)
	var magnitude := 0.0
	var rounding_mult := 1.0

	var rounding_for_input := lerpf(rounding.y, rounding.x, clampf(fade_target + 0.5, 0.0, 1.0)) * rounding.z
	var combi_mask := _ease_out(_smooth_start(slope_length * onset.x, rounding_for_input * onset.x))
	var ridge_map_combi_mask := _ease_out(slope_length * onset.z)
	var ridge_map_fade_target := fade_target
	var gully_slope := slope.lerp(slope / slope_length * assumed_slope.x, assumed_slope.y)

	for i in octaves:
		var gl := gully_slope.length()
		var dir := gully_slope / gl if absf(gl) > 1e-10 else gully_slope
		var ph := phacelle_noise(pos * freq, dir, cell_scale, 0.25, normalization, rseed)
		ph.z *= -freq
		ph.w *= -freq
		var sloping := absf(ph.y)
		gully_slope += signf(ph.y) * Vector2(ph.z, ph.w) * strength * gully_weight
		var gullies := Vector3(ph.x, ph.y * ph.z, ph.y * ph.w)
		var faded := Vector3(fade_target, 0.0, 0.0).lerp(gullies * gully_weight, combi_mask)
		hs += faded * strength
		magnitude += strength
		fade_target = faded.x
		var rounding_for_octave := lerpf(rounding.y, rounding.x, clampf(ph.x + 0.5, 0.0, 1.0)) * rounding_mult
		var new_mask := _ease_out(_smooth_start(sloping * onset.y, rounding_for_octave * onset.y))
		combi_mask = _pow_inv(combi_mask, detail) * new_mask
		ridge_map_fade_target = lerpf(ridge_map_fade_target, gullies.x, ridge_map_combi_mask)
		ridge_map_combi_mask *= _ease_out(sloping * onset.w)
		strength *= gain
		freq *= lacunarity
		rounding_mult *= rounding.w

	var ridge_map := ridge_map_fade_target * (1.0 - ridge_map_combi_mask)
	var d := hs - input
	return [Vector4(d.x, d.y, d.z, magnitude), ridge_map]
