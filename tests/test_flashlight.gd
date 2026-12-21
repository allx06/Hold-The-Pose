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
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventAction.new()
	r.action = action
	Input.parse_input_event(r)

func _min_energy(light: Flashlight, frames: int) -> float:
	var low := light.light_energy
	for i in frames:
		await process_frame
		low = minf(low, light.light_energy)
	return low

func _run() -> void:
	var level: Node = load("res://levels/test_player.tscn").instantiate()
	root.add_child(level)
	var player: Player = level.get_node("Player")
	var light := player.get_flashlight()
	player.global_position = Vector3(0, 0, 6)
	await _frames(20)

	_check(light != null and light.is_on and light.visible, "flashlight starts on")
	_check(is_equal_approx(light.spot_angle, 35.0) and is_equal_approx(light.spot_range, 12.0), "35 degree cone, 12 m range")
	_check(not ("charge" in light) and not ("use_battery" in light), "no battery")
	_press("flashlight")
	await _frames(3)
	_check(not light.is_on and not light.visible, "F turns it off")
	_press("flashlight")
	await _frames(3)
	_check(light.is_on and light.visible, "F turns it on again")

	var eye := light.global_position
	_check(light.illuminates(eye + Vector3(0, 0, -5)), "lights a point 5 m ahead")
	_check(light.illuminates(eye + Vector3(3.0, 0, -5)), "lights a point 31 degrees off-center")
	_check(not light.illuminates(eye + Vector3(5, 0, -5)), "does not light a point 45 degrees off-center")
	_check(not light.illuminates(eye + Vector3(0, 0, 5)), "does not light a point behind")
	_check(not light.illuminates(eye + Vector3(0, 0, -12.5)), "does not light past 12 m")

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

	# Flicker only near statues (4 m) or when scripted.
	var base := light.light_energy
	_check(is_equal_approx(await _min_energy(light, 120), base), "steady with no statue nearby")
	var fake := Node3D.new()
	fake.add_to_group("statue")
	level.add_child(fake)
	fake.global_position = eye + Vector3(0, 0, -6)
	_check(is_equal_approx(await _min_energy(light, 120), base), "steady with a statue 6 m away")
	fake.global_position = eye + Vector3(0, 0, -1.5)
	var near := await _min_energy(light, 180)
	_check(near < base * 0.7, "flickers with a statue 1.5 m away (dipped to %.0f%%)" % (100.0 * near / base))
	fake.queue_free()
	await _frames(30)
	light.flicker_burst(1.5)
	var burst := await _min_energy(light, 60)
	_check(burst < base * 0.7, "scripted flicker burst works with no statue near")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
