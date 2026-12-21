extends SceneTree
## Headless check for Phase 2.3 (room checkpoints). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_checkpoints.gd

var _failures := 0
var game_state: Node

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

func _wait_for_reload(old: Node) -> Node:
	for i in 180:
		await physics_frame
		if current_scene != old and current_scene != null and current_scene.is_node_ready():
			await _frames(2)
			return current_scene
	return null

func _run() -> void:
	game_state = root.get_node("GameState")
	game_state.new_game()
	var level: Node = load("res://levels/vertical_slice.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(20)
	_check(game_state.current_checkpoint == &"entrance_hall", "the game starts with the entrance hall checkpoint")

	# Restart before reaching the classroom: back at the hall start.
	var player: Player = level.get_node("Player")
	player.global_position = Vector3(-3, 0, -2)
	game_state.restart_room()
	level = await _wait_for_reload(level)
	await _frames(20)
	player = level.get_node("Player")
	_check(level != null and _flat(player.global_position, Vector3(0, 0, 3)) < 0.3, "restart in the hall puts Mai back at the start")
	_check(game_state.deaths == 0, "a pause-menu restart does not count a death")

	# Start the story, enter the classroom doorway: new checkpoint.
	level.get_node("Portrait").interact(player)
	_close_inspect()
	level.get_node("ClassroomDoor").open()
	await _frames(50)
	player.global_position = Vector3(0, 0, -16.2)
	await _frames(5)
	_check(game_state.current_checkpoint == &"classroom", "walking into the classroom doorway sets the classroom checkpoint")

	# Disturb the room, get touched once, take the sketchbook, then die.
	var west: Statue = level.get_node("Statues/StatueWest")
	west.global_position = Vector3(-3, 0, -20)
	var drawer: Drawer = level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer")
	drawer.open(true)
	drawer.get_node("Sketchbook").interact(player)
	_close_inspect()
	game_state.register_touch()
	_check(game_state.is_cracked(), "screen is cracked after a touch")
	player.reload_on_death = true
	player.death_scare_seconds = 0.2
	player.die(west)
	level = await _wait_for_reload(level)
	_check(level != null, "the room restarts after the death scare")
	player = level.get_node("Player")
	west = level.get_node("Statues/StatueWest")
	var east: Statue = level.get_node("Statues/StatueEast")
	_check(_flat(player.global_position, Vector3(0, 0, -15.8)) < 0.3 and absf(wrapf(player.rotation.y, -PI, PI)) < 0.05,
		"Mai respawns at the classroom doorway facing the room (%s)" % player.global_position)
	_check(_flat(west.global_position, Vector3(0, 0, -22.7)) < 0.6 and _flat(east.global_position, Vector3(4.5, 0, -21.4)) < 0.6,
		"statues are back at their start poses")
	await _frames(20)
	_check(not game_state.is_cracked() and game_state.deaths == 1, "cracked state cleared, death counted")
	_check(game_state.has_clue(&"sketchbook") and level.find_child("Sketchbook", true, false) == null, "the sketchbook stays found")
	_check(level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer").is_open, "the drawer stays open")
	_check(level.get_node("ClassroomDoor").collision_layer == 0 and game_state.has_flag(&"story_started"), "the story and classroom door stay open")
	_check(west.is_awake() and east.is_awake(), "both statues wake again for the escape")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)


## Inspecting pauses the game until the HUD's inspect view is closed, as a player would with E.
func _close_inspect() -> void:
	var hud := current_scene.get_node_or_null(^"HUD") if current_scene else null
	if hud == null:
		hud = get_first_node_in_group(&"hud")
	if hud and hud.is_inspecting:
		hud.close_inspect()
