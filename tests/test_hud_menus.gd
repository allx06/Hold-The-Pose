extends SceneTree
## Headless check for Phase 2.4 (HUD, inspect view, pause menu, main menu). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_hud_menus.gd

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventAction.new()
	r.action = action
	Input.parse_input_event(r)

func _scene_is(path: String) -> bool:
	return current_scene != null and current_scene.scene_file_path == path

func _wait_scene(path: String) -> bool:
	for i in 120:
		await process_frame
		if _scene_is(path) and current_scene.is_node_ready():
			await _frames(20)
			return true
	return false

func _run() -> void:
	var game_state: Node = root.get_node("GameState")
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://ui/main_menu.tscn", "the game opens on the main menu")
	change_scene_to_file("res://ui/main_menu.tscn")
	_check(await _wait_scene("res://ui/main_menu.tscn"), "main menu loads")
	var start: Button = current_scene.find_child("Start", true, false)
	_check(start != null and current_scene.find_child("Quit", true, false) != null, "main menu has Start and Quit")
	game_state.add_clue(&"sketchbook") # Start must clear old progress.
	start.pressed.emit()
	_check(await _wait_scene("res://ui/prologue.tscn"), "Start plays the prologue")
	current_scene.finish() # Skip it (Esc).
	_check(await _wait_scene("res://levels/school.tscn"), "then loads the school")
	_check(game_state.clues_found.is_empty() and game_state.deaths == 0, "Start begins a new game")

	var level := current_scene
	var hud: GameHUD = level.get_node("HUD")
	var player: Player = level.get_node("Player")
	_check(hud.find_child("Crosshair", true, false).visible, "crosshair shown")
	player.interact_target_changed.emit(level.get_node("Portrait"), "Draw on the portrait")
	_check(hud.find_child("Prompt", true, false).text == "[E]  Draw on the portrait", "interact prompt shown")
	var view := root.get_visible_rect()
	for n in ["Crosshair", "Prompt"]:
		var r: Rect2 = (hud.find_child(n, true, false) as Control).get_global_rect()
		_check(view.encloses(r) and absf(r.get_center().x - view.get_center().x) < 2.0, "%s is on screen and centred" % n)

	# Inspect view: pauses, closes with E, then shows Mai's thought.
	level.get_node("Portrait").interact(player)
	await _frames(3)
	_check(hud.is_inspecting and paused, "inspecting opens the close-up view and pauses")
	_check("never finished" in hud.find_child("Body", true, false).text, "inspect view shows the portrait text")
	_press("interact")
	await _frames(3)
	_check(not hud.is_inspecting and not paused, "E closes the inspect view")
	await _frames(5)
	var msg: Label = hud.find_child("Message", true, false)
	_check(msg.text == "She looks like she is waiting for someone to finish her.", "Mai's thought shows after closing (\"%s\")" % msg.text)

	# Story messages queue one after another.
	var lines: Array[String] = []
	for i in 160:
		await create_timer(0.1).timeout
		if msg.text != "" and (lines.is_empty() or lines.back() != msg.text):
			lines.append(msg.text)
		if lines.size() >= 3:
			break
	_check(lines.size() >= 3 and "front door slams" in lines[2], "story lines show in order (%s)" % [lines])

	# Crack overlay after a touch.
	game_state.register_touch()
	await _frames(2)
	_check(player.get_node("CrackOverlay").get_child(0).visible, "screen crack shows after a touch")
	game_state.clear_touches()

	# Pause menu.
	_press("pause")
	await _frames(3)
	_check(hud.is_paused_menu and paused, "Esc opens the pause menu and pauses")
	for b in ["Resume", "Restartroom", "Mainmenu", "Quit"]:
		_check(hud.find_child(b, true, false) is Button, "pause menu has %s" % b)
	(hud.find_child("Resume", true, false) as Button).pressed.emit()
	await _frames(3)
	_check(not hud.is_paused_menu and not paused, "Resume closes it")
	_press("pause")
	await _frames(3)
	player.global_position = Vector3(-3, 0, -2)
	(hud.find_child("Restartroom", true, false) as Button).pressed.emit()
	for i in 120:
		await process_frame
		if current_scene != level and current_scene != null and current_scene.is_node_ready():
			break
	await _frames(10)
	_check(current_scene != level and not paused and game_state.deaths == 0, "Restart room reloads without counting a death")
	level = current_scene
	hud = level.get_node("HUD")

	# End panel and back to the main menu.
	hud.show_end_panel("End of the vertical slice.")
	await _frames(2)
	_check(paused and hud.find_child("EndPanel", true, false).visible, "end panel shows and pauses")
	(hud.find_child("EndPanel", true, false).find_child("Mainmenu", true, false) as Button).pressed.emit()
	_check(await _wait_scene("res://ui/main_menu.tscn") and not paused, "Main menu returns to the title screen")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
