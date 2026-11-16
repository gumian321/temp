extends "res://tests/test_centipede_scene.gd"
## Compare collection through Windows instancing, its fallback and the H5 atlas.
const Renderer=preload("res://scripts/compact_battle_canvas.gd")
const Trails=preload("res://scripts/projectile_trails.gd")
const Crystals=preload("res://scripts/crystal_loot.gd")

class RecordingGame extends "res://scripts/main.gd":
	var collector_texture:Texture2D
	var collector_headings:Array=[]
	func _draw():
		collector_headings.clear()
		super._draw()
	func skill_module_art(family:String,texture:Texture2D,at:Vector2,bounds:Vector2,angle:float=0.0,hostile:bool=false):
		if texture==collector_texture:collector_headings.append(angle)
		super.skill_module_art(family,texture,at,bounds,angle,hostile)

class RecordingPainter extends Renderer.Painter:
	var collector_texture:Texture2D
	var headings:Array=[]
	var order:Array=[]
	func begin(canvas:CanvasItem):
		headings.clear()
		order.clear()
		super.begin(canvas)
	func module_art(texture:Texture2D,at:Vector2,bounds:Vector2,angle:float=0.0,tint:Color=Color.WHITE):
		if texture==collector_texture:headings.append(angle);order.append("collector")
		super.module_art(texture,at,bounds,angle,tint)
	func draw_texture_rect(texture:Texture2D,rect:Rect2,tile:bool,tint:Color=Color.WHITE):
		if texture in Crystals.TEXTURES:order.append("crystal")
		super.draw_texture_rect(texture,rect,tile,tint)

var mode:String
var painter:RecordingPainter
var traces:Dictionary={}
var trace:Array=[]

func step_drone(dt:float):
	game.combat.step_drones(dt)
	Trails.advance_actors(game.combat.drones,dt)
	var drone:Dictionary=game.combat.drones[0]
	trace.append([drone.position,drone.angle,drone.mode,drone.carrying,drone.docked])

func rendered_heading(drone:Dictionary)->float:
	if mode=="h5":
		check(painter.headings.size()==1,"H5 submits one collector body")
		return painter.headings[0] if painter.headings.size()==1 else INF
	if mode=="windows_fallback":
		check(game.collector_headings.size()==1,"Windows fallback submits one collector body")
		return game.collector_headings[0] if game.collector_headings.size()==1 else INF
	var batch=game.attack_shader_layer.flight_batch
	var entry:Dictionary=batch.entries.get([int(drone.flight_trail.visual_id),"actor"],{})
	check(batch.submitted>0 and entry.has("actor_screen_pose"),"Windows uses its instanced flight batch")
	return entry.actor_screen_pose.get_rotation() if entry.has("actor_screen_pose") else INF

func redraw():
	if painter!=null:painter.headings.clear()
	game.queue_redraw()
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func capture_collector(drone:Dictionary,label:String):
	if DisplayServer.get_name()=="headless":return
	var point=Vector2i(game.world(drone.position))
	var image=root.get_texture().get_image().get_region(Rect2i(point-Vector2i(48,40),Vector2i(96,80)))
	var path="res://artifacts/collector-heading-"+mode+"-"+label+".png"
	check(image.save_png(path)==OK,"Captured actual "+mode+" collector "+label)
	captures.append(path)

func execute():
	for renderer_mode in ["windows","windows_fallback","h5"]:
		mode=renderer_mode
		trace=[]
		await run_renderer()
		traces[mode]=trace
	check(traces.windows==traces.windows_fallback and traces.windows==traces.h5,"All three renderers retain identical pickup, eased turn, flight and docking state")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"captures":captures}
	FileAccess.open("res://artifacts/collector-heading-scene-report.json",FileAccess.WRITE).store_string(JSON.stringify(report))
	print(JSON.stringify(report))
	quit(0 if report.passed else 1)

func run_renderer():
	OS.set_environment("RBPEW_COMPACT_CANVAS","1" if mode=="h5" else "0")
	root.size=Vector2i(1440,900)
	game=RecordingGame.new()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.test_mode=true
	game.save.fresh()
	game.start_run()
	game.set_process(false)
	game.combat.enemies.clear()
	game.combat.effects.clear()
	game.combat.bullets.clear()
	game.combat.drones.resize(1)
	game.combat.enemy_drones.clear()
	game.camera=game.player.head
	game.zoom=1.5
	game.tutorials.visible=false
	var drone:Dictionary=game.combat.drones[0]
	game.collector_texture=game.db.sprite(drone.data.droneSprite)
	game.attack_shader_layer.flight_batch.use_actor_batch=mode!="windows_fallback"
	painter=null
	if mode=="h5":
		painter=RecordingPainter.new()
		painter.game=game
		painter.collector_texture=game.collector_texture
		game.compact_world.painter=painter
	check((game.compact_world!=null)==(mode=="h5"),"The expected battle renderer is active "+mode)
	for direction in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		game.combat.loot.clear()
		drone.position=game.player.head+direction*180
		drone.docked=false
		drone.mode="pickup"
		drone.carrying=false
		drone.angle=0.0
		drone.speed=300.0
		drone.erase("pickup_turn_elapsed")
		drone.erase("flight_trail")
		var drop={"position":drone.position+direction*60,"value":5,"pack":false,"reserved_by":drone.uid}
		drone.target=drop
		game.combat.loot.append(drop)
		step_drone(1.0/60)
		await redraw()
		check(Vector2.UP.rotated(rendered_heading(drone)).dot(direction)>.999,mode+" collector faces the outbound crystal "+str(direction))
		if direction==Vector2.RIGHT:capture_collector(drone,"outbound")
		drop.position=drone.position+direction*4
		var outbound:float=drone.angle
		step_drone(1.0/60)
		await redraw()
		check(drone.carrying and absf(angle_difference(outbound,drone.angle))>.01 and absf(angle_difference(outbound,drone.angle))<PI/6,"Pickup starts easing while the collector flies home "+str(direction))
		for frame in 2:step_drone(1.0/60)
		await redraw()
		check(absf(angle_difference(drone.angle+PI*.5,rendered_heading(drone)))<.001,mode+" sprite displays the intermediate turn "+str(direction))
		if mode=="h5":check(painter.order.find("crystal")>painter.order.find("collector"),"H5 draws the carried crystal above its collector")
		if direction==Vector2.RIGHT:capture_collector(drone,"turning")
		for frame in 3:step_drone(1.0/60)
		await redraw()
		check(Vector2.UP.rotated(rendered_heading(drone)).dot(-direction)>.999,mode+" collector faces its mother after the 100 ms turn "+str(direction))
		if direction==Vector2.RIGHT:capture_collector(drone,"return")
		for frame in 180:
			step_drone(1.0/60)
			if drone.docked:break
		check(drone.docked and drop.get("delivered",false),"The visual turn still allows delivery and docking "+str(direction))
		var before:int=game.run.collected_scraps
		game.run.step(0.0)
		game.run.step(0.0)
		check(game.run.collected_scraps==before+5 and not game.combat.loot.has(drop),mode+" credits each delivery once")
		await redraw()
		if mode=="h5":check(painter.headings.is_empty(),"The H5 collector disappears after docking")
	game.cursor_system.shutdown()
	game.audio_system.shutdown()
	game.particle_effects.clear()
	game.queue_free()
	await process_frame
	await process_frame
