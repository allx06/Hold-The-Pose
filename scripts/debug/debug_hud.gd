extends CanvasLayer
## Temporary HUD for test levels: crosshair, interact prompt and player state.
## Replaced by the real HUD in Phase 2.4.

@export var player_path: NodePath

var _player: Player

@onready var _prompt: Label = $Prompt
@onready var _info: Label = $Info


func _ready() -> void:
	_player = get_node_or_null(player_path) as Player
	_prompt.text = ""
	if _player:
		_player.interact_target_changed.connect(_on_interact_target_changed)


func _process(_delta: float) -> void:
	if _player:
		var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
		_info.text = "speed %.1f m/s   %s   %d fps\nWASD move · mouse look · Ctrl/C crouch · E interact · Esc free mouse" % [
			speed, "crouching" if _player.is_crouching else "standing", Engine.get_frames_per_second()]


func _on_interact_target_changed(_target: Node, prompt: String) -> void:
	_prompt.text = prompt
