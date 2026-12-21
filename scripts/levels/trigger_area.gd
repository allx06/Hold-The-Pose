class_name TriggerArea
extends Area3D
## Emits `triggered` the first time Mai walks in (scripted moments, room entries, the slice end).

signal triggered

@export var one_shot := true
@export var enabled := true

var fired := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	body_entered.connect(func(body: Node) -> void:
		if body is Player and enabled and not (one_shot and fired):
			fired = true
			triggered.emit())
