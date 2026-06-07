extends Node3D

@onready var debug_car: RigidBody3D = $".."

func _process(_delta: float) -> void:
	pass
	#global_rotation.z = 0.0
	#global_position = lerp(global_position, debug_car.global_position, 0.05)

func _physics_process(delta: float) -> void:
	global_rotation = global_rotation.slerp(debug_car.global_rotation, 10.0 * delta)
	global_position = lerp(global_position, debug_car.global_position, 10.0 * delta)

func _input(event: InputEvent) -> void:
	
	if event is InputEventMouseMotion:
		#Pitch
		global_rotation.x = clampf(global_rotation.x - (event.relative.y * GlobalScript.MOUSE_SENSITIVITY), -PI / 2.0, PI / 2.0)
		#Yaw
		global_rotation.y = wrapf(global_rotation.y - (event.relative.x * GlobalScript.MOUSE_SENSITIVITY), 0.0, PI * 2.0)
