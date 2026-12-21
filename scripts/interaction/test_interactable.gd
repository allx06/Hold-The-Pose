extends StaticBody3D
## Placeholder interactable for test levels: changes color each time it is used.
## Real doors, clues and the easel follow the same contract: `interact(player)` and `interact_prompt`.

@export var interact_prompt := "Press E to use"

var _uses := 0

@onready var _mesh: MeshInstance3D = $MeshInstance3D


func interact(_player: Node) -> void:
	_uses += 1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.from_hsv(fmod(_uses * 0.17, 1.0), 0.7, 0.9)
	_mesh.material_override = material
	print("%s used %d time(s)" % [name, _uses])
