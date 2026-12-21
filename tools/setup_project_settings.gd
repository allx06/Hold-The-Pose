extends SceneTree
## One-off: writes Phase 0 input map, physics layer names and autoloads into project.godot.
## Run: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/setup_project_settings.gd

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = code
	return e

func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = button
	return e

func _action(action_name: String, events: Array) -> void:
	ProjectSettings.set_setting("input/" + action_name, {"deadzone": 0.2, "events": events})

func _init() -> void:
	_action("move_forward", [_key(KEY_W)])
	_action("move_back", [_key(KEY_S)])
	_action("move_left", [_key(KEY_A)])
	_action("move_right", [_key(KEY_D)])
	_action("crouch", [_key(KEY_CTRL), _key(KEY_C)])
	_action("flashlight", [_key(KEY_F)])
	_action("camera", [_mouse(MOUSE_BUTTON_RIGHT)])
	_action("interact", [_key(KEY_E)])
	_action("look_up", [_key(KEY_SPACE)])
	_action("draw", [_mouse(MOUSE_BUTTON_LEFT)])
	_action("pause", [_key(KEY_ESCAPE)])
	_action("jog", [_key(KEY_SHIFT)])
	_action("quick_turn", [_key(KEY_Q)])
	_action("journal", [_key(KEY_TAB)])

	var layers := ["player", "statue", "world", "interactable", "light_blocker"]
	for i in layers.size():
		ProjectSettings.set_setting("layer_names/3d_physics/layer_%d" % (i + 1), layers[i])

	ProjectSettings.set_setting("autoload/GameState", "*res://scripts/autoload/game_state.gd")
	ProjectSettings.set_setting("autoload/AudioManager", "*res://scripts/autoload/audio_manager.gd")

	var err := ProjectSettings.save()
	print("setup_project_settings: save -> ", error_string(err))
	quit(0 if err == OK else 1)
