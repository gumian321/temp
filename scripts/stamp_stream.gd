extends RefCounted
## Ordered instances of the identical CPU-computed quad vertices/UVs/colors.
## No cutout, particle, texture or animation step is removed.
const Art=preload("res://scripts/combat_art.gd")
const MAX_STAMPS=4096
const MAX_IDLE_GROUPS=512
const IDLE_FRAMES=120
const NativeMath=preload("res://scripts/combat_math_accelerator.gd")
var use_native_payload=OS.get_environment("RBPEW_LEGACY_NATIVE_STAMP_PAYLOAD")!="1"
var payload_commands:Array=[]
var frame_id=0
var data:Image
var texture:ImageTexture
var groups:Dictionary={}
var active:Dictionary={}
var runs:Dictionary={}
var meshes:Array[ArrayMesh]=[]
var count=0
var dirty=false
func setup(materials:Dictionary):
	data=Image.create(5,MAX_STAMPS,false,Image.FORMAT_RGBAF)
	texture=ImageTexture.create_from_image(data)
	for material in materials.values():material.set_shader_parameter("stamp_data",texture)
	meshes=[make_mesh(false),make_mesh(true)]
func make_mesh(skill:bool)->ArrayMesh:
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3(1,1,0),Vector3(0,1,0)])
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(Art.QUAD_INDICES) if skill else Art.polygon_quad_indices
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
func begin_frame():
	payload_commands.clear()
	frame_id+=1
	count=0;active.clear();runs.clear()
	for group in groups.values():group.count=0;group.slots.clear()
func interrupt(painter):
	active.erase(painter.batch.rid);painter.sprite_open=false
func grow(group:Dictionary,capacity:int):
	group.instances.instance_count=capacity
	for i in capacity:group.instances.set_instance_transform_2d(i,Transform2D.IDENTITY)
	for i in group.slots.size():group.instances.set_instance_custom_data(i,Color(group.slots[i],0,-80,0))
	group.capacity=capacity
func enqueue(painter,key:String,piece:AtlasTexture,at:Vector2,extent:Vector2,angle:float,tint:Color,visible_width:float)->bool:
	if count>=MAX_STAMPS or painter.current_transform!=Transform2D.IDENTITY:return false
	var channel:RID=painter.batch.rid
	var skill=key.begins_with("skill_") or key=="sonic_wave"
	var atlas:Texture2D=piece.atlas
	var group:Dictionary=active.get(channel,{})
	if group.is_empty() or group.atlas!=atlas or group.skill!=skill:
		var run=int(runs.get(channel,0));runs[channel]=run+1
		var token=[channel,run,atlas.get_rid(),skill]
		if not groups.has(token):
			var instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_custom_data=true
			instances.mesh=meshes[1 if skill else 0]
			group={"instances":instances,"atlas":atlas,"skill":skill,"count":0,"visible":0,"capacity":0,"slots":[],"last_used":frame_id}
			grow(group,16);groups[token]=group
		else:group=groups[token]
		active[channel]=group
		group.instances.custom_aabb=AABB(Vector3(-100000,-100000,0),Vector3(200000,200000,1))
		painter.draw_multimesh(group.instances,atlas,false,true)
	if group.count>=group.capacity:grow(group,mini(MAX_STAMPS,int(group.capacity)*2))
	group.last_used=frame_id
	if not Art.stamp_uvs.has(key):
		var size=atlas.get_size()
		Art.stamp_uvs[key]=PackedVector2Array([piece.region.position/size,(piece.region.position+Vector2.RIGHT*piece.region.size)/size,(piece.region.position+piece.region.size)/size,(piece.region.position+Vector2.DOWN*piece.region.size)/size])
	var uv:PackedVector2Array=Art.stamp_uvs[key]
	var uv1=uv[1];var uv2=uv[2]
	if visible_width!=1.0:
		uv1=(piece.region.position+Vector2(visible_width,0)*piece.region.size)/atlas.get_size()
		uv2=(piece.region.position+Vector2(visible_width,1)*piece.region.size)/atlas.get_size()
	var command=[count,at,extent,angle,tint,visible_width,PackedVector2Array([uv[0],uv1,uv2,uv[3]])]
	if use_native_payload and NativeMath.ready():payload_commands.append(command)
	else:write_payload(command)
	group.instances.set_instance_custom_data(group.count,Color(count,0,-80,0))
	group.slots.append(count);group.count+=1;count+=1;dirty=true
	painter.sprite_open=true
	return true
func end_frame():
	if not payload_commands.is_empty():
		var baked=NativeMath.compute(5,[data,payload_commands])
		if baked.size()!=1:
			for command in payload_commands:write_payload(command)
		payload_commands.clear()
	if dirty:texture.update(data);dirty=false
	var idle:Array=[]
	for token in groups:
		var group:Dictionary=groups[token]
		if group.count!=group.visible:group.instances.visible_instance_count=group.count;group.visible=group.count
		if group.count==0:idle.append(token)
	# Evict only invisible, unused resources; every submitted stamp remains.
	var idle_left=idle.size()
	for token in idle:
		if frame_id-int(groups[token].last_used)>IDLE_FRAMES or idle_left>MAX_IDLE_GROUPS:
			groups.erase(token);idle_left-=1
func write_payload(command:Array):
	var slot:int=command[0];var at:Vector2=command[1];var extent:Vector2=command[2];var angle:float=command[3];var tint:Color=command[4];var visible_width:float=command[5];var uv:PackedVector2Array=command[6]
	var right=visible_width-.5
	var p0=at+(Vector2(-.5,-.5)*extent).rotated(angle)
	var p1=at+(Vector2(right,-.5)*extent).rotated(angle)
	var p2=at+(Vector2(right,.5)*extent).rotated(angle)
	var p3=at+(Vector2(-.5,.5)*extent).rotated(angle)
	data.set_pixel(0,slot,Color(p0.x,p0.y,p1.x,p1.y))
	data.set_pixel(1,slot,Color(p2.x,p2.y,p3.x,p3.y))
	data.set_pixel(2,slot,Color(uv[0].x,uv[0].y,uv[1].x,uv[1].y))
	data.set_pixel(3,slot,Color(uv[2].x,uv[2].y,uv[3].x,uv[3].y))
	data.set_pixel(4,slot,tint)
func dispose():
	groups.clear();active.clear();meshes.clear();texture=null;data=null
