extends "res://scripts/reboot/hunt/hunt_deep.gd"
## 物理接触点也交给骨架作动作终点。投掷物在飞行时脱离器官，回收后才重绘原挂位。
const MANUAL_TIME := [0,0.78,0.54,0.70,0.61,0.94,0.74,0.61,0.60,0.70,0.47,0.62,0.42,1.06,0.55,0.86,0.50,0.81,0.73,0.47,0.66,
	0.91,0.68,0.79,0.89,0.70,1.22,0.85,0.87,0.89,0.92]
const AUTO_TIME := [0,0.47,0.38,0.53,0.51,0.59,0.38,0.46,0.30,0.42,0.43,0.49,0.31,0.45,0.40,0.46,0.37,0.49,0.46,0.36,0.56,
	0.44,0.48,0.49,0.51,0.53,0.44,0.61,0.62,0.58,0.71]
const Sweeps = preload("res://scripts/reboot/hunt/hunt_sweeps.gd")
var sweeps := Sweeps.new()
var next_find := {}
var captive := {}
var tail_lag := 0.0

func available(n: int) -> bool:
	if n == 0: return true
	if n not in kit.live: return false
	return not cent.is_segment_overheated(anchor_index(n))

func cast(aim: Vector2) -> bool:
	var n := kit.focus
	if not run.active or run.paused or not aim.is_finite() or cent.is_coiling() or cent.is_dashing() or not rush.is_empty():
		return false
	if not available(n):
		run.announce("这一节正在散热",1.0)
		return false
	if left(n)>0.001:
		run.actives.denied_at = t
		run.announce("%s  ·  %.1f 秒后就绪" % [Book.bug(n).active, left(n)],0.65)
		return false
	if n == 9 and around(origin(n),U*(6+kit.add("W09a"))).is_empty():
		run.announce("雷枝冠附近还没有猎物",1.3)
		return false
	if aim.distance_squared_to(origin(n))<1.0:
		aim = origin(n) + Vector2.from_angle(heading(n))*150.0
	ready[n] = t + cooldown(n)
	run.actives.last_cast = t
	run.actives.last_axis = origin(n).direction_to(aim)
	run.actives.casts += 1
	run.actives.denied_at = -1.0
	run.play_sfx(TONES[n])
	if not n:
		return bite(true,aim)
	if n==1:
		# 预备合钳时保留钳口内的目标，自动合钳不能先一步抢掉本次右键。
		for i in range(tasks.size()-1,-1,-1):
			if tasks[i].kind=="clamp" and not tasks[i].c.manual: tasks.remove_at(i)
		expiry.windup = t+0.33
		for e in claws(origin(1).angle_to_point(aim),true,false):
			if not heavy(e): e.suspended_until=maxf(e.get("suspended_until",0.0),t+0.32)
	execute(act(n,true),aim)
	return true

func claws(a: float, manual: bool, echo: bool) -> Array:
	var p := origin(1)
	var reach := (4.9 if manual else 3.45)*U
	var half: float = ((3.8 if manual else 2.72) + (0 if echo else kit.add("W01a")*0.5))*U
	var enemies := []
	for e in around(p,Vector2(reach,half).length(),true):
		var rel := (Vector2(e.pos)-p).rotated(-a)
		if rel.x>=-e.radius-26.0 and rel.x<=reach+e.radius and absf(rel.y)<=half+e.radius:
			enemies.append(e)
	return enemies

func _close(c: Dictionary, a: float):
	var victims := claws(a,c.manual,c.echo)
	var d := Vector2.from_angle(a)
	if c.manual and kit.level("A01"):
		for e in victims:
			if heavy(e): continue
			captive = {"e":e,"c":c,"until":t+kit.val("A01"),"met":{}}
			e.suspended_until = captive.until
			e.hunt_front_until = captive.until
			kit.proc("A01")
			if casts.has(1):
				casts[1].hold = true
				casts[1].caught = t
				casts[1].life = kit.val("A01")+0.63
			break
	for e in victims:
		if c.manual and kit.level("A01") and not heavy(e):
			if captive and e.uid==captive.e.uid:
				# 夹住和抛下各结算一半，携带途中被其他器官击杀也能打出起手伤害。
				hit(e,c,kit.val("A01",1)*0.5)
			elif captive:
				hit(e,c,kit.val("A01",1))
				captive.met[e.uid]=true
			continue
		hit(e,c,4.0 if c.manual else 1.5,4.6 if c.manual else 1.0)
		if e.hp<=0.0: continue
		if c.manual and not heavy(e):
			e.pinned_timer = maxf(e.pinned_timer,0.65)
			e.suspended_until = t+0.65
		elif not c.manual:
			var center := origin(1)+d*134.0
			push(e,Vector2(e.pos).direction_to(center),minf(1.2*U,Vector2(e.pos).distance_to(center)),0.16)
		if not c.echo and kit.level("W01b"):
			slow(e,kit.val("W01b")*0.01,kit.add("W01b",1))
			kit.proc("W01b")
	if not victims.is_empty():
		if not c.echo: kit.proc("W01a")
		run.play_sfx("cleave")
		if c.manual:
			run.trigger_hitstop(0.045)
			run.shake(0.45)
	var length := (4.9 if c.manual else 3.45)*U
	var width := (3.8 if c.manual else 2.72)*U+(0.0 if c.echo else kit.add("W01a"))*U*0.5
	flash("jaws",origin(1),0.32,{"r":length,"width":width,"a":a,"n":1,"lock":not captive.is_empty()})

func _hook(row: Dictionary):
	var e: Dictionary = row.e
	var c: Dictionary = row.c
	if not live(e):
		return
	var large := heavy(e)
	if c.manual and large and kit.level("A03"):
		kit.proc("A03")
		var dir := Vector2(cent.head).direction_to(e.pos)
		var length := clampf(Vector2(cent.head).distance_to(e.pos)-e.radius-24.0,0,kit.val("A03")*U)
		_start_rush(c,dir,dir,length,false,true)
		if casts.has(3):
			casts[3].barb = {"q":e.pos,"start":t,"span":rush.span}
			e.hunt_front_until = t+rush.span+0.095
		return
	var travel := 0.0
	if not large:
		var delta := Vector2(row.p)-Vector2(e.pos)
		travel = push(e,delta.normalized(),clampf(delta.length()-27.0,0.0,(3.0 if c.manual else 2.2)*U),0.21)
	var cut_power := 0.0
	if not c.echo and kit.level("W03b"):
		var pulled := kit.val("W03b",3) if large else travel/U
		var count := floori(minf(kit.val("W03b",2),pulled+0.0001)/kit.val("W03b"))
		cut_power = count*kit.add("W03b",1)
		if count > 0:
			kit.proc("W03b")
			var a := Vector2(row.p).angle_to_point(e.pos)
			if large:
				flash("rend",e.pos,0.21,{"a":a,"idx":1})
			else:
				for i in range(1,count+1):
					later(0.21*i*kit.val("W03b")/pulled,"rend",c,{"e":e,"a":a,"idx":i})
	hit(e,c,(3.0 if large else (1.5 if c.manual else 1.4))+cut_power)
	if not c.echo: kit.proc("W03a")
	if not large:
		e.suspended_until = t+0.25

func _start_rush(c: Dictionary, dir: Vector2, facing: Vector2, distance: float, back: bool, anchor: bool):
	var p: Vector2 = cent.head
	var destination := clip(p,p+dir*distance,30.0)
	var wall := p.distance_to(destination)<distance-0.1
	var length := p.distance_to(destination)
	rush = {"c":c,"from":p,"to":destination,"dir":dir,"face":facing,"back":back,"anchor":anchor,"touch":{},
		"begin":t,"span":0.22 if anchor else maxf(0.085,length/635.0),"wall":wall,"wake":-1.0}
	if wall and c.n==2 and not back and casts.has(2):
		# 角尖与裂口共享撞壁点。斜撞时按石壁的局部法向求接触点。
		var wall_hit: Dictionary = run.cave.wall_hit(p,p+dir*distance,30.0)
		var contact := destination-Vector2(wall_hit.get("normal",-dir))*30.0
		casts[2].brace = {"point":contact,"at":rush.span,"bounce":kit.level("A02")>0}
		rush.contact = contact
	if casts.has(c.n):
		casts[c.n].life = maxf(casts[c.n].life,t-casts[c.n].start+rush.span+0.19)
	cent.velocity = Vector2.ZERO
	cent.facing = facing
	if not back: _turn_into_rush(facing)
	rush.tip = origin(c.n)
	if not anchor:
		cent.invuln_timer = maxf(cent.invuln_timer,rush.span)

# 倒挂或反向撞钟会立刻把头转向身后。用工坊每节 0.66 弧度的限位弯身，
# 把新的关节路径交回洞窟运动器，避免下一帧沿旧路径穿过虫头。
func _turn_into_rush(facing: Vector2):
	var motion = cent.motion
	if motion.centers.is_empty(): return
	var start: Vector2 = cent.head
	if absf(facing.angle_to(start-motion.centers[0]))<=0.66: return
	var dir := facing.angle()
	var distance: float = cent.body_spacing
	var trail := [start]
	var pivots: Array[Vector2]=[]
	for i in motion.centers.size():
		var old: Vector2=motion.centers[i]
		var goal := (start-old).angle()
		var theta:=dir+clampf(angle_difference(dir,goal),-0.66,0.66)
		var next:=start-Vector2.from_angle(theta)*distance
		if not clear_line(start,next,27):
			# 先沿壁折回，再考虑缩短节距。所有实体点都留在可行动区域内。
			var found := false
			for j in range(1,22):
				for s: float in [-1.0,1.0]:
					var a:=theta+s*j*0.15
					var candidate:=start-Vector2.from_angle(a)*distance
					if clear_line(start,candidate,27):
						next=candidate
						theta=a
						found=true
						break
				if found: break
			if not found: return
		pivots.append(next)
		for j in range(1,16): trail.append(start.lerp(next,j/15.0))
		dir=theta
		start=next
	for i in pivots.size():
		var prev:Vector2=cent.head if not i else pivots[i-1]
		var end:=pivots[mini(i+1,pivots.size()-1)]
		var a:float=end.angle_to_point(prev)
		motion.centers[i]=pivots[i]
		motion.route[i]=a
		motion.spine[i]=a
		motion.orientations[i]=a
	cent.history.assign(trail)
	run.chain.unfold(cent,cent.segment_count()+run.chain.loose.size())
	motion.anchor=cent.head
	cent.refresh_segment_poses()

func _follow_rush(p: Vector2, pos: Vector2, recoil: bool):
	var delta := pos-p
	if delta.length_squared()<0.00001: return
	var motion = cent.motion
	# 反弹时整条身体后坐，不在头后写入一次折返。窄路上每节仍受石壁约束。
	if recoil:
		for i in cent.history.size(): cent.history[i] += delta
	else:
		motion.record_trail(cent)
	motion.anchor=pos
	motion.ensure_length(cent)
	var trail: Array = motion.cave_trail(cent)
	var stride := delta.length()
	for i in mini(motion.centers.size(),trail.size()):
		var old: Vector2 = motion.centers[i]
		var dest := old+delta if recoil else old.move_toward(trail[i].point,1.45*stride)
		motion.centers[i]=cent.ground_position(old,dest,27)
		var a := Vector2(trail[i].direction).angle()
		motion.spine[i]=a
		motion.route[i]=a
		motion.orientations[i]=lerp_angle(motion.orientations[i],a,1-exp(-stride*0.047))
	cent.refresh_segment_poses()

func _rush_step():
	var step := rush
	var c: Dictionary = step.c
	var u := clampf((t-step.begin)/step.span,0,1)
	var p: Vector2 = cent.head
	var q: Vector2 = step.from.lerp(step.to, u)
	cent.facing = step.face
	cent.move_head(q)
	cent.velocity = Vector2.ZERO
	var pos: Vector2 = cent.head
	_follow_rush(p,pos,step.back or step.anchor)
	if t>=step.wake:
		step.wake = t+0.024
		if step.back:
			flash("rebound",p,0.18,{"a":step.dir.angle(),"n":c.n,"q":pos})
		else:
			flash("dash",p,0.145,{"a":step.dir.angle(),"n":c.n})
	if not step.anchor:
		# 身体仍由虫头带动，撞角的伤害从所挂甲节的角尖扫出。
		var root := origin(c.n)
		var tip := clip(root,root+step.face*96.0,3.0)
		var from: Vector2 = step.tip
		step.tip = tip
		for e in along(from,tip,83.0):
			if step.touch.has(e.uid): continue
			step.touch[e.uid] = true
			hit(e,c,kit.val("A02",1) if step.back else 3.0,2.6)
	if u<1 and pos.distance_to(q)<2.0:
		return
	rush = {}
	if step.anchor:
		impact(pos,1.55*U,step.face.angle(),"anchor")
		for e in around(pos,1.55*U): hit(e,c,kit.val("A03",1),4.0)
	elif not step.back and (step.wall or pos.distance_to(q)>=2.0):
		var radius := (3.2+kit.add("W02b"))*U
		var bell := kit.level("A02")>0
		impact(step.get("contact",pos+step.dir*20.0),radius,step.face.angle()+PI,"bell" if bell else "wall",0.62)
		kit.proc("W02b")
		for e in around(pos,radius): hit(e,c,2.0,5.0*(1.0+kit.add("W02b",1)*0.01))
		if bell:
			kit.proc("A02")
			_start_rush(c,-step.dir,step.face,kit.val("A02")*U,true,false)

func execute(c: Dictionary, aim: Vector2):
	var n: int = c.n
	var p := origin(n)
	var a := p.angle_to_point(aim)
	var d := Vector2.from_angle(a)
	var manual: bool = c.manual
	var echo: bool = c.echo
	# 持续移动时新落下的蜡不能打断点火和回弹。
	if n==8 and not manual and casts.has(8) and casts[8].manual and t<casts[8].start+casts[8].life:
		resin(c,p,d,aim)
		return
	var pose := cast_pose(c,aim,MANUAL_TIME[n] if manual else AUTO_TIME[n])
	if not echo and run.evolution!=null:
		run.evolution.cast(run,n,aim,manual)
	sweeps.stop(n)
	match n:
		1:
			if manual: flash("windup",p,0.34,{"a":a,"n":1})
			later(0.32 if manual else 0.095,"clamp",c,{"a":a})
		2:
			if manual:
				_start_rush(c,d,d,(3.0-kit.add("A02",2))*U,false,false)
			else:
				var loaded: bool = straight>=(2.5-(0.0 if echo else kit.add("W02a")))*U
				var end := clip(p,p+d*(6.1 if loaded else 4.55)*U)
				var width := 88.0 if loaded else 65.0
				for e in along(p,end,width):
					hit(e,c,2.4)
					push(e,d,0.85*U,0.20)
				flash("ram",p,0.39,{"a":a,"to":end,"width":width,"n":2})
				if loaded:
					if not echo: kit.proc("W02a")
					straight=0.0
		3:
			var length := ((6.4 if manual else 5.2)+(0.0 if echo else kit.add("W03a")))*U
			sweeps.begin(self,c,pose,length,a,Sweeps.HOOK_OUT+Sweeps.HOOK_BACK)
			if not echo: kit.proc("W03a")
		4:
			var reach := ((4.8 if manual else 3.6)+(0.0 if echo else kit.add("W04a")))*U
			sweeps.begin(self,c,pose,reach,a,Sweeps.CUT)
			if not echo: kit.proc("W04a")
			if manual:
				deflect = {"p":p,"a":a,"r":reach,"c":c,"until":t+Sweeps.CUT,"limit":int(kit.val("A04",1)) if kit.level("A04") else 4}
		5:
			if not manual:
				sweeps.begin(self,c,pose,(3.85+(0.0 if echo else kit.add("W05b",1)))*U,a-0.45,Sweeps.SPIN)
				if not echo:
					kit.proc("W05a")
					kit.proc("W05b")
				run.play_sfx("pin")
				return
			var reach := (5.4+kit.add("W05b",1))*U
			var point := clip(p,p.move_toward(aim,reach))
			var double: bool = kit.level("A05")>0
			var delay := 0.38
			var radius := (2.7+kit.add("W05b"))*U
			var power := 5.0+kit.add("W05a")
			if double: power *= kit.val("A05",2)*0.01
			pose.target = point
			pose.stamp = delay
			pose.double = double
			flash("target",point,delay,{"a":a,"r":radius,"n":5})
			later(delay,"smash",c,{"p":point,"second":false,"double":double,"r":radius,"power":power,"a":a})
			if double:
				pose.second = clip(point,point+d*kit.val("A05",1)*U)
				pose.next = delay+kit.val("A05")
				pose.life = pose.next+0.327
				later(pose.next,"smash",c,{"p":pose.second,"second":true,"double":true,"r":radius,"power":power,"a":a})
		6:
			var end := clip(p,p+d*(4.6 if manual else 3.05)*U)
			var stored := kit.charge
			if manual: kit.charge = 0
			pose.target = end
			if manual and kit.level("A06"):
				doors.append({"p":clip(p,p+d*2.0*U),"a":a,"start":t,"until":t+kit.val("A06")})
				kit.proc("A06")
			flash("slice",p,0.49,{"a":a,"r":p.distance_to(end)+20.0,"style":"cold","n":6})
			for e in along(p,end,145.0 if manual else 100.0):
				hit(e,c,2+0.8*stored if manual else 1.75)
				push(e,d,(1.0+(0.0 if echo else kit.add("W06b",1)))*U,0.29)
			if not echo:
				if stored>3: kit.proc("W06a")
				kit.proc("W06b")
		7: silk(c,p,d,aim)
		8: resin(c,p,d,aim)
		9: lightning(c,p,aim)
		10: prism(c,p,d)
		_: cast_brood(c,p,aim)

func task(row: Dictionary):
	var c: Dictionary = row.c
	match row.kind:
		"echo":
			if kit.count()==1 and c.n in kit.live:
				var pose: Dictionary = casts.get(c.n,{})
				var busy: bool = pose.get("manual",false) and t<pose.start+pose.life
				if busy or c.n in sweeps.swings:
					# 等手动招式或上一圈抡锤收回，避免复击截断回钩和后半圈。
					later(0.035,"echo",c,{"aim":row.aim})
					return
				var echo := act(c.n,false,true)
				if c.get("volley",false): echo.volley=true
				execute(echo,row.aim)
		"bite":
			if live(row.e):
				last_follow = t
				kit.proc("B06" if c.manual else "B03")
				flash("follow",row.e.pos,0.28,{"a":row.a})
				hit(row.e,c,row.extra,-1.0,false)
		"clamp": _close(c,row.a)
		"rend":
			if live(row.e):
				flash("rend",row.e.pos,0.21,{"a":row.a,"idx":row.idx})
		"smash":
			impact(row.p,row.r,row.a+(0.63 if row.second else 0.0),"echo" if row.double else "star",0.61 if c.manual else 0.37,row.second)
			if row.double: kit.proc("A05")
			if not c.echo:
				kit.proc("W05a")
				kit.proc("W05b")
			for e in around(row.p,row.r):
				hit(e,c,row.power,5.0 if c.manual else 2.0)
				if c.manual and not row.second and not heavy(e) and Vector2(row.p).distance_to(e.pos)<row.r*0.67+e.radius*0.25:
					e.suspended_until = t+0.48
					e.air_until = t+0.48
		_: field_task(row)

func _turn(dt := 1.0/60.0):
	var now := t
	var a := heading(0)
	var previous: float = a if samples.is_empty() else samples.back().a
	tail_lag = lerpf(tail_lag,clampf(-4*angle_difference(previous,a),-0.9,0.9),1-exp(-dt*8))
	var spindles := origin(7)
	var wax := origin(8)
	var hammer := origin(5)
	var distance := last_pos.distance_to(cent.head)
	if distance > 0.01:
		if absf(angle_difference(axis,a))>deg_to_rad(18):
			axis = a
			straight = 0
		straight += distance
		if kit.original(5): tail_run += last_hammer.distance_to(hammer)
		if kit.original(7): spool += last_spool.distance_to(spindles)
		if kit.original(8): drip += last_wax.distance_to(wax)
	samples.append({"at":now,"a":a,"w":heading(4),"tail":heading(5)})
	while samples.size()>1 and samples[0].at < now-0.60:
		samples.pop_front()
	var first := samples.front() as Dictionary
	bend = rad_to_deg(angle_difference(first.a,a))
	fold = rad_to_deg(angle_difference(first.w,heading(4)))
	hook_turn = rad_to_deg(angle_difference(first.tail,heading(5)))
	if distance>0.5 and kit.level("N01") and absf(bend)>=kit.val("N01") and now>=expiry.get("turn",0.0):
		expiry.turn = now + kit.val("N01",3)
		expiry.N01 = now + kit.val("N01",1)
		kit.proc("N01")
		flash("slice",cent.head,0.30,{"a":a+PI,"style":"white","r":85.0})
	cent.stats.speed = 285.0*(1.0+(kit.add("N01",2)*0.01 if now<expiry.get("N01",0.0) else 0.0))
	if kit.level("B04") and absf(bend)>=kit.val("B04") and not scoop and now>=expiry.get("B04",0.0):
		scoop = -signf(bend)
		expiry.B04 = now + kit.val("B04",2)
	if dashed and not cent.is_dashing():
		expiry.N02 = now + kit.val("N02")
		if last_organ: cut(last_organ,kit.add("R03"),"R03")
	if coiled and not cent.is_coiling() and kit.level("N08"):
		if cent.dash_charges < cent.dash_max_charges:
			cent.dash_recharge_timer += kit.add("N08")
		else:
			dash_credit = kit.add("N08")
		kit.proc("N08")
	dashed = cent.is_dashing()
	coiled = cent.is_coiling()
	last_pos = cent.head
	last_spool = spindles
	last_wax = wax
	last_hammer = hammer
	chased = false
	if kit.level("N07"):
		for e in around(cent.head,U*kit.val("N07")):
			if cent.facing.dot(e.pos-cent.head)<0:
				chased = true
				break

# 以虫群方向选目标。十二个扇区一次统计，偏爱近身威胁，避免每件武器逐对比较敌人。
func pack_aim(n: int, p: Vector2, bearing: float, reach: float) -> Vector2:
	var bins := PackedFloat32Array()
	bins.resize(12)
	var targets := {}
	var terms := {}
	for e in around(p,reach):
		var v := Vector2(e.pos)-p
		var forward := cos(v.angle()-bearing)
		if n in [1,2,6] and forward < -0.24 and v.length()>97.0: continue
		var weight := 1.0+1.5*(1.0-minf(1,v.length()/reach))
		if e.has("prey") or heavy(e): weight += 1.8
		if n==3 and e.kind in ["vial_hopper","pin_mantis","lantern_moth"]: weight+=2.0
		var index := posmod(roundi(v.angle()*12/TAU),12)
		bins[index]+=weight
		if weight>terms.get(index,0):
			terms[index]=weight
			targets[index]=e.pos
	var best := -1.0
	var target := Vector2.INF
	for i in targets:
		var score := bins[i]+0.58*(bins[(i+1)%12]+bins[(i+11)%12])
		if score>best:
			best=score
			target=targets[i]
	return target

func _auto_attack():
	if cent.is_dashing() or cent.is_coiling() or not rush.is_empty(): return
	var now := t
	if now<expiry.get("windup",0.0): return
	for n in kit.wielded():
		if not n or not kit.original(n) or not available(n): continue
		var old: Dictionary = casts.get(n,{})
		var performing: bool = old.get("manual",false) and now-old.start<old.life
		var p := origin(n)
		var dir := heading(n)
		if n==8 and drip>=0.85*U*tempo(8,false) and now>=expiry.get("drip",0.0):
			drip = fmod(drip,0.85*U*tempo(8,false))
			expiry.drip=now+0.095*tempo(8)
			var wax_ctx := act(8)
			resin(wax_ctx,p,-Vector2.from_angle(dir),p)
			if echoes(8): later(0.34,"echo",wax_ctx,{"aim":p})
		if performing or n in sweeps.swings or now<next_find.get(n,0.0): continue
		if now<auto.get(n,0.0): continue
		if n==1 and not captive.is_empty() or n==6 and not doors.is_empty(): continue
		var reach: float = brood_reach(n)/U if n>10 else [0,3.6,4.7,5.2,3.6,4.5,3.45,4.7,5.4,6.0,7.0][n]
		match n:
			2:
				if straight>=(2.5-kit.add("W02a"))*U: reach=6.1
			3: reach+=kit.add("W03a")
			4: reach+=kit.add("W04a")
			5: reach+=kit.add("W05b",1)
			9: reach+=kit.add("W09a")
			10: reach+=kit.add("W10a",1)
		var aim := pack_aim(n,p,dir,reach*U)
		if not aim.is_finite():
			next_find[n]=now+0.083
			continue
		var cd: float = Book.CADENCE[n]
		if n==4 and absf(fold)>=maxf(12.0,40.0-kit.add("W04b")):
			aim = p+Vector2.from_angle(dir-signf(fold)*PI*0.5)*105.0
			cd=0.64
			kit.proc("W04b")
		if n==5 and tail_run>2*U and maxf(absf(hook_turn),absf(bend))>55.0:
			cd=1.08
			tail_run=0.0
		if n==7 and spool>=3*U*tempo(7,false):
			cd=0.86
			spool=0
		auto[n]=now+cd*tempo(n)
		var c := act(n)
		if n==8:
			c.volley=true
		execute(c,aim)
		if n in [1,2,3,4,6,8,10] or n>10: run.play_sfx(TONES[n])
		if echoes(n): later(0.34,"echo",c,{"aim":aim})
	if now>=auto.get(0,0.0) and now>=last_bite+0.20:
		bite(false,cent.head+cent.facing)

func _carry():
	if captive.is_empty(): return
	var e: Dictionary = captive.e
	var c: Dictionary = captive.c
	if not live(e) or t>=captive.until or not 1 in kit.live:
		if live(e):
			hit(e,c,kit.val("A01",1)*0.5)
			e.suspended_until = t
			e.hunt_front_until = t
		if casts.has(1) and casts[1].has("hold"): casts[1].released=t
		captive = {}
		return
	var jaw := origin(1)
	e.pos = clip(jaw,jaw+Vector2.from_angle(heading(1))*92.0,e.radius*0.86)
	for foe in around(e.pos,e.radius):
		if foe.uid == e.uid or foe.uid in captive.met: continue
		captive.met[foe.uid] = true
		captive.kick=t
		flash("lock",foe.pos,0.19,{"n":1,"a":heading(1)})
		hit(foe,c,kit.val("A01",1))

func relocate(n: int):
	# 地上的蜡、已经打出的光束留在原处。尚在挥动的链和弧刃收起，防止跨节扫伤。
	sweeps.stop(n)
	casts.erase(n)
	if n==4: deflect={}
	if n==26:
		for j in range(brood.size()-1,-1,-1):
			if brood[j].kind=="parasol" and not brood[j].c.has("foe"): brood.remove_at(j)
	if n==7:
		for wire in wires:
			if wire.tied: wire.until=0.0
	if n==5: tail_run=0.0
	if n==1 and not captive.is_empty():
		captive.e.suspended_until=t
		captive.e.hunt_front_until=t
		captive={}
	if n in [2,3] and not rush.is_empty() and rush.c.n==n: rush={}

func unequip(n: int):
	if not n: return
	relocate(n)
	if n>=21:
		for j in range(brood.size()-1,-1,-1):
			if brood[j].c.n==n and not brood[j].c.has("foe"): brood.remove_at(j)
	if n==1: expiry.windup=0.0
	repeat.erase(n)
	if n == 7: spool = 0
	if n == 8: drip = 0
	if n == 6: kit.charge = 0
	for i in range(tasks.size()-1,-1,-1):
		if tasks[i].c.n==n and tasks[i].kind not in ["fire","jet","pulse"]:
			tasks.remove_at(i)

func update(dt: float, state):
	var now := t
	for i in range(fx.size()-1,-1,-1):
		if now >= fx[i].born + fx[i].life: fx.remove_at(i)
	for i in range(motions.size()-1,-1,-1):
		var m := motions[i]
		var u := clampf((now-m.start)/m.span,0.0,1.0)
		if live(m.e):
			m.e.pos = m.from.lerp(m.to,1.0-(1.0-u)**2)
		if u>=1.0 or m.e.hp<=0: motions.remove_at(i)
	if not rush.is_empty():
		_rush_step()
	_turn(dt)
	_auto_attack()
	sweeps.advance(self)
	var due := []
	for i in range(tasks.size()-1,-1,-1):
		if tasks[i].at<=now+0.00001:
			due.push_front(tasks[i])
			tasks.remove_at(i)
	for row in due:
		if state.active: task(row)
	_carry()
	fields(dt)
	brood_step(dt)
	_update_decoys(dt,state)
	_decay_visuals(dt,cent)
