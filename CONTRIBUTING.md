# Contributing to Hold The Pose

## Branches and pull requests

- `main` always opens and runs in Godot 4.8. Never commit straight to `main`.
- One feature branch per task, named `<area>/<short-name>`, for example
  `feature/flashlight`, `level/plaster-room`, `art/statue-poses`, `fix/statue-moves-when-seen`.
- Merge through a pull request. Someone else on the team reviews it and opens the project once before merging.
- Pull `main` before starting a branch, and often while working, to keep merges small.
- Avoid two people editing the same `.tscn` scene at once. Say in the team chat which scene you are editing.

## Folders

| Folder | What goes there |
| --- | --- |
| `scenes/` | Reusable object scenes: player, statue, door, clue, easel |
| `levels/` | Room and test level scenes (`entrance_hall.tscn`, `test_statue.tscn`) |
| `scripts/` | GDScript files; `scripts/autoload/` holds global singletons |
| `assets/models/` | 3D models (`.glb` preferred, `.blend` sources allowed) |
| `assets/textures/` | Textures (64 to 128 px, PS1 style) |
| `assets/audio/` | Sound effects and music (`.ogg` for music, `.wav` for short SFX) |
| `shaders/` | `.gdshader` files (PS1 post-process, dithering) |
| `ui/` | Menus, HUD scenes, fonts and UI themes |
| `tools/` | Editor/one-off helper scripts, not used in the game |

## Naming

- Files and folders: `snake_case` (`statue_basic.tscn`, `game_state.gd`, `plaster_wall_01.png`).
- Node names in scenes: `PascalCase` (`Player`, `FlashlightSpot`, `SightPoints`).
- One scene per reusable object, with its script next to it or in `scripts/` under the same name.
- GDScript: follow the [official style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html); use static types; tabs for indentation.
- Signals in past tense (`clue_found`), actions in input map in `snake_case`.

## Controls (input map)

| Action | Default binding | Used for |
| --- | --- | --- |
| `move_forward` / `move_back` / `move_left` / `move_right` | W / S / A / D | Walking |
| (mouse motion) | Mouse | Looking around (read `InputEventMouseMotion` in the player) |
| `crouch` | Left Ctrl or C | Crouching |
| `flashlight` | F | Toggle flashlight |
| `camera` | Right mouse | Take a photo / flash |
| `interact` | E | Doors, clues, easel |
| `look_up` | Space | Look up from the easel during drawing |
| `draw` | Left mouse | Trace guide lines in the drawing minigame |
| `pause` | Esc | Pause menu |
| `jog` | Shift | Jog (4.2 m/s, 4 s of stamina, refills in 6 s) |
| `quick_turn` | Q | Spin 180 degrees in 0.35 s to check behind |
| `journal` | Tab | Open the journal (Phase 3.3) |

## Physics layers (3D)

| # | Name | Put on it |
| --- | --- | --- |
| 1 | `player` | The player body |
| 2 | `statue` | Statue bodies (never blocks sight) |
| 3 | `world` | Walls, floors, props with collision |
| 4 | `interactable` | Doors, clues, easel (hit by the interact raycast) |
| 5 | `light_blocker` | Anything that blocks the flashlight and sight checks |

## Autoloads

- `GameState` (`scripts/autoload/game_state.gd`): difficulty and its `tuning`, portrait parts (clues) found, camera shots
  left, touch count, current checkpoint, deaths. Survives deaths and scene reloads.
- `AudioManager` (`scripts/autoload/audio_manager.gd`): music and non-positional one-shot sounds. Positional sounds use `AudioStreamPlayer3D` in their own scenes.

## Team roles

Fill in the names. Each person owns their area's branches and reviews, but anyone can help.

| Role | Owns | Member |
| --- | --- | --- |
| Programming | Player, statue AI, camera, systems (Phases 1 and 3) | _TBD_ |
| Level design | Graybox rooms, puzzles, balancing (Phases 2 and 4) | _TBD_ |
| 3D art | Statues, props, textures, PS1 shader look (Phase 6) | _TBD_ |
| Audio | SFX, ambience, music, audio cues (Phases 3 and 6) | _TBD_ |
| Story and UI | Clue text, intro and ending, menus, HUD (Phases 2 and 5) | _TBD_ |

## Player and interactables

- The player is `scenes/player.tscn` (`scripts/player/player.gd`, class `Player`). Drop it into any level.
- Anything the player can use (door, clue, easel) is a physics body or `Area3D` on the `interactable`
  layer with a method `interact(player)` and, optionally, an `interact_prompt` String for the HUD.
  See `scripts/interaction/test_interactable.gd`.
- The player emits `interact_target_changed(target, prompt)` when the crosshair target changes.
- `levels/test_player.tscn` tests movement (crouch tunnel, ramp, test button).
- The flashlight is `Head/Camera3D/Flashlight` (`Flashlight`, get it with `player.get_flashlight()`).
  35 degree cone, 12 m range, no battery. It flickers only when a statue is within 4 m, or when a script calls
  `flicker_burst()` for a story moment. Flicker is visual only.
- Q spins Mai 180 degrees (`quick_turn()`). Shift jogs while stamina lasts (`is_jogging`, `stamina`).

## Statues and light

The rules follow the game design document. All numbers live in a `StatueTuning` resource
(`scripts/statue/statue_tuning.gd`) with presets in `tuning/statue_tuning_easy.tres`, `_normal.tres` and `_hard.tres`.
`GameState.set_difficulty()` picks one; tune by editing the `.tres` files in the inspector, not the code.
`tools/make_tuning_presets.gd` rewrites the presets from the design doc values (it overwrites your edits).

- **Seen**: one of the statue's three `SightPoints` (head, chest, feet) is in the central 80% of the screen, a ray
  from the camera reaches it, and it is lit by the flashlight or a `LightZone`. Other statues never block the ray.
- **States** (`statue.state`): `DORMANT` until woken by `wake()` (clue pickups, scripted moments) or Mai jogging
  within 8 m; `HUNTING` stalks toward Mai in jumps every 0.4 s with a new pose each jump (2.4 m/s, 3.2 m/s beyond
  12 m), keeping 1.2 m from other statues; `LOCKED` after 0.25 s of being seen, holds 3.0 s even when unseen,
  refreshed by looking again, with dust and the `lock_warning` signal in the last 0.75 s; `STUNNED` for 4 s after a touch.
- **Hunter cap**: statues with the same `room_id` share a cap (2 on Normal). Extra ones wait Dormant and wake when a
  slot frees.
- **Safe doorways**: put a `SafeThreshold` Area3D (`scripts/statue/safe_threshold.gd`) with a `BoxShape3D` in each
  doorway that has a hallway lamp, and set `lamp_path`. Statues never step into it while the lamp is on.
- **Touch** at 1.0 m: the first touch knocks Mai back 3 m, cracks the screen edges and stuns the statue. A second
  touch within 30 s (2 touches on Normal) plays the death scare and restarts; clues stay in `GameState`.
- Signals for sound and effects: `stepped` (scrape, `Scrape` player), `lock_warning` (creak, `Creak` player),
  `state_changed`, `touched_player`.
- `DebugLabel` above each statue shows its state and "SEEN" in debug builds; it is hidden in release exports.
- `require_light` (on by default) can be turned off so being seen counts even in the dark.
- Levels need a `NavigationRegion3D`. `scripts/levels/runtime_navmesh_bake.gd` bakes it on load from colliders in
  the `navigation_geometry` group (see `levels/test_statue.tscn`).
- Room lamps: add an `Area3D` with `scripts/statue/light_zone.gd`, shape it to the lit floor area and set
  `light_path` to the lamp light. Turning `enabled` off also turns the light off.
- Walls block sight on the `world` layer; anything else that should block it goes on `light_blocker`.
- `levels/test_statue.tscn` is the statue test room: pillar, low wall, lamp and two awake statues.

## Tests

Run headless checks from the project folder:

```
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_player_controller.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_flashlight.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_visibility.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_states.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_touch_restart.gd
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_phase1_done_when.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_graybox.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_story.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_slice_checkpoints.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_hud_menus.gd
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_slice_playthrough.gd
```

Run without `--headless` to also test mouse look. `test_phase1_done_when.gd` simulates six minutes of play with
two statues (a player who glances back every 3 to 4 s against one who never looks back) and takes about two minutes.

## Vertical slice (Phase 2)

The game opens on `ui/main_menu.tscn` (Start, Quit). Start calls `GameState.new_game()` and loads
`levels/vertical_slice.tscn`: the entrance hall, hallway and classroom.

- The scene is generated by `tools/build_vertical_slice.gd`. Re-run it after changing the layout, or edit the scene in
  the editor (then stop using the builder, since it overwrites the scene). The building shell is one `CSGCombiner3D`;
  props are `StaticBody3D` boxes in the `navigation_geometry` group so the navmesh routes around them.
- Story flow lives in `scripts/levels/vertical_slice.gd`:
  1. Inspecting Ann's `Portrait` (hall) sets the `story_started` flag, slams the front door and unlocks `ClassroomDoor`.
  2. Walking into the classroom (`Triggers/ClassroomEntry`) wakes `StatueWest`, which stands on the `Plate` in front
     of the teacher's desk. The classroom hunter cap is 1.
  3. Once no statue stands on the plate, the desk `Drawer` opens and the `Sketchbook` (`Clue`) can be taken.
  4. Taking it wakes both statues and lifts the cap to 2. Reaching `Triggers/SliceEnd` in the hallway shows the end panel.
- `TutorialBust` is a `Statue` with `stationary` on: it only turns to face Mai while unseen.
- Each doorway has a hallway lamp and a `SafeThreshold`, so statues never follow Mai into the hallway.
- Reusable pieces: `Inspectable` (ledger, memorial, portrait), `Clue` (an `Inspectable` that stores a clue and journal
  entry in `GameState`), `PressurePlate`, `Drawer`, `LockedDoor` (`unlock()`, `open()`, `slam()`), `TriggerArea` and
  `RoomCheckpoint` (`scripts/levels/`).
- Room checkpoints: walking into a `RoomCheckpoint` saves its `Spawn` marker. A restart (second touch, or Restart room
  in the pause menu) reloads the scene, so statues return to their start poses; the level script puts Mai at the saved
  spawn and replays progress from `GameState` flags and clues. Clues stay found.
- The HUD (`ui/hud.tscn`, class `GameHUD`) shows the crosshair, interact prompt, `GameState.say()` messages and the
  inspect view (`GameState.inspect()`, pauses the game), plus the pause menu on Esc and the end panel. F3 toggles
  debug info.
- `Statue.set_room_cap(room_id, n)` sets a per-room hunter cap (never above the difficulty's `max_hunters`).
