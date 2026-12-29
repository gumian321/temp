extends RefCounted
## 整套兵器沿判定端点移动。投射型只让弹头离开炮口，回收型在空中时根部只剩连接座。
const W=preload("res://scripts/reboot/survival/adult_weapon.gd")
const Rig=preload("res://scripts/reboot/survival/imago_rig.gd")
const Molt=preload("res://scripts/reboot/survival/molt_art.gd")
const BLOOM:=["web","shear","ice","drum","fire","jaw","shear","web","acid","shock","web","shear","fire","shock","ice","jaw"]

static func icon(s,w: W,p: Vector2,z: float,a:=-0.22,tint:=Color.WHITE):
	var flex:=0.38+0.11*sin(2.91*s.time+0.33*w.kind)
	var shift:=Vector2(0,z*0.10) if w.kind==W.SCYTHE else Vector2.ZERO
	Rig.paint(s,w,p+shift,a,z,flex,-1.0,tint)

static func mount(s,w: W,i: int):
	var t: float=s.time
	var a: float=s.turns[i]
	var socket: Vector2=s.points[i]
	var n:=w.root
	var cramped: bool=s.kit.hotbar.size()>=5
	var lower: bool=i%2==0 or s.kit.hotbar.size()==1
	var side:=1.0 if lower else -1.0
	var drift:=sin(t*2.15+0.76*i+w.kind*0.45)
	var idle:=0.32+0.11*sin(t*2.76-0.4*i)
	var z: float=(93 if cramped else 119) if s.sample else (84 if cramped else 107)
	var lift: float=(61 if lower else 67) if s.sample else (53 if cramped else 56)
	var center: Vector2=s.off(socket,a,(-7.0 if i==0 else 0.0)+3.0*drift,side*(lift+3.0*drift))
	var yaw:=a-0.23*side+0.065*drift
	var flex:=idle
	var phase:=-1.0
	var dist:=0.0
	var shot=null if s.sample else s.arms.strokes.get(n)
	if shot and shot.phase<1.0:
		var u: float=shot.phase
		phase=u
		var movement: float=s.gate(u,0.0,0.13,0.80,1.0)
		var open:=_flex(w.kind,u)
		flex=lerpf(idle,open,movement)
		var active: float=(143.0 if shot.surge else 115.0)*minf(1.19,w.size)
		if cramped: active*=0.83
		z=lerpf(z,active,movement)
		var target: Vector2=shot.tip
		var rot: float=shot.axis
		var travel:=movement
		match w.kind:
			W.SPIDER:
				rot=socket.angle_to_point(target)+0.33*sin(u*PI)
			W.DRAGON:
				target.y-=42*absf(sin(PI*(u-0.21)/0.255))
				rot=shot.axis-0.58*(1.0-flex)
			W.ABYSS:
				travel=s.gate(u,0.0,0.23,0.82,1.0)
			W.MANTIS:
				rot+=0.31*(1.0-flex)
			W.CANNON,W.POD,W.LANCE,W.MOTHER:
				# 固定机匣随发力后坐，不在弹体上再画第二件武器。
				var release: float=[0.11,0.18,0.35,0.32][[W.CANNON,W.POD,W.LANCE,W.MOTHER].find(w.kind)]
				var kick: float=s.gate(u,release-0.05,release,release+0.05,release+0.24)
				target=socket+shot.dir*(28.0-23*kick)
				rot-=0.18*kick*side
			W.EEL:
				rot-=0.33*sin(u*TAU)
			W.MOTH:
				rot+=0.62*cos(u*PI*1.45)
			W.SCYTHE:
				rot=shot.start.angle_to_point(target)+0.33
				target-=Vector2.from_angle(rot)*13.0
			W.HARPOON:
				rot+=0.09*sin(u*TAU)
			W.MIRROR:
				travel=s.gate(u,0,0.135,0.52,0.91)
				rot+=sin(u*PI*5.0)*0.045
		center=center.lerp(target,travel)
		yaw=lerp_angle(yaw,rot,movement)
		dist=travel
	elif not s.sample:
		var age: float=t-s.arms.formed_at.get(n,-9.0)
		if age<0.59:
			z*=0.48+0.52*smoothstep(0.0,0.24,age)+0.14*s.gate(age,0.10,0.26,0.26,0.59)
			flex=s.gate(age,0.0,0.24,0.28,0.59)*0.59+idle
	s.drawn[n]={"i":i,"at":socket,"float":center,"scale":z/100.0,"form":w.kind,"phase":phase}
	if s.sample:
		var delta:=Vector2.from_angle(yaw)*z*0.27
		s.handles.append({"i":i,"a":s.frame*(center-delta),"b":s.frame*(center+delta),"size":s.frame.x.length()*z*0.38})
	_leash(s,w,socket,center,side,dist)
	s.shade(center,z*0.46,z*0.28,yaw,0.76)
	Rig.paint(s,w,center,yaw,z,flex,phase)

static func _flex(k: int,u: float) -> float:
	match k:
		W.SPIDER: return 0.55+0.44*sin(u*12.0-0.9)
		W.MANTIS: return _pulse(u,0.40,0.57,0.60,0.70)+_pulse(u,0.70,0.75,0.80,0.92)
		W.TORTOISE: return _pulse(u,0.04,0.27,0.57,0.78)
		W.DRAGON: return 1.0-absf(sin(PI*(u-0.21)/0.255))
		W.CANNON: return _pulse(u,0.01,0.13,0.21,0.58)
		W.ABYSS: return _pulse(u,0.33,0.47,0.5,0.61)+_pulse(u,0.64,0.77,0.82,0.92)
		W.WHEEL: return _pulse(u,0.03,0.34,0.63,0.93)
		W.MOTHER: return _pulse(u,0.04,0.28,0.32,0.41)+_pulse(u,0.46,0.61,0.67,0.78)
		W.MOTH: return 0.51+0.48*sin(u*TAU*3)
		W.MIRROR: return _pulse(u,0.22,0.45,0.58,0.75)
		W.HARPOON: return _pulse(u,0.17,0.37,0.65,0.81)
		W.SCYTHE: return _pulse(u,0.0,0.18,0.62,0.88)
		W.POD: return _pulse(u,0.02,0.18,0.47,0.75)
		W.LANCE: return _pulse(u,0.01,0.28,0.31,0.41)+_pulse(u,0.42,0.47,0.54,0.69)*0.53
		W.SHIELD: return _pulse(u,0.04,0.34,0.61,0.76)
		W.EEL: return _pulse(u,0.34,0.47,0.53,0.63)+_pulse(u,0.64,0.72,0.81,0.97)
	return 0.0

static func _pulse(x: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,x)*(1.0-smoothstep(c,d,x))

static func _leash(s,w: W,p: Vector2,q: Vector2,side: float,out: float):
	var distance:=p.distance_to(q)
	if distance<16: return
	var a:=p.angle_to_point(q)
	var knuckle:=p.lerp(q,0.48)+Vector2.from_angle(a+side*PI*0.5)*minf(19.0,distance*0.22)
	if out<0.02 or distance<79.0:
		s.graft("iHip",p,p.angle_to_point(knuckle),p.distance_to(knuckle)*1.10,1.34)
		s.graft("iHip",knuckle,knuckle.angle_to_point(q),knuckle.distance_to(q)*1.11,1.28)
		return
	match w.kind:
		W.SPIDER,W.HARPOON:
			var path:=PackedVector2Array([p,knuckle,q])
			if w.kind==W.SPIDER: s.thread(path,w.tint,1.12,out,true,0.87)
			else: s.chain(path,0.89,true,out*0.63)
		W.SCYTHE,W.MANTIS,W.SHIELD,W.TORTOISE:
			var start:=p
			var repeat:=clampi(ceili(distance/88),1,6)
			for j in repeat:
				var next:=p.lerp(q,(j+1.0)/repeat)
				s.graft("iTissue",start,a,start.distance_to(next)*1.09,1.25)
				start=next
		W.ABYSS,W.EEL:
			var start:=p
			var count:=clampi(ceili(distance/51),2,10)
			for j in count:
				var f:=(j+1.0)/count
				var pos:=p.lerp(q,f)+Vector2.from_angle(a-1.57)*sin(PI*f)*sin(5*f+s.time*8)*23.0
				s.graft("iNeck",start,start.angle_to_point(pos),start.distance_to(pos)*1.24,1.60)
				start=pos
		W.WHEEL,W.MIRROR,W.MOTH:
			s.slip(p,q,25,0.32,w.tint)

static func traces(s,shot):
	var w: W=shot.body
	var col:=w.tint
	var u: float=shot.phase
	var weight:=1.13 if shot.surge else 0.83
	for f in shot.trails: Molt._trail(s,f,col,weight)
	if u>=1.0: return
	var origin: Vector2=s.arms.origin(w.root)
	var tip: Vector2=shot.tip
	var end: Vector2=shot.end
	var a: float=shot.axis
	if w.kind in [W.SPIDER,W.SCYTHE]:
		var total: int=shot.history.size()
		var keep:=mini(total,7)
		for j in range(maxi(1,total-keep),total):
			var alpha:=float(j-total+keep)/keep*(1.0-smoothstep(0.6,1.0,u))
			s.slip(shot.history[j-1],shot.history[j],35*weight,alpha*0.74,col,j)
	if w.kind==W.SPIDER:
		var open:=_pulse(u,0.03,0.23,0.37,0.54)
		if open>0.018:
			for d: float in [-1.0,1.0]:
				var knee: Vector2=end+shot.side*d*shot.radius*open
				s.thread(PackedVector2Array([origin,knee,end]),col,0.85,open,false,open)
	elif w.kind in [W.CANNON,W.POD]:
		var finish:=0.37 if w.kind==W.CANNON else 0.49
		var launch:=0.035 if w.kind==W.CANNON else 0.18
		if u<finish and u>launch:
			var v:=inverse_lerp(launch,finish,u)
			var p: Vector2=origin+shot.dir*64
			var q:=p.lerp(tip,smoothstep(0,0.27,v))
			var yaw:=a+v*PI*1.63
			s.slip(p,q,24*weight,0.41,col)
			s.graft("iEgg",s.off(q,yaw,-21),yaw,43*weight)
			s.glow(q,22,col,0.71)
	elif w.kind==W.LANCE and u<0.35:
		var muzzle: Vector2=origin+shot.dir*63
		s.glint(muzzle,a,57*weight,col,smoothstep(0.03,0.31,u))
	elif w.kind==W.MOTHER and u<0.38:
		s.thread(PackedVector2Array([origin,tip]),col,weight,0.79,true,0.74)
		s.graft("iNeedle",s.off(tip,a,-60),a,64.0*weight)
	elif w.kind==W.WHEEL and u>0.28 and u<0.68:
		s.electric(end-shot.side*92,tip,0.5,1)
		s.electric(end+shot.side*92,tip,0.5,2)

static func echo(s,w: W,f: Dictionary,u: float,alpha: float):
	var p: Vector2=f.p
	var q: Vector2=f.q
	var yaw:=p.angle_to_point(q)
	var z:=clampf(f.size,26,146)
	var col:=w.tint
	if f.kind==1:
		Molt.bloom(s.g,BLOOM[w.kind],u,p,Vector2(1.74*z,1.46*z),sin(f.born*6.54),Color(Color.WHITE.lerp(col,0.3),0.64*alpha))
		s.g.draw_set_transform_matrix(s.frame)
		return
	if w.kind==W.SPIDER and f.kind==2:
		s.electric(p,q,0.57*alpha,w.root)
	else:
		s.slip(p,q,z*0.74,alpha*0.69,col,w.kind)
		var at:=p.lerp(q,smoothstep(0.0,0.76,u))
		s.hot_tip(at,yaw,z*0.74,9.0,col,alpha)

static func satellite(s,w: W,m: Dictionary,age: float,amp: float):
	var at: Vector2=m.p
	if w.kind==W.WHEEL:
		for j in 3:
			s.graft("iRotor",at,age*12.0+j*TAU/3,34*amp)
	elif w.kind==W.MOTHER:
		var a: float=m.d.angle()+0.17*sin(age*22)
		s.graft("iFly",s.off(at,a,-16*amp),a,32*amp,0.88+0.28*sin(age*29))
	elif w.kind==W.MOTH:
		for d: float in [-1.0,1.0]:
			s.graft("iMoon",at,m.d.angle()+d*(1.43+0.28*sin(age*17)),22*amp,-d*1.2)

static func sight(s,w: W,target: Vector2):
	var p: Vector2=s.arms.origin(w.root)
	var reach:=w.reach*(1.19 if w.secret<0 else 1.0)
	var d:=p.direction_to(target)
	if d.is_zero_approx(): return
	var q: Vector2=s.arms.clip(p,p.move_toward(target,reach))
	if w.kind in [W.HARPOON,W.SCYTHE,W.LANCE,W.SHIELD,W.TORTOISE,W.DRAGON,W.WHEEL,W.MOTHER,W.MIRROR]:
		q=s.arms.clip(p,p+d*reach)
	if w.kind==W.SCYTHE:
		for side: float in [-1.0,1.0]:
			var edge: Vector2=s.arms.clip(p,p+d.rotated(side*1.48)*reach)
			s.facet(edge,d.angle(),24,5,w.tint,0.59)
	else:
		for side: float in [-1.0,1.0]:
			s.facet(q+d.orthogonal()*side*18,d.angle()+side*0.43,23,4.6,w.tint,0.74)
