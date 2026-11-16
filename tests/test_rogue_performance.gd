extends SceneTree
const Game=preload("res://scripts/rogue/rogue_game.gd")
const Boss=preload("res://scripts/rogue/rogue_boss.gd")
func _initialize():call_deferred("benchmark")
func stats(values:Array)->Dictionary:
	var sorted=values.duplicate();sorted.sort();var total=0.0
	for value in values:total+=value
	return {"mean":total/maxi(1,values.size()),"p50":sorted[int(sorted.size()*.5)],"p95":sorted[mini(sorted.size()-1,int(sorted.size()*.95))],"max":sorted[-1],"min":sorted[0]}
func benchmark():
	Engine.max_fps=0
	if DisplayServer.get_name()!="headless":DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size=Vector2i(1440,900)
	var game=Game.new();root.add_child(game);await process_frame
	game.start_run("centipede",113710);game.set_process(false)
	game.save.state.settings.volume=0.0;game.audio_system.refresh()
	var run=game.run
	for id in ["chain","lance","spore","hunter","conductor","critical","infection","swarm","haste","stride"]:run.equip_card(id,4)
	run.elapsed=600;run.boss_index=4;run.next_elite=100000;run.invulnerable=100000
	for i in 600:
		run.spawn_enemy();var enemy=run.enemies[-1]
		enemy.pos=run.clip_to_cave(Vector2.ZERO,Vector2.from_angle(i*2.39996323)*(120+float(i%37)*14),run.enemy_footprint(enemy))
		enemy.hp=10000000;enemy.max_hp=enemy.hp;enemy.speed=12
	var king=Boss.create(2,run.entrance(26.0,true),600,90001);king.hp=100000000;king.max_hp=king.hp
	run.boss=king;run.enemies.append(king);run.arena_center=Vector2.ZERO
	var frames=[];var simulation=[];var counts=[];var bullets=[];var fx=[];var draws=[]
	for frame in 420:
		var start=Time.get_ticks_usec()
		run.tick(1.0/60,Vector2.from_angle(frame*.05),frame%140==0)
		while run.shots.size()<256:
			var angle=(frame+run.shots.size())*2.39996323
			run.projectile(run.clip_to_cave(run.pos,run.pos+Vector2.from_angle(angle)*25),Vector2.from_angle(angle)*450,20,"blade",4,3,false,"lance")
		while run.enemy_shots.size()<128:
			var angle=(frame+run.enemy_shots.size())*2.39996323
			run.hostile_shot(run.clip_to_cave(run.pos,run.pos+Vector2.from_angle(angle)*500),-Vector2.from_angle(angle)*160,12)
		game.world_layer.sync(1.0/60)
		if frame%6==0:game.update_source_hud()
		var prepared=Time.get_ticks_usec()
		await process_frame
		if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
		if frame>=120:
			frames.append((Time.get_ticks_usec()-start)/1000.0);simulation.append((prepared-start)/1000.0)
			counts.append(run.enemies.size());bullets.append(run.shots.size()+run.enemy_shots.size());fx.append(run.effects.size());draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var report={"scope":"Cave swarm, 1440x900 renderer, 600 ordinary enemies plus one boss, four max-rank active organs and six passives; colliding projectile floor 384. Hidden window, short synthetic fixture.","renderer":RenderingServer.get_video_adapter_name(),"frames":frames.size(),"frame_ms":stats(frames),"simulation_prepare_ms":stats(simulation),"enemy_count":stats(counts),"projectile_count":stats(bullets),"effects":stats(fx),"draw_calls":stats(draws),"actual_damage":run.damage_done}
	print("ROGUE_PERFORMANCE=",JSON.stringify(report))
	var passed=counts.min()>=600 and bullets.min()>=384 and run.damage_done>0 and fx.max()>20
	game.queue_free();await process_frame;await process_frame
	quit(0 if passed else 1)
