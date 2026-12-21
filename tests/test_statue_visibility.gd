extends SceneTree
## Headless check for Phase 1.3 (what counts as "seen"). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_visibility.gd

var _failures := 0
var player: Player
var statue: Statue
var statue2: Statue
var light: Flashlight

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

func _place(pos: Vector3, target: Vector3, extra_yaw_deg := 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var d := target - pos
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

## Updates both statues' visibility once the physics state has caught up.
func _refresh() -> void:
	await _frames(3)
	statue.update_visibility()
	statue2.update_visibility()

func _expect(s: Statue, seen: bool, what: String) -> void:
	_check(s.is_seen == seen, "%s (seen=%s visible=%s lit=%s)" % [what, s.is_seen, s.is_visible_to_player, s.is_lit])

func _run() -> void:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	player = level.get_node("Player")
	statue = level.get_node("Statue")
	statue2 = level.get_node("Statue2")
	for s in [statue, statue2]:
		s.set_physics_process(false) # Only visibility is tested here; nothing moves.
	light = player.get_flashlight()
	var zone: LightZone = level.get_node("Lamp/LightZone")
	await _frames(10)
	statue2.global_position = Vector3(8, 0, 8)

	_check(statue.get_node("SightPoints").get_child_count() == 3, "three sight points (head, chest, feet)")

	statue.global_position = Vector3(0, 0, -4)
	_place(Vector3(0, 0, 5), statue.global_position)
	await _refresh()
	_expect(statue, true, "in view and in the flashlight beam -> seen")

	light.set_on(false)
	await _refresh()
	_check(statue.is_visible_to_player and not statue.is_seen, "flashlight off -> visible but dark, not seen")
	light.set_on(true)

	_place(Vector3(0, 0, 5), statue.global_position, 180.0)
	await _refresh()
	_expect(statue, false, "looking away -> not seen")

	# Behind the pillar (x=-3, z=0).
	statue.global_position = Vector3(-3, 0, -3)
	_place(Vector3(-3, 0, 4), statue.global_position)
	await _refresh()
	_expect(statue, false, "behind the pillar -> not seen")

	# Low wall (1.1 m) hides the feet but not head and chest.
	statue.global_position = Vector3(4, 0, -3)
	_place(Vector3(4, 0, 3), statue.global_position)
	await _refresh()
	_expect(statue, true, "feet behind the low wall, chest and head visible -> seen")

	# Under the lamp, flashlight off.
	light.set_on(false)
	statue.global_position = Vector3(-6, 0, -6)
	_place(Vector3(-6, 0, 2), statue.global_position)
	await _refresh()
	_expect(statue, true, "under the lamp, flashlight off -> seen")
	zone.enabled = false
	await _refresh()
	_expect(statue, false, "lamp switched off -> not seen")
	zone.enabled = true

	# Central 80% of the screen: turn until the statue sits at the screen edge (still lit by the lamp).
	var camera := player.get_camera()
	var width := camera.get_viewport().get_visible_rect().size.x
	var chest := statue.get_node("SightPoints/Chest") as Node3D
	var found := false
	for step in 240:
		_place(Vector3(-6, 0, 2), statue.global_position, (step / 2) * 0.5 * (1 if step % 2 == 0 else -1))
		await _frames(1)
		if camera.is_position_in_frustum(chest.global_position):
			var fx := camera.unproject_position(chest.global_position).x / width
			if fx < 0.07 or fx > 0.93:
				found = true
				break
	await _refresh()
	_check(found, "found a view with the statue at the screen edge")
	_check(statue.is_lit and not statue.is_seen, "at the screen edge (outside the central 80%) -> not seen")
	light.set_on(true)

	# The two-statue bug: overlapping statues must both count as seen.
	statue.global_position = Vector3(0, 0, -4)
	statue2.global_position = Vector3(0, 0, -4)
	_place(Vector3(0, 0, 5), statue.global_position)
	await _refresh()
	_check(statue.is_seen and statue2.is_seen, "two overlapping statues are both seen")

	# A statue in front never hides the one behind it.
	statue2.global_position = Vector3(0, 0, -1)
	await _refresh()
	_check(statue.is_seen and statue2.is_seen, "a statue in front does not hide the one behind it")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
