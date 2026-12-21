class_name FuseBox
extends StaticBody3D
## The basement fuse box (Phase 4.5). E puts in every fuse Mai carries. With all of `fuse_flags` in,
## `powered` fires once and `power_flag` is set in GameState.

signal powered
signal fuse_added(count: int)

@export var fuse_flags: Array[StringName] = [&"fuse_a", &"fuse_b", &"fuse_c"]
@export var power_flag: StringName = &"basement_power"

var interact_prompt: String:
	get:
		if is_powered():
			return ""
		return "Put in the fuses (%d of %d)" % [inserted_count(), fuse_flags.size()]


func interact(_player: Node) -> void:
	var gs := get_node_or_null(^"/root/GameState")
	if gs == null or is_powered():
		return
	var added := 0
	for f in fuse_flags:
		if gs.has_flag(f) and not gs.has_flag(_slot(f)):
			gs.set_flag(_slot(f))
			added += 1
	if added == 0:
		gs.say("Three empty fuse slots. You need fuses.", 2.5)
		return
	fuse_added.emit(inserted_count())
	if inserted_count() == fuse_flags.size():
		gs.set_flag(power_flag)
		powered.emit()
	else:
		gs.say("%d of %d fuses in." % [inserted_count(), fuse_flags.size()], 2.5)


func inserted_count() -> int:
	var gs := get_node_or_null(^"/root/GameState")
	var n := 0
	for f in fuse_flags:
		if gs and gs.has_flag(_slot(f)):
			n += 1
	return n


func is_powered() -> bool:
	var gs := get_node_or_null(^"/root/GameState")
	return gs != null and gs.has_flag(power_flag)


func _slot(fuse: StringName) -> StringName:
	return StringName(String(fuse) + "_in")
