extends RefCounted
## One retained boss-pointer template, with unchanged native triangle order.
## The command-local basis rotates it without changing the caller's draw state.
const Geometry=preload("res://scripts/ordered_canvas_geometry.gd")
static var template:ArrayMesh
static var builds=0
static func screen_bounds(at:Vector2,direction:Vector2)->Rect2:
	var bounds=mesh_for().get_aabb()
	var pose=Transform2D(direction,-direction.orthogonal(),at)
	var low=Vector2(bounds.position.x,bounds.position.y);var high=Vector2(bounds.end.x,bounds.end.y)
	var rect=Rect2(pose*low,Vector2.ZERO)
	for point in [Vector2(high.x,low.y),high,Vector2(low.x,high.y)]:rect=rect.expand(pose*point)
	return rect.grow(1.0)
static func paint_many(canvas:CanvasItem,poses:Array):
	if poses.is_empty():return
	var instances:MultiMesh=canvas.get_meta(&"pointer_instances") if canvas.has_meta(&"pointer_instances") else null
	if instances==null:
		instances=MultiMesh.new();instances.transform_format=MultiMesh.TRANSFORM_2D;instances.mesh=mesh_for();instances.instance_count=4
		canvas.set_meta(&"pointer_instances",instances)
	for i in poses.size():
		var pose:Dictionary=poses[i]
		instances.set_instance_transform_2d(i,Transform2D(pose.direction,-Vector2(pose.direction).orthogonal(),pose.point))
	instances.visible_instance_count=poses.size()
	canvas.draw_multimesh(instances,null)
static func mesh_for()->ArrayMesh:
	if template!=null:return template
	var at=Vector2.ZERO;var direction=Vector2.RIGHT;var side=direction.orthogonal()
	var tip=at+direction*12;var base=at-direction*14
	var outline=PackedVector2Array([tip,base+side*9,base+direction*6,base-side*9,tip])
	var geometry=Geometry.new()
	geometry.polygon(outline,Color("121212"))
	geometry.polyline(outline,Color("d7d3c3"),1.4)
	geometry.aa_line(base+direction*8,tip-direction*3,Color("ff387c"),2.0)
	var gem=base-direction*12
	geometry.polygon(PackedVector2Array([gem+direction*6,gem+side*4,gem-direction*6,gem-side*4]),Color("ff387c"))
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=geometry.points;arrays[Mesh.ARRAY_COLOR]=geometry.colors;arrays[Mesh.ARRAY_INDEX]=geometry.indices
	template=ArrayMesh.new();template.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	builds+=1
	return template
static func paint(canvas:CanvasItem,at:Vector2,direction:Vector2):
	# This single static reference owns the mesh for all recorded canvas RIDs.
	canvas.draw_mesh(mesh_for(),null,Transform2D(direction,-direction.orthogonal(),at))
