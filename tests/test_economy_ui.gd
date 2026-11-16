extends "res://tests/test_ui_small_windows.gd"
const OUT = "res://artifacts/economy-20261030/"
var nest

func frames(count: int):
	for i in count:await process_frame

func shot(name: String):
	if DisplayServer.get_name() == "headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")

func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size = Vector2i.ZERO;root.size = Vector2i(1440, 900)
	game = load("res://main.tscn").instantiate();root.add_child(game);await settle()
	game.set_process(false);game.test_mode = true;game.save.path = "user://economy-ui.json";game.save.fresh()
	game.show_characters();await frames(30);nest = game.panel.get_child(0)
	await click_control(nest.cards.spider);await frames(30)
	check(nest.preview_id == "spider" and game.save.state.selected_character == "centipede", "Locked preview preserves the selected centipede")
	check(nest.unlock_progress.text == "55 / 900" and nest.purchase_button.disabled, "Price, current balance and disabled purchase are exact")
	check(not texts(nest).contains("免费"), "Spider purchase has no obsolete free-unlock copy")
	audit("economy-spider-locked", game.panel)
	await shot("spider-price")
	game.save.state.meta = 899;nest.choose("spider");await frames(20)
	check(nest.purchase_button.disabled and nest.purchase_button.tooltip_text.contains("1"), "One-point shortfall is explained")
	game.save.state.meta = 955;nest.choose("spider");await frames(20)
	check(not nest.purchase_button.disabled, "Sufficient funds enable purchase")
	var actual_path = game.save.path;game.save.path = "user://missing-economy-ui-directory/save.json"
	var previous = game.save.state.duplicate(true)
	await click_control(nest.purchase_button);await frames(20)
	check(game.save.state == previous and nest.status.text.contains("未能保存"), "Native purchase rolls back on write failure and shows retry feedback")
	game.save.path = actual_path
	await click_control(nest.purchase_button);await frames(30)
	check(game.save.state.meta == 55 and game.save.character_unlocked("spider") and game.save.state.selected_character == "spider", "Native purchase consumes exactly 900 and selects spider")
	check(nest.purchase_button == null and nest.unlock_panel == null, "Owned spider hides its purchase panel")
	game.show_reward_pool();await frames(20)
	var pool = game.panel.get_child(0)
	check(pool.unlock_button.text.contains("200") and pool.unlock_button.visible, "Reward filter quotes canonical 200-point price")
	game.save.state.meta = 200;pool.refresh()
	await click_control(pool.unlock_button);await frames(20)
	check(game.save.state.meta == 0 and pool.apply_button.visible, "Native filter purchase spends exactly its displayed price")
	game.show_missions();await frames(20)
	for index in game.db.stores.MissionDataStore.missionsList.size():
		game.mission_ui.select_mission(index);await frames(6)
		var mission = game.selected_mission
		check(int(mission.MissionCost) == int(preload("res://scripts/progression_balance.gd").rules().mission_costs[mission.name]), "Mission briefing follows the economy table: " + mission.name)
		check(game.mission_ui.reward_summary.tooltip_text.contains("30"), "Mission briefing explains capped earnings: " + mission.name)
	game.selected_mission = game.db.named("Survival Mission");game.difficulty = 0
	game.start_run();game.set_process(false);await frames(8)
	game.run.elapsed = 900;game.run.opened = 24;game.run.collected_scraps = 360;game.combat.kills = 100;game.combat.boss_kills = 1
	game.run.finish(true);game.show_result();await frames(100)
	var view = game.panel.get_node("ResultScreen")
	check(view.get_node("MetaReward").text == "+" + str(game.run.result.meta), "Result displays the exact new settlement after the tally finishes")
	check(view.get_node("RewardSummary").tooltip_text.contains("存活") and view.get_node("RewardSummary").tooltip_text.contains("实得"), "Result exposes survival, combat and capped payout details")
	check(not texts(view).contains("由本次评级获得"), "Result no longer attributes all earnings to grade alone")
	var balance = int(game.save.state.meta)
	game.show_result();await frames(100)
	check(game.save.state.meta == balance, "Redisplaying results never duplicates settlement")
	for extent in [Vector2i(800, 600), Vector2i(1280, 720), Vector2i(1440, 900)]:
		root.size = extent;await frames(20);audit("economy-result-" + str(extent), game.panel)
	root.size = Vector2i(1440, 900);await frames(20)
	await shot("settlement")
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
	var report = {"passed":checks.all(func(row):return row.passed), "checks":checks, "issues":issues}
	FileAccess.open(OUT + "ui-validation.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify({"passed":report.passed, "checks":checks.size(), "issues":issues}))
	quit(0 if report.passed else 1)

func texts(node: Node) -> String:
	if node is CanvasItem and not node.is_visible_in_tree():return ""
	var value = str(node.text) if node is Label or node is Button else ""
	for child in node.get_children():value += texts(child)
	return value
