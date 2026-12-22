extends Control
## Main menu: Start, difficulty (Phase 3.7) and Quit.
## Difficulty only changes statue tuning (speeds, lock times, touches, hunters, camera shots); puzzles stay
## the same. The choice is remembered between sessions.

const FIRST_LEVEL := "res://ui/prologue.tscn" ## The prologue, which then loads the school.
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]
const DIFFICULTY_HINTS := [
	"Statues are slower, a glance holds them longer, 3 touches before a restart, 5 photos per room.",
	"The intended experience. 2 touches before a restart, 3 photos per room.",
	"Statues are faster and wake sooner. One touch restarts the room. 2 photos per room.",
]

var difficulty_button: OptionButton
var _hint: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.035)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(420, 0)
	center.add_child(box)
	var title := Label.new()
	title.text = "HOLD THE POSE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Graybox build"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.55)
	box.add_child(sub)
	box.add_child(Control.new())
	var start := _button(box, "Start", start_game)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var label := Label.new()
	label.text = "Difficulty"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	difficulty_button = OptionButton.new()
	difficulty_button.name = "Difficulty"
	difficulty_button.custom_minimum_size = Vector2(180, 40)
	for n in DIFFICULTY_NAMES:
		difficulty_button.add_item(n)
	row.add_child(difficulty_button)
	_hint = Label.new()
	_hint.name = "DifficultyHint"
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(420, 48)
	_hint.modulate = Color(1, 1, 1, 0.6)
	_hint.add_theme_font_size_override("font_size", 14)
	box.add_child(_hint)

	var gs := get_node_or_null(^"/root/GameState")
	var current: int = gs.difficulty if gs else 1
	difficulty_button.select(current)
	_hint.text = DIFFICULTY_HINTS[current]
	difficulty_button.item_selected.connect(set_difficulty)

	_button(box, "Quit", get_tree().quit)
	start.grab_focus()


func set_difficulty(index: int) -> void:
	_hint.text = DIFFICULTY_HINTS[index]
	if difficulty_button.selected != index:
		difficulty_button.select(index)
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.set_difficulty(index)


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
