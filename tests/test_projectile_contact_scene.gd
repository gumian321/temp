extends "res://tests/test_centipede_scene.gd"
## Disclosed fixture: actual projectiles striking a stationary, high-health insect.
const OUT="res://artifacts/contact-feedback-20261030/"
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(2);return
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	root.content_scale_size=Vector2i.ZERO;root.size=Vector2i(1440,900)
	set_meta("performance_fixture",true)
	game=load("res://main.tscn").instantiate();root.add_child(game)
	for i in 4:await process_frame
	game.set_process(false);game.test_mode=true;game.save.fresh();game.start_run();game.set_process(false)
	game.performance_overlay.visible=false;game.tutorials.reset_run();game.tutorials.visible=false
	game.player.terrain=null;game.combat.terrain=null
	game.player.parts[0].stun=1000
	game.camera=game.player.head+Vector2(90,0);game.zoom=1.5
	var caption=game.label_at("",Vector2(420,150),26)
	game.label_at("演示：真实子弹命中静止高耐久目标",Vector2(420,194),18)
	var index=0;var events:Array=[]
	for spec in [["drone","Drones_Core_Attack","猎蜂弹 · 破壳与汁液飞散"],["gatling","Core_Gun_Gatling","蜂尾针 · 液滴与短促闪点"],["tesla","Core_Gun_Tesla","雷须 · 电火花与小扩散环"]]:
		game.combat.enemies.clear();game.combat.bullets.clear();game.combat.effects.clear();game.combat.drones.clear();game.combat.death_splatters.clear()
		var target=game.combat.spawn(game.db.pool["250"],game.player.head+Vector2(180,0))
		target.hp=10000;target.max_hp=10000;target.guns=[];target.stun=1000;target.warp=0;target.mission_controlled=true
		caption.text=spec[2]
		var hit_frame=-1;var captured=false
		for frame in 72:
			if frame in [6,42]:
				var core:Dictionary=game.db.named(spec[1])
				if spec[0]=="drone":core={"coreProjectile":core.droneProjectile}
				game.combat.fire(core,game.player.head+Vector2(45,0),Vector2.RIGHT,true)
			game.combat.step(1.0/60,game.player.head+Vector2(500,0),false,false)
			game.test_time+=1.0/60;game.insect_layer.sync(game,1.0/60)
			if hit_frame<0 and target.hp<10000:hit_frame=frame
			game.queue_redraw();await process_frame
			await RenderingServer.frame_post_draw
			if frame%2==0:
				var image=root.get_texture().get_image().get_region(Rect2i(380,130,720,480))
				image.save_png(OUT+"frames/frame-%04d.png"%index);index+=1
			if hit_frame>=0 and frame==hit_frame+5:
				var image=root.get_texture().get_image();image.save_png(OUT+spec[0]+"-impact.png");captured=true
		check(hit_frame>=0 and captured,"Actual projectile collision and visible burst captured: "+spec[0])
		events.append({"family":spec[0],"first_hit_frame":hit_frame,"target_health":target.hp})
	game.cursor_system.shutdown();game.audio_system.shutdown();game.particle_effects.clear();game.queue_free()
	for i in 4:await process_frame
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"events":events,"frames":index,"fps":30,"fixture":"Actual gun fire and production scene. Stationary high-health target, no terrain collision, isolated fresh save. Not a performance benchmark."}
	FileAccess.open(OUT+"scene.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report));quit(0 if report.passed else 1)
