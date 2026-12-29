extends Node2D

const Mine := preload("res://scripts/open_mine/mine_run.gd")
const MineWorld := preload("res://scripts/open_mine/mine_world.gd")
const VISUAL_SETTINGS := "mine-visual.cfg"
const MineHud := preload("res://scripts/open_mine/mine_hud.gd")
const MineSave := preload("res://scripts/open_mine/mine_save.gd")
const Slots := preload("res://scripts/rogue/rogue_save_slots.gd")
const Source := preload("res://scripts/rogue/rogue_source.gd")
const Settings := preload("res://scripts/save_store.gd")
const Audio := preload("res://scripts/audio_system.gd")
const STONE := preload("res://appearance_trial/feedback/yyyl/SE_Monster_StoneHit_02.wav")
const BASE := "res://expedition.tscn"
var db
var run: Mine
var player:
	get: return run.body
var store: MineSave
var slots := Slots.new()
var world_layer: MineWorld
var hud: MineHud
var audio_system
var stone := AudioStreamPlayer.new()
var crystal_beat := AudioStreamPlayer.new()
var beat_phase := 1.0
var last_crystal_beat := -INF
var mode := ""
var screen := "game"
var radar_mode := false
var pin := Vector2.INF
var pin_site := ""
var pin_echo := {}
var dash_request := false
var dash_ready := 0.0
var sound_ready := 0.0
var hud_clock := 0.0
var save_clock := 0.0
var full_atmosphere := true
var camera_motion: int = MineWorld.CameraFeedback.Mode.STANDARD
var display_save_failed := false
var dirty := false
var wait_for_release := false
var build_selected_segment := 0
var build_return_page := ""
var build_start := {}
var selected_job := ""
var exploration_site := ""
var reset_return_page := "pause"
var talent_return_page := ""
const MineP1 = preload("res://scripts/open_mine/mine_p1_run.gd")
const MineAct1 = preload("res://scripts/open_mine/mine_act1_run.gd")
const MineP3 = preload("res://scripts/open_mine/mine_p3_run.gd")
const MineP4 = preload("res://scripts/open_mine/mine_p4_run.gd")

var p1: MineP1:
	get: return run as MineP1
var act1: MineAct1:
	get: return run as MineAct1
var p3: MineP3:
	get: return run as MineP3
var p4: MineP4:
	get: return run as MineP4
var lift_act := 1
var sonar_voices: Array[AudioStreamPlayer] = []
var task_voice := AudioStreamPlayer.new()
var task_chimes := {}
var tactic_voice: AudioStreamPlayer
var tactic_action_voice: AudioStreamPlayer
var tactic_notes := {}

func _ready():
	TranslationServer.set_locale(slots.preferred_language())
	db = Source.new()
	db.language = "English" if slots.preferred_language() == "en" else "Chinese (simplified)"
	var gear_names := {}
	for id in ["nest", "shell", "lance", "pool"]:
		gear_names[id] = {"name":Mine.ITEMS[id]}
	db.set_gear_presentation(gear_names)
	update_window_title()
	ThemeDB.fallback_font = MineHud.UI.font()
	store = make_store(slots.active_slot)
	var saved := store.load_world()
	run = create_run(saved)
	if p1 != null:
		var settings := ConfigFile.new()
		if settings.load(slots.directory.path_join(VISUAL_SETTINGS)) == OK:
			full_atmosphere = settings.get_value("display", "atmosphere", "full") != "lean"
			var stored := MineWorld.CameraFeedback.SETTINGS.find(settings.get_value("display", "camera_motion", "standard"))
			if stored >= 0: camera_motion = stored
	world_layer = MineWorld.new()
	world_layer.game = self
	add_child(world_layer)
	world_layer.reset_for_run()
	world_layer.camera = run.pos
	world_layer.sync(0)
	var front := CanvasLayer.new()
	front.layer = 4
	add_child(front)
	hud = MineHud.new()
	front.add_child(hud)
	hud.setup(self)
	audio_system = Audio.new()
	add_child(audio_system)
	audio_system.setup(db,Settings.new(db,"",false))
	audio_system.change_music("game")
	add_child(stone)
	stone.stream = STONE
	stone.volume_db = -20
	crystal_beat.bus = audio_system.combat_bus
	add_child(crystal_beat)
	task_voice.bus = audio_system.combat_bus
	add_child(task_voice)
	if run.combat_overhaul:
		tactic_voice = AudioStreamPlayer.new()
		tactic_action_voice = AudioStreamPlayer.new()
		add_child(tactic_voice)
		add_child(tactic_action_voice)
		tactic_voice.bus = audio_system.combat_bus
		tactic_action_voice.bus = audio_system.combat_bus
		tactic_notes = {"lock":_sonar_note(1370.0), "fuse":_sonar_note(630.0), "rock":STONE, "blast":STONE,
			"fuse_tick":_tactic_note([960.0, 1570.0], .075), "shield_clang":_tactic_note([183.0, 402.0], .22),
			"focus_lock":_tactic_note([817.0, 1660.0], .10), "perfect_dodge":_tactic_note([784.0, 1175.0], .29)}
	for kind: String in ["accepted","progress","complete","victory"]:
		task_chimes[kind] = _task_chime(kind)
	run.task_feedback_started.connect(_play_task_chime)
	if p1 != null:
		for pitch in [218.0,1040.0,1170.0,1320.0,1440.0]:
			var voice := AudioStreamPlayer.new()
			voice.bus = audio_system.combat_bus
			voice.stream = _sonar_note(pitch)
			add_child(voice)
			sonar_voices.append(voice)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_quit)
	if not store.problem.is_empty(): show_page("save_error")
	elif p1 != null and saved.is_empty() and persist(): _announce_current_objective()

func create_run(data: Dictionary) -> Mine:
	var next: Mine
	if slots.mine_v11_p4: next = MineP4.new()
	elif slots.mine_v11_p3: next = MineP3.new()
	elif slots.mine_v11_p2: next = MineAct1.new()
	elif slots.mine_v11_p1: next = MineP1.new()
	else: next = Mine.new()
	next.combat_overhaul = slots.mine_combat_overhaul
	next.open_mine(db, data, slots.mine_v5_playtest, slots.mine_v5_m2, slots.mine_v5_m3)
	return next

func make_store(slot: int) -> MineSave:
	return slots.mine_store(slot)

func update_window_title():
	var title := "铁颚洞穴 · V5 矿区试玩" if slots.mine_v5_playtest else "铁颚洞穴 · 开放矿区"
	if slots.mine_v5_m2: title = "铁颚洞穴 · V5 M2 试玩"
	if slots.mine_v5_m3: title = "铁颚洞穴 · V5 M3 试玩"
	if slots.mine_v5_m4: title = "铁颚洞穴 · V5 矿区试玩"
	if slots.mine_v11_p1: title = "铁颚洞穴 · V11 P1 独立试玩"
	if slots.mine_v11_p2: title = "铁颚洞穴 · V11 P2 第一幕试玩"
	if slots.mine_v11_p3: title = "铁颚洞穴 · V11 P3 第一幕试玩"
	if slots.mine_v11_p4: title = "铁颚洞穴 · V11 P4 第二幕试玩"
	if slots.mine_combat_overhaul: title = "铁颚洞穴 · 矿区战斗改版 v2"
	get_window().title = tr(title)
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("document").title = get_window().title

func set_mine_language(locale: String):
	if mode != "pause" or TranslationServer.get_locale() == locale or not slots.save_language(locale): return
	TranslationServer.set_locale(locale)
	db.language = "English" if locale == ExpeditionText.ENGLISH else "Chinese (simplified)"
	update_window_title()
	run.refresh_announcement()
	var front := hud.get_parent()
	front.remove_child(hud)
	hud.queue_free()
	hud = MineHud.new()
	front.add_child(hud)
	hud.setup(self)
	show_page("pause")

func cycle_mine_atmosphere():
	_save_display_settings(not full_atmosphere, camera_motion)

func cycle_mine_camera():
	_save_display_settings(full_atmosphere, (camera_motion + 1) % MineWorld.CameraFeedback.SETTINGS.size())

func _save_display_settings(atmosphere_full: bool, motion: int):
	if mode != "pause" or p1 == null: return
	var settings := ConfigFile.new()
	var path := slots.directory.path_join(VISUAL_SETTINGS)
	settings.load(path)
	settings.set_value("display", "atmosphere", "full" if atmosphere_full else "lean")
	settings.set_value("display", "camera_motion", MineWorld.CameraFeedback.SETTINGS[motion])
	var temporary := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var result := DirAccess.make_dir_recursive_absolute(slots.directory)
	if result == OK: result = settings.save(temporary)
	if result == OK: result = DirAccess.rename_absolute(temporary, path)
	display_save_failed = result != OK
	if display_save_failed:
		if FileAccess.file_exists(temporary): DirAccess.remove_absolute(temporary)
	else:
		if full_atmosphere != atmosphere_full and world_layer.atmosphere != null:
			world_layer.atmosphere.set_quality(atmosphere_full)
		if camera_motion != motion: world_layer.feedback.clear_motion()
		full_atmosphere = atmosphere_full
		camera_motion = motion
	hud.refresh_display_settings()

func _physics_process(dt: float):
	if mode != "" or run == null: return
	var axis := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var aim := Vector2.ZERO
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): wait_for_release = false
	elif not wait_for_release:
		var target := world_layer.ground_from_screen(get_viewport().get_mouse_position())
		if run.pos.distance_to(target)>22:
			aim = run.pos.direction_to(target)
			if axis.is_zero_approx(): axis = aim
	step_mine(dt,axis,dash_request,aim)
	dash_request = false

func step_mine(dt: float, axis: Vector2, dash := false, aim := Vector2.ZERO):
	if mode != "": return
	if p1 != null:
		if not axis.is_zero_approx() or dash: p1.work.cancel()
		elif not p1.work.target.is_empty():
			aim = run.pos.direction_to(p1.work.target.pos)
			if not aim.is_zero_approx():
				run.facing = aim
				run.body.facing = aim
	var bites: int = run.cave.bite_serial
	var blast_dash := run.last_blast_dash
	var casts := int(run.metric.casts.get("core",0))
	var previous_kills: int = run.kills
	var previous_finds: int = run.buried_count
	var organs: int = run.body.parts.size()
	var before_hp: float = run.hp
	var before_stamina: float = p1.stamina if p1 != null else 0.0
	var ore: int = run.currency
	var cargo: int = run.exploration.carried if run.exploration != null else 0
	var ground_loot := run.loot.size()
	var ground_finds := run.finds.size()
	var receipt: Dictionary = run.receipt
	var defending: bool = run.jobs.active.get("stage","") == "defend"
	var case_layers: int = run.jobs.active.get("shells",0)
	run.tick(dt,axis,dash and run.elapsed >= (p1.dash_deadline if p1 != null else dash_ready),aim)
	_validate_echo_pin()
	if p1 == null and dash and run.elapsed >= dash_ready:
		dash_ready = run.elapsed + (run.chapter.dashed_cooldown() if run.chapter != null else .65)
	var moved_or_dug: bool = not axis.is_zero_approx() or dash or run.cave.bite_serial != bites
	var loadout_changed: bool = run.body.parts.size() != organs or not is_same(receipt, run.receipt)
	if moved_or_dug or loadout_changed or defending or run.jobs.active.get("shells",0) != case_layers or not run.enemies.is_empty() or not run.loot.is_empty() \
			or run.hp != before_hp or run.currency != ore or run.loot.size() != ground_loot or run.finds.size() != ground_finds:
		dirty = true
	if run.exploration != null and run.exploration.carried != cargo: dirty = true
	if run.combat_overhaul and p1 != null and p1.stamina != before_stamina: dirty = true
	audio_system.listener = run.pos
	if run.buried_count > previous_finds: audio_system.play(71, run.pos, .85)
	var blasted := run.last_blast_dash != blast_dash
	if run.cave.bite_serial != bites and (blasted or run.elapsed >= sound_ready):
		var pitch: float = [1.14, .84, 1.04, 1.24][run.cave.bite_stratum]
		if p1 != null: pitch *= lerpf(.68,1.09,p1.stamina_dig_mult())
		stone.pitch_scale = .76 if blasted else pitch + .035 * (run.cave.bite_serial % 3)
		stone.volume_db = -12.0 if blasted else -20.0
		stone.play()
		sound_ready = run.elapsed+.18
	elif run.kills > previous_kills: audio_system.play(13)
	elif int(run.metric.casts.get("core",0)) != casts: audio_system.play(8,run.pos,.62)
	if run.state == "dead":
		dirty = true
		if run.exploration != null:
			run.exploration.settle_death()
			if not persist(): return
		show_page("rescue")
		return
	if p1 != null:
		_play_p1_sounds()
		dirty = true
		_finish_work(p1.work.advance(dt))
		if not mode.is_empty(): return
		if p1.checkpoint_due and not persist(): return
	if p4 != null and p4.stage_id() == MineP4.Act2.IDS[3] and p4.chapter.milestones.has("act2_complete") and not p4.chapter.milestones.has("act2_result_seen"):
		show_page("act2_victory")
		return
	if p3 != null and p3.district == 3 and p3.chapter.milestones.has("act1_complete") and not p3.chapter.milestones.has("act1_result_seen"):
		show_page("act1_victory")
		return
	if run.chapter != null and run.chapter.milestones.has("queen") and not run.chapter.milestones.has("victory_seen"):
		dirty = true
		if persist(): show_page("conquest")
		return
	_update_crystal_heartbeat(dt)
	save_clock += dt
	if save_clock >= 5.0:
		save_clock = 0
		if dirty and not persist(): return
	hud_clock -= dt
	if hud_clock <= 0:
		hud.refresh()
		hud_clock = .12

func _update_crystal_heartbeat(dt: float):
	var interval := run.crystal_heartbeat_interval()
	if interval <= 0.0:
		beat_phase = 1.0
		if crystal_beat.playing: crystal_beat.stop()
		hud.set_crystal_pulse(-1.0)
		return
	# Integrate cycles so moving or turning never restarts a beat in progress.
	beat_phase += dt / interval
	if beat_phase >= 1.0:
		beat_phase = fmod(beat_phase, 1.0)
		last_crystal_beat = run.elapsed
		var settings: Dictionary = audio_system.save.state.settings
		crystal_beat.volume_linear = 0.65 * float(settings.volume) * float(settings.sfx)
		if crystal_beat.volume_linear > 0.0:
			if crystal_beat.stream == null: crystal_beat.stream = Audio.Sounds.crystal_heartbeat()
			crystal_beat.play()
	hud.set_crystal_pulse(Audio.Sounds.heartbeat_strength(run.elapsed - last_crystal_beat))

func _process(dt: float):
	if mode == "" and world_layer != null: world_layer.sync(minf(dt,.1))

func _input(event: InputEvent):
	if run != null and run.combat_actions != null and mode.is_empty() and run.state == "running":
		if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
			run.combat_actions.select_focus(world_layer.ground_from_screen(event.position), 68.0)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.keycode == KEY_SHIFT and event.pressed and not event.echo:
			run.combat_actions.select_focus(run.pos, 460.0)
			get_viewport().set_input_as_handled()
			return
	if p1 == null or not event is InputEventKey or event.keycode != KEY_F or event.echo: return
	if event.pressed and mode.is_empty():
		_finish_work(p1.work.begin())
	elif not event.pressed:
		var released := p1.work.release()
		if mode.is_empty(): _finish_work(released)
	elif mode in ["m2_dock", "m2_molt"] and not p1.work.wait_release:
		close_page()
	get_viewport().set_input_as_handled()

func _notification(what: int):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and p1 != null:
		p1.work.cancel(false)
		p1.work.held = false
		dash_request = false

func _finish_work(result: Dictionary):
	if result.is_empty(): return
	match result.kind:
		"dock", "molt":
			exploration_site = result.site.id
			show_page("m2_dock" if result.kind == "dock" else "m2_molt")
		"shaft": _travel_chapter()
		_: changed()

func _play_p1_sounds():
	for event: Dictionary in p1.sound_events:
		if event.kind == "echo": _play_sonar(event.index + 1)
		else: audio_system.play(70, event.pos, .38, .83)
	p1.sound_events.clear()
	if run.tactics == null or run.tactics.sounds.is_empty(): return
	for name: String in ["perfect_dodge", "focus_lock"]:
		if run.tactics.sounds.has(name):
			_play_tactic_note(tactic_action_voice, name, .29)
			break
	for name: String in ["lock", "blast", "rock", "shield_clang", "fuse_tick", "fuse"]:
		if run.tactics.sounds.has(name):
			_play_tactic_note(tactic_voice, name, .20)
			break
	run.tactics.sounds.clear()

func _play_tactic_note(voice: AudioStreamPlayer, name: String, strength: float):
	voice.stream = tactic_notes.get(name)
	if voice.stream == null: return
	voice.pitch_scale = .70 if name == "blast" else (.87 if name == "rock" else 1.0)
	var settings: Dictionary = audio_system.save.state.settings
	voice.volume_linear = strength * float(settings.volume) * float(settings.sfx)
	if voice.volume_linear > 0.0: voice.play()

func _tactic_note(pitches: Array[float], duration: float) -> AudioStreamWAV:
	var rate: int = Audio.Sounds.RATE
	var frames := roundi(rate * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for index in frames:
		var time := float(index) / rate
		var wave := 0.0
		for pitch in pitches:
			var phase := TAU * pitch * time
			wave += .39 * sin(phase) + .09 * sin(phase * 2.74) * exp(-24.0 * time)
		var envelope := smoothstep(0.0, .004, time) * (1.0 - time / duration) ** 2.6
		data.encode_s16(index * 2, roundi(32767.0 * wave * envelope))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream

func _play_sonar(index: int):
	var settings: Dictionary = audio_system.save.state.settings
	var voice := sonar_voices[index]
	voice.volume_linear = float(settings.volume) * float(settings.sfx) * (.49 if index == 0 else .33)
	if voice.volume_linear > 0.0: voice.play()

func _sonar_note(pitch: float) -> AudioStreamWAV:
	var rate: int = Audio.Sounds.RATE
	var duration := .30 if pitch < 300.0 else .19
	var count := roundi(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var phase := TAU * t * (pitch - 38.0 * t)
		var tone := .67 * sin(phase) + .19 * sin(phase * 2.02)
		var volume := smoothstep(0.0,.012,t) * (1.0 - t / duration) ** 3
		data.encode_s16(i * 2,roundi(32767.0 * tone * volume))
	return Audio.Sounds.stream(data,false)

func _play_task_chime(kind: String):
	var settings: Dictionary = audio_system.save.state.settings
	task_voice.stream = task_chimes[kind]
	task_voice.volume_linear = float(settings.volume) * float(settings.sfx) * (.52 if kind != "progress" else .32)
	if task_voice.volume_linear > 0.0: task_voice.play()

func _task_chime(kind: String) -> AudioStreamWAV:
	var pitches: Array = {"accepted":[440.0,587.3],"progress":[523.3],
		"complete":[392.0,523.3,659.3],"victory":[392.0,523.3,659.3,784.0]}[kind]
	var rate: int = Audio.Sounds.RATE
	var length := roundi(.25*rate)
	var spacing := roundi(.106*rate)
	var data := PackedByteArray()
	data.resize((length+spacing*(pitches.size()-1))*2)
	for index in pitches.size():
		var offset := index*spacing
		for frame in length:
			var time := float(frame)/rate
			var phase: float = time*TAU*pitches[index]
			var envelope := smoothstep(0.0,.009,time) * (1.0-time/.25)**2
			var sample := (sin(phase) + .20*sin(phase*2.0)) * envelope * 7500.0
			var byte := (offset+frame)*2
			data.encode_s16(byte,clampi(data.decode_s16(byte)+roundi(sample),-32768,32767))
	return Audio.Sounds.stream(data,false)

func _unhandled_key_input(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_ESCAPE:
			if mode in ["rescue","save_error"]: return
			if mode == "build": finish_building()
			elif mode == "talents": toggle_talents()
			elif mode in ["act1_lift","armory"]: show_page("m2_dock")
			elif mode == "mine_reset": show_page(reset_return_page)
			elif mode == "conquest": continue_conquest()
			elif mode == "act1_victory": acknowledge_act1()
			elif mode == "act2_victory": acknowledge_act2()
			elif mode == "act1_codex": show_page("act1_lift")
			elif mode == "": show_page("pause")
			else: close_page()
		KEY_TAB, KEY_M:
			if event.keycode == KEY_M and run.chapter != null: return
			if mode == "map": close_page()
			elif mode == "": show_page("map")
		KEY_E:
			if mode == "build": finish_building()
			else: show_build()
		KEY_K:
			if p1 == null: return
			toggle_talents()
		KEY_F:
			if mode in ["board","repair","jobs","m2_dock","m2_molt"]: close_page()
			elif mode == "": interact()
		KEY_G:
			if run.exploration != null: return
			if mode == "jobs": close_page()
			elif mode in ["","board","repair"]: open_jobs()
		KEY_T:
			if run.exploration != null: return
			if mode == "" and run.jobs.set_junction(): changed()
		KEY_R:
			if mode == "":
				if run.exploration != null:
					if run.exploration.scan():
						dirty = true
						if p1 != null: _play_sonar(0)
						else: audio_system.play(71, run.pos, .55)
						hud.refresh()
				elif run.toggle_crystal_detector(): changed()
		KEY_Q:
			if run.exploration != null: return
			if mode == "":
				if run.fit_acid(): changed()
				else: hud.refresh()
		KEY_SPACE:
			if mode == "": dash_request = true
		_: return
	get_viewport().set_input_as_handled()

func interact():
	if p1 != null:
		_finish_work(p1.work.begin())
		return
	if run.exploration != null:
		_interact_exploration()
		return
	if not run.jobs.action_label().is_empty():
		if run.jobs.active.stage != "reward" and run.jobs.interact():
			if not changed(): return
		if run.jobs.active.get("stage","") == "reward":
			var options: Array = run.jobs.spec().gear
			if options.size() == 1 and run.jobs.claim(options[0]): changed()
			else: open_jobs()
		else: hud.refresh()
		return
	var site := run.nearby_site()
	match site.get("kind",""):
		"camp","station":
			run._update_local_state()
			show_page("board" if run.at_board() else "repair")
		"shaft":
			var next := run.travel()
			if not next.is_empty():
				install_world(next)
				run.announce("已穿过吊井 · 原路可返回",3.5)
				changed()
		_:
			if run.open_cache(): changed()
			elif run.jobs.at_dispatch(): open_jobs()

func _interact_exploration():
	var site := run.nearby_site()
	if run.exploration.pack_is_nearest(site):
		if run.exploration.collect_pack(): changed()
	elif not site.is_empty():
		exploration_site = site.id
		match site.kind:
			"camp", "station":
				if run.chapter != null and run.chapter.encounters.deliver_cargo(site):
					changed()
					return
				if site.kind == "station" and not run.exploration.repaired(site.id):
					if run.restore_station() and not changed(): return
				show_page("m2_dock")
			"molt":
				show_page("m2_molt")
			"shaft":
				_travel_chapter()
			"drill":
				if run.chapter != null and run.chapter.encounters.start_drill(site): changed()
			"crystal":
				if run.chapter != null:
					if run.chapter.claim_crystal(site) or run.chapter.encounters.start_cargo(site): changed()

func _travel_chapter():
	var already_cleared: bool = act1 != null and act1.chapter.stage_cleared()
	var next := run.travel()
	if next.is_empty():
		if act1 != null and not already_cleared and act1.chapter.stage_cleared() and changed():
			show_page("act1_complete")
		return
	var completions: Array[Dictionary] = []
	if run.handoff.get("kind") == "complete" and run.elapsed - float(run.handoff.born) < Mine.TASK_NEXT_BEAT:
		completions.append(run.handoff)
	for notice: Dictionary in run.pending_handoffs:
		if notice.kind == "complete": completions.append(notice)
	install_world(next,completions)
	changed()

func open_act1_lift():
	if act1 == null or mode != "m2_dock" or not act1.at_camp(): return
	lift_act = act1.cave.spec.act
	show_page("act1_lift")

func set_lift_act(value: int):
	if p4 == null or mode != "act1_lift" or value not in [1,2]: return
	lift_act = value
	show_page("act1_lift")

func choose_act1_floor(index: int):
	if act1 == null or mode != "act1_lift": return
	var next := act1.select_floor(index)
	if next.is_empty(): return
	install_world(next)
	changed()

func choose_mutation():
	if p3 == null or mode != "act1_lift": return
	var next := p3.launch_mutation()
	if next.is_empty(): return
	install_world(next)
	changed()

func acknowledge_act1():
	if p3 == null or mode != "act1_victory": return
	p3.chapter.milestones.act1_result_seen = true
	if changed(): close_page()

func explore_after_victory():
	if p3 == null or mode != "act1_victory": return
	acknowledge_act1()
	if mode != "": return
	run.place_head(Vector2.ZERO,Vector2.RIGHT)
	world_layer.camera = run.pos
	world_layer.sync(0.0)
	exploration_site = "camp"
	lift_act = 2 if p4 != null else 1
	if changed(): show_page("act1_lift")

func acknowledge_act2():
	if p4 == null or mode != "act2_victory": return
	p4.chapter.milestones.act2_result_seen = true
	if changed(): close_page()

func return_after_act2():
	acknowledge_act2()
	if p4 == null or not mode.is_empty(): return
	run.place_head(Vector2.ZERO,Vector2.RIGHT)
	world_layer.camera = run.pos
	world_layer.sync(0.0)
	exploration_site = "camp"
	if changed(): show_page("m2_dock")

func open_armory():
	if p4 != null and mode == "m2_dock" and p4.at_camp() and p4.chapter.milestones.has("act2_armory"):
		show_page("armory")

func armory_action(action: String, index := 0):
	if mode != "armory" or p4 == null or not p4.can_use_armory(): return
	var next := {}
	match action:
		"form": next = p4.armory.change_form(p4,MineP4.FORMS[index])
		"load": next = p4.armory.apply_preset(p4,index)
		"save":
			if not p4.armory.store_preset(p4,index): return
		"stow":
			if not p4.armory.stow(p4,index): return
		"withdraw":
			if not p4.armory.withdraw(p4,index): return
	if action in ["form","load"]:
		if next.is_empty(): return
		install_world(next)
	if changed(): show_page("armory")

func continue_conquest():
	if mode != "conquest" or run.chapter == null: return
	run.chapter.milestones.victory_seen = true
	if changed(): close_page()

func exploration_action(key: String, arg: String = ""):
	if run.exploration == null: return
	if mode == "m2_molt" and key == "claim":
		if p1 != null: p1.committing_site = run.cave.site_by_id(exploration_site)
		var claimed := run.exploration.claim_molt(exploration_site, arg)
		if p1 != null: p1.committing_site = {}
		if claimed:
			if changed(): close_page()
		else: hud.show_page("m2_molt")
		return
	if mode != "m2_dock": return
	var done := false
	match key:
		"repair": done = run.restore_station()
		"mend": done = run.workshop("mend")
		"acid": done = run.exploration.learn_acid()
		"sonar": done = run.exploration.set_sonar(arg.to_int())
		"ride": done = run.ride()
		"buy":
			if run.chapter != null: done = run.chapter.buy(arg)
		"return_shaft":
			if run.chapter != null: _travel_chapter()
			return
	if not done or not changed(): return
	if key == "ride":
		world_layer.camera = run.pos
		world_layer.sync(0.0)
		close_page()
	else: show_page("m2_dock")

func open_jobs(id: String = ""):
	selected_job = id
	if selected_job.is_empty():
		selected_job = run.jobs.active.get("id","")
		if selected_job.is_empty():
			for candidate: String in run.jobs.list():
				if run.jobs.available(candidate):
					selected_job = candidate
					break
	if selected_job.is_empty(): selected_job = run.jobs.list()[0]
	show_page("jobs")

func job_action(verb: String, arg: String = ""):
	if mode != "jobs": return
	var ok := false
	match verb:
		"accept": ok = run.jobs.accept(arg)
		"claim": ok = run.jobs.claim(arg)
		"rewind": ok = run.jobs.restart_wire()
		"return": ok = run.jobs.return_job()
		"lift":
			ok = run.ride_freight()
			if ok:
				world_layer.camera = run.pos
				world_layer.sync(0)
	if ok and changed(): close_page()

func install_world(data: Dictionary, completions: Array[Dictionary] = []):
	run = create_run(data)
	run.task_feedback_started.connect(_play_task_chime)
	hud.mounts_until = -INF
	pin = Vector2.INF
	pin_site = ""
	pin_echo = {}
	dash_ready = 0
	sound_ready = 0
	beat_phase = 1.0
	world_layer.reset_for_run()
	world_layer.camera = run.pos
	world_layer.sync(0)
	close_page()
	if p1 == null: return
	if not completions.is_empty():
		for index in completions.size():
			var completion := completions[index]
			var followup: Dictionary = p1.chapter.lead() if index == completions.size()-1 else {}
			run.report_task("complete",completion.done,completion.reward,followup)
	elif not data.get("districts",{}).get(run.district,{}).has("terrain"):
		var arrival := run.handoff
		_announce_current_objective()
		if not arrival.is_empty() and not is_same(arrival,run.handoff): run.pending_handoffs.append(arrival)

func _announce_current_objective():
	var objective: Dictionary = p1.chapter.lead()
	if not p1.chapter.objective_position().is_finite(): return
	run.report_task("accepted",objective.title,objective.detail)
	hud.refresh()

func show_page(value: String):
	if p1 != null and not value.is_empty(): p1.work.cancel()
	var paused_pages := ["build","talents","armory"]
	if mode in paused_pages or value in paused_pages:
		run.state = "paused" if value in paused_pages else "running"
	mode = value
	dash_request = false
	hud.show_page(mode)
	if mode in ["act1_victory","act2_victory"]: _play_task_chime("victory")
	if mode.is_empty():
		_update_crystal_heartbeat(0.0)
	else:
		crystal_beat.stop()
		last_crystal_beat = -INF

func close_page():
	wait_for_release = true
	show_page("")
	hud.refresh()

func request_mine_reset():
	if mode not in ["pause", "save_error","conquest"]: return
	reset_return_page = mode
	show_page("mine_reset")

func restart_mine():
	if mode != "mine_reset": return
	if not store.reset_world():
		hud.reset_notice.text = tr(store.problem)
		if store.problem in [MineSave.UNREADABLE, MineSave.CONFLICT]:
			reset_return_page = "save_error"
		return
	dirty = false
	save_clock = 0
	hud_clock = 0
	selected_job = ""
	exploration_site = ""
	build_selected_segment = 0
	build_return_page = ""
	build_start = {}
	install_world({})
	if p1 != null: persist()

func learn_mine_talent(branch: int, index: int):
	if mode == "talents" and p1 != null and p1.learn_talent(branch, index):
		if changed(): hud.refresh_talents(branch, index)

func toggle_talents():
	if p1 == null: return
	if mode == "talents":
		if talent_return_page.is_empty(): close_page()
		else: show_page(talent_return_page)
	elif mode in ["","m2_dock","pause","map"]:
		talent_return_page = mode
		show_page("talents")

func wash_mine_talents():
	if mode == "talents" and p1 != null and p1.wash_talents():
		if changed(): hud.refresh_talents()

func show_build():
	if mode not in ["", "board", "repair", "pause","jobs","m2_dock"]: return
	build_return_page = mode
	build_start = assembly_loadout()
	show_page("build")

func assembly_loadout() -> Dictionary:
	var loadout := run.carry_loadout()
	loadout.auto_equip_finds = run.auto_equip_finds
	if run.uses_links() and p1 == null: loadout.link_preferences = run.link_preferences.keys()
	return loadout

func assembly_return_title() -> String:
	return tr("返回矿区") if build_return_page.is_empty() else tr("返回")

func change_fusion(id: String) -> bool:
	if mode != "build" or run.chapter == null: return false
	var okay := run.split_fusion(id) if id in Mine.Catalog.FUSED else run.fuse(id)
	if okay:
		dirty = true
		audio_system.play(70)
	return okay

func finish_building():
	if mode != "build": return
	if get_viewport().gui_is_dragging(): get_viewport().gui_cancel_drag()
	var refitted := assembly_loadout() != build_start
	if refitted: hud.mounts_until = run.elapsed + (5.0 if p1 != null else 4.0)
	dirty = dirty or refitted
	if dirty and not persist(): return
	if build_return_page.is_empty(): close_page()
	else: show_page(build_return_page)

func organ_status(part: Dictionary, pending: bool) -> Dictionary:
	if part.is_empty(): return {}
	var rank: int = part.rank if pending else part.fusion_level
	var max_hp: float = Mine.Body.organ_max_health(rank) if pending else part.max_hp
	if pending and p1 != null: max_hp *= 1.0 + .25 * p1.talents.rank("tough_links")
	var hp: float = max_hp * part.get("integrity", 1.0) if pending else part.hp
	var rank_format := "%d/%d 阶 · 弹型 %d" if run.m1_playtest else "%d/%d 级 · 弹型 %d"
	return {"durability":"%d/%d" % [ceili(hp), int(max_hp)], "tier":rank,
		"rank_text":tr(rank_format) % [rank, run.weapon_level_cap, Mine.Catalog.pattern_rank(run.weapon_combat_rank(rank))],
		"element":run.gear_name(part.id), "element_color":MineHud.GEAR.tint(part.id)}

func order(id: String):
	if mode == "board" and run.handle_order(id):
		if changed(): show_page("board")

func action(key: String):
	match key:
		"reload":
			var saved := store.load_world()
			if store.problem.is_empty():
				install_world(saved)
				dirty = false
				save_clock = 0.0
			else:
				show_page("save_error")
			return
		"retry":
			if persist(): close_page()
			return
		"rescue":
			if mode == "rescue": install_world(run.rescue())
		"repair":
			if not run.restore_station(): return
			show_page("board")
		"ride":
			if not run.ride(): return
			world_layer.reset_for_run()
			world_layer.camera = run.pos
			world_layer.sync(0)
			close_page()
		_:
			if not run.workshop(key): return
			show_page("board")
	changed()

func changed() -> bool:
	dirty = true
	run._update_local_state()
	_validate_echo_pin()
	hud.refresh()
	if mode.is_empty(): _update_crystal_heartbeat(0.0)
	if run.handoff.get("born",-INF) != run.elapsed: audio_system.play(73,run.pos,.7)
	return persist()

func _validate_echo_pin():
	if pin_echo.is_empty() or run.exploration.sonar_hit_live(pin_echo): return
	pin = Vector2.INF
	pin_echo = {}

func persist() -> bool:
	# Closing on the rescue screen must reopen at a viable station.
	var data := run.rescue() if run.state == "dead" else run.snapshot()
	if not store.write_world(data):
		show_page("save_error")
		return false
	if p1 != null: p1.checkpoint_due = false
	dirty = false
	return true

func leave_mine():
	if not dirty or persist(): leave_without_write()

func leave_without_write():
	get_tree().change_scene_to_file(BASE)

func _quit():
	if mode == "build": dirty = dirty or assembly_loadout() != build_start
	if mode == "save_error" or not dirty or persist(): get_tree().quit()

