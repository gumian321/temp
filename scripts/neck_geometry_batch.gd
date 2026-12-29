extends RefCounted
## Original nine curve points and AA topology, submitted as ordered instances.
const CombatArt=preload("res://scripts/combat_art.gd")
const Geometry=preload("res://scripts/ordered_canvas_geometry.gd")
const Ink=preload("res://scripts/blue_ink.gd")
const CAPACITY=128
var material:ShaderMaterial
var data:Image
var texture:ImageTexture
var instances:MultiMesh
var count=0
var enabled=OS.get_environment("RBPEW_ENABLE_NECK_GEOMETRY_BATCH")!="0" and OS.get_environment("RBPEW_LEGACY_NECK_GEOMETRY_BATCH")!="1"
func _init():
	data=Image.create(16,CAPACITY,false,Image.FORMAT_RGBAF);data.fill(Color.TRANSPARENT)
	texture=ImageTexture.create_from_image(data)
	material=ShaderMaterial.new();material.shader=preload("res://shaders/neck_geometry_batch.gdshader")
	material.set_shader_parameter("neck_data",texture)
	CombatArt.bind_shader(material)
	instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.use_custom_data=true
	instances.instance_count=CAPACITY;instances.visible_instance_count=0
	for i in CAPACITY:
		instances.set_instance_transform_2d(i,Transform2D.IDENTITY)
		instances.set_instance_custom_data(i,Color(i,0,-43,0))
	instances.custom_aabb=AABB(Vector3(-10000,-10000,-1),Vector3(20000,20000,2))
func begin(canvas,allow:bool=true):
	count=0;instances.visible_instance_count=0
	if instances.mesh==null:instances.mesh=make_mesh(1.0)
	if enabled and allow and (canvas.material==null or canvas.material==material):
		canvas.material=material;canvas.set_meta(&"native_canvas_passthrough",material)
	elif canvas.material==material:
		canvas.material=null;canvas.remove_meta(&"native_canvas_passthrough")
func paint(canvas,anchor:Vector2,tip:Vector2,radius:float,zoom:float,alpha:float)->bool:
	if not enabled or canvas.material!=material or radius<.5 or not is_finite(radius) or not is_finite(zoom) or not anchor.is_finite() or not tip.is_finite():return false
	if count>=CAPACITY:return false
	if not append(anchor,tip,radius,zoom,alpha):return false
	if count==1:canvas.draw_multimesh(instances,null)
	return true
func append(anchor:Vector2,tip:Vector2,radius:float,zoom:float,alpha:float):
	if count>=CAPACITY:return false
	var bend=(tip-anchor).orthogonal().normalized()*minf(5.0*zoom,anchor.distance_to(tip)*.22)
	for step in 9:
		var t=float(step)/8.0
		var point=anchor.lerp(tip,t)+bend*sin(t*PI)
		data.set_pixel(step,count,Color(point.x,point.y,0,0))
	data.set_pixel(9,count,Color(anchor.x,anchor.y,radius,zoom))
	data.set_pixel(10,count,Color(alpha*.7,alpha*.8,alpha,0))
	count+=1;return true
func finish():
	if count>0:texture.update(data)
	if instances.visible_instance_count!=count:instances.visible_instance_count=count
static func strip(points:PackedVector2Array,uvs:PackedVector2Array,vertices:PackedVector2Array,tex:PackedVector2Array,indices:PackedInt32Array):
	var base=vertices.size();vertices.append_array(points);tex.append_array(uvs)
	for i in range(2,points.size()):
		if i%2==0:indices.append_array(PackedInt32Array([base+i-2,base+i-1,base+i]))
		else:indices.append_array(PackedInt32Array([base+i-1,base+i-2,base+i]))
static func make_mesh(_zoom:float)->ArrayMesh:
	# A generated shadow quad and a UV strip through the nine live anchors.
	var vertices=PackedVector2Array();var tex=PackedVector2Array();var indices=PackedInt32Array([0,1,2,0,2,3])
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:vertices.append(uv*2-Vector2.ONE);tex.append(uv)
	for i in 9:
		for bank in [0,1]:vertices.append(Vector2(i,bank*2-1));tex.append(Vector2(float(i)/8,2+bank))
		if i>0:
			var first=4+(i-1)*2;indices.append_array(PackedInt32Array([first,first+1,first+2,first+1,first+3,first+2]))
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=tex;arrays[Mesh.ARRAY_INDEX]=indices
	var result=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return result
