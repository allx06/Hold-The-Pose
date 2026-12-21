class_name Drawer
extends Node3D
## A drawer that slides out by `open_offset` (local) when opened. Its children move with it.

signal opened

@export var open_offset := Vector3(0, 0, 0.45)
@export var open_seconds := 0.6

var is_open := false


func open(instant := false) -> void:
	if is_open:
		return
	is_open = true
	var target := position + transform.basis * open_offset
	if instant:
		position = target
	else:
		create_tween().tween_property(self, "position", target, open_seconds).set_trans(Tween.TRANS_SINE)
	opened.emit()
