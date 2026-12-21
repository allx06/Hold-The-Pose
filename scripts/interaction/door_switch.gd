class_name DoorSwitch
extends StaticBody3D
## A lever or winch that opens and closes a Door from somewhere else (Phase 4.4: the sculpture hall's
## arch gate is worked from the side corridor). It won't close the door on someone standing in it.

@export var door_path: NodePath
@export var close_prompt := "Lower the gate"
@export var open_prompt := "Raise the gate"
@export var blocked_message := "Something is standing under the arch."

var interact_prompt: String:
	get:
		var door := _door()
		if door == null:
			return ""
		return close_prompt if door.is_open else open_prompt


func interact(_player: Node) -> void:
	var door := _door()
	if door == null:
		return
	if not door.set_open(not door.is_open):
		var gs := get_node_or_null(^"/root/GameState")
		if gs:
			gs.say(blocked_message, 2.5)


func _door() -> Door:
	return get_node_or_null(door_path) as Door
