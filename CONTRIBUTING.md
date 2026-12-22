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
| `journal` | Tab | Open the journal (clues, portrait, map) |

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
- **Doorways**: put a `SafeThreshold` (`scenes/doorway.tscn`) in each doorway. With `safe` on and `lamp_path` set to
  a hallway lamp, no statue steps into it while the lamp is on. Its `height` (2.4 m) also stops any statue taller than
  that, lit or not, so the tall figure never fits through ordinary doorways.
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
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_camera.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_doors_plates.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_mirrors.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_audio_cues.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_statue_kinds.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_journal.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_difficulty.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_school_layout.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_studio_tutorial.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_plaster_room.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_sculpture_hall.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_basement.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_prologue.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_finale.gd
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_story_text.gd
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_school_playthrough.gd
Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 60 --path . --script res://tests/test_finale_balance.gd
```

Run without `--headless` to also test mouse look. `test_phase1_done_when.gd` simulates six minutes of play with
two statues (a player who glances back every 3 to 4 s against one who never looks back) and takes about two minutes.

## Vertical slice (Phase 2)

`levels/vertical_slice.tscn` is the Phase 2 slice: the entrance hall, hallway and classroom. It is kept for its tests;
the game itself now starts in `levels/school.tscn` (see Phase 4 below).

- The scene is generated by `tools/build_vertical_slice.gd`. Re-run it after changing the layout, or edit the scene in
  the editor (then stop using the builder, since it overwrites the scene). The building shell is one `CSGCombiner3D`;
  props are `StaticBody3D` boxes in the `navigation_geometry` group so the navmesh routes around them.
- Story flow lives in `scripts/levels/vertical_slice.gd`:
  1. Inspecting Ann's `Portrait` (hall) sets the `story_started` flag, slams the front door and unlocks `ClassroomDoor`.
  2. Walking into the classroom (`Triggers/ClassroomEntry`) wakes `StatueWest`, which stands on the `Plate` in front
     of the teacher's desk. The classroom hunter cap is 1.
  3. Once no statue stands on the plate, the desk `Drawer` opens and the `Sketchbook` (`Clue`) can be taken.
  4. Taking it wakes both statues and lifts the cap to 2. Reaching `Triggers/SliceEnd` in the hallway shows the end panel.
- `TutorialBust` is a `Statue` of kind `BUST` on a plinth: it only turns to face Mai while unseen.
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

## Tools and systems (Phase 3)

Drop-in scenes live in `scenes/` and are generated by `tools/build_system_scenes.gd` (re-run it after changing one,
or stop using it for a scene you edit by hand): `door.tscn`, `pressure_plate.tscn`, `mirror.tscn`, `doorway.tscn`,
`room_checkpoint.tscn`, `trigger_area.tscn`, `map_room.tscn`. `levels/test_systems.tscn` (built by
`tools/build_test_systems.gd`) has one of each: a door, a plate-driven gate, three doorways, two mirrors, hidden
chalk writing and three statue types.

- **Camera** (`Head/Camera3D/PhotoCamera`, `PhotoCamera`, `player.get_photo_camera()`): right mouse takes a photo.
  Every awake statue with a sight point in the frame, within 15 m and with nothing in between, is locked for 6 s, even
  in total darkness. Shots come from `GameState` (3 per room on Normal) and refill at every `RoomCheckpoint` (the
  hallway lamps). The photo preview also shows anything on visual layer 20 (`PhotoCamera.PHOTO_ONLY_LAYER`), which the
  normal view hides: put hidden chalk writing or ghost details on that layer.
- **Doors** (`Door`): E opens or closes them when `player_can_use` is on. A closed door blocks Mai, statues and sight,
  and the navmesh is rebaked when it moves, so statues path around it. It will not close on anyone in the doorway.
- **Pressure plates** (`PressurePlate`): pressed while a statue stands on it. Set `door_path` and `mode`
  (`OPEN_WHILE_PRESSED` or `CLOSE_WHILE_PRESSED`) to drive a door, or listen to `pressed_changed`.
  A statue held in a doorway (looked at, or flashed) blocks the statues behind it.
- **Mirrors** (`Mirror`, group `mirror`): E turns them 45 degrees. A mirror faces its local -Z and sees 35 degrees
  either side, up to 10 m.
- **Statue kinds** (`statue.kind`):
  - `PRACTICE`: the standard statue (1.7 m).
  - `BUST`: 1.0 m, never moves, only turns to face Mai while unseen. Put it on a plinth.
  - `TALL`: 2.6 m, the same mesh scaled up. 0.6 m/s faster, its lock lasts two thirds as long (2 s on Normal), and
    it cannot pass doorways lower than itself.
  - `MIRROR_BOUND`: looking at it directly does nothing. It freezes only while a mirror is aimed at it or Mai sees it
    in a mirror, and moves again 0.5 s after that stops. The camera flash still locks it.
  Numbers live in the tuning resource (`tall_speed_bonus`, `tall_lock_scale`, `mirror_hold`, `flash_lock`, `flash_range`).
- **Audio cues**: each statue step plays `Scrape`, the lock warning plays `Creak`, and the player's `ThreatAudio`
  plays a heartbeat when an awake statue is within 8 m (faster as it closes in) and breathing within 2 m.
  Until the real sounds arrive (Phase 6.4), `PlaceholderSfx.get_sound(name)` generates stand-ins; assigning a real
  stream to the player node or export replaces them.
- **Journal** (`ui/journal.gd`, opened by Tab from the HUD, pauses the game): clues with Mai's notes, Ann's portrait
  parts (eyes, hands, face, signature for the four clues) and a hand-drawn map. Add a `MapRoom` (`scenes/map_room.tscn`)
  covering each room's floor with a `room_id`, `display_name` and, if it holds one, `clue_id`. Rooms are drawn once
  Mai walks in; rooms whose clue she has not found get a pencil circle.
- **Difficulty**: chosen in the main menu and saved in `user://settings.cfg`. It only changes the tuning preset.

## The school (Phase 4)

The main menu (Start, Difficulty, Quit) starts `levels/school.tscn`, generated by `tools/build_school.gd` (it reuses
the vertical slice builder's helpers). Story flow and unlocks live in `scripts/levels/school.gd`.

Layout, north = -Z: the entrance hall in the south opens onto a long hallway (the hub). Off it: the classroom and the
plaster room to the west, the main studio and the stairwell to the east. The stairwell has a ramp up to the
sculpture hall (2nd floor, y = 4.5) and a ramp down to the basement storeroom (y = -4.5, no light). Every doorway
has a hallway lamp and a `SafeThreshold`, so the hallway and stair landings are safe. Each room has a checkpoint in
the lit hallway or landing outside its door, and a `MapRoom` for the journal.

Unlock order:
1. Ann's portrait in the main studio starts the story: the front door slams and the classroom door unlocks.
2. Classroom: lure the statue off the plate in front of the teacher's desk. The drawer holds Ann's sketchbook (eyes)
   and the plaster room key (`KeyItem`, flag `plaster_key`).
3. The key opens the plaster room (`LockedDoor.key_flag`). Finding the class photo (hands) unchains the stair gate.
4. The third clue, Ms. Reyes's letter in the sculpture hall (face), rings the fire bell once and opens the basement.

`LockedDoor.open_flag` stores a flag when a door opens, and the door starts open after a restart if the flag is set.
`PhotoSecret` (a `Label3D` on the photo-only layer) is revealed when a photo catches it.

Main studio, first visit (4.2): while Mai draws, the two Dormant models behind the easel (`StudioNorth`,
`StudioSouth`) turn to face her. As soon as she looks away from the door, `DoorwayStatue` appears beside it, awake,
with a hint that a glance holds it. Once she is out in the hallway (`Triggers/StudioExit`) the studio statues go back
to Dormant and the `studio_tutorial_done` flag is set. If she restarts before that, the moment replays when she
returns to the easel (`Triggers/EaselArea`).

Plaster room (4.3): the practice model wakes when Mai walks in (`Triggers/PlasterEntry`). The class photo hangs above
the top shelf on the west wall, reached by the shelf ladder in the south-west corner. Statues cannot climb onto the
top shelf (too little headroom for their navmesh), so the danger is the climb and the way down. Starting up the ladder
(`Triggers/ClimbStart`) wakes the mirror-bound statue behind the partition; unwatched, it crosses the room and waits
at the foot of the ladder. Turning any of the three `Mirrors` toward its route pins it there for as long as the mirror
watches. The camera flash (6 s) is the way out if she climbed without setting a mirror. A photo of the wall under the
frame reveals "Ann" in chalk (`ChalkAnn`, a `PhotoSecret`, flag `plaster_chalk`).

Sculpture hall (4.4, 2nd floor): two tall figures (`TallSouth`, `TallNorth`) start in the south bay and wake when Mai
steps into the side corridor along the west wall (`Triggers/SculptureEntry`). The corridor's two doorways are normal
height, so the figures can never come in (their navmesh is carved there by `NoTallFigures*` obstacles, and the plain
`Doorways` thresholds stop anything taller than 2.4 m). The arch between the bays has a gate (`ArchDoor`, not usable by
hand) worked by `GateWinch` at the corridor's south end. Intended solution: wait there until both figures crowd the
south doorway, drop the gate, walk north through the corridor into the north bay and climb the stairs to the balcony,
where Ms. Reyes's letter lies on a lectern. The winch refuses to drop the gate on a figure standing under the arch.

Basement storeroom (4.5): Mai's flashlight dies at the door (`Triggers/BasementEntry`; `Flashlight.set_dead`), and
both practice models (`BasementWest`, `BasementEast`) wake. In the dark only the camera flash holds them, so each trip
down starts with a spare roll of film (+3 shots, `SPARE_FILM` in `school.gd`). The three `Fuses` (`FusePickup`) show
only in photos; once a photo catches one, it glints and can be picked up. All three in the `FuseBox` by the door
turn on the basement lamps (flag `basement_power`) and bring the flashlight back. The burned sign-in sheet on the desk
at the back can only be reached once the lights are on.

Main studio finale setup (4.6): once the sketchbook, class photo, letter and sign-in sheet are all found, the portrait
offers "Finish the portrait"; using it sets `finale_ready` and shows a placeholder end card until the drawing
finale arrives in Phase 5.

Balancing (4.7): `tests/test_school_playthrough.gd` plays the whole school on Normal from a new game to the finale
setup, three times, using each room's intended solution while glancing back every 3 to 4 s and flashing any statue
that gets within 2.6 m. It checks that every run finishes, with 0 to 2 restarts in each room. Its times are a
bot's walking time (about 2.5 to 3.5 minutes for the whole school), far below a person's, so the 30 to 45 minute
target still needs a human playtest.

## Finale and story (Phase 5)

Opening (5.1): Start plays `ui/prologue.tscn`, about 30 s of text cards over black (the review panel's verdict,
rain on the old school, the demolition notice), then loads the school. Space, Enter or a click moves on a card;
Esc skips it. In the hall Mai signs the after-hours ledger out of habit, and touching the portrait slams the door.

Drawing minigame (5.2): `ui/drawing.gd` (`DrawingMinigame`) is the canvas overlay. Hold the left mouse button and
trace the faint guide for Ann's eyes, hands and face; the pencil only moves about 4 guide points a second
(`INK_RATE`). While the canvas is up, `Statue.eyes_on_canvas` is true, so nothing counts as seen. Space looks up:
the canvas drops away, the mouse looks around and drawing pauses. Four practice models (`Statues/Finale*`) start
3 s after drawing begins; the studio lamps come on for the finale (`FinaleLight`, a light zone) so a look up holds
every model in view. Each finished part sets a `portrait_*` flag and slows the models (`FINALE_SPEEDS`), and a
restart resumes at the next part.

Signing and endings (5.3): after the face the pencil moves to the signature line, on Mai's name. Holding it over a
name for a second signs it. Ann's name gives the Seen ending: the statues turn to the portrait and bow, morning
light comes in, the front door opens and "Ann" is pencilled onto the memorial. Mai's name gives the Lifeless
ending: a new statue with her face stands at the easel. Both end with `ui/ending.gd`, the epilogue and credits,
then the main menu.

Story text (5.4): clue, ledger and memorial text follow the design doc. 18 optional notes (`Notes`, three per room)
are in `NOTES` in `tools/build_school.gd`.

Tuning (5.2): `tests/test_finale_balance.gd` draws at a steady pace and checks that looking up every 3 to 4 s
finishes the portrait without a restart (about 40 s, 11 look-ups), while never looking up gets Mai touched.
