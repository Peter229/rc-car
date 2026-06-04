extends Camera3D

const SPEED := 10.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	
	var input_plane := Input.get_vector("left", "right", "forward", "backward")
	var input_vertical := Input.get_axis("down", "up")
	
	var input_direction := Vector3(input_plane.x, input_vertical, input_plane.y)
	
	var movement_direction := global_basis * input_direction
	
	var speed = SPEED * 3.0 if Input.is_action_pressed("speed_up") else SPEED 
	
	global_position += movement_direction * delta * speed

func _input(event: InputEvent) -> void:
	
	if event is InputEventMouseMotion:
		#Pitch
		global_rotation.x = clampf(global_rotation.x - (event.relative.y * GlobalScript.MOUSE_SENSITIVITY), -PI / 2.0, PI / 2.0)
		#Yaw
		global_rotation.y = wrapf(global_rotation.y - (event.relative.x * GlobalScript.MOUSE_SENSITIVITY), 0.0, PI * 2.0)
