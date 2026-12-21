class_name Journal
extends Control
## Mai's journal (Phase 3.6). Tab opens it and pauses the game; Tab, Esc or the Close button shut it.
## Three parts:
##   - Clues: each found clue and the line Mai wrote about it (GameState.journal).
##   - Portrait: Ann's portrait parts, filled in as clues are found (eyes, hands, face, signature).
##   - Map: a hand-drawn map of the rooms Mai has visited (MapRoom areas in the level), with a pencil
##     circle on rooms that still hold a clue she has not found.

const PORTRAIT_PARTS := [
	[&"sketchbook", "Eyes"],
	[&"class_photo", "Hands"],
	[&"teachers_letter", "Face"],
	[&"sign_in_sheet", "Signature"],
]
const CLUE_TITLES := {
	&"sketchbook": "Ann's sketchbook",
	&"class_photo": "The class photo",
	&"teachers_letter": "The teacher's letter",
	&"sign_in_sheet": "The sign-in sheet",
}
const PAPER := Color(0.86, 0.81, 0.7)
const INK := Color(0.18, 0.15, 0.12)
const PENCIL := Color(0.35, 0.33, 0.32)

var _clues: Label
var _portrait: Label
var _map: Control


func _ready() -> void:
	name = "Journal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.75)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var book := PanelContainer.new()
	book.name = "Book"
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_content_margin_all(24)
	style.set_corner_radius_all(4)
	style.border_color = Color(0.4, 0.3, 0.2)
	style.set_border_width_all(3)
	book.add_theme_stylebox_override("panel", style)
	book.custom_minimum_size = Vector2(900, 520)
	center.add_child(book)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	book.add_child(v)
	_ink_label(v, "Heading", "Journal", 30)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 28)
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(pages)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(400, 0)
	left.add_theme_constant_override("separation", 10)
	pages.add_child(left)
	_ink_label(left, "CluesHeading", "Clues", 22)
	_clues = _ink_label(left, "Clues", "", 16)
	_clues.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clues.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ink_label(left, "PortraitHeading", "Ann's portrait", 22)
	_portrait = _ink_label(left, "Portrait", "", 16)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_child(right)
	_ink_label(right, "MapHeading", "Map", 22)
	_map = Control.new()
	_map.name = "Map"
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(400, 360)
	_map.draw.connect(_draw_map)
	right.add_child(_map)

	var close := Button.new()
	close.name = "Close"
	close.text = "Close  [Tab]"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func() -> void: set_open(false))
	v.add_child(close)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("journal") or event.is_action_pressed("pause"):
		set_open(false)
		get_viewport().set_input_as_handled()


func set_open(value: bool) -> void:
	if value:
		refresh()
	visible = value
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED


func refresh() -> void:
	var gs := get_node_or_null(^"/root/GameState")
	var found: Array = gs.clues_found if gs else []
	var lines := PackedStringArray()
	for clue in found:
		var title: String = CLUE_TITLES.get(clue, String(clue).capitalize())
		var note: String = gs.journal.get(clue, "") if gs else ""
		lines.append("- %s\n   %s" % [title, note] if note != "" else "- " + title)
	_clues.text = "\n".join(lines) if not lines.is_empty() else "Nothing yet. Look around."
	var parts := PackedStringArray()
	for part in PORTRAIT_PARTS:
		parts.append(("[x] " if part[0] in found else "[  ] ") + part[1])
	_portrait.text = "    ".join(parts)
	_map.queue_redraw()


## Text shown on the portrait line, for tests.
func get_portrait_text() -> String:
	return _portrait.text


func get_clues_text() -> String:
	return _clues.text


## Rooms drawn on the map: [{id, name, rect, circled}], visited rooms only.
func get_map_rooms() -> Array:
	var gs := get_node_or_null(^"/root/GameState")
	var out := []
	if not is_inside_tree():
		return out
	for room in get_tree().get_nodes_in_group(&"map_room"):
		if not (room is MapRoom):
			continue
		if gs and not gs.has_visited(room.room_id):
			continue
		var circled: bool = room.clue_id != &"" and not (gs and room.clue_id in gs.clues_found)
		out.append({"id": room.room_id, "name": room.display_name, "rect": room.get_rect(), "circled": circled})
	return out


func _draw_map() -> void:
	var rooms := get_map_rooms()
	if rooms.is_empty():
		_map.draw_string(get_theme_default_font(), Vector2(10, 30), "(Mai hasn't drawn anything yet)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PENCIL)
		return
	var bounds: Rect2 = rooms[0].rect
	for r in rooms:
		bounds = bounds.merge(r.rect)
	var area := Rect2(Vector2(10, 10), _map.size - Vector2(20, 20))
	var s := minf(area.size.x / maxf(bounds.size.x, 0.1), area.size.y / maxf(bounds.size.y, 0.1))
	var offset := area.position + (area.size - bounds.size * s) / 2.0
	var font := get_theme_default_font()
	for r in rooms:
		var rect: Rect2 = r.rect
		var box := Rect2(offset + (rect.position - bounds.position) * s, rect.size * s)
		_wobbly_rect(box, INK)
		var label: String = r.name if r.name != "" else String(r.id).capitalize()
		_map.draw_string(font, box.position + Vector2(6, 18), label, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 8, 13, INK)
		if r.circled:
			var c := box.get_center()
			var radius := minf(box.size.x, box.size.y) * 0.3
			for i in 2: # Two loose pencil loops.
				_map.draw_arc(c + Vector2(i * 2, -i), radius + i * 3, 0.2, TAU + 0.5, 40, PENCIL, 2.0)


## Hand-drawn look: each side slightly off.
func _wobbly_rect(r: Rect2, color: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x * 13 + r.position.y * 7)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i] + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
		var b: Vector2 = corners[(i + 1) % 4] + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
		_map.draw_line(a, b, color, 2.0, true)


func _ink_label(parent: Node, n: String, text: String, size: int) -> Label:
	var l := Label.new()
	l.name = n
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", INK)
	parent.add_child(l)
	return l
