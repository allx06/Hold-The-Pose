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
## If set, Mai unlocks the door herself once GameState has this flag (a key she picked up).
@export var key_flag: StringName = &""
@export var key_message := ""
## If set, this flag is stored when the door opens, and the door starts open when the flag is already set
## (so a restart keeps it open).
@export var open_flag: StringName = &""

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
	var gs := get_node_or_null(^"/root/GameState")
	if gs and open_flag != &"" and gs.has_flag(open_flag):
		open(true)


func interact(_player: Node) -> void:
	var gs := get_node_or_null(^"/root/GameState")
	if locked and key_flag != &"" and gs and gs.has_flag(key_flag):
		if key_message != "":
			gs.say(key_message)
		open()
		return
	if locked:
		_rattle()
	else:
		open()


func unlock() -> void:
	locked = false


## Swings the door out of the way and turns off its collision.
func open(instant := false) -> void:
	var was_open := not locked and collision_layer == 0
	locked = false
	collision_layer = 0
	var target := _rest_position + transform.basis.x * 1.9
	if instant:
		position = target
	else:
		create_tween().tween_property(self, "position", target, 0.8).set_trans(Tween.TRANS_SINE)
	var gs := get_node_or_null(^"/root/GameState")
	if gs and open_flag != &"":
		gs.set_flag(open_flag)
	if not was_open:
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
