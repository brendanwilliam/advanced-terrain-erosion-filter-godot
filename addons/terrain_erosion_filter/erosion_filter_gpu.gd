# This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.
# If a copy of the MPL was not distributed with this file, You can obtain one at
# https://mozilla.org/MPL/2.0/.
@tool
class_name ErosionFilterGPU
extends RefCounted
## Runs shaders/erosion_filter.glsl on a local RenderingDevice.
##
## Needs the Forward+ or Mobile renderer. With the Compatibility renderer there is no
## RenderingDevice; use ErosionFilterCPU instead (Terrain3DErosionBaker does this automatically).

const SHADER_PATH := "res://addons/terrain_erosion_filter/shaders/erosion_filter.glsl"
const GROUP_SIZE := 8

var _rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var error := ""


static func is_supported() -> bool:
	return RenderingServer.get_rendering_device() != null


func _init() -> void:
	if not is_supported():
		error = "No RenderingDevice (Compatibility renderer or headless)."
		return
	_rd = RenderingServer.create_local_rendering_device()
	if _rd == null:
		error = "Could not create a local RenderingDevice."
		return
	var file := load(SHADER_PATH) as RDShaderFile
	if file == null:
		error = "Could not load %s. Make sure it was imported as a compute shader." % SHADER_PATH
		return
	var spirv := file.get_spirv()
	if spirv.compile_error_compute != "":
		error = "Compute shader compile error:\n" + spirv.compile_error_compute
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():
		error = "Could not create the compute shader."
		return
	_pipeline = _rd.compute_pipeline_create(_shader)


func is_ready() -> bool:
	return error == "" and _pipeline.is_valid()


## Runs the filter over a width x height grid.
## [param params] comes from [method ErosionFilterSettings.pack_params].
## [param padded_heights] holds (width + 2) * (height + 2) input heights in meters (filter mode),
## or may be empty (generate mode).
## Returns { "heights": PackedFloat32Array, "ridge": PackedFloat32Array }, or {} on error.
func run(params: PackedFloat32Array, size: Vector2i, padded_heights := PackedFloat32Array()) -> Dictionary:
	if not is_ready():
		push_error("ErosionFilterGPU: " + error)
		return {}
	var count := size.x * size.y
	var in_data := padded_heights
	if in_data.is_empty():
		in_data = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var out_bytes := PackedByteArray()
	out_bytes.resize(count * 4)

	var in_buf := _rd.storage_buffer_create(in_data.size() * 4, in_data.to_byte_array())
	var out_h_buf := _rd.storage_buffer_create(out_bytes.size(), out_bytes)
	var out_r_buf := _rd.storage_buffer_create(out_bytes.size(), out_bytes)
	var param_buf := _rd.storage_buffer_create(params.size() * 4, params.to_byte_array())

	var uniforms: Array[RDUniform] = []
	var buffers := [in_buf, out_h_buf, out_r_buf, param_buf]
	for i in buffers.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = i
		u.add_id(buffers[i])
		uniforms.append(u)
	var uniform_set := _rd.uniform_set_create(uniforms, _shader, 0)

	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	_rd.compute_list_dispatch(list,
			ceili(size.x / float(GROUP_SIZE)), ceili(size.y / float(GROUP_SIZE)), 1)
	_rd.compute_list_end()
	_rd.submit()
	_rd.sync()

	var result := {
		"heights": _rd.buffer_get_data(out_h_buf).to_float32_array(),
		"ridge": _rd.buffer_get_data(out_r_buf).to_float32_array(),
	}
	_rd.free_rid(uniform_set)
	for b in buffers:
		_rd.free_rid(b)
	return result


func cleanup() -> void:
	if _rd == null:
		return
	if _pipeline.is_valid():
		_rd.free_rid(_pipeline)
	if _shader.is_valid():
		_rd.free_rid(_shader)
	_rd.free()
	_rd = null
