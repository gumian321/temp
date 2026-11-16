extends RefCounted
const Math=preload("res://scripts/combat_math_accelerator.gd")
static var use_native_indices=OS.get_environment("RBPEW_LEGACY_NATIVE_RUN_INDICES")!="1"
## Concatenate adjacent indexed sprites only; every state/texture boundary flushes.
var rid=RID()
var texture:Texture2D
var points=PackedVector2Array()
var colors=PackedColorArray()
var uvs=PackedVector2Array()
var indices=PackedInt32Array()
var queued=false
var submissions=0
func begin(target:RID):
	reset();rid=target
func reset():
	points.clear();colors.clear();uvs.clear();indices.clear();texture=null;queued=false
func polygon(vertices:PackedVector2Array,ink:PackedColorArray,uv:PackedVector2Array,source:Texture2D)->bool:
	var triangles=Geometry2D.triangulate_polygon(vertices)
	if triangles.is_empty():return false
	return append(triangles,vertices,ink,uv,source)
func append(triangles:PackedInt32Array,vertices:PackedVector2Array,ink:PackedColorArray,uv:PackedVector2Array,source:Texture2D)->bool:
	if vertices.is_empty() or triangles.is_empty() or (ink.size()!=1 and ink.size()!=vertices.size()) or (not uv.is_empty() and uv.size()!=vertices.size()):return false
	if not points.is_empty() and source!=texture:flush()
	texture=source;var first=points.size()
	points.append_array(vertices)
	if ink.size()==1:
		var expanded=PackedColorArray();expanded.resize(vertices.size());expanded.fill(ink[0]);colors.append_array(expanded)
	else:colors.append_array(ink)
	if uv.is_empty():
		var empty=PackedVector2Array();empty.resize(vertices.size());uvs.append_array(empty)
	else:uvs.append_array(uv)
	var shifted=Math.compute(13,[triangles,first]) if use_native_indices and triangles.size()>=12 else []
	if shifted.size()==1:indices.append_array(shifted[0])
	else:
		for index in triangles:indices.append(first+index)
	if not queued:queued=true;call_deferred(&"flush")
	return true
func flush():
	if points.is_empty():queued=false;return
	RenderingServer.canvas_item_add_triangle_array(rid,indices,points,colors,uvs,PackedInt32Array(),PackedFloat32Array(),texture.get_rid() if texture!=null else RID())
	submissions+=1;reset()
