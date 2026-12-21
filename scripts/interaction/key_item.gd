class_name KeyItem
extends StaticBody3D
## A key (or any item) Mai picks up with E. It sets `key_flag` in GameState, which a LockedDoor with the
## same `key_flag` checks. Gone for good once picked up, also after a restart.

signal picked_up

@export var key_flag: StringName = &"key"
@export var interact_prompt := "Take the key"
@export var pickup_message := "You take the key."


func _ready() -> void:
	var gs := get_node_or_null(^"/root/GameState")
	if gs and gs.has_flag(key_flag):
		queue_free()


func interact(_player: Node) -> void:
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.set_flag(key_flag)
		if pickup_message != "":
			gs.say(pickup_message)
	picked_up.emit()
	queue_free()
