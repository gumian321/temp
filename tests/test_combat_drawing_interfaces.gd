extends SceneTree

const Art = preload("res://scripts/combat_art.gd")
const Layers = preload("res://scripts/attack_shader_layer.gd")
const Retained = preload("res://scripts/retained_hostile_geometry.gd")
const Organic = preload("res://scripts/insect_projectiles.gd")
var checks: Array = []

class Board extends Node2D:
	var palette_sample=false
	func world(at: Vector2) -> Vector2: return at
	func _draw():
		if not palette_sample:return
		draw_rect(Rect2(0,0,480,260),Color("e8ddc5"))
		draw_rect(Rect2(30,30,80,60),Color("173b70"))
		draw_texture_rect(Art.texture("glint"),Rect2(140,20,100,90),false,Color("fff1d0"))
		Art.stamp(self,"hostile",Vector2(320,70),Vector2(90,55),.4)
		Art.arc(self,Vector2(180,180),42,0,TAU*.8,24,Color("d82746"),3)

func _initialize(): call_deferred("execute")
func check(ok: bool, label: String):
	checks.append({"name":label,"passed":ok})
	if not ok: push_error(label)

func transformed_cue(canvas, at: Vector2, _heading: float, cue: Dictionary):
	canvas.draw_set_transform(Vector2(2,3))
	Art.stamp(canvas,"hostile",at,cue.size)
	canvas.draw_set_transform(Vector2.ZERO)

func execute():
	var board = Board.new(); root.add_child(board)
	var layer = Layers.new(); layer.trace_commands = true; layer.attach(board); layer.begin_frame(0.0)
	var painter = Layers.route(board,"impact")
	Art.stamp(painter,"glint",Vector2(140,120),Vector2(48,32))
	Art.arc(painter,Vector2(220,120),28,0,TAU*.75,24,Color.WHITE,2)
	Art.polyline(painter,PackedVector2Array([Vector2(100,200),Vector2(150,210),Vector2(220,190)]),Color.WHITE,3)
	var methods = painter.batch.commands.map(func(command):return command[0])
	check(methods.count(&"draw_texture_rect") == 1 and methods.count(&"draw_triangle_array") == 2,"Generated sprites and textured indexed strokes share the live Painter interface")
	var compiler = Retained.new()
	Art.stamp(compiler,"hostile",Vector2.ZERO,Vector2(32,20))
	var mesh = compiler.make_mesh()
	check(compiler.valid and mesh != null and mesh.get_surface_count() == 1,"Generated hostile sprite compiles through draw_texture_rect into nonempty geometry")
	if mesh != null:
		var arrays = mesh.surface_get_arrays(0)
		check(arrays[Mesh.ARRAY_VERTEX].size() == 4 and arrays[Mesh.ARRAY_TEX_UV].size() == 4 and arrays[Mesh.ARRAY_INDEX].size() == 6,"Compiled sprite retains its complete textured quad")
		check(mesh.get_meta(&"generated_texture") == Art.texture("hostile").atlas,"Retained sprite uses the generated atlas rather than an untextured mesh")
	check(Retained.new().make_mesh() == null,"Empty retained geometry returns a fallback without submitting an invalid surface")
	for family in ["gatling","shotgun","cannon","flak","rocket","nuke","emp","blackhole","sonic"]:
		var shot = {"position":Vector2(300,160),"origin":Vector2(200,160),"velocity":Vector2(600,0),"radius":5.5,"friendly":false,"fx_family":family,"data":{}}
		var cue = Organic.hostile_geometry(shot,1.0)
		var before = shot.duplicate(true)
		var hostile = Layers.route(board,family,true)
		var retained = layer.hostile_shape_mesh(hostile,cue,Organic.paint_hostile_cue)
		check(retained != null and retained.get_surface_count() == 1 and retained.get_meta(&"generated_texture") == Art.texture("hostile").atlas,"Real hostile family compiles its generated sprite: " + family)
		check(is_same(retained,layer.hostile_shape_mesh(hostile,cue,Organic.paint_hostile_cue)) and before == shot,"Warm sprite geometry reuses its cache and preserves gameplay: " + family)
	var cue = {"size":Vector2(32,20)}
	check(layer.hostile_shape_mesh(painter,cue,transformed_cue) == null,"Unsupported retained transforms fall back before creating geometry")
	layer.trace_commands = false
	check(layer.paint_retained_projectile(painter,12345,cue,Vector2(160,200),.3,transformed_cue),"Fallback still submits the generated textured sprite through the live Painter")
	layer.end_frame(); board.queue_free(); await process_frame; await process_frame
	if DisplayServer.get_name()!="headless":await verify_passthrough_palette()
	var report = {"passed":checks.all(func(c):return c.passed),"checks":checks,"scope":"Generated atlas sprites, five-argument textured triangle submission, all nine hostile families, empty geometry and retained fallback; real drawing backends."}
	FileAccess.open("res://artifacts/combat-drawing-interfaces-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify(report)); quit(0 if report.passed else 1)

func verify_passthrough_palette():
	root.size=Vector2i(480,260);root.content_scale_size=Vector2i(480,260)
	var board=Board.new();board.palette_sample=true;root.add_child(board)
	for frame in 4:await process_frame
	await RenderingServer.frame_post_draw
	var reference=root.get_texture().get_image().get_data()
	var neck=preload("res://scripts/neck_geometry_batch.gd").new()
	neck.begin(board);board.queue_redraw()
	for frame in 4:await process_frame
	await RenderingServer.frame_post_draw
	var actual=root.get_texture().get_image().get_data();var maximum=0
	for i in reference.size():maximum=maxi(maximum,absi(int(reference[i])-int(actual[i])))
	check(board.material==neck.material and maximum<=1,"Native shared material preserves solid ink, atlas tint, transparency and textured indexed strokes pixel for pixel")
	board.queue_free();await process_frame;await process_frame
