extends Node2D
## One ordered surface stream. Source buffers and per-layer equations are intact.
const CombatArt=preload("res://scripts/combat_art.gd")
var mesh:ArrayMesh
var retired:Array=[]
var generation=-1
var chunks:Array=[]
var detail_mesh:ArrayMesh
var clamp_copy:ImageTexture
var build_us=0
var builds=0
var vertex_count=0
func _init():
	var surface=ShaderMaterial.new();surface.shader=preload("res://shaders/cave_unified.gdshader");material=surface
	CombatArt.bind_shader(surface)
func toggle(terrain,enabled:bool):
	var changed=visible!=enabled
	visible=enabled
	for node in [terrain.shadow_strokes,terrain.caps,terrain.minerals,terrain.details]:
		RenderingServer.canvas_item_set_visible(node.get_canvas_item(),node.visible and not enabled)
		if changed and not enabled:node.queue_redraw()
func sync(terrain):
	toggle(terrain,true)
	if generation==terrain.geometry_generation and chunks==terrain.visible_chunks and detail_mesh==terrain.detail_batch.mesh:return
	var started=Time.get_ticks_usec()
	if clamp_copy==null:
		var ground=preload("res://scripts/charcoal_art.gd").texture("ground")
		clamp_copy=ImageTexture.create_from_image(ground.get_image())
		material.set_shader_parameter("rock_first",clamp_copy);material.set_shader_parameter("rock_repeat",ground)
		material.set_shader_parameter("ore_texture",terrain.mineral_texture)
	for name in ["hatch_ink","crack_ink","fracture_ink","chip_ink","edge_ink","rim_ink"]:material.set_shader_parameter(name,terrain.detail_batch.material.get_shader_parameter(name))
	var data={"vertices":PackedVector3Array(),"uvs":PackedVector2Array(),"colors":PackedColorArray()}
	for id in terrain.visible_chunks:append(data,terrain.meshes[id].strokes.shadow)
	var shadow_end=data.vertices.size()
	var first=-1
	for i in terrain.visible_chunks.size():
		var buffer=terrain.meshes[terrain.visible_chunks[i]].top_buffer
		if not buffer.vertices.is_empty():append(data,buffer);first=i;break
	var first_end=data.vertices.size()
	for i in range(first+1,terrain.visible_chunks.size()):append(data,terrain.meshes[terrain.visible_chunks[i]].top_buffer)
	var caps_end=data.vertices.size()
	for id in terrain.visible_chunks:append(data,terrain.meshes[id].ore_buffer)
	material.set_shader_parameter("layer_ends",Vector4i(shadow_end,first_end,caps_end,data.vertices.size()))
	material.set_shader_parameter("chip_range",terrain.detail_batch.fill_range+Vector2i.ONE*data.vertices.size())
	append(data,terrain.detail_batch.buffer)
	if mesh!=null:retired.append(mesh)
	mesh=null;vertex_count=data.vertices.size()
	if vertex_count>0:
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=data.vertices;arrays[Mesh.ARRAY_TEX_UV]=data.uvs;arrays[Mesh.ARRAY_COLOR]=data.colors
		mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	generation=terrain.geometry_generation;chunks=terrain.visible_chunks.duplicate();detail_mesh=terrain.detail_batch.mesh
	build_us=Time.get_ticks_usec()-started;builds+=1;queue_redraw()
func append(target:Dictionary,source:Dictionary):
	if source.is_empty() or source.vertices.is_empty():return
	target.vertices.append_array(source.vertices)
	if source.uvs.is_empty():
		var uv=PackedVector2Array();uv.resize(source.vertices.size());target.uvs.append_array(uv)
	else:target.uvs.append_array(source.uvs)
	if source.colors.is_empty():
		var white=PackedColorArray();white.resize(source.vertices.size());white.fill(Color.WHITE);target.colors.append_array(white)
	else:target.colors.append_array(source.colors)
func _draw():
	if mesh!=null:draw_mesh(mesh,null)
	retired.clear()
