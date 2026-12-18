# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at
# https://mozilla.org/MPL/2.0/.
@tool
@icon("res://addons/terrain_erosion_filter/icon.svg")
class_name Terrain3DErosionBaker
extends Node
## Bakes Rune Skovbo Johansen's Advanced Terrain Erosion Filter into a Terrain3D heightmap.
##
## Add this node anywhere in a scene, point [member terrain] at your Terrain3D node, and press
## one of the buttons in the inspector:[br]
## - [b]Generate Eroded Terrain[/b] creates new terrain (like the Shadertoy) in the chosen regions.[br]
## - [b]Erode Existing Terrain[/b] runs the filter over the heights you already have.[br]
## Save the scene afterwards to write the Terrain3D region files.

## The Terrain3D node to write into.
@export var terrain: Node:
	set(value):
		terrain = value
		update_configuration_warnings()
## Filter parameters. Save it as a .tres to reuse presets.
@export var settings: ErosionFilterSettings

@export_group("Generate")
## First region location (inclusive) to generate, in Terrain3D region grid coordinates.
@export var region_from := Vector2i(-1, -1)
## Last region location (inclusive). (-1,-1) to (0,0) gives 2x2 regions around the origin.
@export var region_to := Vector2i(0, 0)
@export_tool_button("Generate Eroded Terrain", "Terrain") var generate_button := generate

@export_group("Erode Existing")
@export_tool_button("Erode Existing Terrain", "Terrain") var erode_button := erode_existing

@export_group("Output")
## Use the compute shader when available (Forward+ / Mobile). Falls back to the CPU otherwise.
@export var use_gpu := true
## Optional: save the ridge map (-1 creases, +1 ridges) of the last bake. Use .exr for full
## precision or .png for an 8-bit preview. Pixel (0,0) is the first baked region's corner.
@export_file("*.exr", "*.png") var ridge_map_path := ""
## Optional: a ShaderMaterial using erosion_preview.gdshader that should follow [member settings].
@export var preview_material: ShaderMaterial
@export_tool_button("Undo Last Bake", "UndoRedo") var undo_button := undo_last_bake

const TYPE_HEIGHT := 0  # Terrain3DRegion.TYPE_HEIGHT

var _backup := {}  # Vector2i -> Image
var _created: Array[Vector2i] = []


func _ready() -> void:
	if settings == null:
		settings = ErosionFilterSettings.new()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() and preview_material and settings:
		settings.apply_to_preview_material(preview_material)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not ClassDB.class_exists("Terrain3D"):
		warnings.append("Terrain3D is not installed. Install it from the Asset Library (see README).")
	elif terrain == null or not terrain.is_class("Terrain3D"):
		warnings.append("Assign a Terrain3D node to 'terrain'.")
	return warnings


## Creates eroded terrain in every region from [member region_from] to [member region_to].
func generate() -> void:
	if not _check_terrain():
		return
	var data: Object = terrain.data
	var rs: int = terrain.region_size
	var vs: float = terrain.vertex_spacing
	var runner := _make_runner()
	_begin_bake()
	var start := Time.get_ticks_msec()
	var lo := Vector2i(mini(region_from.x, region_to.x), mini(region_from.y, region_to.y))
	var hi := Vector2i(maxi(region_from.x, region_to.x), maxi(region_from.y, region_to.y))
	var ridge := _RidgeCanvas.new(lo, hi, rs)
	for ry in range(lo.y, hi.y + 1):
		for rx in range(lo.x, hi.x + 1):
			var loc := Vector2i(rx, ry)
			var origin := Vector2(loc * rs) * vs
			var params := settings.pack_params(ErosionFilterSettings.MODE_GENERATE,
					Vector2i(rs, rs), origin, vs, 0.0, 0.0)
			var result: Dictionary = runner.run(params, Vector2i(rs, rs))
			if result.is_empty():
				_end_runner(runner)
				return
			var region: Object = data.get_region(loc)
			if region == null or region.deleted:
				region = data.add_region_blank(loc, false)
				_created.append(loc)
			else:
				_backup[loc] = (region.get_map(TYPE_HEIGHT) as Image).duplicate()
			_write_heights(region, rs, result.heights)
			ridge.put(loc, result.ridge)
	_end_runner(runner)
	_finish_bake(data)
	ridge.save(ridge_map_path)
	print("Erosion filter: generated %d region(s) in %.2f s (%s)." % [
			(hi.x - lo.x + 1) * (hi.y - lo.y + 1), (Time.get_ticks_msec() - start) / 1000.0,
			"GPU" if runner is ErosionFilterGPU else "CPU"])


## Runs the erosion filter over every active region's existing heights.
func erode_existing() -> void:
	if not _check_terrain():
		return
	var data: Object = terrain.data
	var rs: int = terrain.region_size
	var vs: float = terrain.vertex_spacing
	var regions: Array = data.get_regions_active()
	if regions.is_empty():
		push_warning("Erosion filter: the terrain has no regions to erode.")
		return

	var valley := settings.valley_altitude
	var peak := settings.peak_altitude
	if is_equal_approx(valley, peak):
		data.calc_height_range(true)
		var range_v: Vector2 = data.get_height_range()
		valley = range_v.x
		peak = range_v.y
	if is_equal_approx(valley, peak):
		peak = valley + 1.0

	var start := Time.get_ticks_msec()
	# Pass 1: read every region (with a 1-pixel border from its neighbors) before writing any.
	var inputs := {}
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for region in regions:
		var loc: Vector2i = region.location
		lo = Vector2i(mini(lo.x, loc.x), mini(lo.y, loc.y))
		hi = Vector2i(maxi(hi.x, loc.x), maxi(hi.y, loc.y))
		inputs[loc] = _read_padded(data, region, rs, vs)

	var runner := _make_runner()
	_begin_bake()
	var ridge := _RidgeCanvas.new(lo, hi, rs)
	# Pass 2: filter and write.
	for region in regions:
		var loc: Vector2i = region.location
		var origin := Vector2(loc * rs) * vs
		var params := settings.pack_params(ErosionFilterSettings.MODE_FILTER,
				Vector2i(rs, rs), origin, vs, valley, peak)
		var result: Dictionary = runner.run(params, Vector2i(rs, rs), inputs[loc])
		if result.is_empty():
			_end_runner(runner)
			return
		_backup[loc] = (region.get_map(TYPE_HEIGHT) as Image).duplicate()
		_write_heights(region, rs, result.heights)
		ridge.put(loc, result.ridge)
	_end_runner(runner)
	_finish_bake(data)
	ridge.save(ridge_map_path)
	print("Erosion filter: eroded %d region(s) in %.2f s (%s). Valley %.1f m, peak %.1f m." % [
			regions.size(), (Time.get_ticks_msec() - start) / 1000.0,
			"GPU" if runner is ErosionFilterGPU else "CPU", valley, peak])


## Restores the heights from before the last Generate / Erode (in this editor session).
func undo_last_bake() -> void:
	if not _check_terrain():
		return
	if _backup.is_empty() and _created.is_empty():
		push_warning("Erosion filter: nothing to undo.")
		return
	var data: Object = terrain.data
	for loc in _created:
		data.remove_regionl(loc, false)
	for loc in _backup:
		var region: Object = data.get_region(loc)
		if region:
			region.set_map(TYPE_HEIGHT, _backup[loc])
			region.calc_height_range()
			region.modified = true
			region.edited = true
	_backup.clear()
	_created.clear()
	_finish_bake(data)
	print("Erosion filter: restored previous heights.")


# --- internals ---------------------------------------------------------------------------

func _check_terrain() -> bool:
	if not ClassDB.class_exists("Terrain3D"):
		push_error("Erosion filter: Terrain3D is not installed.")
		return false
	if terrain == null or not terrain.is_class("Terrain3D"):
		push_error("Erosion filter: assign a Terrain3D node to 'terrain'.")
		return false
	if terrain.data == null:
		push_error("Erosion filter: the Terrain3D node has no data yet.")
		return false
	if settings == null:
		settings = ErosionFilterSettings.new()
	var wavelength := settings.finest_gully_wavelength()
	var spacing: float = terrain.vertex_spacing
	if wavelength < 3.0 * spacing:
		push_warning(("Erosion filter: the smallest gullies are %.1f m wide but Terrain3D vertices are %.1f m " +
				"apart, so they will alias. Raise world_scale or scale, or lower octaves.") % [wavelength, spacing])
	return true


func _make_runner() -> RefCounted:
	if use_gpu and ErosionFilterGPU.is_supported():
		var gpu := ErosionFilterGPU.new()
		if gpu.is_ready():
			return gpu
		push_warning("Erosion filter: GPU unavailable (%s). Using the CPU instead." % gpu.error)
		gpu.cleanup()
	elif use_gpu:
		print("Erosion filter: no RenderingDevice (Compatibility renderer?), using the CPU. This is slower.")
	return ErosionFilterCPU.new()


func _end_runner(runner: RefCounted) -> void:
	if runner is ErosionFilterGPU:
		runner.cleanup()


func _begin_bake() -> void:
	_backup.clear()
	_created.clear()


func _finish_bake(data: Object) -> void:
	data.update_maps(TYPE_HEIGHT, true, false)
	data.calc_height_range(false)
	if Engine.is_editor_hint() and Engine.has_singleton("EditorInterface"):
		Engine.get_singleton("EditorInterface").mark_scene_as_unsaved()


func _write_heights(region: Object, rs: int, heights: PackedFloat32Array) -> void:
	var img := Image.create_from_data(rs, rs, false, Image.FORMAT_RF, heights.to_byte_array())
	region.set_map(TYPE_HEIGHT, img)
	region.calc_height_range()
	region.modified = true
	region.edited = true


func _read_padded(data: Object, region: Object, rs: int, vs: float) -> PackedFloat32Array:
	var img: Image = region.get_map(TYPE_HEIGHT)
	if img.get_format() != Image.FORMAT_RF:
		img = img.duplicate()
		img.convert(Image.FORMAT_RF)
	var inner := img.get_data().to_float32_array()
	var pw := rs + 2
	var padded := PackedFloat32Array()
	padded.resize(pw * pw)
	for y in rs:
		for x in rs:
			padded[(y + 1) * pw + (x + 1)] = inner[y * rs + x]
	# Border: read from neighboring regions, or clamp to the edge if there is none (or a hole).
	var base: Vector2i = region.location * rs
	var border: Array[Vector2i] = []
	for x in range(-1, rs + 1):
		border.append(Vector2i(x, -1))
		border.append(Vector2i(x, rs))
	for y in rs:
		border.append(Vector2i(-1, y))
		border.append(Vector2i(rs, y))
	for e in border:
		var world := Vector2(base + e) * vs
		var h: float = data.get_height(Vector3(world.x, 0.0, world.y))
		if is_nan(h):
			var c := Vector2i(clampi(e.x, 0, rs - 1), clampi(e.y, 0, rs - 1))
			h = inner[c.y * rs + c.x]
		padded[(e.y + 1) * pw + (e.x + 1)] = h
	return padded


class _RidgeCanvas:
	var lo: Vector2i
	var rs: int
	var image: Image

	func _init(p_lo: Vector2i, p_hi: Vector2i, p_rs: int) -> void:
		lo = p_lo
		rs = p_rs
		var count := p_hi - p_lo + Vector2i.ONE
		image = Image.create_empty(count.x * rs, count.y * rs, false, Image.FORMAT_RF)

	func put(loc: Vector2i, ridge: PackedFloat32Array) -> void:
		var tile := Image.create_from_data(rs, rs, false, Image.FORMAT_RF, ridge.to_byte_array())
		image.blit_rect(tile, Rect2i(0, 0, rs, rs), (loc - lo) * rs)

	func save(path: String) -> void:
		if path.is_empty():
			return
		var err := OK
		if path.get_extension().to_lower() == "exr":
			err = image.save_exr(path, true)
		else:
			var values := image.get_data().to_float32_array()
			var bytes := PackedByteArray()
			bytes.resize(values.size())
			for i in values.size():
				bytes[i] = int(clampf(values[i] * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			var preview := Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_L8, bytes)
			err = preview.save_png(path)
		if err != OK:
			push_error("Erosion filter: could not save ridge map to %s (error %d)." % [path, err])
		else:
			print("Erosion filter: saved ridge map to ", path)
