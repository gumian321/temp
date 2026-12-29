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
			var fill=terrain.chip_mesh.surface_get_arrays(0)
			fill_range.x=vertices.size()
			vertices.append_array(fill[Mesh.ARRAY_VERTEX]);colors.append_array(fill[Mesh.ARRAY_COLOR])
			uvs.append_array(fill[Mesh.ARRAY_TEX_UV]);fill_range.y=vertices.size()
		var stroke: ArrayMesh=current[kind]
		if stroke==null:continue
		var arrays=stroke.surface_get_arrays(0)
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX]);uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		var encoded:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		for color in encoded:color.b=float(kind)/255.0;colors.append(color)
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
