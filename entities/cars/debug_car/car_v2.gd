extends RigidBody3D

@onready var steering_right_wheel: Node3D = $debug_car/SteeringRightWheel
@onready var steering_left_wheel: Node3D = $debug_car/SteeringLeftWheel
@onready var steering_right_back_wheel: Node3D = $debug_car/SteeringRightBackWheel
@onready var steering_left_back_wheel: Node3D = $debug_car/SteeringLeftBackWheel

@onready var wheel_right_forward: MeshInstance3D = $debug_car/SteeringRightWheel/WheelRightForward
@onready var wheel_left_forward: MeshInstance3D = $debug_car/SteeringLeftWheel/WheelLeftForward
@onready var wheel_right_back: MeshInstance3D = $debug_car/SteeringRightBackWheel/WheelRightBack
@onready var wheel_left_back: MeshInstance3D = $debug_car/SteeringLeftBackWheel/WheelLeftBack

@onready var suspension_right_forward: RayCast3D = $SuspensionRightForward
@onready var suspension_right_back: RayCast3D = $SuspensionRightBack
@onready var suspension_left_forward: RayCast3D = $SuspensionLeftForward
@onready var suspension_left_back: RayCast3D = $SuspensionLeftBack

@onready var label_right_forward: Label3D = $LabelRightForward
@onready var label_left_forward: Label3D = $LabelLeftForward
@onready var label_right_back: Label3D = $LabelRightBack
@onready var label_left_back: Label3D = $LabelLeftBack

@onready var suspension_springs := [suspension_right_forward, suspension_left_forward, suspension_right_back, suspension_left_back]
@onready var wheels := [wheel_right_forward, wheel_left_forward, wheel_right_back, wheel_left_back]
@onready var steering_pivots := [steering_right_wheel, steering_left_wheel, steering_right_back_wheel, steering_left_back_wheel]
@onready var wheel_debug := [label_right_forward, label_left_forward, label_right_back, label_left_back]

@export var wheel_grip_graph_lateral: Curve;
@export var wheel_grip_graph_longitudinal: Curve;

@export var use_friction_circle: bool = true
@export var use_intergration: bool = false

var max_steering_angle := 0.5

var wheel_angular_speeds := [0.0, 0.0, 0.0, 0.0]

var suspension_forces := [0.0, 0.0, 0.0, 0.0]

var wheel_turning_angle := 0.0

var wheel_radius := 0.5

var weight_per_wheel := mass / 4.0 #In kg

var wheel_weight := 0.01 #In kg
var wheel_inertia := 0.5 * wheel_weight * (wheel_radius * wheel_radius)

var raw_wheel_steering := true

var ray_force_strength := 60.0
var ray_force_damping := 10.0

var longitudinal_slip := 0.0
var lateral_slip := 0.0

var relax_longitudinal := 0.0007
var relax_lateral := 0.00015

@export var is_ai := false
@export var target: Node3D
var ai_throttle := 0.0
var ai_brake := 0.0
var ai_turn := 0.0

func _physics_process(delta: float) -> void:
	
	if Input.is_action_just_pressed("right"):
		apply_central_impulse(global_basis.x * 50.0)
	
	if Input.is_action_pressed("speed_up"):
		var upright_spring_strength = 200.0
		var upright_spring_damper = 2.0
		var goal_rotation = shortest_rotation_quat(quaternion, Quaternion(Vector3.UP, 0.0))
		var rotation_axis = goal_rotation.get_axis().normalized()
		var rotation_angle = goal_rotation.get_angle()
		apply_torque((rotation_axis * (rotation_angle * upright_spring_strength)) - (angular_velocity * upright_spring_damper))
	
	ai_compute(delta)
	
	wheel_steer(delta)
	
	suspension_update(delta)
	
	pacejka(delta)
	
	update_wheel_visual(delta)
	
	GlobalScript.add_debug_text("VhSpeed", "Vehicle Speed: %.3f" % linear_velocity.length())
	GlobalScript.add_debug_text("WhSpeed", "Wheel Speed: %.3f" % (wheel_angular_speeds[0] * wheel_radius))
	
	DebugDraw3D.draw_arrow(global_position, global_position + linear_velocity * 3.0, Color.GREEN, 0.5, true)

func suspension_update(delta: float) -> void:
	var i = 0
	var number_of_wheels_on_ground = 0
	for suspension: RayCast3D in suspension_springs:
		suspension.force_raycast_update()
		var wheel: MeshInstance3D = wheels[i]
		var visual_offset: float = 0.5;
		if suspension.is_colliding():
			number_of_wheels_on_ground = number_of_wheels_on_ground + 1
			
			var ray_position := suspension.global_position
			var hit_position := suspension.get_collision_point()
			
			var hit_distance := ray_position.distance_to(hit_position)
			
			visual_offset = hit_distance - 0.5
			
			var spring_distance = 1.0 - hit_distance
			
			var point_velocity := get_point_velocity(ray_position)
			var relative_velocity := suspension.global_basis.y.normalized().dot(point_velocity)
			
			var force: float =  (spring_distance * ray_force_strength) - (relative_velocity * ray_force_damping)
			
			suspension_forces[i] = force
			
			apply_impulse(suspension.global_basis.y.normalized() * force * delta, ray_position - global_position)
		else:
			suspension_forces[i] = 0.0
		wheel.global_position = suspension.global_position - (suspension.global_basis.y.normalized() * visual_offset)
		i = i + 1
	
	if number_of_wheels_on_ground != 0:
		weight_per_wheel = mass / number_of_wheels_on_ground
	else:
		weight_per_wheel = 0.0

func wheel_steer(delta: float) -> void:
	var input_turn := Input.get_axis("turn_left", "turn_right") * max_steering_angle
	if raw_wheel_steering:
		wheel_turning_angle = -input_turn
	else:
		wheel_turning_angle = move_toward(wheel_turning_angle, -input_turn, 5 * delta)
	
	if is_ai && target:
		wheel_turning_angle = ai_turn
	
	steering_right_wheel.rotation.y = wheel_turning_angle
	steering_left_wheel.rotation.y = wheel_turning_angle

func update_wheel_visual(delta: float) -> void:
	var i = 0
	for wheel: MeshInstance3D in wheels:
		wheel.rotate_x(wheel_angular_speeds[i] * delta)
		i = i + 1

func shortest_rotation(from: float, to: float) -> float:
	var difference = fmod(to - from, PI * 2.0)
	return fmod(2 * difference, PI * 2.0) - difference

func get_point_velocity(point: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(point - to_global(center_of_mass))

func shortest_rotation_quat(quat_from: Quaternion, quat_to: Quaternion) -> Quaternion:
	if quat_to.dot(quat_from) < 0.0:
		return quat_to * (quat_from * -1.0).inverse()
	else:
		return quat_to * quat_from.inverse()

func pacejka(delta: float) -> void:
	
	var throttle := -Input.get_action_strength("accelerate")
	if Input.is_action_pressed("reverse"):
		throttle = throttle * -1.0
	
	var brake := Input.get_action_strength("brake")
	
	if is_ai && target:
		throttle = ai_throttle
	
	var i = 0
	for steering_pivot: Node3D in steering_pivots:
		
		var suspension: RayCast3D = suspension_springs[i]
		
		if suspension.is_colliding():
			
			var wheel_velocity := get_point_velocity(suspension.global_position)
			var longitudinal_wheel_speed := steering_pivot.global_basis.z.normalized().dot(wheel_velocity)
			
			var surface_wheel_forward := steering_pivot.global_basis.x.normalized().cross(suspension.get_collision_normal()).normalized()
			var surface_wheel_right := suspension.get_collision_normal().cross(surface_wheel_forward)
			
			#Longitudinal force
			var max_tire_force: float = suspension_forces[i]
			var suspension_force: float = suspension_forces[i] * wheel_weight
			
			var wheel_torque: float = ((wheel_angular_speeds[i] - (longitudinal_wheel_speed / wheel_radius)) * wheel_inertia) / delta
			
			wheel_torque = clampf(wheel_torque, -max_tire_force, max_tire_force)
			
			var wheel_desired_linear_speed: float = wheel_angular_speeds[i] * wheel_radius
			var wheel_speed_delta := wheel_desired_linear_speed - longitudinal_wheel_speed
			
			var longitudinal_slip_ratio := 0.0 if absf(longitudinal_wheel_speed) == 0.0 else wheel_speed_delta / absf(longitudinal_wheel_speed)
			
			#Lateral force
			var lateral_wheel_speed := steering_pivot.global_basis.x.normalized().dot(wheel_velocity)
			
			var slipAngle := atan2(absf(lateral_wheel_speed), absf(longitudinal_wheel_speed)) if !is_zero_approx(lateral_wheel_speed) else 0.0
			var normalized_slip_angle := slipAngle / (PI / 2.0)
			
			#Friction circle
			var slip_usage := sqrt(longitudinal_slip_ratio * longitudinal_slip_ratio + normalized_slip_angle * normalized_slip_angle)
			if slip_usage > 1.0 && use_friction_circle:
				longitudinal_slip_ratio = longitudinal_slip_ratio / slip_usage
				normalized_slip_angle = normalized_slip_angle / slip_usage
			
			#Longitudinal continues
			var desired_longitudinal_slip := wheel_grip_graph_longitudinal.sample(absf(longitudinal_slip_ratio)) * signf(longitudinal_slip_ratio)
			
			if use_intergration:
				var longitudinal_coeffiecent := clampf(absf(wheel_speed_delta) / relax_longitudinal * delta, 0.0, 1.0)
				longitudinal_slip += (desired_longitudinal_slip - longitudinal_slip) * (longitudinal_coeffiecent)
			else:
				longitudinal_slip = desired_longitudinal_slip
			
			var angular_acceleration := -wheel_torque / wheel_inertia
			wheel_angular_speeds[i] += angular_acceleration * delta
			
			var rolling_resistance_coeffiecent := 0.0005
			var torque_resistance: float = wheel_angular_speeds[i] * (suspension_force) * rolling_resistance_coeffiecent * -1.0
			angular_acceleration = (throttle + torque_resistance) / wheel_inertia
			wheel_angular_speeds[i] += angular_acceleration * delta
			
			angular_acceleration = brake / wheel_inertia
			wheel_angular_speeds[i] += minf(absf(wheel_angular_speeds[i]), absf(angular_acceleration) * delta) * -signf(wheel_angular_speeds[i])
			
			var longitudinal_force := surface_wheel_forward * longitudinal_slip * max_tire_force
			
			#Lateral continues
			var desired_lateral_slip := wheel_grip_graph_lateral.sample(normalized_slip_angle) * -signf(lateral_wheel_speed)
			
			if use_intergration:
				var lateral_coeffiecent := clampf(absf(wheel_speed_delta) / relax_lateral * delta, 0.0, 1.0)
				lateral_slip += (desired_lateral_slip - lateral_slip) * (lateral_coeffiecent)
			else:
				lateral_slip = desired_lateral_slip
			
			#var lower_value := max_tire_force * lateral_wheel_speed * lateral_wheel_speed
			#var upper_value := max_tire_force * lateral_wheel_speed * lateral_wheel_speed * -1.0
			#if lower_value > upper_value:
			#	var temp := upper_value
			#	upper_value = lower_value
			#	lower_value = temp
			
			#var lateral_force_local := lateral_slip * max_tire_force
			
			#lateral_force_local = clampf(lateral_force_local, lower_value, upper_value)
			
			var lateral_force := surface_wheel_right * lateral_slip * max_tire_force
			
			wheel_debug[i].modulate = Color.RED if slip_usage > 1.0 else Color.WHITE
			wheel_debug[i].text = "Slip lat: %.3f\n" % normalized_slip_angle
			wheel_debug[i].text += "Slip long: %.3f\n" % longitudinal_slip_ratio
			wheel_debug[i].text += "Weight: %.3f\n" % suspension_force
			wheel_debug[i].text += "Speed: %.3f" % wheel_angular_speeds[i]
			
			apply_force(longitudinal_force + lateral_force, suspension.get_collision_point() - global_position)
		else:
			
			#var angular_acceleration := throttle * wheel_inertia
			#wheel_angular_speeds[i] += angular_acceleration * delta
			
			#angular_acceleration = brake / wheel_inertia
			#wheel_angular_speeds[i] += minf(absf(wheel_angular_speeds[i]), absf(angular_acceleration) * delta) * -signf(wheel_angular_speeds[i])
			
			var max_wheel_speed = 40.0
			if !is_zero_approx(throttle) || Input.is_action_pressed("brake"):
				wheel_angular_speeds[i] = move_toward(wheel_angular_speeds[i], throttle * max_wheel_speed, delta * 40.0)
			else:
				wheel_angular_speeds[i] = move_toward(wheel_angular_speeds[i], 0.0, delta * 2.0)
			
			var moment_of_inertia = wheel_weight * wheel_radius
			var gyroscopic_procession = wheel_angular_speeds[i] * moment_of_inertia
			apply_torque_impulse(-steering_pivot.global_basis.x * gyroscopic_procession * delta);
		i = i + 1

func ai_compute(_delta: float) -> void:
	if !is_ai:
		return
	
	if !target:
		return
	
	var difference_vector = target.global_position - global_position
	
	var max_ai_speed = 20.0
	
	if linear_velocity.length() > max_ai_speed:
		ai_throttle = 0.0
	else:
		ai_throttle = -1.0
	
	var direction = difference_vector.normalized()
	
	ai_turn = clampf(global_basis.z.signed_angle_to(-direction, Vector3.UP), -max_steering_angle, max_steering_angle)
