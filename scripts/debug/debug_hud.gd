extends CanvasLayer
## Temporary HUD for test levels: crosshair, interact prompt, player, flashlight and statue state.
## Replaced by the real HUD in Phase 2.4.

@export var player_path: NodePath
@export var statue_path: NodePath ## Optional; all statues are listed anyway.

var _player: Player

@onready var _prompt: Label = $Prompt
@onready var _info: Label = $Info


func _ready() -> void:
	_player = get_node_or_null(player_path) as Player
	_prompt.text = ""
	if _player:
		_player.interact_target_changed.connect(_on_interact_target_changed)


func _process(_delta: float) -> void:
	if not _player:
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var lines: Array[String] = []
	var move := "jogging" if _player.is_jogging else ("crouching" if _player.is_crouching else "walking")
	lines.append("%s %.1f m/s   stamina %d%%   %d fps" % [move, speed, roundi(_player.stamina * 100.0), Engine.get_frames_per_second()])
	var light := _player.get_flashlight()
	var gs := get_node_or_null(^"/root/GameState")
	var touches := "touches %d/%d" % [gs.touch_count, gs.tuning.touches_before_restart] if gs else ""
	lines.append("flashlight %s   %s" % ["ON" if light and light.is_on else "off", touches])
	for statue in get_tree().get_nodes_in_group("statue"):
		if statue is Statue:
			lines.append("%s: %s%s" % [statue.name, Statue.State.keys()[statue.state].capitalize(), "  (seen)" if statue.is_seen else ""])
	lines.append("WASD move · Shift jog · Q quick turn · mouse look · Ctrl/C crouch · F flashlight · E interact · Esc free mouse")
	_info.text = "\n".join(lines)


func _on_interact_target_changed(_target: Node, prompt: String) -> void:
	_prompt.text = prompt
