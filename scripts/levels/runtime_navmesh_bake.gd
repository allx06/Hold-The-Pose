extends NavigationRegion3D
## Bakes this region's navmesh when the level loads, from colliders in the "navigation_geometry" group.
## Handy for graybox and test levels that change often. Final rooms can bake in the editor instead
## (select the NavigationRegion3D, then Bake NavigationMesh) and turn `bake_on_ready` off.

@export var bake_on_ready := true


func _ready() -> void:
	if bake_on_ready:
		_bake.call_deferred()


func _bake() -> void:
	bake_navigation_mesh(false)
