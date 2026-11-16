extends SceneTree
## Isolate GDScript submission cost from enemy AI and real-time path budgets.
class ProfileGame extends "res://scripts/main.gd":
	var submission_us=0
	func _draw():
		var started=Time.get_ticks_usec();super._draw();submission_us=Time.get_ticks_usec()-started
var game
func _initialize():call_deferred("execute")
func configure(enabled:bool):
	game.centipede_body_batch.enabled=enabled;game.soft_organs.gpu.use_instance_batch=enabled;game.cave_terrain.use_detail_batch=enabled
	preload("res://scripts/boss_direction.gd").use_ordered_instances=enabled
	for node in game.battle_hud.find_children("*","Label",true,false):node.z_index=1 if enabled else 0
	for node in game.battle_hud.find_children("*","TextureRect",true,false):
		if node.material==game.UI.icon_material():node.z_index=2 if enabled else 0
	game.cave_terrain.details.queue_redraw()
func summary(values:Array)->Dictionary:
	values.sort();var total=0.0
	for value in values:total+=value
	return {"mean_ms":total/values.size()/1000,"median_ms":float(values[values.size()/2])/1000,"p95_ms":float(values[int(values.size()*.95)])/1000}
func execute():
	root.size=Vector2i(1440,900);set_meta("performance_fixture",true)
	game=ProfileGame.new();root.add_child(game);await process_frame;game.set_process(false)
	game.test_mode=true;game.save.state.settings.skip_boss=true;game.start_run();game.set_process(false)
	game.combat.enemies.clear();game.combat.drones.clear();game.combat.bullets.clear();game.combat.effects.clear()
	game.performance_overlay.visible=false
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var rows:Array=[]
	for body_count in [9,24,60]:
		while game.player.parts.size()-1<body_count:game.player.append_segment(game.db.named("Core_Gun_Gatling").id)
		game.camera=game.player.head-Vector2(310,0);game.zoom=.65 if body_count==60 else 1.0
		for enabled in [false,true,true,false]:
			configure(enabled);var samples:Array=[];var calls:Array=[];var wall:Array=[];var driver:Array=[]
			for frame in 100:
				var began=Time.get_ticks_usec()
				game.test_time=float(frame)/60;game.queue_redraw();await process_frame;await RenderingServer.frame_post_draw
				if frame>=20:
					samples.append(game.submission_us);calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME));wall.append(Time.get_ticks_usec()-began)
					driver.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())*1000)
			var row={"parts":body_count+1,"batched":enabled,"cpu":summary(samples),"whole_frame":summary(wall),"engine_render_cpu":summary(driver),"draws_min":calls.min(),"draws_max":calls.max()}
			rows.append(row);print("DC3_SUBMISSION=",JSON.stringify(row))
	var report={"passed":true,"rows":rows,"scope":"Native renderer, moving organ animation clocks and identical frozen simulation. Times cover main _draw submission only; not gameplay FPS. Cases serialized ABBA."}
	FileAccess.open("res://artifacts/dc3-submission-cpu.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free();await process_frame;quit()
