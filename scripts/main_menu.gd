extends Control

@onready var options_panel: Panel = $OptionsPanel
@onready var main_buttons: VBoxContainer = $MainButtons



# Called when the node enters the scene tree for the first time.
func _ready():
	main_buttons.visible = true
	options_panel.visible = false


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://environment/world.tscn")


func _on_options_pressed() -> void:
	print('options')
	main_buttons.visible = false
	options_panel.visible = true


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_back_pressed() -> void:
	_ready()
