class_name DrawingMinigame
extends CanvasLayer
## The drawing finale at the easel (Phase 5.2 and 5.3). Mai's eyes are on the canvas, so the statues are
## unseen while she draws. Hold the left mouse button and trace the faint guide to draw Ann's eyes, then
## her hands, then her face. Tap or hold Space to look up: the canvas drops away, drawing pauses, and a
## glance locks the statues as usual. After the face, she signs at the bottom of the canvas. The pencil
## starts on her own name.

signal part_finished(index: int)
signal look_up_changed(up: bool)
signal signed(name: String)

const PART_NAMES := ["Ann's eyes", "Ann's hands", "Ann's face"]
const CANVAS_SIZE := Vector2(420, 540)
const TOLERANCE := 30.0 ## How close (px) the pencil must come to the next guide point.
const LOOK_UP_MIN := 1.2 ## A tap of Space looks up for this long.
const SIGN_HOLD := 1.0 ## Seconds of holding the pencil on a name to sign it.
const NAMES := ["Mai Santos", "Ann"]
## The pencil can only go so fast: careful lines, not scribbles (guide points per second).
const INK_RATE := 4.0

var stage := "draw" ## draw, sign, done
var part_index := 0
var point_index := 0
var looking_up := false
var pen_down := false
var sign_progress := [0.0, 0.0]
var parts: Array = [] ## Arrays of guide points in canvas space.

var _canvas: Control
var _title: Label
var _hint: Label
var _look_left := 0.0
var _space_held := false
var _pencil_cooldown := 0.0
var _ink := 0.0


func _init() -> void:
	layer = 5
	parts = [_eyes(), _hands(), _face()]


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.custom_minimum_size = CANVAS_SIZE
	_canvas.size = CANVAS_SIZE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_canvas.position = -CANVAS_SIZE / 2.0
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	root.add_child(_canvas)
	_title = _label(root, 26)
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.position.y = 24
	_hint = _label(root, 16)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.position.y -= 70
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _label(parent: Node, size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Resume from parts already finished (after a restart).
func start_at(part: int) -> void:
	part_index = clampi(part, 0, parts.size())
	point_index = 0
	stage = "sign" if part_index >= parts.size() else "draw"
	if stage == "sign":
		_begin_signing()
	_refresh()


func _input(event: InputEvent) -> void:
	if stage == "done":
		return
	if event.is_action("look_up") and not event.is_echo():
		_space_held = event.is_pressed()
		if _space_held:
			set_looking_up(true)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not looking_up:
		pen(event.position, event.pressed)
	elif event is InputEventMouseMotion and not looking_up:
		pen(event.position, pen_down)


func _process(delta: float) -> void:
	_pencil_cooldown = maxf(_pencil_cooldown - delta, 0.0)
	_ink = minf(_ink + delta * INK_RATE, 1.5)
	if looking_up:
		_look_left -= delta
		if _look_left <= 0.0 and not _space_held:
			set_looking_up(false)
	elif stage == "sign" and pen_down:
		var over := _name_under(_last_pos)
		for i in NAMES.size():
			sign_progress[i] = sign_progress[i] + delta if i == over else maxf(sign_progress[i] - delta, 0.0)
			if sign_progress[i] >= SIGN_HOLD:
				_finish_signing(i)
				return
		_canvas.queue_redraw()


var _last_pos := Vector2.ZERO

## Moves the pencil to `pos` (viewport coordinates) with the button `down` or up.
func pen(pos: Vector2, down: bool) -> void:
	_last_pos = pos
	pen_down = down
	if stage != "draw" or looking_up or not down:
		return
	var guide: Array = parts[part_index]
	# Let the pencil catch up over several points in one move if it swept along the line.
	while point_index < guide.size() and _ink >= 1.0 and pos.distance_to(_to_screen(guide[point_index])) <= TOLERANCE:
		point_index += 1
		_ink -= 1.0
		if _pencil_cooldown <= 0.0:
			_pencil_cooldown = 0.12
			_play(&"pencil", -10.0)
	if point_index >= guide.size():
		var done := part_index
		part_index += 1
		point_index = 0
		part_finished.emit(done)
		if part_index >= parts.size():
			_begin_signing()
	_refresh()


func set_looking_up(up: bool) -> void:
	if up == looking_up:
		if up:
			_look_left = LOOK_UP_MIN
		return
	looking_up = up
	_look_left = LOOK_UP_MIN
	pen_down = false
	for c in get_children():
		if c is Control:
			c.visible = not up
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if up else Input.MOUSE_MODE_VISIBLE
	look_up_changed.emit(up)


## Where the next guide point is, in viewport coordinates (for tests and the hint marker).
func target_point() -> Vector2:
	if stage != "draw":
		return Vector2.ZERO
	return _to_screen(parts[part_index][point_index])


func name_point(index: int) -> Vector2:
	return _to_screen(_name_rect(index).get_center())


func _begin_signing() -> void:
	stage = "sign"
	sign_progress = [0.0, 0.0]
	# The pencil starts on her own name.
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		Input.warp_mouse(name_point(0))
	_last_pos = name_point(0)


func _finish_signing(index: int) -> void:
	stage = "done"
	_refresh()
	signed.emit(NAMES[index])


func _name_under(pos: Vector2) -> int:
	for i in NAMES.size():
		var r := _name_rect(i)
		r.position += _canvas.global_position if _canvas else Vector2.ZERO
		if r.grow(6).has_point(pos):
			return i
	return -1


func _name_rect(index: int) -> Rect2:
	return Rect2(Vector2(40 + index * 200, CANVAS_SIZE.y - 70), Vector2(150, 40))


func _to_screen(p: Vector2) -> Vector2:
	var origin := _canvas.global_position if _canvas and _canvas.is_inside_tree() else (Vector2(1280, 720) - CANVAS_SIZE) / 2.0
	return origin + p


func _refresh() -> void:
	if _title == null:
		return
	match stage:
		"draw":
			_title.text = "%s  (%d of 3)" % [PART_NAMES[part_index], part_index + 1]
			_hint.text = "Hold the left mouse button and trace the faint line.     Space: look up"
		"sign":
			_title.text = "Sign the portrait"
			_hint.text = "Hold the pencil on a name to sign it.     Space: look up"
		_:
			_title.text = ""
			_hint.text = ""
	_canvas.queue_redraw()


func _draw_canvas() -> void:
	var c := _canvas
	c.draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color(0.86, 0.82, 0.7))
	c.draw_rect(Rect2(Vector2.ZERO, CANVAS_SIZE), Color(0.35, 0.25, 0.15), false, 6.0)
	var ink := Color(0.12, 0.1, 0.09)
	for i in parts.size():
		var guide: Array = parts[i]
		var drawn := guide.size() if i < part_index else (point_index if i == part_index and stage == "draw" else 0)
		for k in range(1, guide.size()):
			if k < drawn:
				c.draw_line(guide[k - 1], guide[k], ink, 3.0, true)
			elif i == part_index and stage == "draw" and k % 2 == 0:
				c.draw_line(guide[k - 1], guide[k], Color(0.4, 0.35, 0.3, 0.45), 2.0, true)
	if stage == "draw":
		c.draw_circle(parts[part_index][point_index], 7.0, Color(0.7, 0.15, 0.1, 0.8))
	if stage == "sign" or stage == "done":
		c.draw_line(Vector2(30, CANVAS_SIZE.y - 26), Vector2(CANVAS_SIZE.x - 30, CANVAS_SIZE.y - 26), ink, 1.5)
		var font := ThemeDB.fallback_font
		for i in NAMES.size():
			var r := _name_rect(i)
			var fill: float = clampf(sign_progress[i] / SIGN_HOLD, 0.0, 1.0)
			c.draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), Color(0.3, 0.25, 0.2, 0.25))
			c.draw_rect(r, Color(0.3, 0.25, 0.2, 0.5), false, 1.0)
			c.draw_string(font, r.position + Vector2(10, 28), NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ink)


func _play(sound: StringName, db: float) -> void:
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(sound), db)


# --- Guide lines (canvas space) ---------------------------------------------------------------------------

func _ellipse(center: Vector2, radius: Vector2, from: float, to: float, steps: int) -> Array:
	var out := []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		out.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out


func _eyes() -> Array:
	var left := _ellipse(Vector2(150, 200), Vector2(42, 15), PI, TAU + PI, 14)
	var right := _ellipse(Vector2(270, 200), Vector2(42, 15), 0.0, TAU, 14)
	return left + [Vector2(210, 195)] + right


func _hands() -> Array:
	# Two hands clasped around a pencil: a wavy line for the fingers, back along the knuckles.
	var out := []
	for i in 17:
		var t := float(i) / 16.0
		out.append(Vector2(lerpf(110, 310, t), 410 + sin(t * TAU * 2.0) * 22.0))
	for i in range(1, 15):
		var t := 1.0 - float(i) / 14.0
		out.append(Vector2(lerpf(120, 300, t), 375 + sin(t * TAU * 1.5) * 10.0))
	return out


func _face() -> Array:
	return _ellipse(Vector2(210, 230), Vector2(120, 160), PI * 1.05, PI * 3.0 - 0.05, 26)
