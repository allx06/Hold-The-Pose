class_name GameHUD
extends CanvasLayer
## In-game HUD (Phase 2.4): crosshair, interact prompt, story messages, the inspect view, the pause
## menu and the end-of-slice panel. F3 toggles the debug info (player and statue states).
## The screen-crack overlay lives on the player (CrackOverlay). Placeholder look until Phase 6.5.

const MAIN_MENU := "res://ui/main_menu.tscn"

@export var player_path: NodePath

var _player: Player
var _game_state: Node
var _prompt: Label
var _message: Label
var _info: Label
var _inspect: PanelContainer
var _inspect_title: Label
var _inspect_body: Label
var _pending_thought := ""
var _pause: Control
var _end: Control
var _end_text: Label
var _queue: Array = [] # [text, seconds]
var _message_left := 0.0
var _inspect_opened_frame := -1
var _film: Label
var _photo: TextureRect
var _photo_left := 0.0
var _white: ColorRect
var _journal: Journal

var is_inspecting: bool:
	get: return _inspect.visible
var is_paused_menu: bool:
	get: return _pause.visible
var is_journal_open: bool:
	get: return _journal.visible


func _ready() -> void:
	add_to_group(&"hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()
	_player = get_node_or_null(player_path) as Player
	if _player:
		_player.interact_target_changed.connect(_on_target_changed)
		var cam := _player.get_photo_camera()
		if cam:
			cam.photo_taken.connect(_on_photo_taken)
			cam.photo_developed.connect(_on_photo_developed)
	_game_state = get_node_or_null(^"/root/GameState")
	if _game_state:
		_game_state.message.connect(show_message)
		_game_state.inspect_requested.connect(show_inspect)
		_game_state.shots_changed.connect(_on_shots_changed)
		_on_shots_changed(_game_state.shots_left)


func _unhandled_input(event: InputEvent) -> void:
	if _inspect.visible:
		if Engine.get_process_frames() <= _inspect_opened_frame + 1:
			return # The key press that opened it.
		if event.is_action_pressed("interact") or event.is_action_pressed("pause") \
				or (event is InputEventMouseButton and event.pressed):
			close_inspect()
			get_viewport().set_input_as_handled()
		return
	if _end.visible:
		return
	if _journal.visible:
		return # The journal handles its own keys.
	if event.is_action_pressed("journal") and not _pause.visible:
		open_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_info.visible = not _info.visible


func _process(delta: float) -> void:
	_message.visible = not _inspect.visible
	if _inspect.visible:
		pass # Hold story lines until the inspect view closes.
	elif _message_left > 0.0:
		_message_left -= delta
		_message.modulate.a = clampf(_message_left / 0.5, 0.0, 1.0)
	elif not _queue.is_empty():
		var next: Array = _queue.pop_front()
		_message.text = next[0]
		_message_left = next[1]
	else:
		_message.text = ""
	if _info.visible:
		_info.text = _debug_text()
	if _photo_left > 0.0:
		_photo_left -= delta
		_photo.modulate.a = clampf(_photo_left / 0.4, 0.0, 1.0)
		_photo.visible = _photo_left > 0.0


## Queues a line at the bottom of the screen.
func show_message(text: String, seconds: float = 3.5) -> void:
	_queue.append([text, seconds])


func show_inspect(title: String, body: String, thought: String = "") -> void:
	_inspect_title.text = title
	_inspect_body.text = body
	_pending_thought = thought
	_inspect.visible = true
	_inspect_opened_frame = Engine.get_process_frames()
	_prompt.visible = false
	get_tree().paused = true


func close_inspect() -> void:
	_inspect.visible = false
	_prompt.visible = true
	get_tree().paused = false
	if _pending_thought != "":
		_queue.push_front([_pending_thought, 3.5])
		_message_left = 0.0
		_pending_thought = ""


func open_journal() -> void:
	if _player and _player.is_dead:
		return
	_journal.set_open(true)


func toggle_pause() -> void:
	set_paused(not _pause.visible)


func set_paused(value: bool) -> void:
	_pause.visible = value
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func show_end_panel(text: String) -> void:
	_end_text.text = text
	_end.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_shots_changed(shots: int) -> void:
	_film.text = "Film  %d" % shots
	_film.modulate = Color(1, 0.5, 0.45) if shots == 0 else Color.WHITE


func _on_photo_taken(_locked: Array) -> void:
	_white.color.a = 0.85
	create_tween().tween_property(_white, "color:a", 0.0, 0.35)


func _on_photo_developed(photo: Texture2D) -> void:
	if photo:
		_photo.texture = photo
		_photo.visible = true
		_photo_left = 2.5


func _on_target_changed(_target: Node, prompt: String) -> void:
	_prompt.text = "[E]  " + prompt if prompt != "" else ""


func _restart_room() -> void:
	set_paused(false)
	if _game_state:
		_game_state.restart_room()
	else:
		get_tree().reload_current_scene()


func _main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)


func _debug_text() -> String:
	var lines: Array[String] = []
	if _player:
		var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
		var move := "jogging" if _player.is_jogging else ("crouching" if _player.is_crouching else "walking")
		lines.append("%s %.1f m/s   stamina %d%%   %d fps" % [move, speed, roundi(_player.stamina * 100.0), Engine.get_frames_per_second()])
	if _game_state:
		lines.append("touches %d/%d   checkpoint %s   clues %s" % [_game_state.touch_count,
			_game_state.tuning.touches_before_restart, _game_state.current_checkpoint, _game_state.clues_found])
	for statue in get_tree().get_nodes_in_group("statue"):
		if statue is Statue:
			lines.append("%s: %s%s" % [statue.name, Statue.State.keys()[statue.state].capitalize(), "  (seen)" if statue.is_seen else ""])
	return "\n".join(lines)


# --- Building the controls (kept in code so the placeholder UI needs no scene editing) ---

func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var crosshair := _label(root, "Crosshair", "·", 28, HORIZONTAL_ALIGNMENT_CENTER)
	_center(crosshair, Rect2(-20, -22, 40, 40))
	_prompt = _label(root, "Prompt", "", 18, HORIZONTAL_ALIGNMENT_CENTER)
	_center(_prompt, Rect2(-300, 26, 600, 32))
	_message = _label(root, "Message", "", 22, HORIZONTAL_ALIGNMENT_CENTER)
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_message.offset_left = -500
	_message.offset_right = 500
	_message.offset_top = -110
	_message.offset_bottom = -60
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info = _label(root, "Info", "", 15, HORIZONTAL_ALIGNMENT_LEFT)
	_info.position = Vector2(12, 10)
	_info.size = Vector2(900, 200)
	_info.visible = false

	_film = _label(root, "Film", "", 18, HORIZONTAL_ALIGNMENT_RIGHT)
	_film.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_film.offset_left = -220
	_film.offset_top = -48
	_film.offset_right = -20
	_film.offset_bottom = -16
	_photo = TextureRect.new()
	_photo.name = "Photo"
	_photo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_photo.offset_left = 20
	_photo.offset_top = -270
	_photo.offset_right = 340
	_photo.offset_bottom = -30
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo.visible = false
	root.add_child(_photo)
	_white = ColorRect.new()
	_white.name = "Flash"
	_white.color = Color(1, 1, 1, 0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_white)

	_inspect = PanelContainer.new()
	_inspect.name = "Inspect"
	_center(_inspect, Rect2(-320, -170, 640, 340))
	_inspect.custom_minimum_size = Vector2(640, 340)
	_inspect.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.07, 0.06, 0.94)))
	_inspect.visible = false
	root.add_child(_inspect)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	_inspect.add_child(box)
	_inspect_title = _label(box, "Title", "", 28, HORIZONTAL_ALIGNMENT_CENTER)
	_inspect_body = _label(box, "Body", "", 19, HORIZONTAL_ALIGNMENT_LEFT)
	_inspect_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(box, "Hint", "[E] close", 15, HORIZONTAL_ALIGNMENT_CENTER).modulate = Color(1, 1, 1, 0.6)

	_pause = _menu(root, "PauseMenu", "PAUSED", [["Resume", toggle_pause], ["Restart room", _restart_room],
		["Main menu", _main_menu], ["Quit", get_tree().quit]])
	_end = _menu(root, "EndPanel", "", [["Main menu", _main_menu], ["Quit", get_tree().quit]])
	_end_text = _end.find_child("Heading", true, false)
	_journal = Journal.new()
	root.add_child(_journal)


## Places a control by an offset rect around the screen centre, so it stays centred at any window size.
func _center(c: Control, r: Rect2) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y


func _menu(parent: Control, name: String, heading: String, buttons: Array) -> Control:
	var shade := ColorRect.new()
	shade.name = name
	shade.color = Color(0, 0, 0, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size = Vector2(320, 0)
	center.add_child(box)
	_label(box, "Heading", heading, 30, HORIZONTAL_ALIGNMENT_CENTER)
	for b in buttons:
		var button := Button.new()
		button.name = String(b[0]).replace(" ", "")
		button.text = b[0]
		button.custom_minimum_size = Vector2(0, 44)
		button.pressed.connect(b[1])
		box.add_child(button)
	return shade


func _label(parent: Node, name: String, text: String, size: int, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.name = name
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_content_margin_all(28)
	s.border_color = Color(0.55, 0.5, 0.42)
	s.set_border_width_all(2)
	return s
