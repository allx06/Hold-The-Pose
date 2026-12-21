extends Control
## Main menu (Phase 2.4): Start and Quit. Difficulty choice comes in Phase 3.7.

const FIRST_LEVEL := "res://levels/vertical_slice.tscn"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.035)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(360, 0)
	center.add_child(box)
	var title := Label.new()
	title.text = "HOLD THE POSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Vertical slice"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.55)
	box.add_child(sub)
	box.add_child(Control.new())
	var start := _button(box, "Start", start_game)
	_button(box, "Quit", get_tree().quit)
	start.grab_focus()


func start_game() -> void:
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state:
		game_state.new_game()
	get_tree().change_scene_to_file(FIRST_LEVEL)


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = text
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
