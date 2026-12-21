extends SceneTree
## Headless check for Phase 4.5 (basement storeroom) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_basement.gd

const LOW := -4.5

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
	create_timer(150.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _face(target: Vector3) -> void:
	var d := target - player.get_camera().global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _snap(where: Vector3, look: Vector3) -> void:
	player.global_position = where
	await _frames(2)
	_face(look)
	await _frames(2)
	gs.refill_shots()
	player.get_photo_camera()._cooldown_left = 0.0
	player.get_photo_camera().take_photo()
	await _frames(3)

func _load() -> void:
	level = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	await _frames(5)
	for i in 600:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _run() -> void:
	gs = root.get_node("GameState")
	gs.new_game()
	for f in [&"story_started", &"stair_gate_open", &"basement_open"]:
		gs.set_flag(f)
	await _load()
	var west: Statue = level.get_node("Statues/BasementWest")
	var east: Statue = level.get_node("Statues/BasementEast")
	var light: Flashlight = player.get_flashlight()
	var box: FuseBox = level.get_node("FuseBox")
	var sheet: Clue = level.get_node("SignInSheet")
	var fuses: Array = level.get_node("Fuses").get_children()

	_check(fuses.size() == 3, "three fuses in the basement")
	var hidden := true
	for f in fuses:
		hidden = hidden and not f.is_revealed and f.collision_layer == 0 and f.get_child(0).layers == 1 << 19
	_check(hidden, "the fuses can't be seen or taken before a photo catches them")
	_check(sheet.collision_layer == 0, "the sign-in sheet is out of reach in the dark")

	# Walking in kills the flashlight and wakes the two models.
	player.global_position = Vector3(3.15, LOW, -34.4)
	await _frames(5)
	_check(light.is_dead and not light.is_on, "the flashlight dies at the basement door")
	light.toggle()
	_check(not light.is_on, "F does nothing while it's dead")
	_check(west.is_awake() and east.is_awake(), "both practice models wake")

	# In the dark a flash is the only thing that holds them.
	player.global_position = Vector3(1.0, LOW, -36.0)
	_face(west.global_position + Vector3(0, 1.4, 0))
	await _frames(3)
	_check(not west.is_seen, "looking at a model in the dark doesn't hold it")
	await _snap(Vector3(1.0, LOW, -36.0), west.global_position + Vector3(0, 1.4, 0))
	_check(west.state == Statue.State.LOCKED, "a flash photo locks it")
	# (The models are put to sleep for the fuse checks, so they don't wander into the camera's line.)
	west.sleep()
	east.sleep()

	# Photos reveal the fuses; then she can pick them up.
	await _snap(Vector3(-6.5, LOW, -34.4), fuses[1].global_position)
	_check(fuses[1].is_revealed and fuses[1].collision_layer == 8 and fuses[1].get_child(0).layers == 1, "a photo reveals the fuse it catches, and it glints")
	_check(not fuses[0].is_revealed and not fuses[2].is_revealed, "the others stay hidden")
	fuses[1].interact(player)
	await _frames(2)
	_check(gs.has_flag(&"fuse_b"), "she takes the fuse")
	box.interact(player)
	_check(box.inserted_count() == 1 and not box.is_powered(), "one fuse in the box isn't enough")
	await _snap(Vector3(-9.0, LOW, -40.0), fuses[0].global_position)
	await _snap(Vector3(2.5, LOW, -44.0), fuses[2].global_position)
	_check(fuses[0].is_revealed and fuses[2].is_revealed, "photos reveal the other two")
	fuses[0].interact(player)
	fuses[2].interact(player)
	await _frames(2)
	var power_seen := [false]
	box.powered.connect(func() -> void: power_seen[0] = true)
	box.interact(player)
	await _frames(3)
	_check(power_seen[0] and gs.has_flag(&"basement_power"), "the last fuse powers the basement")
	var lit := true
	for n in ["BasementLampEast", "BasementLampWest", "BasementLampDesk"]:
		lit = lit and level.get_node("Lamps/%s/LightZone" % n).enabled
	_check(lit, "the basement lamps come on")
	_check(not light.is_dead and light.is_on, "the flashlight comes back")
	_check(sheet.collision_layer == 8, "the sign-in sheet can be reached now")
	sheet.interact(player)
	var hud := level.get_node("HUD")
	if hud.is_inspecting:
		hud.close_inspect()
	paused = false
	await _frames(3)
	_check(gs.has_clue(&"sign_in_sheet"), "she takes the burned sign-in sheet")

	# All four clues: the portrait in the studio is ready for the finale (4.6).
	for c in [&"sketchbook", &"class_photo", &"teachers_letter"]:
		gs.add_clue(c)
	var portrait: Node = level.get_node("Portrait")
	_check(portrait.interact_prompt == "Finish the portrait", "with eyes, hands, face and signature, the easel offers to finish the portrait")
	level._on_portrait_inspected()
	await _frames(3)
	_check(gs.has_flag(&"finale_ready"), "using it starts the finale setup")
	paused = false

	# Restart after power: lamps on, fuses gone, flashlight fine.
	level.queue_free()
	await _frames(3)
	await _load()
	_check(level.get_node("Fuses").get_child_count() == 0 or level.get_node("Fuses").get_children().all(func(f): return f.is_queued_for_deletion()), "taken fuses stay taken")
	_check(level.get_node("Lamps/BasementLampDesk/LightZone").enabled, "the lights stay on after a restart")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
