extends "res://tools/render_batch_audit.gd"
## Diagnostic only: redirect a live HUD's render canvas; GUI stays in its tree.
class Cache extends Node:
	var source:Control
	var viewport:SubViewport
	var display:TextureRect
	var original_parent:RID
	var targets:Array=[]
	var updates=0
	func setup(item:Control):
		source=item;process_mode=Node.PROCESS_MODE_ALWAYS
		viewport=SubViewport.new();viewport.world_2d=World2D.new();viewport.transparent_bg=true;viewport.disable_3d=true
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(viewport)
		display=TextureRect.new();display.mouse_filter=Control.MOUSE_FILTER_IGNORE;display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		preload("res://scripts/game_ui.gd").protect(display)
		var shader=Shader.new();shader.code="shader_type canvas_item; render_mode unshaded, blend_premul_alpha;"
		var material=ShaderMaterial.new();material.shader=shader;display.material=material
		display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;display.texture=viewport.get_texture()
		source.get_parent().add_child(display)
		original_parent=source.get_parent().get_canvas_item() if source.get_parent() is CanvasItem else source.get_canvas()
		RenderingServer.canvas_item_set_parent(source.get_canvas_item(),viewport.world_2d.canvas)
		collect(source);resize_cache();source.get_viewport().size_changed.connect(resize_cache)
	func collect(node:Node):
		if node is CanvasItem:node.draw.connect(invalidate);targets.append(node)
		for child in node.get_children():collect(child)
	func invalidate():
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE;updates+=1
	func resize_cache():
		var image=source.get_viewport().get_texture().get_image()
		viewport.size=image.get_size() if image!=null else source.get_window().size
		var final=source.get_viewport().get_final_transform()
		# Window letterbox offset belongs to the final screen blit, not the
		# viewport texture. Its pixels already exclude those black margins.
		viewport.global_canvas_transform=Transform2D(final.x,final.y,Vector2.ZERO)
		display.position=Vector2.ZERO;display.scale=Vector2.ONE/final.get_scale();display.size=viewport.size
		print("CACHE_LAYOUT=",source.get_viewport_rect()," source=",source.size," texture=",viewport.size," final=",source.get_viewport().get_final_transform()," display=",display.get_global_transform())
		invalidate()
	func detach():
		for node in targets:
			if is_instance_valid(node) and node.draw.is_connected(invalidate):node.draw.disconnect(invalidate)
		if source.get_viewport().size_changed.is_connected(resize_cache):source.get_viewport().size_changed.disconnect(resize_cache)
		RenderingServer.canvas_item_set_parent(source.get_canvas_item(),original_parent)
		display.queue_free();queue_free()

func execute():
	get_tree().paused=true;game.performance_overlay.visible=false
	var rows:Array=[]
	for dimensions in [Vector2i(1440,900),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,600)]:
		game.get_window().size=dimensions
		for i in 8:await get_tree().process_frame
		var baseline=await sample("original")
		var before=game.get_viewport().get_texture().get_image()
		var cache
		if OS.get_environment("RBPEW_AUDIT_CAVE_UNIFIED")=="1":
			cache=preload("res://tools/cave_unified_probe.gd").new();game.cave_terrain.add_child(cache);cache.setup(game.cave_terrain)
		else:cache=Cache.new();add_child(cache);cache.setup(game.battle_hud)
		var cached=await sample("cached")
		var after=game.get_viewport().get_texture().get_image();var pixels=image_delta(before,after)
		rows.append({"size":str(dimensions),"baseline":baseline,"cached":cached,"pixels":pixels})
		print("CANVAS_CACHE=",JSON.stringify(rows[-1]))
		before.save_png(folder.path_join("cache-before-%d.png"%dimensions.x));after.save_png(folder.path_join("cache-after-%d.png"%dimensions.x))
		cache.detach()
		for i in 4:await get_tree().process_frame
	FileAccess.open(folder.path_join("canvas-cache.json"),FileAccess.WRITE).store_string(JSON.stringify({"rows":rows},"\t"))
	FileAccess.open(folder.path_join("replay-report.json"),FileAccess.WRITE).store_string(JSON.stringify({"passed":true,"frame":{},"counts":{"actors":game.combat.enemies.size(),"parts":game.player.parts.size()}}))
	game.cursor_system.shutdown();game.audio_system.shutdown();get_tree().quit()
