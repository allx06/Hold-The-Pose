extends SceneTree
## Headless check for Phase 1.1. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_player_controller.gd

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

func _run() -> void:
	var level: Node = load("res://levels/test_player.tscn").instantiate()
	root.add_child(level)
	var player: Player = level.get_node("Player")
	await _frames(30)
	_check(player.is_on_floor(), "player lands on the floor")

	# Walk forward for 1 second.
	var start := player.global_position
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	var moved := start.z - player.global_position.z
	_check(moved > 2.0 and moved < 3.2, "walks forward about walk speed (moved %.2f m)" % moved)

	# Mouse look turns the body (yaw) and head (pitch), with pitch clamped.
	var yaw_before := player.rotation.y
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(200, -10000)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._unhandled_input(motion)
	var pitch: float = rad_to_deg(player.get_node("Head").rotation.x)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_check(not is_equal_approx(player.rotation.y, yaw_before), "mouse turns the player")
		_check(absf(pitch - player.max_look_angle) < 0.01, "look up is clamped (%.1f deg)" % pitch)
	else:
		print("SKIP  mouse look (mouse capture unavailable headless)")
	# Free the mouse again so real mouse movement cannot turn the player during the rest of the test.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.rotation.y = 0
	player.get_node("Head").rotation.x = 0

	# Interact: stand 1.5 m in front of the test button.
	player.global_position = Vector3(0, 0, -1.5)
	player.get_node("Head").rotation.x = -0.2
	player.velocity = Vector3.ZERO
	await _frames(5)
	_check(player.interact_target != null and player.interact_target.name == "TestButton", "crosshair finds the test button")
	_check(player.try_interact(), "interact calls the button")
	player.global_position = Vector3(0, 0, 3)
	await _frames(5)
	_check(player.interact_target == null, "nothing targeted when far away")

	player.get_node("Head").rotation.x = 0

	# Head bob moves the camera while walking.
	Input.action_press("move_right")
	var max_bob := 0.0
	for i in 40:
		await physics_frame
		max_bob = maxf(max_bob, absf(player.get_camera().position.y))
	Input.action_release("move_right")
	_check(max_bob > 0.01, "head bob while walking (%.3f m)" % max_bob)

	# Crouch under the tunnel (slab bottom at 1.3 m), then stand up outside it.
	player.global_position = Vector3(-5, 0, 0)
	player.rotation.y = 0
	player.velocity = Vector3.ZERO
	Input.action_press("crouch")
	await _frames(20)
	_check(player.is_crouching, "crouch key crouches")
	var head_y: float = player.get_node("Head").position.y
	_check(head_y < 1.0, "camera lowers when crouched (%.2f m)" % head_y)
	Input.action_press("move_forward")
	await _frames(75)
	Input.action_release("move_forward")
	var z_in := player.global_position.z
	_check(z_in < -1.5 and z_in > -4.5, "walks into the tunnel while crouched (z %.2f)" % z_in)
	Input.action_release("crouch")
	await _frames(20)
	_check(player.is_crouching, "stays crouched under the low ceiling")
	Input.action_press("move_back")
	Input.action_press("crouch")
	await _frames(150)
	Input.action_release("move_back")
	Input.action_release("crouch")
	await _frames(30)
	_check(not player.is_crouching, "stands up again outside (z %.2f)" % player.global_position.z)

	# Jog: faster, stamina runs out in about 4 s and refills in about 6 s.
	player.global_position = Vector3(0, 0, 8)
	player.rotation.y = 0
	player.velocity = Vector3.ZERO
	await _frames(5)
	var jog_start := player.global_position
	Input.action_press("move_forward")
	Input.action_press("jog")
	await _frames(30) # reach full speed first
	jog_start = player.global_position
	await _frames(60)
	var jogged := jog_start.z - player.global_position.z
	_check(player.is_jogging and jogged > 3.6 and jogged < 4.4, "jogs at about 4.2 m/s (%.2f m in 1 s)" % jogged)
	player.global_position = Vector3(0, 0, 8)
	await _frames(200)
	_check(not player.is_jogging and player.stamina < 0.15, "stamina runs out after about 4 s of jogging")
	Input.action_release("jog")
	Input.action_release("move_forward")
	await _frames(370)
	_check(player.stamina > 0.99, "stamina refills in about 6 s (%.2f)" % player.stamina)

	# Quick turn: 180 degrees in 0.35 s.
	player.rotation.y = 0.3
	player.quick_turn()
	await create_timer(0.45).timeout
	var turned := absf(wrapf(player.rotation.y - (0.3 + PI), -PI, PI))
	_check(not player.is_turning and turned < 0.02, "Q turns 180 degrees in 0.35 s")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
