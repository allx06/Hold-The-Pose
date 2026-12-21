extends SceneTree
## Headless check for Phase 3.5 (statue types) in levels/test_systems.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_kinds.gd

var _failures := 0
var player: Player

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	var level: Node = load("res://levels/test_systems.tscn").instantiate()
	for s in level.get_node("Statues").get_children():
		s.start_awake = false
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	var practice: Statue = level.get_node("Statues/PracticeModel")
	var tall: Statue = level.get_node("Statues/TallFigure")
	var bound: Statue = level.get_node("Statues/MirrorBound")
	bound.global_position = Vector3(9, 0, 9)
	for i in 30:
		await physics_frame

	# Sizes and numbers (Normal tuning).
	_check(is_equal_approx(practice.height, 1.7) and is_equal_approx(tall.height, 2.6), "practice model 1.7 m, tall figure 2.6 m")
	_check(is_equal_approx(tall.get_node("Mesh").scale.y, 2.6 / 1.7) and tall.get_sight_points()[0].y > 2.4, "the tall figure is the same mesh scaled up")
	_check(is_equal_approx(practice.get_glance_lock(), 3.0) and absf(tall.get_glance_lock() - 2.0) < 0.01, "lock 3.0 s (practice) and 2.0 s (tall)")
	var bust := Statue.new()
	_check(Statue.KIND_HEIGHT[Statue.Kind.BUST] == 1.0, "bust is 1.0 m")
	bust.free()

	# Speed: unseen for 2 s in the open north half.
	player.global_position = Vector3(0, 0, -9) # North wall; statues come from the south... keep them in the north half.
	player.rotation.y = 0.0 # Facing the north wall, away from the statues.
	player.get_flashlight().set_on(false)
	practice.global_position = Vector3(-6, 0, -1.5)
	tall.global_position = Vector3(6, 0, -1.5)
	var p0 := practice.global_position
	var t0 := tall.global_position
	practice.wake()
	tall.wake()
	await create_timer(2.0).timeout
	var pd := _flat(practice.global_position, p0)
	var td := _flat(tall.global_position, t0)
	_check(pd > 3.6 and pd < 5.4, "practice model covers about 2.4 m/s (%.2f m in 2 s)" % pd)
	_check(td > 4.6 and td < 6.6, "tall figure covers about 3.0 m/s (%.2f m in 2 s)" % td)

	# Doorways: the tall figure cannot get through a 2.4 m doorway; the practice model can.
	practice.state = Statue.State.DORMANT
	tall.state = Statue.State.DORMANT
	player.global_position = Vector3(0, 0, 6)
	player.rotation.y = PI # Facing south, away.
	practice.global_position = Vector3(-1.5, 0, -3)
	tall.global_position = Vector3(1.5, 0, -3)
	await _frames(3)
	practice.wake()
	tall.wake()
	var tall_crossed := false
	var practice_crossed := false
	for i in 300:
		await physics_frame
		if tall.global_position.z > 0.2:
			tall_crossed = true
		if practice.global_position.z > 0.2:
			practice_crossed = true
	_check(practice_crossed, "the practice model walks through a doorway")
	_check(not tall_crossed, "the tall figure cannot fit through it (z %.2f)" % tall.global_position.z)

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
