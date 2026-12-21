extends SceneTree
## Headless check for Phase 1.4: wake states, glance lock, stalk steps, spacing, safe doorways, hunter cap.
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_states.gd

var _failures := 0
var level: Node
var player: Player
var statue: Statue
var statue2: Statue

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

func _face(target: Vector3, extra_yaw_deg := 0.0) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _reset(s: Statue, pos: Vector3) -> void:
	s.global_position = pos
	s.state = Statue.State.DORMANT
	s.wake_pending = false

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	# These checks use the Normal numbers. Play on Normal and put the saved choice back at the end.
	var saved_difficulty: int = root.get_node("GameState").difficulty
	root.get_node("GameState").set_difficulty(1)
	level = load("res://levels/test_statue.tscn").instantiate()
	for n in ["Statue", "Statue2"]:
		level.get_node(n).start_awake = false
	root.add_child(level)
	player = level.get_node("Player")
	player.reload_on_death = false
	player.set_physics_process(false) # Placed by hand; no input.
	statue = level.get_node("Statue")
	statue2 = level.get_node("Statue2")
	var t := statue.get_tuning()
	_check(is_equal_approx(t.unseen_speed, 2.4) and is_equal_approx(t.glance_lock, 3.0) and t.max_hunters == 2,
		"Normal tuning loaded (2.4 m/s, 3.0 s lock, 2 hunters)")
	await _frames(30) # navmesh bake
	statue2.global_position = Vector3(9, 0, 9)
	player.global_position = Vector3(0, 0, 6)
	_face(Vector3(0, 0, 20))

	# Dormant: does not move until woken.
	_reset(statue, Vector3(0, 0, -4))
	await _frames(60)
	_check(statue.state == Statue.State.DORMANT and _flat(statue.global_position, Vector3(0, 0, -4)) < 0.01, "starts Dormant and stays still")

	# Jogging within 8 m wakes it.
	player.is_jogging = true
	player.global_position = Vector3(0, 0, 3.5)
	await _frames(3)
	_check(statue.state == Statue.State.HUNTING, "jogging within 8 m wakes it")
	player.is_jogging = false

	# Hunting, unseen: moves in stalk steps about 0.96 m every 0.4 s.
	_reset(statue, Vector3(0, 0, -6))
	player.global_position = Vector3(0, 0, 6)
	_face(Vector3(0, 0, 20))
	var steps := [0]
	statue.stepped.connect(func() -> void: steps[0] += 1)
	var poses := {}
	statue.stepped.connect(func() -> void: poses[statue.current_pose] = true)
	statue.wake()
	var start := statue.global_position
	await create_timer(2.0).timeout
	var moved := _flat(statue.global_position, start)
	_check(steps[0] >= 4 and steps[0] <= 6, "steps every 0.4 s (%d steps in 2 s)" % steps[0])
	_check(moved > 3.8 and moved < 5.6, "covers about 2.4 m/s while unseen (%.2f m in 2 s)" % moved)
	_check(poses.size() >= 2, "changes pose as it steps")

	# Glance lock: seen 0.25 s -> Locked; holds 3.0 s even when looking away.
	_reset(statue, Vector3(0, 0, -4))
	statue.wake()
	_face(statue.global_position)
	await create_timer(0.12).timeout
	_check(statue.state == Statue.State.HUNTING, "a glance shorter than 0.25 s does not lock")
	await create_timer(0.3).timeout
	_check(statue.state == Statue.State.LOCKED, "seen 0.25 s -> Locked")
	_face(statue.global_position, 180.0)
	var locked_at := statue.global_position
	var warned := [false]
	statue.lock_warning.connect(func() -> void: warned[0] = true)
	await create_timer(2.0).timeout
	_check(statue.state == Statue.State.LOCKED and _flat(statue.global_position, locked_at) < 0.01, "stays Locked and still 2 s after looking away")
	_check(not warned[0], "no warning before the last 0.75 s")
	await create_timer(0.5).timeout
	_check(warned[0] and statue.get_node("Dust").emitting, "dust and warning in the last 0.75 s")
	await create_timer(0.7).timeout
	_check(statue.state == Statue.State.HUNTING, "lock ends after 3.0 s")

	# Looking again refreshes the lock.
	_reset(statue, Vector3(0, 0, -4))
	statue.wake()
	_face(statue.global_position)
	await create_timer(0.4).timeout
	await create_timer(2.5).timeout # still looking
	_check(statue.state == Statue.State.LOCKED and statue.get_lock_left() > 2.5, "keeps refreshing while watched (%.2f s left)" % statue.get_lock_left())

	# Spacing: two hunters never come closer than 1.2 m.
	_reset(statue, Vector3(-0.3, 0, -6))
	_reset(statue2, Vector3(0.3, 0, -7))
	player.global_position = Vector3(0, 0, 6)
	_face(Vector3(0, 0, 20))
	statue.wake()
	statue2.wake()
	var closest := INF
	for i in 120:
		await physics_frame
		closest = minf(closest, _flat(statue.global_position, statue2.global_position))
	_check(closest >= 1.15, "two hunters keep 1.2 m apart (closest %.2f m)" % closest)

	# Hunter cap: a third statue waits until a slot frees.
	var statue3: Statue = load("res://scenes/statue.tscn").instantiate()
	level.add_child(statue3)
	statue3.global_position = Vector3(-8, 0, -8)
	await _frames(2)
	statue3.wake()
	await _frames(2)
	_check(statue3.state == Statue.State.DORMANT and statue3.wake_pending, "third statue waits (hunter cap 2)")
	statue2.state = Statue.State.DORMANT
	await _frames(2)
	_check(statue3.state == Statue.State.HUNTING, "wakes when a hunter slot frees")
	statue3.queue_free()
	_reset(statue2, Vector3(9, 0, 9))

	# Safe doorway: a lit threshold blocks the path; switching its lamp off lets statues through.
	var gate := SafeThreshold.new()
	var lamp := OmniLight3D.new()
	level.add_child(lamp)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 3, 1.0)
	shape.shape = box
	gate.add_child(shape)
	level.add_child(gate)
	gate.lamp_path = gate.get_path_to(lamp)
	gate.global_position = Vector3(0, 0, 0)
	_reset(statue, Vector3(0, 0, -4))
	player.global_position = Vector3(0, 0, 4)
	_face(Vector3(0, 0, 20))
	statue.wake()
	await create_timer(3.0).timeout
	_check(statue.global_position.z < -0.4, "never crosses a lit doorway (z=%.2f)" % statue.global_position.z)
	lamp.visible = false
	await create_timer(2.0).timeout
	_check(statue.global_position.z > 0.6, "crosses once the doorway lamp is off (z=%.2f)" % statue.global_position.z)
	gate.queue_free()

	# Debug label and difficulty presets.
	var label: Label3D = statue.get_node("DebugLabel")
	_check(label.visible and label.text.begins_with(Statue.State.keys()[statue.state].capitalize()), "debug label shows the state (\"%s\")" % label.text.replace("\n", " | "))
	var easy: StatueTuning = load("res://tuning/statue_tuning_easy.tres")
	var hard: StatueTuning = load("res://tuning/statue_tuning_hard.tres")
	_check(is_equal_approx(easy.unseen_speed, 1.9) and is_equal_approx(easy.glance_lock, 4.5) and easy.touches_before_restart == 3 and easy.max_hunters == 1, "Easy preset matches the tuning sheet")
	_check(is_equal_approx(hard.unseen_speed, 3.0) and is_equal_approx(hard.glance_lock, 1.5) and hard.touches_before_restart == 1 and hard.max_hunters == 3, "Hard preset matches the tuning sheet")
	var gs: Node = root.get_node("GameState")
	gs.set_difficulty(gs.Difficulty.HARD)
	_check(StatueTuning.current(statue) == hard, "GameState.set_difficulty switches the tuning")
	gs.set_difficulty(gs.Difficulty.NORMAL)
	gs.set_difficulty(saved_difficulty)

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
