extends SceneTree
## Headless check for Phase 1.2. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_flashlight.gd

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	_run.call_deferred()

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventAction.new()
	r.action = action
	Input.parse_input_event(r)

func _run() -> void:
	var level: Node = load("res://levels/test_player.tscn").instantiate()
	root.add_child(level)
	var player: Player = level.get_node("Player")
	var light := player.get_flashlight()
	player.global_position = Vector3(0, 0, 6)
	await _frames(20)

	_check(light != null and light.is_on and light.visible, "flashlight starts on")
	_press("flashlight")
	await _frames(3)
	_check(not light.is_on and not light.visible, "F turns it off")
	_press("flashlight")
	await _frames(3)
	_check(light.is_on and light.visible, "F turns it on again")

	# Beam test. Player at z=6 looking toward -z.
	var eye := light.global_position
	_check(light.illuminates(eye + Vector3(0, 0, -5)), "lights a point 5 m straight ahead")
	_check(light.illuminates(eye + Vector3(1.0, 0, -5)), "lights a point slightly off-center")
	_check(not light.illuminates(eye + Vector3(4, 0, -5)), "does not light a point outside the cone")
	_check(not light.illuminates(eye + Vector3(0, 0, 5)), "does not light a point behind the player")
	_check(not light.illuminates(eye + Vector3(0, 0, -light.spot_range - 1)), "does not light past its range")

	# A wall in the way blocks the beam.
	var wall := StaticBody3D.new()
	wall.collision_layer = 4
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 3, 0.2)
	shape.shape = box
	wall.add_child(shape)
	level.add_child(wall)
	wall.global_position = eye + Vector3(0, 0, -3)
	await _frames(3)
	_check(not light.illuminates(eye + Vector3(0, 0, -5)), "a wall blocks the beam")
	wall.queue_free()
	await _frames(3)

	light.set_on(false)
	_check(not light.illuminates(eye + Vector3(0, 0, -5)), "lights nothing when off")
	light.set_on(true)

	# Flicker: none with no statue nearby, dips when a statue is close.
	var base := light.light_energy
	var min_far := base
	for i in 120:
		await process_frame
		min_far = minf(min_far, light.light_energy)
	_check(is_equal_approx(min_far, base), "steady with no statue nearby")
	var fake_statue := Node3D.new()
	fake_statue.add_to_group("statue")
	level.add_child(fake_statue)
	fake_statue.global_position = eye + Vector3(0, 0, -1.5)
	var min_near := base
	for i in 180:
		await process_frame
		min_near = minf(min_near, light.light_energy)
	_check(min_near < base * 0.7, "flickers with a statue 1.5 m away (dipped to %.0f%%)" % (100.0 * min_near / base))
	fake_statue.queue_free()

	# Battery (off by default).
	_check(not light.use_battery, "battery is off by default")
	light.use_battery = true
	light.battery_seconds = 0.5
	light.recharge_seconds = 0.0 # No recharge while checking the drain.
	light.charge = 1.0
	light.set_on(true)
	await create_timer(0.8).timeout
	_check(not light.is_on and light.charge == 0.0, "turns off when the battery runs out")
	light.set_on(true)
	_check(not light.is_on, "cannot turn on with an empty battery")
	light.recharge_seconds = 0.5
	await create_timer(0.6).timeout
	light.set_on(true)
	_check(light.is_on, "turns on again after recharging (charge %.2f)" % light.charge)

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
