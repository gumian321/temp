extends "res://scripts/reboot/hunt/hunt_fields.gd"
## 外环猎物和移植器官共用轨迹、落点及碰撞。宿主决定受击方，不复制两套判定。
var brood: Array[Dictionary] = []
const BROOD_REACH := [5.0,4.6,4.0,4.5,5.0,5.2,5.2,6.2,6.0,5.0,
	5.8,5.1,4.14,5.1,5.8,3.45,5.8,6.8,5.8,5.4]

func brood_reach(n: int) -> float:
	if n in [11,13,23,26]: return Book.brood_values(kit,n).x*U
	return BROOD_REACH[n-11]*U

func _event(c: Dictionary, kind: String, p: Vector2, q: Vector2, span: float, radius: float, power: float, delay := 0.0) -> Dictionary:
	var f := {"c":c,"kind":kind,"p":p,"q":q,"pos":p,"d":p.direction_to(q),"r":radius,
		"power":power,"start":t+delay,"life":span,"met":{},"tick":0}
	brood.append(f)
	return f

func _targets(f: Dictionary, p: Vector2, q: Vector2, radius: float) -> Array:
	if f.c.has("foe"):
		var h: Vector2 = cent.head
		if gap(h,p,q)<=radius+14.0 and clear_line(p,h):
			return [{"pos":h,"uid":-1,"radius":14.0}]
		return []
	return around(p,radius,true) if p==q else along(p,q,radius)

func _strike(f: Dictionary, e: Dictionary, power: float):
	if f.c.has("foe"):
		run.hit_player(f.c.foe.damage*power*0.42,f.pos,"quarry")
	else:
		hit(e,f.c,power)

func _brood_burst(f: Dictionary, p: Vector2, r: float, power: float, draw_in := false):
	var c: Dictionary = f.c
	for e in _targets(f,p,p,r):
		if power>0: _strike(f,e,power)
		if not draw_in: continue
		var dist := minf(c.v.y*U,p.distance_to(e.pos))
		if c.has("foe"):
			cent.move_head(cent.head.move_toward(p,dist*0.73))
			cent.motion.record_trail(cent)
		else:
			push(e,Vector2(e.pos).direction_to(p),dist,0.32)
	# 一个接触只产生一组反馈。保留现有伤害、牵引与判定顺序。
	var shape := "saw" if c.n==15 else ("seed" if c.n==16 else ("infall" if draw_in else "sink"))
	flash("brood",p,0.36,{"n":c.n,"shape":shape,"r":r,"enemy":c.has("foe"),
		"q":f.get("previous",p),"a":f.d.angle(),"tick":f.tick,"alt":c.alt>0.0,"giant":f.get("giant",false),
		"locked":not f.get("clamped",{}).is_empty()})

func _mark(c: Dictionary, shape: String, p: Vector2, q: Vector2, r: float, life := 0.25):
	flash("brood",p,life,{"q":q,"r":r,"n":c.n,"enemy":c.has("foe"),"shape":shape})

func _needle(c: Dictionary, p: Vector2, q: Vector2):
	var limit := maxi(1,int(c.alt))
	var fed := false
	var pierces := PackedVector2Array()
	var marks := PackedVector2Array()
	for e in along(p,q,19.0):
		pierces.append(e.pos)
		var marked: bool = c.manual and e.get("bleed_end",0.0)>t
		hit(e,c,(5.0 if marked else 3.0) if c.manual else c.v.x)
		if not c.manual:
			if e.hp>0:
				e.bleed_end=t+4.0
			else:
				# 单针击杀小虫时把血印溅给身旁猎物，抽髓仍然有目标。不会递归引爆。
				_mark(c,"burst",e.pos,e.pos,1.75*U)
				for other in around(e.pos,1.75*U):
					hit(other,c,1.55)
					if other.hp>0: other.bleed_end=t+4.0
		elif marked:
			marks.append(e.pos)
			e.bleed_end=0.0
			if not fed:
				fed=true
				cent.heal(c.v.y)
		limit-=1
		if not limit:
			q=e.pos
			break
	if fed:
		# 抽血口可以有多个。治疗在首枚血印处结算，脉冲只回压一次。
		flash("brood",marks[0],0.41,{"n":12,"shape":"siphon","marks":marks,"root":p,"q":cent.head,"r":14,"enemy":false})
	flash("brood",p,0.31,{"n":12,"q":q,"r":15,"shape":"needle","enemy":false,"pierces":pierces,"alt":c.alt>0})

func _frost(c: Dictionary, p: Vector2, d: Vector2):
	var victims := cone(p,d.angle(),4.5*U,0.86)
	var ice := []
	var shards := {}
	var source := {}
	for e in victims:
		var frozen: bool = c.manual and e.get("frost_end",0.0)>t
		hit(e,c,(2.5+c.v.y if frozen else 2.5) if c.manual else 1.6)
		if not c.manual:
			e.frost_end=t+2.0
			slow(e,c.v.x*0.01,2.0)
		elif frozen:
			e.frost_end=0.0
			ice.append(e)
	for e in ice:
		_mark(c,"burst",e.pos,e.pos,81.2 if c.alt else 46.0)
		if c.alt:
			for other in around(e.pos,c.alt*U):
				if e.uid==other.uid: continue
				if not shards.has(other.uid):
					shards[other.uid]=other
					source[other.uid]=e.pos
				elif Vector2(other.pos).distance_squared_to(e.pos)<Vector2(other.pos).distance_squared_to(source[other.uid]):
					source[other.uid]=e.pos
	# 记录这次实际溅射的起止点。击杀或击退后不再从移动的敌人身上取位置。
	var paths := PackedVector2Array()
	for e in shards.values():
		paths.append(source[e.uid])
		paths.append(e.pos)
		hit(e,c,1.2)
	_mark(c,"fan",p,p+d*4.5*U,0.86,0.42)
	if not paths.is_empty():
		flash("brood",p,0.47,{"q":p,"r":c.alt*U,"n":14,"enemy":false,"shape":"hail","path":paths})

func _mine(c: Dictionary, p: Vector2, q: Vector2, giant := false):
	var f := _event(c,"spore",p,q,0.35 if giant else 4.0,(2.4 if giant else c.v.x)*U,3.8 if giant else c.v.y)
	f.giant=giant

func _cross(c: Dictionary, p: Vector2, q: Vector2, d: Vector2):
	var first := -2
	if not c.has("foe"):
		var found := along(p,c.end,15)
		if not found.is_empty():
			var victim: Dictionary = found.front()
			first=victim.uid
			q=victim.pos
			hit(victim,c,4.0 if c.manual else 2.4)
		elif not c.manual: q=c.end
	elif gap(cent.head,p,q)<29 and clear_line(p,cent.head):
		run.hit_player(c.foe.damage*1.2,p,"quarry")
	flash("brood",p,0.25,{"q":q,"r":15,"n":19,"enemy":c.has("foe"),"shape":"needle","fork":c.alt>0.0})
	var crossed := {first:true}
	for s in [-1,1]:
		for turn in ([-0.65,0.65] if c.alt else [0.0]):
			var dest := clip(q,q+d.orthogonal().rotated(turn)*s*c.v.x*U)
			var ray := _event(c,"splinter",q,dest,0.32 if c.has("foe") else 0.10,18,c.alt if c.alt else (3.0 if c.manual else c.v.y))
			ray.met=crossed

func _image(c: Dictionary, p: Vector2, q: Vector2, side: int):
	var start := clip(p,p+p.direction_to(q).orthogonal()*side*122.0)
	if not clear_line(start,q): start=p
	var end := clip(start,q+start.direction_to(q)*90.0)
	var f := _event(c,"shade",start,end,c.v.x+0.22,30,(2.6 if side else c.alt) if c.manual else c.v.y)
	f.delay=c.v.x
	f.side=side
	f.crossing=q

func _prepare_brood(c: Dictionary):
	var n: int = c.n
	var foe := c.has("foe")
	var manual: bool = c.manual
	var keys := Book.specific(n)
	var v := Book.brood_values(kit,n,foe or c.echo)
	c.v=v
	c.alt=kit.val(keys[2]) if manual and not foe else 0.0
	if not foe and not c.echo:
		kit.proc(keys[0])
		kit.proc(keys[1])
		if c.alt: kit.proc(keys[2])

func cast_brood(c: Dictionary, p: Vector2, aim: Vector2):
	_prepare_brood(c)
	var n: int=c.n
	var foe := c.has("foe")
	var manual: bool=c.manual
	var v: Vector2=c.v
	var d := p.direction_to(aim)
	if d.is_zero_approx(): d=Vector2.RIGHT
	var length: float = c.reach if foe else (v.x*U if n in [11,13] else brood_reach(n))
	var end := clip(p,p+d*length)
	var q := clip(p,p.move_toward(aim,length))
	c.end=end
	match n:
		11:
			_event(c,"ridge",p,end,0.48,v.y*U,4.0 if manual else 2.0)
			if c.alt:
				var back := _event(c,"ridge",end,p,0.42,v.y*U,c.alt,0.49)
				back.reverse=true
		12:
			if foe:
				if gap(cent.head,p,end)<34 and clear_line(p,cent.head):
					_event(c,"blood",p,cent.head,0.87,length,3.4)
				_mark(c,"needle",p,end,19)
			else: _needle(c,p,end)
		13:
			c.drum_dir=d.angle()
			for i in (3 if manual else 1):
				_event(c,"drum",p,p,0.38,length,1.5 if manual else 1.6,i*0.36)
		14:
			if foe:
				_event(c,"chill",p,end,0.91,length,2.3)
				_mark(c,"fan",p,end,0.86)
			else: _frost(c,p,d)
		15:
			var wheel := _event(c,"wheel",p,q if manual else end,1.17 if manual else 0.39,v.y*U,v.x)
			wheel.travel=0.39
		16:
			if foe:
				for side in [-1,0,1]:
					_mine(c,p,clip(p,q+side*d.orthogonal()*141))
			else:
				if manual:
					for f in brood:
						if f.kind=="spore" and not f.c.has("foe"): f.life=minf(f.life,t-f.start+0.05)
				_mine(c,p,q,manual)
		17:
			var hole := _event(c,"sand",p,q,(0.76+c.alt) if manual else 0.46,v.x*U,1.8)
			hole.pos=q
		18:
			var count := 3 if foe else (8 if manual else int(v.x))
			for j in count:
				var larva := _event(c,"larva",p,q,1.4,12,2.5 if foe else v.y,j*0.055)
				larva.d=d.rotated((j-1)*0.54 if foe else (1 if j%2==0 else -1)*(0.51+j*0.11))
				larva.prey={}
				larva.order=j
		19: _cross(c,p,q,d)
		20:
			if manual:
				_image(c,p,q,-1)
				_image(c,p,q,1)
			if not manual or c.alt: _image(c,p,q,0)

func _larva(f: Dictionary, dt: float) -> bool:
	var foe: bool = f.c.has("foe")
	var prev: Vector2 = f.pos
	var target: Vector2 = cent.head if foe else f.q
	if not foe:
		if not live(f.prey) and t>=f.get("seek",0.0):
			f.seek=t+0.1
			var best := INF
			for e in around(prev,6.5*U):
				if e.uid in f.met: continue
				var score: float = target.distance_squared_to(e.pos) if f.met.is_empty() else prev.distance_squared_to(e.pos)
				if score<best:
					f.prey=e
					best=score
		if live(f.prey): target=f.prey.pos
	if prev.distance_to(target)>0.1:
		# 敌方幼虫只在出鞘之初修正航向，飞离预警扇面后不再掉头。
		var steering := 11.5
		if foe: steering=1.52*(1.0-smoothstep(0.12,0.43,t-f.start))
		f.d=Vector2.from_angle(rotate_toward(f.d.angle(),prev.angle_to_point(target),dt*steering))
	f.pos=prev+f.d*dt*(258 if foe else 474)
	if not clear_line(prev,f.pos,2.0): return true
	for e in _targets(f,prev,f.pos,f.r):
		if e.uid in f.met: continue
		_strike(f,e,f.power)
		f.met[e.uid]=true
		if not f.c.alt: return true
		if f.met.size()>=2:
			flash("brood",f.pos,0.145,{"n":18,"enemy":false,"shape":"rebite","q":f.pos,"a":f.d.angle()})
			return true
		flash("brood",prev,0.32,{"n":18,"enemy":false,"shape":"shell","q":prev,"a":f.d.angle(),"order":f.order})
		f.turn=prev
		f.bite_at=t
		f.old_dir=f.d.angle()
		f.power*=f.c.alt
		f.prey={}
		f.seek=t
		break
	return false

func _pulse(f: Dictionary):
	var c: Dictionary = f.c
	if not c.has("foe") or live(c.foe):
		f.pos=c.foe.pos if c.has("foe") else origin(13)
	var contact := PackedVector2Array()
	for e in _targets(f,f.pos,f.pos,f.r):
		var dist: float = f.pos.distance_to(e.pos)
		if dist<U:
			if c.alt:
				contact.append(e.pos)
				if not c.has("foe"):
					e.hunt_front_until=maxf(t+0.216,e.get("hunt_front_until",0.0))
					e.hunt_beat=t
				_strike(f,e,c.alt)
			continue
		_strike(f,e,c.v.y if not c.manual and dist>f.r*0.5 else f.power)
	flash("brood",f.pos,0.4,{"n":13,"shape":"ring","enemy":c.has("foe"),"q":f.pos,"r":f.r,
		"fill":c.alt>0.0,"hits":contact,"a":float(c.get("drum_dir",0.0))})

func _sweep(f: Dictionary, u: float):
	var prev: Vector2 = f.pos
	f.pos=f.p.lerp(f.q,u)
	for e in _targets(f,prev,f.pos,35.0 if f.kind=="wheel" else f.r):
		if e.uid in f.met: continue
		f.met[e.uid]=true
		_strike(f,e,f.power)

func _advance(f: Dictionary, dt: float) -> bool:
	var age: float=t-f.start
	var c: Dictionary=f.c
	if c.has("foe"):
		if c.foe.hp<=0: return true
	elif c.n not in kit.live: return true
	if age<0: return false
	var done: bool = age+0.00001>=f.life
	match f.kind:
		"ridge": _sweep(f,minf(1.0,age/f.life))
		"shade":
			if age>=f.delay: _sweep(f,minf(1.0,(age-f.delay)/0.22))
			if done and c.alt>0 and f.side==0 and Vector2(f.q).distance_to(f.crossing)>3.0:
				_mark(c,"split_spine",f.crossing,f.q,10,0.25)
		"blood":
			f.p=c.foe.pos
			f.pos=cent.head
			if f.p.distance_to(f.pos)>f.r or not clear_line(f.p,f.pos): return true
			if done:
				_strike(f,{},f.power)
				c.foe.hp=minf(c.foe.max_hp,c.foe.hp+36.0)
				_mark(c,"siphon",f.pos,f.p,16)
		"drum":
			if f.tick==0:
				_pulse(f)
				f.tick=1
		"chill":
			if f.tick==0 or done:
				f.tick=1
				var h: Vector2 = cent.head
				if h.distance_to(f.p)<f.r+14 and absf(angle_difference(f.d.angle(),f.p.angle_to_point(h)))<0.86 and clear_line(f.p,h):
					_strike(f,{},f.power)
				if done: _mark(c,"fan",f.p,f.q,0.86)
		"wheel":
			if f.tick==0: _sweep(f,minf(1.0,age/f.travel))
			while c.manual and f.tick<4 and age>=f.travel+f.tick*0.23:
				f.previous=f.pos
				if c.alt:
					f.clamped={}
					var near := around(f.pos,3.0*U,true)
					if near:
						f.pos=f.pos.move_toward(near[0].pos,c.alt)
						if f.pos.distance_to(near[0].pos)<f.r:
							f.clamped=near[0]
							near[0].hunt_front_until=maxf(t+0.25,near[0].get("hunt_front_until",0.0))
				f.last_contact=t
				_brood_burst(f,f.pos,f.r,1.9 if c.has("foe") else 0.85)
				f.tick+=1
		"spore":
			f.pos=f.p.lerp(f.q,minf(1.0,age/0.31))
			if not done and age>(0.72 if c.has("foe") else 0.4):
				done=not _targets(f,f.q,f.q,0.72*U).is_empty()
			if done:
				_brood_burst(f,f.q,f.r,f.power)
				if f.giant and c.alt:
					for s in [-1,1]: _mine(c,f.q,clip(f.q,f.q+s*f.d.orthogonal()*c.alt*U))
		"sand":
			if f.tick==0:
				_brood_burst(f,f.q,f.r,0.0 if c.has("foe") else (0.45 if c.manual else f.power),true)
				f.tick=1
			if c.manual and f.tick==1 and age>=0.55:
				_brood_burst(f,f.q,1.9*U,4.2)
				f.tick=2
			while c.alt and f.tick<5 and age>=0.55+(f.tick-1)*c.alt/3:
				_brood_burst(f,f.q,f.r,0.55,true)
				f.tick+=1
		"larva":
			if _larva(f,dt): return true
		"splinter":
			if done:
				_sweep(f,1.0)
				_mark(c,"skewer",f.p,f.q,f.r,0.29)
	return done

func brood_step(dt: float):
	# 孢雷分裂时只追加到末尾。新分支留给下一帧，避免同帧连锁。
	for i in range(brood.size()-1,-1,-1):
		if _advance(brood[i],dt): brood.remove_at(i)
