extends PathFollow3D

@export var run_node: Node3D

@onready var path_3d: Path3D = $".."

@onready var mesh_instance_3d: MeshInstance3D = $MeshInstance3D

var speed = 10.0

@export var chase_point_offset = 10.0
@export var chase_point_lateral_offset = 0.0

func _physics_process(_delta: float) -> void:
	
	var offset := path_3d.curve.get_closest_offset(run_node.global_position)
	
	offset = fmod((offset + chase_point_offset), path_3d.curve.get_baked_length())
	
	var desired_position_transform = path_3d.curve.sample_baked_with_rotation(offset)
	
	offset = offset / path_3d.curve.get_baked_length()
	
	set_progress_ratio(offset)
	
	mesh_instance_3d.global_position = global_position + desired_position_transform.basis.x.normalized() * chase_point_lateral_offset
