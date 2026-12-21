class_name Inspectable
extends StaticBody3D
## Something Mai can look at closely (ledger, memorial, portrait, notes). Interacting opens the HUD's
## inspect view through GameState.inspect(); the game pauses until it is closed.
## Put it on the interactable layer (4).

signal inspected

@export var interact_prompt := "Inspect"
@export var title := ""
@export_multiline var body := ""
@export var thought := "" ## Mai's one-line thought, shown after the inspect view closes.


func interact(_player: Node) -> void:
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state:
		game_state.inspect(title, body, thought)
	inspected.emit()
