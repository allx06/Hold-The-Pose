extends SceneTree
## Headless check for Phase 4.2 (main studio, first visit) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_studio_tutorial.gd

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
	create_timer(120.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _load() -> void:
	if level:
		level.queue_free()
		await process_frame
	paused = false
	level = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	await _frames(5)
	for i in 600:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _face(target: Vector3) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = 0.0

func _faces(statue: Statue, point: Vector3) -> bool:
	var fwd := -statue.global_transform.basis.z
	var to := (point - statue.global_position)
	return Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.9

func _close_inspect() -> void:
	var hud := level.get_node_or_null("HUD")
	if hud and hud.is_inspecting:
		hud.close_inspect()
	paused = false

## Walks Mai along `points`, a short hop each physics frame, looking where `look` says.
func _walk(points: Array, speed: float, look: Callable) -> void:
	for target in points:
		while player.global_position.distance_to(target) > 0.05:
			var step := (target as Vector3) - player.global_position
			player.global_position += step.limit_length(speed / 60.0)
			look.call()
			await physics_frame

func _run() -> void:
	gs = root.get_node("GameState")
	gs.new_game()
	await _load()
	player.set_physics_process(false)
	var north: Statue = level.get_node("Statues/StudioNorth")
	var south: Statue = level.get_node("Statues/StudioSouth")
	var doorway: Statue = level.get_node("Statues/DoorwayStatue")
	var easel := Vector3(8.1, 0, -12)

	_check(north.state == Statue.State.DORMANT and south.state == Statue.State.DORMANT, "two Dormant practice models in the studio")
	_check(not _faces(north, easel) and not _faces(south, easel), "they face the wall before the story starts")
	_check(not doorway.visible and doorway.collision_layer == 0, "the doorway statue is not there yet")

	# Mai walks in and draws on the portrait. She looks at the doorway while the inspect view is open.
	player.global_position = easel
	_face(Vector3(1.9, 1.2, -12)) # Looking back at the door.
	level.get_node("Portrait").interact(player)
	_close_inspect()
	await _frames(10)
	_check(gs.has_flag(&"story_started"), "the portrait starts the story")
	_check(_faces(north, easel) and _faces(south, easel), "both models now face Mai at the easel")
	_check(north.state == Statue.State.DORMANT and south.state == Statue.State.DORMANT, "and stay Dormant")
	_check(not doorway.visible, "nothing appears while Mai is looking at the doorway")

	# She turns back to the portrait: the statue appears by the door, awake.
	var messages: Array[String] = []
	gs.message.connect(func(t: String, _s: float) -> void: messages.append(t))
	_face(Vector3(9.0, 1.6, -12))
	await _frames(5)
	_check(doorway.visible and doorway.collision_layer != 0 and doorway.state == Statue.State.HUNTING,
		"once she looks away, a statue appears by the door, hunting")
	_check(_faces(doorway, player.global_position), "it faces her")
	_check(messages.any(func(m: String) -> bool: return "glance" in m), "a hint says a glance makes it hold its pose")

	# A glance locks it.
	_face(doorway.global_position + Vector3(0, 1.2, 0))
	await create_timer(0.4).timeout
	_check(doorway.state == Statue.State.LOCKED, "a glance locks it")

	# Slip past: walk to the door at walking speed, keeping an eye on it, then out into the hallway.
	var touches := [0]
	gs.touched.connect(func(_n: int, _max: int) -> void: touches[0] += 1)
	var look := func() -> void:
		_face(doorway.global_position + Vector3(0, 1.2, 0))
	await _walk([Vector3(4.2, 0, -12.6), Vector3(2.6, 0, -12.6), Vector3(0.3, 0, -12.2)], 3.0, look)
	await _frames(5)
	_check(touches[0] == 0, "she slips past without being touched")
	_check(gs.has_flag(&"studio_tutorial_done") and doorway.state == Statue.State.DORMANT, "out in the hallway the tutorial ends and it holds its pose")

	# A restart after the tutorial keeps the statue by the door, Dormant, and does not replay it.
	gs.set_checkpoint(&"studio", Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(0.3, 0, -12)))
	await _load()
	doorway = level.get_node("Statues/DoorwayStatue")
	_check(doorway.visible and doorway.state == Statue.State.DORMANT and level.doorway_stage == 3, "after a restart it is still by the door, Dormant")
	_check(_faces(level.get_node("Statues/StudioNorth"), Vector3(8.1, 0, -12)), "and the models still face the easel")

	# A restart before the tutorial ends replays it when Mai returns to the easel.
	gs.flags.erase(&"studio_tutorial_done")
	await _load()
	player.set_physics_process(false)
	doorway = level.get_node("Statues/DoorwayStatue")
	_check(not doorway.visible and level.doorway_stage == 0, "restarted mid-tutorial: the statue is gone again")
	player.global_position = Vector3(8.1, 0, -12)
	_face(Vector3(9.0, 1.6, -12))
	await _frames(8)
	_check(doorway.visible and doorway.is_awake(), "back at the easel, the doorway moment plays again")
	var hit := [0]
	gs.touched.connect(func(_n: int, _max: int) -> void: hit[0] += 1)
	await create_timer(5.0).timeout
	_check(hit[0] >= 1, "if she never looks back, it reaches her (the lesson)")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
