extends Node2D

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

class SessionSettings extends "res://scripts/save_store.gd":
	func _init(source):
		super(source, "", false)
		state.roster_unlocked = ["centipede", "spider"]

	func save() -> bool:
		return true

var db
var save
var base_progress: BaseProgress
var controls
var audio_system
var cursor_system
var world_layer
var tactical_radar
var ui: CanvasLayer
var panel: Control
var battle_hud
var reward_ui
var build_ui
var fps_label: Label
var loot_tray: LootTray
var shop_prompt: Button
var coin_sound_left = 0.0
var starter_open_left = -1.0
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

func _ready():
	db = Source.new()
	save = SessionSettings.new(db)
	base_progress = BaseProgress.new()
	controls = Controls.new(save)
	Ink.register_game_colors(db)
	ThemeDB.fallback_font = UI.theme().default_font
	get_window().title = db.text("Game_Title")
	world_layer = World.new()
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
	if "--rogue-autostart" in OS.get_cmdline_user_args(): begin_run()
	if OS.has_feature("review_build") and "--rogue-review-check" in OS.get_cmdline_user_args():
		var probe = preload("res://scripts/rogue/rogue_review_probe.gd").new()
		add_child(probe)
		probe.start(self)

func set_screen(value: String):
	screen = value
	range_hud = null
	for child in ui.get_children():
		ui.remove_child(child)
		child.queue_free()
	var fixed_layout = screen in ["home", "base_upgrade", "options", "changelog", "build", "pause", "result", "trial", "replacement", "shop"]
	panel = UI.FittedCanvas.new() if fixed_layout else Control.new()
	if screen in ["build", "pause", "result"]: panel.bottom_inset = 34
	panel.theme = Ink.theme()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not fixed_layout: panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(panel)
	UI.Motion.mount.call_deferred(weakref(panel), screen)
	cursor_system.set_cursor(2 if screen == "game" else 1)
	tactical_radar.queue_redraw()

func show_menu():
	if not _bank_remaining_gold(): return
	run = null
	player = null
	combination_trial = false
	radar_mode = false
	audio_system.change_music("menu")
	set_screen("home")
	Home.build(self, true)
	var base_upgrade = Guide.button(panel, "基地强化", Rect2(80, 582, 188, 55), show_base_upgrade, false, 22)
	base_upgrade.name = "BaseUpgrade"
	base_upgrade.tooltip_text = "储备金币 %d" % base_progress.gold
	var combinations = Guide.button(panel, "体节组合试玩 · 铁颚洞穴", Rect2(80, 708, 398, 52), show_combination_trials, true, 21)
	combinations.name = "CombinationTrials"
	var debug = Guide.button(panel, "DEBUG · 技能测试场", Rect2(80, 768, 398, 42), start_skill_range, false, 20)
	debug.name = "DebugSkillRange"
	world_layer.reset_for_run()

func show_base_upgrade():
	set_screen("base_upgrade")
	var upgrades = BaseUpgrades.new()
	panel.add_child(upgrades)
	upgrades.setup(self)

func show_missions():
	show_characters()

func show_characters():
	set_screen("characters")
	var nest = Characters.new()
	panel.add_child(nest)
	nest.setup(self, true)

func show_options():
	set_screen("options")
	Pause.build(self, true, true)

func show_changelog():
	set_screen("changelog")
	Guide.page(panel)
	Guide.label(panel, "战地记录", Rect2(80, 130, 700, 84), 52)
	Guide.rule(panel, Rect2(80, 226, 1280, 1))
	Guide.label(panel, "铁颚洞穴", Rect2(80, 266, 700, 48), 30)
	Guide.label(panel, "靠近拾取体节，按 E 拖装。金币和同名件可给体节升阶。", Rect2(80, 332, 1260, 38), 21)
	Guide.label(panel, "方向键 / WASD 移动 · 朝岩壁挖矿 · 鼠标左键手动瞄准 · 空格冲刺", Rect2(80, 394, 1260, 38), 21)
	Guide.label(panel, "E 装备 · Tab 地图 · F 商店 · Esc 暂停", Rect2(80, 444, 1260, 38), 21)
	Guide.button(panel, "← 返回基地", Rect2(80, 732, 250, 58), show_menu, true, 24)

func begin_run():
	if not _bank_remaining_gold(): return
	start_run(str(save.state.selected_character), -1, true)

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
	Guide.label(panel, "体节组合试玩", Rect2(80, 54, 950, 64), 44)
	var characters = [["centipede", "蜈蚣"], ["spider", "蜘蛛"]]
	for i in characters.size():
		var id: String = characters[i][0]
		var selected: bool = save.state.selected_character == id
		var title: String = characters[i][1] + (" · 已选" if selected else "")
		var body_button = Guide.button(panel, title, Rect2(1078 + i * 137, 102, 124, 48), select_trial_character.bind(id), selected, 18)
		body_button.name = "TrialBody_" + id
	var index = 0
	for key in Catalog.LINKS:
		var recipe: Dictionary = Catalog.LINKS[key]
		var at = Vector2(80 + index % 3 * 430, 175 + floori(index / 3.0) * 112)
		var button = Guide.button(panel, recipe.title, Rect2(at, Vector2(406, 52)), start_combination_trial.bind(key), false, 21)
		button.name = "Trial_" + key
		button.tooltip_text = recipe.effect
		var parts = Catalog.name_of(recipe.parts[0]) + " ＋ " + Catalog.name_of(recipe.parts[1])
		if recipe.has("fusion"): parts += "  →  " + Catalog.name_of(recipe.fusion)
		Guide.label(panel, parts, Rect2(at + Vector2(6, 60), Vector2(394, 26)), 17, Guide.MUTED)
		index += 1
	Guide.button(panel, "← 返回基地", Rect2(80, 762, 244, 54), show_menu, false, 21)

func select_trial_character(id: String):
	if save.select_character(id): show_combination_trials()

func start_combination_trial(key: String, linked: bool = true):
	var recipe: Dictionary = Catalog.LINKS[key]
	range_mode = "link"
	range_preset = key
	range_rank = Catalog.MAX_LEVEL if recipe.has("fusion") else 2
	range_linked = linked
	range_head = key != "cleave_blade"
	range_barrage = false
	range_body = save.state.selected_character
	var trial = Run.new()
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
	var practice = Run.new()
	practice.start(Run.SkillRange.SEED, range_body, true, db, true, true)
	practice.set_training_loadout(range_preset, range_rank, range_formation, range_linked, range_head, range_barrage)
	enter_run(practice)

func select_range_mode(mode: String):
	if range_mode == mode: return
	range_mode = mode
	range_barrage = false
	range_preset = {"skill": "chain", "link": "chain_hunter", "fusion": "storm_fused"}[mode]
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
	if rank == range_rank or range_mode == "fusion": return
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
	var rank = Catalog.MAX_LEVEL if range_mode == "fusion" else range_rank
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
	var next_run = Run.new()
	next_run.start(Time.get_ticks_usec() if seed_value < 0 else seed_value,
		str(save.state.selected_character), true, db, expedition, false, base_progress)
	enter_run(next_run)

func enter_run(next_run, trial: bool = false):
	run = next_run
	player = run.body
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
	starter_open_left = -1.0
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
	if run.has_shop():
		shop_prompt = Guide.button(panel, "", Rect2(0, 0, 86, 38), show_shop, true, 17)
		shop_prompt.name = "OpenIronjawShop"
		shop_prompt.icon = UI.icon_texture("gold_coin")
		shop_prompt.add_theme_constant_override("icon_max_width", 24)
		shop_prompt.add_theme_constant_override("h_separation", 5)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style = shop_prompt.get_theme_stylebox(state).duplicate()
			style.content_margin_left = 10
			style.content_margin_right = 10
			shop_prompt.add_theme_stylebox_override(state, style)
		shop_prompt.focus_mode = Control.FOCUS_NONE
		shop_prompt.tooltip_text = "商店"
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
		loot_tray.position = Vector2(16, panel.size.y - loot_tray.size.y - 14)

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
			shop_prompt.text = binding_label("shop", "X")
			shop_prompt.position = world_layer.world(shop_at) + Vector2(-43, -95)
	fps_label.visible = bool(save.state.settings.show_fps) and not radar_mode
	if fps_label.visible: fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func binding_label(action: String, controller_label: String) -> String:
	return controller_label if joy_ui else UI.key_label(int(save.state.settings.bindings.get(action, Controls.DEFAULTS[action])), true)

func _process(dt: float):
	if run == null or screen != "game": return
	var axis: Vector2 = controls.movement(true)
	if axis.is_zero_approx():
		axis = Vector2(
			int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)),
			int(Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_UP)))
	var step = minf(dt, .1)
	var previous_stage: int = run.stage
	run.tick(step, axis, dash_request, primary_aim())
	dash_request = false
	if run.stage != previous_stage:
		world_layer.reset_for_run()
		tactical_radar.reset_survey()
	world_layer.sync(step)
	tactical_radar.queue_redraw()
	coin_sound_left = maxf(0.0, coin_sound_left - step)
	if run.coin_pickup > 0:
		battle_hud.supplies.flash_coins()
		if coin_sound_left <= 0.0:
			audio_system.play(71, Vector2.ZERO, .67, 1.2)
			coin_sound_left = .18
	update_source_hud()
	update_gear_pickup_feedback(step)
	audio_system.listener = player.head
	audio_system.change_music("game" if run.boss.is_empty() else "boss")
	sound_clock = maxf(0.0, sound_clock - step)
	var casts = 0
	for count in run.metric.casts.values(): casts += int(count)
	if sound_clock <= 0:
		if run.kills > previous_kills: audio_system.play(13); sound_clock = .12
		elif casts > previous_casts: audio_system.play(41 if run.lv("chain") > 0 else 8); sound_clock = .16
	previous_kills = run.kills
	previous_casts = casts
	match run.state:
		"choice":
			banish_mode = false
			show_rewards()
			audio_system.play(72)
		"dead", "victory": show_result()

func update_gear_pickup_feedback(dt: float):
	if not run.ground_loot or not is_instance_valid(loot_tray): return
	if starter_open_left >= 0.0:
		starter_open_left = maxf(starter_open_left - dt, 0.0)
		if starter_open_left == 0.0:
			starter_open_left = -1.0
			if not radar_mode and run.state == "running" and run.enemies.is_empty() and run.pos.length() < 245.0:
				show_build()
				return
	if run.gear_pickup_blocked and not near_full_tray:
		loot_tray.blocked()
	near_full_tray = run.gear_pickup_blocked
	if run.picked_gear.is_empty(): return
	audio_system.play(71, Vector2.ZERO, 1.35)
	loot_tray.receive(run.picked_gear)
	if run.expedition and not run.preview and run.pickup_count == 1 and run.picked_gear[0].id == run.starter_organ and run.build.is_empty() and run.stage == 0:
		starter_open_left = LootTray.FLIGHT_TIME + .13

func primary_aim() -> Vector2:
	if radar_mode or weapon_mouse_blocked: return Vector2.ZERO
	var hovered = get_viewport().gui_get_hovered_control()
	if hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE: return Vector2.ZERO
	var stick: Vector2 = controls.joy_aim()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not stick.is_zero_approx(): return stick.normalized()
	return world_layer.world(player.head).direction_to(get_viewport().get_mouse_position()) if controls.shooting() else Vector2.ZERO

func _input(event: InputEvent):
	controls.observe(event)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion: joy_ui = true
	elif event is InputEventMouseMotion or event is InputEventKey: joy_ui = false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hovered = get_viewport().gui_get_hovered_control()
		weapon_mouse_blocked = event.pressed and (screen != "game" or (hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE))
	if event.is_echo(): return
	var key = event.physical_keycode if event is InputEventKey and event.pressed else 0
	if event.is_action_pressed("pause") or key == KEY_P:
		match screen:
			"game": show_pause()
			"pause": show_game()
			"build": finish_building()
			"shop": close_shop()
			"replacement": show_rewards()
			"rewards":
				if banish_mode: toggle_banish()
			"characters", "options", "changelog", "result", "trial", "base_upgrade": show_menu()
	elif event.is_action_pressed("shop") and (screen == "shop" or (screen == "game" and not radar_mode and run.shop_in_reach() != Vector2.INF)):
		if screen == "shop": close_shop()
		else: show_shop()
	elif event.is_action_pressed("build") and screen in ["game", "pause", "build", "rewards"]:
		if screen == "build": finish_building()
		else: show_build()
	elif event.is_action_pressed("radar") and screen == "game" and not run.training:
		radar_mode = not radar_mode
		world_layer.sync(0)
		tactical_radar.queue_redraw()
		update_source_hud()
	elif event.is_action_pressed("character_skill") and screen == "game" and not radar_mode:
		dash_request = true
	elif screen == "game" and is_instance_valid(range_hud) and range_hud.visible and key >= KEY_1 and key <= KEY_4:
		set_range_rank(key - KEY_1 + 1)
	elif screen == "rewards" and key in [KEY_1, KEY_2, KEY_3, KEY_R, KEY_B, KEY_X]:
		match key:
			KEY_R: reroll()
			KEY_B: toggle_banish()
			KEY_X: skip_reward()
			_: pick(key - KEY_1)
	else: return
	get_viewport().set_input_as_handled()

func show_shop():
	if screen != "game" or radar_mode or run.shop_in_reach() == Vector2.INF: return
	run.state = "paused"
	dash_request = false
	starter_open_left = -1.0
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
	starter_open_left = -1.0
	set_screen("pause")
	Pause.build(self, true)
	if run.uses_gold():
		Guide.label(panel, "返回基地或重新出击时，结余金币存入基地。", Rect2(82, 753, 663, 33), 18, Guide.MUTED)

func show_build():
	if run == null or screen not in ["game", "pause", "rewards"]: return
	if screen == "rewards" and run.choice_reason == Run.MYSTERY_DROP: return
	build_return_screen = screen
	build_sold_module = false
	banish_mode = false
	run.state = "paused"
	radar_mode = false
	starter_open_left = -1.0
	set_screen("build")
	build_ui = Assembly.new()
	panel.add_child(build_ui)
	build_ui.setup(self, true)

func assembly_return_title() -> String:
	match build_return_screen:
		"rewards": return "返回选牌 →"
		"pause": return "返回休整 →"
		_: return "继续战斗 →"

func finish_building():
	if screen != "build": return
	run.refresh_links()
	if (run.training or combination_trial) and range_mode == "link": range_linked = run.preview_disabled_link != range_preset
	match build_return_screen:
		"rewards":
			run.state = "choice"
			if build_sold_module: run.refresh_choices([], true)
			show_rewards()
		"pause": show_pause()
		_: show_game()

func sell_module(id: String) -> int:
	if screen != "build": return 0
	var value: int = run.sell_module(id)
	if value > 0:
		build_sold_module = true
		world_layer.sync(0)
		audio_system.play(70)
	return value

func change_fusion(id: String) -> bool:
	if screen != "build": return false
	var changed: bool = run.split_fusion(id) if id in Catalog.FUSED else run.fuse(id)
	if changed:
		build_sold_module = true
		world_layer.sync(0)
		audio_system.play(70)
	return changed

func organ_status(part: Dictionary, pending: bool) -> Dictionary:
	var id: String = part.get("id", "")
	if Catalog.card(id).is_empty(): return {}
	var rank: int = int(part.rank) if pending else run.lv(id)
	var max_hp: float = Run.Body.organ_max_health(rank) if pending else part.max_hp
	var hp: float = max_hp * part.get("integrity", 1.0) if pending else part.hp
	return {"durability": "%d/%d" % [ceili(clampf(hp, 0.0, max_hp)), int(max_hp)], "tier": rank}

func organ_details(part: Dictionary, pending: bool = false) -> Dictionary:
	var id = str(part.get("id", ""))
	if pending and Catalog.CONTRACTS.has(id):
		var info: Dictionary = Catalog.CONTRACTS[id]
		return {"title": info.name, "texture": UI.icon_texture("threat"), "role": info.role,
			"role_color": Catalog.COLORS[info.family], "condition": "使用前可出售", "description": info.text}
	if pending and id == "split_pools":
		return {"title": run.gear_name(id), "texture": Gear.texture(db, id), "role": "腐蚀囊改造",
			"role_color": Catalog.COLORS.plague, "condition": "装有腐蚀囊时可解锁", "description": "同时铺两口较小的潭。每口潭的伤害与腐蚀叠加速度降低。"}
	var info = Catalog.card(id)
	if info.is_empty(): return {}
	var family: String = info.family
	var rank: int = int(part.rank) if pending else run.lv(id)
	var value: int = run.gear_sale_value(id, rank) if pending else run.sale_value(id)
	var health = "" if pending else "耐久 %d / %d" % [ceili(part.hp), int(part.max_hp)]
	var condition = "%d 阶 · 出售 +%d %s" % [rank, value, "金币" if run.uses_gold() else "矿石"]
	return {"title": Catalog.name_of(id), "texture": Gear.texture(db, id),
		"role": "%s · %s" % [Gear.kind_label(id), info.role], "role_color": Catalog.COLORS[family], "tier": rank,
		"condition": condition, "durability": health,
		"stats": Catalog.NAMES[family], "description": Catalog.effect(id, rank)}

func show_rewards():
	if run == null or run.state != "choice": return
	radar_mode = false
	world_layer.sync(0)
	set_screen("rewards")
	reward_epoch += 1
	var mystery: bool = run.choice_reason == Run.MYSTERY_DROP
	var titles = {"opening": "整备巢 · 选择起手体节", "boss": "首领恩赐", "elite": "精英战利品",
		"outpost": "前哨战利品", "cache": "清场战利品", Run.MYSTERY_DROP: "异变晶囊 · 三选一"}
	var title: String = titles.get(run.choice_reason, "蜕变 · Lv.%d" % run.level)
	var hint = "放逐一张牌，保留本次选择" if banish_mode else "选择第一枚攻击器官"
	if not banish_mode and not run.build.is_empty():
		hint = "相邻搭档 · 任一二阶即可联动" if run.expedition else "同流派累计 2 / 4 / 6 阶激活联动"
	var price = "%d 次" % run.rerolls if run.rerolls > 0 else "%d 矿石" % Run.REROLL_ORE_COST
	var actions = [
		{"name": "RewardReroll", "title": "重抽 [R] · " + price, "enabled": run.can_reroll(), "press": reroll},
		{"name": "RewardBanish", "title": "取消放逐 [B]" if banish_mode else "放逐 [B] · %d" % run.banishes, "enabled": run.banishes > 0, "press": toggle_banish},
		{"name": "RewardSkip", "title": "跳过 [X] · %d" % run.skips, "enabled": run.skips > 0 and run.choice_reason != "opening", "press": skip_reward},
		{"name": "RewardAssembly", "title": "调整身体 [E]", "enabled": true, "press": show_build}]
	var offers = []
	for i in run.choices.size(): offers.append(reward_card(i))
	var subtitle = "%s     ·     %s %d" % [hint, "金币" if run.uses_gold() else "矿石", run.currency]
	if mystery:
		actions.clear()
		subtitle = "待装栏已满 · 选中的体节留在脚边" if run.reserve.size() >= Run.RESERVE_CAPACITY else "选中的体节放入待装栏"
	reward_ui = Rewards.new()
	panel.add_child(reward_ui)
	reward_ui.setup(self, offers, reward_epoch, {"title": title, "subtitle": subtitle, "actions": actions})
	if mystery: reward_ui.reveal_mystery()

func reward_card(index: int) -> Dictionary:
	var id: String = run.choices[index]
	var contract = Catalog.CONTRACTS.has(id)
	var part = Catalog.card(id)
	var organ = not part.is_empty()
	var info: Dictionary = part if organ else Catalog.CONTRACTS.get(id, {"family": "neutral", "role": "即时奖励"})
	var family: String = info.family
	var rank: int = run.lv(id)
	var next_rank: int = run.reward_rank(id)
	var guaranteed: bool = id == run.guaranteed_card
	var salvage = guaranteed and rank == Catalog.MAX_LEVEL
	var marker = "同型保底" if guaranteed else ("契约" if contract else "")
	var mystery: bool = run.choice_reason == Run.MYSTERY_DROP
	var summary = "收益与代价" if contract else "立即生效"
	if organ: summary = ("新器官 · %d 阶" % next_rank) if rank == 0 else ("%d 阶 → %d 阶" % [rank, next_rank])
	if salvage: summary = "同型回收 · +%d 矿石" % run.sale_value(id)
	var description = "该同型器官已满阶，回收这张牌可获得矿石。" if salvage else Catalog.effect(id, next_rank)
	var title = Catalog.name_of(id)
	if mystery:
		if organ:
			summary = "1 阶体节 · 可叠放升阶" if rank > 0 else "1 阶体节 · 待装"
			description = Catalog.effect(id, 1)
		elif id == "ore" and run.uses_gold():
			title = "晶囊存金"
			description = "获得 %d 金币" % Run.REROLL_ORE_COST
		elif id == "feast":
			description += "，并为每个相连体节回复 12 点耐久"
	if organ and run.expedition and not salvage:
		var partners = PackedStringArray()
		if mystery and run.first_ironjaw_stage():
			var partner: String = run.starter_partner()
			if id == run.starter_organ and not partner.is_empty(): partners.append(Catalog.name_of(partner))
			elif id == partner: partners.append(Catalog.name_of(run.starter_organ))
		else:
			for key in Catalog.links_for(id):
				for other in Catalog.LINKS[key].parts:
					if other != id: partners.append(Catalog.name_of(other))
		if not partners.is_empty(): description += "\n搭档 · " + " / ".join(partners)
		if run.requires_replacement(id): summary = "换装 · %d 阶" % next_rank
	var texture: Texture2D = Gear.texture(db, id) if organ else UI.icon_texture("threat" if contract else "loot")
	return {"index": index, "title": title, "description": description, "texture": texture,
		"color": Catalog.COLORS[family], "family": Catalog.NAMES[family], "role": info.role,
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
		if run.choose(index):
			audio_system.play(71)
			finish_reward()

func show_replacement():
	set_screen("replacement")
	Guide.page(panel)
	var target: String = run.choices[replacement_index]
	Guide.label(panel, "换装 " + Catalog.name_of(target), Rect2(84, 106, 1150, 70), 44)
	Guide.label(panel, "体节已装满。选一节出售，新体节会装到原位。", Rect2(86, 196, 1150, 37), 22, Guide.MUTED)
	var currency_name = "金币" if run.uses_gold() else "矿石"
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
		var consequence = "  ·  断开 " + Catalog.LINKS[link].title if not link.is_empty() else ""
		var button = Guide.button(grid, "%s %d 阶  ·  +%d %s%s" % [Catalog.name_of(id), run.lv(id), run.sale_value(id), currency_name, consequence],
			Rect2(0, 0, 605, 65), confirm_replacement.bind(id), false, 21)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Replace_" + id
	Guide.button(panel, "← 返回选牌", Rect2(86, 704, 252, 58), show_rewards, false, 21)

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

func show_result():
	radar_mode = false
	set_screen("result")
	var won: bool = run.state == "victory"
	var gold_run: bool = run.uses_gold()
	var rows = [{"title": "抵达关卡", "value": run.stage + 1} if gold_run else {"title": "本局等级", "value": run.level},
		{"title": "击败首领", "value": run.boss_kills},
		{"title": "已安装器官", "value": run.build.size()}, {"title": "已签订契约", "value": run.contracts.size()}]
	Result.build(self, rows, {"won": won, "grade": "胜利" if won else "结束", "score": run.kills,
		"time": run.elapsed, "meta": run.currency, "gold": gold_run, "bank_gold": gold_run})

func _bank_remaining_gold() -> bool:
	if run == null or not run.uses_gold() or run.currency <= 0: return true
	if base_progress.deposit(run.currency):
		run.currency = 0
		return true
	var status = panel.find_child("GoldSaveStatus", true, false)
	if status == null:
		status = Guide.label(panel, "", Rect2(82, 850, 1260, 31), 18, Color("ffad90"))
		status.name = "GoldSaveStatus"
	status.text = "金币保存失败 · 本局余额仍可用，请重试。"
	return false

func continue_endless():
	if run.continue_endless(): show_game()

func fps_display_title(enabled: bool) -> String:
	return "帧率显示 · " + ("开" if enabled else "关")

func set_fps_display(enabled: bool) -> bool:
	save.state.settings.show_fps = enabled
	return true

func _resize():
	if is_instance_valid(range_hud): range_hud.fit(get_viewport_rect().size)
	if run != null: world_layer.sync(0)
	tactical_radar.queue_redraw()

func safe_shutdown():
	audio_system.shutdown()
	get_tree().quit()
