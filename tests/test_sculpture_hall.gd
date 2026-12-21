extends SceneTree
## Headless check for Phase 4.4 (sculpture hall) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sculpture_hall.gd

const UP := 4.5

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

func _walk(points: Array, speed: float) -> void:
	for target in points:
		while player.global_position.distance_to(target) > 0.05:
			var step := (target as Vector3) - player.global_position
			player.global_position += step.limit_length(speed / 60.0)
			if step.length() > 0.1:
				player.rotation.y = atan2(-step.x, -step.z)
				player.get_node("Head").rotation.x = 0.0
			await physics_frame

func _run() -> void:
	gs = root.get_node("GameState")
	gs.new_game()
	for f in [&"story_started", &"stair_gate_open"]:
		gs.set_flag(f)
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
	var a: Statue = level.get_node("Statues/TallSouth")
	var b: Statue = level.get_node("Statues/TallNorth")
	var arch: Door = level.get_node("ArchDoor")
	var map := player.get_world_3d().navigation_map

	_check(a.kind == Statue.Kind.TALL and b.kind == Statue.Kind.TALL, "two tall figures in the sculpture hall")
	var into := NavigationServer3D.map_get_path(map, Vector3(12, UP, -36), Vector3(5.9, UP, -40), true)
	_check(into.size() > 0 and into[into.size() - 1].x > 7.2, "their navmesh never leads into the side corridor")
	var winch: DoorSwitch = level.get_node("GateWinch")
	_check(arch.is_open and not arch.player_can_use and winch.interact_prompt == "Lower the gate", "the arch between the bays has a gate, open at first, worked by a winch in the corridor")

	# Stepping into the corridor wakes them.
	player.global_position = Vector3(5.9, UP, -34.6)
	player.rotation.y = PI / 2.0
	player.get_flashlight().set_on(false)
	await _frames(5)
	_check(a.is_awake() and b.is_awake() and gs.has_flag(&"sculpture_entered"), "entering the side corridor wakes both")

	# From the north end of the corridor, they come round through the arch to the north doorway...
	player.global_position = Vector3(5.9, UP, -44.0)
	await create_timer(5.0).timeout
	_check(a.global_position.z < -39.5 or b.global_position.z < -39.5, "with the gate up they follow her through the arch into the north bay")
	_check(a.global_position.x > 7.2 and b.global_position.x > 7.2, "but neither fits through the corridor doorway")
	# ...and from the south end, back to the south doorway.
	player.global_position = Vector3(5.5, UP, -36.5)
	await create_timer(6.0).timeout
	_check(a.global_position.z > -39.5 and b.global_position.z > -39.5, "from the south end she lures both into the south bay")

	# With both at the south doorway, she drops the gate and walks north through the corridor.
	_face(winch.global_position)
	await _frames(2)
	winch.interact(player)
	await _frames(60)
	_check(not arch.is_open, "the winch drops the gate behind them")
	await _walk([Vector3(5.9, UP, -42.6), Vector3(5.9, UP, -43.0), Vector3(8.2, UP, -43.0), Vector3(12.0, UP, -40.6)], 3.0)

	# Cut off: they stay in the south bay while she climbs to the balcony.
	# Up the balcony stairs on her own feet (physics, not teleports).
	await _climb([Vector3(14.9, UP, -40.3), Vector3(14.9, UP, -41.2), Vector3(14.9, UP + 2.6, -45.0), Vector3(9.4, UP + 2.6, -45.3)])
	_check(player.global_position.y > UP + 2.4, "she can walk up the balcony stairs")
	await create_timer(6.0).timeout
	_check(a.global_position.z > -39.4 and b.global_position.z > -39.4, "with the gate down, both stay cut off in the south bay")
	_check(gs.touch_count == 0 and gs.deaths == 0, "she gets there untouched")
	var letter: Node3D = level.get_node("TeachersLetter")
	_check(player.get_camera().global_position.distance_to(letter.global_position) < 2.0, "the letter is in reach on the balcony")
	letter.interact(player)
	var hud := level.get_node("HUD")
	if hud.is_inspecting:
		hud.close_inspect()
	paused = false
	await _frames(3)
	_check(gs.has_clue(&"teachers_letter"), "she takes Ms. Reyes's letter")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)

## Walks with the real movement code (move_and_slide with gravity) toward each point in turn.
func _climb(points: Array) -> void:
	for target in points:
		var e := 0.0
		while Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() > 0.25 and e < 8.0:
			var d: Vector3 = target - player.global_position
			d.y = 0.0
			d = d.normalized()
			player.velocity = Vector3(d.x * 3.0, -2.0 if player.is_on_floor() else player.velocity.y - 9.8 / 60.0, d.z * 3.0)
			player.move_and_slide()
			e += 1.0 / 60.0
			await physics_frame
