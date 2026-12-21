class_name ThreatAudio
extends Node
## Warning layers from the design doc (Phase 3.4), driven by the nearest awake, moving statue:
##   heartbeat from `heartbeat_distance` (8 m), faster and louder as it gets closer;
##   a breath sound within `breath_distance` (2 m).
## (The flashlight flicker at 4 m lives in Flashlight; scrapes and creaks play on each statue.)
## Child of the player.

@export var heartbeat_distance := 8.0
@export var breath_distance := 2.0
@export var heartbeat_sound: AudioStream
@export var breath_sound: AudioStream

var nearest_distance := INF
var heartbeat_active := false
var heartbeat_interval := 1.0
var breath_active := false
var beats := 0
var breaths := 0

var _heart: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _beat_timer := 0.0
var _breath_timer := 0.0


func _ready() -> void:
	_heart = AudioStreamPlayer.new()
	_heart.name = "Heartbeat"
	_heart.stream = heartbeat_sound if heartbeat_sound else PlaceholderSfx.get_sound(&"heartbeat")
	add_child(_heart)
	_breath = AudioStreamPlayer.new()
	_breath.name = "Breath"
	_breath.stream = breath_sound if breath_sound else PlaceholderSfx.get_sound(&"breath")
	_breath.volume_db = -6.0
	add_child(_breath)


func _process(delta: float) -> void:
	var player := get_parent() as Node3D
	nearest_distance = INF
	if player and not (player is Player and player.is_dead):
		for s in get_tree().get_nodes_in_group(&"statue"):
			if s is Statue and s.is_awake() and not s.stationary:
				nearest_distance = minf(nearest_distance, player.global_position.distance_to(s.global_position))

	heartbeat_active = nearest_distance < heartbeat_distance
	if heartbeat_active:
		var closeness := clampf(1.0 - nearest_distance / heartbeat_distance, 0.0, 1.0)
		heartbeat_interval = lerpf(1.0, 0.42, closeness)
		_heart.volume_db = lerpf(-20.0, 0.0, closeness)
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			_beat_timer = heartbeat_interval
			_heart.play()
			beats += 1
	else:
		_beat_timer = 0.0

	breath_active = nearest_distance < breath_distance
	if breath_active:
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = 1.3
			_breath.play()
			breaths += 1
	else:
		_breath_timer = 0.0
