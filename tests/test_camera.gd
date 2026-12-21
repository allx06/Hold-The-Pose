extends SceneTree
## Headless check for Phase 3.1 (camera flash). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_camera.gd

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
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _face(target: Vector3, extra_yaw_deg := 0.0) -> void:
	var d := target - player.global_position
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _run() -> void:
	var gs: Node = root.get_node("GameState")
	gs.new_game()
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	var hud: GameHUD = load("res://ui/hud.tscn").instantiate()
	hud.player_path = NodePath("../Player")
	level.add_child(hud)
	var statue: Statue = level.get_node("Statue")
	var statue2: Statue = level.get_node("Statue2")
	var cam := player.get_photo_camera()
	var light := player.get_flashlight()
	await _frames(20)
	statue2.global_position = Vector3(9, 0, 9)
	statue2.state = Statue.State.DORMANT

	_check(cam != null and gs.shots_left == 3, "camera on the player with 3 shots (Normal)")
	_check(hud.find_child("Film", true, false).text == "Film  3", "HUD shows the film count")
	_check(not player.get_camera().get_cull_mask_value(PhotoCamera.PHOTO_ONLY_LAYER), "normal view hides the photo-only layer")

	# In total darkness: flashlight off, no lamp. A plain look does not lock it; the flash does, for 6 s.
	light.set_on(false)
	statue.global_position = Vector3(0, 0, -3)
	statue.state = Statue.State.HUNTING
	player.global_position = Vector3(0, 0, 5)
	_face(statue.global_position)
	await _frames(30)
	_check(statue.state == Statue.State.HUNTING and not statue.is_seen, "in the dark, looking alone does not lock")
	statue.set_physics_process(false)
	var photos := []
	cam.photo_taken.connect(func(locked: Array) -> void: photos.append(locked))
	_check(cam.take_photo(), "right mouse takes a photo")
	_check(statue.state == Statue.State.LOCKED and is_equal_approx(statue.get_lock_left(), 6.0), "the flash locks it for 6 s (%.1f)" % statue.get_lock_left())
	_check(gs.shots_left == 2 and hud.find_child("Film", true, false).text == "Film  2", "one shot used, HUD updated")
	_check(not cam.take_photo(), "a second photo right away is refused (cooldown)")
	await _frames(10)
	_check(photos.size() == 1 and statue in photos[0], "photo_taken lists the locked statue")
	statue.set_physics_process(true)
	await create_timer(4.0).timeout
	_check(statue.state == Statue.State.LOCKED, "still locked after 4 s unwatched in the dark")
	await create_timer(2.3).timeout
	_check(statue.state == Statue.State.HUNTING, "free again after 6 s")

	# Not in the frame, behind a wall, or Dormant: no lock.
	statue.set_physics_process(false)
	statue.state = Statue.State.HUNTING
	_face(statue.global_position, 180.0)
	await create_timer(0.9).timeout
	cam.take_photo()
	_check(statue.state == Statue.State.HUNTING, "a statue behind Mai is not locked")
	statue.global_position = Vector3(-3, 0, -3)
	player.global_position = Vector3(-3, 0, 4)
	_face(statue.global_position)
	await _frames(3)
	_check(cam.lock_statues_in_frame().is_empty(), "a statue behind the pillar is not locked")
	statue.global_position = Vector3(0, 0, -3)
	player.global_position = Vector3(0, 0, 5)
	_face(statue.global_position)
	statue.state = Statue.State.DORMANT
	await _frames(3)
	_check(cam.lock_statues_in_frame().is_empty(), "a Dormant statue is not affected")
	statue.state = Statue.State.HUNTING
	await _frames(3)
	_check(cam.lock_statues_in_frame().size() == 1, "an awake statue in the frame is")

	# Out of film, then a hallway-lamp checkpoint refills it.
	await create_timer(0.9).timeout
	cam.take_photo()
	_check(gs.shots_left == 0, "all 3 shots used")
	await create_timer(0.9).timeout
	var messages: Array[String] = []
	gs.message.connect(func(t: String, _s: float) -> void: messages.append(t))
	_check(not cam.take_photo() and messages.size() == 1 and "film" in messages[0], "no film: no photo, and a hint")
	var cp := RoomCheckpoint.new()
	cp.checkpoint_id = &"hallway"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 2, 2)
	shape.shape = box
	cp.add_child(shape)
	level.add_child(cp)
	cp.global_position = Vector3(6, 1, 6)
	await _frames(3)
	player.global_position = Vector3(6, 0, 6)
	await _frames(5)
	_check(gs.shots_left == 3, "walking under a hallway lamp checkpoint refills the camera")

	# Photo-only things show in the photo, not the normal view.
	var chalk := Label3D.new()
	chalk.text = "Ann"
	chalk.layers = 1 << (PhotoCamera.PHOTO_ONLY_LAYER - 1)
	level.add_child(chalk)
	var photo_cam: Camera3D = cam.get_node("PhotoViewport").get_child(0)
	_check(photo_cam.get_cull_mask_value(PhotoCamera.PHOTO_ONLY_LAYER) and not (player.get_camera().cull_mask & chalk.layers),
		"photo-only writing is in the photo but not the normal view")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
