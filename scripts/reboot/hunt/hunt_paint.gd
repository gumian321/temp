extends RefCounted
## 同一套关节画笔供战场、背包、首猎和动效验证使用。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Cord = preload("res://scripts/reboot/hunt/hunt_cord.gd")
const Kit = preload("res://scripts/reboot/hunt/hunt_kit.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Atlas := {
	"anatomy":preload("res://assets/reboot/hunt/anatomy.webp"),
	"symbols":preload("res://assets/reboot/hunt/symbols.webp"),
	"grafts":preload("res://assets/reboot/hunt/grafts.webp"),
	"imago":preload("res://assets/reboot/hunt/imago.webp"),
	"deep":preload("res://assets/reboot/hunt/deep.webp"),
	"motion":preload("res://assets/reboot/hunt/motion.webp"),
	"deep_cards":preload("res://assets/reboot/hunt/deep_cards.webp"),
	"brood":preload("res://assets/reboot/hunt/brood.webp"),
	"cards":preload("res://assets/reboot/hunt/cards.webp"),
	"impacts":preload("res://assets/reboot/hunt/impacts.webp"),
	"strokes":preload("res://assets/reboot/hunt/strokes.webp")}
static var flake_shape := PackedVector2Array([Vector2(-0.67,-0.028),Vector2(0.06,-0.51),Vector2(0.46,-0.34),
	Vector2(0.26,0.34),Vector2(-0.15,0.53)])
const PART_FILTER := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
static var pigment := ShaderMaterial.new()
const SIDES := [-1.0,1.0]
const COAL := Color("#100e0d")
const IVORY := Color("#f2e5ce")
const GOLD := Color("#ffcf70")
static var crops := {}
var frame := Transform2D.IDENTITY
var g: CanvasItem
var kit: Kit
var cords := {}
var time := 0.0
var arms
var cent
var sample := false

static func _static_init():
	pigment.shader = preload("res://shaders/hunt_plates.gdshader")
	for key in Book.info.atlas:
		var r: Array = Book.info.atlas[key]
		var im := AtlasTexture.new()
		im.atlas = Atlas[r[0]]
		im.region = Rect2(r[1],r[2],r[3],r[4])
		im.filter_clip = true
		crops[key] = im

func use(canvas: CanvasItem, source, mat := Transform2D.IDENTITY):
	g = canvas
	kit = source.kit
	arms = source.arms
	cent = source.centipede
	time = source.elapsed
	frame = mat
	g.draw_set_transform_matrix(frame)

func finish():
	g.draw_set_transform(Vector2.ZERO)
	g = null

static func off(p: Vector2,a: float,x: float,y := 0.0) -> Vector2:
	return p+Vector2(x,y).rotated(a)

static func sat(x: float) -> float:
	return clampf(x,0,1)

static func gate(x: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,x)*(1.0-smoothstep(c,d,x))

func spr(id: String,p: Vector2,w: float,h := 0.0,a := 0.0,px := 0.5,py := 0.5,tint := Color.WHITE):
	if absf(w)<0.1 or tint.a<0.003: return
	var tex: AtlasTexture = crops[id]
	if h==0.0: h = w*tex.region.size.aspect()**-1
	if absf(h)<0.1: return
	var mat := Transform2D(a,Vector2(signf(w),signf(h)),0,p)
	g.draw_set_transform_matrix(frame*mat)
	var dim := Vector2(absf(w),absf(h))
	g.draw_texture_rect_region(tex.atlas,Rect2(-Vector2(px,py)*dim,dim),tex.region,tint)
	g.draw_set_transform_matrix(frame)

# 所有小关节的工作长度是 120，四周的透明出血不计入长度。铰轴位置见 hunt_grafts.cjs。
func graft(id: String, p: Vector2, a: float, length: float, thickness := 1.0, tint := Color.WHITE):
	if length<0.45 or absf(thickness)<0.01: return
	spr("g_"+id,p,length*1.20,length*thickness*(100.0/120.0),a,10.0/144.0,0.5,tint)

func glow(at: Vector2,r: float,col: Color,alpha := 0.55):
	spr("spot",at,r*2.26,r*2.26,0.0,0.5,0.5,Color(col,0.72*alpha))

func shade(p: Vector2,w: float,h: float,a := 0.0,alpha := 0.76):
	spr("spot",p+Vector2(3,6),2.0*w,2.0*h,a,0.5,0.5,Color("#030503",alpha))

func limb(id: String,p: Vector2,q: Vector2,s := 1.0,width := 1.0,col := Color.WHITE):
	var length := p.distance_to(q)
	if length<1.0: return
	var end := Vector2(200,8)
	var start := Vector2(46,86)
	match id:
		"coxa": end = Vector2(228,8)
		"tibia":
			start = Vector2(32,54)
			end = Vector2(259,68)
		"femur":
			start = Vector2(34,59)
			end = Vector2(236,10)
		"shin":
			start = Vector2(24,35)
			end = Vector2(243,38)
		"claw":
			start = Vector2(24,40)
			end = Vector2(222,85)
	end.y *= s*width
	var dim: Vector2 = crops[id].region.size
	var k := length/end.length()
	spr(id,p,dim.x*k,dim.y*k*s*width,p.angle_to_point(q)-end.angle(),start.x/dim.x,start.y/dim.y,col)

func soft(key: String,p: Vector2,q: Vector2,slack: float,side: float,heavy := false) -> PackedVector2Array:
	if not cords.has(key):
		cords[key] = Cord.new()
	return cords[key].solve(p,q,time,slack,side,heavy)

func cast_cord(key: String, p: Vector2,q: Vector2, kind: String, phase_id: float,side: float,bow: float,lock: float,wobble: float,follow: float,dy := 0.0) -> PackedVector2Array:
	# 预览可直接跳到某一帧。实战中待机、出招、收回共用一条连续的链。
	if sample:
		cords.erase(key)
		return Cord.pattern(p,q,time,kind,phase_id,side,bow,wobble,follow,dy,0.0,0.55)
	if key not in cords: cords[key]=Cord.new()
	return cords[key].track(p,q,time,kind,phase_id,side,bow,lock,wobble,follow,dy)

func glint(at: Vector2, a: float, radius: float, col: Color, amount := 1.0):
	if amount<0.009 or radius<0.1: return
	glow(at,radius*1.7,col,0.78*amount)
	var gold := Color("#fff7c9",clampf(amount,0.0,1.0))
	g.draw_set_transform_matrix(frame*Transform2D(a,at))
	for j in 4:
		var d := j*PI*0.5
		var size := radius*(0.6 if j%2 else 1.0)
		g.draw_colored_polygon(PackedVector2Array([off(Vector2.ZERO,d,-0.5,-radius*0.108),off(Vector2.ZERO,d,size),off(Vector2.ZERO,d,-0.5,radius*0.108)]),gold)
	g.draw_set_transform_matrix(frame)

func slip(start: Vector2,end: Vector2,width: float,alpha: float,col: Color,order := 0):
	var len := start.distance_to(end)
	if alpha<0.003 or len<3.0 or width<0.2: return
	var d := start.angle_to_point(end)
	spr("rake%d"%(2+absi(order)%4),start.lerp(end,0.5),len,width,d,0.5,0.5,Color(col,alpha))
	spr("shine",end,width*3.72,width*1.44,d,0.5,0.5,Color(col,alpha*0.21))

func facet(p: Vector2,d: float,w: float,h: float,col: Color,alpha: float):
	if w<0.01 or h<0.01 or alpha<0.01: return
	# 先在局部空间分割多边形，铜窟边缘的世界坐标会吞掉不足一像素的链环亮片。
	g.draw_set_transform_matrix(frame*Transform2D(d,Vector2(w,h),0,p))
	g.draw_colored_polygon(flake_shape,Color(col,sat(alpha)))
	g.draw_set_transform_matrix(frame)

func hot_tip(p: Vector2,d: float,w: float,h: float,col: Color,alpha: float):
	if alpha<0.01: return
	spr("shine",p,1.82*w+h*4,h*7.8,d,0.5,0.5,Color(col,0.58*alpha))
	facet(p,d,w,h,col,alpha)
	facet(off(p,d,w*0.11),d,w*0.69,h*0.51,Color("#fff9dc"),alpha)

func chain(path: PackedVector2Array, scale := 1.0,hook := false,hot := 0.0):
	if path.size()<2: return
	var lens := Cord.lengths(path)
	var length := lens[-1]
	if length<1: return
	# 从钩端倒着排链环，余下半环收入根部。链长改变时不再拉伸末端。
	var z := clampf(scale,0.65,1.6)
	var pitch := (12.9 if hook else 17.5)*z
	var joints := PackedVector2Array()
	var angles := PackedFloat32Array()
	var gap := length
	while gap>0:
		joints.append(Cord.sample_at(path,lens,gap))
		gap -= pitch
	joints.append(path[0])
	var shadow := PackedVector2Array()
	for pt in path: shadow.append(pt+Vector2(2.34,4.72))
	g.draw_polyline(shadow,Color(0.025,0.02,0.016,0.43),z*(6 if hook else 9),true)
	for i in joints.size()-1:
		var p := joints[i+1].lerp(joints[i],0.5)
		var d := joints[i+1].angle_to_point(joints[i])
		var dist := joints[i+1].distance_to(joints[i])
		angles.append(d)
		spr("iron_shadow",p+Vector2(2.34,4.72),minf(14*z,dist*0.93),dist*1.04,d+PI/2,0.5,0.5,Color(1,1,1,0.54))
	if hook:
		g.draw_polyline(path,Color("#0c100e"),5.22*z,true)
		g.draw_polyline(path,Color("#786b4d"),3.31*z,true)
		g.draw_polyline(fiber(path,0.18*z,0.82*z,2.5*length/pitch,time*3.0),Color("#b7e5cf",0.72),0.78*z,true)
	for i in joints.size()-1:
		var dist := joints[i+1].distance_to(joints[i])
		if dist<1: continue
		var w := dist*(0.716 if hook else 0.957)*(0.90+0.12*sin(3*time+i*0.86))
		spr("iron_hook" if hook else "iron_eye",joints[i+1].lerp(joints[i],0.5),w,1.22*dist,angles[i]+PI/2)
	for i in joints.size()-1:
		var q := joints[i+1]
		var p := q.lerp(joints[i],0.5)
		var dist := q.distance_to(joints[i])
		if dist<1: continue
		var d := angles[i]
		var tangent := q.angle_to_point(Cord.sample_at(path,lens,maxf(0,length-(i+1)*pitch)+0.45))
		var amount := minf(0.98,dist/pitch)
		spr("iron_bar",q,(5.62 if hook else 6.45)*z*amount,pitch*0.92*amount,tangent+PI/2)
		if hook:
			var gem := off(p,d,-0.091*dist,-0.11*dist)
			spr("iron_bar",gem,4.51*z,9.7*z,d+0.3,0.5,0.5,Color(1,1,1,0.9))
			facet(gem,d-0.08,6*z,2.43*z,Color("#429887" if i%2 else "#92c7af"),0.94)
		var k := clampf(0.38+0.56*sin(5.2*time-i*0.68),0,1)
		var v := off(p,d,-0.153*dist,0.31*dist)
		facet(v,d+0.043,0.41*dist,0.11*dist,Color("#ffe9b5"),k)
		if hot>0.002 and i<5:
			hot_tip(q,d,6*z,1.4*z,Color("#62d5b3" if hook else "#ff943c"),hot*(1.0-i/5.0))

static func fiber(path: PackedVector2Array,shift: float,roll: float,freq: float,clock: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in path.size():
		# 网页局部正法线是 (-dy, dx)，与 Vector2.orthogonal 方向相反。
		var normal := -path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)]).orthogonal()
		var u := float(i)/(path.size()-1)
		line.append(path[i]+normal*pow(maxf(0,sin(PI*u)),0.48)*(shift+sin(u*freq+clock)*roll))
	# 每个二次样条的中点。只平滑画笔，首尾和触发线仍钉在原来的关节上。
	var last := line[0]
	for i in range(1,line.size()-1):
		var center := line[i]
		line[i]=center*0.75+0.125*(last+line[i+1])
		last=center
	return line

func thread(path: PackedVector2Array,col: Color,weight := 1.0,hot := 0.0,strong := false,alpha := 1.0):
	if path.size()<2 or alpha<0.005: return
	var lens := Cord.lengths(path)
	var length := lens[-1]
	if length<0.42: return
	var z := maxf(0.64,weight)
	var w := z*(2.86 if strong else 1.75)
	var freq := length/(5.74 if strong else 7.21)
	var silk := col.r>col.b and col.r>col.g
	var core := Color("#a12424" if strong else "#9c3c2c") if silk else col
	var thread_ink := Color("#ffac79" if strong else "#df8151") if silk else col.lightened(0.27)
	var body := fiber(path,0,0,1,0)
	var offset := Transform2D(0,Vector2(1,2.2))
	g.draw_polyline(offset*body,Color("#100805",0.41*alpha),1.84*w,true)
	g.draw_polyline(body,Color("#200f0f",0.92*alpha),1.67*w-0.55,true)
	g.draw_polyline(body,Color(core,0.99*alpha),maxf(0.52,w*1.06-0.5),true)
	# 细丝与底色分开覆盖，补偿 Godot 抗锯齿在不足一像素处扩出的亮边。
	g.draw_polyline(fiber(path,0,0.47*w,freq,time*4.1),Color(thread_ink,0.66*alpha),w*0.41,true)
	g.draw_polyline(fiber(path,0.78*w,0.29*w,freq,time*2.6),Color("#f6cfaa",0.41*alpha),maxf(0.45,w*0.22),true)
	g.draw_polyline(fiber(path,-0.78*w,0.49*w,0.56*freq,-time*4.3),Color(col,0.37*alpha),maxf(0.42,w*0.24),true)
	var num := maxi(3,floori(length/19))
	for j in num:
		if not strong and not j%2: continue
		var dist := length*(j+0.4)/num
		var p := Cord.sample_at(path,lens,dist)
		var d := p.angle_to_point(Cord.sample_at(path,lens,dist+0.39))+0.78
		facet(p,d,1.86*w,0.39*w,Color("#381511"),0.91*alpha)
		facet(p-Vector2(0,0.65),d,1.64*w,0.26*w,Color("#fff0c2"),0.83*alpha)
	if hot>0:
		var v := fposmod(time*0.71+0.195,1.0)
		var pt := Cord.sample_at(path,lens,v*length)
		var d := pt.angle_to_point(Cord.sample_at(path,lens,v*length+0.24))
		spr("thread%d"%floori(v*7.99),pt,minf(0.39*length,64*z),6.6*z,d,0.5,0.5,Color(1,1,1,hot*alpha))
		hot_tip(pt,d,13*z,2.69*z,Color("#ff7d4b") if silk else col,hot*alpha*(1.0 if strong else 0.68))
		if strong: spr("shine",pt,56*z,24*z,d,0.5,0.5,Color("#f35928",0.51*hot*alpha))

func electric(p: Vector2,q: Vector2,power: float,seed_id := 0):
	var dist := p.distance_to(q)
	if dist<3.0 or power<=0.01: return
	var d := p.direction_to(q).orthogonal()
	var steps := clampi(ceili(dist/10.5),4,47)
	var path := PackedVector2Array([p])
	for i in range(1,steps):
		var k := i/float(steps)
		var wave := sin(572.0*i+time*55.0+seed_id)+0.6*sin(time*67.0+91.0*i)
		var point := p.lerp(q,k)+d*wave*minf(dist*0.06,7.7)*sin(k*PI)
		path.append(point)
		if power>0.66 and (i+seed_id)%6==0:
			var side := -1.0 if wave<0 else 1.0
			var spoke := PackedVector2Array([point,point+d*side*11,point+d.rotated(0.5)*side*19,point+d.rotated(0.23)*side*26])
			g.draw_polyline(spoke,Color("#c9baff",0.67),1.1,true)
	g.draw_set_transform_matrix(frame)
	path.append(q)
	g.draw_polyline(path,Color("#763bff",0.16*power),12.0*power,true)
	g.draw_polyline(path,Color("#b389ff",0.67*power),4.1*power,true)
	g.draw_polyline(path,Color("#f4efff",power),1.7*power,true)
	glow(q,31,Color("#9961ff"),0.69*power)
	glow(p,28,Color("#986dff"),0.48*power)

func sprout(key: String) -> float:
	var v := float(kit.level(key))
	if sample or key!=kit.last_pick or time-kit.last_change>=0.50: return v
	var u := clampf((time-kit.last_change)/0.50,0,1)
	return maxf(0.0,v-1+smoothstep(0,0.68,u)+0.12*gate(u,0.32,0.64,0.67,1))

func growth(n: int) -> Vector3:
	return Vector3(sprout("W%02da"%n),sprout("W%02db"%n),sprout("A%02d"%n))

func bone(kind: String,n: int,p: Vector2,w: float,h: float,a: float):
	if w>0.1 and absf(h)>0.1:
		spr(kind+str(n),p,w,h,a,0.0833,0.5)
