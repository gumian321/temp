extends Node2D
## Original stroke vertices and chip triangles, in their existing painter order.
const CombatArt=preload("res://scripts/combat_art.gd")
const KEYS=["hatches","cracks","fractures","chips","edges","rim"]
const UNIFORMS=["hatch_ink","crack_ink","fracture_ink","chip_ink","edge_ink","rim_ink"]
var mesh:ArrayMesh
var signature:Array=[]
var retired:Array=[]
var buffer:Dictionary={}
var fill_range=Vector2i.ZERO
func _init():
	var surface=ShaderMaterial.new();surface.shader=preload("res://shaders/cave_detail_batch.gdshader");material=surface;CombatArt.bind_shader(surface)
func sync(terrain):
	var current:Array=[]
	for key in KEYS:current.append(terrain.detail_strokes[key].mesh)
	current.append(terrain.chip_mesh)
	if current==signature:return
	signature=current
	for i in KEYS.size():material.set_shader_parameter(UNIFORMS[i],terrain.detail_strokes[KEYS[i]].material.get_shader_parameter("ink_color"))
	var vertices=PackedVector3Array();var uvs=PackedVector2Array();var colors=PackedColorArray()
	fill_range=Vector2i.ZERO
	for kind in KEYS.size():
		# The opaque chip fills originally precede the chip outline stream.
		if kind==3 and terrain.chip_mesh!=null:
			var fill:Dictionary=terrain.chip_arrays
			if not fill.is_empty() and not fill.vertices.is_empty():
				fill_range.x=vertices.size()
				vertices.append_array(fill.vertices);colors.append_array(fill.colors)
				uvs.append_array(fill.uvs);fill_range.y=vertices.size()
		var stroke_node=terrain.detail_strokes[KEYS[kind]]
		if stroke_node.mesh==null:continue
		var cached:Dictionary=stroke_node.cached_arrays
		if cached.is_empty() or cached.vertices.is_empty():continue
		vertices.append_array(cached.vertices);uvs.append_array(cached.uvs);colors.append_array(cached.colors)
	if mesh!=null:retired.append(mesh)
	mesh=null
	buffer={"vertices":vertices,"uvs":uvs,"colors":colors}
	material.set_shader_parameter("chip_range",fill_range)
	if not vertices.is_empty():
		var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=colors
		mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	queue_redraw()
func _draw():
	if mesh!=null:draw_mesh(mesh,null)
	retired.clear()
