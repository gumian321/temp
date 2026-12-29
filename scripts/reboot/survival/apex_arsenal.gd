extends "res://scripts/reboot/survival/symbiosis_attacks.gd"
## 六级改写攻击。运动中的器官保留自己的位置、命中间隔和接续目标。
var timers:={}
var spawns:=[]
var wall_turns:=0
var stored_shield:=0

func _motor(n: int,p: Vector2,d: Vector2,span: float,style: String,range_px: float,power: float,cap:=4) -> Dictionary:
	var existing:=[]
	for m in motors:
		if m.n==n and m.style==style: existing.append(m)
	if existing.size()>=cap: motors.erase(existing[0])
	var next:={"n":n,"p":p,"d":d,"pivot":p,"start":t,"until":t+span,"due":t,"kind":style,
		"style":style,"r":range_px,"amp":power,"met":{},"count":0,"angle":d.angle()}
	motors.append(next)
	return next

func _spiral(n: int,p: Vector2,count: int,reach: float,width: float,power: float,off:=0.0,law:=Data.IDLE):
	for j in count:
		var axis:=Vector2.from_angle(off+j*TAU/count)
		ray(n,p,p+axis*reach,power,width,law)

func _rebound(n: int,p: Vector2,d: Vector2,reach: float,bounces: int,power: float):
	var start:=p
	for j in bounces+1:
		var end:=start+d*reach
		var wall: Dictionary=run.cave.wall_hit(start,end,2.0)
		if not wall.is_empty(): end=start.lerp(end,maxf(0.0,float(wall.time)-0.002))
		var width:=minf(142.0,74.0*pow(1.35,j)) if n==2 else 22.0
		ray(n,start,end,power,width)
		if n==2:
			for i in range(run.enemy_mgr.enemy_bullets.size()-1,-1,-1):
				var b: Dictionary=run.enemy_mgr.enemy_bullets[i]
				if not b.get("piercing",false) and gap(b.pos,start,end)<width:
					run.enemy_mgr.enemy_bullets.remove_at(i)
					run.evolution.charge(run,4)
		if wall.is_empty(): break
		wall_turns+=1
		d=d.bounce(wall.normal).normalized()
		start=end+wall.normal*3.0
		if n==10 and j<3: ray(n,start,start+d.rotated(0.40)*268,power*0.75,17)
		if n==2: burst(2,start,power,106.0)

func _hook_row(n: int,p: Vector2,d: Vector2,distance: float,width: float):
	var q:=clip(p,p+d*distance)
	for e in along(p,q,width):
		push(e,Vector2(e.pos).direction_to(p),p.distance_to(e.pos)*0.84,0.28)
		strike_target(n,e,p,1.24)
	trail(n,q,p,0.32,0,74)

func _hatch(p: Vector2,desired: int,maximum: int,linked:=false):
	var worms:=0
	for f in brood:
		if f.kind=="larva" and not f.c.has("foe"): worms+=1
	var c:=act(18)
	c.derived=true
	c.linked=linked
	_prepare_brood(c)
	for j in mini(desired,maximum-worms):
		var d:=Vector2.from_angle(j*2.4+t)
		var f:=_event(c,"larva",p,clip(p,p+d*180),1.9,14,1.3,j*0.035)
		f.d=d
		f.prey={}
		f.order=j

func grow(n: int,c: Dictionary,p: Vector2,q: Vector2,d: Vector2,lv: int):
	# 不会夺走移动控制的自动回撞和回钩。
	if n==2: _rebound(2,p,d,475,3 if lv>=6 else 1,1.36)
	if n==3 and c.get("awakened",false): _hook_row(n,p,d,350,56)
	if lv<6: return
	mature[n]=int(mature.get(n,0))+1
	var side:=d.orthogonal()
	if lv>=8:
		var repeats:=Data.overdrive_hits(lv)
		for i in mini(repeats,Data.EXTRA_LIMIT):
			defer_projection(n,q,0.51+0.07*maxi(0,repeats-Data.EXTRA_LIMIT),0.14*(i+1),Data.IDLE)
	match n:
		1:
			var held:=0
			for e in cone(p,d.angle(),360,1.22):
				if heavy(e): continue
				push(e,Vector2(e.pos).direction_to(q),q.distance_to(e.pos),0.21)
				strike_target(1,e,p,1.85)
				held+=1
				if held>=5: break
			_motor(1,q,d,0.68,"clamp",114,0.72,1)
		2:
			# 敞地也会从命中点折回第二道宽波。
			ray(2,q+d*73,p-d*90,1.72,98)
			burst(2,q,1.18,123)
		3:
			for j in [-1,0,1]: _hook_row(n,p,d.rotated(0.69*j),506,68)
		4:
			for j in [-1,1]: _motor(n,p,d*j,1.85,"orbit",126,1.1,2)
		5:
			for j in 3: _motor(n,p,d.rotated(j*TAU/3),2.1,"orbit",137,1.48,3)
			for j in 3: _motor(n,q,d,0.94,"wave",99+j*45,1.12,9).due=t+0.13+j*0.26
		6:
			ray(6,p,p+d*247,1.36,118)
			# 盾面拍中的虫群能提供少量蓄能，主要来源仍然是挡弹。
			if not around(p+d*86,154).is_empty(): counter(6,p)
		7:
			for line in wires:
				for other in wires:
					if is_same(line,other): continue
					var meet=Geometry2D.segment_intersects_segment(line.a,line.b,other.a,other.b)
					if meet!=null:
						residue(n,meet,143,3.1,1.3)
						break
			residue(n,q,94,1.6,0.92)
		8:
			residue(n,q,131,3.2,1.25)
			_spiral(n,q,7,174,25,0.66)
		9:
			var batch:=around(q,362,true)
			for j in mini(10,batch.size()):
				ray(n,q,batch[j].pos,1.28,23.0)
				batch[j].shared=t+1.4
		10:
			for j in [-2,-1,0,1,2]: _rebound(n,p,d.rotated(j*0.31),573,8,1.25)
		11:
			for j in [-1,0,1]:
				var lane:=clip(p,p+side*j*91)
				var finish:=ray(n,lane,lane+d*497,1.4,45)
				for x in 3: residue(n,lane.lerp(finish,(x+1)/3.0),63,3.0,0.82)
		12:
			var pierced:=0
			for e in along(p,clip(p,p+d*537),51):
				strike_target(n,e,p,1.95)
				if e.hp<=0: _spiral(n,e.pos,5,140,17,0.73)
				pierced+=1
				if pierced==8: break
			if cent.hp>=cent.max_hp and pierced:
				# 单针溢疗只能储备一次贴身容错。深渊吞食才会继续长出厚甲。
				cent.protect(1.1*pierced,12.0,0.18)
		13:
			for j in range(3):
				var wall:=clip(p,p+d.rotated(2.09*j)*365)
				_motor(n,wall,d,1.02,"wave",172,1.64,6).due=t+0.19+0.25*j
		14: _motor(n,q,d,1.17,"freeze",157,1.17)
		15: _motor(n,q,d,6.0,"saw",103,1.02)
		16:
			for j in 7:
				var place:=clip(q,q+d.rotated(j*TAU/6.0)*(0.0 if j==0 else (64.0 if j<3 else 129.0)))
				var m:=_motor(n,place,d,1.74,"spore",98,1.33,24)
				m.due=t+(0.36 if j==0 else (0.66 if j<=2 else 0.94))
		17: _motor(n,q,d,3.1,"drain",minf(330.0,c.v.x*U*1.65),0.56,2)
		18: _hatch(q,3,36)
		19:
			var pierced:=0
			for e in along(p,clip(p,p+d*515),51):
				_spiral(n,e.pos,4,229,22,1.18,0.63)
				pierced+=1
				if pierced>=3: break
		20:
			for j in [-1,0,1]:
				_motor(n,clip(p,p-side*j*104),d,2.43,"ghost",80,2.13,12).due=t+2.0
		21: _motor(n,q,d,3.6,"step",93,1.1,1)
		22: residue(n,q,164,3.0,1.34)
		23:
			for j in 6: _motor(n,p,d.rotated(TAU*j/6.0),1.9,"leaf",58,1.13,12)
		24: _motor(n,q,d,2.18,"pole",168,1.21,2)
		25:
			var lamps: Array[Vector2]=[]
			for j in 3: lamps.append(clip(q,q+d.rotated(TAU*j/3.0)*159))
			for j in 3:
				ray(25,lamps[j],lamps[(j+1)%3],1.68,44)
				_motor(n,lamps[j],d,2.41,"drain",197,0.76,3)
			cent.protect(8.0,6.0,0.24)
		26:
			trail(n,p,p,1.18,3,140.0)
			# 伞在挡弹以外也会把伞缘六枚外棘甩向前方。
			for j in range(6): ray(n,p,p+d.rotated((j-2.5)*0.37)*227,0.62,25)
		27:
			for j in [-1,1]:
				residue(n,clip(q,q+side*j*79),138,5.0,1.42)
			run.clear_enemy_bullets_in_radius(q,170.0)
			ray(n,q,nearest_point(q,395,d),2.3,58)
		28:
			for j in [-1,0,1]:
				var center:=clip(p,q+side*j*123)
				trail(28,p,center,0.36,0,83)
				_motor(28,center,d,1.0,"rain",123,1.7,6).due=t+0.36
		29:
			var met:=0
			for e in along(p,clip(p,p+d*562),80):
				push(e,Vector2(e.pos).direction_to(q),q.distance_to(e.pos),0.26)
				met+=1
				if met>=12: break
			_motor(n,q,d,0.84,"wave",145,1.42+met*0.23,2).due=t+0.28
		30:
			_motor(n,q,d,1.23,"gnash",minf(364.0,156.0+growth*1.2),2.6,3).due=t+0.70

func evolve_hit(n: int,e: Dictionary,c: Dictionary,p: Vector2):
	if n==9 and e.hp<=0 and not c.has("continued"):
		c.continued=true
		ray(n,p,nearest_point(p,339,cent.facing),1.32,31)
	if forge.grade[n]<6: return
	if e.get("shared",0.0)>t and t>=extra_cd.get("current",0.0):
		extra_cd.current=t+0.15
		for other in around(p,283):
			if not is_same(e,other) and other.get("shared",0.0)>t:
				strike_target(n,other,p,0.56)
	if n==18 and e.hp<=0 and spawns.size()<10: spawns.append(p)
	if n==1 and e.hp<=0:
		auto[1]=minf(auto.get(1,t+0.5),t+0.32)
	if n==22 and t>=extra_cd.get(22,0.0):
		extra_cd[22]=t+0.42
		var next:=nearest_point(p,203,cent.facing)
		residue(n,next,105,1.4,1.0)
		trail(22,p,next,0.22)
	if n==12 and e.hp<=0 and t>=extra_cd.get(12,0.0):
		extra_cd[12]=t+0.22
		_spiral(n,p,4,177,12,0.74)

func counter(n: int,p: Vector2):
	if n==6:
		stored_shield+=1
		if stored_shield<12: return
		stored_shield=0
		for e in around(p,358):
			var d:=p.direction_to(e.pos)
			var crushed:=push(e,d,196.0,0.29)
			strike_target(n,e,p,2.2)
			if not heavy(e) and crushed<191.0 and e.hp>0: run.damage_enemy(e,e.max_hp*0.35,"graft_6",0,1.0,false)
		burst(n,p,1.1,339)
	elif n==26:
		_spiral(26,p,12,264,20,1.07,t)
	else:
		ray(n,p,nearest_point(p,410,cent.facing),2.5,39)

func _seek(m: Dictionary,r: float) -> Dictionary:
	# 飞刃只需要一只最近的可达目标。先按距离排除，避免每帧给所有敌人测视线再排序。
	var best:=INF
	var target:={}
	var p: Vector2=m.p
	for e: Dictionary in run.enemy_mgr.enemies:
		var d:=p.distance_squared_to(e.pos)
		if d>=best: continue
		var reach: float=r+e.radius
		if d>reach*reach or not live(e) or m.met.has(e.uid) or not clear_line(p,e.pos): continue
		target=e
		best=d
	return target

func tick_motors(dt: float):
	for point in spawns:
		_hatch(point,2,48 if run.evolution.ranks[7]==3 else 36)
	spawns.clear()
	for j in range(motors.size()-1,-1,-1):
		var m: Dictionary=motors[j]
		if t>=m.until or m.n not in kit.live:
			motors.remove_at(j)
			continue
		var n: int=m.n
		var p: Vector2=m.p
		if m.style=="orbit":
			var speed:=7.3
			if n==4 and kit.original(n): speed*=clampf(1.0+cent.velocity.length()/375.0+absf(fold)*0.007,1.0,4.0)
			m.angle+=dt*speed
			m.p=clip(origin(n),origin(n)+Vector2.from_angle(m.angle)*m.r)
		if m.style in ["leaf","saw"]:
			var dest: Vector2=m.p+m.d*311
			var focus: Dictionary=m.get("pursuit",{})
			# 持续追踪同一活动靶的实时位置，每 80 毫秒重新索敌，撞墙仍由 clip 拦截。
			if t>=m.get("relock",0.0) or (focus and not live(focus)):
				focus=_seek(m,273)
				m.pursuit=focus
				m.relock=t+0.08
			if focus: dest=focus.pos
			elif m.style=="leaf" and t-m.start>0.72: dest=origin(n)
			var desired:=p.direction_to(dest)
			m.d=Vector2.from_angle(rotate_toward(m.d.angle(),desired.angle(),dt*(9.7 if n==23 else 6.3)))
			m.p=clip(p,p+m.d*dt*(516 if n==23 else 184))
		if t<m.due: continue
		m.due=t+0.19
		m.count+=1
		match m.style:
			"wave","spore","rain","gnash":
				burst(n,p,m.amp,m.r)
				if m.style in ["rain","spore"]: residue(n,p,m.r,2.42,0.77)
				if m.style=="rain": _spiral(n,p,8,178,21,0.82,t)
				if m.style=="gnash": trail(n,p,p,0.43,0,171)
				m.until=t
			"clamp": burst(1,p,m.amp,m.r)
			"ghost":
				ray(20,p,nearest_point(p,541,m.d),m.amp,m.r)
				m.until=t
			"pole":
				var v: Vector2=Vector2.from_angle(m.angle+(t-m.start)*3.0)*m.r
				var diff: Vector2=v.normalized().orthogonal()
				for i in range(-2,3):
					var a:=clip(p,p+v+diff*i*24)
					var b:=clip(p,p-v+diff*i*24)
					ray(24,a,b,0.62,21)
				for e in around(p,m.r):
					push(e,Vector2(e.pos).direction_to(p),47,0.16)
			"step","freeze":
				burst(n,p,m.amp,m.r)
				if m.count>=(15 if n==21 else 5):
					m.until=t
					continue
				var next:=_seek(m,307)
				if not next:
					m.until=t
					continue
				m.met[next.uid]=true
				m.p=next.pos
				if n==21: m.r=minf(268.0,m.r*1.12)
				trail(n,p,m.p,0.18,0,97)
			"drain":
				for e in around(p,m.r):
					if e.tier=="elite" and n==17:
						e.pos=clip(e.pos,Vector2(e.pos).move_toward(p,19.0),e.radius)
					else: push(e,Vector2(e.pos).direction_to(p),minf(62.0,p.distance_to(e.pos)),0.15)
					strike_target(n,e,p,m.amp)
					if n==17 and e.tier=="fodder" and e.hp>0 and not e.has("prey"):
						run.damage_enemy(e,(e.max_hp-e.hp)*0.024,"graft_17",0,1.0,false)
				if n==17:
					for g in run.gems:
						if p.distance_squared_to(g.pos)<m.r*m.r: g.magnetized=true
			"leaf","saw","orbit":
				for e in around(m.p,64.0 if m.style=="orbit" else m.r):
					strike_target(n,e,m.p,m.amp)
					if e.hp<=0:
						m.met[e.uid]=true
						if n==23: m.until=minf(m.start+4.0,m.until+0.22)
				if m.style=="saw" and t>=timers.get(15,0.0):
					for other in motors:
						if not is_same(other,m) and other.style=="saw" and p.distance_squared_to(other.p)<117.0**2:
							_spiral(n,p,6,216,22,0.91)
							timers[15]=t+0.6
							break
