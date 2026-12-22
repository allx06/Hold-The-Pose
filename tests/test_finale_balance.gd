extends SceneTree
## Phase 5.2 tuning check: a simulated player draws at a steady human pace (one guide point every 0.35 s,
## so a part takes about 8 to 11 s). One looks up for about a second every 3 to 4 s; the other never
## looks up. Target: the careful player finishes without a restart and looks up several times per part;
## the one who never looks up gets caught.
## Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_finale_balance.gd

const POINT_SECONDS := 0.35

var _failures := 0
var gs: Node
var level: Node
var player: Player
var touches := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _setup() -> void:
	if level:
		level.queue_free()
		for i in 3:
			await physics_frame
	gs.new_game()
	for f in [&"story_started", &"studio_tutorial_done"]:
		gs.set_flag(f)
	for c in [&"sketchbook", &"class_photo", &"teachers_letter", &"sign_in_sheet"]:
		gs.add_clue(c)
	level = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.reload_on_death = false
	var region: NavigationRegion3D = level.get_node("NavigationRegion3D")
	for i in 600:
		await physics_frame
		if i > 5 and not region.is_baking():
			break
	touches = 0
	for s in get_nodes_in_group("statue"):
		s.touched_player.connect(func(_p: Player) -> void: touches += 1)
	level._on_portrait_inspected()
	for i in 3:
		await physics_frame

## Plays the finale. Returns {done, died, touches, looks, seconds}.
func _play(look_every: float) -> Dictionary:
	await _setup()
	var d: DrawingMinigame = level.drawing
	var t := 0.0
	var next_point := POINT_SECONDS
	var next_look := look_every
	var looks := 0
	var up_left := 0.0
	var dt := 1.0 / 60.0
	while t < 120.0 and d.stage == "draw" and not player.is_dead:
		if up_left > 0.0:
			up_left -= dt
			# Looking up: face the middle of the hunting models, as a player following the scrapes would.
			var sum := Vector3.ZERO
			var n := 0
			for s in level._finale_statues():
				if s.is_awake():
					sum += (s.global_position - player.global_position).normalized()
					n += 1
			if n > 0:
				player.rotation.y = atan2(-sum.x, -sum.z)
				player.get_node("Head").rotation.x = -0.1
			if up_left <= 0.0 and OS.has_environment("DEBUG_RUN"):
				for s in level._finale_statues():
					print("    t=%.1f %s %s seen=%s lit=%s d=%.1f" % [t, s.name, Statue.State.keys()[s.state], s.is_seen, s.is_lit, s.global_position.distance_to(player.global_position)])
			if up_left <= 0.0:
				d._space_held = false
				d.set_looking_up(false)
		elif look_every > 0.0 and t >= next_look:
			d.set_looking_up(true)
			d._space_held = true # Holding Space for about a second.
			up_left = 1.0
			looks += 1
			next_look = t + look_every + randf_range(-0.5, 0.5)
		elif t >= next_point:
			d.pen(d.target_point(), true)
			next_point = t + POINT_SECONDS
		t += dt
		await physics_frame
	return {done = d.stage != "draw", died = player.is_dead, touches = touches, looks = looks, seconds = t}

func _run() -> void:
	gs = root.get_node("GameState")
	var difficulty_before: int = gs.difficulty
	gs.set_difficulty(1)
	seed(77)
	var careful: Dictionary = await _play(3.5)
	print("  careful: %s in %.0f s, %d look-ups, %d touch(es)%s" % ["finished" if careful.done else "not finished", careful.seconds, careful.looks, careful.touches, ", caught" if careful.died else ""])
	_check(careful.done and not careful.died, "looking up every 3 to 4 s, she finishes the portrait without a restart")
	_check(careful.looks >= 6, "she looks up several times per part (%d in all)" % careful.looks)
	var blind: Dictionary = await _play(0.0)
	print("  never looks up: %s in %.0f s, %d touch(es)%s" % ["finished" if blind.done else "not finished", blind.seconds, blind.touches, ", caught" if blind.died else ""])
	_check(blind.touches >= 1, "never looking up, she gets touched")
	gs.set_difficulty(difficulty_before)
	Statue.eyes_on_canvas = false
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
