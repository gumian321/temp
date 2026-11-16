extends SceneTree
## Native production rendering, deterministic presentation fixture and bounded load.
var game
var checks:Array=[]
var results:Array=[]
const OUTPUT="res://artifacts/combat-escalation-20261106/"
func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:printerr("FAIL: ",label)
func render_step():
	game.test_time+=1.0/60
	game.camera=game.player.head+Vector2(140,0)
	game.center=Vector2(720,450);game.zoom=.85
	game.sync_camera_layers()
	game.insect_layer.sync(game,1.0/60)
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
func setup(tier:int,dense:bool):
	game.start_run();game.set_process(false)
	game.combat.terrain.enabled=false
	game.combat.enemies.clear();game.combat.patrols.clear();game.combat.bullets.clear();game.combat.effects.clear();game.combat.drones.clear()
	game.tutorials.visible=false;game.performance_overlay.visible=false
	game.player.parts[0].cooldown=10000.0
	var names=["Core_Gun_Gatling","Core_Gun_Tesla","Core_Gun_Cannon"]
	if dense:names.append_array(["Core_Gun_Gatling","Core_Gun_Tesla","Core_Gun_Cannon","Core_Gun_Shotgun","Core_Gun_Rocket","Core_Gun_Flame Thrower","Core_Gun_Sniper","Core_Gun_Flak","expanded_boneblade_core"])
	for name in names:
		var core=game.db.named(name) if not name.begins_with("expanded_") else game.db.asset(name)
		game.player.append_segment(core.id)
		game.player.parts[-1].fusion_level=tier
	game.player.refresh_upgrades();game.player.refresh_positions()
	for part in game.player.parts:part.hp=10000000.0;part.max_hp=10000000.0;part.angle=0
	for i in (80 if dense else 32):
		var at=Vector2(90+(i%8)*60,-180+floorf(float(i)/8)*95)
		if dense:at=Vector2.from_angle(float(i)*2.399963)*(250+(i%7)*45)
		var enemy=game.combat.spawn(game.db.pool["255" if dense and i%5==0 else "250"],at)
		enemy.hp=10000000.0;enemy.max_hp=enemy.hp;enemy.mission_controlled=true;enemy.stun=10000.0;enemy.guns=[]
	game.combat.refresh_spatial()
	game.camera=game.player.head+Vector2(140,0);game.update_source_hud()
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native rendering required");quit(1);return
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.size=Vector2i(1440,900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.set_process(false);game.test_mode=true;game.save.state.settings.skip_boss=true
	game.audio_system.shutdown()
	for tier in [1,4]:
		setup(tier,false)
		for part in game.player.parts:part.cooldown=10000.0
		for i in range(1,game.player.parts.size()):
			var core=game.player.effective_core(i)
			game.combat.fire(core,game.player.weapon_origin(i),Vector2.RIGHT,true,{},game.player.attack_boost(i,core),false,0,game.player.weapon_visual_scale(i),"player:"+str(i))
		for frame in 11:
			game.combat.step(1.0/60,Vector2(600,0),false)
			await render_step()
		var image=root.get_texture().get_image()
		var path=OUTPUT+"tier-"+str(tier)+".png"
		check(image!=null and not image.is_empty() and image.save_png(path)==OK,"Native tier %d comparison renders"%tier)
		results.append({"kind":"comparison","tier":tier,"actors":game.combat.enemies.size(),"shots":game.combat.statistics.get("stat_BulletsFired",0),"effects":game.combat.effects.size(),"capture":path})
	setup(4,true)
	var samples:Array=[];var max_bullets=0;var max_effects=0
	for frame in 210:
		var began=Time.get_ticks_usec()
		game.combat.step(1.0/60,Vector2(600,0),false)
		game.combat.audio_events.clear();game.player.feedback_events.clear()
		await render_step()
		max_bullets=maxi(max_bullets,game.combat.bullets.size()+game.combat.mutation_weapons.shots.size())
		max_effects=maxi(max_effects,game.combat.effects.size())
		if frame>=60:samples.append((Time.get_ticks_usec()-began)/1000.0)
	var total=0.0
	for elapsed in samples:total+=elapsed
	samples.sort()
	results.append({"kind":"native_fixed_tick_load","scope":"1440x900 OpenGL, 80 stationary durable targets, 12 tier-four organs; real combat, trails, effects and rendering; 1/60 fixed simulation with native unthrottled rendering. Excludes moving AI, cave pathfinding and natural progression; not whole-run FPS.","adapter":RenderingServer.get_video_adapter_name(),"samples":samples.size(),"mean_frame_ms":total/samples.size(),"p95_frame_ms":samples[int(samples.size()*.95)],"max_bullets":max_bullets,"max_effects":max_effects,"pending_jobs":game.combat.evolution.pending.size()})
	check(game.combat.evolution.pending.size()<=game.combat.evolution.MAX_PENDING,"Dense mixed fire remains within its scheduling budget")
	check(max_bullets>30 and max_effects>20,"Native load exercises real dense attacks and impacts")
	var image=root.get_texture().get_image()
	check(image.save_png(OUTPUT+"mixed-tier-4.png")==OK,"Dense mixed combat screenshot saves")
	game.cursor_system.shutdown();game.particle_effects.clear();game.queue_free()
	await process_frame;await process_frame
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"results":results}
	FileAccess.open(OUTPUT+"scene.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
