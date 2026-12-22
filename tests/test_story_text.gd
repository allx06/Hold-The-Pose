extends SceneTree
## Headless check for Phase 5.4 (story items and text) in levels/school.tscn. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_story_text.gd

const ROOMS := {
	"entrance hall": [Vector3(-6, -1, -5), Vector3(6, 2, 5)],
	"classroom": [Vector3(-11.5, -1, -15.5), Vector3(-1.9, 2, -7)],
	"plaster room": [Vector3(-11.5, -1, -29), Vector3(-1.9, 4, -18)],
	"main studio": [Vector3(1.9, -1, -17), Vector3(13.5, 2, -7)],
	"sculpture hall": [Vector3(4.5, 4, -46), Vector3(16, 8, -33.5)],
	"basement": [Vector3(-10, -5, -46), Vector3(4.4, -3, -33.5)],
}

var _failures := 0

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.get_node("GameState").new_game()
	var level: Node = load("res://levels/school.tscn").instantiate()
	root.add_child(level)
	for i in 5:
		await physics_frame
	var sketch: Clue = level.get_node("NavigationRegion3D/ClassroomProps/TeacherDesk/Drawer/Sketchbook")
	var photo: Clue = level.get_node("ClassPhoto")
	var letter: Clue = level.get_node("TeachersLetter")
	var sheet: Clue = level.get_node("SignInSheet")
	_check(sketch.thought == "She drew them like they were alive." and "maybe someone else will" in sketch.body, "sketchbook: crossed-out eyes and the last page")
	_check(photo.thought == "Nobody even waited for her to smile." and "smudge" in photo.body, "class photo: the blurred girl, a smudged caption")
	_check(letter.thought == "Even her teacher forgot her face." and "never learned yours" in letter.body and "ID photo" in letter.body, "letter: the unsent apology and the burned ID photo")
	_check(sheet.thought == "She was here. Nobody counted her." and not ("Ann" in sheet.body) and "A\n" in sheet.body + "\n", "sign-in sheet: every name but Ann's, a lone A")
	var memorial: Inspectable = level.get_node("Memorial")
	var names: Array = level.get_node("Memorial/Names").text.split("\n").slice(1)
	_check(names.size() == 7 and not ("Ann" in names), "the memorial lists seven names, not Ann")
	var all_on_sheet := true
	for n in names:
		all_on_sheet = all_on_sheet and n in sheet.body
	_check(all_on_sheet, "the seven on the plaque are the seven on the sign-in sheet")
	for clue in [sketch, photo, letter, sheet]:
		_check(clue.thought.split(" ").size() <= 12, "Mai's thought stays under 12 words: \"%s\"" % clue.thought)
	var notes: Array = level.get_node("Notes").get_children()
	_check(notes.size() == 18, "18 optional notes")
	for room in ROOMS:
		var box: Array = ROOMS[room]
		var count := notes.filter(func(n: Node3D) -> bool:
			var p := n.global_position
			return p.x >= box[0].x and p.x <= box[1].x and p.y >= box[0].y and p.y <= box[1].y and p.z >= box[0].z and p.z <= box[1].z).size()
		_check(count >= 3 and count <= 5, "%d notes in the %s (3 to 5)" % [count, room])
	var readable := notes.all(func(n: Inspectable) -> bool: return n.interact_prompt == "Read" and n.title != "" and n.body.length() > 20 and n.collision_layer == 8)
	_check(readable, "every note can be read with E")
	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
