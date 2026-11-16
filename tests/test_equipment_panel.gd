extends "res://tests/test_chain_ui_redesign.gd"
func move(at:Vector2):
	var event=InputEventMouseMotion.new();event.position=at;event.global_position=at;Input.parse_input_event(event)
func build_key():
	var press=InputEventKey.new();press.keycode=KEY_E;press.physical_keycode=KEY_E;press.pressed=true;Input.parse_input_event(press)
	await settle()
	var release=InputEventKey.new();release.keycode=KEY_E;release.physical_keycode=KEY_E;release.pressed=false;Input.parse_input_event(release)
	await settle()
func execute():
	root.size=Vector2i(1440,900);root.gui_embed_subwindows=true
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
	game.set_process(false);game.test_mode=true;game.save.state.settings.skip_boss=true;game.start_run();game.set_process(false)
	game.performance_overlay.visible=false
	for name in ["Core_Gun_Gatling","Core_Gun_Cannon","Core_Gun_Tesla","Core_Shield","Core_Repair"]:game.player.append_segment(game.db.named(name).id)
	await build_key();check(game.screen=="build","E opens manual equipment directly")
	var ui=game.build_ui
	check(ui.body_canvas.size.y>550 and not ui.inventory_scroll.visible and not ui.details_panel.visible,"Empty reserve leaves only the body until a module is selected")
	check(ui.insert_targets.values().all(func(gap):return gap.mouse_filter==Control.MOUSE_FILTER_IGNORE and gap.focus_mode==Control.FOCUS_NONE),"Insertion gaps stay available to dragging without intercepting clicks or focus")
	check(ui.return_button.text.contains("继续战斗") and ui.return_button.tooltip_text.contains("E / Esc"),"Equipment has an explicit resume action and keyboard shortcut")
	await capture("equipment-panel-clean")
	var control=ui.segment_buttons[1]
	move(Vector2(10,10));await settle();move(control.get_global_rect().get_center())
	await create_timer(.9).timeout;await settle()
	check(not ui.details_panel.visible and control.tooltip_text.is_empty(),"Hovering the actual mounted weapon leaves the details hidden")
	await click_at(control.get_global_rect().get_center())
	check(ui.details_panel.visible and ui.details_panel.title.text==game.db.title(game.db.asset(control.payload.part.id)),"Clicking a mounted module shows the matching detail panel")
	check(ui.body_canvas.get_rect().end.y<ui.details_panel.position.y,"Details occupy their own row below the body")
	await capture("equipment-panel-selected")
	move(ui.segment_buttons[2].get_global_rect().get_center());await settle()
	check(ui.details_panel.visible and ui.selected_data.part==control.payload.part,"Moving to another module preserves the clicked details")
	await click_at(ui.segment_buttons[2].get_global_rect().get_center())
	check(ui.details_panel.title.text==game.db.title(game.db.asset(ui.segment_buttons[2].payload.part.id)),"Another click replaces the detail content")
	await build_key();check(game.screen=="game","E closes manual equipment and returns to combat")
	game.player.pending=[game.db.named("Core_Gun_Shotgun").id];await build_key()
	check(game.screen=="build" and game.build_ui.inventory.size()==1,"Manual panel still exposes remaining reserve icons")
	control=game.build_ui.inventory[0];move(control.get_global_rect().get_center())
	await settle();check(not game.build_ui.details_panel.visible and control.tooltip_text.is_empty(),"Reserve icons also wait for a click")
	await click_at(control.get_global_rect().get_center())
	check(game.build_ui.details_panel.visible and game.build_ui.selected_data.kind=="inventory","A clicked reserve uses the same inline details")
	move(Vector2(10,10));await settle();await build_key()
	check(game.screen=="game" and game.player.pending.size()==1,"E closes without discarding reserve equipment")
	game.show_build();await settle()
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=resolution;await settle();game.build_ui.body_canvas.fit();await settle()
		check(not game.build_ui.body_canvas.get_rect().intersects(game.build_ui.inventory_scroll.get_rect()),"Body canvas and reserve icons remain separate: "+str(resolution))
		await click_at(root.get_final_transform()*game.build_ui.segment_buttons[1].get_global_rect().get_center())
		check(Rect2(Vector2.ZERO,game.build_ui.size).encloses(game.build_ui.details_panel.get_rect()),"Selected details fit inside the equipment page: "+str(resolution))
		await capture("equipment-panel-"+str(resolution.x))
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.process_mode=Node.PROCESS_MODE_DISABLED
	game.queue_free();await settle()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"captures":captures}
	FileAccess.open("res://artifacts/equipment-panel-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
