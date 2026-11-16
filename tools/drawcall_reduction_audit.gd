extends "res://tools/render_batch_audit.gd"
## Frozen, same-scene submission experiments. No gameplay or asset changes.
var hud_items:Array=[]

func collect_hud(node:Node):
	if node is Label or (node is TextureRect and node.material==game.UI.icon_material()):
		hud_items.append([node,0])
	for child in node.get_children():collect_hud(child)

func hud_order(enabled:bool):
	for entry in hud_items:entry[0].z_index=(1 if entry[0] is Label else 2) if enabled else int(entry[1])

func execute():
	get_tree().paused=true;game.performance_overlay.visible=false
	RenderingServer.viewport_set_measure_render_time(game.get_viewport().get_viewport_rid(),true)
	var initial=[game.run.elapsed,game.combat.rng.state,game.player.parts.size(),game.combat.enemies.size()]
	collect_hud(game.battle_hud)
	var inventory:Array=[]
	for key in game.soft_organs.gpu.items:
		var item=game.soft_organs.gpu.items[key]
		inventory.append({"key":key,"source":item.source.resource_path,"region":str(item.region),"parameters":str(item.parameters)})
	var rows:Array=[]
	var details=OS.get_environment("RBPEW_AUDIT_CAVE_DETAILS")=="1"
	var organs=OS.get_environment("RBPEW_AUDIT_ORGAN_INSTANCES")=="1"
	var body=OS.get_environment("RBPEW_AUDIT_CENTIPEDE_BODY")=="1"
	var combined=OS.get_environment("RBPEW_AUDIT_COMBINED_DC3")=="1"
	var pointers=OS.get_environment("RBPEW_AUDIT_POINTER_INSTANCES")=="1"
	for dimensions in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,600)]:
		game.get_window().size=dimensions
		for i in 8:await get_tree().process_frame
		hud_order(not combined and (details or organs or body or pointers))
		if details:game.cave_terrain.use_detail_batch=false;game.cave_terrain.details.queue_redraw()
		if organs:game.soft_organs.gpu.use_instance_batch=false;game.queue_redraw()
		if body:game.centipede_body_batch.enabled=false;game.queue_redraw()
		if pointers or combined:preload("res://scripts/boss_direction.gd").use_ordered_instances=false;game.queue_redraw()
		if combined:
			game.centipede_body_batch.enabled=false;game.soft_organs.gpu.use_instance_batch=false;game.cave_terrain.use_detail_batch=false
			game.queue_redraw();game.cave_terrain.details.queue_redraw()
		var baseline=await sample("hud_original")
		var original=game.get_viewport().get_texture().get_image()
		hud_order(true)
		if details:game.cave_terrain.use_detail_batch=true;game.cave_terrain.details.queue_redraw()
		if organs:game.soft_organs.gpu.use_instance_batch=true;game.queue_redraw()
		if body:game.centipede_body_batch.enabled=true;game.queue_redraw()
		if pointers or combined:preload("res://scripts/boss_direction.gd").use_ordered_instances=true;game.queue_redraw()
		if combined:
			game.centipede_body_batch.enabled=true;game.soft_organs.gpu.use_instance_batch=true;game.cave_terrain.use_detail_batch=true
			game.queue_redraw();game.cave_terrain.details.queue_redraw()
		var candidate=await sample("hud_grouped")
		var current=game.get_viewport().get_texture().get_image()
		var pixels=image_delta(original,current)
		rows.append({"size":str(dimensions),"baseline":baseline,"candidate":candidate,"pixels":pixels})
		if dimensions==Vector2i(1440,900) or not pixels.byte_identical:
			original.save_png(folder.path_join("hud-original-%d.png"%dimensions.x))
			current.save_png(folder.path_join("hud-grouped-%d.png"%dimensions.x))
		print("HUD_ORDER=",JSON.stringify(rows[-1]))
	hud_order(false)
	var same=initial==[game.run.elapsed,game.combat.rng.state,game.player.parts.size(),game.combat.enemies.size()]
	var passed=same and rows.all(func(row):return row.pixels.maximum_channel_error<=3 and row.pixels.changed_channels<=100 and row.candidate.draw_calls_mean<=row.baseline.draw_calls_mean)
	FileAccess.open(folder.path_join("drawcall-reduction-audit.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"rows":rows,"organ_inventory":inventory,"state_unchanged":same},"\t"))
	FileAccess.open(folder.path_join("replay-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"fixture":true,"frame":{},"counts":{"actors":initial[3],"parts":initial[2]},"render_audit":true},"\t"))
	game.cursor_system.shutdown();game.audio_system.shutdown();get_tree().quit(0 if passed else 1)
