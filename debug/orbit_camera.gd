extends Node3D

func _process(_delta: float) -> void:
	global_rotation.z = 0.0

func _input(event: InputEvent) -> void:
	
	if event is InputEventMouseMotion:
		#Pitch
		global_rotation.x = clampf(global_rotation.x - (event.relative.y * GlobalScript.MOUSE_SENSITIVITY), -PI / 2.0, PI / 2.0)
		#Yaw
		global_rotation.y = wrapf(global_rotation.y - (event.relative.x * GlobalScript.MOUSE_SENSITIVITY), 0.0, PI * 2.0)
