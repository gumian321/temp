extends RefCounted
## Ordered organs share untouched source atlas layers and the original 81 UVs.
const CAPACITY=256
const WIDTH=96
const SOURCES=["res://assets/ui_overhaul/armaments_atlas_a.png","res://assets/ui_overhaul/armaments_atlas_b.png","res://assets/ui_overhaul/armaments_atlas_c.png"]
var attempted=false
var available=false
var data:Image
var payload:ImageTexture
var material:ShaderMaterial
var mesh:ArrayMesh
var groups:Dictionary={}
var active:Dictionary={}
var serials:Dictionary={}
var uv_tables:Dictionary={}
var previous:Dictionary={}
var count=0
var dirty=false

func initialize()->bool:
	if attempted:return available
	attempted=true
	data=Image.create(WIDTH,CAPACITY,false,Image.FORMAT_RGBAF);data.fill(Color.TRANSPARENT)
	payload=ImageTexture.create_from_image(data)
	material=ShaderMaterial.new();material.shader=preload("res://shaders/soft_organ_instance_batch.gdshader")
	material.set_shader_parameter("organ_data",payload)
	for i in SOURCES.size():material.set_shader_parameter("organ_image_%d"%i,load(SOURCES[i]))
	var points=PackedVector3Array();var uv=PackedVector2Array();var indices=PackedInt32Array()
	for y in 9:
		for x in 9:points.append(Vector3(float(x)/8-.5,float(y)/8-.5,0));uv.append(Vector2(y*9+x,0))
	for y in 8:
		for x in 8:
			var a=y*9+x;var b=a+9;indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	available=true;return true

func begin_frame():
	count=0;active.clear();serials.clear()
	for group in groups.values():group.count=0

func interrupt(canvas):
	var parent=canvas.get_canvas_item();active.erase(parent);serials[parent]=int(serials.get(parent,0))+1

func supports(source:Texture2D)->bool:
	return count<CAPACITY and source.resource_path in SOURCES and initialize()

func enqueue(canvas,item:Dictionary,source:Texture2D,layout:ArrayMesh,order:int)->bool:
	var layer=SOURCES.find(source.resource_path)
	if layer<0 or count>=CAPACITY or not initialize():interrupt(canvas);return false
	var parent=canvas.get_canvas_item()
	if not active.has(parent):
		var key=[parent,int(serials.get(parent,0))]
		if not groups.has(key):
			var mm=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_2D;mm.use_custom_data=true;mm.mesh=mesh
			mm.instance_count=CAPACITY;mm.visible_instance_count=0
			var rid=RenderingServer.canvas_item_create();RenderingServer.canvas_item_set_parent(rid,parent)
			RenderingServer.canvas_item_set_material(rid,material.get_rid());RenderingServer.canvas_item_add_multimesh(rid,mm.get_rid())
			groups[key]={"rid":rid,"mm":mm,"count":0,"visible":false,"order":-1}
		active[parent]=groups[key]
		var selected:Dictionary=active[parent]
		if selected.order!=order:RenderingServer.canvas_item_set_draw_index(selected.rid,order);selected.order=order
	var group:Dictionary=active[parent]
	var params:Dictionary=item.parameters
	var extent:Vector2=params.extent;var pose:Vector4=params.pose;var traction:Vector3=params.traction
	var values=[Color(extent.x,extent.y,float(params.family),float(layer)),Color(pose.x,pose.y,pose.z,pose.w),Color(traction.x,traction.y,traction.z,0),item.tint]
	var old:Dictionary=previous.get(count,{})
	if old.get("values")!=values:
		for i in values.size():data.set_pixel(i,count,values[i])
		dirty=true
	if old.get("layout")!=layout:
		if not uv_tables.has(layout):uv_tables[layout]=layout.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var uvs:PackedVector2Array=uv_tables[layout]
		for i in uvs.size():data.set_pixel(8+i,count,Color(uvs[i].x,uvs[i].y,0,0))
		dirty=true
	previous[count]={"values":values,"layout":layout}
	var mm:MultiMesh=group.mm
	mm.set_instance_transform_2d(group.count,item.transform)
	mm.set_instance_custom_data(group.count,Color(count,0,0,0))
	var radius=maxf(extent.x,extent.y)*2
	var bounds=Rect2(Vector2(item.transform.origin)-Vector2.ONE*radius,Vector2.ONE*radius*2)
	group.bounds=bounds if group.count==0 else Rect2(group.bounds).merge(bounds)
	group.count+=1;count+=1
	return true

func finish():
	if dirty:payload.update(data);dirty=false
	var unused=0;var retired:Array=[]
	for key in groups:
		var group:Dictionary=groups[key]
		group.mm.visible_instance_count=group.count
		var show=group.count>0
		if show:group.mm.custom_aabb=AABB(Vector3(group.bounds.position.x,group.bounds.position.y,-1),Vector3(group.bounds.size.x,group.bounds.size.y,2))
		if show!=group.visible:RenderingServer.canvas_item_set_visible(group.rid,show);group.visible=show
		if not show:
			unused+=1
			if unused>16:RenderingServer.free_rid(group.rid);retired.append(key)
	for key in retired:groups.erase(key)
	var used:Dictionary={}
	for i in count:used[previous[i].layout]=true
	for layout in uv_tables.keys():
		if not used.has(layout):uv_tables.erase(layout)
	for i in previous.keys():
		if i>=count:previous.erase(i)

func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		for group in groups.values():RenderingServer.free_rid(group.rid)
