extends SceneTree
## Phase 1 "Done when" check: in a room with two awake statues, a player who glances back every 3 to 4 s
## is almost never touched, and a player who never looks back is touched about once.
## A scripted player walks laps of levels/test_statue.tscn, stopping 3 s at three search spots. The
## glancing player turns toward the nearest awake statue (as a player follows its scrapes) for 0.45 s
## and steps around statues; the blind player walks the route without looking or steering.
## Run (fixed fps so game time runs faster than real time):
## Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_phase1_done_when.gd

const ROUTE: Array[Vector3] = [Vector3(0, 0, 8), Vector3(7, 0, 3), Vector3(7, 0, -8), Vector3(-7, 0, -8), Vector3(-7, 0, 7)]
const SEARCH_AT := [2, 3, 4] ## Route points where the player stops 3 s to "search", facing the wall.
const RUN_SECONDS := 60.0
const TRIALS := 6

var _failures := 0
var _dbg_target := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	create_timer(1200.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	var glancer: Array[int] = []
	var blind: Array[int] = []
	for trial in TRIALS:
		seed(1000 + trial)
		glancer.append(await _trial(true))
		seed(2000 + trial)
		blind.append(await _trial(false))
		print("  trial %d: glancing player touched %d time(s), blind player %d time(s)" % [trial + 1, glancer[-1], blind[-1]])
	var g := _avg(glancer)
	var b := _avg(blind)
	print("  per minute: glancing %.2f touches, blind %.2f touches" % [g, b])
	_check(g <= 0.5, "glancing back every 3-4 s: almost never touched (%.2f per minute)" % g)
	_check(b >= 0.75, "never looking back: touched about once or more (%.2f per minute)" % b)
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)

func _avg(values: Array[int]) -> float:
	var total := 0
	for v in values:
		total += v
	return float(total) / values.size()

## Runs one minute and returns how many times Mai was touched.
func _trial(glances: bool) -> int:
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	var player: Player = level.get_node("Player")
	player.reload_on_death = false
	player.set_physics_process(false) # Driven by this script.
	player.global_position = ROUTE[0]
	var game_state: Node = root.get_node("GameState")
	game_state.clear_touches()
	var touches := [0]
	for statue in get_nodes_in_group("statue"):
		statue.touched_player.connect(func(_p: Player) -> void:
			touches[0] += 1
			if OS.has_environment("DEBUG_TOUCH"):
				var d: Vector3 = statue.global_position - player.global_position
				var fwd := -player.global_transform.basis.z
				print("    touch (%s) t=%.1f %s at %s, player %s, angle to statue %.0f deg, target %d" % ["glancer" if glances else "blind", Time.get_ticks_msec() / 1000.0, statue.name, statue.global_position.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1), rad_to_deg(fwd.angle_to(d)), _dbg_target])
			game_state.clear_touches()) # Count every touch; never restart.
	for i in 30:
		await physics_frame # navmesh bake

	var head: Node3D = player.get_node("Head")
	head.rotation.x = deg_to_rad(-4.0)
	var target := 1
	var search_left := 0.0
	var next_glance := randf_range(3.0, 4.0)
	var glance_t := -1.0
	var glance_turn := PI
	var travel_yaw := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	var t := 0.0
	while t < RUN_SECONDS:
		await physics_frame
		t += dt
		_dbg_target = target
		# Move along the route, or stand and search.
		if search_left > 0.0:
			search_left -= dt
			player.velocity = Vector3.ZERO
			if search_left <= 0.0:
				target = (target + 1) % ROUTE.size()
		else:
			var to := ROUTE[target] - player.global_position
			to.y = 0.0
			if to.length() < 0.2:
				if target in SEARCH_AT:
					search_left = 3.0
					var wall := ROUTE[target] * Vector3(1.3, 0, 1.3) - ROUTE[target]
					travel_yaw = atan2(-wall.x, -wall.z) # Face the wall/corner while searching.
				else:
					target = (target + 1) % ROUTE.size()
			else:
				travel_yaw = atan2(-to.x, -to.z)
				var dir := to.normalized()
				if glances:
					dir = _steer_around_statues(player, dir)
				player.velocity = dir * player.walk_speed
		var kb: Vector3 = player._knockback
		player.velocity += kb
		player.move_and_slide()
		player.velocity -= kb
		player._knockback = kb.move_toward(Vector3.ZERO, 20.0 * dt)

		# Facing: travel direction, plus a quick look back (Q, hold, Q) every 3-4 s for the glancer.
		var yaw := travel_yaw
		if glances:
			next_glance -= dt
			if next_glance <= 0.0 and glance_t < 0.0:
				glance_t = 0.0
				glance_turn = _glance_turn(player, travel_yaw)
				next_glance = randf_range(3.0, 4.0) # Start to start: a look every 3-4 s.
			if glance_t >= 0.0:
				glance_t += dt
				var turn := 0.35
				var hold := 0.45
				var k := 0.0
				if glance_t < turn:
					k = glance_t / turn
				elif glance_t < turn + hold:
					k = 1.0
				elif glance_t < turn * 2.0 + hold:
					k = 1.0 - (glance_t - turn - hold) / turn
				else:
					glance_t = -1.0
				yaw += glance_turn * k
		player.rotation.y = yaw
	level.queue_free()
	await physics_frame
	return touches[0]


## How far to turn for a look back. Players hear the directional scrapes, so they look where the
## awake statues are (within 15 m): the direction that keeps the most of them in the beam, preferring
## the statue whose lock runs out first. A plain 180 when none is near.
func _glance_turn(player: Player, travel_yaw: float) -> float:
	var yaws: Array[float] = []
	var locks: Array[float] = []
	for statue in get_nodes_in_group("statue"):
		if statue is Statue and statue.is_awake() and player.global_position.distance_to(statue.global_position) < 15.0:
			var to: Vector3 = statue.global_position - player.global_position
			yaws.append(atan2(-to.x, -to.z))
			locks.append(statue.get_lock_left())
	if yaws.is_empty():
		return PI
	var candidates: Array[float] = yaws.duplicate()
	for i in yaws.size():
		for j in range(i + 1, yaws.size()):
			candidates.append(yaws[i] + wrapf(yaws[j] - yaws[i], -PI, PI) / 2.0)
	var best := candidates[0]
	var best_score := -INF
	for c in candidates:
		var score := 0.0
		for i in yaws.size():
			if absf(wrapf(yaws[i] - c, -PI, PI)) < deg_to_rad(28.0):
				score += 10.0 - locks[i] # Covering a statue counts most; an expiring lock breaks ties.
		if score > best_score:
			best_score = score
			best = c
	return wrapf(best - travel_yaw, -PI, PI)


## A careful player gives statues a wide berth: steer away from any within 2.5 m.
func _steer_around_statues(player: Player, dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for statue in get_nodes_in_group("statue"):
		var away: Vector3 = player.global_position - statue.global_position
		away.y = 0.0
		var d := away.length()
		if d < 2.5 and d > 0.01:
			push += away / d * (2.5 - d) * 1.5
	return (dir + push).normalized()
