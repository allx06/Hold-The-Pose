extends Node
## Global game progress. Survives scene reloads (restarts, checkpoints).
## Registered as the "GameState" autoload.

signal clue_found(clue_id: StringName)
signal shots_changed(shots_left: int)
signal checkpoint_changed(checkpoint_id: StringName)
signal touched(touch_count: int, touches_before_restart: int)
signal player_died(deaths: int)
signal difficulty_changed(difficulty: Difficulty)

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
var deaths := 0
var touch_count := 0
var _last_touch_msec := -1


func _ready() -> void:
	set_difficulty(difficulty)


func set_difficulty(value: Difficulty) -> void:
	difficulty = value
	tuning = load(TUNING_PATHS[value])
	difficulty_changed.emit(value)


func add_clue(clue_id: StringName) -> void:
	if clue_id in clues_found:
		return
	clues_found.append(clue_id)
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


func set_checkpoint(checkpoint_id: StringName) -> void:
	current_checkpoint = checkpoint_id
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
	current_checkpoint = &""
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

