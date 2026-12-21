class_name PressurePlate
extends Area3D
## A floor plate that is pressed while a statue stands on it (statue layer 2).
## Phase 2.2 uses a simple one under the teacher's desk; Phase 3.2 makes reusable door plates.

signal pressed_changed(pressed: bool)

var pressed := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	body_entered.connect(func(_b: Node) -> void: _update.call_deferred())
	body_exited.connect(func(_b: Node) -> void: _update.call_deferred())


func _update() -> void:
	var now := false
	for body in get_overlapping_bodies():
		if body is Statue:
			now = true
	if now != pressed:
		pressed = now
		pressed_changed.emit(pressed)
