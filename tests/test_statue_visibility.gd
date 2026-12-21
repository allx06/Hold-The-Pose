extends SceneTree
## Headless check for Phase 1.3. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_visibility.gd

var _failures := 0
var player: Player
var statue: Statue
var light: Flashlight

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	_run.call_deferred()

## Puts the player at `pos` looking horizontally at `target`, then turns `extra_yaw_deg` more.
func _place(pos: Vector3, target: Vector3, extra_yaw_deg := 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var d := target - pos
	player.rotation.y = atan2(-d.x, -d.z) + deg_to_rad(extra_yaw_deg)
	player.get_node("Head").rotation.x = 0.0

func _state() -> String:
	return "seen=%s lit=%s frozen=%s" % [statue.is_seen, statue.is_lit, statue.is_frozen]

func _expect(seen: bool, lit: bool, frozen: bool, what: String) -> void:
	await _frames(6)
	_check(statue.is_seen == seen and statue.is_lit == lit and statue.is_frozen == frozen, "%s (%s)" % [what, _state()])

func _run() -> void:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	player = level.get_node("Player")
	statue = level.get_node("Statue")
	light = player.get_flashlight()
	var zone: LightZone = level.get_node("Lamp/LightZone")
	statue.active = false # 1.3 only checks visibility; keep the statue in place.
	await _frames(20)

	# Open floor: statue 9 m ahead.
	statue.global_position = Vector3(0, 0, -4)
	light.set_on(true)
	_place(Vector3(0, 0, 5), statue.global_position)
	await _expect(true, true, true, "watched in the flashlight beam -> frozen")
	var frozen_events: Array[bool] = []
	statue.frozen_changed.connect(func(f: bool) -> void: frozen_events.append(f))

	light.set_on(false)
	await _expect(true, false, false, "flashlight off -> seen but dark, free to move")
	light.set_on(true)
	await _expect(true, true, true, "flashlight back on -> frozen again")
	_check(frozen_events == [false, true], "frozen_changed fires on each change %s" % [frozen_events])

	_place(Vector3(0, 0, 5), statue.global_position, 180.0)
	await _expect(false, false, false, "looking away -> free to move")

	_place(Vector3(0, 0, 5), statue.global_position, 31.0)
	await _expect(true, false, false, "at the edge of view, outside the beam -> seen but not lit")

	_place(Vector3(0, 0, 9), Vector3(0, 0, -9))
	statue.global_position = Vector3(0, 0, -9)
	await _expect(true, false, false, "18 m away, past the beam's 14 m range -> not lit")

	# Fully hidden behind the pillar (x=-3, z=0, 3 m tall).
	statue.global_position = Vector3(-3, 0, -3)
	_place(Vector3(-3, 0, 4), statue.global_position)
	await _expect(false, false, false, "behind the pillar -> not seen, free to move")

	# Low wall (1.1 m) hides the legs but not the upper body.
	statue.global_position = Vector3(4, 0, -3)
	_place(Vector3(4, 0, 3), statue.global_position)
	await _expect(true, true, true, "legs behind the low wall, upper body watched and lit -> frozen")

	# Lamp light zone at (-6, -6).
	light.set_on(false)
	statue.global_position = Vector3(-6, 0, -6)
	_place(Vector3(-6, 0, 2), statue.global_position)
	await _expect(true, true, true, "standing under the lamp, flashlight off, watched -> frozen")

	_place(Vector3(-6, 0, 2), statue.global_position, 180.0)
	await _expect(false, true, false, "under the lamp but player looks away -> free to move")

	_place(Vector3(-6, 0, 2), statue.global_position)
	zone.enabled = false
	await _expect(true, false, false, "lamp switched off -> dark, free to move")
	_check(not level.get_node("Lamp/Light").visible, "switching the zone off also turns its light off")
	zone.enabled = true

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
