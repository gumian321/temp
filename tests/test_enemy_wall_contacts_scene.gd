extends "res://tests/test_centipede_scene.gd"

func shot(tag: String):
	game.sync_camera_layers(); game.queue_redraw()
	await process_frame; await process_frame
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path = "res://artifacts/enemy-wall-" + tag + ".png"
	check(root.get_texture().get_image().save_png(path) == OK,"Native wall-contact capture: " + tag)
	captures.append(path)

func execute():
	root.size = Vector2i(1440,900)
	game = load("res://main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_process(false); game.test_mode = true; game.save.fresh(); game.start_run(); game.set_process(false)
	game.combat.enemies.clear(); game.combat.bullets.clear(); game.combat.effects.clear(); game.combat.drones.clear(); game.combat.enemy_drones.clear()
	game.run.map_director.nodes.clear(); game.run.map_director.actor_jobs.clear(); game.run.map_director.pending_nodes.clear()
	game.tutorials.visible = false
	var start = Vector2(-359.2899,188.9824); var outward = Vector2(.658979,-.752162).normalized()
	game.player.head = game.player.terrain.safe_position(start+Vector2(500,-400),30); game.player.motion.reset(); game.player.refresh_positions()
	game.camera = start; game.center = Vector2(720,450); game.zoom = 2.0
	var e = game.combat.spawn(game.db.pool["250"],start)
	e.position = start; e.ground_previous = start; e.radius = 28.0; e.ground_radius = 28.0; e.angle = (-outward).angle()
	e.warp = 0; e.guns = []; e.components = []; e.mission_controlled = true
	game.insect_layer.sync(game,1.0/60)
	await shot("contact-start")
	var tail_world: Array[Vector2] = []; var tail_pixels: Array[Vector2] = []
	var clear = true
	for frame in 240:
		game.combat.move_actor(e,Vector2(e.position)-outward*2.4)
		game.combat.step(1.0/60,game.player.head,false,false)
		game.test_time += 1.0/60; game.insect_layer.sync(game,1.0/60); game.queue_redraw()
		clear = clear and not game.player.terrain.blocked(e.position,e.radius)
		if frame >= 180:
			tail_world.append(e.position); tail_pixels.append(game.insect_layer.rigs[e.uid].position)
		if frame == 90: await shot("contact-settled")
		await process_frame
	var world_spread = 0.0; var pixel_spread = 0.0
	for at in tail_world: world_spread = maxf(world_spread,at.distance_to(tail_world[0]))
	for at in tail_pixels: pixel_spread = maxf(pixel_spread,at.distance_to(tail_pixels[0]))
	check(clear and world_spread < .002 and pixel_spread < .004,"Whole enemy and rendered rig remain stationary during sustained pressure at a real chipped wall")
	await shot("contact-held")
	var before: Vector2 = e.position
	game.combat.move_actor(e,before+outward*30)
	check(Vector2(e.position).distance_to(before+outward*30) < .002,"Native replay can leave the wall immediately")
	game.insect_layer.sync(game,1.0/60); await shot("contact-released")
	game.cursor_system.shutdown(); game.audio_system.shutdown(); game.particle_effects.clear(); game.queue_free(); await process_frame; await process_frame
	var report = {"passed":checks.all(func(c):return c.passed),"checks":checks,"captures":captures,"frames":240,"world_spread_px":world_spread,"rendered_center_spread_px":pixel_spread,"scope":"Staged constant movement through real combat, collision, rig and native rendering; not an unattended player run."}
	FileAccess.open("res://artifacts/enemy-wall-contacts-scene-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report)); quit(0 if report.passed else 1)
