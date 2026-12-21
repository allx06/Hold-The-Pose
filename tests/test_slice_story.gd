extends SceneTree
## Headless check for Phase 2.2: story trigger, tutorial bust, plate puzzle, sketchbook and escape. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_story.gd

var _failures := 0
var level: Node
var player: Player
var game_state: Node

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
	create_timer(120.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _place(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO

func _face(target: Vector3, extra_yaw_deg := 0.0) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _look_at(target: Vector3) -> void:
	var eye := player.get_camera().global_position
	var d := target - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _run() -> void:
	game_state = root.get_node("GameState")
	game_state.new_game()
	var messages: Array[String] = []
	game_state.message.connect(func(t: String, _s: float) -> void: messages.append(t))
	level = load("res://levels/vertical_slice.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.reload_on_death = false
	player.set_physics_process(false) # Placed by hand.
	var west: Statue = level.get_node("Statues/StatueWest")
	var east: Statue = level.get_node("Statues/StatueEast")
	var bust: Statue = level.get_node("Statues/TutorialBust")
	var door: LockedDoor = level.get_node("ClassroomDoor")
	var drawer: Drawer = level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer")
	var sketchbook: Clue = drawer.get_node("Sketchbook")
	await _frames(30)

	# Tutorial bust: turns toward Mai only while unseen.
	_place(Vector3(4.6, 0, 4.0)) # South of the bust, which starts facing west.
	_face(bust.global_position, 180.0)
	var yaw_before := bust.rotation.y
	await _seconds(1.5)
	var to_player := player.global_position - bust.global_position
	var facing_err := absf(wrapf(atan2(-to_player.x, -to_player.z) - bust.rotation.y, -PI, PI))
	_check(absf(wrapf(bust.rotation.y - yaw_before, -PI, PI)) > 0.5 and facing_err < 0.2, "the bust turns to face Mai while she looks away")
	_check(_flat(bust.global_position, Vector3(4.9, 0, 0.6)) < 0.01, "the bust never moves")
	_place(Vector3(2.0, 0, 3.5))
	_face(bust.global_position)
	await _seconds(0.5)
	var locked_yaw := bust.rotation.y
	await _seconds(1.0)
	_check(bust.state == Statue.State.LOCKED and is_equal_approx(bust.rotation.y, locked_yaw), "the bust holds still while watched")
	_place(Vector3(0, 0, 3))

	# Story trigger at the portrait.
	_check(door.locked, "classroom door locked before the story starts")
	level.get_node("Portrait").interact(player)
	_close_inspect()
	await _frames(5)
	_check(game_state.has_flag(&"story_started"), "inspecting the portrait starts the story")
	_check(messages.any(func(m: String) -> bool: return "front door slams" in m), "the front door slams (message shown)")
	_check(not door.locked, "the classroom door unlocks")
	door.interact(player)
	await _seconds(1.0)
	_check(door.collision_layer == 0, "the classroom door opens")

	# Entering the classroom wakes only the plate statue (cap 1).
	_check(west.state == Statue.State.DORMANT and east.state == Statue.State.DORMANT, "both practice models start Dormant")
	_place(Vector3(0, 0, -18.4))
	_face(Vector3(0, 0, -10)) # Looking back at the hallway.
	await _frames(5)
	_check(west.is_awake() and not east.is_awake(), "entering the classroom wakes the plate statue only")
	east.wake()
	await _frames(2)
	_check(not east.is_awake() and east.wake_pending, "the second statue waits (hunter cap 1 before the clue)")

	# Lure it off the plate: it follows Mai, the drawer opens.
	var plate: PressurePlate = level.get_node("NavigationRegion3D/ClassroomProps/Plate")
	_check(plate.pressed and not drawer.is_open and sketchbook.collision_layer == 0, "drawer shut and sketchbook unreachable while the plate is pressed")
	for i in 240:
		await physics_frame
		if drawer.is_open:
			break
	_check(not plate.pressed and drawer.is_open, "luring the statue off the plate opens the drawer")
	_check(sketchbook.collision_layer == 8, "the sketchbook is reachable")
	_face(west.global_position) # Lock it before it reaches Mai.
	await _seconds(0.5)
	_check(west.state == Statue.State.LOCKED, "glancing locks the lured statue")

	# Take the sketchbook.
	var inspected: Array[String] = []
	game_state.inspect_requested.connect(func(title: String, _b: String, thought: String) -> void: inspected.append(title + "|" + thought))
	await _seconds(0.7)
	_place(Vector3(0.45, 0, -22.2))
	_look_at(sketchbook.global_position)
	await _frames(3)
	player._update_interact_target() # The player's own physics step is off in this test.
	_check(player.interact_target == sketchbook, "crosshair finds the sketchbook in the open drawer")
	player.try_interact()
	_close_inspect()
	await _frames(3)
	_check(game_state.has_clue(&"sketchbook") and "eyes" in game_state.journal.get(&"sketchbook", ""), "sketchbook stored with its journal entry (Ann's eyes)")
	_check(inspected.size() == 1 and "alive" in inspected[0], "inspect view shows the sketchbook and Mai's thought")
	_check(not is_instance_valid(sketchbook), "the sketchbook is gone from the drawer")
	await _frames(3)
	_check(west.is_awake() and east.is_awake() and east.get_hunter_cap() == 2, "taking it wakes both statues (cap 2)")

	# Escape to the lit hallway.
	_check(not game_state.has_flag(&"slice_complete"), "slice not complete yet")
	_place(Vector3(0, 0, -11))
	await _frames(5)
	_check(game_state.has_flag(&"slice_complete"), "reaching the hallway with the sketchbook ends the slice")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)


## Inspecting pauses the game until the HUD's inspect view is closed, as a player would with E.
func _close_inspect() -> void:
	var hud := current_scene.get_node_or_null(^"HUD") if current_scene else null
	if hud == null:
		hud = get_first_node_in_group(&"hud")
	if hud and hud.is_inspecting:
		hud.close_inspect()
