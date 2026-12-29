extends "res://scripts/reboot/hunt/hunt_strikes.gd"
## 地面留置物、光路和拦截回收。使用洞窟碰撞边和真实敌弹路径。
const SilkCord = preload("res://scripts/reboot/hunt/hunt_cord.gd")
var wax: Array[Dictionary] = []
var wires: Array[Dictionary] = []
var links: Array[Dictionary] = []
var doors: Array[Dictionary] = []
var bolts: Array[Dictionary] = []
var deflect: Dictionary = {}
var wax_index := 0

func silk(c: Dictionary, p: Vector2, d: Vector2, target: Vector2):
	var tied: bool = c.manual and kit.level("A07")
	var mid := clip(p, p.move_toward(target, (5.4 if c.manual else 4.7)*U))
	var half := ((8.0 if c.manual else 6.0) + (0.0 if c.echo else kit.add("W07b"))) * U * 0.5
	var a := p if tied else clip(mid,mid-d.orthogonal()*half)
	var b := clip(p,p+d*minf(p.distance_to(mid)+half*0.48,kit.val("A07")*U-0.1)) if tied else clip(mid,mid+d.orthogonal()*half)
	var span := (4.0 if c.manual else 3.0) + (0.0 if c.echo else kit.add("W07a")) - (kit.val("A07",1) if tied else 0.0)
	var w := {"a":a,"b":b,"start":t,"until":t+span,"tied":tied,"c":c,"touch":-1.0,"mark":mid,"path":PackedVector2Array([a,b]),"rope":SilkCord.new()}
	if not tied:
		w.cast_from=p
		w.mid=mid
		w.wing=d.orthogonal()*half
	wires.append(w)
	if casts.has(7):
		casts[7].wire = w
	if not c.manual:
		var old := wires.filter(func(v): return not v.c.manual)
		if old.size() > 2:
			wires.erase(old.front())
	if not c.echo:
		kit.proc("W07a")
		kit.proc("W07b")
	if tied: kit.proc("A07")
	run.play_sfx("pin")

func thread_step(w: Dictionary):
	var previous: PackedVector2Array = w.path
	var age: float = t-w.start
	if w.has("cast_from") and age<0.78:
		# 从双梭所在节展开，在虫群另一侧兜回。留在地上的绊线继续切过后续踏入的敌人。
		var out := smoothstep(0.03,0.39,age)
		var back := smoothstep(0.39,0.71,age)
		var d := Vector2(w.cast_from).direction_to(w.mid)
		var mid: Vector2 = w.cast_from.lerp(w.mid,out)+d*(out-back)*74.0
		mid=clip(w.cast_from,mid)
		var wing := Vector2(w.wing).rotated(-0.76+out*1.42-back*0.66)*lerpf(0.50,1.0,smoothstep(0.01,0.13,age))
		w.a=clip(mid,mid-wing)
		w.b=clip(mid,mid+wing)
	if w.tied:
		w.a = origin(7)
		if not 7 in kit.live or w.a.distance_to(w.b) > kit.val("A07")*U or not clear_line(w.a,w.b):
			flash("snap",previous[0],0.28,{"to":w.b,"n":7})
			w.until = 0.0
			return
	var fade := clampf((w.until-t)*4.0,0,1)
	var start: Vector2 = w.a
	var follow := 0.0
	if w.tied:
		start += Vector2(-3,-16).rotated(heading(7))
		follow = 2*run.arms.tail_lag
	var along_line := Vector2(w.b)-start
	if w.tied and along_line.length_squared()>0.1:
		var bearing:=along_line.angle()
		# 只把这次转身的偏角留给滑扣。绊线命中仍走原本的逐节曲线。
		var change:=angle_difference(float(w.get("prev_angle",bearing)),bearing)
		w.tension=clampf(float(w.get("tension",0.0))*exp(-13.0*maxf(0.0,t-float(w.get("prev_time",t))))+change*4.6,-1,1)
		w.prev_angle=bearing
		w.prev_time=t
	var phase := 0.264+0.124*smoothstep(0,0.112,age)+0.202*smoothstep(0.1,0.91,age)+0.185*(1-fade)
	var bow := 0.12+0.08*(1-fade)+0.23*(1-smoothstep(0,0.097,age))
	var elapsed: float = t-w.touch
	var pinch := 8*cos(elapsed*51)*exp(-elapsed*9) if elapsed>=0 and elapsed<0.29 else 0.0
	var spot := clampf(start.distance_to(w.mark)/maxf(1,along_line.length()),0,1) if w.touch>=0 else 0.44
	# 命中和描线共用逐节模拟的折线。根部随甲节转动，过线只在触点附近弹动。
	var curve: PackedVector2Array = w.rope.track(start,w.b,t,"wire",phase,-1,bow,0.94,0.91,follow,0,pinch,spot)
	w.path = curve
	if age < 0.115:
		return
	var mid := start.lerp(w.b,0.5)
	var radius := along_line.length()*0.5 + 42.0
	for e in around(mid,radius,false,false):
		if w.c.hit.has(e.uid):
			continue
		var cross := false
		for k in curve.size()-1:
			if gap(e.pos,curve[k],curve[k+1]) <= e.radius + 13.0:
				cross = true
				break
		if not cross and previous.size()==curve.size():
			for i in curve.size():
				if gap(e.pos,previous[i],curve[i]) <= e.radius + 13.0:
					cross = true
					break
		if not cross or not clear_line(e.pos,Geometry2D.get_closest_point_to_segment(e.pos,w.a,w.b)):
			continue
		w.touch = t
		w.mark = e.pos
		w.c.hit[e.uid] = true
		hit(e,w.c,2.0 if w.c.manual else 1.55)
		if w.c.manual:
			slow(e,0.4,1.0)
		run.play_sfx("blade")

func resin(c: Dictionary, p: Vector2, d: Vector2, aim: Vector2):
	if c.get("volley",false):
		var frozen: bool = not c.echo and kit.level("A08")>0
		var distance := clampf(p.distance_to(aim),95.0,U*5.4)
		for side in [-1,0,1]:
			var q := clip(p,p+d*distance+d.orthogonal()*side*108.0)
			var delay := 0.20+0.05*absf(side)
			flash("jet",p,delay,{"to":q,"cold":frozen})
			later(delay,"splash",c,{"p":q,"a":d.angle(),"cold":frozen})
		return
	if not c.manual:
		var cap := 8 + (0 if c.echo else int(kit.add("W08a")))
		wax_index += 1
		wax.append({"p":p,"start":t,"until":t+4+(0 if c.echo else kit.add("W08a",1)), "lit":false,"idx":wax_index})
		if wax.size() > cap: wax.pop_front()
		if not c.echo and wax.size() > 8: kit.proc("W08a")
		return
	var cold := kit.level("A08") > 0
	var free := wax.filter(func(w): return not w.lit and t < w.until)
	if free.is_empty():
		for s in [-1,0,1]:
			var q := clip(p,p+d.rotated(0.18*s)*minf(4.25*U,p.distance_to(aim)+18.0))
			flash("jet",p,0.24,{"to":q,"cold":cold})
			later(0.235,"jet",c,{"p":p,"q":q,"cold":cold})
		return
	var pivot := 0
	for i in free.size():
		if aim.distance_squared_to(free[i].p) < aim.distance_squared_to(free[pivot].p):
			pivot = i
	var max_gap := U*(1.24+kit.add("W08b"))
	var first := pivot
	var end := pivot
	while first>0 and Vector2(free[first].p).distance_to(free[first-1].p)<=max_gap and clear_line(free[first].p,free[first-1].p):
		first -= 1
	while end+1<free.size() and Vector2(free[end].p).distance_to(free[end+1].p)<=max_gap and clear_line(free[end].p,free[end+1].p):
		end += 1
	if first < end: kit.proc("W08b")
	var order := range(first,end+1)
	if not cold:
		order.sort_custom(func(i,j): return absi(i-pivot)<absi(j-pivot))
	for j in order.size():
		var i: int = order[j]
		var delay := 0.1 * (mini(i-first,end-i) if cold else j)
		var root := (first if i-first<=end-i else end) if cold else pivot
		var w: Dictionary = free[i]
		w.lit = true
		w.until = t + delay + 0.09
		var prev: Vector2 = free[i+signi(root-i)].p
		later(delay,"fire",c,{"p":w.p,"from":prev,"cold":cold,"idx":j,"boom":false,"power":kit.val("A08",1) if cold else 1.5})
	if cold and end>first:
		var middle := float(first+end)*0.5
		var meet := Vector2(free[floori(middle)].p).lerp(free[ceili(middle)].p,0.5)
		later(0.1*(floori((end-first)*0.5)+1),"fire",c,{"p":meet,"from":meet,"cold":true,"idx":9,"boom":true,"power":kit.val("A08"),"burst":end-first>=3})

func lightning(c: Dictionary, p: Vector2, aim: Vector2):
	var reach := (6.0+(0.0 if c.echo else kit.add("W09a")))*U
	var choices := around(p,reach)
	if choices.is_empty():
		return
	choices.sort_custom(func(a,b): return aim.distance_squared_to(a.pos)<aim.distance_squared_to(b.pos))
	var one: Dictionary = choices.front()
	var others := around(one.pos,reach,true)
	var two := {}
	if others.size()>1: two = others.back()
	var solo: bool = c.manual and kit.level("A09")
	var pulse := 1.6
	var count := 1
	var spacing := 0.5
	var lead := 0.30
	if two.is_empty():
		spacing = 0.22
		count = int(kit.val("A09")) if solo else 1
		pulse = kit.val("A09",1) if solo else (2.4 if c.manual else 0.9)
		if c.manual: lead = 0.12
	elif c.manual:
		lead = 0.5
		count = 4 + floori(kit.add("W09b") / 0.5)
		pulse = kit.val("A09",2) if solo else 0.9
	var bridge := {"one":one,"two":two,"start":t,"until":t+lead+(count-1)*spacing+0.15,"fire":-5.0,"reach":reach,"origin":p,
		"solo":solo and two.is_empty(),"lead":lead,"step":spacing,"beats":count,"index":-1}
	links.append(bridge)
	if not c.echo: kit.proc("W09a")
	if solo: kit.proc("A09")
	for i in count:
		later(lead+i*spacing,"pulse",c,{"bridge":bridge,"power":pulse,"index":i})

func field_task(row: Dictionary):
	var c: Dictionary = row.c
	match row.kind:
		"splash":
			flash("fire",row.p,0.49,{"from":row.p,"cold":row.cold,"boom":false,"idx":0,"n":8,"r":96.0})
			for e in around(row.p,96.0):
				if c.hit.has(e.uid): continue
				c.hit[e.uid]=true
				hit(e,c,2.0 if c.manual else 1.85)
				slow(e,0.35,0.65)
			run.play_sfx("fireball")
		"pulse":
			var bridge: Dictionary = row.bridge
			var one: Dictionary = bridge.one
			var two: Dictionary = bridge.two
			if not live(one):
				var replacement := around(bridge.origin,bridge.reach,true)
				if replacement.is_empty(): return
				one = replacement[0]
				bridge.one=one
			if not two.is_empty() and (not live(two) or two.uid==one.uid or Vector2(one.pos).distance_to(two.pos) > bridge.reach+one.radius+two.radius or not clear_line(one.pos,two.pos)):
				var choices := around(one.pos,bridge.reach,true)
				two = choices.back() if choices.size()>1 else {}
				bridge.two = two
			bridge.fire = t
			bridge.index = row.index
			if two.is_empty():
				var beat: int = row.index+1 if bridge.get("solo",false) else 0
				flash("strike",one.pos,0.28,{"beat":beat,"n":9})
			var affected := [one] if two.is_empty() else along(one.pos,two.pos,25.0)
			# 主桥两侧选最远的分支，电弧同时贯穿沿途目标。交叉点每跳只记一次。
			if not two.is_empty():
				var struck := {}
				for e in affected: struck[e.uid]=true
				var count := 0
				for e in around(one.pos,bridge.reach,true).slice(1).slice(0,64):
					if struck.has(e.uid): continue
					var from: Vector2 = two.pos if count%2 and clear_line(two.pos,e.pos) and Vector2(two.pos).distance_to(e.pos)<bridge.reach else one.pos
					flash("fork",from,0.29,{"n":9,"to":e.pos,"seed":e.uid})
					for v in along(from,e.pos,21.0):
						if not struck.has(v.uid):
							struck[v.uid]=true
							affected.append(v)
					count+=1
					if count>=(6 if c.manual else 4): break
			for e in affected: hit(e,c,row.power)
			if row.index >= 4: kit.proc("W09b")
			run.play_sfx("arc")
		"jet":
			flash("burst",row.q,0.44,{"style":"ice" if row.cold else "wax","a":Vector2(row.p).angle_to_point(row.q),"n":8})
			for e in along(row.p,row.q,42.0):
				if c.hit.get(e.uid,0) < 2:
					c.hit[e.uid] = c.hit.get(e.uid,0)+1
					hit(e,c,1.0)
		"fire":
			var radius := 166.0 if row.boom else 89.0
			flash("fire",row.p,0.55,{"from":row.from,"cold":row.cold,"boom":row.boom,"idx":row.idx,"n":8,"r":radius})
			if row.boom:
				impact(row.p,radius,0.0,"cold",0.53)
				kit.proc("A08")
			for e in around(row.p,radius):
				if not row.boom:
					if c.hit.get(e.uid,0)>=3: continue
					c.hit[e.uid] = c.hit.get(e.uid,0) + 1
				hit(e,c,row.power)
				if row.boom: c.hit[e.uid]=3
			if row.get("burst",false):
				# 四摊以上的冰焰交汇后继续向外迸射。中心吃过爆发的敌人不重复结算。
				for j in 7:
					var dir := Vector2.from_angle(TAU*j/7+0.38)
					var q := clip(row.p,row.p+dir*260)
					flash("jet",row.p,0.22,{"to":q,"cold":true,"spray":true})
					later(0.22,"splash",c,{"p":q,"cold":true})

func prism(c: Dictionary, p: Vector2, dir: Vector2):
	var dist := ((9 if c.manual else 7) + (0.0 if c.echo else kit.add("W10a"))) * U
	if not c.echo: kit.proc("W10a")
	for lane: int in ([0,-1,1,-2,2] if c.manual else [0,-1,1]):
		bolts.append({"p":p,"dir":dir.rotated(lane*0.30),"c":c,"left":dist,"ref":false,"fork":false,"blade":false,
			"speed":842.0 if c.manual else 705.0,"trail":[p],"dead":false,"lane":lane})

func bounce_dirs(dir: Vector2, normal: Vector2, fork: bool) -> Array:
	var out := dir.bounce(normal).normalized()
	if not fork:
		return [out]
	var angle := deg_to_rad(kit.val("A10")*0.5)
	return [out.rotated(-angle),out.rotated(angle)]

func bolt_step(o: Dictionary,dt: float):
	var c: Dictionary = o.c
	var step := minf(o.left, o.speed*dt)
	var q: Vector2 = o.p + o.dir*step
	var wall: Dictionary = run.cave.wall_hit(o.p, q, 1.0)
	if not wall.is_empty():
		q = o.p.lerp(q,wall.time)
	o.trail.append(o.p)
	if o.trail.size()>6: o.trail.pop_front()
	for e in along(o.p,q,10.0 if o.blade else 21.0):
		if c.hit.has(e.uid): continue
		c.hit[e.uid] = true
		var power := 1.6
		if o.blade: power = c.power
		elif c.manual: power = 3.5 if o.ref else 2.4
		if o.ref and not c.echo:
			power += kit.add("W10b")
			kit.proc("W10b")
		if o.fork: power *= o.fraction
		hit(e,c,power)
		if o.blade:
			flash("reverse_cut",e.pos,0.28,{"a":o.dir.angle(),"n":4})
			o.dead = true
			return
	o.left -= Vector2(o.p).distance_to(q)
	o.p = q
	if not wall.is_empty():
		flash("flint",q,0.29,{"a":o.dir.angle(),"n":4 if o.blade else 10,"strong":true})
		o.dead = true
		if o.ref or o.blade or o.left<=0.1:
			return
		var fork: bool = not c.echo and kit.level("A10") > 0
		var reflected := bounce_dirs(o.dir,wall.normal,fork)
		flash("refract",q,0.33,{"a":o.dir.angle(),"n":10,"normal":wall.normal,"rays":reflected,"span":minf(77.0,o.left),"speed":o.speed})
		for d in reflected:
			var next := o.duplicate(false)
			next.merge({"p":q+wall.normal*1.2,"dir":d,"ref":true,"fork":fork,"trail":[q],
				"dead":false,"fraction":kit.val("A10",1)*0.01},true)
			bolts.append(next)
		if fork: kit.proc("A10")
		run.play_sfx("laser")

func intercept(b: Dictionary, p: Vector2, q: Vector2) -> bool:
	if b.get("piercing",false): return false
	if not deflect.is_empty() and t < deflect.until and deflect.limit>0:
		var at := Geometry2D.get_closest_point_to_segment(deflect.p,p,q)
		if at.distance_to(deflect.p)<=deflect.r+8 and absf(angle_difference(deflect.a,Vector2(deflect.p).angle_to_point(at))) <= PI/3.0+0.05:
			deflect.limit -= 1
			flash("flint",at,0.27,{"a":b.vel.angle(),"n":4,"strong":true})
			if kit.level("A04"):
				deflect.clipped = t
				deflect.point = at
				deflect.incident = b.vel.angle()
				flash("pluck",at,0.163,{"a":b.vel.angle(),"n":4})
				var c: Dictionary = deflect.c.duplicate(false)
				c.hit = {}
				c.power = kit.val("A04")
				bolts.append({"p":at,"dir":-b.vel.normalized(),"c":c,"left":5*U,"ref":false,"fork":false,
					"speed":646.0,"trail":[at],"intercept_at":at,"blade":true,"dead":false})
				kit.proc("A04")
			return true
	for door in doors:
		var side := Vector2.from_angle(door.a).orthogonal()*84
		if gap(q,door.p-side,door.p+side)<=15 or gap(door.p,p,q)<=15 or Geometry2D.segment_intersects_segment(p,q,door.p-side,door.p+side) != null:
			kit.proc("A06")
			# 绘制用的是局部 +Y。Vector2.orthogonal() 指向局部 -Y，直接点乘会压到另一扇。
			var flank := 1 if (q-Vector2(door.p)).rotated(-float(door.a)).y>=0 else -1
			door[flank] = t
			flash("flint",q,0.22,{"a":b.vel.angle(),"n":6,"strong":true})
			return true
	if kit.original(6) and doors.is_empty() and t>=expiry.get("guard",0.0) and gap(origin(6),p,q)<=99:
		var arc := absf(angle_difference(heading(6),origin(6).angle_to_point(p)))
		if arc <= deg_to_rad(50.0 + kit.add("W06b") * 0.5):
			kit.charge = mini(3+int(kit.add("W06a")),kit.charge+(2 if echoes(6) else 1))
			expiry.guard = t+0.30*tempo(6)
			kit.proc("W06a")
			kit.proc("W06b")
			flash("flint",q,0.29,{"a":b.vel.angle(),"n":6,"strong":true})
			run.play_sfx("coil")
			return true
	return false

func fields(dt: float):
	for list in [wax,wires,links,doors]:
		for i in range(list.size()-1,-1,-1):
			if list[i].until <= t:
				list.remove_at(i)
	for w in wires:
		thread_step(w)
	for w in wax:
		for e in around(w.p,29.0,false,false):
			slow(e,0.25,0.17)
	for i in range(bolts.size()-1,-1,-1):
		var o := bolts[i]
		bolt_step(o,dt)
		if o.dead or o.left<=0.1:
			bolts.remove_at(i)
