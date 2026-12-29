extends RefCounted
## Opt-in playtest validation, shared by editor checks and the actual EXE.
const Roster = preload("res://scripts/character_roster.gd")
const Store = preload("res://scripts/save_store.gd")
var game
var tree: SceneTree
var root: Window
var process_frame: Signal:
	get: return tree.process_frame

func _init(owner_game):
	game = owner_game;tree = game.get_tree();root = tree.root

static func isolated_profile() -> bool:
	var expected = OS.get_environment("RBPEW_TEST_SANDBOX").replace("\\", "/").to_lower() + "/"
	var actual = OS.get_user_data_dir().replace("\\", "/").to_lower() + "/"
	return expected != "/" and actual.begins_with(expected)

func quit(code: int):
	tree.quit(code)

func create_timer(seconds: float):
	return tree.create_timer(seconds)
var checks: Array = []
var captures: Array = []

func check_exit():
	print("TEST_USER_DIR=", OS.get_user_data_dir())
	for i in 120:await process_frame
	check(game.screen == "home", "Normal shipped entry point reaches home")
	await click_at(Vector2(418,661))
	check(not game.audio_system.music.playing and game.audio_system.music.stream == null, "Actual exit button stops audio")
	check(game.cursor_system.textures.is_empty(), "Actual exit button releases cursor textures")
	print(JSON.stringify({"passed":checks.all(func(item):return item.passed),"startup_exit":true,"checks":checks}))

func check(value: bool, label: String):
	checks.append({"name": label, "passed": value})
	if not value:printerr("FAIL: ", label)

func start():
	var expected = OS.get_environment("RBPEW_TEST_SANDBOX").replace("\\", "/").to_lower() + "/"
	var actual = OS.get_user_data_dir().replace("\\", "/").to_lower() + "/"
	if expected == "/" or not actual.begins_with(expected):
		printerr("ERROR: Refusing review test outside isolated user directory")
		quit(2)
		return
	print("TEST_USER_DIR=", OS.get_user_data_dir())
	call_deferred("execute")

func settle():
	for i in 4:await process_frame

func await_deployment():
	var deadline=Time.get_ticks_msec()+60000
	while game.deployment_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.deployment_active,"Deployment finishes within 60 seconds")

func click_at(point: Vector2):
	var motion = InputEventMouseMotion.new()
	motion.position = point;motion.global_position = point
	Input.parse_input_event(motion)
	await process_frame
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT;event.position = point;event.global_position = point;event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate();event.pressed = false
	Input.parse_input_event(event)
	await settle()

func capture(label: String):
	if DisplayServer.get_name() == "headless":return
	game.queue_redraw();await settle();await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	check(image != null and not image.is_empty(), "Renderer produced " + label)
	if image == null or image.is_empty():return
	var path = "user://" + label + ".png"
	check(image.save_png(path) == OK, "Saved " + label)
	captures.append(ProjectSettings.globalize_path(path))

func drag_at(from: Vector2, to: Vector2):
	var press=InputEventMouseButton.new();press.position=from;press.global_position=from;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
	Input.parse_input_event(press);await process_frame
	for i in range(1,9):
		var motion=InputEventMouseMotion.new();motion.position=from.lerp(to,i/8.0);motion.global_position=motion.position;motion.relative=(to-from)/8;motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(motion);await process_frame
	press=press.duplicate();press.position=to;press.global_position=to;press.pressed=false
	Input.parse_input_event(press);await settle()

func press_skill():
	await press_key(KEY_SPACE)

func press_key(code:int):
	var focus = root.gui_get_focus_owner()
	if focus != null:focus.release_focus()
	var motion = InputEventMouseMotion.new();motion.position = Vector2(900,450);motion.global_position = motion.position
	Input.parse_input_event(motion)
	await settle()
	var event = InputEventKey.new();event.physical_keycode = code;event.keycode = code;event.pressed = true
	Input.parse_input_event(event);await settle()
	event = event.duplicate();event.pressed = false;Input.parse_input_event(event);await settle()

func verify_navigation(id:String):
	var processing=game.is_processing();game.set_process(false)
	var zoom=game.zoom
	await press_key(KEY_TAB)
	check(game.radar_mode and game.zoom==zoom,"Actual Tab opens a separate chart in exported game: "+id)
	var map=game.tactical_radar.large;var deadline=Time.get_ticks_msec()+12000
	while not map.ready and Time.get_ticks_msec()<deadline:await process_frame
	check(map.ready,"Exported regional terrain completes: "+id)
	await capture("review-map-"+id)
	var rendered=root.get_texture().get_image();var visible_terrain=0
	var region=game.tactical_radar.large_bounds().grow(-30)
	for y in range(int(region.position.y),int(region.end.y),20):
		for x in range(int(region.position.x),int(region.end.x),20):
			if rendered.get_pixel(x,y).get_luminance()>.24:visible_terrain+=1
	check(visible_terrain>100,"Exported shader and cached frame visibly render connected terrain: "+id)
	await press_key(KEY_TAB)
	check(not game.radar_mode and game.zoom==zoom,"Actual Tab returns from the chart without camera changes: "+id)
	game.set_process(processing);game.queue_redraw()

func execute():
	root.content_scale_size = Vector2i.ZERO;root.size = Vector2i(1440,900)
	if OS.get_environment("RBPEW_TEST_EXPORTED") == "1":
		check(OS.has_feature("template") and not OS.has_feature("editor"), "Test runs in actual exported Windows executable")
	await settle()
	game.set_process(false);game.test_mode = true
	check(game.screen == "home", "Fresh executable opens directly at home")
	check(game.save.state.roster_unlocked == ["centipede"], "Fresh colleague profile starts with normal roster")
	var home_nest_buttons=game.panel.find_children("*","Button",true,false).filter(func(button):return button.is_visible_in_tree() and not button.disabled and button.text==game.db.ui("INSECT NEST","虫巢"))
	check(home_nest_buttons.size()==1,"Home exposes exactly one enabled Nest button")
	if home_nest_buttons.size()!=1:quit(1);return
	await click_at(home_nest_buttons[0].get_global_rect().get_center())
	check(game.screen == "characters", "Actual home Nest button opens character screen")
	if game.screen!="characters":quit(1);return
	var nest = game.panel.get_child(0)
	check(nest.cards.keys() == Roster.ids(), "Nest displays only Centipede and Spider")
	check(nest.stage.specimen.get_script() == preload("res://scripts/field_specimen.gd") and nest.stage.character_id == "centipede", "Nest reuses the unarmed lobby illustration")
	check(not nest.has_method("unlock_debug_characters") and not nest.has_method("play_demo"), "Nest has no debug unlock or demonstration actions")
	await capture("review-01-live-armory")
	var previous = game.save.state.duplicate(true)
	var normal_path: String = game.save.path
	await click_at(nest.cards.spider.get_global_rect().get_center())
	check(nest.preview_id == "spider" and game.save.state == previous, "Locked spider can be inspected without mutating progression")
	check(nest.unlock_panel != null and nest.unlock_progress.text == "55 / 900" and nest.purchase_button.disabled and not nest.unlock_text("spider").contains("免费"), "Nest quotes the paid 900-point spider and blocks insufficient funds")
	await capture("review-02-locked-spider")
	game.save.begin_character_run(true,"centipede")
	for i in 3:game.save.record_support_module()
	game.save.end_character_run()
	check(not game.save.character_unlocked("spider") and game.save.state.meta == previous.meta, "Support acquisition does not bypass the paid character unlock")
	game.save.state.meta = 955;nest.choose("spider");await settle()
	await click_at(nest.purchase_button.get_global_rect().get_center())
	check(game.save.state.roster_unlocked == Roster.ids() and game.save.state.meta == 55 and game.save.state.selected_character == "spider", "Actual EXE purchase spends 900 points and selects spider")
	previous = game.save.state.duplicate(true)
	game.save.path = "user://missing-armory-test-directory/save.json"
	await click_at(nest.cards.centipede.get_global_rect().get_center())
	check(game.save.state == previous and nest.status.text.contains("未能保存"), "Failed character selection save preserves profile and displays error")
	game.save.path = normal_path
	await click_at(nest.cards.spider.get_global_rect().get_center())
	previous.selected_character = "spider"
	check(game.save.state == previous, "Native character selection preserves all unrelated profile progress")
	var reloaded = Store.new(game.db, normal_path)
	check(reloaded.state.roster_unlocked == Roster.ids() and reloaded.state.selected_character == "spider", "Paid unlock and selected character reload from saved file")
	await click_at(nest.cards.spider.get_global_rect().get_center())
	check(game.save.state == previous, "Repeated character selection is safe")
	await capture("review-02-selected-spider")
	for dimensions in [Vector2i(1280,720),Vector2i(1440,900)]:
		root.size = dimensions;await settle()
		check(root.get_visible_rect().encloses(nest.stage.get_global_rect()), "Live specimen fits viewport " + str(dimensions))
		check(nest.cards.values().all(func(card):return not card.get_global_rect().intersects(nest.deploy_button.get_global_rect())), "Character rail does not cover launch action " + str(dimensions))
	game.show_menu();await settle()
	check(game.debug_unlock_button.is_visible_in_tree() and game.debug_unlock_button.text.contains("一键全开"),"Shipped home exposes the new full-unlock Debug button")
	await capture("review-05-home-full-unlock")
	await click_at(game.debug_unlock_button.get_global_rect().get_center())
	check(game.db.research.all(func(node):return node.nodeRewardsList.all(func(id):return game.save.available(id))),"Actual EXE home button unlocks every evolution tier")
	check(game.db.catalog.values().filter(func(reward):return str(reward.get("class","")).ends_with("Reward") and not reward.get("retired",false)).all(func(reward):return game.save.available(reward.id)),"Actual EXE home button unlocks and enables every active skill reward")
	check(game.db.catalog.values().filter(func(reward):return reward.get("retired",false)).all(func(reward):return not game.save.available(reward.id)),"Debug unlock keeps retired rearrangement rewards unavailable")
	check(Roster.ids().all(func(id):return game.save.character_unlocked(id)),"Full unlock includes every playable character")
	check(Store.new(game.db,normal_path).state.unlocked==game.save.state.unlocked,"Full unlock persists in an independently reloaded EXE profile")
	for id in Roster.ids():
		game.show_characters();await settle();nest = game.panel.get_child(0)
		await click_at(nest.cards[id].get_global_rect().get_center())
		check(game.save.state.selected_character == id, "Mouse selects " + id)
		check(Store.new(game.db, normal_path).state.selected_character == id, "Selection persists: " + id)
		await click_at(Vector2(1215,804))
		check(game.screen == "menu", "Deploy from Nest opens expeditions for " + id)
		await click_at(game.mission_ui.launch_button.get_global_rect().get_center())
		await await_deployment()
		check(game.screen == "game" and game.player.character_id == id, "Actual launch button starts " + id)
		check(game.player.module_cap() == int(Roster.config(id).slot_cap), "Correct mount capacity for " + id)
		check(game.battle_hud.health.icon.texture == preload("res://scripts/field_symbols.gd").texture("health"), "Exported combat shares menu health artwork: " + id)
		check(game.battle_hud.skill_icon.texture == preload("res://scripts/field_symbols.gd").texture("silk" if id == "spider" else "coil"), "Exported skill uses the character's shared generated icon: " + id)
		check(game.battle_hud.instrument_backings().size() == 2 and not game.battle_hud.buffs.visible, "Exported combat keeps the right edge clear before buffs: " + id)
		if id == "centipede":
			var hud = game.battle_hud
			var momentum = game.combat.momentum
			game.player.stats = {"11":.2,"3":-.2}
			momentum.chain = 7;momentum.remaining = momentum.CHAIN_WINDOW
			hud.refresh()
			check(hud.streak.visible and hud.streak.count == "×7" and is_equal_approx(hud.streak.get_rect().get_center().x, hud.size.x / 2), "Exported combat draws the streak in the middle")
			check(hud.buffs.visible and hud.buffs.entries.size() == 2 and hud.buffs.entries[0].value == "-20%" and hud.buffs.entries[1].value == "+20%", "Exported combat shows the real signed modifiers on the right")
			game.player.stats.clear();momentum.chain = 0;momentum.remaining = 0
			hud.refresh()
		await verify_navigation(id)
		if id == "spider":
			game.combat.spawn(game.db.pool["250"],game.player.head + Vector2(170,30))
			var enemy = game.combat.enemies.back();enemy.warp = 0.0;enemy.damageable = true;enemy.active = true
		await press_skill()
		check(game.combat.character_abilities.state().cooldown > 0, "Space activates " + id + " skill")
		match id:
			"centipede":check(game.player.coil_active, "Centipede coils")
			"spider":check(not game.combat.character_abilities.state().threads.is_empty(), "Spider connects enemy with silk")
		await capture("review-03-" + id)
		game.run.rewards.enqueue(true)
		var reward_time=float(game.run.elapsed)
		game._process(1.0/60.0);await settle()
		check(game.screen=="rewards" and game.reward_ui.buttons.size()==3,"Actual EXE automatically opens earned three-choice reward: "+id)
		game._process(0.25)
		check(game.run.elapsed==reward_time,"Three-choice reward pauses combat in exported game: "+id)
		game.postpone_rewards();await settle()
		var element=game.db.named("Core_Gun_Gatling").id
		game.player.append_segment(element);game.player.append_segment(element)
		game._process(0);await settle()
		check(game.battle_hud.build_button.is_visible_in_tree() and game.battle_hud.build_button.text=="[E] 调整身体","Exported combat keeps the assembly button visible after installation: "+id)
		if id=="centipede":
			check(not game.tutorials.has_node("BodyAssemblyGuide"),"Exported first installation has no overlay card")
			await capture("review-assembly-button")
		await press_key(KEY_E)
		check(game.screen=="build","Actual E opens equipment: "+id)
		var assembly_time=float(game.run.elapsed);game._process(.25)
		check(game.run.elapsed==assembly_time,"Actual E equipment pauses combat in the exported game: "+id)
		var ui=game.build_ui
		var mounts=ui.segment_buttons.keys();mounts.sort()
		await drag_at(ui.segment_buttons[mounts[0]].get_global_rect().get_center(),ui.segment_buttons[mounts[1]].get_global_rect().get_center())
		check(game.player.parts.size()==2 and int(game.player.parts[1].fusion_level)==2,"Exported native drag fuses mounted elements: "+id)
		check(game.screen=="build" and is_equal_approx(game.player.fusion_multiplier(1),2.2),"Exported fusion increases attack and leaves assembly open: "+id)
		for frame in 45:await process_frame
		check(ui.body_canvas.flagella.poses(int(game.player.parts[1].feedback_uid)).size()==2,"Exported evolved segment renders two flagella: "+id)
		await capture("review-04-fusion-"+id)
		# Click to inspect the evolved module, then drag the remaining reserve.
		game.player.pending=[element];ui.rebuild();await settle()
		await click_at(ui.inventory[0].get_global_rect().get_center())
		var evolved=game.player.parts[1]
		await click_at(ui.segment_buttons[int(evolved.segment)].get_global_rect().get_center())
		check(ui.selected_data.get("part")==evolved and ui.details_panel.visible and game.player.pending==[element],"Clicking an evolved module inspects it and leaves the reserve intact: "+id)
		await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.insert_targets[game.player.first_free_mount().x].get_global_rect().get_center());await settle()
		check(game.player.pending.is_empty() and game.player.parts.size()==3 and evolved.fusion_level==2,"Dragging into the hidden growth slot installs a reserve: "+id)
	await verify_ui_motion()
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	await create_timer(0.25).timeout
	game.queue_free();await settle()
	var report = {"passed": checks.all(func(item):return item.passed), "checks": checks, "captures": captures, "user_data": OS.get_user_data_dir(), "renderer": DisplayServer.get_name(), "exported": OS.has_feature("template")}
	FileAccess.open("user://windows-review-test-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)

func verify_ui_motion():
	var previous = game.save.state.duplicate(true)
	game.run.won = true
	game.run.result = {"grade":"SSS+","score":250000,"meta":250,"time":754,"kills":123,"breakdown":{1:180000,3:20000,4:10000,6:5000,9:25000,10:10000}}
	game.show_result(); await settle()
	var report = game.panel.get_node("ResultScreen")
	check(game.panel.get_meta("ui_motion_target_count",0)>0,"Exported settlement uses the shared motion controller")
	check(report.get_node("RankBadge/Glyph0") is Label,"Exported rating uses paper typography")
	check(report.get_node("Score").text=="250000" and report.get_node("MetaReward").text=="+250","Exported semantic totals remain exact during the reveal")
	await create_timer(.45).timeout
	var count = report.get_node_or_null("Score/AnimatedValue")
	check(count!=null and int(count.text)>0 and int(count.text)<250000,"Actual EXE visibly counts toward the final score")
	await capture("review-05-result-counting")
	await create_timer(1.0).timeout
	check(report.get_node("Score").visible_characters==-1 and report.get_node("Score").get_node_or_null("AnimatedValue")==null,"Exported animated tally retires at its exact total")
	check(is_equal_approx(report.get_node("RankSeal").progress,1),"Exported rating seal completes its reveal")
	check(game.save.state==previous,"Exported settlement animation does not award currency twice")
	await capture("review-06-result-finished")
	var old = weakref(report)
	await click_at(report.get_node("BaseButton").get_global_rect().get_center())
	check(game.screen=="home" and old.get_ref()==null,"Actual animated settlement Back button works and frees the old screen")
