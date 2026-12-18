extends SceneTree
# Checks that the GPU compute shader and the GDScript CPU fallback agree.
# Needs a GPU, so run WITHOUT --headless:   godot -s tests/test_parity.gd
func _init() -> void:
	if not ErosionFilterGPU.is_supported():
		print("SKIP  no RenderingDevice (run without --headless, Forward+ or Mobile renderer)")
		quit(0)
		return
	var fails := 0
	for mode in [ErosionFilterSettings.MODE_GENERATE, ErosionFilterSettings.MODE_FILTER]:
		var s := ErosionFilterSettings.new()
		s.random_seed = 1337
		var size := Vector2i(64, 64)
		var padded := PackedFloat32Array()
		if mode == ErosionFilterSettings.MODE_FILTER:
			padded.resize((size.x + 2) * (size.y + 2))
			for y in size.y + 2:
				for x in size.x + 2:
					padded[y * (size.x + 2) + x] = 40.0 * sin(x * 0.11) * cos(y * 0.07) + x * 0.8
		var params := s.pack_params(mode, size, Vector2(-1500, -900), 2.0, -40.0, 90.0)
		var gpu := ErosionFilterGPU.new()
		var a: Dictionary = gpu.run(params, size, padded)
		gpu.cleanup()
		var b: Dictionary = ErosionFilterCPU.new().run(params, size, padded)
		var worst := 0.0
		for i in a.heights.size():
			worst = maxf(worst, absf(a.heights[i] - b.heights[i]))
		var ok := worst < 0.01
		if not ok: fails += 1
		print("%s  mode %d: GPU vs CPU max height difference %.5f m" % ["PASS" if ok else "FAIL", mode, worst])
	quit(fails)
