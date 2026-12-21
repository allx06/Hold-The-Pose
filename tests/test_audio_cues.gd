extends SceneTree
## Headless check for Phase 3.4 (audio cues). Headless runs use a dummy audio driver, so this checks that
## each cue is triggered with a sound, not what it sounds like. Run:
## Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_audio_cues.gd

var _failures := 0
var player: Player

func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void: print("TIMEOUT"); quit(2))
	_run.call_deferred()

func _run() -> void:
	# Every placeholder sound is generated and non-empty.
	var all_ok := true
	for s in [&"scrape", &"creak", &"heartbeat", &"breath", &"shutter", &"click", &"slam", &"rattle", &"hit", &"sting", &"drawer"]:
		var wav := PlaceholderSfx.get_sound(s)
		all_ok = all_ok and wav != null and wav.data.size() > 1000 and wav.get_length() > 0.03
	_check(all_ok, "all 11 placeholder sounds generate")

	var level: Node = load("res://levels/test_statue.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	player = level.get_node("Player")
	player.set_physics_process(false)
	var statue: Statue = level.get_node("Statue")
	var statue2: Statue = level.get_node("Statue2")
	var threat: ThreatAudio = player.get_node("ThreatAudio")
	await _frames(5)
	statue2.state = Statue.State.DORMANT
	statue.state = Statue.State.DORMANT
	_check((statue.get_node("Scrape") as AudioStreamPlayer3D).stream != null and (statue.get_node("Creak") as AudioStreamPlayer3D).stream != null,
		"statues get scrape and creak sounds")

	# Heartbeat from 8 m, faster when closer; breath under 2 m. Dormant statues are silent.
	statue.set_physics_process(false)
	statue.global_position = player.global_position + Vector3(0, 0, -6)
	await _frames(3)
	_check(not threat.heartbeat_active, "a Dormant statue 6 m away: no heartbeat")
	statue.state = Statue.State.HUNTING
	statue.global_position = player.global_position + Vector3(0, 0, -10)
	await _frames(3)
	_check(not threat.heartbeat_active, "an awake statue 10 m away: no heartbeat")
	statue.global_position = player.global_position + Vector3(0, 0, -7)
	await create_timer(1.2).timeout
	var far_interval := threat.heartbeat_interval
	_check(threat.heartbeat_active and threat.beats >= 1, "within 8 m the heartbeat starts (%d beats)" % threat.beats)
	_check(not threat.breath_active, "no breath at 7 m")
	statue.global_position = player.global_position + Vector3(0, 0, -1.6)
	await create_timer(0.6).timeout
	_check(threat.heartbeat_interval < far_interval - 0.3, "closer means a faster heartbeat (%.2f s vs %.2f s)" % [threat.heartbeat_interval, far_interval])
	_check(threat.breath_active and threat.breaths >= 1, "within 2 m, Mai hears breathing")

	# A scrape plays on each step; a creak on the lock warning.
	statue.global_position = player.global_position + Vector3(0, 0, -6)
	player.rotation.y = PI
	var steps := [0]
	statue.stepped.connect(func() -> void: steps[0] += 1)
	statue.set_physics_process(true)
	var scrape := statue.get_node("Scrape") as AudioStreamPlayer3D
	var scraped := false
	for i in 60:
		await physics_frame
		scraped = scraped or scrape.playing
	_check(steps[0] >= 1 and scraped, "each stalking step plays a scrape (%d steps)" % steps[0])
	var warned := [false]
	statue.lock_warning.connect(func() -> void: warned[0] = true)
	statue._lock()
	var creak := statue.get_node("Creak") as AudioStreamPlayer3D
	var creaked := false
	statue.set_physics_process(true)
	player.rotation.y = PI
	for i in 200:
		await physics_frame
		creaked = creaked or creak.playing
		if warned[0] and creaked:
			break
	_check(warned[0] and creaked, "the lock warning plays a creak")

	print("\n%s: %d failure(s)" % ["OK" if _failures == 0 else "FAILED", _failures])
	quit(1 if _failures > 0 else 0)
