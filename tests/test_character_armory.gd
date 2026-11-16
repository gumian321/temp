extends "res://tests/test_ui_small_windows.gd"
const OUT = "res://artifacts/quiet-nest-20261030/"
var nest
func frames(count: int):
	for i in count: await process_frame
func texts(node: Node) -> String:
	if node is CanvasItem and not node.is_visible_in_tree(): return ""
	var value = str(node.text) if node is Label or node is Button else ""
	for child in node.get_children(): value += texts(child)
	return value
func shot(name: String):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")
func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i.ZERO; root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate(); root.add_child(game); await settle()
	game.set_process(false); game.test_mode = true; game.save.fresh()
	var initial = game.save.state.duplicate(true)
	var live_parts = game.player.parts.duplicate(true)
	var lobby = game.panel.get_node("HomeSpecimen")
	var lobby_script = lobby.get_script()
	var lobby_points = lobby.body_points.duplicate()
	game.show_characters(); await frames(36); nest = game.panel.get_child(0)
	check(nest.cards.keys() == ["centipede", "spider"], "Armory contains exactly the two active characters")
	check(not texts(nest).contains("DEBUG") and not nest.has_method("unlock_debug_characters"), "Nest has no debug unlock action")
	check(nest.stage.specimen.get_script() == lobby_script and nest.stage.character_id == "centipede", "Nest reuses the lobby's actual illustration component")
	check(nest.stage.specimen.body_points == lobby_points, "Centipede has the identical lobby body curve")
	check(not nest.stage.specimen.annotations and not nest.has_method("play_demo"), "Extra annotations and both demo actions are removed")
	check(nest.find_children("*", "TextureRect", true, false).all(func(icon): return icon.texture is AtlasTexture and icon.texture.atlas.resource_path == "res://assets/ui_field/character_symbols.png"), "Every selection icon uses the generated PNG atlas with no SVG fallback")
	check(texts(nest).length() < 80, "Unlocked selection keeps visible text below 80 characters")
	check(nest.stats.mounts.get_node("Amount").text == "60" and nest.stats.health.get_node("Amount").text == "100%", "Pictogram statistics preserve actual character values")
	audit("armory-centipede", game.panel); await shot("centipede")
	await frames(60)
	check(nest.stage.specimen.clock > 0 and game.save.state == initial and game.player.parts == live_parts, "Lobby idle animation preserves profile and live run")
	await click_control(nest.cards.spider); await frames(36)
	check(nest.preview_id == "spider" and game.save.state.selected_character == "centipede", "Native click previews locked spider without selecting or unlocking it")
	check(nest.stage.specimen.get_script() == lobby_script and nest.stage.specimen.character_id == "spider", "Spider uses the lobby illustration with no weapon assembly")
	check(not texts(nest).contains("免费") and texts(nest).contains("55 / 900") and nest.purchase_button.disabled, "Locked dossier shows exact balance, purchase price and disabled purchase")
	check(texts(nest).length() < 110 and not texts(nest).contains("观看"), "Locked selection stays compact without demo buttons")
	check(nest.stats.mounts.get_node("Amount").text == "32" and nest.stats.health.get_node("Amount").text == "90%" and nest.stats.speed.get_node("Amount").text == "110%", "Icon values follow spider configuration")
	audit("armory-spider-locked", game.panel); await shot("spider-locked")
	var before_turn = nest.stage.rotation_offset
	var press = InputEventMouseButton.new(); press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true
	press.position = Vector2(350, 300); nest.stage._gui_input(press)
	var motion = InputEventMouseMotion.new(); motion.relative = Vector2(70, 0); nest.stage._gui_input(motion)
	press.pressed = false; nest.stage._gui_input(press)
	check(nest.stage.rotation_offset > before_turn, "Drag rotates the specimen")
	press.pressed = true; press.button_index = MOUSE_BUTTON_WHEEL_UP; nest.stage._gui_input(press)
	check(nest.stage.zoom_factor > 1 and nest.stage.zoom_factor <= 1.3, "Wheel zoom stays bounded")
	for key in nest.SYMBOL_KEYS:
		var texture = nest.symbol_texture(key)
		check(texture != null and texture.get_image().get_used_rect().has_area(), "Native symbol contains visible artwork: " + key)
		var picture = texture.get_image(); var mask = BitMap.new(); mask.create_from_image_alpha(picture, .08)
		var clear = true
		for x in picture.get_width(): clear = clear and not mask.get_bit(x, 0) and not mask.get_bit(x, picture.get_height() - 1)
		for y in picture.get_height(): clear = clear and not mask.get_bit(0, y) and not mask.get_bit(picture.get_width() - 1, y)
		check(clear, "Generated icon retains an uncropped transparent gutter: " + key)
	game.save.begin_character_run(true, "centipede")
	for i in 2: game.save.record_support_module()
	nest.choose("spider"); await frames(30)
	check(texts(nest).contains("55 / 900") and not game.save.character_unlocked("spider"), "Support statistics cannot change the purchase requirement")
	await shot("spider-progress")
	check(game.save.record_support_module().is_empty() and not game.save.character_unlocked("spider"), "Third normal support acquisition cannot grant a free spider")
	game.save.end_character_run();game.save.state.meta = 899;nest.choose("spider");await frames(30)
	check(nest.purchase_button.disabled and texts(nest).contains("899 / 900"), "One-point shortfall keeps the purchase disabled")
	var purchase_path = game.save.path;game.save.state.meta = 955;game.save.path = "user://missing-armory-directory/save.json";nest.choose("spider")
	var before_purchase = game.save.state.duplicate(true);nest.purchase_spider()
	check(game.save.state == before_purchase and nest.status.text.contains("未能保存"), "Failed purchase save retains currency and locked character")
	game.save.path = purchase_path;nest.choose("spider");await frames(30)
	await click_control(nest.purchase_button);await frames(30)
	check(game.save.state.meta == 55 and game.save.state.selected_character == "spider", "Native purchase spends 900 points and selects spider")
	var reloaded = load("res://scripts/save_store.gd").new(game.db, game.save.path)
	check(reloaded.state.selected_character == "spider" and reloaded.character_unlocked("spider"), "Selected character and earned unlock survive reload")
	check(nest.unlock_panel == null and not nest.status.visible, "Unlocked spider hides completed challenge and routine footer text")
	await shot("spider-selected")
	var path = game.save.path; game.save.path = "user://missing-armory-directory/save.json"
	nest.choose("centipede")
	check(game.save.state.selected_character == "spider" and nest.status.text.contains("未能保存"), "Failed selection save rolls back and offers a retry")
	nest.deploy()
	check(game.screen == "characters", "Failed save prevents deploying a different character")
	game.save.path = path; nest.choose("spider"); await frames(30)
	for dimensions in [Vector2i(800, 600), Vector2i(1280, 720), Vector2i(1440, 900)]:
		root.size = dimensions; await frames(12); audit("armory-" + str(dimensions), game.panel)
		check(root.get_visible_rect().encloses(nest.stage.get_global_rect()) and root.get_visible_rect().encloses(nest.deploy_button.get_global_rect()), "Stage and launch fit " + str(dimensions))
		await shot("spider-" + str(dimensions.x))
	root.content_scale_size = Vector2i(1440, 900); root.size = Vector2i(960, 600); await frames(12)
	audit("armory-stretched", game.panel)
	root.content_scale_size = Vector2i.ZERO; root.size = Vector2i(1440, 900); await frames(12)
	await click_control(nest.deploy_button)
	check(game.screen == "menu" and game.save.state.selected_character == "spider", "Native launch opens expeditions with the selected spider")
	game.start_run(); game.set_process(false)
	check(game.player.character_id == "spider" and game.player.module_cap() == 32 and game.player.parts.size() == 1, "Actual new run uses spider without granting sample equipment")
	game.cursor_system.shutdown(); game.audio_system.shutdown(); game.particle_effects.clear(); game.queue_free(); await settle()
	var report = {"passed": checks.all(func(c): return c.passed), "checks": checks, "issues": issues}
	FileAccess.open(OUT + "validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify({"passed": report.passed, "checks": checks.size(), "issues": issues})); quit(0 if report.passed else 1)
