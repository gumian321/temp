extends SceneTree
## Compare the actual H5 atlas against native glyphs on transparent targets.
const Compact=preload("res://scripts/compact_canvas.gd")
const UI=preload("res://scripts/game_ui.gd")
const Feedback=preload("res://scripts/segment_feedback.gd")
const Encounter=preload("res://scripts/encounter_feedback.gd")
const OUT="res://artifacts/h5-alpha-audit/"
const CELL=Vector2i(320,112)
const DIMENSIONS=Vector2i(960,448)
const LABELS=["damage number","encounter caption","HUD count","plain CJK and radar text","outline holes and spaces","small outline","raster font outline","fallback face","transparent sprite and region","rotated scaled text","translucent text","mixed sizes of one glyph"]
var checks:Array=[]
var measurements:Array=[]

class Board extends Node2D:
	var compact=false
	var only_sprites=false
	var painter=Compact.new()
	var raster:FontFile
	var sprite:Texture2D
	var cutout:AtlasTexture
	var encounter=Encounter.new()
	func _exit_tree():encounter.free()
	func _ready():
		raster=load(UI.FONT_PATH).duplicate()
		raster.multichannel_signed_distance_field=false
		raster.oversampling=1.0
		var image=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
		image.fill_rect(Rect2i(8,8,24,24),Color("a133c9",.65))
		image.fill_rect(Rect2i(15,15,10,10),Color.TRANSPARENT)
		sprite=ImageTexture.create_from_image(image)
		cutout=AtlasTexture.new();cutout.atlas=sprite;cutout.region=Rect2(4,4,32,32)
	func _draw():
		var canvas=painter if compact else self
		if compact:painter.begin(self)
		for index in (1 if only_sprites else LABELS.size()):
			var origin=Vector2(index%3,index/3)*Vector2(CELL)
			canvas.draw_set_transform(origin)
			paint_sample(canvas,8 if only_sprites else index)
		canvas.draw_set_transform(Vector2.ZERO)
		if compact:painter.finish()
	func text(canvas,face:Font,value:String,at:Vector2,px:int,stroke:int=4,opacity:float=1.0):
		if stroke>0:canvas.draw_string_outline(face,at,value,HORIZONTAL_ALIGNMENT_CENTER,280,px,stroke,Color("eee9d9",opacity))
		canvas.draw_string(face,at,value,HORIZONTAL_ALIGNMENT_CENTER,280,px,Color("dd4967",opacity))
	func paint_sample(canvas,index:int):
		var font=UI.font()
		match index:
			0:Feedback.paint_health(canvas,{"hp":100.0,"max_hp":100.0,"damage_number_left":Feedback.NUMBER_TIME,"damage_number":128.0},Vector2(160,85),1.0,21.0,true)
			1:encounter.caption(canvas,Vector2(160,61),"冲撞预警",Color("efcb53"))
			2:text(canvas,font,"×13",Vector2(20,78),48)
			3:canvas.draw_string(font,Vector2(20,66),"首领 71m / 采集蜂",HORIZONTAL_ALIGNMENT_RIGHT,280,18,Color("e0d6bb"))
			4:canvas.draw_string_outline(font,Vector2(20,70),"O   O",HORIZONTAL_ALIGNMENT_CENTER,280,36,4,Color.WHITE)
			5:text(canvas,font,"-0.4  -<0.1",Vector2(20,64),12,1)
			6:text(canvas,raster,"-128  损毁",Vector2(20,65),24,2)
			7:text(canvas,load("res://assets/fonts/NotoSansSC-Light.otf"),"护盾耗尽",Vector2(20,66),28)
			8:
				canvas.draw_texture_rect(sprite,Rect2(30,25,60,60),false)
				canvas.draw_texture_rect(cutout,Rect2(125,25,60,60),false)
				canvas.draw_texture_rect_region(sprite,Rect2(220,25,60,60),Rect2(4,4,32,32),Color(1,1,1,.5))
			9:
				var origin=Vector2(index%3,index/3)*Vector2(CELL)
				canvas.draw_set_transform(origin+Vector2(30,65),-.08,Vector2.ONE*1.2)
				text(canvas,font,"-12  暴击",Vector2.ZERO,24)
			10:text(canvas,font,"-64  归位",Vector2(20,65),26,4,.35)
			11:
				for item in [[12,Vector2(30,65)],[24,Vector2(80,65)],[48,Vector2(160,75)]]:
					canvas.draw_string(font,item[1],"8",HORIZONTAL_ALIGNMENT_LEFT,-1,item[0],Color.WHITE)

func _initialize():call_deferred("execute")
func check(ok:bool,label:String):
	checks.append({"name":label,"passed":ok})
	if not ok:push_error(label)

func viewport(compact:bool,only_sprites:bool=false)->SubViewport:
	var view=SubViewport.new()
	view.size=DIMENSIONS;view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var board=Board.new();board.compact=compact;board.only_sprites=only_sprites
	view.add_child(board);root.add_child(view)
	return view

func execute():
	Compact.initialize()
	var font=UI.font()
	var plain=Compact.layout_text(font,"-128  采集",20)
	check(plain.items.size()>0,"Atlas layout contains shaped numeric and Chinese glyphs")
	check(is_equal_approx(plain.width,font.get_string_size("-128  采集",HORIZONTAL_ALIGNMENT_LEFT,-1,20).x),"Atlas retains native text advance including spaces")
	var native_view=viewport(false)
	var h5_view=viewport(true)
	var sprite_view=viewport(true,true)
	var native=DisplayServer.get_name()!="headless"
	if native:
		for frame in 4:await process_frame
		await RenderingServer.frame_post_draw
		var cached_glyphs=Compact.glyph_regions.size()
		for frame in 2:
			h5_view.get_child(0).queue_redraw();await process_frame
		await RenderingServer.frame_post_draw
		check(Compact.glyph_regions.size()==cached_glyphs,"Warm text reuses glyph and stroke atlas regions")
		check(h5_view.get_child(0).painter.mesh.get_surface_count()==1,"Glyph outlines stay in the same atlas surface as sprites")
		var reference=native_view.get_texture().get_image()
		var actual=h5_view.get_texture().get_image()
		var sprites=sprite_view.get_texture().get_image()
		for index in LABELS.size():
			var region=Rect2i(Vector2i(index%3,index/3)*CELL,CELL)
			var coverage=0.0;var extra=0.0;var missing=0.0
			for y in range(region.position.y,region.end.y):
				for x in range(region.position.x,region.end.x):
					var expected=reference.get_pixel(x,y).a
					var observed=actual.get_pixel(x,y).a
					coverage+=expected
					extra+=maxf(0,observed-expected)
					missing+=maxf(0,expected-observed)
			measurements.append({"sample":LABELS[index],"native_coverage":coverage,"extra_alpha_ratio":extra/maxf(1,coverage),"missing_alpha_ratio":missing/maxf(1,coverage)})
			check(coverage>10,LABELS[index]+" has visible reference ink")
			check(extra/maxf(1,coverage)<.2,LABELS[index]+" keeps its transparent background and glyph holes")
			check(missing/maxf(1,coverage)<.2,LABELS[index]+" retains its glyphs or translucent sprite")
		var sprite_difference=0.0
		for y in CELL.y:
			for x in CELL.x:
				sprite_difference+=absf(sprites.get_pixel(x,y).a-actual.get_pixel(x+CELL.x*2,y+CELL.y*2).a)
		check(sprite_difference<1,"Sprite-only meshes do not inherit glyph flags from another canvas")
		if not OS.has_feature("web"):
			DirAccess.make_dir_recursive_absolute(OUT)
			reference.save_png(OUT+"native.png");actual.save_png(OUT+"h5.png")
	var report={"passed":checks.all(func(c):return c.passed),"checks":checks,"measurements":measurements,"pixels_verified":native,"scope":"Actual production damage/caption drawing plus HUD-sized, plain CJK, raster/fallback, transformed/translucent glyphs and transparent sprite/region samples on native and H5 atlas paths."}
	if not OS.has_feature("web"):
		DirAccess.make_dir_recursive_absolute(OUT)
		FileAccess.open(OUT+"report.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("COMPACT_ALPHA_REPORT="+JSON.stringify(report))
	native_view.queue_free();h5_view.queue_free();sprite_view.queue_free();await process_frame
	quit(0 if report.passed else 1)
