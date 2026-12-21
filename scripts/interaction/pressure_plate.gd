class_name PressurePlate
extends Area3D
## A floor plate that is pressed while a statue stands on it (statue layer 2). Lure a statue onto it,
## or off it, to drive a Door (`door_path`): OPEN_WHILE_PRESSED or CLOSE_WHILE_PRESSED.
## Without a door it only emits `pressed_changed` (the classroom drawer uses that).

signal pressed_changed(pressed: bool)

enum Mode { OPEN_WHILE_PRESSED, CLOSE_WHILE_PRESSED }

@export var door_path: NodePath
@export var mode: Mode = Mode.OPEN_WHILE_PRESSED

var pressed := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(func(_b: Node) -> void: _update.call_deferred())
	body_exited.connect(func(_b: Node) -> void: _update.call_deferred())
	_drive_door.call_deferred()


func _update() -> void:
	var now := false
	for body in get_overlapping_bodies():
		if body is Statue:
			now = true
	if now != pressed:
		pressed = now
		pressed_changed.emit(pressed)
		_drive_door()


func _drive_door() -> void:
	var door := get_node_or_null(door_path) as Door
	if door:
		door.set_open(pressed == (mode == Mode.OPEN_WHILE_PRESSED))
