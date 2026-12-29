extends RefCounted
## 雷枝冠。以原图 389 × 244 上的骨节为基准，固定铆箍，三段主干带两对分叉。
## 每根枝条有独立的基节和梢节。外生晶体和放电点从同一副骨架取坐标。
const Sway = preload("res://scripts/reboot/hunt/hunt_sway.gd")
const SIZE := Vector2(389,244)
const PIN := Vector2(42,163)
const PARENT := [-1,0,1,2,2,4,2,6,3,8,3,10]
const HINGE := [PIN,Vector2(95,169),Vector2(142,155),Vector2(205,132),
	Vector2(163,112),Vector2(165,65),Vector2(161,177),Vector2(175,206),
	Vector2(301,116),Vector2(315,78),Vector2(301,116),Vector2(331,146)]
const TIPS := [Vector2(232,7),Vector2(198,237),Vector2(364,49),Vector2(382,139)]
# 沿原画的空隙布置切线。各条带共享顶点，枢轴两侧混合权重，枝杈弯曲时刻线不脱节。
const COLS := [0,66,78,97,115,132,143,156,167,181,192,203,216,240,253,266,280,294,305,319,337,359,375,389]
const ROWS := [0,33,58,76,92,104,111,121,129,145,157,168,174,180,195,210,224,244]
static var rest := PackedVector2Array()
static var uv := PackedVector2Array()
static var indices := PackedInt32Array()
static var weights := PackedVector3Array()
var joints: Array[Transform2D] = []
var vertices := PackedVector2Array()
var ends := PackedVector2Array()
var mount := Transform2D.IDENTITY

# (父骨，子骨，子骨权重)。近枝下侧的尖梢与远枝上侧的尖梢各自绕开主干。
static func skin(q: Vector2) -> Vector3:
	var x := q.x
	var y := q.y
	if x>240:
		var fork := clampf((x-275+absf(y-116)*0.19)/33,0,1)
		if y<115:
			if x>=305: return Vector3(8,9,smoothstep(305,352,x))
			return Vector3(3,8,fork)
		if x>=305: return Vector3(10,11,smoothstep(305,357,x))
		return Vector3(3,10,fork)
	if y>=180 and x>=156:
		if x>=181: return Vector3(6,7,smoothstep(186,228,y))
		return Vector3(2,6,clampf((x-148)/29.0,0,1))
	var back_tip := x>=132 and (y<=76 or x<=192 and y<=92)
	var back_joint := x>=143 and x<=192 and y<=121
	if back_tip or back_joint:
		if y<=92: return Vector3(4,5,1.0-smoothstep(38,92,y))
		return Vector3(2,4,1.0-smoothstep(87,127,y))
	var shaft := x+18*smoothstep(80,125,x)*(1.0-smoothstep(99,167,y))
	if shaft<=115: return Vector3(0,1,clampf((shaft-77)/38,0,1))
	if shaft<=163: return Vector3(1,2,clampf((shaft-115)/41,0,1))
	return Vector3(2,3,smoothstep(181,238,x))

static func build(sprite: AtlasTexture):
	if not rest.is_empty(): return
	var cols := COLS.size()
	for j in ROWS.size():
		for i in cols:
			var q := Vector2(COLS[i],ROWS[j])
			rest.append(q)
			uv.append((sprite.region.position+q/SIZE*sprite.region.size)/sprite.atlas.get_size())
			weights.append(skin(q))
			if not i or not j: continue
			# 去掉四个尖端之间的全透明区域，枝条折回时不会跨过空隙互相牵扯。
			if (q.x<=132 and q.y<=92) or (q.x>=216 and q.y>=195): continue
			if (q.x>=253 and q.y<=33) or (q.x>=319 and q.y==121): continue
			if q.x>=181 and q.y==180 and q.x<=240: continue
			if (q.x>=216 and q.x<=266 and q.y in [76.0,92.0]): continue
			var k := rest.size()-1
			indices.append_array(PackedInt32Array([k-cols-1,k-cols,k,k-cols-1,k,k-1]))

func _bone(i: int, angle: float):
	var parent: Transform2D=joints[PARENT[i]]
	var pin: Vector2=HINGE[i]
	var axes := parent.rotated_local(angle)
	axes.origin=parent*pin-axes.basis_xform(pin)
	joints[i]=axes

func pose(sway: Sway, at: Vector2, d: float, width: float, side: float, charge: float, kick: float, flex := 1.0):
	if joints.is_empty():
		joints.resize(PARENT.size())
		ends.resize(4)
	var scale := width/SIZE.x
	mount=Transform2D(d,Vector2(scale,-scale*side),0,at).translated_local(-PIN)
	joints[0]=mount
	var t := sway.stamp
	var id := 20 if side<0 else 40
	var phase := 1.75*side
	var wind := clampf(0.22*sway.drag+side*0.41*sway.bend,-0.43,0.53)*flex
	var loose := (1.0-0.59*charge)*flex
	for i in range(1,4):
		var wave := Sway.drift(t*2.27-0.60*i,phase+0.16*i)
		var target := 0.205*loose*wave-wind*(0.67-0.112*i)+0.11*charge-0.24*kick
		_bone(i,sway.spring(id+i,target,17.0-1.9*i+6*charge,0.57))
	for j in 4:
		var base := 4+j*2
		var split := -1.0 if j%2==0 else 1.0
		var clock := t*(2.71+0.17*j)-0.49*j
		var shift := phase+1.92*j
		var fan := split*(0.16*charge-0.29*kick)
		var first := fan+0.26*loose*Sway.drift(clock,shift)-wind*0.32
		var last := fan*0.58+0.32*loose*Sway.drift(clock-0.87,shift+0.28)-wind*0.23
		_bone(base,0.39*tanh(sway.spring(id+base,first,14.1+0.37*j,0.54)/0.39))
		_bone(base+1,sway.spring(id+base+1,last,10.8+0.34*j,0.49))
		ends[j]=joints[base+1]*TIPS[j]

func _vertex(q: Vector2, blend: Vector3) -> Vector2:
	var p := joints[int(blend.x)]*q
	if blend.z<=0.001: return p
	return p.lerp(joints[int(blend.y)]*q,blend.z)

func socket(x: float,y: float) -> Transform2D:
	var q := PIN+Vector2(x,-y)*(SIZE.x*0.01)
	var blend := skin(q)
	var facing := joints[int(blend.x)].x.lerp(joints[int(blend.y)].x,blend.z)
	return Transform2D(facing.angle(),_vertex(q,blend))

func paint(canvas: CanvasItem, sprite: AtlasTexture, tint := Color.WHITE):
	build(sprite)
	if vertices.size()!=rest.size(): vertices.resize(rest.size())
	for i in rest.size(): vertices[i]=_vertex(rest[i],weights[i])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,vertices,PackedColorArray([tint]),uv,
		PackedInt32Array(),PackedFloat32Array(),sprite.atlas.get_rid())
