class_name Clue
extends Inspectable
## A clue (one part of Ann's portrait). Interacting shows the inspect view, stores the clue and its
## journal entry in GameState, and removes the object. A clue already found is gone on reload.

signal taken(clue_id: StringName)

@export var clue_id: StringName = &""
@export_multiline var journal_text := ""


func _ready() -> void:
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state and game_state.has_clue(clue_id):
		queue_free()


func interact(player: Node) -> void:
	super.interact(player)
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state:
		game_state.add_clue(clue_id, journal_text)
	taken.emit(clue_id)
	queue_free()
