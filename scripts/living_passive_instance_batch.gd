extends RefCounted
## Stable per-mode slot ranges preserve the six original transparent layers.
const Art=preload("res://scripts/combat_art.gd")
const KEYS=["membrane","armor_fragment","root","electric","speed_trail","ring"]
var offsets:Array=[]
var previous:Array=[0,0,0,0,0,0]
var instances:MultiMesh
var material:ShaderMaterial
var old_mm:MultiMesh
var old_material:Material
var node:MultiMeshInstance2D
var active=false
var viewport_size=Vector2(-1,-1)
var simulation_time=-INF
func setup(nodes:Array,limits:Array):
	node=nodes[0];old_mm=node.multimesh;old_material=node.material
	var capacity=0
	for limit in limits:offsets.append(capacity);capacity+=limit
	instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_colors=true;instances.use_custom_data=true;instances.mesh=old_mm.mesh;instances.instance_count=capacity;instances.visible_instance_count=0
	var collapsed=Transform2D(Vector2.ZERO,Vector2.ZERO,Vector2.ZERO)
	for i in capacity:instances.set_instance_transform_2d(i,collapsed)
	var data=Image.create(2,6,false,Image.FORMAT_RGBAF)
	for i in KEYS.size():
		var region=Art.region(KEYS[i]);data.set_pixel(0,i,Color(region.x,region.y,region.z,region.w))
		data.set_pixel(1,i,Color(0 if Art.texture(KEYS[i]).atlas==Art.SHEETS.combat_fx else 1,0,0,0))
	material=ShaderMaterial.new();material.shader=preload("res://shaders/living_passive_combined.gdshader")
	material.set_shader_parameter("rect_data",ImageTexture.create_from_image(data));material.set_shader_parameter("combat_fx",Art.SHEETS.combat_fx);material.set_shader_parameter("combat_details",Art.SHEETS.world_details)
func enable(nodes:Array,value:bool):
	if active==value:return
	active=value
	node.multimesh=instances if value else old_mm;node.material=material if value else old_material
	for i in range(1,nodes.size()):nodes[i].visible=not value
func add(mode:int,index:int,at:Vector2,extent:Vector2,angle:float,state:Color,event:Color):
	var slot:int=offsets[mode]+index
	if mode>0:event.a=-float(mode)
	instances.set_instance_transform_2d(slot,Transform2D(angle,extent,0.0,at));instances.set_instance_color(slot,state);instances.set_instance_custom_data(slot,event)
func finish(counts:Array):
	var last=0;var collapsed=Transform2D(Vector2.ZERO,Vector2.ZERO,Vector2.ZERO)
	for mode in counts.size():
		for i in range(counts[mode],previous[mode]):instances.set_instance_transform_2d(offsets[mode]+i,collapsed)
		previous[mode]=counts[mode]
		if counts[mode]>0:last=offsets[mode]+counts[mode]
	instances.visible_instance_count=last
func uniforms(time:float,size:Vector2):
	if time!=simulation_time:material.set_shader_parameter("sim_time",time);simulation_time=time
	if size!=viewport_size:material.set_shader_parameter("viewport_size",size);viewport_size=size
