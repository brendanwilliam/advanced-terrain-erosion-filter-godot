extends SceneTree
# Integration test against the real Terrain3D GDExtension.
# Run from the project folder (Terrain3D must be installed in addons/terrain_3d):
#   godot --headless -s tests/test_terrain3d.gd     (CPU path)
#   godot -s tests/test_terrain3d.gd                (GPU path, needs a window / GPU)
var fails := 0
func check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond: fails += 1

func _init() -> void:
	await process_frame
	var terrain = ClassDB.instantiate("Terrain3D")
	terrain.vertex_spacing = 2.0
	root.add_child(terrain)
	await process_frame
	var rs: int = terrain.region_size
	var baker := Terrain3DErosionBaker.new()
	baker.terrain = terrain
	baker.region_from = Vector2i(-1, -1)
	baker.region_to = Vector2i(0, 0)
	baker.ridge_map_path = "/tmp/t3d_ridge.png"
	root.add_child(baker)
	await process_frame
	check(baker._get_configuration_warnings().is_empty(), "no configuration warnings")

	baker.generate()
	var data = terrain.data
	check(data.get_region_count() == 4, "generate created 4 regions (got %d)" % data.get_region_count())
	# Compare against direct CPU samples at known world positions (incl. across region borders).
	var s := baker.settings
	var cpu := ErosionFilterCPU.new()
	var worst := 0.0
	for w in [Vector2(-128, -128), Vector2(-2, -2), Vector2(0, 0), Vector2(62, 126), Vector2(-64, 30), Vector2(100, -50)]:
		var loc := Vector2i(floori(w.x / (rs * 2.0)), floori(w.y / (rs * 2.0)))
		var px := Vector2i((w / 2.0).round()) - loc * rs
		var params := s.pack_params(0, Vector2i(rs, rs), Vector2(loc * rs) * 2.0, 2.0, 0, 0)
		cpu._p = params; cpu._size = Vector2i(rs, rs)
		var expect := cpu.sample_pixel(px.x, px.y).x
		var got: float = data.get_height(Vector3(w.x, 0, w.y))
		worst = maxf(worst, absf(expect - got))
	check(worst < 0.01, "heights land at the right world positions (max error %.5f m)" % worst)
	var hr: Vector2 = data.get_height_range()
	check(hr.y > hr.x and hr.y - hr.x > 5.0, "height range updated: %s" % hr)
	check(FileAccess.file_exists("/tmp/t3d_ridge.png"), "ridge map saved")
	var img := Image.load_from_file("/tmp/t3d_ridge.png")
	check(img != null and img.get_size() == Vector2i(2 * rs, 2 * rs), "ridge map covers 2x2 regions (%s)" % img.get_size())
	var r0 = data.get_region(Vector2i(0, 0))
	check(r0.modified, "region marked modified (will be saved)")

	# Erode existing: should change heights, keep continuity at region seams.
	var before: float = data.get_height(Vector3(10, 0, 10))
	baker.ridge_map_path = ""
	baker.erode_existing()
	var after: float = data.get_height(Vector3(10, 0, 10))
	check(absf(after - before) > 1e-4, "erode_existing changed heights (%.3f -> %.3f)" % [before, after])
	# The step across the x=0 region seam should look like any other column step.
	var seam := _mean_step(data, -2.0)
	var interior := (_mean_step(data, -6.0) + _mean_step(data, 4.0)) * 0.5
	check(seam < interior * 1.5, "no seam at region border (seam %.3f m vs interior %.3f m)" % [seam, interior])

	baker.undo_last_bake()
	var restored: float = data.get_height(Vector3(10, 0, 10))
	check(absf(restored - before) < 1e-5, "undo restored heights (%.4f vs %.4f)" % [restored, before])
	baker.generate()
	baker.undo_last_bake()
	check(data.get_region_count() == 4, "undo after generate over existing regions keeps them")

	# Fresh terrain: undo removes regions that generate created.
	var t2 = ClassDB.instantiate("Terrain3D"); root.add_child(t2)
	await process_frame
	baker.terrain = t2; baker.region_from = Vector2i(0, 0); baker.region_to = Vector2i(0, 0)
	baker.generate()
	check(t2.data.get_region_count() == 1, "generated 1 region on fresh terrain")
	baker.undo_last_bake()
	check(t2.data.get_regions_active().size() == 0, "undo removed the created region")

	# Saving region files.
	DirAccess.make_dir_recursive_absolute("/tmp/t3d_save")
	terrain.data_directory = "/tmp/t3d_save"
	terrain.data.save_directory("/tmp/t3d_save")
	check(DirAccess.get_files_at("/tmp/t3d_save").size() >= 4, "region files saved: %s" % [DirAccess.get_files_at("/tmp/t3d_save")])
	print("FAILURES: ", fails)
	quit(fails)


func _mean_step(data: Object, x: float) -> float:
	var acc := 0.0
	for zi in range(-60, 60):
		acc += absf(data.get_height(Vector3(x + 2.0, 0, zi * 2.0)) - data.get_height(Vector3(x, 0, zi * 2.0)))
	return acc / 120.0
