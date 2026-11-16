extends SceneTree
## Pixel regression for the right-hand HUD after native resize and stretch.
const Cache=preload("res://scripts/canvas_redraw_cache.gd")
var checks:Array=[]
var samples:Array=[]
class EdgeUI extends Control:
	func _ready():
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)
	func _draw():
		draw_rect(Rect2(size.x-96,24,72,54),Color("e8e4d8"))
		draw_rect(Rect2(size.x-180,size.y-210,156,156),Color("e95279"))
		draw_rect(Rect2(24,size.y-48,size.x-48,24),Color("a9aca2"))

func _initialize():call_deferred("execute")
func settle():
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
func execute():
	if DisplayServer.get_name()=="headless":printerr("ERROR: Native renderer required");quit(2);return
	DirAccess.make_dir_recursive_absolute("res://artifacts/ui-polish-20261030")
	root.content_scale_size=Vector2i(1440,900);root.size=Vector2i(1280,720)
	var surface=EdgeUI.new();root.add_child(surface);await settle()
	var cache=Cache.attach(surface)
	for logical in [Vector2i(1440,900),Vector2i.ZERO]:
		root.content_scale_size=logical
		for dimensions in [Vector2i(1392,861),Vector2i(1600,1000),Vector2i(960,600),Vector2i(1440,900)]:
			root.size=dimensions;await settle()
			var cached=root.get_texture().get_image()
			var allocated=cache.viewport.size
			cache.set_enabled(false);surface.queue_redraw();await settle()
			var direct=root.get_texture().get_image()
			var a=cached.get_data();var b=direct.get_data();var bad=0;var maximum=0
			for i in a.size():
				var d=absi(int(a[i])-int(b[i]));maximum=maxi(maximum,d)
				if d>2:bad+=1
			var ok=bad<20
			var row={"logical":str(logical),"window":str(dimensions),"allocated":str(allocated),"texture":str(direct.get_size()),"different_channels":bad,"max_difference":maximum,"passed":ok}
			samples.append(row);checks.append(ok);print("CACHE_EDGE=",JSON.stringify(row))
			if not ok:
				cached.save_png("res://artifacts/ui-polish-20261030/cache-clipped.png")
				direct.save_png("res://artifacts/ui-polish-20261030/cache-reference.png")
			cache.set_enabled(true);await settle()
	var passed=checks.all(func(ok):return ok)
	FileAccess.open("res://artifacts/ui-polish-20261030/cache-edges.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"samples":samples},"\t"))
	quit(0 if passed else 1)
