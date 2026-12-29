extends Node

const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Boss = preload("res://scripts/rogue/rogue_boss.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const BodyCanvas = preload("res://scripts/direct_body_canvas.gd")
const Motion = preload("res://scripts/ui_motion.gd")
var game
var checks = 0
var failed: Array = []

func check(ok: bool, text: String):
	checks += 1
	if not ok:
		failed.append(text)
		printerr("FAIL: ", text)

func settle():
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func start(owner_game):
	game = owner_game
	call_deferred("verify")

func key(code: int):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._input(event)

func link_line_visible(canvas: Control) -> bool:
	var viewport = get_viewport()
	var image = viewport.get_texture().get_image()
	var pixels_per_unit = Vector2(image.get_size()) / viewport.get_visible_rect().size
	var rect = canvas.get_global_rect()
	var clip = Rect2i(Rect2(rect.position * pixels_per_unit, rect.size * pixels_per_unit))
	clip = clip.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var hits = 0
	for y in range(clip.position.y, clip.end.y, 2):
		for x in range(clip.position.x, clip.end.x, 2):
			var pixel = image.get_pixel(x, y)
			if Vector3(pixel.r, pixel.g, pixel.b).distance_to(Vector3(BodyCanvas.LINK_ACTIVE.r, BodyCanvas.LINK_ACTIVE.g, BodyCanvas.LINK_ACTIVE.b)) < 0.05:
				hits += 1
				if hits >= 10: return true
	return false

func check_first_weapon_cache():
	game.start_run("centipede", 555, true)
	var run = game.run
	run.gear_drops.clear()
	run.equip_card(run.starter_organ, 1)
	var elite: Dictionary = run.spawn_enemy("elite", false, 0.0, true, run.pos)
	elite.gear_source = "outpost"
	elite.hp = 0.0
	run._cleanup_deaths()
	var pair = [run.starter_organ, run.starter_partner()]
	check(run.gear_drops.any(func(item): return item.id == pair[1]), "the packaged outpost drops the starting weapon's partner")
	run.pos = Ironjaw.world(Ironjaw.FIRST_WEAPON_CACHE_AT)
	run.body.head = run.pos
	run._pickup_gear()
	check(run.state == "choice" and run.mystery_source == Ironjaw.FIRST_WEAPON_CACHE
		and run.choices.size() == 3 and run.choices.all(func(id): return id in Catalog.ACTIVES and id not in pair),
		"the packaged fork cache offers three different weapons outside the starter pair")
	if run.state != "choice" or run.choices.size() != 3: return
	check("pool" in run.choices or "pool" in pair, "the liquid weapon appears in the opening roster")
	var chosen: String = run.choices[0]
	game.show_rewards()
	await settle()
	check(game.screen == "rewards" and game.reward_ui.revealing, "the packaged cache plays the three-choice reveal")
	await get_tree().create_timer(.82).timeout
	check(game.reward_ui.board.visible and not game.reward_ui.revealing, "the cache shows its cards after the reveal")
	game.pick(0)
	check(game.screen == "game" and run.reserve.size() == 1 and run.reserve[0].id == chosen,
		"the packaged cache puts the selected weapon in the tray")

func check_reworked_weapons():
	game.start_run("centipede", 555, true)
	var run = game.run
	for id in ["pool", "orb", "blade", "hunter"]: run.equip_card(id, 1)
	var pool_origin: Vector2 = run.cast_origin("pool")
	var foe: Dictionary = run.spawn_enemy("elite", false, 0.0, true, pool_origin + Vector2(250, 0))
	run._rebuild_grid()
	check(run._cast_pool(1), "the packaged organ launches liquid")
	run._update_shots(.23)
	check(run.shots.any(func(shot): return shot.get("lob_height", 0.0) > 0.0 and shot.travel > 0.0) and run.zones.is_empty(),
		"the liquid flies in an arc before any pool forms")
	game.world_layer.sync(0)
	await settle()
	run._update_shots(.60)
	check(run.zones.size() == 1 and run.zones[0].pos.is_equal_approx(foe.pos)
		and run.effects.any(func(effect): return effect.kind == "acid_splash"), "the packaged stream splashes at its pool")
	var wires: Array = run.ward_wires(run.orbit_positions("orb"))
	check(wires.size() == 1, "the packaged first-rank wards create a wire")
	if not wires.is_empty():
		var wire: PackedVector2Array = wires[0]
		var crossing: Dictionary = run.spawn_enemy("grunt", false, 0.0, true, wire[0].lerp(wire[1], .50))
		run._rebuild_grid()
		run._cast_orbits("orb", 1)
		check(crossing.conduct > 0.0 and crossing.hp < crossing.max_hp, "the wire damages an enemy between the wards")
	var blade_origin: Vector2 = run.cast_origin("blade")
	var extended: Vector2 = run.orbit_positions("blade")[0]
	run.cooldown.blade = .54
	var rest: Vector2 = run.orbit_positions("blade")[0]
	check(extended.distance_to(blade_origin) - rest.distance_to(blade_origin) > 50.0, "the blade visibly retracts between attacks")
	var swept: Dictionary = run.spawn_enemy("grunt", false, 0.0, true, rest.lerp(extended, .50))
	run._rebuild_grid()
	run.cooldown.blade = 0.0
	run._cast_orbits("blade", 1)
	check(swept.bleed > 0.0 and swept.hp < swept.max_hp, "the blade sweeps the ground between its rest position and tip")
	run.enemies = [foe]
	run._rebuild_grid()
	run._cast_hunters(1)
	check(run.hunters_in_flight().size() == 2 and run.shots.all(func(shot):
		return shot.visual == "hunter" and shot.locked.uid == foe.uid), "both hunters leave the escort formation to focus on the elite")
	game.world_layer.sync(0)
	await settle()

func verify():
	var expected = OS.get_environment("RBPEW_TEST_SANDBOX").replace("\\", "/").to_lower() + "/"
	var actual = OS.get_user_data_dir().replace("\\", "/").to_lower() + "/"
	if expected == "/" or not actual.begins_with(expected):
		printerr("ERROR: Rogue package probe requires an isolated profile")
		get_tree().quit(2)
		return
	print("TEST_USER_DIR=", OS.get_user_data_dir())
	game.set_process(false)
	check(game.run == null and game.screen == "home" and game.panel.find_child("HomeSpecimen", true, false) != null, "original home art opens by default")
	check(game.panel.find_child("BarragePreview", true, false) == null, "campaign home excludes the timed-swarm preview")
	for character in ["centipede", "spider"]:
		game.show_menu()
		await settle()
		var deploy = game.panel.find_children("*", "Button", true, false).filter(func(button): return button.text == ExpeditionText.text("出击"))
		check(deploy.size() == 1, "home shows the original deploy button")
		if deploy.is_empty(): continue
		deploy[0].pressed.emit()
		await settle()
		var entry = game.panel.find_child("Choose_" + character, true, false)
		var expedition = game.panel.find_child("DeployCharacter", true, false)
		check(entry != null and expedition != null and game.panel.find_child("CharacterStage", true, false) != null, "original nest and character preview: " + character)
		if entry == null or expedition == null: continue
		entry.pressed.emit()
		expedition.pressed.emit()
		await settle()
		check(game.run != null and game.player.character_id == character and game.run.build.is_empty(), "selected body starts without an organ: " + character)
		check(game.screen == "game" and game.run.cave is Ironjaw and game.run.gear_drops.size() == 1,
			"Ironjaw starts in play with an organ on the ground")
		if character == "centipede":
			check(game.player.movement_speed() == 144 and game.player.flagella.poses(game.player.parts[0].feedback_uid).size() == 2, "legacy centipede speed and antenna rig")
		check(game.battle_hud.get_script().resource_path == "res://scripts/battle_hud.gd", "original battle HUD in the executable")
		game.update_source_hud()
		check(game.battle_hud.encounter_label.visible and game.battle_hud.encounter_label.text.contains(ExpeditionText.text("拾取起手体节")),
			"the packaged first stage shows its pickup instruction")
		game.run.announcement_left = 0.0
		game.update_source_hud()
		check(not game.battle_hud.encounter_label.visible, "the expired pickup instruction clears from the HUD")
		game.run.tick(1.0 / 60, Vector2.RIGHT, true)
		for i in 26:
			game.run.tick(1.0 / 60, Vector2.RIGHT)
			if not game.run.reserve.is_empty(): break
		check(game.run.reserve.size() == 1 and game.run.build.is_empty(), "approaching the organ only puts it in the reserve: " + character)
		game.world_layer.sync(.5)
		await settle()
		check(game.world_layer.terrain_layer.visible and not game.world_layer.terrain_layer.meshes.is_empty(), "Ironjaw terrain renders: " + character)
		check(game.run.metric.dash_count == 1, "dodge remains usable: " + character)
		key(KEY_TAB)
		await settle()
		check(game.radar_mode and game.run.cave is Ironjaw, "Tab opens the Ironjaw route plan")
		check(not game.battle_hud.visible and not game.fps_label.visible, "the full map has no battle HUD captions")
		key(KEY_TAB)
		check(game.battle_hud.visible, "closing the map restores the original battle HUD")
		key(KEY_E)
		await settle()
		check(game.screen == "build" and game.run.state == "paused" and game.build_ui.body_canvas.get_script().resource_path == "res://scripts/direct_body_canvas.gd", "original drag-and-drop assembly pauses combat")
		var tray = game.build_ui.inventory
		check(tray.size() == 1, "equipment screen shows the reserve drop")
		if tray.is_empty(): continue
		var first: String = tray[0].payload.id
		var mount: int = game.player.first_free_mount().x
		var hotspot = game.build_ui.insert_targets[mount]
		var canvas = game.build_ui.body_canvas
		var payload: Dictionary = tray[0].payload
		game.build_ui.drop(canvas.target_at(canvas.world_to_view(hotspot.world), payload), payload)
		await settle()
		check(game.run.lv(first) == 1 and game.run.reserve.is_empty(), "manual installation uses the selected mount: " + character)
		var part: Dictionary = game.player.parts[game.player.module_index(first)]
		game.build_ui.segment_buttons[int(part.segment)].pressed.emit()
		game.run.currency = 6
		game.build_ui.refresh_controls()
		var upgrade = game.panel.find_child("UpgradeSelectedOrgan", true, false)
		check(upgrade != null and not upgrade.disabled, "selected installed organ can be upgraded with gold")
		if upgrade != null: upgrade.pressed.emit()
		await settle()
		check(game.run.lv(first) == 2 and game.player.flagella.poses(int(part.feedback_uid)).size() == 2,
			"gold upgrade grows the original pair of flagella: " + character)
		var sell = game.panel.find_child("SellSelectedOrgan", true, false)
		var currency_before: int = game.run.currency
		var price: int = game.run.sale_value(first)
		check(sell != null and not sell.disabled, "selected old hotspot exposes sale")
		if sell != null: sell.pressed.emit()
		check(game.player.module_index(first) < 0 and game.run.currency == currency_before + price, "sale removes that organ and pays the run currency")
		key(KEY_E)
		await settle()
		check(game.screen == "game" and game.run.state == "running" and game.run.choices.is_empty(), "closing equipment returns to the fight")
	game.show_menu()
	await settle()
	var combinations = game.panel.find_child("CombinationTrials", true, false)
	check(combinations == null, "home leaves the recipe trials off the deployment menu")
	game.show_combination_trials()
	if game.screen == "trial":
		await settle()
		check(game.panel.find_children("Trial_*", "Button", true, false).size() == Catalog.LINKS.size(), "all recipes are listed")
		game.panel.find_child("TrialBody_spider", true, false).pressed.emit()
		await settle()
		game.panel.find_child("Trial_chain_orb", true, false).pressed.emit()
		await settle()
		check(game.run.links.get("chain", "") == "chain_orb" and game.run.cave is Ironjaw and game.player.character_id == "spider",
			"trial enters Ironjaw with the selected body and recipe")
		key(KEY_E)
		await settle()
		var index: int = game.player.module_index("chain")
		game.build_ui.segment_buttons[int(game.player.parts[index].segment)].pressed.emit()
		Motion.finish(game.build_ui.body_canvas)
		await settle()
		var recipes = game.build_ui.recipe_panel
		var active = recipes.find_child("Recipe_chain_orb", false, false)
		check(active != null and active.linked, "exported equipment shows the actual recipe as effective")
		check(recipes.position.y + recipes.size.y < game.build_ui.inventory_scroll.position.y
			and game.build_ui.body_canvas.position.x + game.build_ui.body_canvas.size.x < recipes.position.x,
			"recipe cards fit alongside the original body and above the reserve")
		if DisplayServer.get_name() != "headless":
			check(link_line_visible(game.build_ui.body_canvas), "the selected active pair has a visible green connector")
		var fuse = game.panel.find_child("ChangeFusion", true, false)
		check(fuse != null and not fuse.disabled, "trial makes fusion accessible at the staging nest")
		if fuse != null: fuse.pressed.emit()
		await settle()
		check(game.run.lv("storm_fused") == 4 and game.player.parts.size() == 2, "exported armory mounts the fused organ and frees a slot")
		if DisplayServer.get_name() != "headless":
			check(not link_line_visible(game.build_ui.body_canvas), "the green connector disappears with the pair")
	game.start_run("centipede", 311)
	game.run.equip_card("chain", 1)
	game.run.open_choice("boss")
	game.show_rewards()
	await settle()
	check(game.run.choices[0] == "chain" and Catalog.CONTRACTS.has(game.run.choices[2]), "boss reward preserves matching card and contract")
	game.pick(2)
	check(game.run.contracts.size() == 1, "boss contract changes the run")
	for kind in 4:
		game.run.warnings.clear()
		game.run.nests.clear()
		game.run.enemy_shots.clear()
		game.run.boss = Boss.create(kind, Vector2(280, 0), 480, 8200 + kind)
		game.run.enemies = [game.run.boss]
		game.run.boss.attack_clock = 0
		Boss.step(game.run, game.run.boss, .016)
		game.world_layer.sync(0)
		game.update_source_hud()
		await settle()
		var eggs = game.run.enemy_shots.filter(func(shot): return shot.visual == "enemy_egg")
		check(game.run.warnings.size() > 0 or (eggs.size() == 3 and game.run.nests.is_empty()), "boss telegraph or flying eggs: " + str(kind))
	game.show_pause()
	await settle()
	check(game.panel.find_child("Audio_music", true, false) != null, "original pause controls")
	game.show_game()
	key(KEY_TAB)
	var map_deadline = Time.get_ticks_msec() + 2500
	while game.radar_mode and not game.tactical_radar.large.ready and Time.get_ticks_msec() < map_deadline:
		await get_tree().process_frame
	check(game.radar_mode and game.tactical_radar.large.ready, "original region map can survey the cave")
	key(KEY_TAB)
	game.run.state = "dead"
	game.show_result()
	await settle()
	var restart = game.panel.find_child("AgainButton", true, false)
	check(restart != null and game.panel.find_child("RankSeal", true, false) != null, "original field report and redeploy action")
	if restart != null: restart.pressed.emit()
	await settle()
	check(game.run.kills == 0 and game.run.build.is_empty() and game.run.contracts.is_empty(), "restart clears combat, organs and contracts")
	game.run.state = "victory"
	game.show_result()
	await settle()
	var endless = game.panel.find_child("EndlessButton", true, false)
	check(endless != null, "field report includes endless after victory")
	if endless != null: endless.pressed.emit()
	await settle()
	check(game.run.endless and game.run.state == "running" and game.screen == "game", "endless button safely resumes combat")
	var colors = {}
	if DisplayServer.get_name() != "headless":
		var image = get_viewport().get_texture().get_image()
		for y in range(150, image.get_height() - 80, 20):
			for x in range(50, image.get_width() - 50, 20): colors[image.get_pixel(x, y).to_rgba32()] = true
		check(colors.size() > 40, "actual exported original-art pixels render")
	await check_first_weapon_cache()
	await check_reworked_weapons()
	if game.world_layer.cat_feedback.is_loaded():
		game.start_barrage_preview()
		check(game.screen == "game" and game.run.cat_gunner_feedback and game.run.elapsed == 480.0
			and game.run.head_volley_stage() == 3 and game.run.build.size() == 10, "review starts a real equipped eight-minute combat fixture")
		var flying_attacks = {}
		for frame in 180:
			game.run.tick(1.0 / 60.0, Vector2.ZERO)
			for shot in game.run.shots:
				if shot.travel > 5.0: flying_attacks[shot.visual] = true
		game.world_layer.sync(0)
		await settle()
		check(game.run.boss_index == 3 and (game.run.boss.get("boss_kind", -1) == 2 or game.run.boss_kills == 1),
			"the eight-minute fixture schedules the matching boss fight")
		check(game.run.smoke.size() > 0 and game.run.damage_numbers.size() > 0 and game.run.kills > 0,
			"actual EXE emits source smoke and damage on live combat")
		check(flying_attacks.has("arc") and flying_attacks.has("hunter") and flying_attacks.has("acid"),
			"eight-minute fixture runs live electric, hunter and acid flights")
		check(not game.run.boss.is_empty() and game.run.boss.boss_kind == 2
			and game.run.boss.max_hp >= 98000.0 and game.run.boss.hp > game.run.boss.max_hp * .5,
			"the armored fixture boss survives the first full-rank volleys")
	var report = {"passed": failed.is_empty(), "exported": not OS.has_feature("editor"),
		"executable": OS.get_executable_path(), "checks": checks, "failed": failed, "render_colors": colors.size(),
		"cat_gunner_preview": game.world_layer.cat_feedback.is_loaded(),
		"scope": "Windows executable: Ironjaw floor pickup, equipment, links, the first weapon cache, liquid and orbital weapons, boss combat, map, and endless."}
	print("ROGUE_PACKAGE_REVIEW=", JSON.stringify(report))
	get_tree().quit(0 if failed.is_empty() else 1)
