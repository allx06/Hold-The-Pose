extends Node
## Global game progress. Survives scene reloads (deaths, checkpoints).
## Registered as the "GameState" autoload.

signal clue_found(clue_id: StringName)
signal film_changed(film_left: int)
signal checkpoint_changed(checkpoint_id: StringName)
signal player_died(deaths: int)

## The three clues needed to unlock the portrait at the easel.
const ALL_CLUES: Array[StringName] = [&"sketchbook", &"class_photo", &"teachers_note"]
const DEFAULT_FILM := 3

var clues_found: Array[StringName] = []
var film_left: int = DEFAULT_FILM
var current_checkpoint: StringName = &""
var deaths := 0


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


## Returns false when there is no film left.
func use_film() -> bool:
	if film_left <= 0:
		return false
	film_left -= 1
	film_changed.emit(film_left)
	return true


func reset_film(amount: int = DEFAULT_FILM) -> void:
	film_left = amount
	film_changed.emit(film_left)


func set_checkpoint(checkpoint_id: StringName, film: int = DEFAULT_FILM) -> void:
	current_checkpoint = checkpoint_id
	reset_film(film)
	checkpoint_changed.emit(checkpoint_id)


## Clears all progress for a new game.
func new_game() -> void:
	clues_found.clear()
	deaths = 0
	current_checkpoint = &""
	reset_film()


## Called after the death scare. Counts the death and reloads the current scene.
## Clues stay because GameState is an autoload. Phase 2.3 will restore room checkpoints
## (statue positions and spawn point) instead of reloading the whole scene.
func respawn() -> void:
	deaths += 1
	player_died.emit(deaths)
	get_tree().reload_current_scene.call_deferred()
