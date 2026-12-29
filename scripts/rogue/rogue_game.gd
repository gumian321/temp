extends Node2D

const GOLD_UI := {"name": "金币", "icon": "gold_coin", "merchant": "商店", "symbol": "", "ink": Color("ffcc79")}

const Run = preload("res://scripts/rogue/rogue_run.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Source = preload("res://scripts/rogue/rogue_source.gd")
const World = preload("res://scripts/rogue/rogue_world.gd")
const UI = preload("res://scripts/game_ui.gd")
const Ink = preload("res://scripts/blue_ink.gd")
const Audio = preload("res://scripts/audio_system.gd")
const Controls = preload("res://scripts/input_system.gd")
const Home = preload("res://scripts/home_screen.gd")
const Guide = preload("res://scripts/field_guide.gd")
const Characters = preload("res://scripts/character_select.gd")
const BattleHUD = preload("res://scripts/battle_hud.gd")
const GroveDialogue = preload("res://scripts/rogue/rogue_grove_dialogue.gd")
const LootTray = preload("res://scripts/rogue/rogue_loot_hud.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const RangeHUD = preload("res://scripts/rogue/rogue_range_hud.gd")
const Radar = preload("res://scripts/tactical_radar.gd")
const Assembly = preload("res://scripts/build_chain_ui.gd")
const Rewards = preload("res://scripts/reward_choice.gd")
const Pause = preload("res://scripts/pause_screen.gd")
const Result = preload("res://scripts/result_screen.gd")
const Shop = preload("res://scripts/rogue/rogue_shop.gd")
const BaseProgress = preload("res://scripts/rogue/rogue_base_progress.gd")
const BaseUpgrades = preload("res://scripts/rogue/rogue_base_upgrades.gd")
const Deployment = preload("res://scripts/rogue/rogue_deployment.gd")
const SaveSlots = preload("res://scripts/rogue/rogue_save_slots.gd")
const SaveMenu = preload("res://scripts/rogue/rogue_save_menu.gd")

class SessionSettings extends "res://scripts/save_store.gd":
	func _init(source):
		super(source, "", false)
		state.roster_unlocked = ["centipede"]

	func save() -> bool:
		return true

var db
var save
var base_progress: BaseProgress
var save_slots: SaveSlots
var _currency_ui := GOLD_UI.duplicate()
var controls
var audio_system
var cursor_system
var world_layer
var tactical_radar
var ui: CanvasLayer
var panel: Control
var battle_hud
var grove_dialogue: GroveDialogue
var reward_ui
var build_ui
var fps_label: Label
var loot_tray: LootTray
var shop_prompt: Button
var coin_sound_left = 0.0
var near_full_tray = false
var combination_trial = false
var range_hud: RangeHUD
var range_mode = "link"
var range_preset = "chain_hunter"
var range_formation = "single"
var range_rank = 2
var range_linked = true
var range_head = false
var range_body = "centipede"
var range_barrage = false
var range_sample_started = 0.0
var range_damage_start = 0.0

var run
var player
var selected_mission = {"name": "铁颚洞穴"}
var screen = "home"
var radar_mode = false
var joy_ui = false
var build_selected_segment = 0
var build_return_screen = "game"
var build_sold_module = false
var reward_epoch = 0
var banish_mode = false
var dash_request = false
var weapon_mouse_blocked = false
var previous_kills = 0
var previous_casts = 0
var sound_clock = 0.0
var replacement_index = -1
var _saved_stage: Dictionary = {}
var _saved_loadout: Dictionary = {}
var _pending_stage: Dictionary = {}
var _base_refit_start: Dictionary = {}
var _entry_loadout: Dictionary = {}
var _banked_gold := -1

func _ready():
	save_slots = _create_save_slots()
	var locale := save_slots.preferred_language()
	db = Source.new()
	save = SessionSettings.new(db)
	_apply_language(locale)
	var progress = save_slots.open_slot(save_slots.active_slot)
	if progress == null:
		save_slots.active_slot = 1
		progress = save_slots.open_slot(1)
	_use_campaign_save(progress)
	controls = Controls.new(save)
	Ink.register_game_colors(db)
	ThemeDB.fallback_font = UI.theme().default_font
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(safe_shutdown)
	world_layer = _create_world_layer()
	world_layer.game = self
	add_child(world_layer)
	var radar_canvas = CanvasLayer.new()
	radar_canvas.layer = 1
	add_child(radar_canvas)
	tactical_radar = Radar.new()
	tactical_radar.game = self
	tactical_radar.cave_swarm = true
	radar_canvas.add_child(tactical_radar)
	audio_system = Audio.new()
	add_child(audio_system)
	audio_system.setup(db, save)
	cursor_system = preload("res://scripts/cursor_system.gd").new()
	add_child(cursor_system)
	cursor_system.setup(db)
	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)
	get_viewport().size_changed.connect(_resize)
	show_menu()
	if not save_slots.mine_v11 and "--rogue-autostart" in OS.get_cmdline_user_args(): begin_run()
	if OS.has_feature("review_build") and "--rogue-review-check" in OS.get_cmdline_user_args():
		var probe = preload("res://scripts/rogue/rogue_review_probe.gd").new()
		add_child(probe)
		probe.start(self)

func _create_save_slots() -> SaveSlots:
	return SaveSlots.new()

func _create_world_layer() -> Node2D:
	return World.new()

func set_screen(value: String):
	screen = value
	grove_dialogue = null
	range_hud = null
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	var fixed_layout = screen in ["home", "characters", "save_slots", "save_clear", "mine_clear", "mine_m2_start", "base_upgrade", "deployment", "options", "changelog", "build", "pause", "result", "chapter_clear", "trial", "replacement", "shop"]
	panel = UI.FittedCanvas.new() if fixed_layout else Control.new()
	if screen in ["build", "pause", "result", "chapter_clear"]: panel.bottom_inset = 34
	panel.theme = Ink.theme()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not fixed_layout: panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(panel)
	UI.Motion.mount.call_deferred(weakref(panel), screen)
	cursor_system.set_cursor(2 if screen == "game" else 1)
	tactical_radar.queue_redraw()

func show_menu():
	if not _leave_base_refit(): return
	if not _finish_expedition(): return
	run = null
	player = null
	_saved_stage = {}
	_pending_stage = {}
	combination_trial = false
	radar_mode = false
	audio_system.change_music("menu")
	set_screen("home")
	Home.build(self, true)
	if save_slots.mine_v11:
		world_layer.reset_for_run()
		return
	var has_loadout := not base_progress.current_loadout().is_empty()
	var base_upgrade = Guide.button(panel, ExpeditionText.text("基地强化"), Rect2(80, 582, 137 if has_loadout else 188, 55), show_base_upgrade, false, 22)
	base_upgrade.name = "BaseUpgrade"
	base_upgrade.tooltip_text = ExpeditionText.text("储备%s %d") % [campaign_currency_ui().name, base_progress.gold]
	var nest = Guide.button(panel, ExpeditionText.text("虫巢"), Rect2(226 if has_loadout else 290, 582, 116 if has_loadout else 188, 55), show_characters, false, 22)
	nest.name = "CharacterNest"
	nest.tooltip_text = ExpeditionText.text("选择出战角色 · 蜘蛛 %d 金币解锁") % BaseProgress.SPIDER_PRICE
	var loadout = Guide.button(panel, ExpeditionText.text("入关配装"), Rect2(352, 582, 126, 55), show_current_loadout, false, 22)
	loadout.name = "CurrentLoadout"
	loadout.visible = has_loadout
	var saves_button = Guide.button(panel, ExpeditionText.text("存档  ·  %d 号") % save_slots.active_slot,
		Rect2(80, 709, 398, 44), show_save_slots, false, 22)
	saves_button.name = "ManageSaves"
	var first_chapter_trial = Guide.button(panel, ExpeditionText.text("战役第一关试玩"),
		Rect2(80, 648, 398, 42), start_first_chapter_trial, false, 20)
	first_chapter_trial.name = "FirstChapterTrial"
	world_layer.reset_for_run()

func show_save_slots(clear_slot: int = 0, message: String = "", reset_mine: bool = false):
	if run != null or (clear_slot > 0 and not save_slots.has_slot(clear_slot)): return
	var destination := "mine_clear" if reset_mine else "save_clear"
	set_screen(destination if clear_slot > 0 else "save_slots")
	var page = SaveMenu.new()
	panel.add_child(page)
	page.setup(self, clear_slot, message, reset_mine)

func activate_save_slot(slot: int) -> bool:
	if screen != "save_slots" or run != null: return false
	var progress = save_slots.open_slot(slot)
	if progress == null or not progress.readable or not save_slots.select_slot(slot): return false
	_use_campaign_save(progress)
	return true

func clear_save_slot(slot: int) -> bool:
	if save_slots.mine_v11: return false
	if screen != "save_clear" or run != null: return false
	var progress = save_slots.open_slot(slot, false)
	if progress == null or not progress.clear_progress(): return false
	if slot == save_slots.active_slot: _use_campaign_save(progress)
	return true

func _use_campaign_save(progress: BaseProgress):
	base_progress = progress
	save.state.roster_unlocked = ["centipede", "spider"] if progress.spider_unlocked else ["centipede"]
	save.select_character(progress.selected_character)

func choose_campaign_character(id: String, purchase: bool = false) -> bool:
	if not base_progress.choose_character(id, purchase): return false
	_use_campaign_save(base_progress)
	return true

func show_base_upgrade():
	set_screen("base_upgrade")
	var upgrades = BaseUpgrades.new()
	panel.add_child(upgrades)
	upgrades.setup(self)

func show_missions():
	var preferred: int = run.stage if run != null else -1
	var intensity: int = run.campaign_intensity if run != null and not run.base_refit else -1
	if not _leave_base_refit() or not _finish_expedition(): return
	run = null
	player = null
	_show_deployment(preferred, intensity)

func _create_deployment() -> Deployment:
	return Deployment.new()

func _show_deployment(preferred_stage: int, preferred_intensity: int = -1):
	set_screen("deployment")
	var deployment = _create_deployment()
	deployment.name = "Deployment"
	panel.add_child(deployment)
	deployment.setup(self, preferred_stage, preferred_intensity)

func show_current_loadout(chapter: int = -1):
	if run != null and not run.base_refit: return
	var saved = base_progress.current_loadout().duplicate(true)
	var saved_stage = saved.get("armory_stage", saved.get("stage", base_progress.stage_checkpoint.get("stage", 0)))
	var selected: int = chapter if chapter >= 0 else clampi(int(saved_stage), 0, Boss.TITLES.size() - 1)
	var draft = _create_expedition_run()
	if not draft.prepare_base_refit(saved.get("character", base_progress.selected_character), db, base_progress, saved, selected):
		_show_save_error("StageSaveStatus", ExpeditionText.text("当前配装无法读取。"))
		return
	run = draft
	player = run.body
	_base_refit_start = {"saved": saved, "loadout": run.carry_loadout(), "gold": run.currency}
	build_return_screen = "home"
	build_selected_segment = 0
	_open_assembly()

func _save_base_refit() -> bool:
	var loadout: Dictionary = run.carry_loadout()
	var gold_change: int = run.currency - _base_refit_start.gold
	if loadout == _base_refit_start.loadout and gold_change == 0: return true
	if base_progress.save_base_refit(_base_refit_start.saved, loadout, gold_change):
		run.currency = base_progress.gold
		_base_refit_start = {"saved": base_progress.current_loadout().duplicate(true), "loadout": loadout, "gold": run.currency}
		return true
	if base_progress.current_loadout() != _base_refit_start.saved or base_progress.gold + gold_change < 0:
		_show_save_error("StageSaveStatus", ExpeditionText.text("基地存档有更新，请重载后再装配。"))
		if not panel.has_node("ReloadBaseLoadout"):
			var reload_button = Guide.button(panel, ExpeditionText.text("放弃改动并重载"), Rect2(1137, 850, 255, 38), show_current_loadout, false, 18)
			reload_button.name = "ReloadBaseLoadout"
	else:
		_show_save_error("StageSaveStatus", ExpeditionText.text("配装未能保存，请重试。"))
	return false

func _leave_base_refit() -> bool:
	if run == null or not run.base_refit: return true
	if not _save_base_refit(): return false
	run = null
	player = null
	_base_refit_start = {}
	return true

func show_characters():
	set_screen("characters")
	var nest = Characters.new()
	panel.add_child(nest)
	nest.setup(self, true)

func show_options():
	set_screen("options")
	Pause.build(self, true, true)

func _apply_language(locale: String):
	TranslationServer.set_locale(locale)
	db.language = "Chinese (simplified)" if locale == ExpeditionText.CHINESE else "English"
	save.state.settings.language = db.language
	selected_mission.name = db.ui("Ironjaw Depths", "铁颚洞穴")
	_currency_ui.name = ExpeditionText.text(GOLD_UI.name)
	_currency_ui.merchant = ExpeditionText.text(GOLD_UI.merchant)
	get_window().title = db.ui("Ironjaw Depths", "铁颚洞穴 · 蜈蚣远征")
	if OS.has_feature("web"):
		JavaScriptBridge.get_interface("document").title = get_window().title

func change_language(locale: String) -> bool:
	if screen not in ["options", "pause"]: return false
	if locale == TranslationServer.get_locale(): return true
	if not save_slots.save_language(locale): return false
	_apply_language(locale)
	if run != null: run.refresh_announcement()
	if screen == "pause": show_pause()
	else: show_options()
	var selected := panel.get_node("LanguageChinese" if locale == ExpeditionText.CHINESE else "LanguageEnglish")
	UI.focus_if_live.call_deferred(weakref(selected))
	return true

func show_changelog():
	set_screen("changelog")
	Guide.page(panel)
	Guide.label(panel, ExpeditionText.text("战地记录"), Rect2(80, 130, 700, 84), 52)
	Guide.rule(panel, Rect2(80, 226, 1280, 1))
	Guide.label(panel, ExpeditionText.text("铁颚洞穴"), Rect2(80, 266, 700, 48), 30)
	Guide.label(panel, ExpeditionText.text("靠近拾取体节，按 E 可接到尾部，或用同名件给指定武器升阶。%s也可用于强化。") % campaign_currency_ui().name,
		Rect2(80, 332, 1260, 38), 21)
	Guide.label(panel, ExpeditionText.text("方向键 / WASD 移动 · 朝岩壁挖矿 · 鼠标左键手动瞄准 · 空格冲刺"), Rect2(80, 394, 1260, 38), 21)
	Guide.label(panel, ExpeditionText.text("E 装备 · Tab 地图 · F 商店 · Esc 暂停"), Rect2(80, 444, 1260, 38), 21)
	Guide.button(panel, ExpeditionText.text("← 返回基地"), Rect2(80, 732, 250, 58), show_menu, true, 24)

func _create_expedition_run() -> Run:
	return Run.new()

func start_open_mine():
	if screen != "home": return
	if save_slots.mine_needs_start_confirmation(save_slots.active_slot):
		_offer_mine_start()
		return
	_enter_open_mine()

func _offer_mine_start():
	set_screen("mine_m2_start")
	Guide.page(panel)
	if save_slots.mine_v11_p2:
		SaveMenu.act1_start_prompt(panel,show_menu,_enter_open_mine.bind(true))
	else:
		SaveMenu.mine_start_prompt(panel,show_menu,_enter_open_mine.bind(true),save_slots.mine_v5_m4)

func _enter_open_mine(backup_legacy := false):
	var problem := ""
	if save_slots.mine_v11_p2 and not save_slots.mine_v11_p3 and not save_slots.mine_v11_p4 and not save_slots.mine_combat_overhaul:
		var store := save_slots.mine_store(save_slots.active_slot)
		if not FileAccess.file_exists(store.path):
			var sources := save_slots.act1_legacy_sources(save_slots.active_slot)
			if not backup_legacy and not sources.is_empty():
				_offer_mine_start()
				return
			var fresh := preload("res://scripts/open_mine/mine_act1_run.gd").new()
			fresh.open_mine(db)
			if backup_legacy: store.start_with_backups(fresh.snapshot(),sources)
			else: store.write_world(fresh.snapshot())
			problem = store.problem
	elif not save_slots.mine_v11 and (save_slots.mine_v5_m2 or save_slots.mine_v5_m3):
		problem = save_slots.prepare_v2_mine(save_slots.active_slot, backup_legacy)
	if not problem.is_empty():
		show_menu()
		Guide.label(panel, ExpeditionText.text(problem), Rect2(80,645,398,36), 19, Color("#ffad90"))
		return
	var scene: PackedScene = load("res://scripts/open_mine/open_mine.tscn")
	var mine = scene.instantiate()
	mine.slots = save_slots
	get_tree().change_scene_to_node(mine)

func start_first_chapter_trial():
	if not _leave_base_refit() or not _finish_expedition(): return
	var next_run := _create_expedition_run()
	next_run.chapter_trial = true
	if next_run.deploy(Time.get_ticks_usec(), "centipede", db, null, 0, 0, {}): enter_run(next_run)

func begin_run(chapter: int = 0, intensity: int = 0):
	if chapter == 0: _deploy_chapter(chapter, intensity, false)

func begin_replay(chapter: int, intensity: int):
	if chapter >= 0 and chapter <= base_progress.furthest_stage: _deploy_chapter(chapter, intensity, true)

func _deploy_chapter(chapter: int, intensity: int, replay: bool):
	if intensity not in range(Run.Balance.CAMPAIGN_INTENSITIES.size()): return
	if not _leave_base_refit() or not _finish_expedition(): return
	var next_run = _create_expedition_run()
	next_run.replaying_chapter = replay
	if not next_run.deploy(Time.get_ticks_usec(), str(save.state.selected_character), db, base_progress,
			chapter, intensity, base_progress.current_loadout()):
		_show_save_error("StageSaveStatus", ExpeditionText.text("当前配装无法读取，请检查远征存档。"))
		return
	enter_run(next_run)

func resume_expedition():
	var checkpoint: Dictionary = base_progress.stage_checkpoint
	var next_run = _create_expedition_run()
	if not next_run.restore_stage_entry(checkpoint, db, base_progress):
		_show_save_error("StageSaveStatus", ExpeditionText.text("关卡存档无法读取，可选择重新出击。"))
		return
	enter_run(next_run, false, checkpoint)

func start_barrage_preview():
	start_run(str(save.state.selected_character), 555, false)
	run.ground_loot = true
	for id in ["chain", "hunter", "pool", "nest", "haste", "critical", "mark", "swarm", "magnet", "vitality"]:
		run.equip_card(id, 4)
	run.elapsed = Boss.SCHEDULE[2]
	run.boss_index = 2
	run.next_elite = run.elapsed + 24.0
	run.level = 24
	run.next_xp = Run.Balance.experience_required(run.level)
	run.hp = run.max_hp
	run.announce("弹幕特效试玩 · 首领露出金色甲壳时集火", 5.0)
	show_game()

func show_combination_trials():
	set_screen("trial")
	Guide.page(panel)
	Guide.label(panel, ExpeditionText.text("体节组合试玩"), Rect2(80, 54, 950, 64), 44)
	var characters = [["centipede", ExpeditionText.text("蜈蚣")], ["spider", ExpeditionText.text("蜘蛛")]]
	for i in characters.size():
		var id: String = characters[i][0]
		var selected: bool = save.state.selected_character == id
		var title: String = characters[i][1] + (ExpeditionText.text(" · 已选") if selected else "")
		var body_button = Guide.button(panel, title, Rect2(1078 + i * 137, 102, 124, 48), select_trial_character.bind(id), selected, 18)
		body_button.name = "TrialBody_" + id
	var list = ScrollContainer.new()
	list.name = "TrialRecipes"
	list.position = Vector2(80, 175)
	list.size = Vector2(1280, 562)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	panel.add_child(list)
	var grid = Control.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.custom_minimum_size = Vector2(1255, ceili(float(Catalog.LINKS.size()) / 4.0) * 107)
	list.add_child(grid)
	var index = 0
	for key in Catalog.LINKS:
		var recipe: Dictionary = Catalog.LINKS[key]
		var at = Vector2(index % 4 * 315, floori(index / 4.0) * 107)
		var button = Guide.button(grid, ExpeditionText.text(recipe.title), Rect2(at, Vector2(292, 51)), start_combination_trial.bind(key), false, 21)
		button.name = "Trial_" + key
		db.bind_gear_text(button, &"tooltip_text", recipe.effect)
		var parts = Catalog.name_of(recipe.parts[0]) + " ＋ " + Catalog.name_of(recipe.parts[1])
		if recipe.has("fusion"): parts += "  →  " + Catalog.name_of(recipe.fusion)
		var part_names = Guide.label(grid, "", Rect2(at + Vector2(6, 59), Vector2(282, 26)), 16, Guide.MUTED)
		db.bind_gear_text(part_names, &"text", parts)
		index += 1
	Guide.button(panel, ExpeditionText.text("← 返回基地"), Rect2(80, 762, 244, 54), show_menu, false, 21)

func select_trial_character(id: String):
	if save.select_character(id): show_combination_trials()

func start_combination_trial(key: String, linked: bool = true):
	var recipe: Dictionary = Catalog.LINKS[key]
	range_mode = "link"
	range_preset = key
	range_rank = Catalog.PATTERN_LEVELS if recipe.has("fusion") else 2
	range_linked = linked
	range_head = key != "cleave_blade"
	range_barrage = false
	range_body = save.state.selected_character
	var trial = _create_expedition_run()
	trial.start(Run.SkillRange.SEED, range_body, true, db, true)
	trial.preview = true
	trial.gear_drops.clear()
	trial.set_training_loadout(range_preset, range_rank, range_formation, range_linked, range_head)
	spawn_link_trial_targets(trial)
	trial._rebuild_grid()
	enter_run(trial, true)

func spawn_link_trial_targets(trial):
	if range_preset in ["chain_hunter", "cleave_blade"]:
		var target = Vector2(84, -15) if range_preset == "cleave_blade" else Vector2(146, -15)
		trial.spawn_practice_target("elite", trial.clip_to_cave(Vector2.ZERO, target, 24.0), 3000.0)
		if range_preset == "cleave_blade":
			trial.spawn_practice_target("grunt", trial.clip_to_cave(Vector2.ZERO, Vector2(-125, 46), 15.0), 850.0)
		return
	for point in [Vector2(-128, -57), Vector2(-68, 99), Vector2(78, -54), Vector2(165, -18), Vector2(229, 58), Vector2(134, 112)]:
		trial.spawn_practice_target("grunt", trial.clip_to_cave(Vector2.ZERO, point, 15.0), 750.0)
	if range_preset == "hunter_nest":
		trial.spawn_practice_target("elite", trial.clip_to_cave(Vector2.ZERO, Vector2(196, -90), 24.0), 3000.0)

func start_skill_range():
	range_body = save.state.selected_character
	range_mode = "link"
	range_preset = "chain_hunter"
	range_formation = "single"
	range_rank = 2
	range_linked = true
	range_head = false
	range_barrage = false
	var practice = _create_expedition_run()
	practice.start(Run.SkillRange.SEED, range_body, true, db, true, true)
	practice.set_training_loadout(range_preset, range_rank, range_formation, range_linked, range_head, range_barrage)
	enter_run(practice)

func select_range_mode(mode: String):
	if range_mode == mode: return
	range_mode = mode
	range_barrage = false
	range_preset = {"skill": "chain", "link": "chain_hunter", "fusion": "storm_fused"}[mode]
	if mode == "fusion": range_rank = maxi(range_rank, Catalog.PATTERN_LEVELS)
	range_linked = true
	apply_skill_range()

func select_range_preset(id: String):
	range_preset = id
	range_barrage = false
	var previous_formation = range_formation
	if id in ["core", "shell_lance", "cleave_blade", "prism_orb"] and range_formation == "single": range_formation = "pack"
	if id in ["cleave", "cleave_blade"]: range_head = false
	range_linked = true
	apply_skill_range(false, previous_formation != range_formation)

func start_range_barrage():
	range_mode = "skill"
	range_preset = "core"
	range_rank = Catalog.MAX_LEVEL
	range_barrage = true
	if range_formation == "swarm": apply_skill_range()
	else: set_range_formation("pack")

func set_range_rank(rank: int):
	var minimum := Catalog.PATTERN_LEVELS if range_mode == "fusion" else 1
	if rank == range_rank or rank < minimum or rank > Catalog.MAX_LEVEL: return
	range_rank = rank
	apply_skill_range()

func set_range_formation(formation: String):
	range_formation = formation
	apply_skill_range(false, true)

func toggle_range_link():
	range_linked = not run.links.values().has(range_preset)
	apply_skill_range()

func toggle_range_head():
	range_head = not range_head
	apply_skill_range()

func toggle_range_body():
	range_body = "spider" if range_body == "centipede" else "centipede"
	apply_skill_range()

func apply_skill_range(recenter: bool = false, replace_targets: bool = false):
	var rank: int = range_rank
	var previous_cave = run.cave
	if player.character_id != range_body:
		var mounted_body = Run.Body.new(range_body, run.cave, db)
		mounted_body.head = player.head
		mounted_body.facing = player.facing
		mounted_body.history = run.cave.initial_trail(player.head, player.facing)
		mounted_body.sealed_x = player.sealed_x
		mounted_body.arena_center = player.arena_center
		mounted_body.arena_radius = player.arena_radius
		run.body = mounted_body
		player = mounted_body
	if recenter and run.training:
		player.arrive(run.cave)
		run.pos = player.head
		run.facing = player.facing
		run.dash_left = 0.0
	run.set_training_loadout(range_preset, rank, range_formation, range_linked, range_head, range_barrage, recenter or replace_targets)
	if run.cave != previous_cave: world_layer.reset_for_run()
	if recenter and combination_trial and run.stage == 0:
		run.enemies = run.enemies.filter(func(enemy): return not enemy.has("practice_anchor"))
		run.practice_respawns.clear()
		spawn_link_trial_targets(run)
		run._rebuild_grid()
	dash_request = false
	previous_kills = run.kills
	previous_casts = 0
	range_sample_started = run.elapsed
	range_damage_start = run.damage_done
	range_hud.refresh_controls()
	range_hud.reset_reading()
	world_layer.sync(0.0)
	update_source_hud()

func start_run(character: String, seed_value: int = -1, expedition: bool = false):
	save.select_character(character)
	var next_run = _create_expedition_run()
	next_run.start(Time.get_ticks_usec() if seed_value < 0 else seed_value,
		str(save.state.selected_character), true, db, expedition, false, base_progress)
	enter_run(next_run)

func enter_run(next_run, trial: bool = false, checkpoint: Dictionary = {}):
	run = next_run
	if run.has_campaign_goal():
		print("Ironjaw chapter=", run.stage + 1, " segments=", (run.body.parts.size() - 1), " resumed=", not checkpoint.is_empty())
	run.auto_equip_passives(false, false)
	player = run.body
	_saved_stage = base_progress.stage_checkpoint if checkpoint.is_empty() else checkpoint
	_saved_loadout = base_progress.current_loadout().duplicate(true)
	_banked_gold = -1
	_pending_stage = {}
	if checkpoint.is_empty() and run.has_campaign_goal() and not run.replaying_chapter and not run.chapter_trial and not trial:
		_queue_stage_entry()
	_entry_loadout = run.carry_loadout() if run.campaign_armory else {}
	radar_mode = false
	dash_request = false
	weapon_mouse_blocked = false
	build_selected_segment = 0
	replacement_index = -1
	banish_mode = false
	previous_kills = 0
	previous_casts = 0
	sound_clock = 0.0
	coin_sound_left = 0.0
	near_full_tray = false
	combination_trial = trial
	range_sample_started = run.elapsed
	range_damage_start = run.damage_done
	world_layer.reset_for_run()
	tactical_radar.reset_survey()
	tactical_radar.visible = not run.training
	audio_system.change_music("game")
	if run.state == "choice": show_rewards()
	else: show_game()

func show_game():
	if run == null: return
	if not _pending_stage.is_empty() and not _commit_stage_entry():
		show_pause()
		return
	run.state = "running"
	set_screen("game")
	loot_tray = null
	if run.ground_loot:
		loot_tray = LootTray.new()
	battle_hud = BattleHUD.new()
	panel.add_child(battle_hud)
	battle_hud.setup(self, true)
	UI.Motion.bind_button.call_deferred(weakref(battle_hud.build_button))
	if loot_tray != null:
		panel.add_child(loot_tray)
		loot_tray.z_index = 3
		loot_tray.setup(self)
		panel.resized.connect(layout_loot_tray)
		layout_loot_tray()
	shop_prompt = null
	if run.has_campaign_goal():
		var money := campaign_currency_ui()
		var width := 154 if not money.symbol.is_empty() else 86
		shop_prompt = Guide.button(panel, "", Rect2(0, 0, width, 38), show_shop, true, 17)
		shop_prompt.name = "OpenIronjawShop"
		shop_prompt.icon = UI.icon_texture(money.icon)
		shop_prompt.add_theme_constant_override("icon_max_width", 24)
		shop_prompt.add_theme_constant_override("h_separation", 5)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style = shop_prompt.get_theme_stylebox(state).duplicate()
			style.content_margin_left = 10
			style.content_margin_right = 10
			shop_prompt.add_theme_stylebox_override(state, style)
		shop_prompt.focus_mode = Control.FOCUS_NONE
		shop_prompt.tooltip_text = money.merchant
	fps_label = UI.label(panel, "", Vector2.ZERO, 14, UI.MUTED)
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.offset_left = -158
	fps_label.offset_right = -16
	fps_label.offset_top = -46
	fps_label.offset_bottom = -14
	if run.training or combination_trial:
		range_hud = RangeHUD.new()
		panel.add_child(range_hud)
		range_hud.setup(self)
		range_hud.fit(get_viewport_rect().size)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	update_source_hud()
	world_layer.sync(0)

func layout_loot_tray():
	if is_instance_valid(loot_tray):
		var available = battle_hud.skill_panel_rect().position.x - 28.0
		var fit = clampf(available / loot_tray.size.x, .52, 1.0)
		loot_tray.scale = Vector2.ONE * fit
		loot_tray.position = Vector2(16, panel.size.y - loot_tray.size.y * fit - 14)
		battle_hud.layout_hud()

func update_source_hud():
	if screen != "game" or not is_instance_valid(battle_hud): return
	battle_hud.refresh()
	battle_hud.visible = not radar_mode
	if is_instance_valid(range_hud):
		range_hud.visible = not radar_mode
		range_hud.refresh()
	if is_instance_valid(loot_tray) and run.ground_loot:
		loot_tray.visible = not radar_mode
		loot_tray.read_reserve(run.reserve, binding_label("build", "B"))
	if is_instance_valid(shop_prompt):
		var shop_at: Vector2 = run.shop_in_reach()
		shop_prompt.visible = not radar_mode and shop_at != Vector2.INF
		if shop_prompt.visible:
			var key: String = binding_label("shop", "X")
			var money := campaign_currency_ui()
			shop_prompt.text = key if money.symbol.is_empty() else "%s %s" % [money.merchant, key]
			shop_prompt.position = world_layer.world(shop_at) + Vector2(-43, -95)
	fps_label.visible = bool(save.state.settings.show_fps) and not radar_mode
	if fps_label.visible: fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func binding_label(action: String, controller_label: String) -> String:
	return controller_label if joy_ui else UI.key_label(int(save.state.settings.bindings.get(action, Controls.DEFAULTS[action])), db.language.begins_with("Chinese"))

func _process(dt: float):
	if run == null or screen != "game": return
	var axis: Vector2 = controls.movement(true)
	if axis.is_zero_approx():
		axis = Vector2(
			int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)),
			int(Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_UP)))
	var step = minf(dt, .1)
	var previous_stage: int = run.stage
	var previous_clear: Dictionary = run.stage_clear_report
	run.tick(step, axis, dash_request, primary_aim())
	dash_request = false
	var chapter_cleared: bool = not run.stage_clear_report.is_empty() and run.stage_clear_report != previous_clear
	if chapter_cleared and not run.chapter_trial:
		base_progress.record_stage_clear(run.stage_clear_report)
	if run.stage != previous_stage:
		world_layer.reset_for_run()
		tactical_radar.reset_survey()
		if run.has_campaign_goal():
			_queue_stage_entry()
			if not _commit_stage_entry():
				show_pause()
				return
	world_layer.sync(step)
	tactical_radar.queue_redraw()
	coin_sound_left = maxf(0.0, coin_sound_left - step)
	if run.coin_pickup > 0: _show_coin_gain(run.coin_pickup)
	if run.recovery_picked: audio_system.play(73, Vector2.ZERO, .94, .96)
	update_source_hud()
	update_gear_pickup_feedback()
	audio_system.listener = player.head
	if run.hatched_egg.is_finite(): audio_system.impact("cannon", run.hatched_egg, .55)
	if run.flagellum_snap_at.is_finite():
		audio_system.impact("gel_lash", run.flagellum_snap_at, .73 + run.pattern_rank("gel_lash") * .12)
	audio_system.change_music("game" if run.boss.is_empty() else "boss")
	sound_clock = maxf(0.0, sound_clock - step)
	var casts = 0
	for id in run.metric.casts:
		if id != "gel_lash": casts += int(run.metric.casts[id])
	if sound_clock <= 0:
		if run.kills > previous_kills: audio_system.play(13); sound_clock = .12
		elif casts > previous_casts: audio_system.play(41 if run.lv("chain") > 0 else 8); sound_clock = .16
	previous_kills = run.kills
	previous_casts = casts
	if chapter_cleared and run.state != "dead":
		show_result(true)
		return
	match run.state:
		"choice":
			banish_mode = false
			show_rewards()
			audio_system.play(72)
		"dead", "victory": show_result()
		"running":
			if not radar_mode and run.take_grove_dialogue():
				run.state = "paused"
				set_screen("grove_dialogue")
				grove_dialogue = GroveDialogue.new()
				panel.add_child(grove_dialogue)
				grove_dialogue.setup(self)

func campaign_currency_ui() -> Dictionary:
	return _currency_ui

func _run_currency_name() -> String:
	return campaign_currency_ui().name if run.uses_gold() else ExpeditionText.text("矿石")

func _show_coin_gain(amount: int):
	battle_hud.supplies.receive_coins(amount, world_layer.world(run.pos) - Vector2(0, 18.0) * world_layer.zoom)
	if coin_sound_left <= 0.0:
		audio_system.play(71, Vector2.ZERO, .67, 1.2)
		coin_sound_left = .18

func update_gear_pickup_feedback():
	if not run.ground_loot or not is_instance_valid(loot_tray): return
	if run.gear_pickup_blocked and not near_full_tray:
		loot_tray.blocked()
	near_full_tray = run.gear_pickup_blocked
	if run.picked_gear.is_empty(): return
	audio_system.play(71, Vector2.ZERO, 1.35)
	loot_tray.receive(run.picked_gear)

func primary_aim() -> Vector2:
	if radar_mode or weapon_mouse_blocked: return Vector2.ZERO
	var hovered = get_viewport().gui_get_hovered_control()
	if hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE: return Vector2.ZERO
	var stick: Vector2 = controls.joy_aim()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not stick.is_zero_approx(): return stick.normalized()
	return player.head.direction_to(world_layer.ground_from_screen(get_viewport().get_mouse_position())) if controls.shooting() else Vector2.ZERO

func _input(event: InputEvent):
	controls.observe(event)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion: joy_ui = true
	elif event is InputEventMouseMotion or event is InputEventKey: joy_ui = false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hovered = get_viewport().gui_get_hovered_control()
		weapon_mouse_blocked = event.pressed and (screen != "game" or (hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE))
	if event.is_echo(): return
	var key = event.physical_keycode if event is InputEventKey and event.pressed else 0
	if screen == "grove_dialogue":
		if grove_dialogue.handle_input(event, key): get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") or key == KEY_P:
		match screen:
			"game": show_pause()
			"pause": show_game()
			"build": finish_building()
			"shop": close_shop()
			"chapter_clear": continue_after_clear()
			"replacement": show_rewards()
			"rewards":
				if banish_mode: toggle_banish()
			"save_clear", "mine_clear": show_save_slots()
			"characters", "options", "changelog", "result", "trial", "base_upgrade", "deployment", "save_slots", "mine_m2_start": show_menu()
	elif event.is_action_pressed("shop") and (screen == "shop" or (screen == "game" and not radar_mode and run.shop_in_reach() != Vector2.INF)):
		if screen == "shop": close_shop()
		else: show_shop()
	elif event.is_action_pressed("build") and screen in ["game", "pause", "build", "rewards"]:
		if screen == "build": finish_building()
		else: show_build()
	elif event.is_action_pressed("radar") and screen == "game" and not run.training:
		_toggle_radar()
	elif event.is_action_pressed("character_skill") and screen == "game" and not radar_mode:
		dash_request = true
	elif screen == "game" and is_instance_valid(range_hud) and range_hud.visible and (key == KEY_0 or (key >= KEY_1 and key <= KEY_9)):
		set_range_rank(Catalog.MAX_LEVEL if key == KEY_0 else key - KEY_1 + 1)
	elif screen == "rewards" and key in [KEY_1, KEY_2, KEY_3, KEY_R, KEY_B, KEY_X]:
		match key:
			KEY_R: reroll()
			KEY_B: toggle_banish()
			KEY_X: skip_reward()
			_: pick(key - KEY_1)
	else: return
	get_viewport().set_input_as_handled()

func _toggle_radar() -> void:
	radar_mode = not radar_mode
	world_layer.sync(0)
	tactical_radar.queue_redraw()
	update_source_hud()

func show_shop():
	if screen != "game" or radar_mode or run.shop_in_reach() == Vector2.INF: return
	run.state = "paused"
	dash_request = false
	set_screen("shop")
	var storefront = Shop.new()
	panel.add_child(storefront)
	storefront.setup(self)

func close_shop():
	if screen == "shop": show_game()

func show_pause():
	if run == null: return
	run.state = "paused"
	radar_mode = false
	set_screen("pause")
	var restart := start_first_chapter_trial if run.chapter_trial else Callable()
	Pause.build(self, true, false, restart)
	if run.uses_gold() and not run.chapter_trial:
		Guide.label(panel, ExpeditionText.text("返回基地可带走已拾取的装备和金币。"),
			Rect2(82, 753, 663, 33), 18, Guide.MUTED)
	if not _pending_stage.is_empty():
		_show_save_error("StageSaveStatus", ExpeditionText.text("关卡存档失败，选择「继续战斗」重试。"))

func show_build():
	if run == null or screen not in ["game", "pause", "rewards"]: return
	if screen == "rewards" and run.choice_reason == Run.MYSTERY_DROP: return
	build_return_screen = screen
	build_sold_module = false
	banish_mode = false
	run.state = "paused"
	radar_mode = false
	_open_assembly()

func _open_assembly():
	run.auto_equip_passives()
	set_screen("build")
	build_ui = Assembly.new()
	panel.add_child(build_ui)
	build_ui.setup(self, true)

func assembly_return_title() -> String:
	match build_return_screen:
		"home": return ExpeditionText.text("← 返回基地")
		"rewards": return ExpeditionText.text("返回选牌 →")
		"pause": return ExpeditionText.text("返回休整 →")
		_: return ExpeditionText.text("继续战斗 →")

func finish_building():
	if screen != "build": return
	if run.base_refit:
		show_menu()
		return
	run.refresh_links()
	if (run.training or combination_trial) and range_mode == "link": range_linked = run.preview_disabled_link != range_preset
	match build_return_screen:
		"rewards":
			run.state = "choice"
			if build_sold_module: run.refresh_choices([], true)
			show_rewards()
		"pause": show_pause()
		_: show_game()

func sell_module(id: String, mount: int = -1) -> int:
	if screen != "build": return 0
	var value: int = run.sell_module(id, mount)
	if value > 0:
		build_sold_module = true
		if not run.base_refit: world_layer.sync(0)
		audio_system.play(70)
	return value

func change_fusion(id: String) -> bool:
	if screen != "build": return false
	var changed: bool = run.split_fusion(id) if id in Catalog.FUSED else run.fuse(id)
	if changed:
		build_sold_module = true
		if not run.base_refit: world_layer.sync(0)
		audio_system.play(70)
	return changed

func organ_status(part: Dictionary, pending: bool) -> Dictionary:
	var id: String = part.get("id", "")
	if Catalog.card(id).is_empty(): return {}
	var rank: int = int(part.rank) if pending else int(part.get("fusion_level", run.lv(id)))
	if run.campaign_armory and Catalog.card(id).kind == "passive":
		return {"passive": true, "pending": pending, "tier": rank}
	var max_hp: float = Run.Body.organ_max_health(rank) if pending else part.max_hp
	var hp: float = max_hp * part.get("integrity", 1.0) if pending else part.hp
	var status = {"durability": "%d/%d" % [ceili(clampf(hp, 0.0, max_hp)), int(max_hp)], "tier": rank}
	if part.get("borrowed", false): status.rank_prefix = ExpeditionText.text("借用")
	elif part.has("owned_rank"): status.rank_prefix = ExpeditionText.text("临时")
	if run.campaign_armory and Catalog.WEAPON_ELEMENTS.has(id):
		status.element = Catalog.element_caption(Catalog.WEAPON_ELEMENTS[id])
		status.element_color = Gear.tint(id)
	return status

func organ_details(part: Dictionary, pending: bool = false) -> Dictionary:
	var id = str(part.get("id", ""))
	if pending and Catalog.CONTRACTS.has(id):
		var info: Dictionary = Catalog.CONTRACTS[id]
		return {"title": ExpeditionText.text(info.name), "texture": UI.icon_texture("threat"), "role": ExpeditionText.text(info.role),
			"role_color": Catalog.COLORS[info.family], "condition": ExpeditionText.text("使用前可出售"), "description": ExpeditionText.text(info.text)}
	if pending and id == "split_pools":
		return {"title": run.gear_name(id), "texture": Gear.texture(db, id), "role": ExpeditionText.text("腐蚀囊改造"),
			"role_color": Catalog.COLORS.plague, "condition": ExpeditionText.text("装有腐蚀囊时可解锁"), "description": ExpeditionText.text("同时铺两口较小的潭。每口潭的伤害与腐蚀叠加速度降低。")}
	var info = Catalog.card(id)
	if info.is_empty(): return {}
	var family: String = info.family
	var rank: int = int(part.rank) if pending else int(part.get("fusion_level", run.lv(id)))
	var value: int = run.gear_sale_value(id, rank) if pending else run.sale_value(id)
	var health = "" if pending else ExpeditionText.text("耐久 %d / %d") % [ceili(part.hp), int(part.max_hp)]
	var condition = ExpeditionText.text("%d 阶 · 出售 +%d %s") % [rank, value, _run_currency_name()]
	if part.get("borrowed", false): condition = ExpeditionText.text("%d 阶 · 本关借用") % rank
	elif part.has("owned_rank"): condition = ExpeditionText.text("%d 阶 · 本关临时升阶") % rank
	var category = Gear.kind_label(id)
	if run.campaign_armory and Catalog.WEAPON_ELEMENTS.has(id): category = Catalog.element_caption(Catalog.WEAPON_ELEMENTS[id])
	return {"title": db.gear_name(id), "texture": Gear.texture(db, id),
		"role": "%s · %s" % [category, db.gear_wording(id, info.role)], "role_color": Gear.tint(id), "tier": rank,
		"condition": condition, "durability": health,
		"stats": ExpeditionText.text(Catalog.NAMES[family]), "description": db.gear_effect(id, rank, run.expedition)}

func show_rewards():
	if run == null or run.state != "choice": return
	radar_mode = false
	world_layer.sync(0)
	set_screen("rewards")
	reward_epoch += 1
	var mystery: bool = run.choice_reason == Run.MYSTERY_DROP
	var titles = {"opening": ExpeditionText.text("整备巢 · 选择起手体节"), "boss": ExpeditionText.text("首领恩赐"), "elite": ExpeditionText.text("精英战利品"),
		"outpost": ExpeditionText.text("前哨战利品"), "cache": ExpeditionText.text("清场战利品"), Run.MYSTERY_DROP: ExpeditionText.text("异变晶囊 · 三选一")}
	var title: String = titles.get(run.choice_reason, ExpeditionText.text("蜕变 · Lv.%d") % run.level)
	var hint = ExpeditionText.text("放逐一张牌，保留本次选择") if banish_mode else ExpeditionText.text("选择第一枚攻击器官")
	if not banish_mode and not run.build.is_empty():
		hint = ExpeditionText.text("相邻搭档 · 任一二阶即可联动") if run.expedition else ExpeditionText.text("同流派累计 2 / 4 / 6 阶激活联动")
	var price = ExpeditionText.text("%d 次") % run.rerolls if run.rerolls > 0 else "%d %s" % [run.reroll_price(), _run_currency_name()]
	var actions = [
		{"name": "RewardReroll", "title": ExpeditionText.text("重抽 [R] · ") + price, "enabled": run.can_reroll(), "press": reroll},
		{"name": "RewardBanish", "title": ExpeditionText.text("取消放逐 [B]") if banish_mode else ExpeditionText.text("放逐 [B] · %d") % run.banishes, "enabled": run.banishes > 0, "press": toggle_banish},
		{"name": "RewardSkip", "title": ExpeditionText.text("跳过 [X] · %d") % run.skips, "enabled": run.skips > 0 and run.choice_reason != "opening", "press": skip_reward},
		{"name": "RewardAssembly", "title": ExpeditionText.text("调整身体 [E]"), "enabled": true, "press": show_build}]
	var offers = []
	for i in run.choices.size(): offers.append(reward_card(i))
	var subtitle = "%s     ·     %s %d" % [hint, _run_currency_name(), run.available_currency()]
	if mystery:
		actions.clear()
		subtitle = ExpeditionText.text("背包已满 · 选中的体节留在脚边") if run.reserve.size() >= run.reserve_capacity() else ExpeditionText.text("选中的体节放入背包")
		if run.uses_gold() and run.auto_assembly_enabled and run.reserve.size() < run.reserve_capacity():
			subtitle = ExpeditionText.text("选中的体节进入待装栏 · 随后自动装配")
		if run.campaign_armory and run.choices.any(func(id): return Catalog.card(id).get("kind") == "passive"):
			subtitle = ExpeditionText.text("被动立即生效，不占背包 · 武器%s") % (ExpeditionText.text("背包已满时留在脚边") if run.reserve.size() >= run.reserve_capacity() else ExpeditionText.text("进入背包"))
		if run.mystery_source == Run.Ironjaw.FIRST_WEAPON_CACHE: title = ExpeditionText.text("前哨武器补给 · 三选一")
		if run.mystery_source == Run.HATCHERY_FIELD_KIT:
			title = ExpeditionText.text("孵化巢武器补给")
			if run.hatchery_third_weapon.is_empty(): subtitle = ExpeditionText.text("给第三个武器位选一件 · ") + subtitle
			elif run.choices.has(run.hatchery_third_weapon): subtitle = ExpeditionText.text("同名武器可用于升阶 · ") + subtitle
		if run.choices.any(func(id): return Catalog.CONTRACTS.has(id)):
			title = ExpeditionText.text("首领战利品 · 三选一")
			subtitle += ExpeditionText.text("   ·   契约选中后立即生效")
	reward_ui = Rewards.new()
	panel.add_child(reward_ui)
	reward_ui.setup(self, offers, reward_epoch, {"title": title, "subtitle": subtitle, "actions": actions})
	if mystery: reward_ui.reveal_mystery()

func reward_card(index: int) -> Dictionary:
	var id: String = run.choices[index]
	var contract = Catalog.CONTRACTS.has(id)
	var part = Catalog.card(id)
	var organ = not part.is_empty()
	var info: Dictionary = part if organ else Catalog.CONTRACTS.get(id, {"family": "neutral", "role": ExpeditionText.text("即时奖励")})
	var family: String = info.family
	var rank: int = run.lv(id)
	var next_rank: int = run.reward_rank(id)
	var guaranteed: bool = id == run.guaranteed_card
	var salvage = guaranteed and rank == Catalog.MAX_LEVEL
	var marker = ExpeditionText.text("同型保底") if guaranteed else (ExpeditionText.text("契约") if contract else "")
	var mystery: bool = run.choice_reason == Run.MYSTERY_DROP
	var summary = ExpeditionText.text("收益与代价") if contract else ExpeditionText.text("立即生效")
	if organ: summary = (ExpeditionText.text("新器官 · %d 阶") % next_rank) if rank == 0 else (ExpeditionText.text("%d 阶 → %d 阶") % [rank, next_rank])
	if salvage: summary = ExpeditionText.text("同型回收 · +%d %s") % [run.sale_value(id), _run_currency_name()]
	var description = ExpeditionText.text("该同型器官已满阶，回收可获得%s。") % _run_currency_name() if salvage else db.gear_effect(id, next_rank, run.expedition)
	var title = db.gear_name(id)
	if mystery:
		if organ:
			summary = ExpeditionText.text("1 阶体节 · 可叠放升阶") if rank > 0 else ExpeditionText.text("1 阶体节 · 待装")
			if run.campaign_armory and part.kind == "passive":
				summary = ExpeditionText.text("立即生效")
			description = db.gear_effect(id, 1, run.expedition)
		elif id == "ore" and run.uses_gold():
			title = ExpeditionText.text("晶囊存金") if campaign_currency_ui().symbol.is_empty() else ExpeditionText.text("晶囊美金")
			description = ExpeditionText.text("获得 %d %s") % [run.reroll_price(), _run_currency_name()]
		elif id == "feast":
			description += ExpeditionText.text("，并为每个相连体节回复 12 点耐久")
	if organ and run.expedition and not salvage:
		var partners = PackedStringArray()
		var roster: Array = run._first_stage_organs() if mystery and run.first_ironjaw_stage() else []
		for key in run.links_for_weapon(id):
			for other in Catalog.LINKS[key].parts:
				if other != id and (roster.is_empty() or other in roster): partners.append(db.gear_name(other))
		if not partners.is_empty(): description += ExpeditionText.text("\n搭档 · ") + " / ".join(partners)
		if run.requires_replacement(id): summary = ExpeditionText.text("换装 · %d 阶") % next_rank
	var texture: Texture2D = Gear.texture(db, id) if organ else UI.icon_texture("threat" if contract else "loot")
	var category: String = ExpeditionText.text(Catalog.NAMES[family])
	if run.campaign_armory and Catalog.WEAPON_ELEMENTS.has(id): category = Catalog.element_caption(Catalog.WEAPON_ELEMENTS[id])
	return {"index": index, "title": title, "description": description, "texture": texture,
		"color": Gear.tint(id) if organ else Catalog.COLORS[family], "family": category, "role": db.gear_wording(id, info.role),
		"marker": marker, "summary": summary,
		"disabled": banish_mode and (guaranteed or run.build.has(id) or not (organ or contract))}

func choose_reward(reward: Dictionary, token: int):
	if token == reward_epoch: pick(int(reward.index))

func pick(index: int):
	if screen != "rewards" or index < 0 or index >= run.choices.size(): return
	if is_instance_valid(reward_ui) and reward_ui.revealing: return
	if banish_mode:
		if run.banish(index):
			banish_mode = false
			show_rewards()
	else:
		if run.requires_replacement(run.choices[index]):
			replacement_index = index
			show_replacement()
			return
		var gold_reward = run.uses_gold() and run.choices[index] == "ore"
		if run.choose(index):
			if not gold_reward: audio_system.play(71)
			finish_reward()
			if gold_reward and screen == "game": _show_coin_gain(run.reroll_price())

func show_replacement():
	set_screen("replacement")
	Guide.page(panel)
	var target: String = run.choices[replacement_index]
	var title = Guide.label(panel, "", Rect2(84, 106, 1150, 70), 44)
	db.bind_gear_text(title, &"text", ExpeditionText.text("换装 ") + Catalog.name_of(target))
	Guide.label(panel, ExpeditionText.text("体节已装满。选一节出售，新体节会装到原位。"), Rect2(86, 196, 1150, 37), 22, Guide.MUTED)
	var currency_name := _run_currency_name()
	var list = ScrollContainer.new()
	list.name = "ReplacementList"
	list.position = Vector2(86, 258)
	list.size = Vector2(1268, 425)
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.follow_focus = true
	panel.add_child(list)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 15)
	grid.add_theme_constant_override("v_separation", 12)
	list.add_child(grid)
	for id in run.build:
		var link: String = run.links.get(id, "")
		var consequence = ExpeditionText.text("  ·  断开 ") + ExpeditionText.text(Catalog.LINKS[link].title) if not link.is_empty() else ""
		var button = Guide.button(grid, ExpeditionText.text("%s %d 阶  ·  +%d %s%s") % [Catalog.name_of(id), run.lv(id), run.sale_value(id), currency_name, consequence],
			Rect2(0, 0, 605, 65), confirm_replacement.bind(id), false, 21)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Replace_" + id
		db.bind_gear_text(button, &"text", button.text)
	Guide.button(panel, ExpeditionText.text("← 返回选牌"), Rect2(86, 704, 252, 58), show_rewards, false, 21)

func confirm_replacement(id: String):
	if screen == "replacement" and run.choose(replacement_index, id):
		replacement_index = -1
		audio_system.play(71)
		finish_reward()

func reroll():
	if screen == "rewards" and run.reroll(): show_rewards()

func toggle_banish():
	if screen != "rewards" or run.choice_reason == Run.MYSTERY_DROP or run.banishes <= 0: return
	banish_mode = not banish_mode
	show_rewards()

func skip_reward():
	if screen == "rewards" and run.skip(): finish_reward()

func finish_reward():
	if run.state == "victory": show_result()
	else: show_game()

func show_result(chapter_clear: bool = false):
	radar_mode = false
	set_screen("chapter_clear" if chapter_clear else "result")
	var won: bool = chapter_clear or run.state == "victory"
	var gold_run: bool = run.uses_gold()
	if gold_run and not chapter_clear: run.settle_pulled_coins()
	var rows = [{"title": ExpeditionText.text("抵达关卡"), "value": run.stage + 1} if gold_run else {"title": ExpeditionText.text("本局等级"), "value": run.level},
		{"title": ExpeditionText.text("击败首领"), "value": run.boss_kills},
		{"title": ExpeditionText.text("武器节数"), "value": (run.body.parts.size() - 1)}, {"title": ExpeditionText.text("已签订契约"), "value": run.contracts.size()}]
	var bank_gold: bool = gold_run and not chapter_clear and not run.chapter_trial
	var result = {"won": won, "grade": ExpeditionText.text("胜利") if won else ExpeditionText.text("结束"), "score": run.kills,
		"time": run.elapsed, "meta": _banked_gold if _banked_gold >= 0 else run.currency, "gold": gold_run, "bank_gold": bank_gold,
		"chapter_clear": chapter_clear, "replay": run.replaying_chapter, "chapter_trial": run.chapter_trial, "currency_ui": campaign_currency_ui()}
	var report: Dictionary = run.stage_clear_report
	if won and gold_run and report.get("stage", -1) == run.stage:
		rows = [{"title": ExpeditionText.text("击败关底首领"), "value": Run.Balance.CAMPAIGN_CLEAR_POINTS},
			{"title": ExpeditionText.text("通关用时"), "value": report.speed}, {"title": ExpeditionText.text("剩余生命  %d%%") % report.life_percent, "value": report.survival}]
		result.merge({"grade": Run.Balance.campaign_grade(report.score), "score": report.score, "time": report.time,
			"stage_title": ExpeditionText.text("第 %d 关 · %s") % [run.stage + 1, Run.Balance.campaign_intensity_title(run.campaign_intensity)], "ranked": true}, true)
	if bank_gold: result.banked = _finish_expedition()
	Result.build(self, rows, result)

func continue_after_clear():
	if screen != "chapter_clear": return
	if run.state == "choice":
		banish_mode = false
		show_rewards()
	else:
		show_game()

func _commit_stage_entry() -> bool:
	var update = {"loadout": run.carry_loadout(), "expected_loadout": _saved_loadout, "clear": run.stage_clear_report}
	if not base_progress.replace_stage_checkpoint(_saved_stage, _pending_stage, 0, update): return false
	_saved_stage = base_progress.stage_checkpoint
	_saved_loadout = base_progress.current_loadout().duplicate(true)
	_pending_stage = {}
	if run.campaign_armory: _entry_loadout = run.carry_loadout()
	return true

func _queue_stage_entry():
	_pending_stage = run.stage_entry_checkpoint()
	_pending_stage["id"] = "%d:%d" % [OS.get_process_id(), Time.get_ticks_usec()]

func _finish_expedition() -> bool:
	if run == null or run.chapter_trial or not run.uses_gold(): return true
	if run.base_refit: return _save_base_refit()
	if _banked_gold >= 0: return true
	if not _pending_stage.is_empty() and not _commit_stage_entry():
		_show_save_error("StageSaveStatus", ExpeditionText.text("远征存档更新失败，请重试。"))
		return false
	run.settle_pulled_coins()
	var defeated: bool = run.state in ["dead", "defeat"]
	var terminal: bool = defeated or run.state == "victory"
	var gear: Dictionary = _entry_loadout.duplicate(true) if defeated and not run.stage_cleared else run.carry_loadout()
	var checkpoint := _saved_stage.duplicate(true)
	if terminal and not run.replaying_chapter:
		checkpoint = {}
	elif not checkpoint.is_empty():
		gear.armory_stage = checkpoint.stage
		checkpoint.merge(gear, true)
		checkpoint.id = "%d:%d" % [OS.get_process_id(), Time.get_ticks_usec()]
		if not run.replaying_chapter:
			checkpoint.currency = 0
			checkpoint.contracts = run.contracts.keys()
	var update = {"loadout": gear, "expected_loadout": _saved_loadout, "clear": run.stage_clear_report}
	if base_progress.replace_stage_checkpoint(_saved_stage, checkpoint, run.currency, update):
		_banked_gold = run.currency
		run.currency = 0
		return true
	_show_save_error("StageSaveStatus", ExpeditionText.text("远征存档更新失败，请重试。"))
	return false

func _show_save_error(node_name: String, message: String):
	var status = panel.find_child(node_name, true, false)
	if status == null:
		status = Guide.label(panel, "", Rect2(82, 850, 1260, 31), 18, Color("ffad90"))
		status.name = node_name
	status.text = message

func continue_endless():
	if run.continue_endless(): show_game()

func fps_display_title(enabled: bool) -> String:
	return ExpeditionText.text("帧率显示 · ") + (ExpeditionText.text("开") if enabled else ExpeditionText.text("关"))

func set_fps_display(enabled: bool) -> bool:
	save.state.settings.show_fps = enabled
	return true

func _resize():
	if is_instance_valid(range_hud): range_hud.fit(get_viewport_rect().size)
	if run != null and not run.base_refit: world_layer.sync(0)
	tactical_radar.queue_redraw()

func safe_shutdown():
	if not _finish_expedition():
		if run != null and run.base_refit: return
		if screen == "game": show_pause()
		_show_save_error("StageSaveStatus", ExpeditionText.text("配装未能保存，请重试退出。"))
		return
	audio_system.shutdown()
	get_tree().quit()
