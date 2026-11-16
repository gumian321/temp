extends "res://tests/test_centipede_scene.gd"
const OUTPUT="res://artifacts/offscreen-visuals-20261030/"
class ProfileGame extends "res://scripts/main.gd":
	var draw_us=0
	func _draw():
		var started=Time.get_ticks_usec();super._draw();draw_us=Time.get_ticks_usec()-started
var rows:Array=[]
func settle():
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
func picture(cull:bool)->Dictionary:
	game.use_offscreen_visuals=cull;game.queue_redraw();await settle()
	return {"image":root.get_texture().get_image(),"commands":game.centipede_body_batch.count}
func compare_body(tag:String):
	game.tactical_radar.mini.prepare(game,false)
	while not game.tactical_radar.mini.job.is_empty():game.tactical_radar.mini.advance(10000)
	game.tactical_radar.set_process(false)
	var before=await picture(false)
	var simulation=[game.player.parts.duplicate(true),game.player.body_poses.duplicate(true),game.combat.rng.state,game.run.elapsed]
	var after=await picture(true)
	var exact=before.image.get_data()==after.image.get_data()
	check(exact,"Exact visible body pixels, leg tips, links and tint: "+tag)
	check(simulation==[game.player.parts,game.player.body_poses,game.combat.rng.state,game.run.elapsed],"Culling changes no gameplay state: "+tag)
	rows.append({"tag":tag,"exact_pixels":exact,"full_commands":before.commands,"visible_commands":after.commands})
	if not exact:
		before.image.save_png(OUTPUT+tag+"-before.png");after.image.save_png(OUTPUT+tag+"-after.png")
	game.tactical_radar.set_process(true)
func particle_board(cull:bool)->Dictionary:
	var viewport=SubViewport.new();viewport.size=Vector2i(640,480);viewport.world_2d=World2D.new()
	viewport.transparent_bg=true;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(viewport)
	var fx=load("res://scripts/particle_effects.gd").new();viewport.add_child(fx);fx.setup(game.db);fx.use_offscreen_culling=cull
	fx.configure_view(Rect2(0,0,640,480))
	return {"viewport":viewport,"fx":fx}
func persistent_frame(board:Dictionary,at:Vector2,seed_nodes:bool=false):
	board.fx.sync_engines([{"key":"engine","position":at,"angle":.4,"active":true,"boost":true}],1.0/60)
	board.fx.sync_flames([{"kind":"flame","owner":"fire","position":at+Vector2(80,40),"end":at+Vector2(230,60)}],1.0/60)
	if seed_nodes:
		for node in board.fx.get_children():
			node.use_fixed_seed=true;node.seed=1234+int(node.get_meta(&"particle_order"));node.fixed_fps=60;node.restart(true)
func pixels_used(img:Image)->int:
	var total=0;var bytes=img.get_data()
	for i in range(3,bytes.size(),4):
		if bytes[i]>0:total+=1
	return total
func particle_checks():
	var reference=particle_board(false);var optimized=particle_board(true)
	for board in [reference,optimized]:persistent_frame(board,Vector2(260,210),true)
	for frame in 90:
		for board in [reference,optimized]:persistent_frame(board,Vector2(260+sin(frame*.02)*15,210))
		await process_frame
	await RenderingServer.frame_post_draw
	var first:Image=reference.viewport.get_texture().get_image();var second:Image=optimized.viewport.get_texture().get_image()
	check(pixels_used(first)>50,"Native engine and flame particles actually render")
	check(first.get_data()==second.get_data(),"Visible engine and flame particles retain exact seeded pixels")
	for board in [reference,optimized]:
		board.fx.configure_view(Rect2(20000,20000,640,480));board.fx.position=Vector2(-20000,-20000)
	for frame in 120:
		for board in [reference,optimized]:persistent_frame(board,Vector2(320+frame*.5,240))
		await process_frame
	check(optimized.fx.get_child_count()==0 and optimized.fx.parked.size()==2,"Offscreen particle simulation has zero attached emitters")
	for board in [reference,optimized]:board.fx.configure_view(Rect2(0,0,640,480));board.fx.position=Vector2.ZERO
	await process_frame;await RenderingServer.frame_post_draw
	var restored:Image=optimized.viewport.get_texture().get_image()
	check(pixels_used(restored)>50,"Cached particles render a full live effect on their first reentry frame")
	restored.save_png(OUTPUT+"particles-reentry.png")
	optimized.fx.configure_view(Rect2(20000,20000,640,480));optimized.fx.process_mode=Node.PROCESS_MODE_DISABLED
	optimized.fx.configure_view(Rect2(0,0,640,480))
	await process_frame;await RenderingServer.frame_post_draw
	var paused:Image=optimized.viewport.get_texture().get_image()
	check(pixels_used(paused)>50,"A paused camera change also restores cached particle buffers")
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	check(paused.get_data()==optimized.viewport.get_texture().get_image().get_data(),"Restored particles inherit pause immediately after warming")
	# A source that was never seen must also render on its first visible frame.
	optimized.fx.clear();await process_frame
	optimized.fx.configure_view(Rect2(20000,20000,640,480))
	for frame in 120:persistent_frame(optimized,Vector2(320,240))
	check(optimized.fx.get_child_count()==0,"Never-seen sources perform no particle simulation")
	optimized.fx.configure_view(Rect2(0,0,640,480))
	await process_frame;await RenderingServer.frame_post_draw
	check(pixels_used(optimized.viewport.get_texture().get_image())>50,"Never-seen emitters prewarm before their first visible frame")
	for board in [reference,optimized]:board.viewport.queue_free()
	await process_frame
func timing(cull:bool)->float:
	game.use_offscreen_visuals=cull;var times:Array=[]
	for frame in 65:
		game.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
		if frame>=15:times.append(game.draw_us)
	times.sort();return float(times[times.size()/2])/1000
func execute():
	if DisplayServer.get_name()=="headless":push_error("Native renderer required");quit(1);return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.size=Vector2i(1440,900);set_meta("performance_fixture",true)
	game=ProfileGame.new();root.add_child(game);await settle();game.set_process(false)
	game.test_mode=true;game.save.state.settings.skip_boss=true;game.start_run();game.set_process(false)
	game.combat.enemies.clear();game.combat.bullets.clear();game.combat.drones.clear();game.combat.effects.clear();game.combat.loot.clear()
	game.particle_effects.clear();game.performance_overlay.hide();game.charcoal_terrain.world.enabled=false
	for i in 60:game.player.append_segment(game.db.named("Core_Gun_Gatling").id)
	game.player_legs.step(game.player,1.0/60);game.test_time=.42;game.leg_phase=.81
	for batched in [true,false]:
		game.centipede_body_batch.enabled=batched
		for zoom_value in [.45,1.0,2.4]:
			game.zoom=zoom_value
			for index in [0,24,60]:
				game.camera=game.player.segment_pose(index).point
				await compare_body(("gpu" if batched else "fallback")+"-z"+str(zoom_value)+"-part"+str(index))
	game.centipede_body_batch.enabled=true;game.zoom=1.0;game.camera=Vector2(50000,50000)
	await compare_body("entire-body-hidden")
	check(game.centipede_body_batch.count==0 and game.centipede_body_batch.instances.visible_instance_count==0,"A fully hidden body submits zero instances and clears its old batch")
	game.camera=game.player.head;game.zoom=1.3;game.camera_kick=Vector2(16,-11);root.size=Vector2i(800,600)
	await compare_body("resize-and-camera-kick")
	check(game.body_link_visible(Vector2(-500,300),Vector2(1300,300)),"Crossing connector remains visible with both anchors outside")
	# Cover tight turns, feedback displacement and camera return to the tail.
	game.player.terrain=null
	for frame in 120:game.player.step(1.0/60,Vector2.RIGHT.rotated(frame*.037),false);game.player_legs.step(game.player,1.0/60,Rect2(50000,50000,100,100))
	game.camera=game.player.segment_pose(3).point;game.camera_kick=Vector2.ZERO;game.zoom=1.7
	await compare_body("curved-body-reentry")
	(await picture(true)).image.save_png(OUTPUT+"body-reentry.png")
	await particle_checks()
	root.size=Vector2i(1440,900);game.zoom=1;game.camera=game.player.head
	var perf:Array=[]
	for cull in [false,true,true,false]:perf.append({"culling":cull,"draw_median_ms":await timing(cull),"commands":game.centipede_body_batch.count})
	var report={"passed":checks.all(func(item):return item.passed),"checks":checks,"body_pixel_comparisons":rows,"submission_abba":perf,"scope":"Native exact visible-pixel and gameplay-state checks at three zoom levels, head/middle/tail views, both rendering paths, resize, full exit and curved reentry; seeded visible particles, first-frame resume and allocation/processing checks. Submission timings are a short frozen-scene measurement, not whole-game FPS."}
	FileAccess.open(OUTPUT+"native.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report))
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.process_mode=Node.PROCESS_MODE_DISABLED;game.queue_free();await process_frame
	quit(0 if report.passed else 1)
