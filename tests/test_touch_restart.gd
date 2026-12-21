extends SceneTree
## Headless check for Phase 1.5 and the Phase 1 "Done when" gate. Run:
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

func _load_level() -> Node:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(20)
	return level

## Waits until the scene has been reloaded (a new current_scene) or the time runs out.
func _wait_for_reload(old: Node, max_seconds: float) -> Node:
	for i in roundi(max_seconds * Engine.physics_ticks_per_second):
		await physics_frame
		if current_scene != old and current_scene != null and current_scene.is_node_ready():
			await _frames(10)
			return current_scene
	return null

func _run() -> void:
	var game_state: Node = root.get_node("GameState")
	game_state.new_game()
	game_state.add_clue(&"sketchbook")

	var level := await _load_level()
	var player: Player = level.get_node("Player")
	var statue: Statue = level.get_node("Statue")
	var light := player.get_flashlight()
	player.death_scare_seconds = 0.4

	# Walking up to a frozen statue is safe.
	light.set_on(true)
	statue.global_position = Vector3(0, 0, -4)
	player.global_position = Vector3(0, 0, -2.6)
	_face(player, statue.global_position)
	await _seconds(1.0)
	_check(statue.is_frozen and not player.is_dead, "touching a frozen statue does not kill")

	# Done-when, part 1: turning off the flashlight gets the player caught.
	player.global_position = Vector3(0, 0, 5)
	_face(player, statue.global_position)
	await _seconds(1.0)
	_check(statue.is_frozen, "watched in light: frozen")
	var caught_by: Array = []
	statue.caught_player.connect(func(p: Player) -> void: caught_by.append(p))
	light.set_on(false)
	for i in roundi(5.0 * Engine.physics_ticks_per_second):
		await physics_frame
		if player.is_dead:
			break
	_check(player.is_dead and caught_by.size() == 1, "flashlight off: the statue catches the player")
	_check(level.find_child("DeathScare", true, false) != null, "death scare overlay plays")
	var dead_at := player.global_position
	Input.action_press("move_forward")
	await _seconds(0.2)
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(dead_at) < 0.01, "player cannot move while dead")

	# Respawn: scene reloads, clue kept, death counted.
	level = await _wait_for_reload(level, 3.0)
	_check(level != null, "checkpoint reloads after the scare")
	if level == null:
		quit(1)
		return
	player = level.get_node("Player")
	statue = level.get_node("Statue")
	_check(not player.is_dead and player.global_position.distance_to(Vector3(0, 0, 5)) < 0.2, "player back at the spawn point")
	_check(game_state.has_clue(&"sketchbook"), "clues are kept after death")
	_check(game_state.deaths == 1, "death counted (%d)" % game_state.deaths)

	# Done-when, part 2: looking away gets the player caught too.
	player.death_scare_seconds = 0.4
	player.reload_on_death = false
	player.get_flashlight().set_on(true)
	_face(player, statue.global_position)
	await _seconds(1.0)
	_check(statue.is_frozen, "after respawn: frozen again when watched in light")
	_face(player, statue.global_position, 180.0)
	for i in roundi(5.0 * Engine.physics_ticks_per_second):
		await physics_frame
		if player.is_dead:
			break
	_check(player.is_dead, "looking away: the statue catches the player")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
