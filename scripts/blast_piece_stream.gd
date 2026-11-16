extends RefCounted
## Keep every original burst cutout and CPU pose; reuse static topology on GPU.
const MAX_PIECES=4096
const PIECES_PER_BURST=64
var data:Image
var texture:ImageTexture
var mesh:ArrayMesh
var keys:Dictionary={}
var groups:Array=[]
var used_groups=0
var count=0
var dirty=false
func setup(materials:Dictionary):
	data=Image.create(3,MAX_PIECES,false,Image.FORMAT_RGBAF);texture=ImageTexture.create_from_image(data)
	for material in materials.values():material.set_shader_parameter("blast_piece_data",texture)
func make_mesh(pieces:Dictionary):
	var points=PackedVector3Array();var uv=PackedVector2Array();var indices=PackedInt32Array()
	for key in pieces:
		var kind=keys.size();keys[key]=kind
		var piece:Array=pieces[key];var first=points.size()
		for i in piece[0].size():
			var point:Vector2=piece[0][i];points.append(Vector3(point.x,point.y,0))
			var at:Vector2=piece[2][i];uv.append(Vector2(at.x,at.y+kind*2))
		for index in piece[1]:indices.append(first+index)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
func begin_frame():
	used_groups=0;count=0
	for group in groups:group.count=0
func begin_burst(pieces:Dictionary)->Dictionary:
	# An overflow retains the complete old CPU path for the whole burst.
	if count+PIECES_PER_BURST>MAX_PIECES:return {}
	if mesh==null:make_mesh(pieces)
	if used_groups>=groups.size():
		var instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_custom_data=true;instances.mesh=mesh
		instances.instance_count=PIECES_PER_BURST;instances.visible_instance_count=0
		for i in PIECES_PER_BURST:instances.set_instance_transform_2d(i,Transform2D.IDENTITY)
		instances.custom_aabb=AABB(Vector3(-100000,-100000,0),Vector3(200000,200000,1))
		groups.append({"instances":instances,"count":0,"visible":0})
	var group:Dictionary=groups[used_groups];used_groups+=1
	return {"stream":self,"group":group}
func place(group:Dictionary,key:String,at:Vector2,extent:Vector2,angle:float,tint:Color):
	var pose=Transform2D(angle,extent,0.0,at)
	data.set_pixel(0,count,Color(pose.x.x,pose.x.y,pose.y.x,pose.y.y))
	data.set_pixel(1,count,Color(at.x,at.y,keys[key],0))
	data.set_pixel(2,count,tint)
	group.instances.set_instance_custom_data(group.count,Color(count,0,-82,0))
	group.count+=1;count+=1;dirty=true
func end_frame():
	if dirty:texture.update(data);dirty=false
	for group in groups:
		if group.count!=group.visible:group.instances.visible_instance_count=group.count;group.visible=group.count
func dispose():
	groups.clear();mesh=null;data=null;texture=null
