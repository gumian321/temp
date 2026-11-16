extends "res://tests/test_centipede_scene.gd"
## Native pixel comparisons for live poses, full bodies and layered feedback.
var rows:Array=[]
func settle():
	for i in 4:await process_frame
func set_mode(enabled:bool):
	game.centipede_body_batch.enabled=enabled
	game.soft_organs.gpu.use_instance_batch=enabled
	game.cave_terrain.use_detail_batch=enabled
	preload("res://scripts/boss_direction.gd").use_ordered_instances=enabled
	game.battle_hud.use_submission_order=enabled
	for item in game.battle_hud.find_children("*","Label",true,false):item.z_index=1 if enabled else 0
	for item in game.battle_hud.find_children("*","TextureRect",true,false):
		if item.material==game.UI.icon_material():item.z_index=2 if enabled else 0
	game.queue_redraw();game.cave_terrain.details.queue_redraw()
func picture(enabled:bool)->Dictionary:
	set_mode(enabled);await settle();await RenderingServer.frame_post_draw
	return {"image":root.get_texture().get_image(),"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
func delta(a:Image,b:Image)->Dictionary:
	var left=a.get_data();var right=b.get_data();var maximum=0;var changed=0;var total=0
	for i in left.size():
		var d=absi(int(left[i])-int(right[i]));maximum=maxi(maximum,d);total+=d
		if d:changed+=1
	return {"max":maximum,"changed":changed,"mean":float(total)/left.size(),"channel_count":left.size()}
func compare(tag:String):
	# Finish the asynchronous navigation texture before freezing pixel samples.
	# Otherwise a map upload between the two pictures is unrelated to batching.
	game.tactical_radar.mini.prepare(game,false)
	while not game.tactical_radar.mini.job.is_empty():game.tactical_radar.mini.advance(10000)
	game.tactical_radar.set_process(false)
	# The original renderer lazily initializes feedback caches on a new character.
	# Compare gameplay state after the reference render has initialized them.
	var before=await picture(false)
	var state=[game.player.parts.duplicate(true),game.player.pending.duplicate(),game.combat.rng.state,game.run.elapsed]
	var after=await picture(true)
	var pixels=delta(before.image,after.image)
	var row={"tag":tag,"baseline_draws":before.draws,"batched_draws":after.draws,"pixels":pixels,"body_commands":game.centipede_body_batch.count,"organ_instances":game.soft_organs.gpu.instance_batch.count}
	rows.append(row);print("DC3_PIXELS=",JSON.stringify(row))
	check(pixels.max<=3 and pixels.changed<=pixels.channel_count*.0005,"Same artwork, pose, tint and overlap within subpixel rounding: "+tag)
	check(after.draws<=before.draws,"Batch never adds submissions: "+tag)
	check(state==[game.player.parts,game.player.pending,game.combat.rng.state,game.run.elapsed],"Rendering leaves gameplay state unchanged: "+tag)
	if pixels.max>5:
		before.image.save_png("res://artifacts/dc3-"+tag+"-original.png");after.image.save_png("res://artifacts/dc3-"+tag+"-batched.png")
	game.tactical_radar.set_process(true)
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(1);return
	root.size=Vector2i(1440,900);set_meta("performance_fixture",true)
	game=load("res://main.tscn").instantiate();root.add_child(game);await settle()
	# This suite measures the complete 601-command stream. Viewport reduction
	# and reentry are covered separately by test_offscreen_visuals_scene.
	game.use_offscreen_visuals=false
	game.set_process(false);game.test_mode=true;game.save.state.settings.skip_boss=true;game.start_run();game.set_process(false)
	game.combat.enemies.clear();game.combat.bullets.clear();game.combat.drones.clear();game.combat.effects.clear()
	game.performance_overlay.visible=false
	var names=["Core_Gun_Gatling","Core_Gun_Cannon","Core_Gun_Shotgun","Core_Gun_Tesla","Core_Shield","Core_Repair"]
	for i in 60:check(game.player.append_segment(game.db.named(names[i%names.size()]).id),"Grow full body %d"%i)
	game.camera=game.player.head-Vector2(310,0)
	for sample in 6:
		for frame in 8:
			game.player.step(1.0/60,Vector2.RIGHT.rotated(sample*.6),false);game.player_legs.step(game.player,1.0/60)
		game.test_time=.417+sample*.137;game.leg_phase=sample*.37
		for i in game.player.parts.size():
			var part=game.player.parts[i]
			part.organ_pulse=.18 if sample%2==0 else .037
			part.cloaked=sample==3 and i%2==0
			part.feedback_pulses={"installed":.2} if sample==4 else {}
		game.zoom=[.65,1.0,1.75,1.0,.8,1.0][sample]
		root.size=Vector2i(1280,720) if sample==4 else Vector2i(1440,900)
		await compare("full60-pose%d"%sample)
		check(game.centipede_body_batch.count==601,"All four legs, eight links, shell and connector survive at60: %d"%sample)
	# Unsupported organ textures remain on the original renderer, between batches.
	game.player.configure_character("spider")
	for name in names:game.player.append_segment(game.db.named(name).id)
	game.player.refresh_positions();game.test_time=.831;game.zoom=1.5;game.camera=game.player.head
	await compare("spider-mixed-organs")
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.process_mode=Node.PROCESS_MODE_DISABLED;game.queue_free();await settle()
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"rows":rows,"scope":"Same-frame native image and state comparisons. Tolerance covers sparse GPU transform/texture interpolation rounding; no artwork or simulation reductions."}
	FileAccess.open("res://artifacts/dc3-batches-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"));print(JSON.stringify(report));quit(0 if report.passed else 1)
