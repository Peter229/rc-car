extends Node3D

@onready var debug_car: RigidBody3D = $".."

var rotation_offset := Vector3.ZERO

var joystick_sensitivity = 3.0

func _process(_delta: float) -> void:
	pass
	#global_rotation.z = 0.0
	#global_position = lerp(global_position, debug_car.global_position, 0.05)

func _physics_process(delta: float) -> void:
	
	#Pitch
	rotation_offset.x = Input.get_axis("look_down", "look_up") * joystick_sensitivity * delta
	global_rotation.x = clampf(global_rotation.x + rotation_offset.x, -PI / 2.0, PI / 2.0)
	#Yaw
	rotation_offset.y = Input.get_axis("look_left", "look_right") * joystick_sensitivity * delta
	global_rotation.y = wrapf(global_rotation.y - rotation_offset.y, 0.0, PI * 2.0)

	global_position = lerp(global_position, debug_car.global_position, 10.0 * delta)
