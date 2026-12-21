extends SceneTree
## Phase 4.7 balancing pass: a scripted player plays the whole graybox school from a new game to the
## finale setup at the easel. It plays the way the rooms are meant to be played (glances at awake
## statues every 3-4 s, flashes one that gets close, uses each room's intended solution) and counts touches,
## restarts and time per room against the design doc targets (0-2 restarts per room on Normal).
## Times are the bot's walking time, which is much faster than a person's, so they only show the floor.
## Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_school_playthrough.gd

const TRIALS := 3
const SCHOOL := "res://levels/school.tscn"
const UP := 4.5
const LOW := -4.5
const ROOMS := ["studio", "classroom", "plaster_room", "sculpture_hall", "basement", "finale"]

var _failures := 0
var gs: Node
var level: Node
var player: Player
var hud: GameHUD
var room := "studio"
var stats := {}
var _next_glance := 3.5
var _glance_t := -1.0
var _glance_turn := 0.0
var _travel_yaw := 0.0
var _vy := 0.0
var _dt := 1.0 / 60.0
var _verbose := OS.has_environment("DEBUG_RUN")

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	create_timer(3000.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	gs = root.get_node("GameState")
	# The targets are for Normal. Play on Normal, and put the saved choice back afterwards.
	var difficulty_before: int = gs.difficulty
	gs.set_difficulty(1)
	var all := []
	for trial in TRIALS:
		seed(900 + trial)
		var r: Dictionary = await _play()
		all.append(r)
		var line := "  run %d: %s in %.0f s." % [trial + 1, "finished" if r.done else "NOT finished (stuck in %s)" % r.room, r.time]
		for k in ROOMS:
			var s: Dictionary = r.stats.get(k, {})
			if not s.is_empty():
				line += "  %s %.0fs %dt %dr;" % [k, s.time, s.touches, s.restarts]
		print(line)
	var finished := all.filter(func(r: Dictionary) -> bool: return r.done).size()
	_check(finished == TRIALS, "every run reaches the finale setup at the easel (%d/%d)" % [finished, TRIALS])
	var worst_restarts := 0
	var worst_room := ""
	var touches := 0
	var rooms_played := 0
	for r in all:
		for k in r.stats:
			if r.stats[k].restarts > worst_restarts:
				worst_restarts = r.stats[k].restarts
				worst_room = k
			touches += r.stats[k].touches
			rooms_played += 1
	_check(worst_restarts <= 2, "0 to 2 restarts in every room (most: %d%s)" % [worst_restarts, " in " + worst_room if worst_room else ""])
	_check(float(touches) / maxi(rooms_played, 1) <= 3.0, "at most about 3 touches per room (average %.1f)" % (float(touches) / maxi(rooms_played, 1)))
	gs.set_difficulty(difficulty_before)
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)


# --- One run ---------------------------------------------------------------------------------------------

func _play() -> Dictionary:
	stats = {}
	var previous := current_scene
	paused = false
	gs.new_game()
	gs.set_meta(&"_t", 0.0)
	change_scene_to_file(SCHOOL)
	await _wait_new_scene(previous)
	_bind()
	var guard := 0
	while gs.get_meta(&"_t", 0.0) < 1500.0 and guard < 400:
		guard += 1
		room = _current_room()
		if room == "done":
			return {done = true, room = room, time = gs.get_meta(&"_t"), stats = stats}
		_stat(room)
		var t0: float = gs.get_meta(&"_t", 0.0)
		match room:
			"studio": await _studio()
			"classroom": await _classroom()
			"plaster_room": await _plaster()
			"sculpture_hall": await _sculpture()
			"basement": await _basement()
			"finale": await _finale()
		stats[room].time += gs.get_meta(&"_t", 0.0) - t0
		if _reloaded():
			stats[room].restarts += 1
			if _verbose:
				print("    restart in ", room)
			await _wait_new_scene(level)
			_bind()
	return {done = false, room = room, time = gs.get_meta(&"_t"), stats = stats}

func _current_room() -> String:
	if gs.has_flag(&"finale_ready"):
		return "done"
	if not gs.has_flag(&"studio_tutorial_done"):
		return "studio"
	if not gs.has_clue(&"sketchbook") or not gs.has_flag(&"plaster_key") or player.global_position.x < -1.9 and player.global_position.z > -16.0 and absf(player.global_position.y) < 1.0:
		return "classroom"
	if not gs.has_clue(&"class_photo") or player.global_position.x < -1.9 and player.global_position.y > -1.0:
		return "plaster_room"
	if not gs.has_clue(&"teachers_letter") or player.global_position.y > 3.0 and player.global_position.z < -33.0:
		return "sculpture_hall"
	if not gs.has_clue(&"sign_in_sheet") or player.global_position.y < -3.0 and player.global_position.z < -33.0:
		return "basement"
	return "finale"

func _stat(k: String) -> void:
	if not stats.has(k):
		stats[k] = {time = 0.0, touches = 0, restarts = 0}


# --- Rooms -----------------------------------------------------------------------------------------------

func _studio() -> void:
	if not gs.has_flag(&"story_started") or level.doorway_stage <= 1:
		if not await _go(Vector3(8.1, 0, -12.0)):
			return
		if not gs.has_flag(&"story_started"):
			await _use(level.get_node("Portrait"))
		await _idle(0.5)
	# Out past the statue at the door, to the lit hallway.
	await _go(Vector3(-0.3, 0, -12.0))
	await _idle(0.3)

func _classroom() -> void:
	if not gs.has_clue(&"sketchbook"):
		if not level.drawer.is_open:
			if not await _go(Vector3(-0.5, 0, -11.0)):
				return
			var door: Node = level.get_node("ClassroomDoor")
			if not gs.has_flag(door.open_flag):
				await _use(door)
			# Step in (wakes the plate statue), back off to the south-east corner and wait for it to come off.
			if not await _go(Vector3(-3.0, 0, -14.6)):
				return
			var waited := 0.0
			while not level.drawer.is_open and waited < 40.0 and not _dead():
				await _idle(0.5)
				waited += 0.5
			if not level.drawer.is_open:
				return
		if not await _go(Vector3(-9.2, 0, -11.2)):
			return
		await _use(level.drawer.get_node("Sketchbook"))
	if not gs.has_flag(&"plaster_key") and level.drawer.has_node("PlasterKey"):
		await _use(level.drawer.get_node("PlasterKey"))
	await _go(Vector3(-0.3, 0, -11.0))
	await _idle(0.3)

func _plaster() -> void:
	if not gs.has_clue(&"class_photo"):
		if not await _go(Vector3(-0.5, 0, -23.5)):
			return
		var door: Node = level.get_node("PlasterDoor")
		if not gs.has_flag(door.open_flag):
			await _use(door)
		# Turn the south mirror to cover the mirror-bound statue's route before climbing.
		var mirror: Node3D = level.get_node("Mirrors/MirrorSouth")
		if not gs.has_flag(&"plaster_climbed"):
			if not await _go(Vector3(-8.0, 0, -22.2)):
				return
			for i in 4:
				await _use(mirror)
		if not await _go(Vector3(-10.75, 0, -19.0)):
			return
		# The shelf top is off the navmesh (too low for statues), so climb in a straight line.
		if not await _straight([Vector3(-10.75, 0, -19.6), Vector3(-10.75, 2.4, -24.4), Vector3(-10.75, 2.4, -25.8)]):
			return
		await _use(level.get_node("ClassPhoto"))
		if not await _straight([Vector3(-10.75, 2.4, -24.0), Vector3(-10.75, 0, -19.4)]):
			return
	await _go(Vector3(-0.3, 0, -23.5))
	await _idle(0.3)

func _sculpture() -> void:
	var north_bay := player.global_position.x > 7.3 and player.global_position.z < -39.5 and player.global_position.y > 3.0
	if not gs.has_clue(&"teachers_letter") and north_bay:
		await _to_letter()
		return
	if not gs.has_clue(&"teachers_letter"):
		if not await _go(Vector3(6.05, UP, -32.4)):
			return
		if not await _go(Vector3(5.9, UP, -35.0)):
			return
		# Lure both to the north doorway, then back to the south one.
		if not await _go(Vector3(5.9, UP, -44.0)):
			return
		await _idle(5.0)
		if not await _go(Vector3(5.5, UP, -36.5)):
			return
		await _idle(6.0)
		# Both crowd the south doorway: drop the gate with the winch, then go north through the corridor.
		var arch: Door = level.get_node("ArchDoor")
		for tries in 6:
			if not arch.is_open or _dead():
				break
			await _use(level.get_node("GateWinch"))
			await _idle(1.0)
		if arch.is_open:
			return
		# (The corridor doorways are carved out of the navmesh for the tall figures, so walk through them.)
		if not await _straight([Vector3(5.9, UP, -43.0), Vector3(8.2, UP, -43.0)]):
			return
		await _to_letter()
		return
	elif player.global_position.x > 7.3 and player.global_position.z < -39.5:
		if not await _go(Vector3(8.2, UP, -43.0)):
			return
		if not await _straight([Vector3(5.9, UP, -43.0), Vector3(5.9, UP, -35.0)]):
			return
	await _go(Vector3(6.05, UP, -32.4))
	await _idle(0.3)

## From the north bay: up the balcony stairs, take the letter, come down and go back out through the corridor.
func _to_letter() -> void:
	if not await _go(Vector3(14.9, UP, -40.3)):
		return
	if not await _straight([Vector3(14.9, UP, -41.2), Vector3(14.9, UP + 2.6, -45.1), Vector3(9.5, UP + 2.6, -45.2)]):
		return
	await _use(level.get_node("TeachersLetter"))
	if not await _straight([Vector3(14.9, UP + 2.6, -45.1), Vector3(14.9, UP, -40.5)]):
		return
	if not await _go(Vector3(8.2, UP, -43.0)):
		return
	if not await _straight([Vector3(5.9, UP, -43.0), Vector3(5.9, UP, -35.0)]):
		return
	await _go(Vector3(6.05, UP, -32.4))


func _basement() -> void:
	if not gs.has_clue(&"sign_in_sheet"):
		if not await _go(Vector3(3.15, LOW, -32.4)):
			return
		var fuses := {&"fuse_b": [Vector3(-6.6, LOW, -34.5), "FuseB"], &"fuse_a": [Vector3(-9.2, LOW, -41.2), "FuseA"],
				&"fuse_c": [Vector3(2.6, LOW, -44.0), "FuseC"]}
		for flag in fuses:
			if gs.has_flag(flag) or gs.has_flag(StringName(String(flag) + "_in")) or gs.has_flag(&"basement_power"):
				continue
			var fuse := level.get_node_or_null("Fuses/" + fuses[flag][1]) as FusePickup
			if fuse == null:
				continue
			if not await _go(fuses[flag][0]):
				return
			for tries in 3:
				if fuse.is_revealed:
					break
				await _photo_at(fuse.global_position)
				await _idle(0.9)
			if not fuse.is_revealed:
				return
			if not await _go(fuse.global_position + (fuses[flag][0] - fuse.global_position).normalized() * 0.9):
				return
			await _use(fuse)
		if not gs.has_flag(&"basement_power"):
			if not await _go(Vector3(3.6, LOW, -37.0)):
				return
			await _use(level.get_node("FuseBox"))
		if not await _go(Vector3(-5.0, LOW, -44.5)):
			return
		await _use(level.get_node("SignInSheet"))
	await _go(Vector3(3.15, LOW, -32.4))
	await _idle(0.3)

func _finale() -> void:
	if not await _go(Vector3(8.1, 0, -12.0)):
		return
	await _use(level.get_node("Portrait"))
	level._on_portrait_inspected()
	await _idle(0.3)


# --- Moving, looking and shooting ------------------------------------------------------------------------

func _bind() -> void:
	level = current_scene
	player = level.get_node("Player")
	hud = level.get_node("HUD")
	player.set_physics_process(false)
	player.death_scare_seconds = 0.5
	_vy = 0.0
	for s in get_nodes_in_group("statue"):
		s.touched_player.connect(func(_p: Player) -> void:
			_stat(room)
			stats[room].touches += 1
			if _verbose:
				print("    touch in %s by %s, Mai %s" % [room, s.name, player.global_position.snapped(Vector3.ONE * 0.1)]))

func _dead() -> bool:
	return _reloaded() or player.is_dead

func _reloaded() -> bool:
	return current_scene != level and current_scene != null

func _wait_new_scene(old) -> void:
	for i in 900:
		await process_frame
		if current_scene != null and (not is_instance_valid(old) or current_scene != old) and current_scene.is_node_ready():
			break
	for i in 30:
		await physics_frame

func _go(target: Vector3, max_s := 0.0, careful := true) -> bool:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, target, true)
	var i := 0
	var limit := max_s if max_s > 0.0 else 40.0
	var elapsed := 0.0
	var replan := 1.0
	while elapsed < limit:
		if _dead():
			await _wait_death()
			return false
		while i < path.size() and _flat(player.global_position, path[i]) < 0.35:
			i += 1
		if _flat(player.global_position, target) < 0.35 and absf(player.global_position.y - target.y) < 1.0:
			await _step(Vector3.ZERO, careful)
			return true
		var aim: Vector3 = path[i] if i < path.size() else target
		var dir := aim - player.global_position
		dir.y = 0.0
		dir = dir.normalized()
		if careful:
			dir = _steer(dir)
		_travel_yaw = atan2(-dir.x, -dir.z)
		await _step(dir, careful)
		elapsed += _dt
		replan -= _dt
		if replan <= 0.0:
			replan = 1.0
			path = NavigationServer3D.map_get_path(map, player.global_position, target, true)
			i = 0
	if _verbose:
		print("    could not reach %s from %s in %s" % [target, player.global_position.snapped(Vector3.ONE * 0.1), room])
	return false

## Walks straight at each point in turn (for climbs off the navmesh).
func _straight(points: Array) -> bool:
	for p in points:
		var e := 0.0
		while _flat(player.global_position, p) > 0.3:
			if _dead():
				await _wait_death()
				return false
			if e > 15.0:
				return false
			var dir: Vector3 = p - player.global_position
			dir.y = 0.0
			dir = dir.normalized()
			_travel_yaw = atan2(-dir.x, -dir.z)
			await _step(dir, true)
			e += _dt
	return true


func _idle(seconds: float) -> void:
	var e := 0.0
	while e < seconds and not _dead():
		await _step(Vector3.ZERO, true)
		e += _dt

func _wait_death() -> void:
	for f in 400:
		if _reloaded():
			return
		await physics_frame

func _face(target: Vector3) -> void:
	var d := target - player.get_camera().global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())

func _use(target: Node3D) -> void:
	if _dead() or not is_instance_valid(target):
		return
	_face(target.global_position)
	for f in 3:
		await physics_frame
	player._update_interact_target()
	player.try_interact()
	await physics_frame
	if hud.is_inspecting:
		hud.close_inspect()
	paused = false
	player.get_node("Head").rotation.x = 0.0
	await _idle(0.3)

func _photo_at(target: Vector3) -> void:
	if gs.shots_left <= 0:
		return
	_face(target)
	for f in 3:
		await physics_frame
	player.get_photo_camera().take_photo()
	player.get_node("Head").rotation.x = 0.0

func _flash_at_nearest() -> void:
	var near := _closest_threat(12.0)
	if near:
		await _photo_at(near.global_position + Vector3(0, 1.4, 0))

func _closest_threat(within: float) -> Statue:
	var best: Statue = null
	var best_d := within
	for s in get_nodes_in_group("statue"):
		if s is Statue and s.is_awake() and not s.stationary and s.state == Statue.State.HUNTING:
			var d: float = player.global_position.distance_to(s.global_position)
			if d < best_d:
				best_d = d
				best = s
	return best

func _step(dir: Vector3, careful: bool) -> void:
	gs.set_meta(&"_t", gs.get_meta(&"_t", 0.0) + _dt)
	# A hunting statue this close and not held: flash it (the camera is the panic button).
	if careful:
		var near := _closest_threat(2.6)
		if near and gs.shots_left > 0 and player.get_photo_camera()._cooldown_left <= 0.0 and near.get_lock_left() <= 0.0:
			_face(near.global_position + Vector3(0, 1.2, 0))
			await physics_frame
			player.get_photo_camera().take_photo()
			player.get_node("Head").rotation.x = 0.0
	var kb: Vector3 = player._knockback
	if player.is_on_floor():
		_vy = -0.5
	else:
		_vy -= 9.8 * _dt
	player.velocity = dir * player.walk_speed + kb + Vector3(0, _vy, 0)
	player.move_and_slide()
	player.velocity -= kb
	player._knockback = kb.move_toward(Vector3.ZERO, 20.0 * _dt)
	var yaw := _travel_yaw
	if careful:
		_next_glance -= _dt
		if _next_glance <= 0.0 and _glance_t < 0.0:
			_glance_t = 0.0
			_glance_turn = _glance_dir()
			_next_glance = randf_range(3.0, 4.0)
		if _glance_t >= 0.0:
			_glance_t += _dt
			var k := 0.0
			if _glance_t < 0.35:
				k = _glance_t / 0.35
			elif _glance_t < 0.8:
				k = 1.0
			elif _glance_t < 1.15:
				k = 1.0 - (_glance_t - 0.8) / 0.35
			else:
				_glance_t = -1.0
			yaw += _glance_turn * k
	player.rotation.y = yaw
	await physics_frame

func _glance_dir() -> float:
	var yaws: Array[float] = []
	var locks: Array[float] = []
	for s in get_nodes_in_group("statue"):
		if s is Statue and s.is_awake() and not s.stationary and player.global_position.distance_to(s.global_position) < 15.0:
			var to: Vector3 = s.global_position - player.global_position
			yaws.append(atan2(-to.x, -to.z))
			locks.append(s.get_lock_left())
	if yaws.is_empty():
		return 0.0
	var candidates: Array[float] = yaws.duplicate()
	for a in yaws.size():
		for b in range(a + 1, yaws.size()):
			candidates.append(yaws[a] + wrapf(yaws[b] - yaws[a], -PI, PI) / 2.0)
	var best := candidates[0]
	var best_score := -INF
	for c in candidates:
		var score := 0.0
		for a in yaws.size():
			if absf(wrapf(yaws[a] - c, -PI, PI)) < deg_to_rad(28.0):
				score += 10.0 - locks[a]
		if score > best_score:
			best_score = score
			best = c
	return wrapf(best - _travel_yaw, -PI, PI)

func _steer(dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for s in get_nodes_in_group("statue"):
		if s is Statue and (s.stationary or not s.visible):
			continue
		var away: Vector3 = player.global_position - s.global_position
		away.y = 0.0
		var d := away.length()
		if d < 2.0 and d > 0.01 and absf(player.global_position.y - s.global_position.y) < 2.0:
			push += away / d * (2.0 - d) * 1.5
	return (dir + push).normalized()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
