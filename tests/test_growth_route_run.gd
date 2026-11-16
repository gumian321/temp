extends SceneTree
## Production gameplay at fixed 1/60 ticks. No injected gear, HP, income or kills.
const Pilot=preload("res://scripts/conservative_pilot.gd")
const DT=1.0/60
var game
func requested_route()->String:return OS.get_environment("RBPEW_GROWTH_ROUTE")
func output_directory()->String:
	var configured=OS.get_environment("RBPEW_GROWTH_OUTPUT")
	return configured if not configured.is_empty() else "res://artifacts/growth-20261106"
func fingerprint_paths()->Array:return ["reward_pacing.gd","run_state.gd","reward_choice.gd","reward_growth_feedback.gd","conservative_pilot.gd","flight_batch.gd"]
func after_step(_frame:int):pass
func extra_report()->Dictionary:return {}
func additional_success()->bool:return true
func stop_early()->bool:return false
func source_path(path:String)->String:return "res://"+path if "/" in path or path in ["project.godot","main.tscn","export_presets.cfg"] else "res://scripts/"+path
func loadout()->Array:
	return game.player.parts.slice(1).map(func(part):return {"uid":int(part.feedback_uid),"core":str(part.id),"variant":game.run.rewards.pacing.variant(game.db.asset(part.id)),"tier":int(part.get("fusion_level",1)),"hp":float(part.hp),"max_hp":float(part.max_hp)})
func _initialize():call_deferred("execute")
func execute():
	var route=requested_route()
	if route.is_empty():route="tesla"
	var output_root=output_directory()
	var output=output_root+"/"+route+"-run.json"
	var sources_at_start:Dictionary={}
	for path in fingerprint_paths():sources_at_start[path]=FileAccess.get_sha256(source_path(path))
	DirAccess.make_dir_recursive_absolute(output_root)
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate();root.add_child(game);await process_frame
	game.set_process(false);game.save.fresh();game.test_mode=false
	var profile_path=OS.get_environment("RBPEW_GROWTH_PROFILE")
	if not profile_path.is_empty():
		var profile=JSON.parse_string(FileAccess.get_file_as_string(profile_path))
		if not profile is Dictionary:printerr("ERROR: Invalid copied progression profile");quit(2);return
		game.save.state=profile.duplicate(true)
	game.runtime_log.enabled=false
	game.selected_mission=game.db.named("Endless Mission" if not profile_path.is_empty() else "Survival Mission")
	if not game.save.mission_unlocked(game.selected_mission):printerr("ERROR: Functional route requires a normally unlocked mission");quit(2);return
	var mission_name=str(game.selected_mission.name)
	game.difficulty=0;game.start_run();game.set_process(false);game.show_game()
	var requested_seed=OS.get_environment("RBPEW_GROWTH_GAME_SEED")
	if not requested_seed.is_empty():
		game.run.rng.seed=int(requested_seed);game.combat.rng.seed=int(requested_seed)+101;game.run.encounters.rng.seed=int(requested_seed)+211
	game.audio_system.shutdown()
	var pilot=Pilot.new();root.add_child(pilot);pilot.game=game;pilot.route_variant=route;pilot.fixed_clock_usec=0
	pilot.began=Time.get_ticks_usec();pilot.policy_rng.seed=20261106
	pilot.folder=OS.get_user_data_dir().path_join("growth-"+route);DirAccess.make_dir_recursive_absolute(pilot.folder)
	pilot.park_pointer()
	var initial_rng={"run_seed":str(game.run.rng.seed),"run_state":str(game.run.rng.state),"combat_seed":str(game.combat.rng.seed),"combat_state":str(game.combat.rng.state),"encounter_seed":str(game.run.encounters.rng.seed),"encounter_state":str(game.run.encounters.rng.state)}
	var milestones:Dictionary={};var samples:Array=[];var previous_opened=-1;var maximum_tier=0;var maximum_mobiles=0;var frames=0
	var last_parts:Dictionary={};var losses:Array=[]
	var deadline=Time.get_ticks_msec()+1200000
	while game.run.elapsed<600 and not game.run.finished and Time.get_ticks_msec()<deadline and not stop_early():
		pilot.fixed_clock_usec+=16667
		var next_choice:Dictionary={};var choice_score=-INF;var offered:Array=[]
		var deciding=game.screen=="rewards" and pilot.fixed_clock_usec>=pilot.next_ui
		if deciding:
			for reward in game.run.offers:
				offered.append({"id":reward.id,"class":reward.get("class"),"variant":game.run.rewards.pacing.variant(reward)})
			next_choice=pilot.preferred_reward(game.run.offers)
		pilot.tick()
		game._process(DT);frames+=1
		after_step(frames)
		var tier=0
		for part in game.player.parts.slice(1):
			if game.run.rewards.pacing.variant(game.db.asset(part.id))==route and part.hp>0:tier=maxi(tier,int(part.get("fusion_level",1)))
		maximum_tier=maxi(maximum_tier,tier)
		if tier>0 and not milestones.has(str(tier)):milestones[str(tier)]=game.run.elapsed
		if game.run.opened!=previous_opened:
			previous_opened=game.run.opened
			samples.append({"elapsed":game.run.elapsed,"opened":previous_opened,"tier":tier,"parts":game.player.parts.size()-1,"hp":game.player.parts[0].hp,"focus":game.run.rewards.pacing.focus_variant,"choice":next_choice.get("id","<recycle>" if deciding else ""),"choice_class":next_choice.get("class","Recycle" if deciding else ""),"offered":offered,"loadout":loadout()})
		var current_parts:Dictionary={}
		for part in game.player.parts.slice(1):current_parts[int(part.feedback_uid)]={"variant":game.run.rewards.pacing.variant(game.db.asset(part.id)),"tier":int(part.get("fusion_level",1)),"hp":float(part.hp)}
		for uid in last_parts:
			if last_parts[uid].hp>0 and (not current_parts.has(uid) or current_parts[uid].hp<=0):
				losses.append({"elapsed":game.run.elapsed,"opened":game.run.opened,"part":last_parts[uid],"during_reward":not next_choice.is_empty(),"head_hp":game.player.parts[0].hp})
		last_parts=current_parts
		if frames%600==0:
			var mobiles=game.combat.enemies.filter(func(e):return e.hp>0 and e.get("role","")!="friendly" and e.kind in ["AISwarmingUnit","AIFollowingUnit","AIPatrolUnit"]).size()
			maximum_mobiles=maxi(maximum_mobiles,mobiles)
			FileAccess.open(output_root+"/"+route+"-status.json",FileAccess.WRITE).store_string(JSON.stringify({"elapsed":game.run.elapsed,"screen":game.screen,"tier":tier,"hp":game.player.parts[0].hp,"parts":game.player.parts.size()-1,"opened":game.run.opened,"mobiles":mobiles}))
		if frames%120==0:await process_frame
	var stop_reason="functional_duration" if game.run.elapsed>=600 else ("normal_run_ended" if game.run.finished else ("scenario_sampling_late_discovery" if stop_early() else "wall_budget"))
	if not pilot.done:pilot.stop(stop_reason)
	var report={"route":route,"scope":"Normal fresh-profile cave gameplay, fixed 1/60 production ticks with external movement/reward policy; headless rendering and compressed wall time. No injected equipment, HP, currency, income, kills, timers, skipped enemies or forced victory. Not a native real-time visual/performance claim.","elapsed":game.run.elapsed,"alive":game.player.parts[0].hp>0,"finished":game.run.finished,"hp":game.player.parts[0].hp,"max_hp":game.player.parts[0].max_hp,"parts":game.player.parts.size()-1,"opened":game.run.opened,"kills":game.combat.kills,"max_tier":maximum_tier,"milestones_seconds":milestones,"maximum_mobile_enemies_sampled":maximum_mobiles,"test_mode":game.test_mode,"pressure_fixture":has_meta("performance_fixture"),"frames":frames,"samples":samples}
	report.mission=mission_name;report.mission_unlocked=true;report.profile="copied existing progression" if not profile_path.is_empty() else "fresh progression"
	report.stop_reason=stop_reason
	report.scope="Normal unlocked cave mission with a default starter body; "+report.scope.trim_prefix("Normal fresh-profile cave gameplay, ")
	report.ending_tier=0
	for part in game.player.parts.slice(1):
		if game.run.rewards.pacing.variant(game.db.asset(part.id))==route and part.hp>0:report.ending_tier=maxi(int(report.ending_tier),int(part.get("fusion_level",1)))
	report.source_sha256=sources_at_start;report.sources_changed=false
	report.source_fingerprint_count=sources_at_start.size()
	report.initial_rng=initial_rng;report.losses=losses
	report.recycled_choices=samples.filter(func(s):return s.choice_class=="Recycle").size()
	report.seeded_normal_rules=not requested_seed.is_empty()
	report.merge(extra_report())
	for path in sources_at_start:
		if FileAccess.get_sha256(source_path(path))!=sources_at_start[path]:report.sources_changed=true
	report.passed=report.alive and (report.elapsed>=600 or game.run.won) and maximum_tier>=4
	report.passed=report.passed and additional_success()
	if report.sources_changed:report.passed=false
	if not report.passed:
		var state_path=pilot.folder.path_join("gameplay-state.json")
		if FileAccess.file_exists(state_path):DirAccess.copy_absolute(state_path,output_root+"/"+route+"-failed-state.json")
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report))
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.process_mode=Node.PROCESS_MODE_DISABLED
	pilot.held(Vector2.ZERO);pilot.queue_free();game.queue_free();await process_frame;await process_frame
	quit(0 if report.passed else 1)
