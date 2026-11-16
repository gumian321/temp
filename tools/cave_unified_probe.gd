extends Node2D
## Original terrain triangles, ordered together under equivalent shader branches.
var terrain
var mesh:ArrayMesh
var saved:Array=[]
var clamp_copy:ImageTexture
func setup(owner):
	terrain=owner;preload("res://scripts/game_ui.gd").protect(self)
	var surface=ShaderMaterial.new();surface.shader=preload("res://tools/cave_unified_probe.gdshader");material=surface
	var ground=preload("res://scripts/charcoal_art.gd").texture("ground")
	clamp_copy=ImageTexture.create_from_image(ground.get_image())
	surface.set_shader_parameter("rock_first",clamp_copy);surface.set_shader_parameter("rock_repeat",ground)
	surface.set_shader_parameter("ore_texture",terrain.mineral_texture)
	var names=["hatch_ink","crack_ink","fracture_ink","chip_ink","edge_ink","rim_ink"]
	for name in names:surface.set_shader_parameter(name,terrain.detail_batch.material.get_shader_parameter(name))
	var vertices=PackedVector3Array();var uvs=PackedVector2Array();var colors=PackedColorArray()
	append(terrain.shadow_strokes.mesh,0,vertices,uvs,colors)
	var shadow_end=vertices.size()
	append(terrain.surface_first_top,1,vertices,uvs,colors)
	var first_end=vertices.size()
	append(terrain.surface_meshes.get("top"),4,vertices,uvs,colors)
	var caps_end=vertices.size()
	append(terrain.surface_meshes.get("ore"),2,vertices,uvs,colors)
	surface.set_shader_parameter("layer_ends",Vector4i(shadow_end,first_end,caps_end,vertices.size()))
	append(terrain.detail_batch.mesh,3,vertices,uvs,colors)
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_COLOR]=colors
	mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for node in [terrain.shadow_strokes,terrain.caps,terrain.minerals,terrain.details]:saved.append([node,node.visible]);node.visible=false
	queue_redraw()
func append(source:ArrayMesh,mode:int,vertices:PackedVector3Array,uvs:PackedVector2Array,colors:PackedColorArray):
	if source==null:return
	var arrays=source.surface_get_arrays(0)
	vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
	if arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
	else:
		for i in arrays[Mesh.ARRAY_VERTEX].size():uvs.append(Vector2.ZERO)
	if arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
		colors.append_array(arrays[Mesh.ARRAY_COLOR])
	else:
		var white=PackedColorArray();white.resize(arrays[Mesh.ARRAY_VERTEX].size());white.fill(Color.WHITE);colors.append_array(white)
func _draw():
	if mesh!=null:draw_mesh(mesh,null)
func detach():
	for entry in saved:entry[0].visible=entry[1]
	queue_free()
