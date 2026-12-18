# Orbit camera for the erosion preview demo.
# Drag with the left mouse button to orbit, scroll to zoom, press R to toggle the ridge map.
extends Node3D

@export var target := Vector3(0, -20, 0)
@export var distance := 1400.0
@export var auto_rotate_speed := 0.05

var _yaw := 0.6
var _pitch := -0.55
@onready var _camera: Camera3D = $Camera3D
@onready var _terrain: MeshInstance3D = $Terrain


func _process(delta: float) -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw += auto_rotate_speed * delta
	var offset := Basis.from_euler(Vector3(_pitch, _yaw, 0)) * Vector3(0, 0, distance)
	_camera.global_position = target + offset
	_camera.look_at(target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_yaw -= event.relative.x * 0.005
		_pitch = clampf(_pitch - event.relative.y * 0.005, -1.45, -0.05)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(200.0, distance * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(5000.0, distance * 1.1)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		var mat := _terrain.get_surface_override_material(0) as ShaderMaterial
		if mat == null:
			mat = _terrain.mesh.surface_get_material(0) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("show_ridge_map", not mat.get_shader_parameter("show_ridge_map"))
