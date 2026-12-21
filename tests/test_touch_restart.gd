extends SceneTree
## Headless check for Phase 1.5 (two-touch rule). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_touch_restart.gd

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _seconds(s: float) -> void:
	await _frames(roundi(s * Engine.physics_ticks_per_second))

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _face(player: Player, target: Vector3, extra_yaw_deg := 0.0) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _load_level() -> Node:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	level.get_node("Statue2").start_awake = false
	root.add_child(level)
	current_scene = level
	level.get_node("Statue2").global_position = Vector3(9, 0, 9)
	await _frames(20)
	return level

func _wait_for_reload(old: Node, max_seconds: float) -> Node:
	for i in roundi(max_seconds * Engine.physics_ticks_per_second):
		await physics_frame
		if current_scene != old and current_scene != null and current_scene.is_node_ready():
			await _frames(10)
			return current_scene
	return null

func _wait_touch(player: Player, statue: Statue, max_seconds: float) -> bool:
	for i in roundi(max_seconds * Engine.physics_ticks_per_second):
		await physics_frame
		if statue.state == Statue.State.STUNNED or player.is_dead:
			return true
	return false

func _run() -> void:
	var game_state: Node = root.get_node("GameState")
	game_state.new_game()
	game_state.add_clue(&"sketchbook")

	var level := await _load_level()
	var player: Player = level.get_node("Player")
	var statue: Statue = level.get_node("Statue")
	player.death_scare_seconds = 0.4
	player.set_physics_process(true)

	# A Locked statue right next to Mai is harmless.
	statue.global_position = Vector3(0, 0, -4)
	player.global_position = Vector3(0, 0, -3.3)
	_face(player, statue.global_position)
	await _seconds(0.6)
	_check(statue.state == Statue.State.LOCKED, "watched statue is Locked")
	await _seconds(1.0)
	_check(not player.is_dead and game_state.touch_count == 0, "standing next to a Locked statue is safe")

	# First touch: knockback about 3 m, cracked screen, statue stunned 4 s.
	player.global_position = Vector3(0, 0, 0)
	statue.global_position = Vector3(0, 0, -4)
	_face(player, statue.global_position, 180.0)
	_check(await _wait_touch(player, statue, 6.0), "unwatched statue reaches Mai")
	var hit_at := player.global_position
	_check(not player.is_dead and game_state.touch_count == 1, "first touch does not restart")
	_check(statue.state == Statue.State.STUNNED, "the statue that touched is Stunned")
	_check(player.is_cracked() and player.get_node("CrackOverlay").get_child(0).visible, "screen edges crack")
	await _seconds(1.2)
	var pushed := _flat(player.global_position, hit_at)
	_check(pushed > 2.4 and pushed < 3.6, "knocked back about 3 m (%.2f m)" % pushed)
	var stunned_at := statue.global_position
	await _seconds(2.5)
	_check(statue.state == Statue.State.STUNNED and _flat(statue.global_position, stunned_at) < 0.01, "stays Stunned and still")
	await _seconds(0.5)
	_check(statue.state == Statue.State.HUNTING, "stun ends after 4 s")

	# Second touch within 30 s: death scare, then the room restarts with clues kept.
	var died := [false]
	player.died.connect(func(_by: Node3D) -> void: died[0] = true)
	_check(await _wait_touch(player, statue, 8.0), "statue reaches Mai again")
	_check(died[0] and player.is_dead, "second touch within 30 s -> death scare")
	_check(level.find_child("DeathScare", true, false) != null, "death scare overlay plays")
	var new_level := await _wait_for_reload(level, 3.0)
	_check(new_level != null, "the room restarts")
	_check(game_state.has_clue(&"sketchbook") and game_state.deaths == 1, "clues kept, death counted")
	_check(game_state.touch_count == 0, "touch count cleared after the restart")

	# A touch more than 30 s after the first counts as a first touch again.
	game_state.clear_touches()
	game_state.register_touch()
	game_state._last_touch_msec -= 31000
	_check(not game_state.register_touch(), "a touch 31 s later is a first touch again")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
