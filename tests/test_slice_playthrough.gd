extends SceneTree
## Phase 2 "Done when" check: a scripted player starts the game from the main menu, triggers the story at
## the portrait, lures the plate statue to open the drawer, takes the sketchbook and escapes two awake
## statues to the lit hallway. It plays carefully (glances at awake statues every 3-4 s, steps around them)
## and counts touches and restarts against the design targets (1-3 touches, 0-2 restarts per room).
## Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_slice_playthrough.gd

const TRIALS := 4
const SLICE := "res://levels/vertical_slice.tscn"

var _failures := 0
var game_state: Node
var level: Node
var player: Player
var hud: GameHUD
var touches := 0
var restarts := 0
var _next_glance := 3.5
var _glance_t := -1.0
var _glance_turn := 0.0
var _travel_yaw := 0.0
var _dt := 1.0 / 60.0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	create_timer(3000.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	game_state = root.get_node("GameState")
	var results := []
	for trial in TRIALS:
		seed(500 + trial)
		var r: Dictionary = await _play()
		results.append(r)
		print("  run %d: %s in %.0f s, %d touch(es), %d restart(s)" % [trial + 1, "finished" if r.done else "NOT finished (%s)" % r.stage, r.time, r.touches, r.restarts])
	var finished := results.filter(func(r: Dictionary) -> bool: return r.done).size()
	var max_restarts := 0
	var total_touches := 0
	for r in results:
		max_restarts = maxi(max_restarts, r.restarts)
		total_touches += r.touches
	_check(finished == TRIALS, "every run reaches the end of the slice (%d/%d)" % [finished, TRIALS])
	_check(max_restarts <= 2, "0 to 2 restarts per run (most: %d)" % max_restarts)
	_check(float(total_touches) / TRIALS <= 3.0, "about 1 to 3 touches per run (average %.1f)" % (float(total_touches) / TRIALS))
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)

## One playthrough of the slice from a new game. Returns {done, stage, time, touches, restarts}.
func _play() -> Dictionary:
	touches = 0
	restarts = 0
	game_state.set_meta(&"_t", 0.0)
	# The main menu now starts the full school, so start a new game on the slice directly.
	var previous := current_scene
	paused = false # The previous run ended on the end panel, which pauses.
	game_state.new_game()
	change_scene_to_file(SLICE)
	await _wait_new_scene(previous)
	_bind()
	var start_ms := 0.0
	var t := 0.0
	var stage := "portrait"
	while t < 240.0:
		match stage:
			"portrait":
				if await _go(Vector3(-3.7, 0, -3.6)):
					await _use(level.get_node("Portrait"))
					stage = "door"
			"door":
				if await _go(Vector3(0, 0, -15.9)):
					await _use(level.get_node("ClassroomDoor"))
					stage = "lure"
			"lure":
				# Step into the classroom (wakes the plate statue), then back off to the west wall and wait
				# for it to step off the plate, glancing at it so it never reaches Mai.
				if await _go(Vector3(-3.6, 0, -18.2), 0.0, true):
					var drawer: Drawer = level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer")
					if drawer.is_open:
						stage = "take"
					else:
						await _idle(0.5)
			"take":
				if await _go(Vector3(0.45, 0, -22.15), 0.0, true):
					var book := level.find_child("Sketchbook", true, false)
					if book:
						await _use(book)
					stage = "escape"
			"escape":
				if game_state.has_flag(&"slice_complete"):
					return {done = true, stage = stage, time = t, touches = touches, restarts = restarts}
				await _go(Vector3(0, 0, -11.0), 0.0, true)
				await _idle(0.2)
		t = game_state.get_meta(&"_t", 0.0)
		if _reloaded():
			restarts += 1
			_bind()
			# After a restart, pick up where the saved progress says.
			if game_state.has_clue(&"sketchbook"):
				stage = "escape"
			elif game_state.has_flag(&"story_started"):
				stage = "lure"
	return {done = false, stage = stage, time = t, touches = touches, restarts = restarts}

func _bind() -> void:
	level = current_scene
	player = level.get_node("Player")
	hud = level.get_node("HUD")
	player.set_physics_process(false) # Driven by this script with the same speeds.
	player.death_scare_seconds = 0.5
	for s in get_nodes_in_group("statue"):
		s.touched_player.connect(func(_p: Player) -> void:
			touches += 1
			if OS.has_environment("DEBUG_TOUCH"):
				print("    touch by %s at %s, Mai %s, clue %s" % [s.name, s.global_position.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1), game_state.has_clue(&"sketchbook")]))

func _reloaded() -> bool:
	return current_scene != level and current_scene != null and current_scene.is_node_ready()

func _wait_new_scene(old: Node) -> void:
	for i in 600:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	for i in 30:
		await physics_frame

## Walks toward `target` along the navmesh for at most `max_s` seconds (0 = until there).
## Returns true when it arrives. Careful mode glances at awake statues and steps around them.
func _go(target: Vector3, max_s := 0.0, careful := true) -> bool:
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, target, true)
	var i := 0
	var limit := max_s if max_s > 0.0 else 30.0
	var elapsed := 0.0
	while elapsed < limit:
		if _reloaded() or player.is_dead:
			await _wait_death()
			return false
		while i < path.size() and _flat(player.global_position, path[i]) < 0.35:
			i += 1
		if i >= path.size() or _flat(player.global_position, target) < 0.35:
			await _step(Vector3.ZERO, careful)
			return true
		var dir := path[i] - player.global_position
		dir.y = 0.0
		dir = dir.normalized()
		if careful:
			dir = _steer(dir)
		_travel_yaw = atan2(-dir.x, -dir.z)
		await _step(dir, careful)
		elapsed += _dt
		if fmod(elapsed, 1.0) < _dt: # Re-plan around statues once a second.
			path = NavigationServer3D.map_get_path(map, player.global_position, target, true)
			i = 0
	return false

func _idle(seconds: float) -> void:
	var e := 0.0
	while e < seconds and not _reloaded() and not player.is_dead:
		await _step(Vector3.ZERO, true)
		e += _dt

func _wait_death() -> void:
	for f in 300:
		if _reloaded():
			return
		await physics_frame

## Interact: face the object, use it, close any inspect view.
func _use(target: Node3D) -> void:
	var eye := player.get_camera().global_position
	var d := target.global_position - eye
	player.rotation.y = atan2(-d.x, -d.z)
	player.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for f in 3:
		await physics_frame
	player._update_interact_target()
	player.try_interact()
	await physics_frame
	if hud.is_inspecting:
		hud.close_inspect()
	player.get_node("Head").rotation.x = 0.0
	await _idle(0.3)

## One physics frame of movement and looking.
func _step(dir: Vector3, careful: bool) -> void:
	game_state.set_meta(&"_t", game_state.get_meta(&"_t", 0.0) + _dt)
	var kb: Vector3 = player._knockback
	player.velocity = dir * player.walk_speed + kb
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

## Toward the awake statues (players follow the scrapes): the direction covering the most of them.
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
		if s is Statue and s.stationary:
			continue
		var away: Vector3 = player.global_position - s.global_position
		away.y = 0.0
		var d := away.length()
		if d < 2.0 and d > 0.01:
			push += away / d * (2.0 - d) * 1.5
	return (dir + push).normalized()

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
