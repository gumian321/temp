extends "res://tests/test_chain_ui_redesign.gd"
## Selecting a module and attempting an incompatible fusion preserve reserves.

func execute():
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
	game.set_process(false);game.test_mode=true;game.save.state.settings.skip_boss=true
	game.start_run();game.set_process(false)
	var id=game.db.named("Core_Gun_Gatling").id
	var other_id=game.db.named("Core_Gun_Cannon").id
	for character in ["centipede","spider"]:
		game.player.configure_character(character)
		game.player.append_segment(id);game.player.append_segment(id)
		check(game.player.merge_parts(1,2),"Create an actual second-tier duplicate: "+character)
		var evolved=game.player.parts[1]
		for i in 3:game.player.append_segment(id)
		game.player.pending=[id,id,id]
		game.reward_flow_active=true;game.show_build_ui();await settle()
		var ui=game.build_ui
		var count=game.player.parts.size()
		await click_at(ui.segment_buttons[int(evolved.segment)].get_global_rect().get_center())
		check(ui.selected_data.get("part")==evolved and ui.details_panel.visible,"Click inspects the evolved module: "+character)
		ui.drop({"kind":"merge","segment":evolved.segment},ui.inventory[0].payload)
		check(game.player.parts.size()==count and game.player.pending.size()==3 and evolved.fusion_level==2,"Rejected fusion consumes and changes nothing: "+character)
		check(ui.hint.visible and ui.hint.text.contains("同阶"),"Rejected fusion explains the tier mismatch: "+character)
		var mount=game.player.first_free_mount().x
		await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.insert_targets[mount].get_global_rect().get_center());await settle()
		check(game.player.parts.size()==count+1 and game.player.pending.size()==2,"Dragging installs exactly one reserve after failed fusion: "+character)
		check(game.screen=="build","Failed fusion recovery keeps assembly open: "+character)
		for i in 2:
			var installed=game.player.parts.size()
			ui.drop({"kind":"merge","segment":evolved.segment},ui.inventory[0].payload)
			await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.insert_targets[game.player.first_free_mount().x].get_global_rect().get_center());await settle()
			check(game.player.parts.size()==installed+1 and game.player.pending.size()==1-i,"Repeated identical reserves install once each after rejection %d: %s"%[i,character])
		# Manual assembly has the same fallback after choosing an inventory icon.
		game.reward_flow_active=false;game.player.pending=[id,other_id,id]
		ui.rebuild();await settle()
		await click_at(ui.inventory[0].get_global_rect().get_center())
		var first_tier=game.player.parts[-1]
		var installed=game.player.parts.size()
		await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.segment_buttons[int(first_tier.segment)].get_global_rect().get_center());await settle()
		check(first_tier.fusion_level==2 and game.player.parts.size()==installed and game.player.pending==[other_id,id],"Compatible fusion consumes one reserve and keeps target identity: "+character)
		await click_at(ui.inventory[0].get_global_rect().get_center())
		ui.drop({"kind":"merge","segment":evolved.segment},ui.selected_data)
		check(ui.selected_data.get("id")==other_id and ui.hint.visible and ui.hint.text.contains("不同模块"),"Different-element fusion retains the chosen reserve and explains rejection: "+character)
		await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.insert_targets[game.player.first_free_mount().x].get_global_rect().get_center());await settle()
		check(game.player.parts[-1].id==other_id and game.player.pending==[id],"Dragging installs the chosen different element after rejection: "+character)
		await click_at(ui.inventory[0].get_global_rect().get_center())
		var tier=int(evolved.fusion_level)
		evolved.fusion_level=4;game.player.refresh_upgrades()
		ui.drop({"kind":"merge","segment":evolved.segment},ui.selected_data)
		check(ui.selected_data.get("kind")=="inventory" and ui.hint.text.contains("四阶"),"Maximum-tier rejection preserves the reserve: "+character)
		evolved.fusion_level=1;game.player.refresh_upgrades();var hp=float(evolved.hp);evolved.hp=0
		ui.drop({"kind":"merge","segment":evolved.segment},ui.selected_data)
		check(ui.selected_data.get("kind")=="inventory" and ui.hint.text.contains("损毁"),"Damaged target rejection preserves the reserve: "+character)
		evolved.hp=hp;evolved.fusion_level=tier;game.player.refresh_upgrades()
		var gap=ui.insert_targets[game.player.first_free_mount().x].get_global_rect().get_center()
		await start_drag(ui.inventory[0].get_global_rect().get_center(),gap)
		var cancel=InputEventKey.new();cancel.keycode=KEY_ESCAPE;cancel.pressed=true
		Input.parse_input_event(cancel);await process_frame
		await release_at(gap);await settle()
		check(game.player.pending==[id] and ui.selected_data.get("kind")=="inventory" and not ui.drag_cancelled,"Cancelled native drag preserves the selected reserve and clears drag lock: "+character)
		await drag_at(ui.inventory[0].get_global_rect().get_center(),ui.insert_targets[game.player.first_free_mount().x].get_global_rect().get_center());await settle()
		check(game.player.pending.is_empty() and game.player.parts[-1].id==id,"A fresh drag installs normally after a cancelled drag: "+character)
		var selected=game.player.parts[-1]
		await click_at(ui.segment_buttons[int(selected.segment)].get_global_rect().get_center())
		check(ui.selected_data.get("kind")=="mounted" and ui.selected_data.get("part")==selected,"With no reserve selected, body inspection still works: "+character)
		while game.player.parts.size()-1<game.player.module_cap():game.player.append_segment(id)
		game.player.pending=[id];ui.rebuild();await settle()
		await click_at(ui.inventory[0].get_global_rect().get_center())
		var full_count=game.player.parts.size()
		ui.drop({"kind":"gap","before":game.player.segment_count()+1} if character=="centipede" else {"kind":"mount","before":1},ui.selected_data)
		check(game.player.pending==[id] and game.player.parts.size()==full_count and ui.hint.visible and ui.hint.text.contains("挂点已满"),"Capacity rejection keeps the reserve and reports the real limit: "+character)
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear()
	game.process_mode=Node.PROCESS_MODE_DISABLED;game.queue_free();await settle()
	var report={"checks":checks,"captures":captures,"passed":checks.all(func(c):return c.passed)}
	FileAccess.open("res://artifacts/assembly-install-recovery-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
