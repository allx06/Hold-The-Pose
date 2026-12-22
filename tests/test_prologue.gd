extends SceneTree
## Headless check for Phase 5.1 (opening). Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_prologue.gd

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

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	await _frames(2)

func _run() -> void:
	var gs: Node = root.get_node("GameState")
	gs.new_game()
	change_scene_to_file("res://ui/prologue.tscn")
	await _frames(5)
	var pro := current_scene
	_check(pro.name == "Prologue", "the prologue scene loads")
	var all_text := ""
	for card in pro.CARDS:
		all_text += card[1] + "\n"
	_check("Technically perfect." in all_text and "your figures are lifeless, Mai." in all_text, "the review panel's verdict over black")
	_check("Rain" in all_text and "DEMOLITION: 7 DAYS" in all_text, "rain outside the old school and the demolition notice")
	var total := 0.0
	for card in pro.CARDS:
		total += card[2]
	_check(total >= 25.0 and total <= 35.0, "about 30 seconds long (%.0f s)" % total)
	await _press(&"look_up")
	await _press(&"look_up")
	await _press(&"look_up")
	_check(pro.card_index == 3, "Space moves to the next card")
	await _press(&"look_up")
	_check(pro._notice.visible and "DEMOLITION" in pro._notice_text.text, "the notice card shows the gate sign")
	await _press(&"pause")
	for i in 120:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == "res://levels/school.tscn" and current_scene.is_node_ready():
			break
	_check(current_scene != null and current_scene.scene_file_path == "res://levels/school.tscn", "Esc skips into the school")
	await _frames(10)
	var level := current_scene
	var player: Player = level.get_node("Player")
	player.set_physics_process(false)
	var ledger: Inspectable = level.get_node("Ledger")
	_check(ledger.interact_prompt == "Sign the ledger" and "Mai Santos" in ledger.body, "Mai signs the after-hours ledger out of habit")
	var memorial: Inspectable = level.get_node("Memorial")
	_check(memorial.get_node("Names").text.count("\n") == 7, "the memorial plaque shows seven names")
	var bust: Statue = level.get_node("Statues/TutorialBust")
	_check(bust.kind == Statue.Kind.BUST and bust.is_awake(), "the bust that turns to face her is in the hall")
	var said: Array[String] = []
	gs.message.connect(func(t: String, _s: float) -> void: said.append(t))
	level._on_portrait_inspected()
	await _frames(3)
	_check(said.any(func(t: String) -> bool: return "slams" in t), "touching the portrait slams the front door")
	_check(said.any(func(t: String) -> bool: return "I don't know who she is" in t), "and Mai thinks: they want me to finish it")
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
