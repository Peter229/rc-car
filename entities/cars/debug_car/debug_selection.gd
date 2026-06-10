extends HBoxContainer

@onready var h_slider: HSlider = $HSlider
@onready var label: Label = $Label
@onready var label_2: Label = $Label2

@export var label_text: String 

func _ready() -> void:
	label.text = label_text
	#h_slider.value = get_parent().get_parent().get_parent().call("get_" + label_text)
	label_2.text = str(h_slider.value)
	
	GlobalScript.menu_toggled.connect(_on_menu_toggled)

func _on_menu_toggled(should_show: bool) -> void:
	visible = should_show

func _on_h_slider_value_changed(value: float) -> void:
	get_parent().get_parent().get_parent().call("set_" + label_text, value)
	label_2.text = str(value)
