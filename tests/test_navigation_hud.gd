extends SceneTree
## Real settings input, save migration, map geometry and cache acceptance.
const OUT="res://artifacts/navigation-hud-20261030/"
var game
var checks:Array=[]
func _initialize():call_deferred("execute")
func check(ok:bool,title:String):
	checks.append({"passed":ok,"name":title})
	if not ok:printerr("FAIL: ",title)
func settle():
	for i in 5:await process_frame
func wait_map(map,large:bool,level:int=1):
	map.next_check=0;map.prepare(game,large,level)
	var deadline=Time.get_ticks_msec()+15000
	while not map.job.is_empty() and Time.get_ticks_msec()<deadline:
		map.advance(3000);await process_frame
	check(map.ready and map.job.is_empty(),"Terrain survey completes within its bounded frame slices")
func click(control:Control):
	var point=root.get_final_transform()*control.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new();motion.position=point;motion.global_position=point;Input.parse_input_event(motion);await process_frame
	var press=InputEventMouseButton.new();press.position=point;press.global_position=point;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);await process_frame
	press=press.duplicate();press.pressed=false;Input.parse_input_event(press);await settle()
func capture(name:String):
	if DisplayServer.get_name()=="headless":return
	game.queue_redraw();await settle();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+name+".png")
func key(code:int):
	var press=InputEventKey.new();press.keycode=code;press.physical_keycode=code;press.pressed=true;Input.parse_input_event(press);await process_frame
	press=press.duplicate();press.pressed=false;Input.parse_input_event(press);await settle()
func execute():
	DirAccess.make_dir_recursive_absolute(OUT)
	root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
	game.set_process(false);game.test_mode=true;game.save.fresh();game.save.path="user://navigation-hud.json";game.save.state.settings.skip_boss=true
	check(not game.save.state.settings.show_fps,"New profiles start with FPS display off")
	game.save.save();var stored=game.save.state.duplicate(true);stored.settings.erase("show_fps")
	FileAccess.open("user://legacy-navigation.json",FileAccess.WRITE).store_string(JSON.stringify(stored))
	var old=load("res://scripts/save_store.gd").new(game.db,"user://legacy-navigation.json")
	check(not old.state.settings.show_fps and old.state.meta==stored.meta,"Older saves gain a safe display default without losing progress")
	game.start_run();game.set_process(false)
	for name in ["Core_Gun_Gatling","Core_Gun_Cannon","Core_Gun_Tesla"]:game.player.append_segment(game.db.named(name).id)
	game.battle_hud.refresh();game.queue_redraw();await settle()
	await wait_map(game.tactical_radar.mini,false)
	check(not game.battle_hud.buffs.visible,"The right rail stays clear without active modifiers")
	check(not game.battle_hud.keys.visible and game.battle_hud.keys.text.is_empty(),"Routine movement instruction is absent")
	check(not game.performance_overlay.display.visible,"FPS panel stays hidden during combat when disabled")
	var rect=game.tactical_radar.map_bounds();var extent=root.get_visible_rect().size
	check(is_equal_approx(rect.end.x,extent.x-16) and is_equal_approx(rect.end.y,extent.y-16),"Hidden FPS panel frees the lower-right corner for the minimap")
	await capture("battle-fps-off")
	game.show_pause();await settle();await click(game.panel.get_node("FPSDisplayToggle"))
	check(game.save.state.settings.show_fps,"Actual pause-menu click enables FPS")
	var reload=load("res://scripts/save_store.gd").new(game.db,game.save.path)
	check(reload.state.settings.show_fps,"FPS preference survives save/reload")
	game.show_game();await settle()
	check(game.performance_overlay.display.visible,"Enabled FPS appears when resuming")
	check(game.tactical_radar.map_bounds().end.y<extent.y-70,"Enabled FPS keeps a separate lane below the minimap")
	await capture("battle-fps-on")
	game.show_pause();await settle();await click(game.panel.get_node("FPSDisplayToggle"))
	game.show_game();await settle()
	check(not game.save.state.settings.show_fps and not game.performance_overlay.display.visible,"A second pause-menu click turns FPS off immediately")
	var normal_path=game.save.path;game.save.path="user://missing-navigation-folder/save.json"
	check(not game.set_fps_display(true) and not game.save.state.settings.show_fps,"Failed preference save rolls back the visible setting")
	game.save.path=normal_path
	var map=game.tactical_radar.mini;var terrain=game.charcoal_terrain.world
	var before=terrain.chunks.size();var rooms=terrain.room_cache.size();var revision_before=terrain.revision;var random_state=game.combat.rng.state
	await wait_map(map,false)
	check(terrain.chunks.size()==before and terrain.room_cache.size()==rooms and terrain.revision==revision_before and game.combat.rng.state==random_state,"Survey sampling leaves live terrain caches and the combat random stream untouched")
	var builds=map.builds;map.prepare(game,false)
	check(map.builds==builds,"Unchanged terrain reuses its texture")
	var floor_count=0;var rock_count=0;var equal=true
	for y in map.cells.y:
		for x in map.cells.x:
			var cell=map.origin+Vector2i(x,y);var id=terrain.chunk_id(cell)
			if not terrain.chunks.has(id):continue
			var solid=terrain.chunks[id].solid[terrain.cell_index(cell)]!=0
			var pixel=map.image.get_pixel(x,y)
			equal=equal and is_equal_approx(pixel.r,0 if solid else 1)
			if solid:rock_count+=1
			else:floor_count+=1
	check(equal and floor_count>0 and rock_count>0,"Every mapped loaded cell matches actual walkable terrain")
	var distant=game.player.head+Vector2(2300,600)
	var explored=map.survey.explored.duplicate();var pixels=map.image.get_data()
	terrain.chunk_at(terrain.chunk_id(Vector2i((distant/24.0).floor())))
	await wait_map(map,false)
	check(map.survey.explored==explored and map.survey.exposure(distant)==0,"Loading remote enemy terrain cannot reveal it on the map")
	check(map.image.get_data()==pixels,"Terrain cache loading cannot produce a new map island")
	# Exercise real excavation, rather than editing the texture or cell data.
	var entry=terrain.move(Vector2.ZERO,Vector2(500,0),27)
	var original=map.image.duplicate();var revision=terrain.revision
	for i in 300:
		terrain.dig(entry,Vector2.RIGHT,Vector2.RIGHT,27,1.0/60,true)
		if terrain.revision>revision:break
	await wait_map(map,false)
	var opened=0
	for y in map.cells.y:
		for x in map.cells.x:
			if original.get_pixel(x,y).r<.5 and map.image.get_pixel(x,y).r>.5:opened+=1
	check(terrain.revision>revision and opened>0,"An actual mined opening appears on the navigation map")
	var target=game.combat.spawn(game.db.pool["250"],game.player.head+Vector2(700,-400))
	target.objective=true;target.warp=0
	var zoom=game.zoom;await key(KEY_TAB);game.queue_redraw();await settle()
	await wait_map(game.tactical_radar.large,true)
	check(game.radar_mode and game.zoom==zoom,"Tab opens a map without shrinking the combat camera")
	check(not game.battle_hud.skill_label.visible and not game.battle_hud.radar_label.visible,"Large map is clear of overlapping bottom instruments")
	check(root.get_visible_rect().encloses(game.tactical_radar.large_bounds()),"Large map fits the viewport")
	await capture("large-map")
	if DisplayServer.get_name()!="headless":
		var rendered=root.get_texture().get_image();var visible_terrain=0
		var region=game.tactical_radar.large_bounds().grow(-30)
		for y in range(int(region.position.y),int(region.end.y),20):
			for x in range(int(region.position.x),int(region.end.x),20):
				if rendered.get_pixel(x,y).get_luminance()>.24:visible_terrain+=1
		check(visible_terrain>100,"The native rendered map visibly shows terrain above its cached background")
	var full=game.tactical_radar.large
	var unloaded_floor=0;var continuous=true
	var canonical=terrain.get_script().new();canonical.seed_value=terrain.seed_value
	for y in full.cells.y:
		for x in full.cells.x:
			var cell=full.origin+Vector2i(x,y)
			if terrain.chunks.has(terrain.chunk_id(cell)):continue
			var wall=canonical.original_solid(cell)
			continuous=continuous and is_equal_approx(full.image.get_pixel(x,y).r,0 if wall else 1)
			if not wall:unloaded_floor+=1
	check(continuous and unloaded_floor>500,"Unloaded corridors remain connected across the whole regional chart")
	var baseline=full.image.get_data();var reveal_before=full.survey.explored.duplicate()
	for pos in [Vector2(-2100,-800),Vector2(2300,-600),Vector2(-1900,900),Vector2(2200,900)]:terrain.chunk_at(terrain.chunk_id(Vector2i((pos/24.0).floor())))
	full.signature=[];await wait_map(full,true)
	check(full.image.get_data()==baseline and full.survey.explored==reveal_before,"The same chart is pixel-identical before and after scattered remote chunk loads")
	var wheel=InputEventMouseButton.new();wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.pressed=true;Input.parse_input_event(wheel);await settle()
	await wait_map(full,true,2)
	check(game.tactical_radar.map_level==2 and game.zoom==zoom,"Mouse-wheel map scale leaves the combat camera unchanged")
	await capture("large-map-zoom-out")
	await key(KEY_TAB);check(not game.radar_mode and game.battle_hud.skill_label.visible,"Tab returns to the normal instruments")
	for size in [Vector2i(960,600),Vector2i(800,600)]:
		root.size=size;await settle();game.queue_redraw();await settle()
		check(root.get_visible_rect().encloses(game.tactical_radar.map_bounds()),"Bottom-corner minimap fits "+str(size))
		await capture("small-"+str(size.x))
	await key(KEY_TAB);await capture("large-map-800")
	check(root.get_visible_rect().encloses(game.tactical_radar.large_bounds()),"Large map and its legend fit an 800-pixel window")
	await key(KEY_TAB)
	root.size=Vector2i(1440,900);game.show_menu();game.show_options();await settle()
	await click(game.panel.get_node("FPSDisplayToggle"))
	check(game.options_draft.show_fps and not game.save.state.settings.show_fps,"Settings switch stages the display preference until Apply")
	game.apply_options();await settle()
	check(game.save.state.settings.show_fps,"Apply commits the settings-page FPS preference")
	await capture("settings")
	game.show_game();game.set_process(false)
	var trail:Array[Vector2]=[];var start=Vector2(game.player.head)
	for i in 900:
		game.player.step(1.0/60,Vector2.RIGHT,false)
		full.survey.observe(game)
		if i%60==0:trail.append(game.player.head)
	check(game.player.head.distance_to(start)>300 and trail.all(func(point):return full.survey.exposure(point)>.8),"Actual travel leaves a persistent connected exploration trail")
	await key(KEY_TAB);game.tactical_radar.map_level=1;await wait_map(full,true)
	await capture("large-map-explored")
	await key(KEY_TAB)
	game.start_run();game.set_process(false);full.survey.observe(game)
	var fresh=load("res://scripts/navigation_map.gd").Survey.new();fresh.observe(game)
	check(full.survey.explored==fresh.explored,"A new run resets exploration instead of retaining the previous journey")
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await settle()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"mapped_floor_cells":floor_count,"mapped_rock_cells":rock_count,"unloaded_corridor_pixels":unloaded_floor,"longest_survey_slice_us":maxi(map.max_slice_us,full.max_slice_us)}
	FileAccess.open(OUT+"report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
