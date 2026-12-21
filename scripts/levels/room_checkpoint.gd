class_name RoomCheckpoint
extends Area3D
## Put one at each room's entrance doorway. When Mai enters it, the room becomes the checkpoint:
## a restart (second touch or the pause menu) puts her at the `Spawn` child marker.
## Statues reset to their start poses because the room scene reloads; clues stay in GameState.

@export var checkpoint_id: StringName = &""


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(_on_body_entered)


func get_spawn() -> Transform3D:
	var spawn := get_node_or_null(^"Spawn") as Node3D
	return spawn.global_transform if spawn else global_transform


func _on_body_entered(body: Node) -> void:
	if body is Player:
		var game_state := get_node_or_null(^"/root/GameState")
		if game_state:
			game_state.set_checkpoint(checkpoint_id, get_spawn())
			game_state.refill_shots() # Hallway lamps refill the camera.
