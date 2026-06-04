extends Node

@onready var rich_text_label: RichTextLabel = $Control/RichTextLabel

const MOUSE_SENSITIVITY := 0.003;

var debug_text_messages: Dictionary[String, String]

var menu_mode := false

signal menu_toggled(is_visible)

func _physics_process(delta: float) -> void:
	add_debug_text("FPS", "FPS: " + str(Engine.get_frames_per_second()) + "\nPhysics delta: " + str(delta))

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("exit"):
		get_tree().quit()
	
	if event.is_action_released("toggle_mouse"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			menu_mode = true
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			menu_mode = false
		menu_toggled.emit(menu_mode)

func add_debug_text(key: String, text: String):
	debug_text_messages.set(key, text)
	update_debug_text()
	
func update_debug_text():
	rich_text_label.text = ""
	rich_text_label.push_color(Color.AQUA)
	for debug_text: String in debug_text_messages.values():
		rich_text_label.add_text(debug_text + "\n")
