extends RefCounted
## One ordered instance stream for the same painted legs, shells and AA links.
const Art=preload("res://scripts/centipede_art.gd")
const Geometry=preload("res://scripts/ordered_canvas_geometry.gd")
const CAPACITY=1024
const PIECES=["tail","body","upper_leg","lower_leg"]
const UPPER_ROOT=Vector2(101,140)
const LOWER_ROOT=Vector2(92,115)
var upper_length=Vector2(1053,45).length()
var lower_length=Vector2(1368,250).length()
var upper_angle=Vector2(1053,45).angle()
var lower_angle=Vector2(1368,250).angle()
var enabled=OS.get_environment("RBPEW_ENABLE_CENTIPEDE_BODY_BATCH")!="0"
var canvas:CanvasItem
var material:ShaderMaterial
var instances:MultiMesh
var lines:Image
var line_texture:ImageTexture
var count=0
var line_count=0
var dirty=false
var instance_colors=PackedColorArray()
var instance_kinds=PackedColorArray()

func begin(owner:CanvasItem,segments:int,_zoom:float):
	count=0;line_count=0;canvas=owner
	if not enabled or segments>64 or segments*10+1>CAPACITY or not owner.has_meta(&"native_canvas_passthrough"):return owner
	if owner.material!=owner.get_meta(&"native_canvas_passthrough"):return owner
	if instances==null:initialize()
	return self

func initialize():
	Art.prepare();material=canvas.material
	for i in PIECES.size():
		var piece:AtlasTexture=Art.pieces[PIECES[i]]
		material.set_shader_parameter("body_region_%d"%i,Vector4(piece.region.position.x,piece.region.position.y,piece.region.size.x,piece.region.size.y))
		material.set_shader_parameter("body_size_%d"%i,piece.atlas.get_size())
	material.set_shader_parameter("body_shells",Art.pieces.body.atlas)
	material.set_shader_parameter("body_legs",Art.pieces.upper_leg.atlas)
	material.set_shader_parameter("body_tail",Art.pieces.tail.atlas)
	var local_rects=[Rect2(-14,-15,28,63),Rect2(-27,-27,54,54),Rect2(-UPPER_ROOT,Art.pieces.upper_leg.get_size()),Rect2(-LOWER_ROOT,Art.pieces.lower_leg.get_size())]
	for i in local_rects.size():
		var rect:Rect2=local_rects[i];material.set_shader_parameter("body_rect_%d"%i,Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	lines=Image.create(1,64,false,Image.FORMAT_RGBAF);lines.fill(Color.TRANSPARENT)
	line_texture=ImageTexture.create_from_image(lines);material.set_shader_parameter("body_line_data",line_texture)
	var points=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2(0,-1),Vector2(1,-1),Vector2(1,1),Vector2(0,1)])
	var uvs=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2(1,0),Vector2.ZERO,Vector2(0,1),Vector2(1,1),Vector2(1,1),Vector2(0,1)])
	var colors=PackedColorArray();colors.resize(8);colors.fill(Color.WHITE)
	var indices=PackedInt32Array([0,1,2,0,2,3,4,5,6,4,6,7])
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_custom_data=true;instances.use_colors=true;instances.mesh=mesh
	instances.instance_count=CAPACITY;instances.visible_instance_count=0
	instance_colors.resize(CAPACITY);instance_colors.fill(Color(-1,-1,-1,-1))
	instance_kinds.resize(CAPACITY);instance_kinds.fill(Color(-999,-999,-999,-999))
	instances.custom_aabb=AABB(Vector3(-10000,-10000,-1),Vector3(20000,20000,2))

func tail(at:Vector2,angle:float,scale_factor:float,head_only:bool):
	if head_only:at-=Vector2.from_angle(angle)*14*scale_factor
	append(Transform2D(angle+PI/2,Vector2.ONE*scale_factor,0,at),Color(0,0,-61,0))

func segment(at:Vector2,angle:float,scale_factor:float,phase:float,leg_poses:Array,tint:Color):
	for leg in (Art.Legs.resting(phase) if leg_poses.is_empty() else leg_poses):
		link(at,angle,scale_factor,leg.root,leg.knee,leg.side,true)
		link(at,angle,scale_factor,leg.knee,leg.foot,leg.side,false)
	append(Transform2D(angle,Vector2.ONE*scale_factor,0,at),Color(1,0,-61,0),tint)

func link(at:Vector2,angle:float,scale_factor:float,start:Vector2,end:Vector2,side:int,upper:bool):
	var pivot=at+start.rotated(angle)*scale_factor
	var factor=start.distance_to(end)/(upper_length if upper else lower_length)*scale_factor
	append(Transform2D(angle+(end-start).angle()-side*(upper_angle if upper else lower_angle),Vector2(factor,side*factor),0,pivot),Color(2 if upper else 3,0,-61,0))

func draw_line(a:Vector2,b:Vector2,ink:Color,width:float=1.0,_antialiased:bool=false):
	lines.set_pixel(0,line_count,Color(a.x,a.y,b.x,b.y));dirty=true
	append(Transform2D.IDENTITY,Color(-1,line_count,-61,width),ink);line_count+=1

func append(pose:Transform2D,kind:Color,ink:Color=Color.WHITE):
	if count==0:canvas.draw_multimesh(instances,null)
	instances.set_instance_transform_2d(count,pose)
	# Culling can omit the tail, a connector or a shell independently. Describe
	# the compacted slot itself instead of assuming ten commands per segment.
	if instance_kinds[count]!=kind:instances.set_instance_custom_data(count,kind);instance_kinds[count]=kind
	if instance_colors[count]!=ink:instances.set_instance_color(count,ink);instance_colors[count]=ink
	count+=1

func finish():
	if instances==null:return
	if dirty:line_texture.update(lines);dirty=false
	instances.visible_instance_count=count
