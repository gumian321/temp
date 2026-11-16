extends RefCounted
const NativeMath=preload("res://scripts/combat_math_accelerator.gd")
static var use_native_strokes=OS.get_environment("RBPEW_LEGACY_NATIVE_STROKES")!="1"
## All combat marks come from ImageGen rasters. Geometry only places/deforms UVs.
const SHEETS={
	"combat_fx":preload("res://assets/combat_generated/combat_fx.png"),
	"world_details":preload("res://assets/combat_generated/world_details.png"),
	"skill_links":preload("res://assets/combat_generated/skill_links.png"),
	"skill_accents":preload("res://assets/combat_generated/skill_accents.png"),
	"ironjaw_attacks":preload("res://assets/combat_generated/ironjaw_attacks.png"),
}
static var entries:Dictionary={}
static var textures:Dictionary={}
static var particle_textures:Dictionary={}
static var use_ordered_runs=OS.get_environment("RBPEW_ENABLE_ORDERED_TEXTURE_RUNS")!="0"
static var ordered_canvas:CanvasItem
static var ordered_run=preload("res://scripts/ordered_texture_run.gd").new()
const QUAD_INDICES = [0, 1, 2, 0, 2, 3]
static var use_fast_stamps=OS.get_environment("RBPEW_LEGACY_STAMP_QUADS")!="1"
static var stamp_uvs:Dictionary={}
static var polygon_quad_indices=Geometry2D.triangulate_polygon(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))
static func begin_ordered(canvas)->bool:
	if not use_ordered_runs or not canvas is CanvasItem or ordered_canvas!=null:return false
	ordered_canvas=canvas;ordered_run.begin(canvas.get_canvas_item());return true
static func flush_ordered(canvas):
	if ordered_canvas==canvas:ordered_run.flush()
	elif canvas.has_method("flush_ordered"):canvas.flush_ordered()
static func end_ordered(canvas,owned:bool):
	if not owned:return
	flush_ordered(canvas);ordered_canvas=null

static func texture(key:String)->AtlasTexture:
	if textures.has(key):return textures[key]
	if entries.is_empty():entries=JSON.parse_string(FileAccess.get_file_as_string("res://data/combat_art.json"))
	if not entries.has(key):push_error("Unknown generated combat sprite: "+key);return null
	var item:Dictionary=entries[key]
	var piece=AtlasTexture.new();piece.atlas=SHEETS[item.sheet]
	piece.region=Rect2(item.rect[0],item.rect[1],item.rect[2],item.rect[3]);piece.filter_clip=true
	textures[key]=piece
	return piece

static func region(key:String)->Vector4:
	var piece=texture(key);var extent=piece.atlas.get_size();var rect=piece.region
	return Vector4(rect.position.x/extent.x,rect.position.y/extent.y,rect.size.x/extent.x,rect.size.y/extent.y)

static func bind_shader(surface:ShaderMaterial):
	surface.set_shader_parameter("combat_fx",SHEETS.combat_fx)
	surface.set_shader_parameter("combat_details",SHEETS.world_details)
	for key in ["haze","shadow","ring","glint","streak"]:surface.set_shader_parameter("art_"+key,region(key))
	for key in ["connector","nerve","stream","speed_trail","electric","scratch","fissure","rock_chip","hatches"]:surface.set_shader_parameter("art_"+key,region(key))

static func stamp(canvas,key:String,at:Vector2,extent:Vector2,angle:float=0.0,tint:Color=Color.WHITE,visible_width:float=1.0):
	if tint.a<=0 or extent.x<=0 or extent.y<=0 or visible_width<=0:return
	var piece=texture(key)
	if (angle!=0.0 or visible_width!=1.0) and canvas.has_method("draw_sprite_stamp") and canvas.draw_sprite_stamp(key,piece,at,extent,angle,tint,visible_width):return
	if angle==0.0 and visible_width==1.0:
		flush_ordered(canvas)
		canvas.draw_texture_rect(piece,Rect2(at-extent*.5,extent),false,tint)
		return
	if use_fast_stamps and (canvas is CanvasItem or canvas.has_method("draw_sprite_quad")):
		# A stamp is always a convex quad. Preserve the old point arithmetic and
		# triangulation order while avoiding a loop and triangulation per cutout.
		if not stamp_uvs.has(key):
			var size=piece.atlas.get_size()
			stamp_uvs[key]=PackedVector2Array([piece.region.position/size,(piece.region.position+Vector2.RIGHT*piece.region.size)/size,(piece.region.position+piece.region.size)/size,(piece.region.position+Vector2.DOWN*piece.region.size)/size])
		var right=visible_width-.5
		var points=PackedVector2Array([at+(Vector2(-.5,-.5)*extent).rotated(angle),at+(Vector2(right,-.5)*extent).rotated(angle),at+(Vector2(right,.5)*extent).rotated(angle),at+(Vector2(-.5,.5)*extent).rotated(angle)])
		var quad_uv:PackedVector2Array=stamp_uvs[key]
		if visible_width!=1.0:
			quad_uv=quad_uv.duplicate()
			quad_uv[1]=(piece.region.position+Vector2(visible_width,0)*piece.region.size)/piece.atlas.get_size()
			quad_uv[2]=(piece.region.position+Vector2(visible_width,1)*piece.region.size)/piece.atlas.get_size()
		var triangles=PackedInt32Array(QUAD_INDICES) if key.begins_with("skill_") or key=="sonic_wave" else polygon_quad_indices
		submit(canvas,triangles,points,PackedColorArray([tint]),quad_uv,piece.atlas)
		return
	var corners=PackedVector2Array();var uv=PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var coordinate:=Vector2(corner.x*visible_width,corner.y)
		corners.append(at+((coordinate-Vector2.ONE*.5)*extent).rotated(angle))
		uv.append((piece.region.position+coordinate*piece.region.size)/piece.atlas.get_size())
	if key.begins_with("skill_") or key=="sonic_wave":
		# Keep the sprite sampler identical with or without run aggregation.
		submit(canvas,PackedInt32Array(QUAD_INDICES),corners,PackedColorArray([tint]),uv,piece.atlas)
		return
	if ordered_canvas==canvas and ordered_run.polygon(corners,PackedColorArray([tint]),uv,piece.atlas):return
	canvas.draw_polygon(corners,PackedColorArray([tint]),uv,piece.atlas)

static func mesh(key:String,extent:Vector2)->ArrayMesh:
	var piece=texture(key);var vertices=PackedVector3Array();var uv=PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		var point=(corner-Vector2.ONE*.5)*extent
		vertices.append(Vector3(point.x,point.y,0));uv.append((piece.region.position+corner*piece.region.size)/piece.atlas.get_size())
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var result=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.set_meta(&"generated_texture",piece.atlas)
	return result

static func submit(canvas,indices:PackedInt32Array,points:PackedVector2Array,colors:PackedColorArray,uv:PackedVector2Array,source:Texture2D):
	if ordered_canvas==canvas and ordered_run.append(indices,points,colors,uv,source):return
	if canvas is CanvasItem:
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors,uv,PackedInt32Array(),PackedFloat32Array(),source.get_rid())
	elif canvas.has_method("draw_triangle_array"):
		canvas.draw_triangle_array(indices,points,colors,uv,source)
	else:
		for i in range(0,indices.size(),3):
			var triangle=PackedVector2Array();var tex=PackedVector2Array();var ink=PackedColorArray()
			for j in 3:
				var index=indices[i+j];triangle.append(points[index]);tex.append(uv[index]);ink.append(colors[0] if colors.size()==1 else colors[index])
			canvas.draw_polygon(triangle,ink,tex,source)

static func line(canvas,a:Vector2,b:Vector2,color:Color,width:float=1.0,_aa:bool=false):
	if a.distance_squared_to(b)<0.000001:return
	stamp(canvas,"nerve",(a+b)*.5,Vector2(a.distance_to(b),maxf(.0001,width)*1.7),(b-a).angle(),color)

static func stroke(canvas,key:String,points:PackedVector2Array,width:float,color:Color,colors:PackedColorArray=PackedColorArray()):
	if points.size()<2 or width<=0 or color.a<=0:return
	var piece=texture(key);var vertices=PackedVector2Array();var uv=PackedVector2Array();var ink=PackedColorArray();var indices=PackedInt32Array()
	if use_native_strokes:
		var baked=NativeMath.compute(12,[points,width,color,colors,piece.region.position,piece.region.size,piece.atlas.get_size()])
		if baked.size()==4:submit(canvas,baked[0],baked[1],baked[2],baked[3],piece.atlas);return
		if baked.size()==1:return # The original total length is below .0001.
	var length=0.0
	for i in range(1,points.size()):length+=points[i-1].distance_to(points[i])
	if length<.0001:return
	var travelled=0.0
	for i in points.size():
		if i>0:travelled+=points[i-1].distance_to(points[i])
		var axis=points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)]
		if axis.length_squared()<.000001:axis=Vector2.RIGHT
		var normal=axis.normalized().orthogonal()*width*.85
		for bank in [0,1]:
			vertices.append(points[i]+normal*(-1 if bank==0 else 1))
			uv.append((piece.region.position+Vector2(travelled/length,bank)*piece.region.size)/piece.atlas.get_size())
			ink.append(color if colors.is_empty() else colors[mini(i,colors.size()-1)])
		if i>0:
			var first=(i-1)*2;indices.append_array(PackedInt32Array([first,first+1,first+2,first+1,first+3,first+2]))
	submit(canvas,indices,vertices,ink,uv,piece.atlas)

static func polyline(canvas,points:PackedVector2Array,color:Color,width:float=1.0,_aa:bool=false):stroke(canvas,"nerve",points,width,color)
static func polyline_colors(canvas,points:PackedVector2Array,colors:PackedColorArray,width:float=1.0,_aa:bool=false):
	if not colors.is_empty():stroke(canvas,"nerve",points,width,Color.WHITE,colors)
static func multiline(canvas,points:PackedVector2Array,color:Color,width:float=1.0,aa:bool=false):
	for i in range(0,points.size()-1,2):line(canvas,points[i],points[i+1],color,width,aa)

static func circle(canvas,at:Vector2,radius:float,color:Color,filled:bool=true,width:float=-1.0,_aa:bool=false):
	if not filled:arc(canvas,at,radius,0,TAU,40,color,width);return
	var dark=maxf(color.r,maxf(color.g,color.b))<.32
	stamp(canvas,"shadow" if dark else "haze",at,Vector2.ONE*radius*2,0,color)

static func arc(canvas,at:Vector2,radius:float,begin:float,end:float,count:int,color:Color,width:float=1.0,_aa:bool=false):
	if radius<=0 or absf(end-begin)<.001 or color.a<=0:return
	var piece=texture("ring");var vertices=PackedVector2Array();var uv=PackedVector2Array();var indices=PackedInt32Array()
	var steps=clampi(count,3,64);var span=clampf(end-begin,-TAU,TAU)
	var thickness=maxf(width,radius*.075)
	for i in range(steps+1):
		var axis=Vector2.from_angle(begin+span*float(i)/steps)
		for bank in [0,1]:
			vertices.append(at+axis*(radius+thickness*(bank*2-1)))
			var source_uv=Vector2.ONE*.5+axis*(.34 if bank==0 else .5)
			uv.append((piece.region.position+source_uv*piece.region.size)/piece.atlas.get_size())
		if i>0:
			var first=(i-1)*2;indices.append_array(PackedInt32Array([first,first+1,first+2,first+1,first+3,first+2]))
	submit(canvas,indices,vertices,PackedColorArray([color]),uv,piece.atlas)

static func polygon(canvas,points:PackedVector2Array,color:Color):
	if points.is_empty():return
	var bounds=Rect2(points[0],Vector2.ZERO)
	for point in points:bounds=bounds.expand(point)
	stamp(canvas,"shard",bounds.get_center(),bounds.size.max(Vector2.ONE*.2),0,color)

static func rect(canvas,bounds:Rect2,color:Color,filled:bool=true,width:float=-1.0,_aa:bool=false):
	if filled:stamp(canvas,"haze",bounds.get_center(),bounds.size,0,color)
	else:
		var points=PackedVector2Array([bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y),bounds.position])
		polyline(canvas,points,color,maxf(.5,width))

static func particle_texture(key:String)->Texture2D:
	if not particle_textures.has(key):
		var image=texture(key).get_image();image.generate_mipmaps();particle_textures[key]=ImageTexture.create_from_image(image)
	return particle_textures[key]
