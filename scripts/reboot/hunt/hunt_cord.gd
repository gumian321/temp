extends RefCounted
## 锤、钩、梭和绊丝共用网页的无量纲关节轨迹，接上实战两端坐标后补解惯性和段长。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const N := 28
const HZ := 210
static var data := {}
static var mask := PackedFloat64Array()
static var limits := PackedFloat64Array()
var nodes := PackedVector2Array()
var velocity := PackedFloat64Array()
var positions := PackedFloat64Array()
var stamp := -10.0
var phase := -10.0

static func _static_init():
	for kind in ["pull","iron","silk","wire"]:
		var values := Marshalls.base64_to_raw(Book.info.curves[kind]).to_float32_array()
		assert(values.size()==(HZ+1)*(N+1)*2)
		data[kind] = values
	for j in N+1:
		mask.append(maxf(0,sin(PI*float(j)/N)))
		limits.append(pow(mask[j],0.72))

static func lengths(points: PackedVector2Array) -> PackedFloat32Array:
	var tab := PackedFloat32Array([0.0])
	for j in range(1,points.size()):
		tab.append(tab[-1]+points[j].distance_to(points[j-1]))
	return tab

static func sample_at(points: PackedVector2Array,tab: PackedFloat32Array,x: float) -> Vector2:
	var i := clampi(tab.bsearch(x)-1,0,points.size()-2)
	var k := clampf((x-tab[i])/maxf(0.00001,tab[i+1]-tab[i]),0,1)
	return points[i].lerp(points[i+1],k)


# 压缩状态的细绳上，前一节的舍入会经七轮长度约束向外传递。
# 内部 x、y 成对使用双精度；最后交给 Godot 画笔与碰撞时再转回 Vector2。
const SIZE := (N+1)*2
const PIN := N*2

static func smooth_line(line: PackedFloat64Array, passes: int, amount: float):
	for step in passes:
		for i in range(2,PIN):
			line[i]+=(line[i-2]+line[i+2]-2*line[i])*amount

static func curve(a: Vector2,b: Vector2,t: float,kind: String,u: float,side: float,bow: float,wobble: float,follow: float,dy: float,pulse: float,contact: float) -> PackedFloat64Array:
	var out:=PackedFloat64Array()
	out.resize(SIZE)
	out[0]=a.x
	out[1]=a.y
	out[PIN]=b.x
	out[PIN+1]=b.y
	var at:=clampf(u*HZ,0,HZ-0.000001)
	var frame:=floori(at)
	var frac:=at-frame
	var track_data:PackedFloat32Array=data[kind]
	var x:=b.x-a.x
	var y:=b.y-a.y
	var span:=maxf(0.002,sqrt(x*x+y*y))
	var limit:=minf(span,154 if kind=="wire" else 221)
	var nx:=-y/span
	var ny:=x/span
	for j in range(1,N):
		var f:=float(j)/N
		var ix:=frame*SIZE+2*j
		var s:=0.84*lerpf(track_data[ix],track_data[ix+SIZE],frac)+0.16*f
		var h:=lerpf(track_data[ix+1],track_data[ix+1+SIZE],frac)
		var wave:=wobble*mask[j]*(0.67*sin(5.23*t-3.52*f)+0.41*sin(6.97*t-8.31*f))
		var sway:=mask[j]*follow*(0.76+0.34*cos(5*f+3.21*t))
		var bend:=side*(h*limit*bow+wave)+sway
		if pulse!=0.0: bend+=pulse*exp(-23*(f-contact)**2)*mask[j]
		out[j*2]=a.x+s*x+nx*bend
		out[j*2+1]=a.y+s*y+ny*bend+dy*mask[j]
	smooth_line(out,2,0.218)
	return out

static func to_points(line: PackedFloat64Array) -> PackedVector2Array:
	var result:=PackedVector2Array()
	result.resize(N+1)
	for j in N+1: result[j]=Vector2(line[j*2],line[j*2+1])
	return result

static func pattern(a: Vector2,b: Vector2,t: float,kind: String,u: float,side: float,bow: float,wobble: float,follow: float,dy: float,pulse: float,contact: float) -> PackedVector2Array:
	return to_points(curve(a,b,t,kind,u,side,bow,wobble,follow,dy,pulse,contact))

func solve(a: Vector2,b: Vector2,t: float,slack: float,flank := 1.0,heavy := false) -> PackedVector2Array:
	return track(a,b,t,"iron" if heavy else "silk",0.0,flank,slack,1.0-slack,2.64)

static func relax(line:PackedFloat64Array,goals:PackedFloat64Array,lens:PackedFloat64Array,limit:float):
	for pass_id in 7:
		for k in N:
			var j:=k if pass_id%2==0 else N-1-k
			var i:=j*2
			var x:=line[i+2]-line[i]
			var y:=line[i+3]-line[i+1]
			var d:=sqrt(x*x+y*y)
			if d<0.0000001: continue
			var excess:=(d-lens[j])/d*(1.0 if j==0 or j==N-1 else 0.5)
			if j>0:
				line[i]+=excess*x
				line[i+1]+=excess*y
			if j<N-1:
				line[i+2]-=excess*x
				line[i+3]-=excess*y
		for j in range(1,N):
			var i:=j*2
			var x:=line[i]-goals[i]
			var y:=line[i+1]-goals[i+1]
			var d2:=x*x+y*y
			var m:=limit*limits[j]
			if d2>m*m:
				var factor:=m/sqrt(d2)
				line[i]=goals[i]+factor*x
				line[i+1]=goals[i+1]+factor*y

func track(a: Vector2,b: Vector2,t: float,kind: String,u: float,side: float,bow: float,lock: float,wobble: float,follow := 0.0,dy := 0.0,pulse := 0.0,contact := 0.55) -> PackedVector2Array:
	var elapsed:=t-stamp
	var jump:=INF if nodes.is_empty() else maxf(a.distance_to(nodes[0]),b.distance_to(nodes[N]))
	if elapsed==0 and jump<0.003 and u==phase: return nodes
	var want:=curve(a,b,t,kind,u,side,bow,wobble,follow,dy,pulse,contact)
	var reset:=elapsed<0.0001 or elapsed>0.154 or jump>129 or absf(u-phase)>0.29
	phase=u
	stamp=t
	if reset:
		velocity.resize(SIZE)
		velocity.fill(0.0)
		positions=want
		nodes=to_points(want)
		return nodes
	var steps:=clampi(ceili(elapsed*100),1,10)
	var dt:=elapsed/steps
	var tension:=clampf(lock,0,1)
	var freq:=(29.0 if kind=="iron" else (62.0 if kind=="wire" else 34.0))+26*tension
	var damping:=exp(-dt*freq*(0.96+0.56*tension))
	var limit:=minf((4 if kind=="wire" else (31 if kind=="iron" else 24))*(1-0.59*tension),0.24*a.distance_to(b)+1)
	var line:=positions.duplicate()
	var goals:=want.duplicate()
	var lens:=PackedFloat64Array()
	lens.resize(N)
	var speed:=minf(0.61,dt*dt*freq*freq)/dt
	for sub in steps:
		var f:=float(sub+1)/steps
		for j in N+1:
			var i:=j*2
			goals[i]=lerpf(positions[i],want[i],f)
			goals[i+1]=lerpf(positions[i+1],want[i+1],f)
			if j==0 or j==N:
				line[i]=goals[i]
				line[i+1]=goals[i+1]
			else:
				var spring:=speed*(1.0+0.61*(1-mask[j]))
				velocity[i]=velocity[i]*damping+(goals[i]-line[i])*spring
				velocity[i+1]=velocity[i+1]*damping+(goals[i+1]-line[i+1])*spring
				line[i]+=velocity[i]*dt
				line[i+1]+=velocity[i+1]*dt
			if j>0:
				var dx:=goals[i]-goals[i-2]
				var dy0:=goals[i+1]-goals[i-1]
				lens[j-1]=sqrt(dx*dx+dy0*dy0)
		relax(line,goals,lens,limit)
	smooth_line(line,3,0.19)
	positions=line
	nodes=to_points(line)
	return nodes
