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

@onready var suspension_springs := [suspension_right_forward, suspension_left_forward, suspension_right_back, suspension_left_back]
@onready var wheels := [wheel_right_forward, wheel_left_forward, wheel_right_back, wheel_left_back]
@onready var steering_pivots := [steering_right_wheel, steering_left_wheel, steering_right_back_wheel, steering_left_back_wheel]

@export var wheel_grip_graph_lateral: Curve;
@export var wheel_grip_graph_longitudinal: Curve;

var wheel_speeds := [0.0, 0.0, 0.0, 0.0]

var suspension_forces := [0.0, 0.0, 0.0, 0.0]

var wheel_turning_angle = 0.0

var wheel_radius = 0.5

var weight_per_wheel = mass / 4.0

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
	
	wheel_steer(delta)
	
	suspension_update(delta)
	
	#forward_grip(delta)
	
	#right_grip(delta)
	
	#slip_angle_calculation(delta)
	
	pacejka(delta)
	
	update_wheel_visual(delta)
	
	GlobalScript.add_debug_text("VhSpeed", "Vehicle Speed: %.3f" % linear_velocity.length())
	GlobalScript.add_debug_text("WhSpeed", "Wheel Speed: %.3f" % (wheel_speeds[0] * wheel_radius))
	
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
			
			var ray_force_strength := 70.0
			var ray_force_damping := 3.0
			
			var force: float =  (spring_distance * ray_force_strength) - (relative_velocity * ray_force_damping)
			
			suspension_forces[i] = force
			
			apply_impulse(suspension.global_basis.y.normalized() * force * delta, ray_position - global_position)
			
			DebugDraw3D.draw_arrow(ray_position, ray_position + (suspension.global_basis.y.normalized() * force * delta) * 100.0, Color.RED, 1.0, true)
		else:
			suspension_forces[i] = 0.0
		wheel.global_position = suspension.global_position - (suspension.global_basis.y.normalized() * visual_offset)
		i = i + 1
	
	if number_of_wheels_on_ground != 0:
		weight_per_wheel = mass / number_of_wheels_on_ground
	else:
		weight_per_wheel = 0.0

func wheel_steer(delta: float) -> void:
	
	var input_turn := Input.get_axis("turn_left", "turn_right") * 0.5
	wheel_turning_angle = move_toward(wheel_turning_angle, -input_turn, 5 * delta)
	steering_right_wheel.rotation.y = wheel_turning_angle
	steering_left_wheel.rotation.y = wheel_turning_angle

func forward_grip(delta: float) -> void:
	
	var input_acceleration := Input.get_axis("brake", "accelerate")
	
	var max_speed := 80.0
	var acceleration := 10.0
	var engine_braking := 30.0

	var i = 0
	for steering_pivot: Node3D in steering_pivots:
		
		var suspension: RayCast3D = suspension_springs[i]
		
		var force = acceleration if !is_zero_approx(input_acceleration) else engine_braking
		var surface_coeffient = 1.0
		var rolling_resistance = weight_per_wheel * get_gravity().length() * surface_coeffient if suspension.is_colliding() else 0.0
		wheel_speeds[i] = move_toward(wheel_speeds[i], -input_acceleration * max_speed, delta * (force + rolling_resistance))
		
		if suspension.is_colliding():
			
			var surface_wheel_forward = steering_pivot.global_basis.x.normalized().cross(suspension.get_collision_normal()).normalized()
			
			var surface_vehicle_forward = global_basis.x.normalized().cross(suspension.get_collision_normal()).normalized()
			
			var surface_vehicle_right = suspension.get_collision_normal().cross(surface_vehicle_forward)
			
			DebugDraw3D.draw_arrow(steering_pivot.global_position, steering_pivot.global_position - surface_wheel_forward * 3.0, Color.BEIGE, 0.5, true)
			
			var wheel_forward_velocity = steering_pivot.global_basis.z.normalized().dot(get_point_velocity(steering_pivot.global_position))
			
			var wheel_desired_speed = wheel_speeds[i] * wheel_radius
			
			# CURRENTLY WHEN THE WHEEL IS THE SAME SPEED AS THE DESIRED SPEED THERE IS NO SLIP
			# WHICH MAKES SENSE BUT WE STILL NEED A FORWARD FORCE TO BE GENERATED
			var wheel_spin_slip = wheel_desired_speed - wheel_forward_velocity
			
			var wheel_force = surface_wheel_forward * wheel_spin_slip
			
			var forward_force = wheel_force.dot(surface_vehicle_forward) * surface_vehicle_forward
			
			var turning_force = wheel_force.dot(surface_vehicle_right) * surface_vehicle_right
			
			if wheel_spin_slip > 0.0:
				turning_force = turning_force * -1.0
			
			var final_force = (forward_force + turning_force) * 1.0 * mass
			
			apply_impulse(final_force * delta, suspension.get_collision_point() - global_position)
			
			GlobalScript.add_debug_text(suspension.name + "FG", "Wheel grip: " + str(wheel_spin_slip))
			
			DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + final_force, Color.AQUA, 0.5, true)
		else:
			var wheel_mass = 0.03
			var moment_of_inertia = wheel_mass * wheel_radius
			var gyroscopic_procession = wheel_speeds[i] * moment_of_inertia
			apply_torque_impulse(-steering_pivot.global_basis.x * gyroscopic_procession * delta);
		i = i + 1

func right_grip(delta: float) -> void:
	var i = 0
	for steering_pivot: Node3D in steering_pivots:
		
		var suspension: RayCast3D = suspension_springs[i]
		if suspension.is_colliding():
			
			var surface_forward = suspension.get_collision_normal().cross(steering_pivot.global_basis.z.normalized()).normalized()
			
			DebugDraw3D.draw_arrow(steering_pivot.global_position, steering_pivot.global_position - surface_forward * 3.0, Color.RED, 0.5, true)
			
			var wheel_right_velocity = steering_pivot.global_basis.x.normalized().dot(get_point_velocity(steering_pivot.global_position))
			
			var wheel_desired_speed = 0.0
			
			var wheel_spin_slip = wheel_desired_speed - wheel_right_velocity
			
			var angle_to_velocity = linear_velocity.normalized().signed_angle_to(-steering_pivot.global_basis.z.normalized(), steering_pivot.global_basis.y)
			
			var normalized_angle = abs(angle_to_velocity / PI)
			
			var wheel_grip = wheel_grip_graph_lateral.sample(normalized_angle)
			
			apply_impulse(surface_forward * wheel_spin_slip * delta * wheel_grip * mass, suspension.get_collision_point() - global_position)
			
			GlobalScript.add_debug_text(suspension.name + "RG", "Wheel grip right: " + str(wheel_spin_slip))
			
			if wheel_spin_slip != 0.0:
				DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + surface_forward * wheel_spin_slip * 10.0, Color.ORANGE, 0.5, true)
		i = i + 1

func update_wheel_visual(delta: float) -> void:
	var i = 0
	for wheel: MeshInstance3D in wheels:
		wheel.rotate_x(wheel_speeds[i] * delta)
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

# OLD LINEAR VELOCITY TO WHEEL SPEED
#	var forward_speed = linear_velocity.dot(global_basis.z.normalized())
#	var wheel_spin_speed = forward_speed / wheel_radius
#	
#	for wheel: MeshInstance3D in wheels:
#		wheel.rotate_x(wheel_spin_speed * delta)







var F_B = 5.0
var F_C = 1.9
var F_D = 5.0
var F_E = 0.97

var fz = (mass / 4) / 1000.0

var a0 = 1.4
var a2 = 1100.0
var a3 = 1100.0
var a4 = 10.0
var a7 = -2.0

var bcd = a3 * sin(atan(fz / a4) * 2.0) * (1.0 - 0.0 * (abs(0.0)))

var T_C = a0
var T_D = fz * (0.0 * fz + a2) * (1.0 - 0.0 * (0.0 * 0.0))
var T_B = bcd / (T_C * T_D)
var T_E = (0.0 * fz + a7) * (1.0 - 0.0)

func get_f_b() -> float:
	return F_B

func set_f_b(value: float) -> void:
	F_B = value

func get_f_c() -> float:
	return F_C

func set_f_c(value: float) -> void:
	F_C = value

func get_f_d() -> float:
	return F_D

func set_f_d(value: float) -> void:
	F_D = value

func get_f_e() -> float:
	return F_E

func set_f_e(value: float) -> void:
	F_E = value

func get_t_b() -> float:
	return T_B

func set_t_b(value: float) -> void:
	T_B = value

func get_t_c() -> float:
	return T_C

func set_t_c(value: float) -> void:
	T_C = value

func get_t_d() -> float:
	return T_D

func set_t_d(value: float) -> void:
	T_D = value

func get_t_e() -> float:
	return T_E

func set_t_e(value: float) -> void:
	T_E = value

func pacejka(delta: float) -> void:
	
	var input_acceleration := Input.get_axis("brake", "accelerate")
	
	var max_speed := 80.0
	var acceleration := 40.0
	var engine_braking := 30.0
	
	var i = 0
	
	var current_speed = linear_velocity.length()
	print(current_speed)
	for steering_pivot: Node3D in steering_pivots:
		
		var suspension: RayCast3D = suspension_springs[i]
		
		var force = acceleration if !is_zero_approx(input_acceleration) else engine_braking
		#var surface_coeffient = 1.0
		#var rolling_resistance = weight_per_wheel * get_gravity().length() * surface_coeffient if suspension.is_colliding() else 0.0
		wheel_speeds[i] = move_toward(wheel_speeds[i], -input_acceleration * max_speed, delta * (force))
		
		if suspension.is_colliding():
			
			var surface_wheel_forward = steering_pivot.global_basis.x.normalized().cross(suspension.get_collision_normal()).normalized()
			
			var wheel_velocity = get_point_velocity(suspension.global_position)
			
			#Longitudinal force
			var v_x = steering_pivot.global_basis.z.normalized().dot(wheel_velocity)
	
			var v_t = wheel_speeds[i] * wheel_radius
			
			var v_sx = v_x - v_t
			
			var slip = -(v_sx / abs(v_x)) if v_x != 0.0 else 0.0
			
			var p_f_force = pacejka_forward(slip)
			
			var final_force = p_f_force * surface_wheel_forward * mass
			
			apply_impulse(final_force * delta, suspension.get_collision_point() - global_position)
			
			DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + final_force, Color.ORANGE, 0.5, true)
			
			#Lateral sleep angle
			
			var surface_wheel_right = suspension.get_collision_normal().cross(surface_wheel_forward)
			
			var surface_vehicle_forward = global_basis.x.normalized().cross(suspension.get_collision_normal()).normalized()
			
			var surface_vehicle_right = suspension.get_collision_normal().cross(surface_vehicle_forward)
			
			var t_x = -steering_pivot.global_basis.x.normalized().dot(wheel_velocity)
			
			var slip_angle = atan2(t_x, v_x)
			
			#var k = angle_to_velocity / PI
			
			var angle_to_velocity = -wheel_velocity.normalized().signed_angle_to(-steering_pivot.global_basis.z.normalized(), steering_pivot.global_basis.y)
	
			var k = angle_to_velocity
			
			
			var p_t_force = pacejka_turn(rad_to_deg(k))
			
			print(rad_to_deg(k))
			
			var final_force_turn = p_t_force * surface_wheel_right * mass
			
			apply_impulse(final_force_turn * delta, suspension.get_collision_point() - global_position)
			
			DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + final_force_turn, Color.PURPLE, 0.5, true)
			
			
		i = i + 1

func pacejka_forward(slip: float) -> float:
	return F_D * sin(F_C * atan(F_B * slip - F_E * (F_B * slip - atan(F_B * slip))))

func pacejka_turn(slip: float) -> float:
	return T_D * sin(T_C * atan(T_B * slip - T_E * (T_B * slip - atan(T_B * slip))))

func slip_angle_calculation(delta: float) -> void:
	
	var i = 0
	for steering_pivot: Node3D in steering_pivots:
		
		var suspension: RayCast3D = suspension_springs[i]
		i = i + 1
		if suspension.is_colliding():
			DebugDraw3D.draw_arrow(steering_pivot.global_position, steering_pivot.global_position - steering_pivot.global_basis.z.normalized() * 3.0, Color.BEIGE, 0.5, true)
			
			forward_slip(delta, steering_pivot, suspension)
			right_slip(delta, steering_pivot, suspension)

func forward_slip(delta: float, steering_pivot: Node3D, suspension: RayCast3D) -> void:
	
	var B = 10.0
	var C = 1.9
	var D = 1.0
	var E = 0.97
	
	var v_x = steering_pivot.global_basis.z.normalized().dot(linear_velocity)
	
	var v_t = wheel_speeds[0] * wheel_radius
	
	var v_sx = v_x - v_t
	
	var k = -(v_sx / abs(v_x)) if v_x != 0.0 else 0.0
	
	var f_x = 4.0 * D * sin(C * atan(B * k - E * (B * k - atan(B * k))))
	
	apply_impulse(steering_pivot.global_basis.z.normalized() * f_x * delta, suspension.get_collision_point() - global_position)
	
	DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + steering_pivot.global_basis.z.normalized() * f_x * 10.0, Color.AQUA, 0.5, true)

func right_slip(delta: float, steering_pivot: Node3D, suspension: RayCast3D) -> void:
	
	var B = 10.0
	var C = 1.9
	var D = 1.0
	var E = 0.97
	
	var angle_to_velocity = linear_velocity.normalized().signed_angle_to(-steering_pivot.global_basis.z.normalized(), steering_pivot.global_basis.y)
	
	var k = angle_to_velocity / PI
	
	print(k)
	
	#var v_x = steering_pivot.global_basis.x.normalized().dot(linear_velocity)
	
	#var v_t = wheel_spin_speed * wheel_radius
	
	#var v_sx = v_x - v_t
	
	var f_x = 4.0 * D * sin(C * atan(B * k - E * (B * k - atan(B * k))))
	
	apply_impulse(steering_pivot.global_basis.x.normalized() * -f_x * delta, suspension.get_collision_point() - global_position)
	
	DebugDraw3D.draw_arrow(suspension.get_collision_point(), suspension.get_collision_point() + steering_pivot.global_basis.x.normalized() * f_x * 10.0, Color.ORANGE, 0.5, true)
