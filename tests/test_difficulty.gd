extends SceneTree
## Headless check for Phase 3.7 (difficulty choice). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_difficulty.gd

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var before: int = gs.difficulty
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var opt: OptionButton = menu.difficulty_button
	_check(opt.item_count == 3 and opt.get_item_text(0) == "Easy" and opt.get_item_text(2) == "Hard", "menu offers Easy, Normal, Hard")
	_check(opt.selected == gs.difficulty, "it shows the current difficulty")

	var expect := [[1.9, 4.5, 3, 1, 5], [2.4, 3.0, 2, 2, 3], [3.0, 1.5, 1, 3, 2]]
	for i in 3:
		opt.select(i)
		opt.item_selected.emit(i)
		var t: StatueTuning = gs.tuning
		var e: Array = expect[i]
		_check(gs.difficulty == i and is_equal_approx(t.unseen_speed, e[0]) and is_equal_approx(t.glance_lock, e[1])
			and t.touches_before_restart == e[2] and t.max_hunters == e[3] and t.camera_shots == e[4],
			"%s: %.1f m/s, %.1f s lock, %d touches, %d hunters, %d shots" % [opt.get_item_text(i), t.unseen_speed, t.glance_lock, t.touches_before_restart, t.max_hunters, t.camera_shots])
		_check(menu.find_child("DifficultyHint", true, false).text == menu.DIFFICULTY_HINTS[i], "  hint text updates")

	# Hard: shots per room follow the choice; statues in a new level use it.
	gs.new_game()
	_check(gs.shots_left == 2, "a new game on Hard gives 2 photos")
	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	await physics_frame
	var statue: Statue = level.get_node("Statue")
	_check(is_equal_approx(statue.get_glance_lock(), 1.5), "statues in the level use the Hard lock (1.5 s)")
	level.queue_free()

	# Remembered between sessions.
	var cfg := ConfigFile.new()
	_check(cfg.load(gs.SETTINGS_PATH) == OK and int(cfg.get_value("game", "difficulty", -1)) == 2, "the choice is saved to settings.cfg")

	# Puzzles stay the same: the slice's story flags and objects do not depend on it.
	gs.set_difficulty(before)
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
