extends SceneTree

const Run = preload("res://scripts/rogue/rogue_run.gd")
const Game = preload("res://scripts/rogue/rogue_game.gd")
const Catalog = preload("res://scripts/rogue/rogue_catalog.gd")
const Ironjaw = preload("res://scripts/rogue/rogue_ironjaw.gd")
const Gear = preload("res://scripts/rogue/rogue_gear_art.gd")
const Lightning = preload("res://scripts/rogue/rogue_lightning_art.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const UI = preload("res://scripts/game_ui.gd")
var checks = 0
var failures = 0

func _initialize():
	call_deferred("run_tests")

func check(ok: bool, message: String):
	checks += 1
	if ok: return
	failures += 1
	printerr("FAIL: ", message)

func settle():
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func mouse_at(point: Vector2, pressed: bool):
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.pressed = pressed
	Input.parse_input_event(event)

func click_at(point: Vector2):
	mouse_at(point, true)
	await process_frame
	mouse_at(point, false)
	await settle()

func drag_at(from: Vector2, to: Vector2):
	mouse_at(from, true)
	await process_frame
	var previous = from
	for i in range(1, 9):
		var point = from.lerp(to, i / 8.0)
		var motion = InputEventMouseMotion.new()
		motion.position = root.get_final_transform() * point
		motion.global_position = motion.position
		motion.relative = root.get_final_transform().basis_xform(point - previous)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(motion)
		previous = point
		await process_frame
	check(root.gui_is_dragging(), "native drag is active before release")
	mouse_at(to, false)
	await settle()

func pixel_count(region: Rect2, color: Color) -> int:
	var image = root.get_texture().get_image()
	var scale = Vector2(image.get_size()) / root.get_visible_rect().size
	var rect = Rect2i(Rect2(region.position * scale, region.size * scale)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var rgb = Vector3(color.r, color.g, color.b)
	var hits = 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var pixel = image.get_pixel(x, y)
			if Vector3(pixel.r, pixel.g, pixel.b).distance_to(rgb) < .065: hits += 1
	return hits

func run_tests():
	root.size = Vector2i(1440, 900)
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	await settle()
	game.show_combination_trials()
	await settle()
	check(game.panel.find_children("Trial_*", "Button", true, false).size() == Catalog.LINKS.size(), "every link trial is reachable")
	for character in ["centipede", "spider"]:
		game.save.select_character(character)
		game.begin_run()
		await settle()
		check(game.run.cave is Ironjaw and game.player.character_id == character, "the chosen body starts in Ironjaw")
		await test_starter(game)
		await test_recipe_feedback(game, character)
		await test_full_assembly(game, character)
		for key in Catalog.LINKS:
			var parts: Array = Catalog.LINKS[key].parts
			game.start_combination_trial(key)
			var run = game.run
			check(run.links.get(parts[0], "") == key and run.links.get(parts[1], "") == key, "ready trial: %s %s" % [character, key])
			check(run.enemies.any(func(enemy): return run.view_rect().has_point(enemy.pos) and run.line_clear(run.pos, enemy.pos)),
				"trial starts with a visible target in open space: %s %s" % [character, key])
			if key == "hunter_nest":
				check(run.enemies.any(func(enemy): return enemy.kind == "elite"), "hunter and nest trial has an eligible elite target")
			if Catalog.LINKS[key].has("fusion"):
				game.show_build()
				await settle()
				var keep: int = game.player.module_index(parts[0])
				game.build_ui.segment_buttons[int(game.player.parts[keep].segment)].pressed.emit()
				var recipe = game.build_ui.recipe_panel.get_node("Recipe_" + key)
				var button = recipe.get_node_or_null("ChangeFusion")
				check(button != null and not button.disabled, "available fusion is on the matching recipe card")
				var head_stage: int = run.head_volley_stage()
				if button != null: button.pressed.emit()
				await settle()
				var fused: String = Catalog.LINKS[key].fusion
				check(run.build.keys() == [fused] and run.head_volley_stage() == head_stage and run.body.parts.size() == 2, "fusion frees a slot and retains head progress")
				check(game.build_ui.get_node("SegmentCapacity").text == "体节 1/25"
					and game.build_ui.selected_data.part.id == fused and game.build_ui.details_panel.current_rank.text == "当前 4 阶",
					"fusion updates the shared count and selects its result")
				check(parts.all(func(id): return id not in Catalog.legal(run.build, {}, true)), "fused parts leave the reward pool")
				check_fused_attack(run, fused)
				if key == "hunter_nest":
					for id in Catalog.CARDS:
						if id not in parts: run.equip_card(id, 1)
					check(run.build.size() == 24 and run.split_mount(fused) > 0, "one free slot allows a fusion to split on a long body")
					var refit_position: Vector2 = run.pos
					run.pos = Vector2(250, 0)
					game.build_ui.refresh_controls()
					check(game.build_ui.recipe_panel.get_node_or_null("SplitFusion") == null,
						"split is absent outside staging: " + character)
					run.pos = refit_position
					game.build_ui.refresh_controls()
				var split = game.build_ui.recipe_panel.get_node_or_null("SplitFusion")
				if split != null: split.pressed.emit()
				check(split != null and parts.all(func(id): return run.lv(id) == 4), "the contextual split action returns both four-rank parts")
				if key == "hunter_nest": check(run.build.size() == 25, "splitting fills the final shared slot")
				await settle()
	test_battle_links()
	test_impact_recipes()
	test_hunter_lightning_on_boss()
	for key in ["chain_hunter", "chain_orb"]:
		await test_lightning_trial(game, key)
	await test_live_combination_trial(game)
	await test_skill_range(game)
	await test_swarm_range(game)
	await test_ironjaw_attacks(game)
	test_encounter_pressure()
	await test_drain_sign(game)
	test_route()
	test_player_corner_movement()
	await test_assembly_capacity(game)
	await test_reserve(game)
	await test_mystery_pickup(game)
	test_first_stage_drops()
	test_body_damage()
	await test_passive_auras(game)
	test_major_plates()
	await test_final_boss(game)
	await test_pickup_handoff(game)
	await test_gold_shop(game)
	await test_base_gold(game)
	game.start_run("centipede", 85, true)
	game.radar_mode = true
	game.tactical_radar.queue_redraw()
	await settle()
	game.queue_free()
	await settle()
	print("EXPEDITION_CHECKS=",checks," FAILURES=",failures)
	quit(int(failures > 0))

func test_starter(game):
	var run = game.run
	var id: String = run.starter_organ
	check(game.screen == "game" and run.build.is_empty() and run.gear_drops.size() == 1 and run.choices.is_empty(), "opening starts in play with one unmounted drop")
	check(game.loot_tray.visible and game.loot_tray.slots.is_empty(), "play HUD shows the clickable four-slot equipment tray")
	Input.action_press("move_right")
	for i in 48:
		game._process(1.0 / 60)
		if not run.reserve.is_empty(): break
	Input.action_release("move_right")
	check(run.reserve.size() == 1 and run.lv(id) == 0 and run.gear_drops.is_empty(), "physical pickup waits in the reserve")
	var tray = game.loot_tray
	check(tray.flights.size() == 1 and tray.slots[0].id == id and run.picked_gear[0].slot == 0, "pickup flies to the actual occupied slot")
	tray._process(tray.FLIGHT_TIME + .01)
	check(tray.flights.is_empty() and tray.pulses.has(0), "landing lights only the matching slot")
	check(run.level == 1 and run.state == "running" and run.choices.is_empty() and not game.battle_hud.fuel.visible
		and game.battle_hud.supplies.packs.visible, "the campaign shows its gold balance instead of experience")
	for i in 8:
		if game.screen == "build": break
		game._process(.10)
	await settle()
	var builder = game.build_ui
	check(game.screen == "build" and run.state == "paused" and run.build.is_empty(), "only the starter safely opens equipment after the flight")
	check(builder.inventory.size() == 1 and builder.inventory[0].payload.id == id, "old equipment UI shows the picked-up item")
	if builder.inventory.is_empty(): return
	var mount: int = builder.lead_mount.action.before
	var target = builder.insert_targets[mount]
	check(builder.lead_mount.mode == "install" and target.mouse_filter == Control.MOUSE_FILTER_STOP, "opening shows a clickable receiving socket")
	check(builder.details_panel.visible and builder.details_panel.condition.text == "当前耐久 44/44"
		and builder.details_panel.current_rank.text == "当前 1 阶" and builder.details_panel.description == null,
		"the selected reserve organ always has only durability and rank")
	check(not builder.get_children().any(func(node):
		return (node is Label and node.text == "缩放") or (node is Button and node.text in ["+", "−", "二合"])),
		"the expedition header has no zoom or fusion controls")
	var canvas = builder.body_canvas
	var payload = builder.inventory[0].payload
	if game.player.character_id == "spider":
		await click_at(target.get_global_rect().get_center())
	else:
		await drag_at(builder.inventory[0].get_global_rect().get_center(), target.get_global_rect().get_center())
	await settle()
	check(run.lv(id) == 1 and game.player.module_index(id) > 0 and run.reserve.is_empty(), "dragging to a chosen mount installs the starter")
	game.finish_building()
	check(game.screen == "game" and run.state == "running", "closing equipment returns directly to the fight")

func recipe_requirements_match(recipe, adjacent: bool, ranked: bool) -> bool:
	var position: Label = recipe.get_node("LinkAdjacency")
	var rank: Label = recipe.get_node("LinkRank")
	return recipe.get_node_or_null("LinkStatus") == null and position.text == "挂点相邻" and rank.text == "任一节达到 2 阶" \
		and position.get_theme_color("font_color") == (Gear.GREEN if adjacent else UI.MUTED) \
		and rank.get_theme_color("font_color") == (Gear.GREEN if ranked else UI.MUTED)

func test_recipe_feedback(game, character: String):
	game.start_run(character, 85, true)
	var run = game.run
	run.gear_drops.clear()
	run.equip_card("chain", 1)
	run.equip_card("haste", 1)
	game.show_build()
	await settle()
	var builder = game.build_ui
	var chain_mount: int = run.body.segment_index(run.body.module_index("chain"))
	builder.segment_buttons[chain_mount].pressed.emit()
	var recipe = builder.recipe_panel.find_child("Recipe_chain_hunter", false, false)
	if recipe == null:
		check(false, "the selected chain shows the hunter recipe")
		game.finish_building()
		return
	check(recipe.ranks.y == 0 and recipe.find_child("Track_chain_hunter", true, false) == null,
		"the missing partner keeps its slot and no longer offers a drop pin: " + character)
	check(recipe_requirements_match(recipe, false, false) and recipe.tooltip_text.contains("裂甲猎虫"),
		"a missing partner shows two dim conditions and can be identified on hover")
	run.reserve.append({"id": "hunter", "rank": 1})
	builder.rebuild()
	await settle()
	recipe = builder.recipe_panel.find_child("Recipe_chain_hunter", false, false)
	check(recipe.partner_in_tray and recipe_requirements_match(recipe, false, false), "the card marks the partner in the tray without a status line")
	var mount = chain_mount + 1
	if character == "spider":
		mount = run.body.spider_mount(run.body.spider_leg_for_mount(chain_mount), 1)
	builder.drop(builder.insert_targets[mount].target, builder.inventory[0].payload)
	await settle()
	recipe = builder.recipe_panel.find_child("Recipe_chain_hunter", false, false)
	check(recipe.condition == Run.LinkRequirement.RANK and run.links.is_empty() and recipe_requirements_match(recipe, true, false),
		"adjacent rank-one partners show both requirements with only the rank pending: " + character)
	run.currency = 6
	builder.refresh_controls()
	builder.upgrade_button.pressed.emit()
	await settle()
	recipe = builder.recipe_panel.find_child("Recipe_chain_hunter", false, false)
	check(recipe.linked and run.links.get("hunter") == "chain_hunter" and recipe.tooltip_text.contains("额外雷伤")
		and recipe_requirements_match(recipe, true, true),
		"upgrading one part shows the actual link and its effect: " + character)
	if DisplayServer.get_name() != "headless":
		Motion.finish(builder.body_canvas)
		await settle()
		check(pixel_count(recipe.get_global_rect(), Gear.GREEN) > 20, "the active tile draws a green connector")
		var connector = Rect2(builder.body_canvas.get_global_rect()).grow(-22)
		check(pixel_count(connector, Gear.GREEN) > 20, "both bodies draw the real link in green")
		root.size = Vector2i(960, 600)
		await settle()
		var recipe_rank: Rect2 = recipe.get_global_transform() * Rect2(24, 83, 40, 21)
		var chain_part: Dictionary = run.body.parts[run.body.module_index("chain")]
		var canvas = builder.body_canvas
		var at: Vector2 = canvas.world_to_view(canvas.display_poses[int(chain_part.feedback_uid)].point)
		var rank_y: float = at.y + canvas.organ_badge_width(canvas.zoom) * .5 + 4.0
		var mounted_rank: Rect2 = canvas.get_global_transform() * Rect2(at.x - 20.0, rank_y, 40, 24)
		var recipe_pixels = pixel_count(recipe_rank, Gear.PAPER)
		var mounted_pixels = pixel_count(mounted_rank, Gear.PAPER)
		check(recipe_pixels > 12 and mounted_pixels > 12,
			"both rank labels render readable text in a small window: %s (%d / %d)" % [character, recipe_pixels, mounted_pixels])
		root.size = Vector2i(1440, 900)
		await settle()
	var separated_mount: int = game.player.segment_count() + 1
	if character == "spider":
		separated_mount = run.body.spider_mount(7, 0)
	var hunter: Dictionary = run.body.parts[run.body.module_index("hunter")]
	builder.drop(builder.insert_targets[separated_mount].target, {"kind": "mounted", "part": hunter})
	await settle()
	recipe = builder.recipe_panel.find_child("Recipe_chain_hunter", false, false)
	check(recipe.condition == Run.LinkRequirement.ADJACENCY and run.links.is_empty() and recipe_requirements_match(recipe, false, true),
		"moving a partner away marks adjacency pending and keeps the completed rank: " + character)
	game.finish_building()

func test_pickup_handoff(game):
	game.start_run("centipede", 85, true)
	var run = game.run
	run.gear_drops.clear()
	run.equip_card("chain", 1)
	run._drop_gear(Vector2(88, 0), "hunter")
	game.update_source_hud()
	await settle()
	var tray = game.loot_tray
	check(run.gear_drops.size() == 1 and run.gear_drops[0].id == "hunter" and tray.slots.is_empty(),
		"the regular drop stays on the floor until the head picks it up")
	for i in 40:
		game.run.tick(1.0 / 60, Vector2.RIGHT)
		if not game.run.picked_gear.is_empty(): break
	game.world_layer.sync(0)
	game.update_source_hud()
	game.update_gear_pickup_feedback(0)
	check(tray.flights.size() == 1 and tray.flights[0].id == "hunter", "the pickup flies to the tray")
	tray._process(tray.FLIGHT_TIME + .01)
	game.run.tick(.9, Vector2.ZERO)
	game.update_gear_pickup_feedback(.9)
	check(game.screen == "game" and run.lv("hunter") == 0, "later pickups stay in play and never auto-equip")
	game.radar_mode = true
	game.update_source_hud()
	check(not tray.visible, "the pickup tray is absent from the full map")
	game.radar_mode = false
	game.update_source_hud()
	await click_at(tray.get_global_rect().get_center())
	check(game.screen == "build" and game.build_ui.selected_data.id == "hunter" and game.build_ui.lead_mount.action.before == 2,
		"clicking the battle tray preselects the pickup and marks its partner's adjacent socket")
	game.finish_building()

func test_assembly_capacity(game):
	game.start_run("centipede", 85, true)
	var run = game.run
	run.state = "paused"
	for id in ["nest", "pool", "hunter", "chain"]:
		run.reserve.append({"id": id, "rank": 1})
		run.mount_reserve(0, run.body.segment_count() + 1, false)
	run.state = "running"
	run.reserve.append({"id": "lance", "rank": 1})
	run.reserve.append({"id": "haste", "rank": 1})
	game.show_build()
	await settle()
	var builder = game.build_ui
	check(builder.get_node("SegmentCapacity").text == "体节 4/25" and builder.get_node("SegmentTypes").text == "主动 4 · 被动 0",
		"the header shows the shared limit and the current mix")
	check(builder.inventory[0].get_node("OrganName").text == Catalog.name_of("lance")
		and builder.inventory[0].get_node("OrganKind").text == "主动 · 1 阶"
		and builder.inventory[1].get_node("OrganName").text == Catalog.name_of("haste")
		and builder.inventory[1].get_node("OrganKind").text == "被动 · 1 阶",
		"unselected reserve cards show their own names, type, and rank")
	check(builder.inventory[0].item_texture == Gear.texture(game.db, "lance")
		and builder.inventory[0].item_texture != Gear.texture(game.db, "blade_fused"),
		"the reserve uses the new atlas and the fusion has a distinct icon")
	if DisplayServer.get_name() != "headless":
		Motion.finish(builder.inventory_scroll)
		root.size = Vector2i(800, 600)
		await settle()
		for card in builder.inventory:
			var caption = card.get_node("OrganName")
			check(card.get_global_rect().encloses(caption.get_global_rect())
				and pixel_count(caption.get_global_rect(), Gear.PAPER) > 16,
				"the reserve title is readable in a small window: " + caption.text)
		root.size = Vector2i(1440, 900)
		await settle()
	builder.inventory[0].pressed.emit()
	var tail = builder.insert_targets[game.player.segment_count() + 1]
	check(builder.get_node("ReserveMountHelp").text.contains("安装主动体节") and builder.lead_mount.action == tail.target,
		"a fifth active organ highlights the tail as a new segment")
	if DisplayServer.get_name() == "headless":
		tail.pressed.emit()
		await settle()
	else:
		await drag_at(builder.inventory[0].get_global_rect().get_center(), tail.get_global_rect().get_center())
	check(run.lv("lance") == 1 and run.build.size() == 5 and Catalog.count_slots(run.build, "active") == 5
		and builder.get_node("SegmentCapacity").text == "体节 5/25", "adding the fifth active keeps the original four")
	builder.inventory[0].pressed.emit()
	check(builder.get_node("ReserveMountHelp").text.contains("安装被动体节") and builder.lead_mount.mode == "install",
		"a passive organ uses the same free slots")
	tail = builder.insert_targets[game.player.segment_count() + 1]
	tail.pressed.emit()
	await settle()
	check(run.lv("haste") == 1 and builder.get_node("SegmentCapacity").text == "体节 6/25"
		and builder.get_node("SegmentTypes").text == "主动 5 · 被动 1", "installing a passive updates both counts")
	var hunter_mount: int = game.player.segment_index(game.player.module_index("hunter"))
	builder.segment_buttons[hunter_mount].pressed.emit()
	var recipe = builder.recipe_panel.get_node("Recipe_hunter_nest")
	check(recipe.condition == Run.LinkRequirement.ADJACENCY and recipe_requirements_match(recipe, false, false),
		"separated rank-one partners show both pending requirements before any move")
	check(builder.find_child("ChangeFusion", true, false) == null, "locked fusion has no disabled action or header guidance")
	run.stage_cleared = true
	builder.refresh_controls()
	check(builder.find_child("ChangeFusion", true, false) == null,
		"clearing the stage does not show a fusion action while the recipe and ranks are still unavailable")
	run.stage_cleared = false
	var nest: Dictionary = game.player.parts[game.player.module_index("nest")]
	builder.drop(builder.insert_targets[hunter_mount].target, {"kind": "mounted", "part": nest})
	await settle()
	recipe = builder.recipe_panel.get_node("Recipe_hunter_nest")
	check(recipe.condition == Run.LinkRequirement.RANK and not recipe.linked and recipe_requirements_match(recipe, true, false),
		"moving the nest next to the hunter completes adjacency and leaves the same rank requirement visible")
	run.currency = run.organ_upgrade_cost("hunter")
	builder.segment_buttons[hunter_mount].pressed.emit()
	builder.upgrade_button.pressed.emit()
	await settle()
	recipe = builder.recipe_panel.get_node("Recipe_chain_hunter")
	var activate = recipe.get_node("Activate_chain_hunter")
	check(run.links.is_empty() and activate.text == "启用联动", "competing recipes offer an explicit activation button")
	activate.pressed.emit()
	recipe = builder.recipe_panel.get_node("Recipe_chain_hunter")
	check(run.links.get("hunter") == "chain_hunter" and recipe.linked and recipe_requirements_match(recipe, true, true),
		"choosing a recipe activates it on the body")
	game.finish_building()

func test_full_assembly(game, character: String):
	game.start_run(character, 85, true)
	var run = game.run
	run.gear_drops.clear()
	run.state = "victory"
	check(run.continue_endless(), "the campaign can continue collecting parts in endless mode")
	for id in Catalog.CARDS:
		if id != "salve": run.equip_card(id, 1)
	check(run.build.size() == 24 and game.player.parts.size() == 25, "both bodies can carry 24 different organs")
	var elite = run.spawn_enemy("elite", false, 0.0, true, run.pos)
	elite.hp = 0.0
	run._cleanup_deaths()
	run._pickup_gear()
	check(run.reserve.size() == 1 and run.reserve[0].id == "salve", "an endless elite can drop the final missing organ")
	game.show_build()
	await settle()
	var builder = game.build_ui
	var insertion = builder.insert_targets.get(builder.lead_mount.get("action", {}).get("before", -1))
	check(builder.get_node("SegmentCapacity").text == "体节 24/25" and insertion != null, "the 25th mount is available on " + character)
	if insertion == null:
		game.finish_building()
		return
	await click_at(insertion.get_global_rect().get_center())
	check(game.player.parts.size() == 26 and run.lv("salve") == 1 and run.reserve.is_empty()
		and builder.get_node("SegmentCapacity").text == "体节 25/25", "the equipment screen mounts the final organ on " + character)
	var view = Rect2(Vector2.ZERO, builder.body_canvas.size)
	check(builder.segment_buttons.size() == 25 and builder.segment_buttons.values().all(func(button): return view.encloses(button.get_rect())),
		"the equipment preview fits all 25 mounted parts on " + character)
	check(not Catalog.has_free_slot(run.build, "active", true) and not Catalog.has_free_slot(run.build, "passive", true),
		"the shared limit is full at 25")
	game.finish_building()
	if character == "centipede":
		run.hp = 60.0
		run.hurt(20.0)
		check(is_equal_approx(run.hp, 40.8), "hard carapace reduces incoming damage")
		run.loot.clear()
		run.add_loot(run.pos, 10.0, "heal")
		run._update_loot(.016)
		check(is_equal_approx(run.hp, 51.8), "the salve organ increases healing crystal recovery")
	var before: Vector2 = run.pos
	run._move_body(.1, Vector2.RIGHT)
	check(run.pos != before and run.body.parts.size() == 26, "a fully equipped body still moves and keeps every part")

func test_reserve(game):
	game.start_run("centipede", 85, true)
	var run = game.run
	run.gear_drops.clear()
	for id in ["chain", "orb", "lance", "blade", "critical", "conductor", "magnet", "stride", "infection", "vitality"]:
		run.equip_card(id, 2)
	for i in 4: run._drop_gear(Vector2.ZERO, "haste")
	run.tick(.016, Vector2.ZERO)
	check(run.reserve.size() == 4, "the reserve fills to four slots")
	run._drop_gear(run.pos, "pool")
	run.tick(.016, Vector2.ZERO)
	check(run.gear_drops.size() == 1 and run.gear_drops[0].id == "pool" and run.state == "running", "ordinary gear waits on the ground while the reserve is full")
	run.state = "paused"
	check(run.sell_reserve(0) == 4, "a spare can be sold to make room")
	run.state = "running"
	run.tick(.016, Vector2.ZERO)
	check(run.reserve.size() == 4 and run.gear_drops.is_empty(), "the dropped organ stays available for a later pickup")
	game.show_build()
	await settle()
	var builder = game.build_ui
	var payload = builder.inventory[3].payload
	var other: int = run.body.segment_index(run.body.module_index("orb"))
	var canvas = builder.body_canvas
	var target = builder.segment_buttons[other]
	var action: Dictionary = canvas.target_at(canvas.world_to_view(target.world), payload)
	check(action.kind == "merge" and builder.can_drop(action, payload), "dropping on a body slot previews a swap")
	builder.drop(action, payload)
	await settle()
	check(run.lv("pool") == 1 and run.lv("orb") == 0 and run.reserve[3].id == "orb" and run.reserve[3].rank == 2,
		"manual swap keeps the removed rank")
	check(run.links.get("chain","") == "chain_pool", "adjacent organs link after the manual swap")
	run.reserve[0] = {"id":"pool","rank":1}
	check(run.mount_reserve(0, other, true) and run.lv("pool") == 2, "a same-name item raises the mounted rank")
	run.currency = 16
	check(run.upgrade_with_currency("pool") and run.lv("pool") == 3 and run.currency == 0, "gold upgrades the selected organ once")
	check(not run.upgrade_with_currency("pool") and run.lv("pool") == 3, "an unaffordable upgrade leaves rank intact")
	game.finish_building()

func test_mystery_pickup(game):
	game.start_run("centipede", 331, true)
	var run = game.run
	run.gear_drops.clear()
	run._drop_first_organ(Vector2(88, 0), "mine_elite")
	check(run.gear_drops[0].id == Run.MYSTERY_DROP and run.state == "running", "an elite reward waits on the floor as a question mark")
	run._pickup_gear()
	check(run.state == "running", "the question mark opens only after the head reaches it")
	run._drop_first_organ(Vector2.ZERO, "stone_elite")
	game._process(.016)
	check(game.screen == "rewards" and run.state == "choice" and run.choices.size() == 3
		and game.reward_ui.revealing and not game.reward_ui.board.visible, "pickup starts the reveal before showing the choices")
	var selected: String = run.choices[0]
	check(run.choices.all(func(id): return run.choices.count(id) == 1), "the mystery offers three distinct choices")
	check(selected in [run.starter_organ, run.starter_partner()] and run.choices.slice(1) == ["feast", "ore"],
		"the first-stage mystery offers one suitable weapon, repair, and gold")
	game.pick(0)
	game.show_build()
	check(run.reserve.is_empty() and game.screen == "rewards", "the opening animation keeps clicks and hotkeys from claiming early")
	await create_timer(.82).timeout
	check(game.reward_ui.board.visible and not game.reward_ui.revealing, "three cards are available after the reveal")
	game.pick(0)
	check(game.screen == "game" and run.reserve[0].id == selected and run.lv(selected) == 0,
		"one chosen module enters the tray and combat resumes")
	for i in range(1, Run.RESERVE_CAPACITY): run.reserve.append({"id": "haste", "rank": 1})
	run._drop_first_organ(Vector2.ZERO, "brood_elite")
	run._pickup_gear()
	var overflow: String = run.choices[0]
	check(run.choose(0) and run.gear_drops.any(func(item): return item.id == overflow)
		and run.reserve.size() == Run.RESERVE_CAPACITY, "a full tray keeps the chosen organ on the floor")
	run.gear_drops.clear()
	for i in 160:
		var foe = run.spawn_enemy("grunt", false, 0.0, true, Vector2(205, 0))
		foe.hp = 0.0
	run._cleanup_deaths()
	check(not run.gear_drops.is_empty() and run.gear_drops.size() <= Run.MAX_COMMON_ORGAN_DROPS
		and run.gear_drops.all(func(item): return item.get("common", false) and Catalog.CARDS.has(item.id)),
		"ordinary kills can drop additional real parts with a floor cap")

func test_first_stage_drops():
	var run = Run.new()
	run.start(4015, "centipede", true, null, true)
	var starter: String = run.starter_organ
	var partner: String = run.starter_partner()
	var pool: Array = run._first_stage_organs()
	var enemy = {"pos": run.pos}
	run.gear_drops.clear()
	run.equip_card(starter, 1)
	for attempt in 320: run._drop_common_organ(enemy, false)
	check(run.gear_drops.size() == 1 and run.gear_drops[0].id == starter,
		"a first-stage burst drops one familiar upgrade and exposes no extra skill")
	run.elapsed = run.next_first_common_organ_at - .01
	run.gear_drops.clear()
	for attempt in 160: run._drop_common_organ(enemy, false)
	check(run.gear_drops.is_empty(), "collecting a common part does not reset the first-stage drop interval")

	run.body.parts[1].hp = 0.0
	run._sever_destroyed_organs()
	for attempt in 160: run._drop_common_organ(enemy, false)
	check(run.lv(starter) == 0 and run.gear_drops.size() == 1 and run.gear_drops[0].id in [starter, partner],
		"losing the last weapon bypasses the interval for one familiar spare")

	run.gear_drops.clear()
	run._drop_first_organ(run.pos, "outpost")
	check(run.gear_drops.size() == 1 and run.gear_drops[0].id == partner,
		"the outpost offers the starter's linked partner")
	run.gear_drops.clear()
	for id in pool: run.equip_card(id, 1)
	for burst in 4:
		run.elapsed += Run.FIRST_COMMON_ORGAN_INTERVAL
		for attempt in 320: run._drop_common_organ(enemy, false)
	check(run.gear_drops.size() == Run.FIRST_COMMON_ORGAN_LIMIT
		and run.gear_drops.all(func(item): return item.id in pool),
		"first-stage ordinary drops are capped on the floor and only use the four planned organs")

	for id in pool: run.equip_card(id, Catalog.MAX_LEVEL)
	run.gear_drops.clear()
	run._drop_first_organ(run.pos, "husk")
	check(run.gear_drops.is_empty() and run.first_gear_sources.get("husk") == "coin"
		and run.loot.any(func(drop): return drop.kind == "coin" and drop.value == Run.FIRST_REWARD_COINS),
		"a completed first-stage build gets coins from a side boss rather than unrelated equipment")
	run._open_mystery("king")
	check(run.choices == ["feast", "ore", "refresh"], "an exhausted first-stage loot pool offers three resource rewards")
	run.choose(1)
	run._enter_next_stage()
	enemy.pos = run.pos
	for attempt in 160: run._drop_common_organ(enemy, false)
	check(not run.gear_drops.is_empty() and run.gear_drops.all(func(item): return item.id not in pool),
		"second-stage kills immediately regain access to other skill families")

func test_body_damage():
	var run = Run.new()
	run.start(552, "centipede", true, null, true)
	for id in ["chain", "haste", "lance"]: run.equip_card(id, 1)
	var middle: Dictionary = run.body.parts[run.body.part_at(2)]
	var tail: Dictionary = run.body.parts[run.body.part_at(3)]
	var identity: int = tail.feedback_uid
	var at: Vector2 = middle.position
	tail.hp -= 11.0
	var remaining: float = tail.hp
	for i in 2:
		var shot = run.hostile_shot(at + Vector2(0, -64), Vector2.DOWN * 640.0, 80.0)
		check(run._advance_hostile(shot, .20) and run.hp == run.max_hp, "an incoming round hits the segment independently of the head")
		run.elapsed += Run.ORGAN_HIT_GRACE + .01
	run._sever_destroyed_organs()
	check(run.build == {"chain": 1} and run.body.detached_module_count() == 1 and run.body.has_detached_organ("lance"),
		"the broken middle piece disappears and the living rear piece stops contributing damage")
	check(not run.equip_card("lance", 1), "a detached piece keeps its identity and slot until recovered")
	run.body.head = run.body.detached_fragments[0].poses[0].point
	run.body.history = run.cave.initial_trail(run.body.head, Vector2.RIGHT)
	run.body.motion.reset()
	run.body.refresh_positions()
	for frame in 150:
		if run.build.has("lance"): break
		run._move_body(1.0 / 60.0, Vector2.ZERO)
	check(run.build == {"chain": 1, "lance": 1} and run.body.parts[2].feedback_uid == identity
		and is_equal_approx(run.body.parts[2].hp, remaining), "returning reconnects the original wounded module")
	run.hurt_area(run.body.parts[2].position, 13.0, 14.0)
	check(run.body.parts[2].hp < remaining, "area attacks independently damage the reconnected module")
	run._repair_organs(10.0)
	check(run.body.parts[2].hp > remaining - 14.0 * .8, "repair restores the connected body")

func test_passive_auras(game):
	game.start_run("centipede", 552, true)
	var run = game.run
	var head: Dictionary = run.body.parts[0]
	for id in ["carapace", "haste", "conductor", "salve"]:
		check(run.equip_card(id, 1), "aura fixture equips " + id)
	check(run.active_auras.keys() == ["carapace", "haste"], "only ongoing auras with a recipient appear in combat")
	check(run.equip_card("chain", 1), "an electrical weapon supplies a recipient for conductor")
	check(run.auras_for(head.id) == ["carapace", "haste"] and run.auras_for("carapace") == ["carapace"]
		and run.auras_for("chain") == ["carapace", "haste", "conductor"],
		"head, passive and weapon parts receive their own aura counts")
	var strip = game.battle_hud.get_node("ActiveAuras")
	game.update_source_hud()
	check(strip.visible and strip.ids == ["carapace", "haste", "conductor"]
		and strip._get_tooltip(Vector2(32, 46)).contains(Catalog.name_of("carapace")),
		"the combat strip lists each effective aura once, with its effect on hover")
	var weapon: Dictionary = run.body.parts[run.body.module_index("chain")]
	if DisplayServer.get_name() != "headless": await test_aura_floor_glow(game, weapon)
	weapon.hp -= 8.0
	game.show_build()
	await settle()
	var builder = game.build_ui
	builder.segment_buttons[int(weapon.segment)].pressed.emit()
	check(builder.details_panel.visible and builder.details_panel.condition.text == "当前耐久 36/44"
		and builder.details_panel.current_rank.text == "当前 1 阶" and builder.details_panel.title == null,
		"the selected weapon shows real durability and rank without a description or aura count")
	builder.cancel_selection()
	check(builder.details_panel.visible and builder.details_panel.condition.text == "当前耐久 —/—",
		"the status footer stays in place when selection is cleared")
	game.finish_building()
	await settle()
	strip = game.battle_hud.get_node("ActiveAuras")
	run.add_loot(run.pos, 12.0, "heal")
	run._update_loot(.01)
	check(weapon.hp == weapon.max_hp and weapon.get("salve_glow_until", 0.0) > run.elapsed
		and not head.has("salve_glow_until") and not run.active_auras.has("salve"),
		"the healing glow appears only on a part that was repaired and adds no permanent aura")
	var support: Dictionary = run.body.parts[run.body.module_index("haste")]
	support.hp = 0.0
	run._sever_destroyed_organs()
	game.update_source_hud()
	check(run.active_auras.keys() == ["carapace"] and strip.ids == ["carapace"]
		and run.auras_for("chain").is_empty(), "a break removes both lost sources and disconnected recipients from the aura display")
	run.body.head = run.body.detached_fragments[0].poses[0].point
	run.body.history = run.cave.initial_trail(run.body.head, Vector2.RIGHT)
	run.body.motion.reset()
	run.body.refresh_positions()
	for frame in 150:
		if run.build.has("chain"): break
		run._move_body(1.0 / 60.0, Vector2.ZERO)
	game.update_source_hud()
	check(run.auras_for("chain") == ["carapace", "conductor"] and run.auras_for(head.id) == ["carapace"]
		and strip.ids == ["carapace", "conductor"], "reattachment restores only the effects of surviving modules")

func test_aura_floor_glow(game, weapon: Dictionary):
	var run = game.run
	run.body.refresh_positions()
	game.world_layer.sync(0.0)
	await settle()
	var lit = root.get_texture().get_image()
	var saved: Dictionary = run._part_auras
	run._part_auras = {}
	game.world_layer.queue_redraw()
	await settle()
	var unlit = root.get_texture().get_image()
	run._part_auras = saved
	game.world_layer.queue_redraw()
	var support: Dictionary = run.body.parts[run.body.module_index("carapace")]
	for side in [-1.0, 1.0]:
		var bright = aura_floor_delta(game.world_layer, weapon, side, lit, unlit)
		var faint = aura_floor_delta(game.world_layer, support, side, lit, unlit)
		check(faint > .022 and bright > faint + .035,
			"combat aura lights exposed floor on both sides and separates the tiers (%.3f / %.3f)" % [faint, bright])

func aura_floor_delta(layer, part: Dictionary, side: float, lit: Image, unlit: Image) -> float:
	var scale = Vector2(lit.get_size()) / root.get_visible_rect().size
	var at: Vector2 = layer.world(part.position + Vector2(0.0, side * 39.0).rotated(part.body_angle))
	var center = Vector2i((at * scale).round())
	var sum = 0.0
	for y in range(center.y - 4, center.y + 5):
		for x in range(center.x - 4, center.x + 5):
			sum += lit.get_pixel(x, y).get_luminance() - unlit.get_pixel(x, y).get_luminance()
	return sum / 81.0

func test_major_plates():
	var run = Run.new()
	run.start(901, "centipede", true, null, true)
	run.pos = run.stage_room + Vector2(-175, 0)
	run._spawn_boss(0, run.stage_room)
	var king: Dictionary = run.boss
	king.emerging = 0.0
	check(run.has_campaign_goal() and run.campaign_goal_position() == king.pos and not run.has_stage_portal(),
		"the objective is the living boss before the portal exists")
	check(run.deal(king, 50000.0, "storm") == 0.0 and king.hp == king.max_hp, "the king guards its shell until an attack leaves an opening")
	run.body.sealed_x = INF
	run.body.head = run.stage_exit
	run._move_body(.016, Vector2.ZERO)
	Run.Boss.begin_recovery(king, Run.Boss.MAJOR_OPEN_TIME)
	Run.Boss.step(run, king, .016)
	run._update_director(.016)
	check(run.major_player_withdrawn() and not Run.Boss.shell_open(king) and run.stage == 0 and not run.stage_cleared,
		"the player can walk out of the arena while the boss guards the stage exit")
	run.pos = run.stage_room + Vector2(-175, 0)
	king.windup = .018
	run.warn("slam", king.pos, Vector2.ZERO, 85.0, .010, king.uid)
	run.warn("slam", king.pos, Vector2.ZERO, 85.0, .031, king.uid)
	run._update_warnings(.016)
	check(not Run.Boss.shell_open(king), "the first beat keeps the plate closed")
	run._update_warnings(.016)
	check(Run.Boss.shell_open(king), "the final warning opens the plate even when the clocks end one frame apart")
	for window in Run.Boss.MAJOR_PLATES:
		Run.Boss.begin_recovery(king, Run.Boss.MAJOR_OPEN_TIME)
		run.deal(king, 50000.0, "blade")
		check(king.plates == Run.Boss.MAJOR_PLATES - window - 1, "a high-damage punish breaks just one plate")
		check(run.deal(king, 50000.0, "storm") == 0.0, "the next plate waits for a fresh opening")
		check(Run.Boss.major_phase(king) == mini(3, 1 + floori((window + 1) / 2.0)), "each pair of armor breaks advances the phase")
	check(king.hp <= 0.0, "all six openings are required even with overwhelming damage")
	king.pos = run.stage_room + Vector2(91.0, -24.0)
	var corpse: Vector2 = king.pos
	run._cleanup_deaths()
	check(run.has_stage_portal() and run.stage_exit == corpse and run.campaign_goal_position() == corpse,
		"the portal and the compass use the boss's actual death position")
	run.pos = corpse
	run._update_director(.016)
	check(run.stage == 0, "the opening animation allows the player to get out of the portal")
	run.elapsed = run.portal_opens_at + .01
	run._update_director(.016)
	run._pickup_gear()
	check(run.stage == 0 and run.state == "choice" and run.choices.size() == 3 and not run.portal_armed,
		"a mystery reward opens before the player can take the portal")
	run.choose(run.choices.find("ore"))
	run._update_director(.016)
	check(run.stage == 0, "closing the reward does not auto-enter a portal the player is standing in")
	run.pos = corpse - Vector2(100.0, 0.0)
	run._update_director(.016)
	run.pos = corpse
	run._update_director(.016)
	check(run.stage == 1 and not run.has_stage_portal() and run.campaign_goal_position() == run.stage_room,
		"re-entering the portal replaces the objective with the next area's boss")

func test_final_boss(game):
	game.start_run("centipede", 555, true)
	var run = game.run
	for stage in 3: run._enter_next_stage()
	game.world_layer.reset_for_run()
	place_in_cave(game, run.stage_room + Vector2(-182.0, 0.0))
	run._spawn_boss(3, run.stage_room)
	var tyrant: Dictionary = run.boss
	tyrant.emerging = 0.0
	check(tyrant.max_hp >= 70000 and game.world_layer.major_sprites.size() == 6, "the final boss has its own three sprites and a deep health pool")
	var expected_patterns = [["fracture"], ["fracture", "fracture", "fracture"], ["ring", "slam", "fracture"]]
	for phase in range(1, 4):
		tyrant.plates = 8 - 2 * phase
		tyrant.hp = tyrant.plates * tyrant.max_hp / Run.Boss.MAJOR_PLATES
		tyrant.windup = 0.0
		tyrant.recover = 0.0
		tyrant.attack_clock = 0.0
		run.warnings.clear()
		run._move_enemies(.016)
		check(tyrant.phase == phase and run.warnings.map(func(warning): return warning.kind) == expected_patterns[phase - 1],
			"the tyrant telegraphs a different sequence in phase %d" % phase)
		game.update_source_hud()
		game.world_layer.sync(0.0)
		check(game.battle_hud.goal_label.visible and game.battle_hud.major_boss_bar
			and game.battle_hud.escort_status.text.begins_with("第 %d 阶段" % phase), "the compass and boss HUD show the encounter phase")
		await settle()
		if DisplayServer.get_name() != "headless":
			check(pixel_count(game.battle_hud.encounter_health_rect(), Color("8e2638")) > 150, "the crimson boss health meter renders")
		run._update_warnings(.80)
		check(not Run.Boss.shell_open(tyrant), "the tyrant's armor stays closed during the tell")
		run._update_warnings(.52)
		check(not Run.Boss.shell_open(tyrant), "the early beat of a tyrant combo stays guarded")
		run._update_warnings(1.0)
		check(Run.Boss.shell_open(tyrant), "the tyrant opens after the last blow")

func place_in_cave(game, at: Vector2, facing: Vector2 = Vector2.RIGHT):
	var run = game.run
	run.pos = at
	run.facing = facing
	run.body.head = at
	run.body.facing = facing
	run.body.history = run.cave.initial_trail(at, facing)
	game.world_layer.camera = at
	game.world_layer.sync(0.0)
	game.update_source_hud()

func test_gold_shop(game):
	game.start_run("centipede", 85, true)
	var run = game.run
	var shops: PackedVector2Array = run.cave.shop_positions()
	var shop: Vector2 = shops[0]
	check(not game.shop_prompt.visible, "the shop prompt is hidden away from the merchant")
	game.show_shop()
	check(game.screen == "game", "the shop cannot open remotely")
	var junction = Ironjaw.world(Ironjaw.MERGE)
	var gate_approach = Ironjaw.world(Ironjaw.GATE_JOIN)
	var radius: float = run.body.collision_radius(0)
	check(run.cave.clear_segment(junction, shop, radius) and junction.distance_to(shop) < Run.SHOP_REACH,
		"the first shop is accessible from the mid-stage junction")
	check(run.cave.clear_segment(gate_approach, shops[1], radius) and shops[1].x < run.body.sealed_x,
		"the second shop is accessible before opening the boss gate")
	run.equip_card("chain", 1)
	place_in_cave(game, shop - Vector2(111, 0))
	for i in Run.ORDINARY_COIN_INTERVAL:
		var grunt = run.spawn_enemy("grunt", false, 0.0, true, run.pos)
		grunt.room_enemy = "merge"
		grunt.hp = 0.0
		if i == 0:
			run._cleanup_deaths()
			check(run.loot.any(func(drop): return drop.kind == "coin"), "the first ordinary room enemy already pays a coin")
	run._cleanup_deaths()
	check(run.loot.any(func(item): return item.kind == "coin" and item.value == 1)
		and not run.loot.any(func(item): return item.kind == "xp") and run.currency == 0,
		"room enemies leave coins to collect and do not drop experience")
	run.elapsed += Run.COIN_PICKUP_DELAY + .01
	run._update_loot(.016)
	check(run.currency == 1 and run.coin_pickup == 1, "the player collects the dropped gold once")
	run.hp = 45.0
	check(game.shop_prompt.visible and game.shop_prompt.text == "F", "the nearby shop has a clickable icon and key cue")
	await settle()
	await click_at(game.shop_prompt.get_global_rect().get_center())
	check(game.screen == "shop" and run.state == "paused", "clicking the cue opens the shop and pauses combat")
	if game.screen != "shop": return
	var heal = game.panel.find_child("BuyShopHeal", true, false)
	var rank = game.panel.find_child("ShopUpgrade_chain", true, false)
	var balance = game.panel.find_child("ShopBalance", true, false)
	check(heal.disabled and rank.disabled and not run.buy_shop_heal() and not run.upgrade_with_currency("chain", true),
		"unaffordable purchases leave the balance, health and ranks alone")
	game.close_shop()
	var elite = run.spawn_enemy("elite", false, 0.0, true, run.pos)
	elite.hp = 0.0
	run._cleanup_deaths()
	run.elapsed += Run.COIN_PICKUP_DELAY + .01
	run._update_loot(.016)
	check(run.currency == 4, "the elite payout and the ordinary drop use the same balance")
	game.show_shop()
	await settle()
	rank = game.panel.find_child("ShopUpgrade_chain", true, false)
	balance = game.panel.find_child("ShopBalance", true, false)
	await click_at(rank.get_global_rect().get_center())
	check(run.lv("chain") == 2 and run.currency == 0 and rank.disabled and balance.text == "0",
		"the live shop upgrades the selected organ and spends the displayed discounted price")
	game.close_shop()
	run.hp = 45.0
	run.currency = 12
	place_in_cave(game, Vector2(shops[1]).move_toward(gate_approach, 99.0))
	var shop_key = InputEventKey.new()
	shop_key.physical_keycode = KEY_F
	shop_key.pressed = true
	game._input(shop_key)
	check(game.screen == "shop", "the shop key also opens the merchant before the boss gate")
	if game.screen != "shop": return
	await settle()
	check(game.panel.find_child("ShopUpgrade_chain", true, false).disabled, "both merchants share the used offer")
	heal = game.panel.find_child("BuyShopHeal", true, false)
	await click_at(heal.get_global_rect().get_center())
	check(is_equal_approx(run.hp, 80.0) and run.currency == 7 and heal.disabled and not run.buy_shop_heal(),
		"healing restores the shown amount and can be bought once in this cave")
	game.close_shop()
	if DisplayServer.get_name() != "headless": await test_mineral_sweep(game)

func test_base_gold(game):
	test_base_migration()
	var original = game.base_progress
	var path = "user://ironjaw-base-suite.cfg"
	game.base_progress = Game.BaseProgress.new(path)
	var budget = Game.BaseProgress.STARTER_PRICE * 2 + 20 + 45 + 80 + 30 + 25 + 15 + 20 + 7
	check(not game.base_progress.choose_starter("orb") and not game.base_progress.buy_specialization("orb"),
		"an unowned specialization cannot be equipped or bought without gold")
	game.start_run("centipede", 718, true)
	var run = game.run
	run.add_loot(run.pos + Vector2(32, 0), 2, "coin")
	run.loot[-1].pull = true
	run._enter_next_stage()
	check(run.currency == 2 and run.loot.is_empty(), "a coin already being collected follows the player to the next cave")
	var elite = run.spawn_enemy("elite", false, 0.0, true, run.pos)
	elite.hp = 0.0
	run._cleanup_deaths()
	run.spawn_nest(run.pos)
	run.nests[-1].hp = 0.0
	run._update_nests(.01)
	check(run.loot.any(func(drop): return drop.kind == "coin" and drop.value == 6)
		and not run.loot.any(func(drop): return drop.kind == "xp"), "later caves also drop gold without blue experience")
	run.currency = budget
	run.state = "victory"
	game.show_result()
	check(game.base_progress.gold == 0 and run.currency == budget,
		"opening the victory report leaves gold available for endless play")
	game.continue_endless()
	check(game.run == run and run.endless and game.base_progress.gold == 0, "continuing endless does not bank the active balance")
	game.show_pause()
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "block a save attempt inside isolated user data")
	game.show_menu()
	check(game.screen == "pause" and game.run == run and run.currency == budget
		and game.base_progress.gold == 0 and game.panel.has_node("GoldSaveStatus"), "a failed deposit preserves the run and its gold")
	check(DirAccess.remove_absolute(path + ".tmp") == OK, "restore the isolated save destination")
	game.show_menu()
	game.show_menu()
	check(game.screen == "home" and game.run == null and game.base_progress.gold == budget
		and Game.BaseProgress.new(path).gold == game.base_progress.gold, "returning to base saves the balance exactly once")
	await settle()
	var menu_button = game.panel.get_node("BaseUpgrade")
	await click_at(menu_button.get_global_rect().get_center())
	check(game.screen == "base_upgrade"
		and game.panel.find_children("BuySpecialization_*", "Button", true, false).size() == Catalog.ACTIVES.size(),
		"every starter skill has its own offer")
	root.size = Vector2i(960, 600)
	await settle()
	var visible = root.get_visible_rect()
	check(game.panel.find_children("BuySpecialization_*", "Button", true, false).all(
		func(button): return visible.encloses(button.get_global_rect())), "all weapon offers fit a small window")
	root.size = Vector2i(1440, 900)
	await settle()
	await click_base_action(game, "BuySpecialization_orb")
	check(game.base_progress.specializations == ["orb"] and game.base_progress.gold == budget - Game.BaseProgress.STARTER_PRICE
		and game.panel.find_child("BuySpecialization_orb", true, false).disabled,
		"buying one weapon unlocks only that skill and deducts its own price")
	await click_base_action(game, "BuySpecialization_blade")
	await click_base_action(game, "BaseTab_survival")
	for expected_cost in [20, 45, 80]:
		var before_gold: int = game.base_progress.gold
		await click_base_action(game, "BuyUpgrade_health")
		check(game.base_progress.gold == before_gold - expected_cost, "health costs exactly %d at this tier" % expected_cost)
	check(game.panel.find_child("BuyUpgrade_health", true, false).disabled and not game.base_progress.buy_upgrade("health"),
		"max-rank upgrades cannot be bought twice")
	await click_base_action(game, "BuyUpgrade_defense")
	await click_base_action(game, "BaseTab_mobility")
	await click_base_action(game, "BuyUpgrade_dash")
	await click_base_action(game, "BaseTab_logistics")
	await click_base_action(game, "BuyUpgrade_coin_range")
	await click_base_action(game, "BuyUpgrade_crystal_repair")
	var saved = Game.BaseProgress.new(path)
	check(saved.gold == 7 and saved.specializations == ["orb", "blade"] and saved.selected_starter.is_empty()
		and saved.ranks == {"health": 3, "defense": 1, "dash": 1, "coin_range": 1, "crystal_repair": 1},
		"deductions, individual specializations and all five upgrade ranks survive reopening")
	game.base_progress = saved
	game.show_characters()
	await settle()
	var picker: OptionButton = game.panel.find_child("CampaignStarter", true, false)
	check(picker.item_count == 3 and picker.selected == 0 and picker.get_item_metadata(1) == "orb"
		and picker.get_item_metadata(2) == "blade", "deployment offers random and only purchased skills")
	picker.select(1)
	picker.item_selected.emit(1)
	check(Game.BaseProgress.new(path).selected_starter == "orb", "the selected starter survives reopening")
	await click_base_action(game, "DeployCharacter")
	check(game.run.currency == 0 and game.run.gear_drops.size() == 1 and game.run.gear_drops[0].id == "orb"
		and game.run.gear_drops[0].rank == 2 and game.run.starter_organ == "orb",
		"deploying gives exactly the selected rank-two starter")
	test_base_combat_effects(game.run)
	game.run.currency = 4
	game.show_pause()
	game.begin_run()
	check(game.base_progress.gold == 11 and game.run.currency == 0 and game.run.gear_drops[0].id == "orb"
		and game.run.gear_drops[0].rank == 2, "redeploying settles the gold and remembers the specialization")
	game.show_menu()
	game.show_characters()
	picker = game.panel.find_child("CampaignStarter", true, false)
	check(picker.get_item_metadata(picker.selected) == "orb",
		"deployment opens with the persistent choice")
	picker.select(0)
	picker.item_selected.emit(0)
	game.begin_run()
	check(game.run.gear_drops[0].rank == 1 and game.run.max_hp == 124.0, "random deploys at rank one with survival upgrades active")
	game.start_combination_trial("chain_orb")
	check(game.run.max_hp == Run.STARTING_HEALTH, "practice uses the normal unmodified stats")
	game.run.currency = 40
	game.show_menu()
	check(game.base_progress.gold == 11, "trial gold cannot be brought back to the base")
	game.base_progress = original

func click_base_action(game, name: String):
	var button = game.panel.find_child(name, true, false)
	check(button != null and not button.disabled, "action is available: " + name)
	if button != null and not button.disabled: await click_at(button.get_global_rect().get_center())

func test_base_migration():
	var path = "user://ironjaw-base-legacy-suite.cfg"
	var config = ConfigFile.new()
	config.set_value("base", "gold", 12)
	config.set_value("base", "starter_rank", 2)
	check(config.save(path) == OK, "prepare the isolated legacy global-starter save")
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "simulate an unwritable migration destination")
	var pending = Game.BaseProgress.new(path)
	check(pending.gold == 42 and pending.specializations.is_empty(), "the old purchase has one refund even when the write cannot finish")
	check(DirAccess.remove_absolute(path + ".tmp") == OK, "allow the migration to be retried")
	var migrated = Game.BaseProgress.new(path)
	check(migrated.gold == 42 and Game.BaseProgress.new(path).gold == 42,
		"the atomic migration gives a one-time 30-gold refund upon reopening")
	var guard = path + ".lock"
	check(DirAccess.make_dir_absolute(guard) == OK, "prepare an isolated in-progress write")
	var marker = FileAccess.open(guard.path_join(str(OS.get_process_id())), FileAccess.WRITE)
	check(marker != null, "prepare the active write owner marker")
	if marker != null: marker.close()
	check(not migrated.deposit(8) and migrated.gold == 42, "a second writer cannot overwrite a held profile")
	DirAccess.remove_absolute(guard.path_join(str(OS.get_process_id())))
	DirAccess.remove_absolute(guard)
	check(migrated.deposit(8) and Game.BaseProgress.new(path).gold == 50, "a retried deposit saves precisely once")

func test_base_combat_effects(run):
	check(run.hp == 124.0 and run.max_hp == 124.0, "the three health tiers give a full 124-health head on departure")
	run.equip_card("carapace", 1)
	var organ: Dictionary = run.body.parts[run.body.module_index("carapace")]
	var before: float = organ.hp
	run.hurt(20.0)
	run._hurt_organ(organ, 20.0)
	check(is_equal_approx(run.hp, 124.0 - 20.0 * .96 * .96) and is_equal_approx(organ.hp, before - 16.0 * .96 * .96),
		"base defense reduces real head and segment hits and combines with carapace")
	run.equip_card("vitality", 1)
	check(run.max_hp == 142.0, "the base health bonus survives in-run equipment changes")
	run.tick(.016, Vector2.ZERO, true)
	check(is_equal_approx(run.dash_cd, 3.8), "the dash uses its purchased cooldown")
	run.add_loot(run.pos + Vector2(140, 0), 1, "coin")
	run.add_loot(run.pos + Vector2(140, 0), 1, "ore")
	run.elapsed += Run.COIN_PICKUP_DELAY + .01
	run._update_loot(.016)
	check(run.loot.any(func(drop): return drop.kind == "coin" and drop.pull)
		and run.loot.any(func(drop): return drop.kind == "ore" and not drop.pull),
		"only gold moves at the extended pickup distance")
	run.hp = 60.0
	organ.hp = 10.0
	run.add_loot(run.pos, 10, "heal")
	run._update_loot(.016)
	check(is_equal_approx(run.hp, 70.0) and is_equal_approx(organ.hp, 18.25),
		"a healing crystal adds bonus segment repair and its ordinary head healing")

func test_mineral_sweep(game):
	var run = game.run
	var terrain = game.world_layer.terrain_layer
	var vein: Dictionary = Ironjaw.VEINS[0]
	var at = Ironjaw.world(vein.at)
	var player_at = Ironjaw.world(vein.approach)
	run.gear_drops.clear()
	run.loot.clear()
	place_in_cave(game, player_at, player_at.direction_to(at))
	var region = Rect2i(Rect2(game.world_layer.world(at) - Vector2.ONE * 95, Vector2.ONE * 190))
	var path_choice: bool = terrain.use_unified_pass
	for unified in [true, false]:
		terrain.use_unified_pass = unified
		terrain.details.queue_redraw()
		await settle()
		run.elapsed = 0.0
		game.world_layer.sync(0.0)
		await settle()
		var before = root.get_texture().get_image().get_region(region)
		check(terrain.unified_pass.visible == unified, "both production terrain passes are exercised")
		run.elapsed = 1.28
		game.world_layer.sync(0.0)
		await settle()
		var after = root.get_texture().get_image().get_region(region)
		var gold = 0
		var swept = 0
		for y in before.get_height():
			for x in before.get_width():
				var a = before.get_pixel(x, y)
				var b = after.get_pixel(x, y)
				if a.r - a.b < .12 and b.r - b.b < .12: continue
				gold += 1
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > .10: swept += 1
		print("MINERAL_SHEEN unified=", unified, " gold=", gold, " swept=", swept)
		check(gold > 90 and swept > 32, "native cave terrain shows moving gold glints with unified = " + str(unified))
	terrain.use_unified_pass = path_choice

func check_fused_attack(run, id: String):
	# Isolate the high-health target used to measure the fused attack.
	run.enemies.clear()
	var enemy = run.spawn_enemy("elite", false, 0.0, true, Vector2(150, 0))
	enemy.hp = 10000.0
	enemy.max_hp = enemy.hp
	run._rebuild_grid()
	var interval: float = run._cast_fusion(id)
	for frame in 84:
		run.elapsed += 1.0 / 60
		run._update_shots(1.0 / 60)
		run._update_zones(1.0 / 60)
	check(interval > 0.0 and enemy.hp < enemy.max_hp, "fused organ deals damage: " + id)
	if id == "plague_fused":
		check(run.zones.size() == 1 and run.zones[0].deep, "corrosion leaves one deep pool")
		run.reserve.append({"id":"split_pools","rank":1})
		check(run.use_reserve(0), "corrosion modification can be learned at the equipment page")
		run._cast_fusion(id)
		for frame in 84:
			run.elapsed += 1.0 / 60
			run._update_shots(1.0 / 60)
		check(run.zones.size() == 2 and is_equal_approx(float(run.zones[0].corrosion_gain), .10), "split-pool mode creates two weaker pools")

func test_battle_links():
	for key in Catalog.LINKS:
		var run = Run.new()
		run.start(843, "centipede", true, null, true)
		run.state = "running"
		run.hp = 10000
		for id in Catalog.LINKS[key].parts: run.equip_card(id, 3)
		var origin: Vector2 = run.cast_origin(Catalog.LINKS[key].parts[0])
		for i in range(1, 19):
			var at = Vector2.from_angle(i * 2.39996323) * (74.0 + i * 3) + origin
			at = run.clip_to_cave(origin, at, 22)
			var enemy = run.spawn_enemy("elite" if i == 1 else "grunt", false, 0, true, at)
			enemy.hp = 10000
			enemy.max_hp = 10000
			enemy.speed = 0.0
			enemy.damage = 0.0
			enemy.emerging = 0.0
		for i in 440:
			var axis = Vector2.RIGHT if key == "blade_pool" and i % 90 < 32 else Vector2.ZERO
			run.tick(1.0 / 60, axis)
		check(run.link_events.get(key, 0) > 0, "combat triggered: " + key)

func test_hunter_lightning_on_boss():
	var run = Run.new()
	run.start(994, "centipede", true, null, true)
	run.equip_card("chain", 2)
	run.equip_card("hunter", 1)
	run._spawn_boss(0, Vector2(175, -20))
	run.boss.emerging = 0.0
	Run.Boss.begin_recovery(run.boss, Run.Boss.MAJOR_OPEN_TIME)
	run._rebuild_grid()
	run._cast_hunters(1)
	var volley_shots = run.shots.duplicate()
	var hp_before: float = run.boss.hp
	for frame in 30:
		run.elapsed += 1.0 / 60.0
		run._update_shots(1.0 / 60.0)
	check(volley_shots.all(func(shot): return not shot.has("chain")) and run.boss.hp < hp_before
		and run.link_events.get("chain_hunter", 0) == 1 and run.effects.any(func(effect): return effect.kind == "hunter_lightning"),
		"one hunter volley produces one visible strike against a lone boss")

func test_impact_recipes():
	var run = Run.new()
	run.start(827, "centipede", true, null, true, true)
	run.set_training_loadout("shell_lance", 2, "single", true, false)
	var target = run.enemies[0]
	var rear = run.spawn_enemy("grunt", false, 0, true, target.pos + Vector2(125, 0))
	rear.hp = 1000.0
	run._rebuild_grid()
	run._cast_shell(2)
	var shot = run.shots[0]
	run._projectile_hit(shot, target, target.pos, run.view_rect())
	var drills = run.shots.filter(func(projectile): return projectile.visual == "bone_drill")
	check(drills.size() == 1 and drills[0].hit.has(target.uid), "the shell tears free one drill that skips the original contact")
	if not drills.is_empty():
		var drill: Dictionary = drills[0]
		var from: Vector2 = drill.pos
		rear.pos = from + Vector2(drill.velocity).normalized() * 138.0
		run.shots = [drill]
		run._rebuild_grid()
		var before: float = rear.hp
		for frame in 42:
			run.elapsed += 1.0 / 60
			run._update_shots(1.0 / 60)
		check(rear.hp < before and run.shots.is_empty()
			and run.effects.filter(func(effect): return effect.kind == "shell_shatter").size() == 2,
			"a drill hits the back row and shatters at the end of its path")

	run = Run.new()
	run.start(828, "centipede", true, null, true, true)
	run.set_training_loadout("cleave_blade", 2, "single", true, false)
	var victim = run.enemies[0]
	var flank = run.spawn_enemy("grunt", false, 0, true, victim.pos + Vector2(32, 65))
	flank.hp = 1000.0
	run._rebuild_grid()
	check(run._cast_cleave(2) and victim.hp < victim.max_hp and run.cleave_bites.size() == 1
		and run.effects.any(func(effect): return effect.kind == "cleave_sweep"), "the front crescent draws and hits before the jaw closes")
	var before_snap: float = flank.hp
	for frame in 11: run.tick(1.0 / 60.0, Vector2.ZERO)
	check(flank.hp < before_snap and flank.knock.dot(Vector2(flank.pos).direction_to(victim.pos)) > 0.0
		and run.effects.any(func(effect): return effect.kind == "jaw_snap"), "closing jaws deal real secondary damage and pull toward impact")

	run = Run.new()
	run.start(829, "spider", true, null, true, true)
	run.set_training_loadout("prism_orb", 2, "single", true, false)
	var struck = run.enemies[0]
	var effects_seen: Dictionary = {}
	for round in 12:
		run.shots.clear()
		run._cast_prism(2)
		check(run.shots.size() == 1 and run.shots[0].visual == "prism_bolt", "the linked prism compresses the whole volley into a guided bolt")
		if run.shots.is_empty(): continue
		var bolt: Dictionary = run.shots[0]
		struck.hp = struck.max_hp
		run._projectile_hit(bolt, struck, struck.pos, run.view_rect())
		effects_seen[bolt.family] = run.effects.back().kind
	check(effects_seen == {"storm": "prism_freeze", "blade": "prism_rend", "plague": "prism_venom"}
		and struck.prism_frozen_until > run.elapsed and struck.bleed >= 5.0 and run.zones.size() > 0,
		"prism impacts cover distinct stun, bleed, and lingering acid effects")

func test_lightning_trial(game, key: String):
	game.save.select_character("centipede")
	game.start_combination_trial(key)
	await settle()
	var pair: Dictionary = game.run.build.duplicate()
	var starting_targets: Array = game.run.enemies.filter(func(enemy): return enemy.has("practice_anchor")).map(func(enemy): return enemy.pos)
	var switch = game.range_hud.get_node_or_null("RangeLinkSwitch")
	check(not starting_targets.is_empty() and switch != null and switch.text.ends_with("开"), "lightning trial immediately provides the target formation")
	var active_damage = 0.0
	var active_procs = 0
	var fx_kind = "hunter_lightning" if key == "chain_hunter" else "storm_network"
	for linked in [true, false]:
		var run = game.run
		var damage_before: float = run.damage_done
		var saw_fx = false
		var saw_relay_projectile = false
		for i in 150:
			run.tick(1.0 / 60.0, Vector2.ZERO)
			saw_relay_projectile = saw_relay_projectile or run.shots.any(func(shot): return shot.visual == "relay_arc")
			if linked and not saw_fx and run.effects.any(func(effect): return effect.kind == fx_kind):
				saw_fx = true
				game.world_layer.sync(0.0)
				await settle()
				if DisplayServer.get_name() != "headless":
					var center: Vector2 = root.get_visible_rect().size * .5
					var tint = Lightning.SKY if key == "chain_hunter" else Lightning.RELAY
					check(pixel_count(Rect2(center - Vector2(300, 240), Vector2(600, 420)), tint) > 45,
						"the renderer visibly distinguishes the lightning effect: " + key)
		if linked:
			active_procs = int(run.link_events.get(key, 0))
			active_damage = run.damage_done - damage_before
			check(saw_fx and active_procs > 0 and (key != "chain_orb" or saw_relay_projectile), "the new attack plays in the ordinary combat path")
			switch.pressed.emit()
			await settle()
			var active_targets = game.run.enemies.filter(func(enemy): return enemy.has("practice_anchor")).map(func(enemy): return enemy.pos)
			for target in game.run.practice_respawns: active_targets.append(target.anchor)
			check(game.run == run and game.run.build == pair and active_targets.size() == starting_targets.size()
				and starting_targets.all(func(point): return point in active_targets)
				and game.run.links.is_empty(), "the switch retains the original target positions and pending respawns")
		else:
			check(not run.effects.any(func(effect): return effect.kind == fx_kind) and not saw_relay_projectile
				and run.link_events.get(key, 0) == 0 and active_damage > run.damage_done - damage_before,
				"disabled link has no signature effect and does less damage in the same trial")
			print("LIGHTNING_TRIAL=", key, " ON_DAMAGE=", roundi(active_damage), " OFF_DAMAGE=", roundi(run.damage_done - damage_before),
				" PROCS=", active_procs)

func test_live_combination_trial(game):
	game.start_combination_trial("shell_lance")
	await settle()
	var run = game.run
	var hud = game.range_hud
	var panel = game.panel
	var targets: Array = run.enemies.duplicate()
	await click_at(hud.get_node("RangePreset_prism_orb").get_global_rect().get_center())
	await click_at(hud.get_node("RangeRank_3").get_global_rect().get_center())
	check(game.screen == "game" and game.run == run and game.range_hud == hud and game.panel == panel
		and run.cave is Ironjaw and run.enemies == targets and run.build == {"prism": 3, "orb": 3}
		and run.links.get("prism") == "prism_orb", "Ironjaw trials change recipe and rank in the same battle and keep their targets")
	await click_at(hud.get_node("RangeMode_skill").get_global_rect().get_center())
	await click_at(hud.get_node("RangeRank_2").get_global_rect().get_center())
	await click_at(hud.get_node("RangePreset_cleave").get_global_rect().get_center())
	check(game.run == run and run.lv("cleave") == 2 and not run.training_head, "the visible skill card isolates its melee attack")
	var damage_before: float = run.damage_done
	if DisplayServer.get_name() != "headless":
		var at: Vector2 = game.world_layer.world(run.pos)
		var bounds = Rect2(at - Vector2(220, 185), Vector2(440, 370))
		var ink = Color("cf2c27")
		var before_slash = pixel_count(bounds, ink)
		run.tick(1.0 / 60.0, Vector2.ZERO)
		for i in 3: run.tick(1.0 / 60.0, Vector2.ZERO)
		game.world_layer.sync(0.0)
		await settle()
		var after_slash = pixel_count(bounds, ink)
		print("CLEAVE_INK_PIXELS=", before_slash, ",", after_slash)
		check(after_slash > before_slash + 60, "switching to cleave paints an obvious ink blade by the player")
	else:
		run.tick(1.0 / 60.0, Vector2.ZERO)
	check(run.damage_done > damage_before and run.effects.any(func(effect): return effect.kind == "cleave_sweep"),
		"the cleave card immediately swings and damages targets at rank two without head fire")

func test_skill_range(game):
	game.show_menu()
	await settle()
	var entry = game.panel.get_node_or_null("DebugSkillRange")
	check(entry is Button, "home exposes a direct DEBUG skill range button")
	if entry == null: return
	Motion.finish(entry)
	await click_at(entry.get_global_rect().get_center())
	check(game.run != null and game.run.training and game.run.cave is Run.SkillRange and game.screen == "game"
		and game.run.links.get("hunter") == "chain_hunter" and game.run.gear_drops.is_empty()
		and not game.tactical_radar.visible, "DEBUG opens the practice cave with the test skill already mounted")
	if game.range_hud == null: return
	var run = game.run
	var hp: float = run.hp
	run.hurt(50)
	for i in 120:
		game._process(1.0 / 60.0)
	check(run.hp == hp and run.metric.casts.get("core", 0) == 0 and run.link_events.get("chain_hunter", 0) > 0
		and run.damage_done > 0 and game.range_hud.tally.text.contains("DPS"), "the clean single-target trial records damage without head fire")
	if DisplayServer.get_name() != "headless":
		await settle()
		var range_left: Vector2 = game.world_layer.world(Vector2(-150, 176))
		var bounds = Rect2(range_left - Vector2(190, 4), Vector2(440, 10))
		check(pixel_count(bounds, Color("59645e")) > 12 and game.world_layer.terrain_layer.visible,
			"the practice lane and cave walls render")
	for window in [Vector2i(960, 600), Vector2i(1440, 900)]:
		root.size = window
		await settle()
		var visible = root.get_visible_rect()
		var target: Vector2 = game.world_layer.world(run.enemies[0].pos)
		check(visible.encloses(game.range_hud.get_global_rect()) and visible.has_point(target)
			and not game.range_hud.get_global_rect().has_point(target), "range controls stay clear of the target at " + str(window))
	for i in 20: run.tick(1.0 / 60.0, Vector2.DOWN)
	game.world_layer.sync(0.0)
	check(run.pos.length() > 20.0, "move away from the spawn point before exercising live controls")
	var anchor: Vector2 = run.enemies[0].pos
	var target_id: int = run.enemies[0].uid
	var scene = game.panel
	var hud = game.range_hud
	var body = game.player
	var position: Vector2 = run.pos
	var elapsed: float = run.elapsed
	var toggle = game.range_hud.get_node("RangeLinkSwitch")
	await click_at(toggle.get_global_rect().get_center())
	check(game.run.build == run.build and game.run.enemies.size() == 1 and game.run.enemies[0].pos == anchor
		and game.run.links.is_empty() and game.range_damage_start == run.damage_done
		and hud.tally.text.ends_with("0 总伤害"), "range switch starts a fresh damage sample with its link disabled")
	check(game.run == run and game.panel == scene and game.range_hud == hud and game.player == body
		and run.pos == position and run.elapsed == elapsed and run.enemies[0].uid == target_id,
		"live control changes retain the scene, body, target, and clock")
	game.range_hud.get_node("RangeFormation_pack").pressed.emit()
	check(game.run.enemies.size() == 6 and game.run.links.is_empty(), "group target setting preserves the link switch")
	await click_at(hud.get_node("RangePreset_chain_orb").get_global_rect().get_center())
	check(game.run.links.get("chain") == "chain_orb", "a different recipe is available with one click")
	await click_at(hud.get_node("RangeRank_1").get_global_rect().get_center())
	check(game.run.lv("chain") == 1 and game.run.links.is_empty() and game.range_hud.get_node("RangeLinkSwitch").disabled,
		"the rank controls use normal prerequisites and show the actual link state")
	game.range_hud.get_node("RangeMode_skill").pressed.emit()
	check(game.range_hud.find_children("RangePreset_*", "Button", true, false).filter(func(button): return button.visible).size() == Catalog.ACTIVES.size() + 1
		and game.run.build == {"chain": 1}, "the skill tab equips the standalone organ")
	game.range_hud.get_node("RangeHead").pressed.emit()
	game.run.tick(.10, Vector2.ZERO)
	check(game.run.metric.casts.get("core", 0) > 0, "the practice head weapon can be switched back on")
	game.range_hud.get_node("RangeHead").pressed.emit()
	game.range_hud.get_node("RangePreset_spore").pressed.emit()
	for i in 90: game.run.tick(1.0 / 60.0, Vector2.ZERO)
	check(game.run.lv("spore") == 1 and game.run.damage_done > 0, "the chosen standalone skill hits the targets")
	game.range_hud.get_node("RangePreset_core").pressed.emit()
	var rank_key = InputEventKey.new()
	rank_key.physical_keycode = KEY_4
	rank_key.pressed = true
	Input.parse_input_event(rank_key)
	await settle()
	var release = rank_key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	game.run.tick(.04, Vector2.ZERO)
	check(game.run.build.is_empty() and game.run.head_volley_stage() == 3 and game.run.shots.size() == 7,
		"head barrage has a direct four-stage selector independent of organ ranks")
	game.range_hud.get_node("RangeBarrage").pressed.emit()
	check(game.run.build.size() == 5 and game.run.lv("shell") == 4 and game.run.links.get("shell") == "shell_lance"
		and game.run.enemies.size() == 6, "full build demonstrates mixed late-game barrages immediately")
	await test_range_target_rendering(game)
	await click_at(hud.get_node("RangeRank_2").get_global_rect().get_center())
	check(game.run.head_volley_stage() == 1 and game.run.lv("shell") == 2 and game.run == run and game.range_hud == hud,
		"the full loadout changes bullet stage and organ ranks in place")
	game.range_hud.get_node("ResetRange").pressed.emit()
	game.range_hud.get_node("RangePreset_core").pressed.emit()
	var pack = game.run
	pack.training_head = false
	var front: Dictionary = pack.enemies[0]
	var rear: Dictionary = pack.enemies[2]
	for enemy in pack.enemies:
		if enemy != rear: enemy.hp = 0.0
	for i in 30: pack.tick(1.0 / 60.0, Vector2.ZERO)
	check(pack.enemies.size() == 6 and pack.enemies.has(rear)
		and pack.enemies.any(func(enemy): return enemy.pos == front.pos and enemy.uid != front.uid)
		and pack.loot.is_empty() and pack.gear_drops.is_empty(),
		"defeated front targets return while the rear target is still alive")
	game.range_hud.get_node("RangeFormation_boss").pressed.emit()
	check(game.run.enemies.size() == 1 and not game.run.boss.is_empty(), "boss target uses the real encounter actor")
	game.range_hud.get_node("RangeMode_fusion").pressed.emit()
	check(game.range_hud.find_children("RangePreset_*", "Button", true, false).filter(func(button): return button.visible).size() == 4 and game.run.build == {"storm_fused": 4},
		"all four two-part fusions are selectable and the result is mounted")
	game.range_hud.get_node("RangePreset_plague_fused").pressed.emit()
	check(game.run.build == {"plague_fused": 4} and game.player.module_index("plague_fused") > 0,
		"selecting a fusion uses the real body module")
	var original_body: String = game.save.state.selected_character
	game.range_hud.get_node("RangeBody").pressed.emit()
	check(game.player.character_id != original_body and game.save.state.selected_character == original_body,
		"switching the debug body does not change the campaign character")
	game.run.boss.hp = 0.0
	game.run._cleanup_deaths()
	for i in 60: game.run.tick(1.0 / 60.0, Vector2.ZERO)
	check(game.run.enemies.size() == 1 and game.run.loot.is_empty() and game.run.gear_drops.is_empty()
		and not game.run.stage_cleared, "practice bosses respawn without level or loot progression")
	game.range_hud.get_node("ResetRange").pressed.emit()
	check(game.run == run and game.range_sample_started == run.elapsed and hud.tally.text.ends_with("0 总伤害")
		and game.run.boss.pos == Run.SkillRange.BOSS and run.pos == Vector2.ZERO,
		"reset starts a clean reading and returns the body and boss to their marks in the same scene")
	game.show_build()
	await settle()
	check(game.screen == "build" and game.run.can_refit(), "the old assembly is usable in the range")
	game.finish_building()
	await settle()
	var exit = game.range_hud.get_node("ExitRange")
	await click_at(exit.get_global_rect().get_center())
	check(game.screen == "home" and game.run == null, "the range return button leaves practice cleanly")

func test_swarm_range(game):
	game.start_skill_range()
	var run = game.run
	var hud = game.range_hud
	var selection = hud.get_node("RangeFormation_swarm")
	await click_at(selection.get_global_rect().get_center())
	check(run.training_formation == "swarm" and run.cave is Run.SwarmRange
		and game.run == run and game.range_hud == hud and game.world_layer.terrain_layer.cave == run.cave,
		"the swarm button loads the tunnel arena in the current DEBUG scene")
	if not run.cave is Run.SwarmRange: return
	var initial_visible = 0
	for window in [Vector2i(960, 600), Vector2i(1440, 900)]:
		root.size = window
		await settle()
		initial_visible = visible_swarm(game)
		check(initial_visible >= 300, "at least 300 live sprites start inside the playfield at " + str(window))
		if DisplayServer.get_name() != "headless": await check_swarm_sprite_pixels(game)
	var starts: Dictionary = {}
	for enemy in run.enemies: starts[enemy.uid] = Vector2(enemy.pos).length()
	for frame in 36: run.tick(1.0 / 60.0, Vector2.ZERO)
	var closer = 0
	for enemy in run.enemies:
		if starts.has(enemy.uid) and Vector2(enemy.pos).length() < float(starts[enemy.uid]) - 25.0: closer += 1
	check(closer >= 300, "the first crowd runs toward the player")
	var lead: int = run.enemies[0].uid
	hud.get_node("RangeBarrage").pressed.emit()
	check(run.training_formation == "swarm" and run.enemies[0].uid == lead and run.lv("shell") == 4,
		"full build stays in the swarm arena and keeps its live enemies")
	var starting_uid: int = run.uid
	var starting_kills: int = run.kills
	var sources: Dictionary = {}
	var min_visible = Run.SwarmRange.POPULATION
	var times = PackedFloat32Array()
	for frame in 720:
		var started = Time.get_ticks_usec()
		var axis = Vector2.from_angle(frame * .054) * .68
		game.run.tick(1.0 / 60.0, axis)
		game.world_layer.sync(1.0 / 60.0)
		if DisplayServer.get_name() != "headless":
			await process_frame
			await RenderingServer.frame_post_draw
		if frame >= 60:
			times.append((Time.get_ticks_usec() - started) / 1000.0)
			if frame % 15 == 0: min_visible = mini(min_visible, visible_swarm(game))
		for enemy in run.enemies:
			if enemy.uid <= starting_uid or enemy.emerging <= 0.0: continue
			for i in Run.SwarmRange.STREAMS.size():
				if Vector2(enemy.pos).distance_squared_to(Run.SwarmRange.STREAMS[i][0]) < 130.0 * 130.0: sources[i] = true
	times.sort()
	print("DEBUG_SWARM=", JSON.stringify({"initial_visible": initial_visible, "min_visible": min_visible,
		"kills": run.kills - starting_kills, "tunnels": sources.size(), "frame_p95_ms": times[floori((times.size() - 1) * .95)]}))
	check(sources.size() == Run.SwarmRange.STREAMS.size() and run.kills - starting_kills >= 70,
		"real full-build combat is fed from all four tunnels")
	check(min_visible >= 300 and run.enemies.size() <= Run.SwarmRange.POPULATION
		and run.practice_respawns.is_empty() and run.loot.is_empty() and run.gear_drops.is_empty(),
		"the sustained on-screen density is bounded and does not produce progression drops")
	hud.get_node("RangeRank_2").pressed.emit()
	check(run.lv("shell") == 2 and run.training_formation == "swarm" and game.range_hud == hud,
		"rank remains editable in the live swarm")
	hud.get_node("ResetRange").pressed.emit()
	check(run.pos == Vector2.ZERO and run.enemies.size() == Run.SwarmRange.POPULATION and run.cave.spawn_cursor == 0,
		"reset repopulates the arena and returns to the starting point")
	hud.get_node("RangeFormation_pack").pressed.emit()
	check(run.enemies.size() == 6 and not run.cave is Run.SwarmRange and run.body.terrain == run.cave
		and game.world_layer.terrain_layer.cave == run.cave, "group targets restore the ordinary practice room")
	game.show_menu()
	await settle()

func check_swarm_sprite_pixels(game):
	var world = game.world_layer
	var run = game.run
	var sprites = root.get_texture().get_image()
	var enemies: Array = run.enemies
	run.enemies = []
	world.sync(0.0)
	await settle()
	var floor_only = root.get_texture().get_image()
	run.enemies = enemies
	world.sync(0.0)
	var scale = Vector2(sprites.get_size()) / root.get_visible_rect().size
	var bounds = Rect2i(Vector2i.ZERO, sprites.get_size())
	var panel_left: float = game.range_hud.get_global_rect().position.x
	var visible = 0
	for enemy in enemies:
		var at: Vector2 = world.world(enemy.pos)
		if at.x >= panel_left - 8.0: continue
		var center = Vector2i(at * scale)
		var area = Rect2i(center - Vector2i(4, 4), Vector2i(9, 9)).intersection(bounds)
		var colored = 0
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var diff = sprites.get_pixel(x, y) - floor_only.get_pixel(x, y)
				if absf(diff.r) + absf(diff.g) + absf(diff.b) > .24: colored += 1
		if colored >= 8: visible += 1
	print("DEBUG_SWARM_SPRITES=", visible, " VIEW=", root.size)
	check(visible >= 300, "hundreds of swarm sprites draw visibly in the playfield")
	await settle()

func visible_swarm(game) -> int:
	var playfield: Rect2 = root.get_visible_rect().grow(-8.0)
	playfield.end.x = game.range_hud.get_global_rect().position.x - 8.0
	var count = 0
	for enemy in game.run.enemies:
		if enemy.hp > 0.0 and playfield.has_point(game.world_layer.world(enemy.pos)): count += 1
	return count

func test_range_target_rendering(game):
	if DisplayServer.get_name() == "headless": return
	root.size = Vector2i(960, 600)
	await settle()
	var run = game.run
	var world = game.world_layer
	var anchors: Array = run.enemies.map(func(enemy): return enemy.pos)
	var targets = root.get_texture().get_image()
	var image_bounds = Rect2i(Vector2i.ZERO, targets.get_size())
	var enemies: Array = run.enemies.duplicate()
	run.enemies.clear()
	world.sync(0.0)
	await settle()
	var floor_only = root.get_texture().get_image()
	run.enemies.append_array(enemies)
	world.sync(0.0)
	var scale = Vector2(targets.get_size()) / root.get_visible_rect().size
	for point in anchors:
		var at = Vector2i(world.world(point) * scale)
		var sample = Rect2i(at - Vector2i(12, 12), Vector2i(25, 25)).intersection(image_bounds)
		var pixels = 0
		for y in range(sample.position.y, sample.end.y):
			for x in range(sample.position.x, sample.end.x):
				var difference = targets.get_pixel(x, y) - floor_only.get_pixel(x, y)
				if absf(difference.r) + absf(difference.g) + absf(difference.b) > .24: pixels += 1
		check(pixels >= 24, "a full-build target sprite is visible at %s (%d pixels)" % [point, pixels])
	root.size = Vector2i(1440, 900)
	await settle()

func test_ironjaw_attacks(game):
	game.start_run("centipede", 555, true)
	var run = game.run
	var opening = {"brood": "silk", "stone": "sweep", "mine": "burrow", "husk": "ring"}
	for spec in Ironjaw.SIDE_BOSSES:
		run.enemies.clear()
		run.zones.clear()
		run.enemy_shots.clear()
		var center = Ironjaw.world(spec.at)
		run.pos = center + Vector2(155.0, 0.0)
		run.body.head = run.pos
		game.world_layer.camera = run.pos
		game.world_layer.sync(0.0)
		run._spawn_ironjaw_side_boss(spec, center)
		var boss: Dictionary = run.boss
		boss.emerging = 0.0
		boss.attack_clock = 0.0
		run._move_enemies(1.0 / 60.0)
		check(run.warnings.any(func(warning): return warning.kind == opening[spec.id]),
			"the boss telegraphs its own attack: " + spec.id)
		game.world_layer.sync(0.0)
		await settle()
		run._update_warnings(1.5)
		if spec.id == "brood":
			check(run.zones.size() == 2 and run.zones.all(func(zone): return zone.boss_hazard == "silk"),
				"silk leaves two persistent hazards")
		elif spec.id == "mine":
			check(not boss.burrowed and boss.pos.distance_to(center) > 100.0 and run.enemy_shots.size() == 6
				and run.enemy_shots.all(func(shot): return shot.visual == "enemy_rock"), "burrowing surfaces at the marked spot and spits rock")
		game.world_layer.sync(0.0)
		await settle()

func test_encounter_pressure():
	var run = Run.new()
	run.start(555, "centipede", true, null, true)
	run.elapsed = 25.0
	run.pos = Ironjaw.world(Ironjaw.FORK)
	var fork: Dictionary = Ironjaw.ENCOUNTERS[1]
	run._update_room_encounter(fork, run.pos)
	var salvos = run.enemies.filter(func(enemy): return enemy.get("room_salvo", false))
	check(salvos.size() == 1, "a fork shooter can use a salvo well before the timed swarm")
	if salvos.size() == 1:
		var shooter: Dictionary = salvos[0]
		run.enemies = [shooter]
		shooter.pos = run.pos + Vector2(0, -194)
		shooter.emerging = 0.0
		shooter.shoot_cd = 0.0
		run._move_enemies(.016)
		check(run.warnings.size() == 1 and run.warnings[0].show_warning and run.warnings[0].count == 3,
			"the early salvo telegraphs all three trajectories")
		run._update_warnings(.77)
		check(run.enemy_shots.size() == 3, "the early warning resolves as three projectiles")

	run.enemies.clear()
	run.pos = Ironjaw.world(Ironjaw.MERGE)
	var merge: Dictionary = Ironjaw.ENCOUNTERS[8]
	run._update_room_encounter(merge, run.pos)
	for enemy in run.enemies.slice(5): enemy.hp = 0.0
	run._cleanup_deaths()
	var wave: Dictionary = run.stage_waves.merge
	run.elapsed += 2.5
	run._update_room_encounter(merge, run.pos)
	check(wave.wave == 1 and wave.alive == 5, "the next room pack respects the minimum interval")
	run.elapsed += .11
	run._update_room_encounter(merge, run.pos)
	check(wave.wave == 2 and wave.alive > 5 and not wave.cleared,
		"the next pack arrives with five enemies still alive")

	for dodge in [false, true]:
		run = Run.new()
		run.start(555, "centipede", true, null, true)
		var at = run.stage_room
		run.pos = at + Vector2(-90, 0)
		run.body.head = run.pos
		run.body.sealed_x = INF
		run._spawn_boss(0, at)
		run.boss.emerging = 0.0
		run.boss.attack_clock = 0.0
		run.boss.plates = 2
		run.boss.hp = run.boss.max_hp / 3.0
		run._move_enemies(.016)
		check(run.boss.phase == 3 and run.warnings.map(func(warning): return warning.kind) == ["ring", "slam"]
			and run.warnings[1].left > run.warnings[0].left + .60,
			"the king announces the outer shockwave and the delayed inner slam together")
		for frame in 55: run.tick(1.0 / 60.0, Vector2.ZERO)
		check(is_zero_approx(run.damage_taken) and run.warnings.size() == 1 and run.boss.recover == 0.0,
			"the inner pocket is safe for the first beat and the boss remains in its attack")
		for frame in 42:
			run.tick(1.0 / 60.0, Vector2.LEFT if dodge else Vector2.ZERO, dodge and frame == 0)
		check((run.damage_taken == 0.0 if dodge else run.damage_taken > 0.0) and run.boss.recover > 0.0,
			"the inner slam punishes standing still, allows dodging, then exposes the shell")

func test_drain_sign(game):
	var axis = Ironjaw.DRAIN_OUT.direction_to(Ironjaw.DRAIN_LIP)
	for blocked in [true, false]:
		game.start_run("centipede", 555, true)
		var run = game.run
		var latch: Vector2 = run.cave.drain_latch()
		var direction = axis if blocked else -axis
		run.pos = latch - direction * 92.0
		run.body.head = run.pos
		run.body.facing = direction
		run.facing = direction
		run.body.history = run.cave.initial_trail(run.pos, direction)
		run.body.refresh_positions()
		var world = game.world_layer
		world.camera = run.pos
		world.sync(0.0)
		if DisplayServer.get_name() != "headless":
			await settle()
			var at: Vector2 = world.world(latch)
			var arrows = Rect2(at - Vector2(13, 23), Vector2(26, 33))
			var sign = Rect2(at + Vector2(58, 0), Vector2(204, 23))
			check(pixel_count(arrows, Color("a7decc")) > 18, "the drain arrows show the legal direction above the fog")
			check(pixel_count(sign, Color("ffd294") if blocked else Color("a7decc")) > 20,
				"the drain shows the matching approach hint on each side")
		for i in 100: run._move_body(1.0 / 60.0, direction)
		var stop: float = latch.y - run.body.collision_radius(0)
		check(absf(run.pos.y - stop) < 5.0 if blocked else run.pos.y < stop - 60.0,
			"holding movement stops from the forepost and returns from the mine")

func test_route():
	var run = Run.new()
	run.start(555, "centipede", true, null, true)
	var cave = run.cave
	var radius: float = run.body.collision_radius(0)
	check(Ironjaw.world(Ironjaw.EXIT).length() > 10200.0, "the first cave has room for two sets of route choices")
	for i in Ironjaw.ROUTES.size():
		var path: Array = Ironjaw.ROUTES[i][1]
		for j in range(1, path.size()):
			if Ironjaw.SHORTCUTS.any(func(pair): return pair[0] == path[j-1] and pair[1] == path[j]): continue
			check(cave.clear_segment(Ironjaw.world(path[j-1]), Ironjaw.world(path[j]), radius), "open route %d leg %d" % [i,j])
	for i in Ironjaw.SHORTCUTS.size():
		var pair = Ironjaw.SHORTCUTS[i]
		check(not cave.shortcut_open(i), "shortcut %d starts blocked" % i)
		mine_forward(run, pair[0], pair[1], 180)
		cave.refresh_shortcuts(radius)
		check(cave.shortcut_open(i) and cave.open_shortcuts[i], "the body can dig all the way through shortcut %d" % i)
	check(run.loot.is_empty(), "ordinary rock in a shortcut gives access rather than ore")
	var latch = cave.drain_latch()
	var mouth = (Ironjaw.world(Ironjaw.DRAIN_LIP) - Ironjaw.world(Ironjaw.DRAIN_OUT)).normalized()
	var north = latch - mouth * 92.0
	var south = latch + mouth * 92.0
	check(Vector2(cave.move_player(south, north, radius)).distance_to(north) < 10.0
		and Vector2(cave.move_player(north, south, radius)).y < latch.y, "the drain is a real one-way return to the forepost")
	for vein in Ironjaw.VEINS: mine_forward(run, vein.approach, vein.at, 210)
	var mined_coins = 0
	for drop in run.loot:
		if drop.kind == "coin" and drop.encounter == "mine": mined_coins += int(drop.value)
	check(mined_coins == 18 and cave.ore_total == 18 and cave.vein_remaining == PackedInt32Array([0,0,0]),
		"all reachable deposits together pay exactly eighteen gold: " + str([mined_coins, cave.vein_remaining]))
	for vein in Ironjaw.VEINS: mine_forward(run, vein.approach, vein.at, 80)
	check(cave.ore_total == 18, "a mined deposit never pays again")

	var gate = Ironjaw.world(Ironjaw.GATE)
	run.body.sealed_x = gate.x - radius
	run.pos = gate - Vector2(120,0)
	run.body.head = run.pos
	run._update_director(.016)
	check(run.body.sealed_x < INF, "the arena gate begins closed")
	run.pos = Ironjaw.world(Ironjaw.MAIN)
	run.body.head = run.pos
	advance_room_waves(run, "main", 2)
	run._update_director(.016)
	check(run.boss.get("ironjaw_role", "") == "stone", "one can choose the optional boss in the central branch")
	if run.boss.is_empty(): return
	run.equip_card("chain", 2)
	run.equip_card("orb", 1)
	var room = Ironjaw.world(Ironjaw.MAIN)
	for frame in 3600:
		if run.boss.is_empty() or run.state != "running": break
		var goal = room + Vector2.from_angle(frame * .028) * 178.0
		run.tick(1.0 / 60.0, (goal - run.pos).limit_length(95.0) / 95.0, frame % 265 == 264, run.pos.direction_to(run.boss.pos))
	check(run.defeated_side_bosses.has("stone") and not run.stage_cleared and run.hp > 0.0,
		"a low-rank linked build can defeat the branch boss without ending the stage")
	run.pos = gate - Vector2(120,0)
	run.body.head = run.pos
	run._update_director(.016)
	check(run.body.sealed_x == INF, "one branch boss opens the common gate")
	run.pos = run.stage_room - Vector2(140.0, 0.0)
	run.elapsed = 120.0
	run._update_director(.016)
	check(run.boss.get("plates", 0) == Run.Boss.MAJOR_PLATES and run.stage == 0,
		"entering the arena starts the armored king without waiting on a timer")
	run.elapsed = 615.0
	for stage in 4:
		check(run.stage == stage, "route reached stage %d" % stage)
		run.pos = cave.safe_position(run.stage_room + Vector2(-140, 0), radius)
		run.body.head = run.pos
		if stage > 0:
			run._update_director(.016)
			check(run.boss.is_empty(), "arriving early cannot skip the guards")
			test_guard_waves(run, stage)
			run.elapsed += 3.1
		run.pos = cave.safe_position(run.stage_room + Vector2(-140, 0), radius)
		run.body.head = run.pos
		run._update_director(.016)
		check(not run.boss.is_empty() and run.boss.boss_kind == stage and run.boss.get("plates", 0) == Run.Boss.MAJOR_PLATES,
			"the major boss waits in front of the exit on each stage")
		if run.boss.is_empty(): return
		var former_exit: Vector2 = run.stage_exit
		var death_at: Vector2 = cave.safe_position(run.stage_room + Vector2(68.0, -48.0), radius)
		run.boss.pos = death_at
		run.boss.hp = 0
		run._cleanup_deaths()
		check(run.has_stage_portal() and run.stage_exit == death_at and run.gear_drops.any(func(item): return Catalog.CONTRACTS.has(item.id))
			and run.state == "running", "boss defeat opens refit and drops an optional contract at a real portal")
		run.elapsed = run.portal_opens_at + .01
		run.pos = former_exit
		run._update_director(.016)
		check(run.stage == stage and run.state == "running", "the former fixed exit cannot transport the player")
		if stage == 0:
			check_first_stage_rewards(run)
		else:
			run.pos = run.stage_exit
			run._pickup_gear()
			check(run.state == "choice" and run.choose(0), "the boss reward can be collected ahead of the portal")
		if stage == 3:
			run.pos = run.stage_exit
			run._update_director(.016)
			check(run.state == "victory" and run.continue_endless(), "final stage unlocks endless play")
		else:
			if stage == 0:
				run.equip_card("chain", 3)
				run.equip_card("orb", 2)
				run._drop_gear(run.pos, "hunter", 2)
				run._pickup_gear()
				run.add_loot(run.pos, 7, "coin")
				run.elapsed += Run.COIN_PICKUP_DELAY + .01
				run._update_loot(.016)
				check(not run.reserve.is_empty(), "a real pickup is present before exiting")
			var build: Dictionary = run.build.duplicate()
			var reserve: Array = run.reserve.duplicate(true)
			var balance: int = run.currency
			var links: Dictionary = run.links.duplicate()
			run.pos = run.stage_exit
			run._update_director(.016)
			cave = run.cave
			check(run.build == build and run.links == links and run.reserve == reserve and run.currency == balance
				and run.stage_time() == 0.0 and run.pos == Vector2.ZERO and run.gear_drops.is_empty(),
				"the exit resets the clock and carries mounted ranks, active links, reserve slots, and gold")

func check_first_stage_rewards(run):
	for spec in Ironjaw.ENCOUNTERS:
		var center = Ironjaw.world(spec.at)
		run.pos = center
		run.body.head = center
		for _step in spec.waves.size() + 2:
			run._update_room_encounter(spec, center)
			for enemy in run.enemies:
				if enemy.get("room_enemy", "") == spec.id: enemy.hp = 0.0
			run._cleanup_deaths()
			run.elapsed += 3.25
		check(run.encounter_cleared(spec.id), "finite room encounter can be cleared during a return visit: " + spec.id)
	for spec in Ironjaw.SIDE_BOSSES:
		if run.defeated_side_bosses.has(spec.id): continue
		run.pos = Ironjaw.world(spec.at)
		run.body.head = run.pos
		run._update_director(.016)
		check(run.boss.get("ironjaw_role", "") == spec.id, "the optional boss remains reachable after the king: " + spec.id)
		if not run.boss.is_empty():
			run.boss.hp = 0.0
			run._cleanup_deaths()
	check(run.first_gear_sources.size() == Ironjaw.EQUIPMENT_DROPS and run.first_gear_copies.values().all(func(amount): return amount <= 2),
		"full exploration records ten finite reward sites and at most two guaranteed copies of each organ")
	var item_count = run.gear_drops.size()
	var before_loot: Array = run.loot.duplicate(true)
	run.elapsed += 360.0
	for id in run.first_gear_sources: run._drop_first_organ(run.pos, id)
	run._update_director(.016)
	check(run.gear_drops.size() == item_count and run.loot == before_loot and run.stage_cleared,
		"returning after sixteen minutes grants no repeat rewards")
	run.gear_drops = run.gear_drops.filter(func(item): return Catalog.CONTRACTS.has(item.id))

func mine_forward(run, from: Vector2, toward: Vector2, frames: int):
	run.body.arrive(run.cave)
	run.body.head = Ironjaw.world(from)
	run.body.facing = from.direction_to(toward)
	run.body.history = run.cave.initial_trail(run.body.head, run.body.facing)
	run.pos = run.body.head
	var axis: Vector2 = run.body.facing
	for i in frames: run._move_body(1.0 / 60.0, axis)

func test_player_corner_movement():
	var cave = Ironjaw.new(1)
	cave.reset_cave(true, 20261020)
	var start = Vector2(493.7793, -191.991)
	var target = Vector2(495.406, -192.7616)
	check(not cave.wall_blocked(start, 30.0) and cave.wall_blocked(target, 30.0),
		"the recorded corner step reaches into a second rock face")
	var contact = cave.move_player(start, target, 30.0)
	var retreat = cave.move_player(contact, contact + target.direction_to(start) * 6.0, 30.0)
	check(not cave.wall_blocked(contact, 30.0) and not cave.wall_blocked(retreat, 30.0)
		and retreat.distance_to(contact) > 4.0, "a clipped corner step leaves a clear way to retreat")

	var run = Run.new()
	run.start(555, "centipede", true, null, true)
	for id in ["chain", "carapace", "lance"]: run.equip_card(id, 1)
	var body = run.body
	cave = run.cave
	var radius: float = body.collision_radius(0)
	var drain: Vector2 = cave.drain_latch()
	var lip = drain + Vector2(58.0, -radius - .01)
	var slide = cave.move_player(lip, lip + Vector2(5.0, 3.0), radius)
	check(not cave.wall_blocked(lip, radius) and not cave.wall_blocked(slide, radius)
		and slide.y < drain.y - radius, "the drain lip stops a diagonal approach without pushing the player into rock")
	var corner = drain + Vector2(60.0, -radius - .01)
	for fps in [30, 60, 120]:
		body.head = corner
		body.facing = Vector2.DOWN
		body.velocity = Vector2.ZERO
		# This old trail points into the side wall while open floor is behind the head.
		var trail: Array[Vector2] = [corner, corner + Vector2(4, 0), corner + Vector2(8, 0),
			corner + Vector2(12, 0), corner + Vector2(16, 0)]
		body.history = trail
		body.motion.reset()
		body.refresh_positions()
		var stayed_clear = true
		for frame in ceili(float(fps) * .72):
			run._move_body(1.0 / fps, Vector2.UP)
			stayed_clear = stayed_clear and not cave.wall_blocked(run.pos, radius)
		check(stayed_clear and run.pos.y < corner.y - 27.0,
			"held reverse input exits a blocked trail at %d FPS" % fps)

func test_guard_waves(run, stage: int):
	var key = "arena"
	var center: Vector2 = run.stage_room
	var count = 2 if stage == 1 else 3
	run.pos = center
	run.body.head = center
	advance_room_waves(run, key, count)
	check(run.encounter_cleared(key) and run.boss.is_empty(), "the guard reward precedes the boss")

func advance_room_waves(run, key: String, count: int):
	for wave in count:
		run._update_director(.016)
		var status: Dictionary = run.stage_waves.get(key, {})
		if status.is_empty():
			check(false, "the wave starts in " + key)
			return
		check(status.wave == wave + 1 and status.alive >= 10, "guard wave %d/%d spawns" % [wave + 1,count])
		run._update_director(.016)
		check(status.wave == wave + 1, "the next wave waits for most of the current one")
		for enemy in run.enemies:
			if enemy.get("room_enemy", "") == key: enemy.hp = 0
		run._cleanup_deaths()
		run.elapsed += 4
	run._update_director(.016)
