extends "res://tests/test_reward_pacing_scene.gd"
func execute():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle();game.set_process(false)
	game.test_mode=true;game.save.fresh();game.start_run();game.set_process(false);game.performance_overlay.visible=false
	var reward=game.db.named("Reward_Block_Gun_Tesla")
	for tier in [1,2,3]:game.player.append_segment(reward.blockCore);game.player.parts[-1].fusion_level=tier
	game.player.refresh_upgrades()
	game.run.rewards.pacing.record_choice(reward)
	var target_uid=int(game.player.parts[1].feedback_uid)
	game.run.rewards.enqueue(true)
	# Controlled UI fixture only: the three genuine cards stage a cascade offer.
	var others=game.run.roll_rewards().filter(func(r):return r.get("blockCore","")!=reward.blockCore)
	game.run.offers=[reward];game.run.offers.append_array(others.slice(0,2));game.show_rewards();await settle()
	check(game.reward_ui.effect_labels[0].text=="合成至4阶" and game.reward_ui.buttons[0].tooltip_text.contains("18"),"The real card previews a four-tier lightning chain rather than an extra segment")
	check(game.player.parts.size()==4 and int(game.player.parts[1].fusion_level)==1,"Rendering the offer does not perform its promised merge")
	for size_value in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=size_value;await settle()
		check(root.get_visible_rect().encloses(game.reward_ui.board.get_global_rect()),"Cascade card fits viewport: "+str(size_value))
		check(game.reward_ui.buttons[0].get_global_rect().encloses(game.reward_ui.effect_labels[0].get_global_rect()),"Tier feedback remains inside the actual card: "+str(size_value))
		var route_labels=game.reward_ui.board.find_children("*","Label",true,false).filter(func(l):return l.text.begins_with("当前方向"))
		check(route_labels.size()==1 and game.reward_ui.board.get_global_rect().encloses(route_labels[0].get_global_rect()),"Current route and switch hint remain visible: "+str(size_value))
	await capture("growth-lightning-four-tier-preview")
	var epoch=game.reward_epoch
	await click_at(game.reward_ui.buttons[0].get_global_rect().get_center());await settle()
	check(game.screen=="game" and game.run.opened==1 and game.player.pending.is_empty(),"Native card click consumes one pack and resumes combat")
	check(game.player.parts.size()==2 and int(game.player.parts[1].fusion_level)==4 and int(game.player.parts[1].feedback_uid)==target_uid,"The promised cascade keeps its receiving organ and applies the real four-tier upgrade")
	game.choose_reward(reward,epoch);await settle()
	check(game.player.parts.size()==2 and game.run.opened==1,"A stale card callback cannot grant a second copy")
	game.db.language="English";root.size=Vector2i(1280,720)
	game.run.rewards.enqueue(true);game.show_rewards();await settle()
	var english_route=game.reward_ui.board.find_children("*","Label",true,false).filter(func(l):return l.text.begins_with("CURRENT ROUTE"))
	check(english_route.size()==1 and game.reward_ui.board.get_global_rect().encloses(english_route[0].get_global_rect()),"The English route and switch hint fit the smallest supported layout")
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"captures":captures,"scope":"Controlled real-card/cascade UI fixture; not an income or survival run."}
	FileAccess.open("res://artifacts/growth-20261106/reward-scene.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
