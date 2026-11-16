extends RefCounted
## Compile the generated hostile sprite into the existing retained mesh stream.
var valid=true
var points=PackedVector2Array()
var colors=PackedColorArray()
var uvs=PackedVector2Array()
var indices=PackedInt32Array()
var source:Texture2D
var texture_rect_count=0
func draw_set_transform(at:Vector2,rotation:float=0.0,scale:Vector2=Vector2.ONE):
	if at!=Vector2.ZERO or rotation!=0.0 or scale!=Vector2.ONE:valid=false
func draw_texture_rect(texture:Texture2D,rect:Rect2,_tile:bool,tint:Color=Color.WHITE):
	var piece=texture as AtlasTexture
	if piece==null:valid=false;return
	texture_rect_count+=1
	var vertices=PackedVector2Array();var uv=PackedVector2Array()
	for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		vertices.append(rect.position+corner*rect.size);uv.append((piece.region.position+corner*piece.region.size)/piece.atlas.get_size())
	draw_polygon(vertices,PackedColorArray([tint]),uv,piece.atlas)
func draw_polygon(vertices:PackedVector2Array,ink:PackedColorArray,uv:PackedVector2Array,texture:Texture2D=null):
	if texture==null or (source!=null and source!=texture):valid=false;return
	source=texture;var first=points.size();points.append_array(vertices);uvs.append_array(uv)
	for i in vertices.size():colors.append(ink[0] if ink.size()==1 else ink[i])
	for i in range(1,vertices.size()-1):indices.append_array(PackedInt32Array([first,first+i,first+i+1]))
func make_mesh()->ArrayMesh:
	if not valid or points.is_empty():valid=false;return null
	var arrays=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_TEX_UV]=uvs;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);mesh.set_meta(&"generated_texture",source)
	mesh.set_meta(&"native_texture_rect",texture_rect_count==1 and points.size()==4 and indices.size()==6)
	return mesh
