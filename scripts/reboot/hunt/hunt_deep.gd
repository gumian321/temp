extends "res://scripts/reboot/hunt/hunt_brood.gd"
## 深层 21–30。怪物、自动和手动共用事件。飞行物只在实际扫过的线段结算，
## 曲线按弧度细分，不依赖屏幕刷新率。地面预警从相同的落点和半径取样。
const Route = preload("res://scripts/reboot/hunt/hunt_deep_path.gd")

func cast_brood(c: Dictionary,p: Vector2,aim: Vector2):
	if c.n<=20:
		super.cast_brood(c,p,aim)
		return
	_prepare_brood(c)
	var foe:=c.has("foe")
	var m: bool=c.manual
	var n: int=c.n
	var reach: float=c.reach if foe else (c.v.x*U if n in [23,26] else brood_reach(n))
	var d:=p.direction_to(aim)
	if d.is_zero_approx(): d=Vector2.from_angle(c.foe.aim if foe else heading(n))
	var q:=clip(p,p.move_toward(aim,reach))
	c.dir=d
	c.origin=p
	c.end=clip(p,p+d*reach)
	c.reach=reach
	var v: Vector2=c.v
	match n:
		21:
			var foot:=_event(c,"heel",p,q,Route.STEP*(5 if c.alt else (3 if m else 1)),v.x*U,v.y)
			foot.dest=Route.landing(p,q,0) if m else q
			foot.takeoff=p
		22:
			var pool:=_event(c,"froth",p,q,1.16 if m else 0.91,(v.x+(0.50 if m else 0.0))*U,1.25 if m else v.y)
			pool.max_ticks=4 if m else 3
		23:
			_event(c,"shear",p,c.end,0.49 if m else 0.35,reach,4.6 if m else v.y)
		24:
			var pole:=_event(c,"magnet",p,q,0.99 if c.alt else 0.58,0.5*v.x*U,4.1 if m else v.y)
			pole.poles=[clip(q,q-d.orthogonal()*pole.r),clip(q,q+d.orthogonal()*pole.r)]
			pole.positions=pole.poles.duplicate()
			pole.drawn=[]
		25:
			_event(c,"lure",p,q,Route.THROW+(1.0 if m else 0.62),v.x*U,4.6 if m else v.y)
		26:
			_event(c,"parasol",p,c.end,Route.DROP if m else 0.34,reach,4.0 if m else v.y)
		27:
			if c.alt and n in casts: casts[n].life=1.22
			var route:=ink_route(p,q,d,reach,foe or not m)
			c.end=route[-1]
			if c.alt: c.wet={}
			_brush(c,route,false)
			if c.alt: _brush(c,ink_route(p,c.end,p.direction_to(c.end),p.distance_to(c.end),false,true),true)
		28:
			var bomb:=_event(c,"mortar",p,q,Route.BURST if m else 0.47,(v.x+(0.48 if m else 0.0))*U,5.2 if m else v.y)
			bomb.rain=false
		29:
			var loom:=_event(c,"stitch",p,q,1.48,19.0,3.8 if m else v.y)
			loom.thread=PackedVector2Array([p])
			loom.needle=q
			loom.limit=5 if m else int(v.x)
			loom.foe=foe
			if not foe:
				var start:=first_pin(p,q,reach)
				if start: loom.needle=start.pos
				loom.victim=start
		30:
			_event(c,"gullet",p,q,0.87,(v.x+(0.40 if m else 0.0))*U,4.8 if m else v.y)

# 闪帧只记录已发生的接触。没有额外的命中判定，绘画也不访问随机数。
func _trace(f: Dictionary, shape: String, p: Vector2, duration: float, extra := {}):
	var data:={"n":f.c.n,"q":f.q,"a":f.c.dir.angle(),"r":f.r,"shape":shape,
		"manual":f.c.manual,"enemy":f.c.has("foe"),"alt":f.c.alt>0.0}
	data.merge(extra,true)
	flash("brood",p,duration,data)

func _sound(f: Dictionary, id: String, shake := 0.0):
	if not f.c.manual: return
	run.play_sfx(id)
	if shake>0 and not f.c.has("foe"): run.shake(shake)

func _pass(f: Dictionary, p: Vector2, q: Vector2, width: float, power: float, met: Dictionary, limit:=1):
	for e in _targets(f,p,q,width):
		if met.get(e.uid,0)>=limit: continue
		met[e.uid]=int(met.get(e.uid,0))+1
		_strike(f,e,power)
		if f.kind=="brush" and f.c.has("wet") and not f.c.has("foe"):
			if not f.white:
				f.c.wet[e.uid]=true
			elif f.c.wet.has(e.uid):
				_trace(f,"ink_dot",e.pos,0.31,{"a":p.angle_to_point(q)})
		if f.c.has("foe") or e.hp<=0: continue
		if f.kind=="brush" and not f.white and f.c.manual: slow(e,0.50,1.0)
		elif f.kind=="stitch" and f.get("pull",false):
			# 倒钩仅缚住真实定身的活物，重敌只表现刃口划过。
			if not heavy(e):
				e.pinned_timer=maxf(e.pinned_timer,0.52)
				f.bound.append(e)

func _heel(f: Dictionary,age: float) -> bool:
	var c: Dictionary=f.c
	while age+0.00001>=(f.tick+1)*Route.STEP:
		f.pos=f.dest
		for e in _targets(f,f.pos,f.pos,f.r):
			f.met[e.uid]=1
			_strike(f,e,(3.0 if f.tick==2 else (c.alt if f.tick>=3 else 1.8)) if c.manual else f.power)
		_trace(f,"print",f.pos,0.34,{"index":f.tick,"a":f.takeoff.angle_to_point(f.pos)})
		_sound(f,"rock",0.32 if f.tick==2 else 0.16)
		f.tick+=1
		if not c.manual or f.tick>=5: return true
		f.takeoff=f.pos
		if f.tick<3:
			f.dest=Route.landing(f.p,f.q,f.tick)
		else:
			if not c.alt: return true
			var found:=false
			for e in around(f.pos,3.7*U,true):
				if e.uid in f.met: continue
				if Vector2(e.pos).distance_to(f.pos)>3.7*U: continue
				f.dest=e.pos
				found=true
				break
			if not found: return true
			if casts.has(21) and is_equal_approx(casts[21].start,c.time):
				casts[21].life=(f.tick+1)*Route.STEP+0.17
				# 只有真正找到新猎物时才折膝转向。计数停在最后一次可行的落脚。
				casts[21].hunt_step=f.tick
				casts[21].turn=f.takeoff.angle_to_point(f.dest)
	f.pos=f.takeoff.lerp(f.dest,clampf(age/Route.STEP-f.tick,0.0,1.0))
	return false

func _froth(f: Dictionary,age: float):
	f.pos=f.p.lerp(f.q,sat_time(age/Route.THROW))
	while f.tick<f.max_ticks and age+0.00001>=Route.THROW+0.26*f.tick:
		var j:=0
		for e in _targets(f,f.q,f.q,f.r):
			_strike(f,e,2.65 if f.c.has("foe") else f.power)
			if f.c.has("foe"): continue
			if e.hp>0: slow(e,0.32,0.47)
			if not f.tick and f.c.alt and j<5:
				var b:=_event(f.c,"bubble",e.pos,e.pos,0.67+0.113*j,1.3*U,f.c.alt)
				b.victim=e
				b.order=j
				j+=1
		_trace(f,"fizz",f.q,0.30,{"index":f.tick})
		f.tick+=1

func _bubble(f: Dictionary,done: bool):
	if live(f.victim): f.pos=f.victim.pos
	if not done: return
	_pass(f,f.pos,f.pos,f.r,f.power,f.c.hit)
	_trace(f,"pop",f.pos,0.34,{"index":f.order})
	_sound(f,"jet")

func _shear(f: Dictionary,age: float):
	var c: Dictionary=f.c
	var speed:=1.0 if c.manual else 0.73
	if age<Route.SHEAR_OPEN*speed or f.tick: return
	var gap_now:=Route.split_angle(age,c.manual)
	var old: float=f.get("gap",0.96 if c.manual else 0.62)
	var steps:=maxi(1,ceili((old-gap_now)*f.r/16))
	for j in steps:
		var angle:=lerpf(old,gap_now,(j+1.0)/steps)
		for side: float in [-1.0,1.0]:
			var tip:=clip(f.p,f.p+c.dir.rotated(side*angle)*f.r)
			_pass(f,f.p,tip,13,f.power,f.met)
	f.gap=gap_now
	if age+0.00001<Route.SHEAR_CLOSE*speed: return
	f.tick=1
	_trace(f,"snip",f.p,0.30,{"q":f.q})
	_sound(f,"cleave",0.24)
	if c.alt:
		for side: float in [-1.0,1.0]:
			var leaf:=_event(c,"leaf",f.p,f.q,0.56,26.0,c.alt)
			leaf.side=side
			leaf.pos=f.q
			leaf.path=PackedVector2Array([f.q])

func _leaf(f: Dictionary,u: float) -> bool:
	var goal:=Route.leaf(f.p,f.d,f.p.distance_to(f.q),u,f.side)
	var q:=clip(f.pos,goal)
	_pass(f,f.pos,q,f.r,f.power,f.c.hit)
	f.path.append(q)
	f.pos=q
	return q.distance_squared_to(goal)>1.0

func _magnet(f: Dictionary,age: float):
	var c: Dictionary=f.c
	f.pos=f.q
	if f.tick==0 and age+0.00001>=Route.POLE:
		f.tick=1
		var a: Vector2=f.poles[0]
		var b: Vector2=f.poles[1]
		for e in _targets(f,a,b,43.0):
			_strike(f,e,f.power)
			if c.manual and not c.has("foe") and live(e):
				var dest:=a if a.distance_squared_to(e.pos)<b.distance_squared_to(e.pos) else b
				if push(e,Vector2(e.pos).direction_to(dest),minf(1.8*U,dest.distance_to(e.pos)),0.23)>0.1:
					f.drawn.append({"e":e,"from":e.pos,"pole":dest,"north":dest==a})
		_trace(f,"bridge",a,0.35,{"q":b})
		_sound(f,"arc")
	if not c.alt or age<Route.FLIP: return
	var u:=sat_time((age-Route.FLIP)/(f.life-Route.FLIP))
	for j in 2:
		var goal:=Route.pole(f.q,c.dir,f.r,u,2.0*j-1)
		var old: Vector2=f.positions[j]
		var dest:=clip(old,clip(f.q,goal))
		_pass(f,old,dest,46.0,c.alt,c.hit)
		f.positions[j]=dest
	if f.tick==1 and u>=0.5:
		f.tick=2
		_sound(f,"arc",0.16)
		_trace(f,"switch",f.q,0.30,{"path":PackedVector2Array(f.positions)})

# 不接管首领、特殊怪、已开始的突进或被墙隔开的虫。只影响普通追兵选取的目标。
func hunt_lure(pos: Vector2) -> Vector2:
	var best:=Vector2.INF
	var near:=260.0*260.0
	for f in brood:
		if f.kind!="lure" or f.c.has("foe") or t-f.start<Route.THROW or t>=f.start+f.life: continue
		var dist:=pos.distance_squared_to(f.q)
		if dist<near and clear_line(pos,f.q):
			near=dist
			best=f.q
	return best

func _lure(f: Dictionary,age: float,done: bool):
	f.pos=f.p.lerp(f.q,sat_time(age/Route.THROW))
	if not done: return
	_pass(f,f.q,f.q,f.r,f.power,f.met)
	_trace(f,"lampfire",f.q,0.49)
	_sound(f,"gem",0.21)
	if f.c.alt:
		var flame:=_event(f.c,"guide",f.q,clip(f.q,cent.head),0.49,46,f.c.alt)
		flame.path=PackedVector2Array([f.q])

func _guide(f: Dictionary,u: float,done: bool):
	var pos: Vector2=f.p.lerp(f.q,smoothstep(0,1,u))
	_pass(f,f.pos,pos,f.r,f.power,f.met)
	f.pos=pos
	f.path.append(pos)
	if done and f.pos.distance_to(cent.head)<=74 and clear_line(f.pos,cent.head):
		cent.protect(8.0,8.0)
		_trace(f,"gift",cent.head,0.52)
		_sound(f,"coil")
	elif done:
		_trace(f,"cold_wick",f.q,0.36)

static func sat_time(u: float) -> float:
	return clampf(u,0.0,1.0)

func _parasol(f: Dictionary,age: float,done: bool):
	var c: Dictionary=f.c
	var foe:=c.has("foe")
	if not foe: f.pos=origin(26)
	if age>=Route.COVER and not f.tick:
		f.tick=1
		if c.manual:
			for e in _targets(f,f.pos,f.pos,f.r):
				if c.dir.dot(Vector2(e.pos)-f.pos)>=-e.radius:
					_strike(f,e,f.power)
			_trace(f,"unfurl",f.pos,0.35)
		else:
			_pass(f,f.pos,clip(f.pos,f.pos+c.dir*f.r),41,f.power,f.met)
			_trace(f,"quill",f.pos,0.23,{"q":clip(f.pos,f.pos+c.dir*f.r)})
	if not done or not c.alt: return
	_sound(f,"blade",0.26)
	for j in 6:
		var dir:=Route.petal(c.dir,j)
		var dest:=clip(f.pos,f.pos+dir*(f.r+1.55*U))
		var blade:=_event(c,"petal",f.pos,dest,0.36,34.0,c.alt)
		blade.index=j
	_trace(f,"shed",f.pos,0.31)

func intercept(b: Dictionary,p: Vector2,q: Vector2) -> bool:
	if kit.original(26) and not b.get("piercing",false):
		for f in brood:
			if f.kind!="parasol" or not f.c.manual or f.c.has("foe"): continue
			if t-f.start<Route.COVER or t>=f.start+f.life: continue
			var center:=origin(26)
			# 先截到伞骨前方再找最近点。高速弹跨过伞背时，仍要结算前半段。
			var front: float=f.c.dir.dot(p-center)
			var back: float=f.c.dir.dot(q-center)
			if maxf(front,back)<0.0: continue
			var start:=p
			var end:=q
			if front<0.0: start=p.lerp(q,front/(front-back))
			if back<0.0: end=p.lerp(q,front/(front-back))
			var point:=start if start.is_equal_approx(end) else Geometry2D.get_closest_point_to_segment(center,start,end)
			if center.distance_to(point)<=f.r+b.get("radius",5) and clear_line(center,point):
				f.blocked=t
				f.contact=point
				if not f.has("rib_hits"): f.rib_hits={}
				var radial:=point-center
				if radial.length_squared()<0.01: radial=p-center
				f.rib_hits[Route.rib_index(f.c.dir,radial)]=t
				_trace(f,"parry",point,0.28,{"a":b.vel.angle()})
				_sound(f,"coil")
				return true
	return super.intercept(b,p,q)

# 预警、实际判定和回笔都取相同的采样。自动瞄准让目标落在中腰或笔尖。
# 窄通道先收拢弧度再截断，回笔只从第一笔实际抵达的点出发。
func ink_route(p: Vector2,q: Vector2,d: Vector2,reach: float,lock: bool,reverse:=false) -> PackedVector2Array:
	var length:=reach if reverse else p.distance_to(clip(p,p+d*reach))
	if lock:
		var dist:=p.distance_to(q)
		length=minf(length,dist*2.0 if 2.0*dist<=length else dist)
	var result:=PackedVector2Array()
	for scale: float in [1.0,0.5,0.16]:
		result=PackedVector2Array([q if reverse else p])
		for i in range(1,37):
			var goal:=Route.brush(p,d,length,i/36.0,reverse,scale)
			var point:=clip(result[-1],goal)
			result.append(point)
			if point.distance_squared_to(goal)>0.00001: break
		if result.size()==37: break
	return result

func _brush(c: Dictionary,route: PackedVector2Array,reverse: bool):
	var f:=_event(c,"brush",route[0],route[-1],Route.INK_END-Route.INK_START,c.v.x*U,
		c.alt if reverse else (4.25 if c.manual else c.v.y),Route.INK_END+0.085 if reverse else Route.INK_START)
	f.white=reverse
	f.path=PackedVector2Array([f.pos])
	f.route=route

func _write_ink(f: Dictionary,u: float,done: bool) -> bool:
	var count: int=f.route.size()-1
	var stop:=count if done else floori(u*count)
	while f.tick<stop:
		f.tick+=1
		var to: Vector2=f.route[f.tick]
		_pass(f,f.pos,to,f.r,f.power,f.met)
		f.pos=to
		f.path.append(to)
	if done:
		_trace(f,"inscription",f.pos,0.63,{"white":f.white,"path":f.path})
		_sound(f,"blade")
	return done

func _mortar(f: Dictionary,age: float,done: bool):
	var c: Dictionary=f.c
	var u:=sat_time((age-Route.FIRE)/(f.life-Route.FIRE)) if not f.rain else sat_time(age/f.life)
	f.pos=f.p.lerp(f.q,u)
	if not f.rain and c.alt and age>=Route.PEAK and f.tick==0:
		f.tick=1
		var top:=Route.arch(f.p,f.q,0.5,164.0)
		for j in 5:
			var goal:=clip(f.q,Route.cinder(f.q,c.dir,j))
			var coal:=_event(c,"mortar",f.pos,goal,0.47+j*0.076,62.0,c.alt)
			coal.rain=true
			coal.order=j
			coal.lift=top
		_trace(f,"firework",top,0.32)
		_sound(f,"fireball")
	if not done: return
	if f.rain:
		_pass(f,f.q,f.q,f.r,f.power,c.hit,2)
	else:
		for e in _targets(f,f.q,f.q,f.r):
			_strike(f,e,f.power)
			if not c.has("foe") and c.manual and not heavy(e) and f.q.distance_to(e.pos)<f.r*0.60 and e.hp>0:
				e.air_until=t+0.40
				e.suspended_until=maxf(e.get("suspended_until",0.0),t+0.40)
	_trace(f,"ember",f.q,0.48 if not f.rain else 0.32,{"rain":f.rain,"order":f.get("order",-1)})
	if not f.rain or f.order%2==0:
		_sound(f,"rock" if not f.rain else "fireball",0.51 if not f.rain else 0.09)

func first_pin(p: Vector2,q: Vector2,reach: float) -> Dictionary:
	return _find_pin({"c":{"reach":reach},"met":{}},p,q,true)

func _find_pin(f: Dictionary,p: Vector2,aim: Vector2,first: bool) -> Dictionary:
	var best: Dictionary={}
	var closest:=INF
	var reach: float=f.c.reach if first else 3*U
	for e in around(p,reach):
		if e.uid in f.met or p.distance_to(e.pos)>reach+e.radius: continue
		var dist:=aim.distance_squared_to(e.pos)
		if first and dist>(1.65*U+e.radius)**2: continue
		if dist<closest:
			best=e
			closest=dist
	return best

func _stitch(f: Dictionary,age: float) -> bool:
	var c: Dictionary=f.c
	if f.foe:
		if not f.tick and age>=0.185:
			f.tick=1
			_pass(f,f.p,f.q,21,2.6,f.met)
			_trace(f,"pin",f.q,0.29)
		if age>=0.53:
			_pass(f,f.p,f.q,36,2.4,{})
			_trace(f,"tighten",f.q,0.38,{"q":f.p})
			return true
		f.pos=f.p.lerp(f.q,sat_time(age/0.185))
		return false
	if not f.get("pull",false):
		var last: Vector2=f.thread[-1]
		if live(f.victim) and clear_line(last,f.victim.pos) and last.distance_to(f.victim.pos)<(c.reach if not f.tick else 3.0*U)+f.victim.radius:
			f.needle=f.victim.pos
		f.pos=last.lerp(f.needle,sat_time(age/Route.STITCH-f.tick))
		if age+0.00001<(f.tick+1)*Route.STITCH: return false
		f.thread.append(f.needle)
		f.tick+=1
		if live(f.victim) and f.pos.distance_to(f.victim.pos)<=f.victim.radius+21.0 and clear_line(last,f.victim.pos):
			f.met[f.victim.uid]=1
			_strike(f,f.victim,f.power)
			_trace(f,"pin",f.pos,0.26,{"a":last.angle_to_point(f.pos),"index":f.tick})
		if f.tick<f.limit and f.met:
			f.victim=_find_pin(f,f.needle,f.needle,false)
			if f.victim:
				f.needle=f.victim.pos
				return false
		f.pull=true
		f.at=f.tick*Route.STITCH+0.16
		f.left=f.tick
		if c.alt and casts.has(29) and is_equal_approx(casts[29].start,c.time):
			casts[29].pull_at=f.at
			casts[29].stitches=f.tick
	elif age>=f.at:
		if not c.alt: return true
		var a: Vector2=f.thread[f.left]
		var b: Vector2=f.thread[f.left-1]
		f.bound=[]
		_pass(f,a,b,32,c.alt,c.hit)
		_trace(f,"tighten",a,0.52,{"q":b,"a":a.angle_to_point(b),"bound":f.bound})
		_sound(f,"pin",0.10)
		f.left-=1
		f.pos=b
		f.at+=0.096
		if f.left==0: return true
	return false

func _gullet(f: Dictionary,age: float):
	var c: Dictionary=f.c
	f.pos=f.q
	var bite_time:=Route.BITE_AT if c.manual else 0.31
	if f.tick==0 and age+0.00001>=bite_time:
		f.tick=1
		f.eaten=0
		var swallowed:=PackedVector2Array()
		c.swallow=c.manual
		for e in _targets(f,f.q,f.q,f.r):
			if c.has("foe"):
				_strike(f,e,f.power)
				continue
			hit(e,c,f.power)
			if c.manual and e.tier=="fodder" and not e.has("prey") and e.hp<=0:
				f.eaten+=1
				swallowed.append(e.pos)
		c.swallow=false
		_trace(f,"gnash",f.q,0.38,{"food":swallowed})
		_sound(f,"cleave",0.42)
	elif f.tick==1 and c.alt and age+0.00001>=0.765:
		f.tick=2
		var count:=5+mini(f.eaten,3)
		for j in count:
			# 第一根永远对准指针。额外骨刺从左右交替补进，偶数根也不在中线开洞。
			var side:=1.0 if j%2 else -1.0
			var dist:=ceilf(j/2.0)/ceilf((count-1)/2.0)
			var dir: Vector2=c.dir.rotated(side*0.98*dist)
			var goal:=clip(f.q,f.q+dir*(4.45*U))
			var bone:=_event(c,"vomit",f.q,goal,0.37,19.0,c.alt,j*0.019)
			bone.index=j
			bone.throat=c.dir.angle()
		_trace(f,"expel",f.q,0.33,{"count":count})
		_sound(f,"jet",0.28)

func _advance(f: Dictionary,dt: float) -> bool:
	var c: Dictionary=f.c
	if c.n<21: return super._advance(f,dt)
	if c.has("foe"):
		if c.foe.hp<=0.0: return true
	elif c.n not in kit.live: return true
	var age: float=t-f.start
	if age<0: return false
	var done: bool=age+0.00001>=f.life
	var u:=sat_time(age/f.life)
	match f.kind:
		"heel": return _heel(f,age)
		"froth": _froth(f,age)
		"bubble": _bubble(f,done)
		"shear": _shear(f,age)
		"leaf":
			if _leaf(f,u): return true
		"magnet": _magnet(f,age)
		"lure": _lure(f,age,done)
		"guide": _guide(f,u,done)
		"parasol": _parasol(f,age,done)
		"petal","vomit":
			var q: Vector2=f.p.lerp(f.q,u)
			_pass(f,f.pos,q,f.r,f.power,c.hit)
			f.pos=q
		"brush": return _write_ink(f,u,done)
		"mortar": _mortar(f,age,done)
		"stitch": return _stitch(f,age)
		"gullet": _gullet(f,age)
	return done
