extends SceneTree
const UI=preload("res://scripts/game_ui.gd")
var checks:Array=[]
var captures:Array=[]

class ThreadProbe extends RefCounted:
	var mutex=Mutex.new()
	var thread_id=0
	func capture():
		mutex.lock();thread_id=OS.get_thread_caller_id();mutex.unlock()
	func read()->int:
		mutex.lock();var result=thread_id;mutex.unlock();return result

class Board extends Node2D:
	var face:Font
	func _draw():
		draw_rect(Rect2(0,0,1440,900),Color("141514"))
		for i in 4:
			var px=[15,20,32,68][i]
			draw_string(face,Vector2(80,120+i*160),"逐节武装 / CENTIPEDE 0123456789",HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("e8e4d8"))
			draw_string_outline(face,Vector2(80,190+i*160),"采矿 · 虫巢 · 生存",HORIZONTAL_ALIGNMENT_LEFT,-1,px,1,Color("e95279"))

func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"passed":ok,"label":label})
	if not ok:push_error(label)

func execute():
	root.size=Vector2i(1440,900);root.content_scale_size=Vector2i(1440,900)
	var imported:FontFile=load(UI.FONT_PATH)
	var imported_fallback:FontFile=load("res://assets/fonts/NotoSansSC-Light.otf")
	check(imported.multichannel_signed_distance_field and imported_fallback.multichannel_signed_distance_field and imported.msdf_size==96 and imported_fallback.msdf_size==96,"Direct font loads are configured before any UI factory or draw call")
	var face=UI.font();var fallback:FontFile=face.fallbacks[0]
	var baked := face.get_glyph_list(0, Vector2i(96, 0))
	check(Array("生存蜕变".split("")).all(func(ch): return face.get_glyph_index(96, ch.unicode_at(0), 0) in baked),"Briefing and reward headings have their glyphs before the first screen draw")
	check(face.multichannel_signed_distance_field and fallback.multichannel_signed_distance_field,"Primary and fallback fonts use scalable glyph atlases")
	check(face.msdf_size==96 and fallback.msdf_size==96,"Both CJK faces retain the 96px internal stroke detail")
	check(face.resource_path==UI.FONT_PATH and face.has_char("逐".unicode_at(0)) and fallback.has_char("采".unicode_at(0)),"Original font family, Chinese coverage and fallback remain available")
	var reference:FontFile=load(UI.FONT_PATH).duplicate();reference.multichannel_signed_distance_field=false;reference.oversampling=1.0
	var metrics:Array=[]
	for px in [15,20,32,68]:
		var text="逐节武装 / CENTIPEDE 0123456789"
		var old=reference.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		var actual=face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		metrics.append({"px":px,"reference":str(old),"actual":str(actual),"width_error":absf(old.x-actual.x)})
		check(absf(old.x-actual.x)<=2.0 and absf(old.y-actual.y)<=2.0,"Font layout stays within two pixels of raster metrics at %dpx"%px)
	var native=DisplayServer.get_name()!="headless"
	var probe=ThreadProbe.new()
	if native:RenderingServer.call_on_render_thread(probe.capture)
	var board=Board.new();board.face=face;root.add_child(board)
	var label=Label.new();label.text="独立渲染线程 / Separate render thread";label.position=Vector2(80,40);label.theme=UI.theme();root.add_child(label)
	var requested=OS.get_environment("RBPEW_TEST_RENDER_THREAD")
	var mode=requested if not requested.is_empty() else "default"
	var sizes=[Vector2i(1440,900),Vector2i(1280,720),Vector2i(1600,1000),Vector2i(1920,1080)]
	for frame in 120:
		root.size=sizes[frame%sizes.size()];board.queue_redraw()
		await process_frame
		if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	# A native resize can replace the render target after the previous frame's
	# post_draw notification. Keep the rapid resize stress above, then capture
	# settled frames so a newly allocated blank target cannot pass as glyph art.
	if native:
		for sample in sizes.size():
			root.size=sizes[sample];board.queue_redraw()
			for settle in 3:await process_frame
			await RenderingServer.frame_post_draw
			var image=root.get_texture().get_image()
			var ink=0
			for y in range(0,image.get_height(),4):
				for x in range(0,image.get_width(),4):
					var pixel=image.get_pixel(x,y)
					if pixel.r>.4 and pixel.g>.4 and pixel.b>.4:ink+=1
			check(ink>100,"Settled glyph image contains visible Chinese and Latin ink at sample %d"%sample)
			var path="res://artifacts/ui-font-"+mode+"-%d.png"%sample
			image.save_png(path);captures.append(path)
	if native:check(probe.read()>0 and (probe.read()!=OS.get_main_thread_id() if requested=="separate" else probe.read()==OS.get_main_thread_id()),"Callback confirms the actual requested rendering thread")
	var sizes_used:Array=[]
	for cache in face.get_cache_count():
		for size in face.get_size_cache_list(cache):sizes_used.append(size);check(size.x==96,"Window scaling reuses the MSDF raster size")
	check(not sizes_used.is_empty(),"Chinese and Latin glyphs populated the real font cache")
	var report={"passed":checks.all(func(row):return row.passed),"checks":checks,"metrics":metrics,"captures":captures,"requested_thread":mode,"main_thread":OS.get_main_thread_id(),"render_thread":probe.read(),"resize_requests":120,"cache_sizes":str(sizes_used),"script_sha256":FileAccess.get_sha256("res://tests/test_ui_font_rendering.gd"),"scope":"Original CJK font/fallback, glyph outlines, native resize, layout metrics and actual render-thread identity. Settled captures also require visible ink and can be compared between safe and separate runs."}
	FileAccess.open("res://artifacts/ui-font-rendering-"+mode+"-report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	board.queue_free();label.queue_free();await process_frame
	print(JSON.stringify(report));quit(0 if report.passed else 1)
