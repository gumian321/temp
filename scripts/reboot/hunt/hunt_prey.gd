extends RefCounted
## 固定巢位在铜窟的内环、支路和横轨上。首猎只调换一对巢位，不克隆猎物。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Cord = preload("res://scripts/reboot/hunt/hunt_cord.gd")
const Footing = preload("res://scripts/reboot/hunt/hunt_footing.gd")
const TRIP_RADIUS := 21.0
const FIRST_GRACE := 3.7
# 重甲迎面承力。其余猎物往侧面错开一步，转过头才会起招。
const BRACERS := [1,2,5,6,8,11,15,16,17,24,26,28,30]
const FRONT_GAP := 79.0
const SIDE_GAP := 68.0
const HAMMER_RADIUS := 97.0
const HAMMER_LOCK := 0.46
const HOMES := [Vector2(156,0),Vector2(-1120,0),Vector2(870,646),Vector2(0,840),Vector2(-860,655),
	Vector2(0,-860),Vector2(-848,-640),Vector2(-555,0),Vector2(854,-650),Vector2(730,0),
	Vector2(1930,0),Vector2(-1920,0),Vector2(1360,1200),Vector2(1350,-1190),Vector2(-1330,1190),
	Vector2(2560,840),Vector2(-2560,-840),Vector2(-2560,840),Vector2(2560,-840),Vector2(-2020,2280),
	Vector2(-1360,-1220),Vector2(2030,-2300),Vector2(-2010,-2290),Vector2(970,-2300),Vector2(-1010,2300),
	Vector2(-2940,1580),Vector2(-990,-2320),Vector2(2010,2290),Vector2(2940,-1650),Vector2(1000,2280)]
const WIND := [0.0,0.85,0.95,0.75,0.68,1.00,1.0,0.84,0.80,0.93,0.78,0.86,0.77,0.95,0.83,0.94,0.92,1.03,0.87,0.84,0.76,
	0.78,0.84,0.88,0.95,0.76,0.92,0.85,0.94,0.81,1.02]
const REACH := [0,158,316,320,155,250,172,270,286,315,350,290,280,232,261,280,294,280,320,337,290,
	314,284,216,284,328,194,291,350,304,284]
const WAIT := [0,1.1,1.4,1.2,0.9,1.3,1.2,1.0,1.0,1.0,1.15,1.28,1.62,1.94,1.47,1.88,1.52,1.66,1.9,1.32,1.42,
	1.6,1.67,1.26,1.47,1.78,1.42,1.53,1.63,1.4,1.75]
const GROUND := [5,8,9,15,16,17,18,19,20,21,22,24,25,28,29,30]

static func spawn(run):
	var kit = run.kit
	# 试装一次开放全图。正式局先单挑，之后每次只唤醒一个安全距离外的巢位。
	var opening: bool = run.hunting_starter()
	var nests := {}
	var closest := INF
	for k in range(1,Book.info.bugs.size()+1):
		var slot: int = 1 if k==kit.starter else (kit.starter if k==1 else k)
		if k in run.quarry or (opening and slot!=1): continue
		var place: Vector2 = Vector2(277,-58) if slot==1 and kit.sandbox else HOMES[slot-1]
		if run.cave.wall_blocked(place,35.0):
			place = run.cave.safe_position(place,36.0)
		if not opening and not kit.sandbox:
			var distance: float = place.distance_to(run.centipede.head)
			if distance<480.0: continue
			if run.survival == null:
				if distance>=closest: continue
				closest=distance
				nests.clear()
		nests[k]=place
	if run.survival != null and nests.size()>1 and not kit.sandbox:
		var candidates: Array[int] = []
		candidates.assign(nests.keys())
		var chosen: int = run.survival.links.preferred_prey(run,candidates)
		nests = {chosen:nests[chosen]}
	for k in nests:
		spawn_at(run,k,nests[k],opening)
	if opening:
		run.marked = kit.starter

static func spawn_at(run,k: int,place: Vector2,opening:=false,scale:=1.0,face:=Vector2.ZERO) -> Dictionary:
	var hp := 145.0 if opening else 348.0 * maxf(0.55,run.hunt.tide.values.global.health*0.01)
	var nfo := Book.bug(k)
	var toughness := 4.2 if opening else 5.0
	var e: Dictionary = run.enemy_mgr.spawn_enemy("quarry",place,1.0,{
		"prey":k, "starter":opening,"kind":"quarry","tier":"prey","name":nfo.bug,"home":place,
		"angle":place.angle_to_point(face),"hp":hp,"max_hp":hp,"xp":0,"copper":0,
		"state":"waiting" if opening else "nest","speed":92.0 if opening else 87.0,
		"armored":k in [1,2,5,6,11,15,16,24,26,28],"guard":toughness,"sturdy":toughness,"stagger":0.0,
		"attack_at":1.4,"wind":0.0,"walk":k*1.71,"radius":32.0,
		"damage":10.0*float(run.hunt.tide.values.global.harm)/80.0,"front_armor":0.0,"defense":0.0,"color":Book.tint(k),"target":place,"aim":0.0})
	e.footing = Footing.new(k,place,e.angle,scale)
	run.quarry[k] = e
	return e

static func bolts(run, e: Dictionary, count: int, spread: float, speed: float):
	for i in count:
		var d := Vector2.from_angle(e.aim+(i-(count-1)*0.5)*spread)
		run.enemy_mgr.enemy_bullets.append({"pos":e.pos+d*34,"vel":d*speed,"radius":8.0,
			"damage":e.damage,"source":"quarry","prey":e.prey,"life":1.67,"color":Color("#ff6d55"),"homing":0.0})

static func anchors(arms, e: Dictionary) -> PackedVector2Array:
	var q: Vector2 = e.target
	var arm := Vector2.from_angle(e.aim).orthogonal()*107.0
	return PackedVector2Array([arms.clip(q,q-arm),arms.clip(q,q+arm)])

static func trip_curve(w: Dictionary, t: float) -> PackedVector2Array:
	var age: float = t-w.start
	var slack := 0.12+0.16*(1-smoothstep(0,0.13,age))
	var phase := 0.28+0.31*smoothstep(0,0.94,age)
	var shake := 0.0
	if w.spent:
		var delta: float = t-w.touch
		shake=6.0*cos(delta*52)*exp(-delta*10)
	return Cord.pattern(w.a,w.b,t,"wire",phase,-1,slack,0.9,0.0,0.0,shake,0.5)

static func resolve(e: Dictionary, run):
	e.erase("counter_start")
	e.erase("guard_axis")
	var n: int = e.prey
	var p: Vector2 = e.pos
	var q: Vector2 = e.target
	var d := Vector2.from_angle(e.aim)
	var head: Vector2 = run.centipede.head
	var hurt := false
	var distance := head.distance_to(p)
	var a = run.arms
	e.state = "open"
	e.attack_at = run.elapsed + WAIT[n]
	e.hit_at = run.elapsed
	e.wind = 0.0
	match n:
		1,4:
			var width := 1.08 if n==4 else 0.68
			hurt = distance<=REACH[n]+20 and absf(angle_difference(e.aim,p.angle_to_point(head))) <= width
			a.flash("quarry_cut",p,0.29,{"r":float(REACH[n]),"a":e.aim,"n":n})
		2,6:
			e.state = "charge"
			e.dash_from = p
			e.dash_to = q
			e.struck = false
			e.ends = run.elapsed + (0.40 if n==2 else 0.31)
		3:
			hurt = a.gap(head,p,q)<36.0
			if hurt:
				run.centipede.move_head(head.move_toward(p,minf(74.0,maxf(0.0,distance-54.0))))
				run.centipede.motion.record_trail(run.centipede)
		5:
			a.impact(q,86.0,e.aim,"star",0.24)
			hurt = head.distance_to(q)<HAMMER_RADIUS
		7:
			var ends := anchors(a,e)
			var snare := {"a":ends[0],"b":ends[1],"start":run.elapsed,"until":run.elapsed+2.55,"spent":false}
			snare.path=trip_curve(snare,run.elapsed)
			run.snares.append(snare)
		8:
			for j in [-1,0,1]:
				var place: Vector2 = a.clip(p,q+d.orthogonal()*j*65.0)
				a.flash("fire",place,0.5,{"from":place,"cold":false,"boom":false})
				hurt = hurt or place.distance_to(head) < 48.0
			bolts(run,e,3,0.32,258)
		9:
			a.flash("strike",q,0.37,{"foe":true})
			hurt = head.distance_to(q)<62.0
			bolts(run,e,2,0.43,250)
		10:
			bolts(run,e,5,0.23,340)
		_:
			a.cast_brood({"n":n,"manual":true,"echo":false,"foe":e,"reach":float(REACH[n])},p,q)
	if hurt and a.clear_line(p,head):
		run.hit_player(e.damage*1.26,p,"quarry")
	run.play_sfx("blade" if n in [1,3,4,7] else "boss_dash")

static func _answer_bite(e: Dictionary, run):
	var p: Vector2 = e.pos
	var incoming: Vector2 = e.bite_axis
	var brace: bool = e.prey in BRACERS and incoming.dot(Vector2.from_angle(e.angle)) < -0.54
	var span := 0.12 if brace else 0.32
	var stride := 9.0 if brace else (67.0 if e.prey in [3,4,7,14,19,21,23,25,29] else 50.0)
	var side := incoming.orthogonal()
	var drift := side.dot(run.centipede.velocity)
	if drift>12 or (absf(drift)<=12 and e.prey%2==1): side = -side
	# 靠墙时选有地方落足的一边。时机和方向只判一次，连咬不能重置。
	var to: Vector2 = run.arms.clip(p,p+side*stride,e.radius)
	if to.distance_to(p)<stride*0.8:
		var other: Vector2 = run.arms.clip(p,p-side*stride,e.radius)
		if other.distance_to(p)>to.distance_to(p): to=other
	e.state = "brace" if brace else "sidestep"
	if brace: e.guard_axis = incoming
	e.counter_from = p
	e.counter_to = to
	e.counter_start = run.elapsed
	e.attack_at = run.elapsed+span
	e.grace_until = run.elapsed

# 只在单挑中短暂接住迎面顶来的金牙。横走、后撤、盘绕和冲刺均能脱开。
static func front_contact(e: Dictionary, head: Vector2, desired: Vector2, input: Vector2) -> Vector2:
	if e.hp<=0 or not e.has("counter_start") or e.state not in ["sidestep","brace","windup"]: return desired
	var step := desired-head
	var offset: Vector2 = e.pos-head
	if not e.has("guard_axis"):
		# 轻虫侧闪时只挡住朝躯干内侧的分量，仍可擦着侧面通过。
		var normal := offset.normalized()
		var inward := step.dot(normal)
		return desired-normal*maxf(0.0,inward-maxf(0.0,offset.length()-SIDE_GAP))
	var axis: Vector2 = e.guard_axis
	var depth := offset.dot(axis)
	if depth<1.0: return desired
	# 顶住时速度已归零，松开向侧后方蹬地。头照常转弯，步长和地形碰撞不变。
	if e.get("braced",false) and not input.is_zero_approx() and input.dot(axis)<=0.12 and offset.length()<FRONT_GAP+HAMMER_RADIUS:
		return head+input*step.length()
	var advance := step.dot(axis)
	if advance<=0 or absf(offset.cross(axis))>42.0 or depth-advance>FRONT_GAP: return desired
	e.braced = true
	return desired-axis*clampf(FRONT_GAP+advance-depth,0.0,advance)

static func step(e: Dictionary, dt: float, run):
	var t: float = run.elapsed
	# 读提示时不走进金牙的自动攻击范围，第一次行动后再给足起手时间。
	if e.state == "waiting":
		var acted: bool = run.first_movement or run.actives.casts > 0 or run.centipede.is_dashing() or run.centipede.is_coiling()
		if not acted and e.hp == e.max_hp:
			return
		e.state = "chase"
		e.grace_until = t + FIRST_GRACE
		e.attack_at = e.grace_until
	var p: Vector2 = e.pos
	var head: Vector2 = run.centipede.head
	var n: int = e.prey
	var dist := head.distance_to(p)
	var aim := p.angle_to_point(head)
	var awake: bool = dist < 435.0 and run.arms.clear_line(p,head)
	if e.state == "nest":
		if not awake and e.hp == e.max_hp: return
		e.state = "chase"
		e.attack_at = t + 1.1
	if t<e.stagger or e.pinned_timer>0.0: return
	if e.state=="chase" and e.starter and t<e.get("grace_until",0.0) and e.has("bitten_at"):
		_answer_bite(e,run)
	var shifting: bool = e.state in ["brace","sidestep"]
	if shifting:
		var shift := smoothstep(e.counter_start,e.attack_at,t)
		e.pos = run.cave.move(p,Vector2(e.counter_from).lerp(e.counter_to,shift),e.radius)
		e.angle = rotate_toward(e.angle,Vector2(e.pos).angle_to_point(head),dt*8.6)
		if t<e.attack_at: return
		e.erase("counter_from")
		e.erase("counter_to")
		e.state = "chase"
		p = e.pos
		dist = head.distance_to(p)
		aim = p.angle_to_point(head)
		awake = dist < 435.0 and run.arms.clear_line(p,head)
	if e.state == "windup":
		e.wind = clampf(1.0 - (e.attack_at-t)/WIND[n],0.0,1.0)
		if e.wind<0.58 and n not in GROUND:
			e.aim = rotate_toward(e.aim,aim,dt*2.25)
			e.angle = e.aim
		# 贴脸反击的尾锤在抬至顶点时锁定，给从静止起步的横移留出距离。
		var tracking := 0.55 if n>10 else 0.70
		if n==5 and e.has("guard_axis"): tracking=HAMMER_LOCK
		if n in GROUND and e.wind<tracking:
			if n>10:
				e.aim=aim
				e.angle=aim
			var point:=head
			if e.get("weapon_hunter",false):
				point=run.arms.clip(head,head+run.centipede.velocity.limit_length(270.0)*0.24,5.0)
			e.target = run.arms.clip(p,p.move_toward(point,REACH[n]))
		elif n not in GROUND:
			e.target = run.arms.clip(p,p+Vector2.from_angle(e.aim)*REACH[n],31.0 if n in [2,6] else 1.0)
		if t>=e.attack_at: resolve(e,run)
		return
	if e.state == "charge":
		var progress := clampf((t-e.hit_at)/(e.ends-e.hit_at),0,1)
		var to: Vector2 = e.dash_from.lerp(e.dash_to,progress)
		e.pos = run.cave.move(p,to,e.radius)
		if not e.struck and run.arms.gap(head,p,e.pos)<(53.0 if n==2 else 76.0):
			e.struck = true
			run.hit_player(e.damage*1.7,p,"quarry")
		if progress>=1.0 or e.pos.distance_to(to)>3.0:
			e.state = "open"
			e.attack_at = t+WAIT[n]
			if n==2: run.arms.impact(e.pos,70.0,e.aim,"wall",0.21)
		return
	if e.state=="open" and t<e.attack_at:
		e.armor_shred = 0.10
		return
	if not awake and dist>570:
		if shifting:
			e.erase("guard_axis")
			e.erase("counter_start")
		if p.distance_to(e.home)>2.0:
			var homeward := p.angle_to_point(e.home)
			e.angle = rotate_toward(e.angle,homeward,dt*5.3)
			if absf(angle_difference(e.angle,homeward))<0.70:
				e.pos = run.cave.move(p,p.move_toward(e.home,dt*114.0),e.radius)
		else:
			e.home = e.pos
			e.state = "nest"
		return
	e.state = "chase"
	if not shifting: e.angle = rotate_toward(e.angle,aim,dt*(7.2 if dist<156.0 else 4.8))
	var error := absf(angle_difference(e.angle,aim))
	var first: bool = e.starter and t < e.get("grace_until", 0.0)
	if awake and dist<REACH[n]-7 and t>=e.attack_at and not first and error<0.16:
		e.aim = aim
		e.angle = aim
		e.state = "windup"
		e.target = run.arms.clip(p,p.move_toward(head,REACH[n]))
		e.attack_at = t+WIND[n]
		return
	if shifting:
		e.erase("guard_axis")
		e.erase("counter_start")
	var near := 84.0 if first or n in [1,2,4,6,23,26] else 173.0
	var direction := Vector2.from_angle(e.angle)
	var speed := float(e.speed) * float(e.get("slow_factor",1.0))
	var drive := direction*maxf(cos(error),0.0) if dist>near else (Vector2.ZERO if first else direction.orthogonal()*sin(t*2.46+n)*0.55)
	e.pos = run.cave.move(p,p+drive*dt*speed,e.radius)

static func traps(run):
	for i in range(run.snares.size()-1,-1,-1):
		var w: Dictionary = run.snares[i]
		if run.elapsed >= w.until:
			run.snares.remove_at(i)
			continue
		# 伏丝弯曲时，碰撞和绘制共用同一帧的 28 段线。
		var path := trip_curve(w,run.elapsed)
		w.path=path
		if w.spent: continue
		for j in path.size()-1:
			if run.arms.gap(run.centipede.head,path[j],path[j+1])>TRIP_RADIUS: continue
			w.spent=true
			w.touch=run.elapsed
			run.hit_player(13.0*float(run.hunt.tide.values.global.harm)/80.0,w.a,"quarry")
			w.until=run.elapsed+0.15
			break
