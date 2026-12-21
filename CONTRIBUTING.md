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
- Node names in scenes: `PascalCase` (`Player`, `FlashlightSpot`, `TouchArea`).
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

## Physics layers (3D)

| # | Name | Put on it |
| --- | --- | --- |
| 1 | `player` | The player body |
| 2 | `statue` | Statue bodies and touch areas |
| 3 | `world` | Walls, floors, props with collision |
| 4 | `interactable` | Doors, clues, easel (hit by the interact raycast) |
| 5 | `light_blocker` | Anything that blocks the flashlight and sight checks |

## Autoloads

- `GameState` (`scripts/autoload/game_state.gd`): clues found, film left, current checkpoint. Survives deaths and scene reloads.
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
  Battery is off by default (`use_battery`). It flickers when a node in the `statue` group is near.

## Statues and light

- `scenes/statue.tscn` (`Statue`) is frozen only while it is **seen and lit**: one of its `SightPoints`
  markers is in the camera view with nothing in between, and that point is in the flashlight beam or the
  statue stands in an enabled `LightZone`. Read `is_frozen` or listen to `frozen_changed`.
- While not frozen it walks to the player on the navmesh (`move_speed` 3.5 m/s, the player walks 3.0) and snaps
  to a new pose (`Mesh/Poses` children) each time it unfreezes. Touching the player while free kills them.
- `require_light` (on by default) is the plan's rule. Turn it off for a "weeping angel" rule: frozen whenever seen,
  even in the dark.
- Levels need a `NavigationRegion3D`. `scripts/levels/runtime_navmesh_bake.gd` bakes it on load from colliders in
  the `navigation_geometry` group (see `levels/test_statue.tscn`).
- On death the player plays a short scare, then `GameState.respawn()` reloads the scene. Clues and the death count
  stay in `GameState`. Room checkpoints come in Phase 2.3.
- Room lamps: add an `Area3D` with `scripts/statue/light_zone.gd`, shape it to the lit floor area and set
  `light_path` to the lamp light. Turning `enabled` off also turns the light off.
- Walls block sight on the `world` layer; anything else that should block it goes on `light_blocker`.
- `levels/test_statue.tscn` is the current main scene (pillar, low wall, lamp, one statue tinted blue when frozen
  and red when free).

## Tests

Run headless checks from the project folder:

```
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_player_controller.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_flashlight.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_visibility.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_movement.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_touch_restart.gd
```

Run without `--headless` to also test mouse look.
