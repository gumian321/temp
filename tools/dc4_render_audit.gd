extends "res://tools/render_batch_audit.gd"
## Actual renderer comparisons with production caches; simulation stays frozen.
var checks:Array=[]
var rows:Array=[]
func check(value:bool,label:String):
	checks.append({"passed":value,"label":label})
	if not value:printerr("DC4_CHECK_FAILED=",label)
func caches()->Array:
	return [game.battle_hud.get_meta(&"canvas_redraw_cache"),game.performance_overlay.display.get_meta(&"canvas_redraw_cache"),game.tactical_radar.frame.get_meta(&"canvas_redraw_cache")]
func mode(enabled:bool):
	for cache in caches():cache.set_enabled(enabled)
	game.cave_terrain.use_unified_pass=enabled
	game.cave_terrain.unified_pass.toggle(game.cave_terrain,enabled)
	if enabled:game.cave_terrain.unified_pass.sync(game.cave_terrain)
func compare(tag:String):
	mode(false);var baseline=await sample("original")
	var before=game.get_viewport().get_texture().get_image()
	mode(true);var batched=await sample("cached")
	var after=game.get_viewport().get_texture().get_image();var pixels=image_delta(before,after)
	var row={"tag":tag,"baseline":baseline,"batched":batched,"pixels":pixels,"terrain_build_us":game.cave_terrain.unified_pass.build_us}
	rows.append(row);print("DC4_COMPARISON=",JSON.stringify(row))
	check(pixels.maximum_channel_error<=3,"Native pixels preserve artwork and alignment: "+tag)
	check(batched.draw_calls_mean<baseline.draw_calls_mean,"Fewer whole-frame draws: "+tag)
	if tag=="1440x900" or pixels.maximum_channel_error>3:
		before.save_png(folder.path_join("dc4-"+tag+"-before.png"));after.save_png(folder.path_join("dc4-"+tag+"-after.png"))
func live_compare(tag:String,change:Callable):
	mode(true)
	for i in 3:await get_tree().process_frame
	var counts=caches().map(func(cache):return cache.updates)
	change.call()
	await RenderingServer.frame_post_draw
	var cached=game.get_viewport().get_texture().get_image()
	check(counts!=caches().map(func(cache):return cache.updates),"Live change invalidates cached UI: "+tag)
	mode(false)
	for i in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var original=game.get_viewport().get_texture().get_image();var pixels=image_delta(original,cached)
	check(pixels.maximum_channel_error<=3,"Same-frame update matches native controls: "+tag)
	if pixels.maximum_channel_error>3:
		cached.save_png(folder.path_join("dc4-"+tag+"-cached.png"));original.save_png(folder.path_join("dc4-"+tag+"-reference.png"))
	mode(true)
func execute():
	if OS.get_environment("RBPEW_AUDIT_DC4_CPU")=="1":
		var bench=load("res://tools/dc4_cpu_audit.gd").new();bench.clock=get_parent().cpu_clock_kernel;add_child(bench);bench.setup(game,folder);return
	get_tree().paused=true;game.performance_overlay.set_process(false)
	for dimensions in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,600),Vector2i(1373,817)]:
		game.get_window().size=dimensions
		for i in 8:await get_tree().process_frame
		await compare("%dx%d"%[dimensions.x,dimensions.y])
	game.get_window().size=Vector2i(1440,900)
	for i in 8:await get_tree().process_frame
	game.battle_hud.health.reading(13,100,"13 / 100")
	game.battle_hud.skill_label.text="冷却 12.3 秒"
	game.battle_hud.encounter_label.text="警报：新的精英群";game.battle_hud.encounter_label.visible=true
	game.battle_hud.skill_icon.modulate=Color(1,.7,.8,.8)
	game.performance_overlay.reading.text="40 FPS   25.00 ms"
	await compare("live-values")
	var counts=caches().map(func(cache):return cache.updates)
	for i in 10:await get_tree().process_frame
	check(counts==caches().map(func(cache):return cache.updates),"Unchanged UI reuses pixels without offscreen rendering")
	game.performance_overlay.display.visible=false
	await compare("hidden")
	game.performance_overlay.display.visible=true
	await compare("reshown")
	await live_compare("health",func():game.battle_hud.health.reading(81,100,"81 / 100"))
	await live_compare("text",func():game.battle_hud.skill_label.text="冷却 0.9 秒")
	await live_compare("tint",func():game.battle_hud.skill_icon.modulate=Color(.5,.9,1,.6))
	await live_compare("overlay",func():game.performance_overlay.reading.text="60 FPS   16.67 ms")
	await live_compare("bar-tint",func():game.battle_hud.health.modulate=Color(.5,.7,.9,.8))
	game.battle_hud.fuel.reading(80,100,"80%")
	for i in 4:await get_tree().process_frame
	var fuel_updates=game.battle_hud.get_meta(&"canvas_redraw_cache").updates
	for value in range(81,89):
		game.battle_hud.fuel.reading(value,100,"%d%%"%value)
		await RenderingServer.frame_post_draw
	check(fuel_updates==game.battle_hud.get_meta(&"canvas_redraw_cache").updates,"Continuous fuel bar and number changes do not repaint the HUD cache")
	await compare("continuous-fuel")
	await live_compare("hidden-fuel",func():game.battle_hud.fuel.visible=false)
	await live_compare("reshown-fuel",func():game.battle_hud.fuel.visible=true)
	var momentum=game.combat.momentum
	momentum.chain=5;momentum.remaining=momentum.CHAIN_WINDOW*.7
	game.battle_hud.streak.reading(momentum,game.db,true)
	game.battle_hud.queue_redraw();game.battle_hud.live_fills.queue_redraw()
	game.battle_hud.escort_title.visible=true;game.battle_hud.escort_progress=.6
	await compare("visible-progress")
	for i in 4:await get_tree().process_frame
	var hud_updates=game.battle_hud.get_meta(&"canvas_redraw_cache").updates
	momentum.remaining=momentum.CHAIN_WINDOW*.23;game.battle_hud.streak.reading(momentum,game.db,true)
	game.battle_hud.escort_progress=.8;game.battle_hud.live_fills.queue_redraw()
	await RenderingServer.frame_post_draw
	var live_progress=game.get_viewport().get_texture().get_image()
	check(hud_updates==game.battle_hud.get_meta(&"canvas_redraw_cache").updates,"Animated progress does not repaint the complete HUD")
	mode(false)
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	check(image_delta(live_progress,game.get_viewport().get_texture().get_image()).maximum_channel_error<=3,"Uncached animated progress updates in the same frame")
	mode(true)
	var world=game.charcoal_terrain.world
	var chunk=world.chunk_at(game.cave_terrain.visible_chunks[game.cave_terrain.visible_chunks.size()/2])
	var index=-1
	for i in chunk.solid.size():
		if chunk.solid[i]>0:index=i;break
	check(index>=0,"Dynamic terrain fixture contains solid rock")
	if index>=0:
		var builds=game.cave_terrain.unified_pass.builds
		chunk.damage[index]=1;chunk.damage_version+=1;game.cave_terrain.sync()
		for i in 3:await get_tree().process_frame
		check(game.cave_terrain.unified_pass.builds>builds,"Mining crack changes rebuild the unified stream")
		await compare("mining-cracks")
		builds=game.cave_terrain.unified_pass.builds
		chunk.solid[index]=0;chunk.damage.erase(index);chunk.version+=1;chunk.damage_version+=1;game.cave_terrain.sync()
		for i in 3:await get_tree().process_frame
		check(game.cave_terrain.unified_pass.builds>builds,"Removed rock refreshes unified geometry immediately")
		await compare("mined-opening")
	# The GUI stays in its original tree, so native hit testing must still work.
	get_tree().paused=false;game.set_process(false)
	var button:Button=game.battle_hud.build_button
	var press=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=button.get_global_rect().get_center()
	game.get_viewport().push_input(press,true)
	var release=press.duplicate();release.pressed=false;game.get_viewport().push_input(release,true)
	for i in 4:await get_tree().process_frame
	check(game.screen=="build","Cached armory button receives a real GUI click")
	game.show_game()
	for i in 5:await get_tree().process_frame
	check(is_instance_valid(game.battle_hud.get_meta(&"canvas_redraw_cache")),"New game HUD attaches a fresh cache after closing armory")
	check(game.performance_overlay.display.get_children().filter(func(node):return node.get_script()==preload("res://scripts/canvas_redraw_cache.gd")).size()==1,"Persistent overlay owns one cache across HUD recreation")
	var result={"passed":checks.all(func(item):return item.passed),"checks":checks,"rows":rows,"scope":"Native whole-frame draw calls, same-state RGBA and GUI input. Cached compositing allows <=3/255 rounding; no simulation or artwork reductions."}
	FileAccess.open(folder.path_join("dc4-render.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	FileAccess.open(folder.path_join("replay-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":result.passed,"frame":{},"counts":{"actors":game.combat.enemies.size(),"parts":game.player.parts.size()}}))
	game.cursor_system.shutdown();game.audio_system.shutdown();get_tree().quit(0 if result.passed else 1)
