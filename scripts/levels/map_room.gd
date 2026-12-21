class_name MapRoom
extends Area3D
## Marks a room for the journal map (Phase 3.6). Cover the room's floor with the BoxShape3D.
## When Mai first walks in, the room is drawn on the hand-drawn map. If `clue_id` is set and that clue is
## not found yet, the map shows a pencil circle on the room.

@export var room_id: StringName = &""
@export var display_name := ""
@export var clue_id: StringName = &""


func _ready() -> void:
	add_to_group(&"map_room")
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(func(body: Node) -> void:
		if body is Player:
			var gs := get_node_or_null(^"/root/GameState")
			if gs:
				gs.visit_room(room_id))


## The room's floor rectangle in world X/Z (x, z, width, depth).
func get_rect() -> Rect2:
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			var size: Vector3 = child.shape.size
			var c: Vector3 = child.global_position
			return Rect2(c.x - size.x / 2.0, c.z - size.z / 2.0, size.x, size.z)
	return Rect2(global_position.x, global_position.z, 0, 0)
