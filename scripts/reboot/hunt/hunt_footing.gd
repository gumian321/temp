extends RefCounted
## 足尖在洞窟坐标落地。前后走、横移、原地转身和受击用同一套落点。
## 战斗步进后更新一次，绘制、暂停和近景重绘不推进行走相位。
var previous: Transform2D
var rest := PackedVector2Array()
var contacts := PackedVector2Array()
var starts := PackedVector2Array()
var raised := PackedFloat32Array()
var phase := PackedFloat32Array()
var moving := 0.0
var shock := 0.0
var width: float
var pairs: int
var cycle: float
var lean := 0.0

# 最近一次实机绘制的甲身、髋、膝和趾尖。仅供死亡交接，不回写碰撞和步态。
var drawn_at := -INF
var shell := Transform2D.IDENTITY
var joints := PackedVector2Array()
var pincers := Vector2.ZERO

func remember_body(t:float, center:Vector2, angle:float):
	drawn_at=t
	shell=Transform2D(angle,center)
	if joints.size()!=pairs*6: joints.resize(pairs*6)

func remember_leg(j:int,side:float,hip:Vector2,bend:Vector2,foot:Vector2):
	var i:=index(j,side)*3
	joints[i]=hip
	joints[i+1]=bend
	joints[i+2]=foot

static func leg_pairs(n: int) -> int:
	if n==30: return 0
	if n==15: return 8
	if n in [5,7,29]: return 4
	if n==21: return 2 # 后腿单独驱动
	return 3

static func spread(n: int, j: int) -> float:
	match n:
		5: return [0.40,0.44,0.43,0.385][j]
		7: return 0.53
		11: return 0.39 if j==2 else 0.44
		12: return 0.52 if j==2 else 0.37
		15: return 0.33
		19: return 0.70 if j==0 else 0.58
		20: return 0.58
		_:
			if n>=21: return [0.43,0.42,0.39,0.49,0.32,0.46,0.28,0.46,0.73][n-21]
			if n>10: return 0.44
			return 0.348 if n in [3,4,9,10] else 0.397

func _init(n:int, at:Vector2, angle:float, scale:=1.0):
	width=(108.0 if n==2 else 98.0)*scale
	pairs=leg_pairs(n)
	cycle=0.35 if n==15 else (0.52 if n in [7,29] else 0.425)
	previous=Transform2D(angle,at)
	for s:float in [-1.0,1.0]:
		for j in pairs:
			var f := float(j)/(pairs-1)-0.5
			var reach := 0.87 if n<=10 else (0.905 if n<=20 else 0.90)
			if n==5: reach=0.76
			if n==29: reach=1.31
			var foot := Vector2(f*reach,s*spread(n,j))*width
			rest.append(foot)
			contacts.append(previous*foot)
			raised.append(0.0)
			phase.append(fposmod((0.23 if n==15 else 0.5)*j+(0.5 if s>0 else 0.0),1.0))
	starts=contacts.duplicate()

func update(e:Dictionary, t:float, dt:float):
	var frame := Transform2D(e.angle,e.pos)
	var yaw := angle_difference(previous.get_rotation(),e.angle)
	var distance := previous.origin.distance_to(frame.origin)
	var travel := distance+absf(yaw)*0.36*width
	var reset := travel>width*0.81 or dt>0.18
	var inc := minf(0.46,travel/(cycle*width)) if not reset else 0.0
	var recoil:float = t-e.get("bitten_at",-5.0)
	shock = smoothstep(0,0.04,recoil)*(1.0-smoothstep(0.04,0.235,recoil))
	if inc<=0.00001 and moving<=0.0 and not reset: return
	e.walk += inc*TAU
	moving = move_toward(moving,1.0 if inc>0.00001 else 0.0,dt*9.0)
	lean = move_toward(lean,clampf(yaw*3.0,-0.22,0.22),dt*3.3)
	for i in rest.size():
		var home := frame*rest[i]
		if reset:
			contacts[i]=home
			raised[i]=0.0
		elif inc<=0.00001:
			# 停下时只收完悬空的半步。着地的足尖撑住甲身，咬中时也不会随胸甲滑走。
			if raised[i]>0.0:
				contacts[i]=contacts[i].move_toward(home,width*dt*2.7)
				raised[i]=move_toward(raised[i],0.0,dt*13.0)
		else:
			var f := fposmod(phase[i]+inc,1.0)
			var lead := ((home-previous*rest[i])/inc).limit_length(width*0.54)
			if f<0.5:
				# 出生和停步后有些足的相位仍在摆动区，真正抬过的脚才能换落点。
				if raised[i]>0.0: contacts[i]=home+lead*(0.25-f)
				raised[i]=0.0
			else:
				if phase[i]<0.5 or raised[i]<=0: starts[i]=contacts[i]
				var u := 2.0*f-1.0
				raised[i]=sin(PI*u)
				contacts[i]=starts[i].lerp(home+lead*0.25,smoothstep(0,1,u))
				contacts[i]-=frame.y*signf(rest[i].y)*width*0.067*raised[i]
			phase[i]=f
	previous=frame

func index(j:int, side:float) -> int:
	return j+(pairs if side>0 else 0)

func toe(j:int,side:float,at:Vector2,a:float,w:float) -> Vector2:
	# 允许图鉴把实战姿势画到别的位置和朝向。
	var world := contacts[index(j,side)]-previous.origin
	return at+world.rotated(a-previous.get_rotation())*(w/width)

func knee(j:int,side:float,hip:Vector2,foot:Vector2,a:float,w:float) -> Vector2:
	# 股节、胫节保持铰接。胫节折回时膝朝外抬，撑地时打开。
	var i := index(j,side)
	var f := float(j)/(pairs-1)-0.5
	var span := foot-hip
	var length := w*(Vector2(rest[i].x*0.52,absf(rest[i].y)-width*0.11).length()/width+0.048)
	var bend := sqrt(maxf(0.0,length*length-span.length_squared()))*0.44
	var up := raised[i]
	var sign_x := 1.0 if f>=0.0 else -1.0
	var axis := span.normalized().orthogonal()*side*sign_x
	return hip+span*0.55+axis*(bend+up*w*0.045)+Vector2.from_angle(a-PI*0.5)*side*w*(-0.052*up-0.054*shock)
