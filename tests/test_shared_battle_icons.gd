extends "res://tests/test_ui_small_windows.gd"
const Symbols = preload("res://scripts/field_symbols.gd")
const UI = preload("res://scripts/game_ui.gd")
const OUT = "res://artifacts/battle-icons-20261030/"
var samples: Array = []

func shot(name: String):
	game.tactical_radar.queue_redraw(); game.queue_redraw(); await settle()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")

func wait_map():
	var map = game.tactical_radar.mini; map.next_check = 0; map.prepare(game, false)
	var deadline = Time.get_ticks_msec() + 15000
	while not map.job.is_empty() and Time.get_ticks_msec() < deadline:
		map.advance(3000); await process_frame
	check(map.ready, "Minimap terrain completes for the native HUD capture")
	game.tactical_radar.queue_redraw(); await settle()

func compare_cache(tag: String):
	await settle(); await RenderingServer.frame_post_draw
	var h = game.battle_hud
	var cached = root.get_texture().get_image()
	var cache = h.get_meta(&"canvas_redraw_cache")
	cache.set_enabled(false); h.queue_redraw(); await settle(); await RenderingServer.frame_post_draw
	var direct = root.get_texture().get_image()
	var bad = 0; var total = 0
	var areas: Array = h.instrument_backings(); areas.append(h.skill_panel_rect())
	for area in areas:
		var a = cached.get_region(Rect2i(area)).get_data()
		var b = direct.get_region(Rect2i(area)).get_data()
		total += a.size()
		for i in a.size():
			if absi(int(a[i]) - int(b[i])) > 3: bad += 1
	var ok = bad < total * .005
	samples.append({"case":tag, "different_channels":bad, "total_channels":total, "passed":ok})
	check(ok, "Cached HUD keeps the same icons and values as direct rendering: " + tag)
	if not ok:
		cached.save_png(OUT + tag + "-cached.png"); direct.save_png(OUT + tag + "-direct.png")
	cache.set_enabled(true); await settle()

func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i.ZERO; root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate(); root.add_child(game); await settle()
	game.set_process(false); game.test_mode = true; game.save.fresh()
	game.show_characters(); await settle()
	var nest = game.panel.get_child(0)
	for key in Symbols.CHARACTER_KEYS:
		check(nest.symbol_texture(key) == UI.icon_texture(key), "Selection and global UI share the identical texture object: " + key)
	for key in Symbols.BATTLE_KEYS:
		var texture = UI.icon_texture(key)
		check(texture is AtlasTexture and texture.atlas.resource_path == Symbols.BATTLE_ATLAS, "HUD-only pictogram uses generated PNG: " + key)
		var image = texture.get_image(); var mask = BitMap.new(); mask.create_from_image_alpha(image, .08)
		var clear = true
		for x in image.get_width(): clear = clear and not mask.get_bit(x, 0) and not mask.get_bit(x, image.get_height() - 1)
		for y in image.get_height(): clear = clear and not mask.get_bit(0, y) and not mask.get_bit(image.get_width() - 1, y)
		check(clear, "Generated HUD icon has a complete transparent margin: " + key)
	game.save.state.roster_unlocked = ["centipede", "spider"]
	for id in ["centipede", "spider"]:
		game.save.select_character(id); game.start_run(); game.set_process(false)
		for core in ["Core_Gun_Gatling", "Core_Gun_Cannon", "Core_FuelTank"]: game.player.append_segment(game.db.named(core).id)
		game.player.fuel = game.player.max_fuel * .6
		game.player.parts[0].stun = 1000
		game.run.packs = 2; game.run.scraps = 37
		var h = game.battle_hud; h.refresh(); await wait_map()
		check(h.health.icon.texture == UI.icon_texture("health"), "Combat health uses the selection's shared icon: " + id)
		check(h.skill_icon.texture == UI.icon_texture("silk" if id == "spider" else "coil"), "Combat ability matches the selected character icon: " + id)
		check(h.skill_state_icon.texture == UI.icon_texture("confirm") and h.skill_status.visible and h.skill_status.text == "就绪", "Ready ability pairs the shared check mark with a compact status: " + id)
		check(not h.skill_label.text.contains("盘绕") and not h.skill_label.text.contains("牵引") and not h.skill_label.text.contains("就绪"), "Battle ability keeps only binding and numeric detail: " + id)
		check(h.supplies.packs.text == "×2", "The supply notice shows the exact pack count: " + id)
		await shot(id + "-ready"); await compare_cache(id + "-ready")
		game.combat.character_abilities.cooldown = 5.4
		h.refresh(); await settle()
		check(h.skill_state_icon.texture == UI.icon_texture("timer") and h.skill_status.visible and h.skill_status.text == "5.4s", "Cooldown switches to shared clock and exact time: " + id)
		await shot(id + "-cooldown"); await compare_cache(id + "-cooldown")
		game.radar_mode = true; h.refresh()
		check(not h.skill_icon.visible and not h.skill_state_icon.visible and not h.skill_label.visible and not h.skill_status.visible, "Regional map hides the full ability instrument: " + id)
		game.radar_mode = false; h.refresh()
		check(h.skill_icon.visible and h.skill_state_icon.visible and h.skill_status.visible, "Returning from map restores cooldown icons and time: " + id)
		game.combat.character_abilities.cooldown = 0; h.refresh()
		check(h.skill_status.visible and h.skill_status.text == "就绪" and h.skill_state_icon.texture == UI.icon_texture("confirm"), "Cooldown completion restores the ready icon and status: " + id)
	for dimensions in [Vector2i(800, 600), Vector2i(1280, 720), Vector2i(1440, 900)]:
		root.size = dimensions; await settle(); game.center = root.get_visible_rect().size * .5
		game.battle_hud.refresh(); await audit("game-shared-icons-" + str(dimensions.x), game.battle_hud)
		await shot("spider-" + str(dimensions.x))
	game.cursor_system.shutdown(); game.audio_system.shutdown(); game.particle_effects.clear(); game.queue_free(); await settle()
	var report = {"passed":checks.all(func(c): return c.passed), "checks":checks, "issues":issues, "cache_samples":samples, "captures":captures}
	FileAccess.open(OUT + "shared-icons.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify({"passed":report.passed,"checks":checks.size(),"issues":issues,"cache_samples":samples})); quit(0 if report.passed else 1)
