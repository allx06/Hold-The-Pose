extends SceneTree
## Headless check for Phase 4.3 (plaster room) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_plaster_room.gd

## Points along the mirror-bound statue's route from behind the partition to the foot of the shelf ladder.
const ROUTE := [Vector3(-4.4, 0, -27.6), Vector3(-6.1, 0, -26.9), Vector3(-7.9, 0, -26.1), Vector3(-9.7, 0, -25.5)]
const LADDER_FOOT := Vector3(-9.7, 0, -25.5)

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
	create_timer(170.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _load() -> void:
	if level:
		level.queue_free()
		await process_frame
	paused = false
	level = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	await _frames(5)
	for i in 600:
		if not region.is_baking():
			break
		await physics_frame
	await _frames(5)

func _face(target: Vector3) -> void:
	var d := target - player.get_camera().global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _pinned_points(mirror: Mirror, statue: Statue) -> int:
	var ex: Array[RID] = [statue.get_rid()]
	var n := 0
	for p in ROUTE:
		if mirror.pins(p + Vector3(0, 1.25, 0), ex):
			n += 1
	return n

## Mai climbs the shelf ladder for real (holding forward), looking at the wall so she never sees the statue.
func _climb() -> void:
	player.set_physics_process(true)
	player.global_position = Vector3(-10.75, 0, -19.0)
	player.rotation.y = 0.0
	await _frames(2)
	Input.action_press("move_forward")
	await create_timer(3.0).timeout
	Input.action_release("move_forward")
	await _frames(10)
	player.rotation.y = PI / 2.0 # Facing the west wall and the photo.

func _run() -> void:
	gs = root.get_node("GameState")
	gs.new_game()
	gs.set_flag(&"story_started")
	gs.set_flag(&"plaster_key")
	gs.set_flag(&"plaster_open")
	await _load()
	var mb: Statue = level.get_node("Statues/PlasterMirrorBound")
	var model: Statue = level.get_node("Statues/PlasterModel")
	var mirrors: Array = level.get_node("Mirrors").get_children()

	_check(mb.kind == Statue.Kind.MIRROR_BOUND and model.kind == Statue.Kind.PRACTICE, "a mirror-bound statue and a practice model")
	_check(mirrors.size() == 3, "three mirrors on the floor")
	var none := true
	for m in mirrors:
		none = none and _pinned_points(m, mb) == 0
	_check(none, "at first no mirror watches the statue's route")
	var all_can := true
	for m in mirrors:
		var best := 0
		var base: float = m.rotation.y
		for step in 8:
			m.rotation.y = base + deg_to_rad(45.0 * step)
			await physics_frame
			best = maxi(best, _pinned_points(m, mb))
		m.rotation.y = base
		all_can = all_can and best > 0
	_check(all_can, "each mirror can be turned to watch part of the route")
	_check(not level.get_node("ChalkAnn").visible or not (player.get_camera().cull_mask & (1 << 19)), "the chalk under the frame is hidden from the normal view")

	# Walking in wakes the practice model.
	player.set_physics_process(false)
	player.global_position = Vector3(-3.0, 0, -23.5)
	await _frames(5)
	_check(model.is_awake() and not mb.is_awake(), "walking in wakes the practice model; the mirror-bound one waits")
	model.sleep()
	model.global_position = Vector3(-3.0, 0, -18.6)

	# Without mirrors: Mai climbs, the mirror-bound statue wakes and ends up waiting at the foot of the ladder.
	await _climb()
	_check(player.global_position.y > 2.3, "Mai climbs the shelf ladder to the top shelf (y %.1f)" % player.global_position.y)
	_check(mb.is_awake(), "starting the climb wakes the mirror-bound statue")
	await create_timer(7.0).timeout
	var at_foot := Vector2(mb.global_position.x - LADDER_FOOT.x, mb.global_position.z - LADDER_FOOT.z).length() < 1.5
	_check(at_foot and mb.state == Statue.State.HUNTING, "with no mirror set, it waits for her at the foot of the ladder")

	# The photo is in reach from the top shelf; a photo of the wall under it reveals the chalk.
	var eye := player.get_camera().global_position
	var photo: Node3D = level.get_node("ClassPhoto")
	_check(eye.distance_to(photo.global_position) < 2.0, "the class photo is within reach from the top shelf (%.1f m)" % eye.distance_to(photo.global_position))
	var messages: Array[String] = []
	gs.message.connect(func(t: String, _s: float) -> void: messages.append(t))
	_face(level.get_node("ChalkAnn").global_position)
	await _frames(2)
	player.get_photo_camera().take_photo()
	await _frames(2)
	_check(gs.has_flag(&"plaster_chalk") and messages.any(func(m: String) -> bool: return "Ann" in m), "a photo of the wall under the frame reveals \"Ann\" in chalk")
	photo.interact(player)
	var hud := level.get_node("HUD")
	if hud.is_inspecting:
		hud.close_inspect()
	paused = false
	await _frames(3)
	_check(gs.has_clue(&"class_photo") and not level.get_node("StairGate").locked, "taking the class photo opens the stair gate")

	# With the south mirror turned to face the room first, the statue is pinned on its way and stays put.
	gs.clues_found.erase(&"class_photo")
	gs.flags.erase(&"plaster_climbed")
	gs.flags.erase(&"plaster_entered")
	gs.flags.erase(&"stair_gate_open")
	await _load()
	mb = level.get_node("Statues/PlasterMirrorBound")
	var south: Mirror = level.get_node("Mirrors/MirrorSouth")
	for i in 4:
		south.interact(player)
		await create_timer(0.4).timeout
	_check(_pinned_points(south, mb) >= 3, "four turns point the south mirror along the route")
	await _climb()
	await create_timer(7.0).timeout
	var far := Vector2(mb.global_position.x - LADDER_FOOT.x, mb.global_position.z - LADDER_FOOT.z).length() > 2.5
	_check(mb.state == Statue.State.LOCKED and far, "the mirror pins it on its way: it never reaches the ladder")
	var held := mb.global_position
	await create_timer(3.0).timeout
	_check(mb.global_position.distance_to(held) < 0.01, "it stays pinned while the mirror watches")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
