extends SceneTree
## Headless check for Phase 3.6 (journal) in levels/test_systems.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_journal.gd

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	root.push_input(up)

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	var gs: Node = root.get_node("GameState")
	gs.new_game()
	var level: Node = load("res://levels/test_systems.tscn").instantiate()
	for s in level.get_node("Statues").get_children():
		s.start_awake = false
	root.add_child(level)
	current_scene = level
	var player: Player = level.get_node("Player")
	var hud: GameHUD = level.get_node("HUD")
	await _frames(10)
	var journal: Journal = hud.find_child("Journal", true, false)

	_check(journal != null and not journal.visible, "the HUD has a journal, closed")
	_check(gs.has_visited(&"systems_south") and not gs.has_visited(&"systems_north"), "starting in the south room marks it visited")
	_press(&"journal")
	await _frames(3)
	_check(journal.visible and paused, "Tab opens the journal and pauses the game")
	_check("Nothing yet" in journal.get_clues_text(), "no clues yet")
	_check(journal.get_portrait_text().count("[  ]") == 4, "portrait: all four parts empty")
	var rooms := journal.get_map_rooms()
	_check(rooms.size() == 1 and rooms[0].id == &"systems_south", "map: only the visited room is drawn")
	_press(&"journal")
	await _frames(3)
	_check(not journal.visible and not paused, "Tab closes it and the game resumes")

	# Walk north: the room is drawn with a pencil circle until its clue is found.
	player.global_position = Vector3(0, 0, -5)
	for i in 10:
		await physics_frame
	print("  player at ", player.global_position)
	_check(gs.has_visited(&"systems_north"), "walking into the north room marks it visited")
	journal.set_open(true)
	rooms = journal.get_map_rooms()
	var north = rooms.filter(func(r: Dictionary) -> bool: return r.id == &"systems_north")
	_check(rooms.size() == 2 and north.size() == 1 and north[0].circled, "map: north room drawn, circled (clue not found)")
	journal.set_open(false)

	gs.add_clue(&"test_clue")
	gs.add_clue(&"sketchbook", "Drawings of the statues... (Ann's eyes)")
	gs.add_clue(&"teachers_letter", "The teacher knew.")
	journal.set_open(true)
	north = journal.get_map_rooms().filter(func(r: Dictionary) -> bool: return r.id == &"systems_north")
	_check(not north[0].circled, "the circle goes once the room's clue is found")
	var clues := journal.get_clues_text()
	_check("Ann's sketchbook" in clues and "(Ann's eyes)" in clues and "teacher's letter" in clues, "clues listed with Mai's notes")
	var portrait := journal.get_portrait_text()
	_check("[x] Eyes" in portrait and "[x] Face" in portrait and "[  ] Hands" in portrait and "[  ] Signature" in portrait,
		"portrait: eyes and face filled in, hands and signature not")
	_press(&"pause")
	await _frames(3)
	_check(not journal.visible and not paused and not hud.is_paused_menu, "Esc closes the journal (without opening the pause menu)")

	# Not while the pause menu is open.
	hud.set_paused(true)
	_press(&"journal")
	await _frames(3)
	_check(not journal.visible, "Tab does nothing while the pause menu is open")
	hud.set_paused(false)

	gs.new_game()
	_check(gs.visited_rooms.is_empty(), "a new game clears the map")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
