extends SceneTree
## Headless check for Phase 5.2 and 5.3 (drawing finale, signing, endings) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_finale.gd

var _failures := 0
var gs: Node
var level: Node
var player: Player

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _load() -> void:
	if level:
		level.queue_free()
		await _frames(3)
	level = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.reload_on_death = false
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	await _frames(5)
	for i in 600:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _trace_part(d: DrawingMinigame) -> void:
	var part := d.part_index
	for i in 400:
		if d.part_index != part:
			return
		d._ink = 1.0
		d.pen(d.target_point(), true)
		await process_frame

func _run() -> void:
	set_meta(&"stay_after_ending", true)
	gs = root.get_node("GameState")
	var difficulty_before: int = gs.difficulty
	gs.set_difficulty(1)
	gs.new_game()
	for f in [&"story_started", &"studio_tutorial_done", &"classroom_open", &"plaster_open", &"stair_gate_open", &"basement_open"]:
		gs.set_flag(f)
	for c in [&"sketchbook", &"class_photo", &"teachers_letter", &"sign_in_sheet"]:
		gs.add_clue(c)
	await _load()
	var portrait: Inspectable = level.get_node("Portrait")
	var finale: Array = level._finale_statues()
	_check(finale.size() == 4 and finale.all(func(s: Statue) -> bool: return not s.visible), "four finale models wait hidden")
	_check(portrait.interact_prompt == "Finish the portrait", "with all four clues the easel offers to finish the portrait")
	level._on_portrait_inspected()
	await _frames(3)
	var d: DrawingMinigame = level.drawing
	await create_timer(level.FINALE_GRACE + 0.2).timeout
	_check(d != null and d.stage == "draw" and d.part_index == 0, "the drawing starts with Ann's eyes")
	_check(finale.all(func(s: Statue) -> bool: return s.visible) and finale.filter(func(s: Statue) -> bool: return s.is_awake()).size() == 2,
		"four models circle the easel; two hunt at a time (the Normal hunter cap)")
	_check(Statue.eyes_on_canvas and not player.is_physics_processing(), "Mai's eyes are on the canvas and she stays at the easel")
	var ne: Statue = level.get_node("Statues/FinaleNE")
	await _frames(5)
	_check(not ne.is_seen, "while she draws, nothing counts as seen")

	# Tracing the guide draws a part; the models slow down.
	var speed_before: float = ne.speed_scale
	await _trace_part(d)
	_check(d.part_index == 1 and gs.has_flag(&"portrait_eyes"), "tracing the guide finishes the eyes")
	_check(ne.speed_scale < speed_before, "each finished part slows the models (%.2f -> %.2f)" % [speed_before, ne.speed_scale])
	var guide_before := d.point_index
	d.pen(d.target_point() + Vector2(200, 200), true)
	_check(d.point_index == guide_before, "scribbling away from the guide doesn't count")

	# Looking up: the canvas drops away, drawing pauses, a glance locks the models.
	for s in finale:
		s.global_position = Vector3(12.6, 0, [-9.9, -14.1, -9.9, -14.1][finale.find(s)]) # in view, clear of the easel
	d.set_looking_up(true)
	await _frames(2)
	_check(not Statue.eyes_on_canvas and player.is_processing_unhandled_input(), "Space looks up from the canvas")
	var at := d.point_index
	d.pen(d.target_point(), true)
	_check(d.point_index == at, "drawing pauses while she looks up")
	player.rotation.y = -PI / 2.0
	player.get_node("Head").rotation.x = 0.0
	await create_timer(0.5).timeout
	var hunters := finale.filter(func(s: Statue) -> bool: return s.is_awake())
	_check(not hunters.is_empty() and hunters.all(func(s: Statue) -> bool: return s.state == Statue.State.LOCKED), "a glance up locks the hunting models in view")
	d.set_looking_up(false)
	await _frames(2)
	_check(Statue.eyes_on_canvas, "back to the canvas")

	# A restart keeps the finished parts.
	await _trace_part(d)
	_check(gs.has_flag(&"portrait_hands"), "the hands are drawn")
	await _load()
	await _frames(5)
	d = level.drawing
	_check(d != null and d.part_index == 2, "after a restart the finale resumes at Ann's face")
	await _trace_part(d)
	_check(d.stage == "sign" and gs.has_flag(&"portrait_face"), "after the face, she signs at the bottom of the canvas")
	_check(d._last_pos.distance_to(d.name_point(0)) < 1.0, "the pencil starts on her own name")

	# Signing Ann's name: the Seen ending.
	var ending_shown := [false]
	level.child_entered_tree.connect(func(n: Node) -> void:
		if n is EndingSequence:
			ending_shown[0] = true)
	d.pen(d.name_point(1), true)
	for i in 40:
		if not is_instance_valid(d) or d.stage == "done":
			break
		d.pen(d.name_point(1), true)
		await create_timer(0.1).timeout
	await _frames(3)
	_check(level.ending == "seen" and gs.has_flag(&"ending_seen"), "signing Ann's name gives the Seen ending")
	var all_still := true
	for s in get_nodes_in_group("statue"):
		if s is Statue and s.visible:
			all_still = all_still and s.state == Statue.State.DORMANT
	_check(all_still, "every statue stops for good")
	_check(not level.front_door.locked or gs.has_flag(&"front_open") or level.front_door.position != Vector3(0, 1.3, 5.15), "the front door opens")
	_check(level.get_node_or_null("MorningLight") != null, "morning light comes in")
	_check(level.get_node_or_null("Memorial/EighthName") != null and level.get_node("Memorial/EighthName").text == "Ann", "the memorial gets an eighth name in pencil")
	await create_timer(9.0).timeout
	_check(ending_shown[0], "then the epilogue and credits")
	var ep: EndingSequence = level.find_children("*", "EndingSequence", true, false)[0] if not level.find_children("*", "EndingSequence", true, false).is_empty() else null
	var texts := ""
	if ep:
		for c in ep._cards:
			texts += c[0]
	_check("demolished seven days later" in texts and "titled Ann" in texts and "HOLD THE POSE" in texts, "epilogue (with the Seen line) and credits")

	# Signing her own name: the Lifeless ending.
	Statue.eyes_on_canvas = false
	for f in [&"ending_seen", &"portrait_face"]:
		gs.flags.erase(f) if gs.get("flags") is Dictionary else null
	gs.new_game()
	for f in [&"story_started", &"studio_tutorial_done", &"finale_started", &"portrait_eyes", &"portrait_hands", &"portrait_face"]:
		gs.set_flag(f)
	for c in [&"sketchbook", &"class_photo", &"teachers_letter", &"sign_in_sheet"]:
		gs.add_clue(c)
	await _load()
	await _frames(5)
	d = level.drawing
	_check(d != null and d.stage == "sign", "(second run) straight to signing")
	for i in 40:
		if not is_instance_valid(d) or d.stage == "done":
			break
		d.pen(d.name_point(0), true)
		await create_timer(0.1).timeout
	await create_timer(3.5).timeout
	_check(level.ending == "lifeless" and level.get_node_or_null("MaiStatue") != null, "signing Mai's name: a new statue with her face stands at the easel")
	await create_timer(5.0).timeout
	ep = null
	for n in level.find_children("*", "EndingSequence", true, false):
		ep = n
	var lifeless_text := ""
	if ep:
		for c in ep._cards:
			lifeless_text += c[0]
	_check(ep != null and not ("titled Ann" in lifeless_text), "credits roll without the Seen epilogue line")

	gs.set_difficulty(difficulty_before)
	Statue.eyes_on_canvas = false
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
