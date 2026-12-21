class_name Door
extends StaticBody3D
## A door that opens and closes (Phase 3.2). Mai toggles it with E when `player_can_use` is on; a
## PressurePlate can drive it too. A closed door blocks Mai, statues and sight. Statues also path around
## it: the navmesh is rebaked whenever the door changes (the door is in the navigation_geometry group,
## and only counts while it is on the world layer, which is while it is closed).
## It refuses to close while someone stands in the doorway.

signal opened_changed(is_open: bool)

const WORLD := 4
const INTERACTABLE := 8

@export var is_open := false
@export var player_can_use := true
@export var open_prompt := "Open"
@export var close_prompt := "Close"
@export var slide := Vector3(1.7, 0, 0) ## Local offset when open (slides into the wall).
@export var move_seconds := 0.5

var interact_prompt: String:
	get:
		if not player_can_use:
			return ""
		return close_prompt if is_open else open_prompt

var _closed_position: Vector3


func _ready() -> void:
	add_to_group(&"navigation_geometry")
	_closed_position = position
	_apply(true)


func interact(_player: Node) -> void:
	if player_can_use:
		set_open(not is_open)


## Opens or closes. Returns false if it could not close because someone is in the way.
func set_open(value: bool) -> bool:
	if value == is_open:
		return true
	if not value and _doorway_blocked():
		return false
	is_open = value
	_apply(false)
	var audio := get_node_or_null(^"/root/AudioManager")
	if audio:
		audio.play_sfx(PlaceholderSfx.get_sound(&"drawer"), -4.0, 0.7)
	opened_changed.emit(is_open)
	return true


func _apply(instant: bool) -> void:
	var target := _closed_position + (transform.basis * slide if is_open else Vector3.ZERO)
	if instant:
		position = target
	else:
		var tween := create_tween()
		tween.tween_property(self, "position", target, move_seconds).set_trans(Tween.TRANS_SINE)
		tween.finished.connect(_rebake) # Once the door is in place.
	# Interactable when Mai can use it; solid only while closed.
	collision_layer = (INTERACTABLE if player_can_use else 0) | (0 if is_open else WORLD)


func _rebake() -> void:
	var scene := get_tree().current_scene if get_tree() else null
	if scene == null:
		return
	for region in scene.find_children("*", "NavigationRegion3D", true, false):
		if not region.is_baking():
			region.bake_navigation_mesh(true)


func _doorway_blocked() -> bool:
	var shape_node := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	var parent_xform: Transform3D = (get_parent() as Node3D).global_transform if get_parent() is Node3D else Transform3D.IDENTITY
	query.transform = parent_xform * Transform3D(transform.basis, _closed_position) * shape_node.transform
	query.collision_mask = 1 | 2 # Mai and statues.
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
