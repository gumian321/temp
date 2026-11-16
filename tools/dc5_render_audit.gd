extends "res://tools/render_batch_audit.gd"
const Art=preload("res://scripts/combat_art.gd")
func execute():
	get_tree().paused=true;game.performance_overlay.set_process(false)
	var rows=[];var original_zoom=game.zoom
	var state=[game.run.elapsed,game.combat.rng.state,game.player.parts.duplicate(true)]
	for zoom in [1.0,.65,1.75]:
		game.zoom=zoom;game.cave_terrain.sync()
		Art.use_ordered_runs=false;game.passive_fx.living.use_combined=false;game.attack_shader_layer.use_shared_sprite_material=false;game.queue_redraw()
		var baseline=await sample("original")
		var before=game.get_viewport().get_texture().get_image()
		Art.use_ordered_runs=true;game.passive_fx.living.use_combined=true;game.attack_shader_layer.use_shared_sprite_material=true;game.queue_redraw()
		var candidate=await sample("ordered")
		var after=game.get_viewport().get_texture().get_image();var pixels=image_delta(before,after)
		rows.append({"zoom":zoom,"baseline":baseline,"candidate":candidate,"pixels":pixels});print("DC5_PIXELS=",JSON.stringify(rows[-1]))
		if zoom==1.0 or pixels.maximum_channel_error>3:
			before.save_png(folder.path_join("dc5-before-%s.png"%zoom));after.save_png(folder.path_join("dc5-after-%s.png"%zoom))
	var unchanged=state==[game.run.elapsed,game.combat.rng.state,game.player.parts]
	var passed=unchanged and rows.all(func(row):return row.pixels.maximum_channel_error<=3 and row.candidate.draw_calls_mean<row.baseline.draw_calls_mean)
	var result={"passed":passed,"rows":rows,"state_unchanged":unchanged,"scope":"Native same-state renderer comparison; original generated textures and exact indexed triangles, adjacent texture runs only, original painter boundaries. Not gameplay FPS."}
	FileAccess.open(folder.path_join("dc5-pixels.json"),FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	FileAccess.open(folder.path_join("replay-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"frame":{},"counts":{"actors":game.combat.enemies.size(),"parts":game.player.parts.size()}}))
	game.cursor_system.shutdown();game.audio_system.shutdown();get_tree().quit(0 if passed else 1)
