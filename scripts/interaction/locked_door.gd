class_name LockedDoor
extends StaticBody3D
## A door that blocks the way while locked. Interacting while locked gives a short rattle.
## Phase 5.2 calls `unlock()` on the front door when the portrait is finished.

signal opened

@export var locked := true
@export var locked_prompt := "Locked"
@export var open_prompt := "Open"
@export var rattle_sound: AudioStream
@export var slam_sound: AudioStream

var interact_prompt: String:
	get:
		return locked_prompt if locked else open_prompt

var _rest_position: Vector3


func _ready() -> void:
	if slam_sound == null:
		slam_sound = PlaceholderSfx.get_sound(&"slam")
	if rattle_sound == null:
		rattle_sound = PlaceholderSfx.get_sound(&"rattle")
	_rest_position = position


func interact(_player: Node) -> void:
	if locked:
		_rattle()
	else:
		open()


func unlock() -> void:
	locked = false


## Swings the door out of the way and turns off its collision.
func open() -> void:
	locked = false
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(self, "position", _rest_position + transform.basis.x * 1.9, 0.8).set_trans(Tween.TRANS_SINE)
	opened.emit()


## Story beat: the door bangs shut (shake and sound).
func slam() -> void:
	if slam_sound:
		var audio := get_node_or_null(^"/root/AudioManager")
		if audio:
			audio.play_sfx(slam_sound)
	var tween := create_tween()
	for i in 6:
		tween.tween_property(self, "position", _rest_position + transform.basis.z * (0.06 if i % 2 == 0 else -0.06), 0.03)
	tween.tween_property(self, "position", _rest_position, 0.05)


func _rattle() -> void:
	if rattle_sound:
		var audio := get_node_or_null(^"/root/AudioManager")
		if audio:
			audio.play_sfx(rattle_sound)
	var tween := create_tween()
	for i in 4:
		tween.tween_property(self, "position", _rest_position + transform.basis.z * (0.025 if i % 2 == 0 else -0.025), 0.04)
	tween.tween_property(self, "position", _rest_position, 0.04)
