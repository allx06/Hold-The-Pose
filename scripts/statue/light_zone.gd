class_name LightZone
extends Area3D
## A room light's lit area. A statue whose body overlaps an enabled zone counts as lit.
## Put it on a lamp, size its shape to the lit floor area, and point `light_path` at the lamp's light
## so turning the zone off also turns the light off.

@export var enabled := true:
	set(value):
		enabled = value
		_sync_light()
@export var light_path: NodePath


func _ready() -> void:
	add_to_group("light_zone")
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 2 # statue layer
	_sync_light()


func lights_body(body: Node3D) -> bool:
	return enabled and overlaps_body(body)


func _sync_light() -> void:
	if not is_inside_tree() or light_path.is_empty():
		return
	var light := get_node_or_null(light_path) as Light3D
	if light:
		light.visible = enabled
