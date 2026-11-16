extends "res://tests/test_combat_evolution_scene.gd"
## Instrument the unchanged upgrade fixture; never serves as a whole-run FPS claim.
const TARGET_ROOT="res://artifacts/dense60-20261106/"
class ProfileGame extends "res://scripts/main.gd":
	var draw_us=0
	func _draw():
		var began=Time.get_ticks_usec()
		super._draw()
		draw_us=Time.get_ticks_usec()-began
class ProfileFX extends "res://scripts/weapon_fx.gd":
	var costs:Dictionary={}
	func record(key:String,began:int):costs[key]=int(costs.get(key,0))+Time.get_ticks_usec()-began
	func paint_projectile(canvas,shot:Dictionary,time:float,zoom:float):
		var began=Time.get_ticks_usec();super.paint_projectile(canvas,shot,time,zoom);record("projectile",began)
	func paint_effect(canvas,effect:Dictionary,zoom:float):
		var began=Time.get_ticks_usec();super.paint_effect(canvas,effect,zoom);record(str(effect.kind)+"/"+str(effect.get("fx_family","")),began)
func summary(values:Array)->Dictionary:
	values.sort()
	var total=0.0
	for value in values:total+=value
	return {"mean":total/values.size(),"p50":values[values.size()/2],"p95":values[int(values.size()*.95)],"p99":values[int(values.size()*.99)],"max":values[-1],"within_60fps_percent":float(values.filter(func(v):return v<=1000.0/60).size())*100/values.size()}
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native rendering required");quit(1);return
	DirAccess.make_dir_recursive_absolute(TARGET_ROOT)
	root.size=Vector2i(1440,900)
	game=ProfileGame.new();root.add_child(game);await process_frame
	game.set_process(false);game.test_mode=true;game.save.state.settings.skip_boss=true
	var profile=OS.get_environment("RBPEW_DENSE60_ATTRIBUTION")!="0"
	game.audio_system.shutdown()
	game.weapon_fx=ProfileFX.new() if profile else load("res://scripts/weapon_fx.gd").new()
	setup(4,true)
	game.test_time=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	game.performance_profile_enabled=profile;game.combat.profile_enabled=profile
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var rows:Array=[]
	var warmup=90
	var frames=300
	if not OS.get_environment("RBPEW_DENSE60_FRAMES").is_empty():frames=maxi(120,int(OS.get_environment("RBPEW_DENSE60_FRAMES")))
	for frame in warmup+frames:
		game.performance_samples.clear();game.combat.phase_times.clear()
		if profile:game.weapon_fx.costs.clear()
		var began=Time.get_ticks_usec()
		game.combat.step(1.0/60,Vector2(600,0),false)
		var simulated=Time.get_ticks_usec()
		game.combat.audio_events.clear();game.player.feedback_events.clear()
		game.test_time+=1.0/60;game.camera=game.player.head+Vector2(140,0);game.center=Vector2(720,450);game.zoom=.85
		game.sync_camera_layers();game.insect_layer.sync(game,1.0/60);game.queue_redraw()
		var synced=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		if frame<warmup:continue
		rows.append({"frame_ms":(Time.get_ticks_usec()-began)/1000.0,"combat_ms":(simulated-began)/1000.0,"visual_sync_ms":(synced-simulated)/1000.0,"draw_ms":game.draw_us/1000.0,"engine_process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000,"render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),"render_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"actors":game.combat.enemies.size(),"bullets":game.combat.bullets.size()+game.combat.mutation_weapons.shots.size(),"effects":game.combat.effects.size(),"main":game.performance_samples.duplicate(true),"combat":game.combat.phase_times.duplicate(),"fx":game.weapon_fx.costs.duplicate() if profile else {}})
	var stats:Dictionary={};var phases:Dictionary={}
	for key in ["frame_ms","combat_ms","visual_sync_ms","draw_ms","engine_process_ms","render_cpu_ms","render_gpu_ms","draw_calls","actors","bullets","effects"]:stats[key]=summary(rows.map(func(row):return row[key]))
	for row in rows:
		for group in ["main","combat","fx"]:
			for key in row[group]:
				var elapsed=float(row[group][key].microseconds) if group=="main" else float(row[group][key])
				var path=group+"/"+key
				phases[path]=float(phases.get(path,0))+elapsed/1000.0/rows.size()
	var tag=OS.get_environment("RBPEW_DENSE60_TAG").validate_filename()
	if tag.is_empty():tag="baseline"
	var state={"actors":game.combat.enemies.size(),"bullets":game.combat.bullets.size(),"effects":game.combat.effects.size(),"shots":game.combat.statistics.get("stat_BulletsFired",0),"hp":game.combat.enemies.map(func(e):return e.hp),"rng":str(game.combat.rng.state)}
	root.get_texture().get_image().save_png(TARGET_ROOT+tag+".png")
	var report={"scope":"Unchanged 80 stationary durable targets, 12 tier-four organs, 1440x900 OpenGL, fixed 1/60 simulation with native unthrottled rendering; not moving AI/cave whole-run FPS.","tag":tag,"attribution":profile,"renderer":RenderingServer.get_video_adapter_name(),"frames":frames,"summary":stats,"phases_ms":phases,"state":state,"rows":rows}
	FileAccess.open(TARGET_ROOT+tag+".json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game.cursor_system.shutdown();game.particle_effects.clear();game.queue_free();await process_frame;await process_frame
	print(JSON.stringify({"passed":true,"summary":stats,"phases_ms":phases}));quit(0)
