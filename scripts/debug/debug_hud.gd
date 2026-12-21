extends CanvasLayer
## Temporary HUD for test levels: crosshair, interact prompt, player, flashlight and statue state.
## Replaced by the real HUD in Phase 2.4.

@export var player_path: NodePath
@export var statue_path: NodePath

var _player: Player
var _statue: Statue

@onready var _prompt: Label = $Prompt
@onready var _info: Label = $Info


func _ready() -> void:
	_player = get_node_or_null(player_path) as Player
	_statue = get_node_or_null(statue_path) as Statue
	_prompt.text = ""
	if _player:
		_player.interact_target_changed.connect(_on_interact_target_changed)


func _process(_delta: float) -> void:
	if not _player:
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var lines: Array[String] = []
	lines.append("speed %.1f m/s   %s   %d fps" % [speed, "crouching" if _player.is_crouching else "standing", Engine.get_frames_per_second()])
	var light := _player.get_flashlight()
	if light:
		var battery := "  battery %d%%" % roundi(light.charge * 100.0) if light.use_battery else ""
		lines.append("flashlight %s%s" % ["ON" if light.is_on else "off", battery])
	if _statue:
		lines.append("statue: %s  (seen %s, lit %s)" % [
			"FROZEN" if _statue.is_frozen else "FREE TO MOVE", _yes(_statue.is_seen), _yes(_statue.is_lit)])
	lines.append("WASD move · mouse look · Ctrl/C crouch · F flashlight · E interact · Esc free mouse")
	_info.text = "\n".join(lines)


func _yes(value: bool) -> String:
	return "yes" if value else "no"


func _on_interact_target_changed(_target: Node, prompt: String) -> void:
	_prompt.text = prompt
