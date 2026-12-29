extends Node2D
## 《铁颚洞穴 · 蜕壳录》重启版主入口控制器：串联标题、暗巢基地、单局战斗、技能试验场、音效合成与输入响应。

const SaveData = preload("res://scripts/reboot/reboot_save.gd")
const RunClass = preload("res://scripts/reboot/reboot_run.gd")
const Balance = preload("res://scripts/four_pillars/pillar_balance.gd")
const HuntBalance = preload("res://scripts/reboot/hunt/hunt_balance.gd")
const WorldClass = preload("res://scripts/reboot/reboot_world.gd")
const UiClass = preload("res://scripts/reboot/reboot_ui.gd")
const AudioSynth = preload("res://scripts/game_audio.gd")
const ROCK_CRACK = preload("res://assets/swarm180/sfx/crack.wav")
const SkillRange = preload("res://scripts/reboot/reboot_range.gd")
const RangePanel = preload("res://scripts/reboot/reboot_range_ui.gd")

const SFX_MAP := {
	"flame": 25, "fireball": 20, "pillar": 21, "jet": 52, "tide": 71, "bubble": 40,
	"lance": 70, "blade": 72, "cleave": 21, "arc": 50, "laser": 52,
	"spore": 40, "needle": 73, "swarm": 60, "pin": 22, "rock": 20,
	"dash": 30, "coil": 71, "sonar": 61, "gem": 70, "levelup": 71,
	"chest": 71, "kill": 8, "player_hit": 13, "boss_dash": 25,
}

signal bloom_changed(caption: String)

var save_data: SaveData
var run: RunClass
var world_view: WorldClass
var ui: UiClass
var screen := "title"
var bgm_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_cursor := 0
var chip_voice := 0
var pause_open := false
var range_panel: RangePanel
var hunt_panel
var hunt_camp
var survival_bgm := ""
var survival_guide

func _ready():
	if save_data == null:
		save_data = SaveData.new()
	world_view = WorldClass.new()
	world_view.name = "RebootWorld"
	world_view.game = self
	world_view.visible = false
	add_child(world_view)

	ui = UiClass.new()
	ui.name = "RebootUI"
	add_child(ui)
	ui.setup(self)
	UiClass.Folio.mount_print(self)

	_setup_audio()
	get_window().focus_entered.connect(_load_difficulty)
	get_window().focus_exited.connect(_pause_when_editing)
	if "--hunt-deep" in OS.get_cmdline_user_args():
		start_hunt(121)
	elif "--survival" in OS.get_cmdline_user_args():
		start_survival()
	elif "--hunt" in OS.get_cmdline_user_args():
		start_hunt()
	elif "--classic-survival" in OS.get_cmdline_user_args():
		start_chapter_1()
	elif "--skill-range" in OS.get_cmdline_user_args():
		show_skill_range(false)
	elif "--four-pillars" in OS.get_cmdline_user_args():
		start_chapter_1(0, false)
	else:
		show_title()

func _setup_audio():
	if DisplayServer.get_name() == "headless":
		return
	bgm_player = AudioStreamPlayer.new()
	bgm_player.volume_db = -14.0
	add_child(bgm_player)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		sfx_players.append(p)
	for cat in ["menu", "game", "boss"]:
		AudioSynth.ambience(cat)
	var warmed_codes := {}
	for k in SFX_MAP:
		var code := int(SFX_MAP[k])
		if not warmed_codes.has(code):
			warmed_codes[code] = true
			AudioSynth.effect(code, false)
	_play_bgm("menu")

func _play_bgm(category: String):
	if bgm_player == null:
		return
	var stream := AudioSynth.ambience(category)
	if bgm_player.stream != stream:
		bgm_player.stream = stream
		bgm_player.play()

func play_sfx(kind: String):
	if sfx_players.is_empty():
		return
	var p := sfx_players[sfx_cursor % sfx_players.size()]
	sfx_cursor += 1
	p.volume_db = -10.0
	if kind in ["rock_bite", "ore_bite"]:
		# 碎铜声更脆。交替音高不消耗战斗随机数，连续开采也不会改变掉落。
		p.stream = ROCK_CRACK
		p.volume_db = -6.0
		p.pitch_scale = (1.32 if kind == "ore_bite" else 1.02) * [0.96, 1.08, 0.91, 1.02, 1.13][chip_voice]
		chip_voice = (chip_voice + 1) % 5
	else:
		# 同一口通常掉落数块经验，叠响的拾取声会盖住岩石碎裂。
		if kind == "gem" and run != null and run.cave.chip_clock - run.cave.struck_at < 0.15:
			p.volume_db = -30.0
		p.stream = AudioSynth.effect(int(SFX_MAP.get(kind, 70)), false)
		p.pitch_scale = randf_range(0.92, 1.09)
	p.play()

func _clear_hunt():
	if is_instance_valid(survival_guide):
		survival_guide.close()
	survival_bgm = ""
	if is_instance_valid(hunt_panel):
		hunt_panel.hide()
		ui.root.remove_child(hunt_panel)
		hunt_panel.queue_free()
	hunt_panel = null

func show_title():
	_clear_hunt()
	screen = "title"
	range_panel = null
	pause_open = false
	run = null
	world_view.bind_run(null)
	ui.show_title()
	_play_bgm("menu")

func show_hub(upgrades_first := false):
	_clear_hunt()
	screen = "hub"
	pause_open = false
	run = null
	world_view.bind_run(null)
	ui.show_hub(upgrades_first)
	_play_bgm("menu")

func open_legacy_edition():
	get_tree().change_scene_to_file("res://expedition.tscn")

func _should_guard_range_spoilers(spoiler_guard: Variant) -> bool:
	if spoiler_guard is bool:
		return bool(spoiler_guard)
	if "--skill-range" in OS.get_cmdline_user_args():
		return false
	if get_tree() != null and get_tree().current_scene == self:
		return true
	return save_data != null and save_data.has_any_compendium_record()

func show_skill_range(spoiler_guard: Variant = null):
	_clear_hunt()
	screen = "range"
	pause_open = false
	var preview := SkillRange.new()
	preview.audio_callback = play_sfx
	run = preview
	world_view.bind_run(preview, Vector2(168, -30))
	if world_view.cave_light != null:
		world_view.cave_light.hide()
	ui.clear_modal()
	ui._clear(ui.comms_layer)
	ui.comms_queue.clear()
	ui.comms_blocking = false
	ui.hud_layer.visible = false
	ui.screen_layer.visible = true
	ui._clear(ui.screen_layer)
	range_panel = RangePanel.new()
	ui.screen_layer.add_child(range_panel)
	range_panel.setup(self, preview, _should_guard_range_spoilers(spoiler_guard))
	_play_bgm("game")

func has_external_profile() -> bool:
	return _uses_profiles() and FileAccess.file_exists(Balance.directory().path_join("active.json"))

func clear_external_profile() -> bool:
	var path := Balance.directory().path_join("active.json")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return not FileAccess.file_exists(path)

func build_difficulty_profile(diff_id: String = "") -> Dictionary:
	var diff_key := diff_id if not diff_id.is_empty() else (save_data.difficulty if save_data != null else "standard")
	var preset_name := save_data.difficulty_preset_name(diff_key) if save_data != null else "标准"
	var values := Balance.defaults()
	var presets: Dictionary = Balance.spec().get("presets", {})
	if presets.has(preset_name) and presets[preset_name] is Dictionary:
		values.global.merge(presets[preset_name], true)
	return {
		"name": preset_name,
		"values": values,
		"revision": 0,
		"error": false,
		"builtin": true,
		"difficulty": diff_key,
	}

func _sync_bite_rework(active_run):
	if active_run == null or active_run.centipede == null:
		return
	var cent = active_run.centipede
	var bite_rank := save_data.rank_of("bite") if save_data != null else int(cent.meta_bonuses.get("bite", 0))
	var unlocked_by_level: bool = int(active_run.level) >= 6
	cent.stats["can_break_hard_gate"] = unlocked_by_level
	if active_run.cave != null and not unlocked_by_level:
		active_run.cave.can_break_vault_gates = false
	if bite_rank > 0 and not bool(cent.stats.get("_bite_reworked", false)):
		cent.stats["_bite_reworked"] = true
		cent.stats["excavate_radius_mult"] = 1.0 + 0.18 * float(bite_rank)
		cent.stats["copper_bonus"] = float(cent.stats.get("copper_bonus", 1.0)) + 0.15 * float(bite_rank)
		cent.stats["xp_gain"] = float(cent.stats.get("xp_gain", 1.0)) + 0.08 * float(bite_rank)
		if active_run.cave != null:
			active_run.cave.bite_depth = 1.85 * (1.0 + 0.18 * float(bite_rank))
			active_run.cave.blast_upgrade = 2 + bite_rank

func _hunt_music(beat: String, _blocking: bool):
	if beat == "boss_ironjaw_intro":
		_play_bgm("boss")

func _hunt_result(_win: bool, _info: Dictionary):
	_play_bgm("menu")
	if hunt_panel != null:
		hunt_panel.tick(0.0)

func start_survival(starter := 17, stage := -1, seed_hint := 0, parts:=[]):
	var trial:=200+starter if stage>=0 else -1
	start_hunt(trial,seed_hint,true,stage,true,starter,parts)

func start_hunt(preset := -1, seed_hint := 0, timed := true, sample_stage := 3, arcade := false, starter := 0, parts:=[]):
	_clear_hunt()
	range_panel = null
	screen = "game"
	pause_open = false
	ui.clear_modal()
	ui.comms_queue.clear()
	ui.comms_blocking = false
	ui._clear(ui.comms_layer)
	var expedition = load("res://scripts/reboot/survival/arcade_run.gd" if arcade else "res://scripts/reboot/hunt/hunt_run.gd")
	if not arcade and hunt_camp == null:
		var use_save := DisplayServer.get_name() != "headless" and save_data.save_path == SaveData.DEFAULT_PATH
		hunt_camp = expedition.Camp.new(expedition.Camp.SAVE if use_save else "")
	var session = expedition.new()
	if arcade and sample_stage==6: session.trial_parts=parts.duplicate()
	run = session
	session.audio_callback = play_sfx
	session.dialogue_requested.connect(_hunt_music)
	session.run_finished.connect(_hunt_result)
	var profile := HuntBalance.profile(_uses_profiles())
	session.begin(null if arcade else hunt_camp,preset,seed_hint,profile,timed,sample_stage)
	if arcade: session.set_start(starter)
	if profile.error:
		session.hunt.priority(session,"猎器设置读取失败，已用标准难度",4.0)
	world_view.bind_run(session)
	ui.show_game_hud()
	ui.btn_body.text = "装备"
	hunt_panel = load("res://scripts/reboot/survival/arcade_overlay.gd" if arcade else "res://scripts/reboot/hunt/hunt_overlay.gd").new()
	ui.root.add_child(hunt_panel)
	hunt_panel.setup(self)
	_play_bgm("game")

func choose_hunt_weapon():
	start_hunt()
	hunt_panel.browsing = true

# 经典武器只从经典整备、对应结算和旧四柱入口开局。
func start_chapter_1(seed_hint: int = 0, timed := true):
	_clear_hunt()
	screen = "game"
	pause_open = false
	ui.clear_modal()
	ui.comms_queue.clear()
	ui.comms_blocking = false
	run = RunClass.new()
	run.audio_callback = Callable(self, "play_sfx")
	run.dialogue_requested.connect(_on_dialogue_requested)
	run.level_up_ready.connect(_on_level_up_ready)
	run.chest_ready.connect(_on_chest_ready)
	run.shop_ready.connect(_on_shop_ready)
	run.run_finished.connect(_on_run_finished)
	if "save_profile" in run:
		run.set("save_profile", save_data)
	var profile := build_difficulty_profile()
	var had_profile_error := false
	if has_external_profile():
		var external := Balance.read_active()
		if external.get("error", false):
			had_profile_error = true
		else:
			profile = external
	run.start(save_data, seed_hint, profile, false, timed)
	if "save_profile" in run:
		run.set("save_profile", save_data)
	_sync_bite_rework(run)
	if had_profile_error:
		run.announce("参数文件无效 · 已使用%s预设" % str(profile.name), 4.0)
	world_view.bind_run(run)
	ui.show_game_hud()
	_play_bgm("game")

# 单测、试招和用独立存档的展示场景都不碰玩家的难度文件或上局战报。
func _uses_profiles() -> bool:
	return not OS.get_environment("FOUR_PILLARS_LAB_DIR").is_empty() or (DisplayServer.get_name() != "headless" and save_data != null and save_data.save_path == SaveData.DEFAULT_PATH)

func _pause_when_editing():
	# 窗口失焦不主动弹出装备页。
	pass

func _load_difficulty(force := false):
	if screen != "game" or run == null or not run.active or not _uses_profiles():
		return
	if hunt_panel != null:
		var rules := HuntBalance.profile(true)
		if rules.error:
			run.hunt.priority(run,"猎器设置无效，保留本局参数",3.2)
			hunt_panel.note("猎器设置无效，保留本局参数")
		elif force or rules.revision != run.hunt.tide.revision:
			hunt_panel.r.reload_balance(rules)
			var msg := "已应用  "+str(rules.name)
			run.hunt.priority(run,msg,3.2)
			hunt_panel.note(msg)
			ui.update_hud(0.0)
		return
	if not has_external_profile():
		if force:
			var builtin := build_difficulty_profile()
			run.hunt.tide.reload(builtin, run)
			run.hunt.priority(run, "难度已同步  ·  " + str(builtin.name), 3.2)
			ui.update_hud(0.0)
		return
	var profile := Balance.read_active()
	if profile.error:
		run.hunt.priority(run, "参数文件无效 · 沿用本局设置")
	elif force or profile.revision != run.hunt.tide.revision:
		run.hunt.tide.reload(profile, run)
		run.hunt.priority(run, "难度已更新  ·  " + str(profile.name), 3.2)
		ui.update_hud(0.0)

func sync_pause_state():
	if run == null:
		return
	run.paused = ui.comms_blocking or not run.pending_choices.is_empty() or ui.modal_layer.get_child_count() > 0 or pause_open

func _on_dialogue_requested(beat_id: String, blocking: bool):
	if beat_id == "boss_ironjaw_intro":
		_play_bgm("boss")
	ui.enqueue_dialogue(beat_id, blocking)
	sync_pause_state()

func _on_level_up_ready(choices: Array):
	pause_open = false
	ui.show_level_choices(choices)
	sync_pause_state()

func _on_chest_ready(summary: Dictionary):
	pause_open = false
	ui.refresh_segment_strip()
	if summary.get("modal", true):
		ui.show_chest_modal(summary)
	sync_pause_state()

func _on_shop_ready(offers: Array):
	pause_open = false
	ui.show_shop_modal(offers)
	sync_pause_state()

func _on_run_finished(did_win: bool, summary: Dictionary):
	if _uses_profiles():
		run.hunt.tide.report(run, "通关" if did_win else "阵亡")
	screen = "result"
	pause_open = false
	ui.show_result(did_win, summary)
	_play_bgm("menu")

func pick_level_choice(index: int):
	if run == null:
		return
	if run.pick_level_choice(index):
		_sync_bite_rework(run)
		ui.refresh_segment_strip()
		ui.clear_modal()
		sync_pause_state()

func buy_shop_offer(index: int):
	if run == null:
		return
	if run.buy_shop_offer(index):
		ui.refresh_segment_strip()
		if not run.paused:
			ui.clear_modal()
		sync_pause_state()

func close_shop_modal():
	if run != null:
		run.close_shop()
	ui.clear_modal()
	sync_pause_state()

func close_modal():
	pause_open = false
	ui.clear_modal()
	sync_pause_state()

func open_pause():
	if is_instance_valid(survival_guide):
		return
	if hunt_panel != null:
		hunt_panel.open_bag()
		return
	if screen != "game" or run == null or not run.active:
		return
	if ui.comms_blocking or ui.modal_layer.get_child_count() > 0:
		return
	pause_open = true
	ui.show_pause_segments()
	sync_pause_state()

func close_pause():
	_load_difficulty()
	pause_open = false
	ui.refresh_segment_strip()
	ui.clear_modal()
	sync_pause_state()

func retreat_to_hub():
	if run != null and _uses_profiles():
		run.hunt.tide.report(run, "撤退")
	if run != null and run.copper_earned > 0:
		save_data.record_run("copper_pit", run.copper_earned, run.kills, run.survived_seconds(), run.level, false)
	show_hub(true)

func _process(delta: float):
	if is_instance_valid(survival_guide):
		return
	if screen == "range":
		var direction := _read_keyboard_intent()
		range_panel.advance(minf(delta, 0.05), direction)
		return
	if screen != "game" or run == null:
		return
	if run.survival != null and run.active:
		var wanted := "boss" if run.survival.has_boss() else "game"
		if wanted != survival_bgm:
			survival_bgm = wanted
			_play_bgm(wanted)
	var dt := minf(delta, 0.05)
	if hunt_panel != null:
		hunt_panel.r.aim = world_view.screen_to_world(get_viewport().get_mouse_position())
		run.step(dt, _read_keyboard_intent() if hunt_panel.wait_release else _read_movement_intent())
		world_view.sync(dt)
		hunt_panel.tick(dt)
		ui.update_hud(dt)
		return
	_sync_bite_rework(run)
	var intent := _read_movement_intent()
	run.step(dt, intent)
	world_view.sync(dt)
	ui.update_hud(dt)

func _read_keyboard_intent() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_UP): v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_DOWN): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_RIGHT): v.x += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v

func _read_movement_intent() -> Vector2:
	var kb := _read_keyboard_intent()
	if not kb.is_zero_approx():
		return kb
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and ui.modal_layer.get_child_count() == 0 and not ui.comms_blocking:
		var m := get_viewport().get_mouse_position()
		var center := world_view.world(run.centipede.head) if hunt_panel != null else get_viewport_rect().size * 0.5
		var delta := m - center
		if delta.length() > 26.0:
			return delta.normalized()
	return Vector2.ZERO

# 两个模式共用本次启动的显示偏好，正式界面隐藏开发热键后缀。
func _bloom_caption() -> String:
	return "光晕  %s" % WorldClass.Bloom.NAMES[world_view.bloom_mode]

func bind_bloom_button(button: Button):
	button.name = "BloomMode"
	button.text = _bloom_caption()
	button.tooltip_text = "切换战斗光晕档位，暂停时也能对比关、柔光和明亮三档。"
	bloom_changed.connect(button.set_text)

func cycle_bloom():
	world_view.set_bloom_mode(posmod(world_view.bloom_mode - 1, WorldClass.Bloom.NAMES.size()))
	bloom_changed.emit(_bloom_caption())

func open_survival_guide(which := "links"):
	if screen != "game" or run == null or run.survival == null or not run.active or is_instance_valid(survival_guide):
		return
	if hunt_panel != null and (run.hunting_starter() or hunt_panel.drag_active):
		return
	survival_guide = load("res://scripts/reboot/survival/arcade_guide.gd" if run.survival.arcade else "res://scripts/reboot/survival/survival_guide.gd").new()
	ui.root.add_child(survival_guide)
	survival_guide.setup(self,which)

func _unhandled_input(event: InputEvent):
	if is_instance_valid(survival_guide):
		get_viewport().set_input_as_handled()
		return
	if screen == "game" and run != null and run.survival != null and run.active and event is InputEventKey and event.pressed and not event.echo:
		var guide_key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if guide_key in [KEY_C,KEY_M] and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			open_survival_guide("map" if guide_key==KEY_M else "links")
			get_viewport().set_input_as_handled()
			return
	if hunt_panel != null:
		if hunt_panel.handle(event):
			get_viewport().set_input_as_handled()
		return
	if screen in ["game", "range"] and run != null and event is InputEventMouseButton and event.pressed:
		if run.paused or ui.comms_blocking or ui.modal_layer.get_child_count() > 0:
			return
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				run.trigger_active(world_view.screen_to_world(event.position))
				get_viewport().set_input_as_handled()
				return
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				run.cycle_active(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
				get_viewport().set_input_as_handled()
				return
	if screen in ["game", "range"] and event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_F5 and screen == "game":
			_load_difficulty(true)
			get_viewport().set_input_as_handled()
			return
		if code == KEY_B and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			cycle_bloom()
			get_viewport().set_input_as_handled()
			return
	if screen == "range":
		if range_panel.handle_input(event):
			get_viewport().set_input_as_handled()
		return
	if run == null or (screen != "game" and not (screen == "result" and ui.comms_blocking)):
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	if ui.comms_blocking:
		if key in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			ui.advance_dialogue()
			get_viewport().set_input_as_handled()
		return
	if not run.pending_choices.is_empty():
		if key == KEY_1: pick_level_choice(0); get_viewport().set_input_as_handled()
		elif key == KEY_2: pick_level_choice(1); get_viewport().set_input_as_handled()
		elif key == KEY_3: pick_level_choice(2); get_viewport().set_input_as_handled()
		return
	if ui.modal_layer.get_child_count() > 0:
		if pause_open and key in [KEY_E, KEY_ESCAPE]:
			close_pause()
			get_viewport().set_input_as_handled()
		elif not pause_open and key in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			close_modal()
			get_viewport().set_input_as_handled()
		return

	match key:
		KEY_SPACE:
			run.trigger_dash(_read_movement_intent())
		KEY_Q:
			run.trigger_coil()
		KEY_R:
			run.trigger_sonar()
		KEY_T:
			run.trigger_sonar(true)
		KEY_F:
			run.interact_nearby()
		KEY_E, KEY_ESCAPE:
			open_pause()
