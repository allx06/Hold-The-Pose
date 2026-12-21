class_name StatueTuning
extends Resource
## Every number that sets how hard the statues are, in one place.
## Presets: res://tuning/statue_tuning_easy.tres, _normal.tres (default) and _hard.tres.
## Values come from the tuning sheet in the game design document.

@export_group("Statue movement")
@export var unseen_speed := 2.4 ## m/s while hunting and unseen.
@export var catch_up_speed := 3.2 ## m/s when farther than catch_up_distance.
@export var catch_up_distance := 12.0
@export var stalk_step_interval := 0.4 ## Statues move in jumps this often, with a new pose each jump.
@export var spacing := 1.2 ## Statues keep at least this far apart.

@export_group("Glance lock")
@export var glance_needed := 0.25 ## Seconds seen (and lit) before a statue locks.
@export var glance_lock := 3.0 ## Seconds a statue holds its pose after being seen.
@export var lock_warning := 0.75 ## Dust and creak play in the last part of the lock.
@export_range(0.1, 1.0) var screen_center_fraction := 0.8 ## Part of the screen that counts as "looking at".

@export_group("Camera and statue types")
@export var flash_lock := 6.0 ## Seconds a camera flash locks every statue in the frame.
@export var flash_range := 15.0
@export var tall_speed_bonus := 0.6 ## Tall figure: 3.0 m/s on Normal.
@export var tall_lock_scale := 0.667 ## Tall figure: 2.0 s lock on Normal.
@export var mirror_hold := 0.5 ## Mirror-bound: stays frozen this long after a mirror stops seeing it.

@export_group("Waking")
@export var wake_jog_distance := 8.0 ## Jogging this close wakes a Dormant statue.
@export var max_hunters := 2 ## Awake statues allowed per room at once.

@export_group("Touch")
@export var touch_distance := 1.0
@export var touches_before_restart := 2
@export var touch_memory := 30.0 ## Seconds before the touch count resets.
@export var knockback_distance := 3.0
@export var stun_time := 4.0 ## A statue that touched Mai stays still this long.

@export_group("Player")
@export var walk_speed := 3.0
@export var jog_speed := 4.2
@export var stamina_seconds := 4.0
@export var stamina_refill_seconds := 6.0

@export_group("Warnings and camera")
@export var flicker_distance := 4.0
@export var camera_shots := 3 ## Per room (Phase 3.1).


## The tuning for the chosen difficulty (from the GameState autoload), or Normal when GameState is
## not running (tools and tests).
static func current(from: Node) -> StatueTuning:
	var gs: Node = from.get_node_or_null(^"/root/GameState") if from.is_inside_tree() else null
	if gs and gs.get("tuning") is StatueTuning:
		return gs.tuning
	return load("res://tuning/statue_tuning_normal.tres")
