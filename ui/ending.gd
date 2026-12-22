class_name EndingSequence
extends CanvasLayer
## Epilogue text cards and credits (Phase 5.3). Fades to black, shows the epilogue, rolls the credits,
## then returns to the main menu. Space or a click skips ahead; Esc goes straight to the menu.

signal finished

const MENU := "res://ui/main_menu.tscn"
const CREDITS := "HOLD THE POSE\n\n\nA student game project\n\nDesign, code, art, audio and story\nThe Hold the Pose team\n\nMade with Godot 4.8\n\n\nThank you for looking."

var seen_ending := true
var card := 0
var _cards: Array = []
var _time_left := 0.0
var _fade: ColorRect
var _text: Label
var _done := false


func _init(seen := true) -> void:
	seen_ending = seen
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_text = Label.new()
	_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 26)
	_text.add_theme_color_override("font_color", Color(0.9, 0.88, 0.84))
	_text.modulate.a = 0.0
	add_child(_text)
	_cards = [["", 2.0]]
	_cards.append(["The old school of art was demolished seven days later.\nThe portrait was never found.", 6.0])
	if seen_ending:
		_cards.append(["Mai's next portfolio was titled Ann.", 5.0])
	_cards.append([CREDITS, 10.0])
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 2.0)
	_show(0)


func _show(index: int) -> void:
	card = index
	if card >= _cards.size():
		_finish()
		return
	_text.text = _cards[card][0]
	_time_left = _cards[card][1]
	_text.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_text, "modulate:a", 1.0, 0.8)


func _process(delta: float) -> void:
	if _done:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_show(card + 1)


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("pause"):
		_finish()
	elif event.is_action_pressed("look_up") or event.is_action_pressed("ui_accept") \
			or (event is InputEventMouseButton and event.pressed):
		_show(card + 1)


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	get_tree().paused = false
	Statue.eyes_on_canvas = false
	if is_inside_tree() and not get_tree().has_meta(&"stay_after_ending"):
		get_tree().change_scene_to_file(MENU)
