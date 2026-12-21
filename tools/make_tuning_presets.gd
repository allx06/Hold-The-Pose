extends SceneTree
## Writes the Easy / Normal / Hard StatueTuning presets from the design doc's tuning sheet.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/make_tuning_presets.gd
## After that, tune the .tres files directly in the editor.

const PRESETS := {
	"easy": {"unseen_speed": 1.9, "catch_up_speed": 2.8, "glance_lock": 4.5, "glance_needed": 0.15,
		"touches_before_restart": 3, "max_hunters": 1, "camera_shots": 5},
	"normal": {"unseen_speed": 2.4, "catch_up_speed": 3.2, "glance_lock": 3.0, "glance_needed": 0.25,
		"touches_before_restart": 2, "max_hunters": 2, "camera_shots": 3},
	"hard": {"unseen_speed": 3.0, "catch_up_speed": 3.6, "glance_lock": 1.5, "glance_needed": 0.4,
		"touches_before_restart": 1, "max_hunters": 3, "camera_shots": 2},
}

func _initialize() -> void:
	var script: Script = load("res://scripts/statue/statue_tuning.gd")
	var ok := true
	for preset in PRESETS:
		var t: Resource = script.new()
		for key in PRESETS[preset]:
			t.set(key, PRESETS[preset][key])
		var err := ResourceSaver.save(t, "res://tuning/statue_tuning_%s.tres" % preset)
		print(preset, ": ", error_string(err))
		ok = ok and err == OK
	quit(0 if ok else 1)
