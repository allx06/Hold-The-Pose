extends Control
## Prologue over black (Phase 5.1): the review panel's verdict, then rain outside the old school and the
## demolition notice on the gate. About 30 seconds. Space, Enter or a click moves to the next card; Esc
## skips straight into the school.

const NEXT_SCENE := "res://levels/school.tscn"
## Each card: [speaker, text, seconds, style]. Style: "voice" is a subtitle over black, "notice" is the
## gate sign, "title" is the title card.
const CARDS := [
	["", "", 1.5, "voice"],
	["REVIEW PANEL", "\"Technically perfect.\"", 3.5, "voice"],
	["REVIEW PANEL", "\"But your figures are lifeless, Mai.\"", 4.5, "voice"],
	["", "Rain. The old Hollis School of Art, closed for twelve years.", 5.0, "voice"],
	["", "NOTICE OF DEMOLITION\n\nThis building is scheduled for demolition.\nTrespassers will be prosecuted.\n\nDEMOLITION: 7 DAYS", 6.5, "notice"],
	["", "Mai came to draw the statues before they were gone.", 4.5, "voice"],
	["", "HOLD THE POSE", 4.0, "title"],
]

var card_index := -1
var _time_left := 0.0
var _speaker: Label
var _text: Label
var _notice: PanelContainer
var _notice_text: Label
var _title: Label
var _rain: AudioStreamPlayer
var _hint: Label
var _done := false


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(900, 0)
	box.position -= Vector2(450, 60)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_speaker = _make_label(box, 16, Color(0.6, 0.6, 0.62))
	_text = _make_label(box, 30, Color(0.92, 0.9, 0.86))
	_notice = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.78, 0.74, 0.62)
	style.border_color = Color(0.55, 0.12, 0.08)
	style.set_border_width_all(6)
	style.set_content_margin_all(28)
	_notice.add_theme_stylebox_override("panel", style)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.custom_minimum_size = Vector2(560, 300)
	_notice.position -= Vector2(280, 150)
	add_child(_notice)
	_notice_text = Label.new()
	_notice_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_text.add_theme_font_size_override("font_size", 24)
	_notice_text.add_theme_color_override("font_color", Color(0.15, 0.08, 0.05))
	_notice.add_child(_notice_text)
	_title = _make_label(self, 64, Color(0.92, 0.9, 0.86))
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint = _make_label(self, 14, Color(0.4, 0.4, 0.42))
	_hint.text = "Space: next     Esc: skip"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.position.y -= 40
	_rain = AudioStreamPlayer.new()
	var rain: AudioStreamWAV = PlaceholderSfx.get_sound(&"rain").duplicate()
	rain.loop_mode = AudioStreamWAV.LOOP_FORWARD
	rain.loop_end = rain.data.size() / 2
	_rain.stream = rain
	_rain.volume_db = -60.0
	add_child(_rain)
	next_card()


func _make_label(parent: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	if _done:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		next_card()
	# Rain fades in from the fourth card on.
	var target := -14.0 if card_index >= 3 else -60.0
	_rain.volume_db = move_toward(_rain.volume_db, target, delta * 20.0)
	if card_index >= 3 and not _rain.playing:
		_rain.play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		finish()
	elif event.is_action_pressed("look_up") or event.is_action_pressed("ui_accept") \
			or (event is InputEventMouseButton and event.pressed):
		next_card()


func next_card() -> void:
	card_index += 1
	if card_index >= CARDS.size():
		finish()
		return
	var card: Array = CARDS[card_index]
	_time_left = card[2]
	var style: String = card[3]
	_speaker.text = card[0]
	_text.text = card[1] if style == "voice" else ""
	_notice.visible = style == "notice"
	_notice_text.text = card[1] if style == "notice" else ""
	_title.visible = style == "title"
	_title.text = card[1] if style == "title" else ""


func finish() -> void:
	if _done:
		return
	_done = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().change_scene_to_file(NEXT_SCENE)
