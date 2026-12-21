extends Node
## Global game progress. Survives scene reloads (restarts, checkpoints).
## Registered as the "GameState" autoload.

signal clue_found(clue_id: StringName)
signal shots_changed(shots_left: int)
signal checkpoint_changed(checkpoint_id: StringName)
signal touched(touch_count: int, touches_before_restart: int)
signal player_died(deaths: int)
signal difficulty_changed(difficulty: Difficulty)
signal room_visited(room_id: StringName)
## Shown by the HUD at the bottom of the screen (Mai's thoughts, story beats).
signal message(text: String, seconds: float)
## Shown by the HUD as a close-up inspect view; the game pauses until it is closed.
signal inspect_requested(title: String, body: String, thought: String)

enum Difficulty { EASY, NORMAL, HARD }

const TUNING_PATHS := {
	Difficulty.EASY: "res://tuning/statue_tuning_easy.tres",
	Difficulty.NORMAL: "res://tuning/statue_tuning_normal.tres",
	Difficulty.HARD: "res://tuning/statue_tuning_hard.tres",
}
## Ann's portrait parts: eyes, hands, face (the three clues) and her signature (basement).
const ALL_CLUES: Array[StringName] = [&"sketchbook", &"class_photo", &"teachers_letter", &"sign_in_sheet"]

var difficulty: Difficulty = Difficulty.NORMAL
var tuning: StatueTuning

var clues_found: Array[StringName] = []
var shots_left := 3
var current_checkpoint: StringName = &""
var checkpoint_spawn := Transform3D.IDENTITY
var has_checkpoint_spawn := false
## Story progress that survives restarts (for example "story_started"). Cleared by new_game().
var flags: Dictionary = {}
## clue id -> journal text, in the order found (the journal UI comes in Phase 3.6).
var journal: Dictionary = {}
## Rooms Mai has walked into, for the journal map.
var visited_rooms: Array[StringName] = []
var deaths := 0
var touch_count := 0
var _last_touch_msec := -1


const SETTINGS_PATH := "user://settings.cfg"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		difficulty = clampi(int(cfg.get_value("game", "difficulty", difficulty)), 0, 2) as Difficulty
	set_difficulty(difficulty, false)


## Changes the statue tuning. The choice is remembered between sessions (user://settings.cfg).
## Statues read the tuning when a level loads, so choose before starting or restart the room.
func set_difficulty(value: Difficulty, save := true) -> void:
	difficulty = value
	tuning = load(TUNING_PATHS[value])
	if save:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("game", "difficulty", int(value))
		cfg.save(SETTINGS_PATH)
	difficulty_changed.emit(value)


func add_clue(clue_id: StringName, journal_text: String = "") -> void:
	if clue_id in clues_found:
		return
	clues_found.append(clue_id)
	if journal_text != "":
		journal[clue_id] = journal_text
	clue_found.emit(clue_id)


func has_clue(clue_id: StringName) -> bool:
	return clue_id in clues_found


func has_all_clues() -> bool:
	for clue in ALL_CLUES:
		if clue not in clues_found:
			return false
	return true


## Returns false when there are no shots left.
func use_shot() -> bool:
	if shots_left <= 0:
		return false
	shots_left -= 1
	shots_changed.emit(shots_left)
	return true


func refill_shots() -> void:
	shots_left = tuning.camera_shots
	shots_changed.emit(shots_left)


## Adds film on top of what is left (the basement's spare roll).
func add_shots(count: int) -> void:
	shots_left += count
	shots_changed.emit(shots_left)


func set_checkpoint(checkpoint_id: StringName, spawn: Variant = null) -> void:
	if checkpoint_id == current_checkpoint:
		return
	current_checkpoint = checkpoint_id
	has_checkpoint_spawn = spawn is Transform3D
	if has_checkpoint_spawn:
		checkpoint_spawn = spawn
	refill_shots()
	checkpoint_changed.emit(checkpoint_id)


## Counts a statue touch. Returns true when this touch means a restart.
## The count resets once `touch_memory` seconds pass without a touch.
func register_touch() -> bool:
	_expire_touches()
	touch_count += 1
	_last_touch_msec = Time.get_ticks_msec()
	touched.emit(touch_count, tuning.touches_before_restart)
	return touch_count >= tuning.touches_before_restart


## True while a recent touch still counts (the screen stays cracked).
func is_cracked() -> bool:
	_expire_touches()
	return touch_count > 0


func clear_touches() -> void:
	touch_count = 0
	_last_touch_msec = -1


func _expire_touches() -> void:
	if touch_count > 0 and Time.get_ticks_msec() - _last_touch_msec > tuning.touch_memory * 1000.0:
		clear_touches()


## Clears all progress for a new game.
func new_game() -> void:
	clues_found.clear()
	journal.clear()
	flags.clear()
	visited_rooms.clear()
	current_checkpoint = &""
	has_checkpoint_spawn = false
	deaths = 0
	clear_touches()
	refill_shots()


## Called after the death scare. Counts the death and reloads the current scene.
## Clues stay because GameState is an autoload. Phase 2.3 restores room checkpoints
## (statue start poses and spawn point) instead of reloading the whole scene.
func respawn() -> void:
	deaths += 1
	clear_touches()
	player_died.emit(deaths)
	get_tree().reload_current_scene.call_deferred()



## Restarts the room from its checkpoint without counting a death (pause menu).
func restart_room() -> void:
	clear_touches()
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func set_flag(flag: StringName, value: Variant = true) -> void:
	flags[flag] = value


func has_flag(flag: StringName) -> bool:
	return flags.get(flag, false) == true


func say(text: String, seconds: float = 3.5) -> void:
	message.emit(text, seconds)


func inspect(title: String, body: String, thought: String = "") -> void:
	inspect_requested.emit(title, body, thought)


func visit_room(room_id: StringName) -> void:
	if room_id == &"" or room_id in visited_rooms:
		return
	visited_rooms.append(room_id)
	room_visited.emit(room_id)


func has_visited(room_id: StringName) -> bool:
	return room_id in visited_rooms
