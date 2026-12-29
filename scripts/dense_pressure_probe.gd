extends "res://scripts/windows_review_probe.gd"
## Fixed-tick native pressure fixture with CPU attribution. Same production AI,
## hit detection, projectiles, artwork and effects as the normal game.
class ProfileFX extends "res://scripts/weapon_fx.gd":
	var costs:Dictionary={}
	func measure(key:String,began:int):costs[key]=int(costs.get(key,0))+Time.get_ticks_usec()-began
	func paint_projectile(canvas,shot:Dictionary,time:float,zoom:float):
		var began=Time.get_ticks_usec();super.paint_projectile(canvas,shot,time,zoom);measure("projectiles",began)
	func paint_effect(canvas,effect:Dictionary,zoom:float):
		var began=Time.get_ticks_usec();super.paint_effect(canvas,effect,zoom);measure("effect/"+str(effect.kind),began)
class ProfileGame extends "res://scripts/main.gd":
	var draw_us=0
	func _draw():
		var began=Time.get_ticks_usec();super._draw();draw_us=Time.get_ticks_usec()-began
class ThreadProbe extends RefCounted:
	var mutex=Mutex.new()
	var thread_id=0
	func capture():
		mutex.lock();thread_id=OS.get_thread_caller_id();mutex.unlock()
	func read()->int:
		mutex.lock();var result=thread_id;mutex.unlock();return result
const DT=1.0/60
var rows:Array=[]
var selected_native_lanes=OS.get_environment("RBPEW_PRESSURE_NATIVE_LANES").split(",",false)
func native_math_lane(enabled:bool):
	if not selected_native_lanes.is_empty():
		for lane in selected_native_lanes:
			match lane:
				"soft_step":preload("res://scripts/soft_insect.gd").use_native_full_step=enabled
				"trail_path":preload("res://scripts/projectile_trails.gd").use_native_path=enabled
				"strokes":preload("res://scripts/combat_art.gd").use_native_strokes=enabled
				"indices":preload("res://scripts/ordered_texture_run.gd").use_native_indices=enabled
				"attachments":
					for rig in game.insect_layer.rigs.values():rig.use_native_attachments=enabled
				"projection":game.attack_shader_layer.use_flight_projection_cache=enabled
				"hostile_cues":preload("res://scripts/insect_projectiles.gd").use_hostile_draw_cues=enabled
		return
	game.combat.use_native_target_rank=enabled
	preload("res://scripts/projectile_trails.gd").use_native_mesh=enabled
	preload("res://scripts/soft_insect.gd").use_native_lattice=enabled
	preload("res://scripts/soft_insect.gd").use_native_surface=enabled
	preload("res://scripts/insect_anatomy.gd").use_border_cache=enabled
	game.attack_shader_layer.flight_batch.use_native_payload=enabled
	game.attack_shader_layer.sprite_stream.use_native_payload=enabled
	for rig in game.insect_layer.rigs.values():rig.use_native_body_pose=enabled
func create_fx(profile:bool):return ProfileFX.new() if profile else load("res://scripts/weapon_fx.gd").new()
func setup_detail():pass
func begin_detail():pass
func collect_detail()->Dictionary:return {}
func setup_upgrade_fixture():
	game.combat.terrain.enabled=false
	game.combat.drones.clear();game.performance_overlay.visible=false
	game.player.parts[0].cooldown=10000.0
	for name in ["Core_Gun_Gatling","Core_Gun_Tesla","Core_Gun_Cannon","Core_Gun_Gatling","Core_Gun_Tesla","Core_Gun_Cannon","Core_Gun_Shotgun","Core_Gun_Rocket","Core_Gun_Flame Thrower","Core_Gun_Sniper","Core_Gun_Flak","expanded_boneblade_core"]:
		var core=game.db.asset(name) if name.begins_with("expanded_") else game.db.named(name)
		game.player.append_segment(core.id);game.player.parts[-1].fusion_level=4
	game.player.refresh_upgrades();game.player.refresh_positions()
	for part in game.player.parts:part.hp=10000000.0;part.max_hp=10000000.0;part.angle=0
	for i in 80:
		var enemy=game.combat.spawn(game.db.pool["255" if i%5==0 else "250"],Vector2.from_angle(float(i)*2.399963)*(250+(i%7)*45))
		enemy.hp=10000000.0;enemy.max_hp=enemy.hp;enemy.mission_controlled=true;enemy.stun=10000.0;enemy.guns=[]
	game.combat.refresh_spatial();game.test_time=0
func stats(values:Array)->Dictionary:
	values.sort();var sum=0.0
	for value in values:sum+=value
	return {"within_60fps_percent":float(values.filter(func(v):return v<=1000.0/60).size())*100.0/values.size(),"mean":sum/values.size(),"median":values[values.size()/2],"p95":values[int(values.size()*.95)],"p99":values[mini(values.size()-1,int(values.size()*.99))],"max":values[-1]}
func execute():
	if DisplayServer.get_name()=="headless":push_error("Dense pressure fixture requires --render --native-pacing");quit(1);return
	tree.set_meta("performance_fixture",true);root.size=Vector2i(1440,900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0;seed(20261014)
	if OS.get_environment("RBPEW_PRESSURE_FOREGROUND")=="1":DisplayServer.window_move_to_foreground()
	var tag=OS.get_environment("RBPEW_PRESSURE_TAG").validate_filename()
	if tag.is_empty():tag="latest"
	var count=int(OS.get_environment("RBPEW_PRESSURE_ENEMIES")) if not OS.get_environment("RBPEW_PRESSURE_ENEMIES").is_empty() else 64
	var floor_count=int(OS.get_environment("RBPEW_PRESSURE_BULLETS")) if not OS.get_environment("RBPEW_PRESSURE_BULLETS").is_empty() else 256
	var parts=int(OS.get_environment("RBPEW_PRESSURE_PARTS")) if not OS.get_environment("RBPEW_PRESSURE_PARTS").is_empty() else 31
	var upgraded=OS.get_environment("RBPEW_PRESSURE_UPGRADE_SHAPES")=="1"
	var open_field=OS.get_environment("RBPEW_PRESSURE_OPEN_FIELD")=="1"
	var profile=OS.get_environment("RBPEW_PRESSURE_ATTRIBUTION")!="0"
	game.set_process(false);game.weapon_fx=create_fx(profile)
	game.test_mode=true;game.save.fresh();game.save.state.settings.skip_boss=true
	game.selected_mission=game.db.named("Endless Mission");game.start_run();game.set_process(false)
	setup_detail()
	if open_field:game.combat.terrain.enabled=false
	game.performance_profile_enabled=profile;game.combat.profile_enabled=profile
	game.combat.enemies.clear();game.combat.bullets.clear();game.combat.patrols.clear();game.combat.effects.clear()
	var gun=game.db.named("Core_Gun_Gatling")
	if upgraded:
		setup_upgrade_fixture();count=80;parts=13;floor_count=0
	else:
		for i in parts-1:game.player.append_segment(gun.id)
		for part in game.player.parts:part.hp=10000000.0;part.max_hp=10000000.0
		for i in count:
			var e=game.combat.spawn(game.db.pool["256" if i%4==0 else "255"],Vector2.from_angle(TAU*i/count)*(220+float(i%7)*60))
			e.hp=10000000.0;e.max_hp=10000000.0
	game.camera=game.player.head;game.center=Vector2(720,450);game.tutorials.visible=false;game.audio_system.shutdown()
	var warmup=60 if OS.get_environment("RBPEW_PRESSURE_WARMUP").is_empty() else clampi(int(OS.get_environment("RBPEW_PRESSURE_WARMUP")),1,600)
	var samples=180 if OS.get_environment("RBPEW_PRESSURE_SAMPLES").is_empty() else clampi(int(OS.get_environment("RBPEW_PRESSURE_SAMPLES")),60,1800)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var thread_probe=ThreadProbe.new();RenderingServer.call_on_render_thread(thread_probe.capture)
	var alternate=OS.get_environment("RBPEW_PRESSURE_ALTERNATE")=="1"
	var lane_rng=RandomNumberGenerator.new();lane_rng.seed=202611072
	var native_lane=true
	for frame in warmup+samples:
		if alternate:
			native_lane=lane_rng.randi()%2==1 if frame%2==0 else not native_lane
			native_math_lane(native_lane)
		begin_detail()
		game.performance_samples.clear();game.combat.phase_times.clear()
		if profile:game.weapon_fx.costs.clear()
		var began=Time.get_ticks_usec()
		for i in maxi(0,floor_count-game.combat.bullets.size()):
			var angle=float(frame*17+i)*2.39996323;var friendly=i%2==0
			game.combat.fire(gun,game.player.head+Vector2.from_angle(angle)*(60 if friendly else 600),Vector2.from_angle(angle)*(1 if friendly else -1),friendly,{},0,true)
		var injected=Time.get_ticks_usec()
		if not upgraded:
			game.player.step(DT,Vector2.from_angle(frame*.011),false)
			game.leg_phase+=game.player.velocity.length()*DT*.075;game.player_legs.step(game.player,DT)
		game.combat.step(DT,Vector2(600,0) if upgraded else game.player.head+Vector2.RIGHT*600,not upgraded)
		var simulated=Time.get_ticks_usec()
		game.combat.audio_events.clear();game.player.feedback_events.clear()
		game.test_time+=DT;game.camera=game.player.head+Vector2(140,0) if upgraded else game.player.head
		if upgraded:game.zoom=.85
		else:game.update_source_hud()
		game.sync_camera_layers();game.insect_layer.sync(game,DT);game.queue_redraw()
		var prepared=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		if frame<warmup:continue
		var draw_cost=0.0
		if "draw_us" in game:draw_cost=float(game.draw_us)
		else:
			for phase in game.performance_samples.values():draw_cost+=float(phase.microseconds)
		var row={"frame_ms":(Time.get_ticks_usec()-began)/1000.0,"simulation_ms":(simulated-injected)/1000.0,"inject_ms":(injected-began)/1000.0,"visual_sync_ms":(prepared-simulated)/1000.0,"main_draw_ms":draw_cost/1000.0,"render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),"render_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"bullets":game.combat.bullets.size(),"effects":game.combat.effects.size(),"actors":game.combat.enemies.size(),"main_phases":game.performance_samples.duplicate(true),"combat_phases":game.combat.phase_times.duplicate(),"fx_phases":game.weapon_fx.costs.duplicate() if profile else {}}
		rows.append(row)
		if alternate:row.native_math=native_lane
		row.detail=collect_detail()
	var summary:Dictionary={}
	for key in ["frame_ms","simulation_ms","inject_ms","visual_sync_ms","main_draw_ms","render_cpu_ms","render_gpu_ms","draw_calls","bullets","effects","actors"]:summary[key]=stats(rows.map(func(row):return row[key]))
	var phases:Dictionary={}
	for row in rows:
		for group in ["main_phases","combat_phases","fx_phases","detail"]:
			for key in row[group]:
				var value=float(row[group][key].microseconds) if group=="main_phases" else float(row[group][key])
				var path=group+"/"+key;phases[path]=float(phases.get(path,0))+value/rows.size()/1000.0
	var hp=0.0
	for e in game.combat.enemies:hp+=e.hp
	var report={"fixture_version":2,"debug_build":OS.is_debug_build(),"exported":not OS.has_feature("editor"),"tag":tag,"renderer":RenderingServer.get_video_adapter_name(),"scope":"Fixed 1/60 simulation with native rendering; source projectile floor replenishment is separately timed. Not real-time dynamic-delta FPS. No editor debugger, isolated save.","config":{"actors":count,"parts":parts,"projectile_floor":floor_count,"warmup":warmup,"samples":samples},"summary":summary,"phases_mean_ms":phases,"flight_instances":game.attack_shader_layer.flight_batch.submitted,"flight_groups":game.attack_shader_layer.flight_batch.groups.size(),"signature":{"actors":game.combat.enemies.size(),"parts":game.player.parts.size(),"bullets":game.combat.bullets.size(),"hp_sum":hp,"rng":str(game.combat.rng.state),"head":[game.player.head.x,game.player.head.y]},"rows":rows}
	report.config.upgraded=upgraded;report.config.attribution=profile
	if alternate:
		report.alternating_math={"scope":"Within-process adjacent-pair randomized A/B. Same battle, full-rate simulation and pixels; both math paths are covered by exact equivalence tests. Adjacent frames have different combat work; use alongside frozen-export comparisons, not alone as a stable-FPS claim.","lanes":{}}
		report.alternating_math.selected=selected_native_lanes
		for enabled in [false,true]:
			var lane_rows=rows.filter(func(row):return row.native_math==enabled)
			var lane:Dictionary={"frames":lane_rows.size()}
			for metric in ["frame_ms","simulation_ms","main_draw_ms","visual_sync_ms","render_cpu_ms","render_gpu_ms","draw_calls","bullets","effects","actors"]:lane[metric]=stats(lane_rows.map(func(row):return row[metric]))
			report.alternating_math.lanes["native" if enabled else "original"]=lane
	report.config.open_field=open_field;report.config.cave_navigation=game.combat.cave_enabled()
	report.scope+=" Cave navigation uses production wall-clock work budgets and can diverge between executions; reject unequal signatures. Open-field mode disables cave collision/navigation for deterministic moving-AI comparison."
	report.config.render_thread_setting=ProjectSettings.get_setting("rendering/driver/threads/thread_model",1)
	report.config.render_thread_id=thread_probe.read();report.config.main_thread_id=OS.get_main_thread_id()
	report.config.command_line=OS.get_cmdline_args()
	report.config.optimizations={"contact_index":game.combat.use_contact_feedback_index,"sprite_stream":game.attack_shader_layer.use_sprite_stream,"contact_stream":game.attack_shader_layer.use_contact_stream,"blast_stream":game.attack_shader_layer.use_blast_stream,"unique_nearest":game.combat.evolution.use_unique_nearest}
	var palettes={"prepared":0,"native_uploads":0,"syncs":0,"main_thread":true}
	for rig in game.insect_layer.rigs.values():
		if rig.direct_palette==null or not rig.direct_palette.prepared:continue
		palettes.prepared+=1;palettes.native_uploads+=rig.direct_palette.native_uploads;palettes.syncs+=rig.direct_palette.synced
		if rig.direct_palette.caller_thread!=0 and rig.direct_palette.caller_thread!=OS.get_main_thread_id():palettes.main_thread=false
	report.config.direct_rig_palette=palettes
	report.signature.hp=game.combat.enemies.map(func(e):return e.hp);report.signature.effects=game.combat.effects.size();report.signature.shots=game.combat.statistics.get("stat_BulletsFired",0)
	report.signature.positions=game.combat.enemies.map(func(e):return [e.position.x,e.position.y])
	report.signature.player_hp=game.player.parts.map(func(part):return part.hp)
	var path=OS.get_environment("RBPEW_PRESSURE_OUTPUT")
	if path.is_empty():path=("res://artifacts/" if OS.has_feature("editor") else "user://")+"dense-pressure-"+tag+".json"
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	root.get_texture().get_image().save_png(path.get_basename()+".png")
	print("DENSE_PRESSURE ",JSON.stringify(summary));print("PHASES ",JSON.stringify(phases))
	game.cursor_system.shutdown();game.particle_effects.clear();game.queue_free();await process_frame;await process_frame;quit(0)
