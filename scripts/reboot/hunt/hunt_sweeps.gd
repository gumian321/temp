extends RefCounted
## 抡锤、甩钩和双刃的轨迹由战斗子步计算。画面直接取末端和最近的采样，不再另算一条动画曲线。
const U := 58.0
const HOOK_OUT := 0.17
const HOOK_BACK := 0.31
const SPIN := 0.86
const CUT := 0.46
const STEP := 1.0/80.0
var swings := {}

func begin(arm, c: Dictionary, pose: Dictionary, reach: float, start_angle: float, duration: float):
	var n: int = c.n
	var p: Vector2 = arm.origin(n)
	var s := {"c":c,"start":arm.t,"last":0.0,"total":duration,"reach":reach,"a":start_angle,
		"anchor":p,"tip":p,"old":p,"path":[],"phase":0.0,
		"struck":{},"returning":{},"wave":false,"side":1.0 if arm.tail_lag>=0 else -1.0}
	if n==3:
		s.tip=p
		s.line=Vector2.from_angle(start_angle)
	elif n==5:
		s.tip=p+Vector2.from_angle(start_angle)*79.0
	elif n==4:
		s.tip=p+Vector2.from_angle(start_angle)*38.0
		s.second=p*2-s.tip
		s.path_b=[]
	pose.life=duration+0.10
	pose.swing=s
	swings[n]=s
	# 刀扇出手即切到两侧，只处理刚展开的双刃，不推进同时在飞的拖钩或尾锤。
	if n==4: _cut(arm,s,p,0.0)

func stop(n: int):
	swings.erase(n)

func advance(arm):
	for n in swings.keys():
		var s: Dictionary = swings[n]
		var age := minf(s.total,arm.t-s.start)
		if age<=s.last and not s.path.is_empty(): continue
		var pivot: Vector2 = arm.origin(n)
		var steps := maxi(1,ceili((age-s.last)/STEP))
		var prev: Vector2 = s.anchor
		var before: float = s.last
		for k in range(1,steps+1):
			var f := float(k)/steps
			var p := prev.lerp(pivot,f)
			var local := lerpf(before,age,f)
			s.old = s.tip
			match n:
				3: _hook(arm,s,p,local)
				4: _cut(arm,s,p,local)
				5: _spin(arm,s,p,local)
			s.anchor = p
			s.last = local
			if s.get("latched",false) or not arm.run.active: break
		if age>=s.total or s.get("latched",false): swings.erase(n)

func _trail(trail: Array, p: Vector2, age: float):
	if trail.is_empty() or trail.back().p.distance_squared_to(p)>3.0:
		trail.append({"p":p,"at":age})
	while trail.size()>2 and age-trail.front().at>0.15: trail.pop_front()

# 同一趟每只虫只吃一下。挡在近处的小虫不会截停钩爪，回拉会把沿线虫群往挂点拖。
func _hook(arm,s: Dictionary,p: Vector2,age: float):
	var c: Dictionary = s.c
	var back := age>=HOOK_OUT
	var u := clampf(age/HOOK_OUT if not back else (age-HOOK_OUT)/HOOK_BACK,0,1)
	var d: Vector2 = s.line
	var length: float = s.reach*(1-smoothstep(0,1,u) if back else 1.0-(1-u)**2)
	# 钩尖的侧摆不能大于钩口半宽，否则瞄准线正中的敌人会漏掉回程。
	var wide := 53.0 if c.manual else 41.0
	var arc := sin(u*PI)*(wide*0.95 if back else -36.0)*float(s.side)
	s.phase=age/s.total
	s.tip=arm.clip(p,p+d*length+d.orthogonal()*arc,5.0)
	_trail(s.path,s.tip,age)
	var hits: Array = arm.along(s.old,s.tip,wide)
	for e in hits:
		if not arm.clear_line(p,e.pos): continue
		if arm.heavy(e):
			if e.uid in s.struck: continue
			s.struck[e.uid]=true
			if c.manual and arm.kit.level("A03"):
				s.tip=e.pos
				s.latched=true
			arm._hook({"e":e,"c":c,"p":p})
			if s.get("latched",false): return
			continue
		if not back:
			if e.uid in s.struck: continue
			s.struck[e.uid]=true
			arm.hit(e,c,1.5 if c.manual else 1.4)
			if e.hp>0.0: e.suspended_until=maxf(e.get("suspended_until",0.0),s.start+HOOK_OUT)
		elif not s.returning.has(e.uid):
			s.returning[e.uid]=true
			arm._hook({"e":e,"c":c,"p":p,"return":true})
	if back and not s.wave:
		s.wave=true
		arm.flash("rend",s.tip,0.27,{"a":s.a,"idx":1})
		arm.run.play_sfx("cleave")

# 锤头越过弧线，绷紧的链条同时切过内圈。撞墙就收短链长，不穿过岩壁。
func _spin(arm,s: Dictionary,p: Vector2,age: float):
	var c: Dictionary = s.c
	var u: float = age/s.total
	s.phase=u
	var angle: float = s.a+s.side*TAU*1.20*(0.12*u+0.88*smoothstep(0,1,u))
	var extension := smoothstep(0,0.15,u)*(1-smoothstep(0.85,1,u))
	var reach := lerpf(79.0,s.reach,extension)
	s.tip=arm.clip(p,p+Vector2.from_angle(angle)*reach,10.0)
	_trail(s.path,s.tip,age)
	if u<0.04 or u>0.98: return
	var width: float = 61.0+(0.0 if c.echo else arm.kit.add("W05b")*U)
	var extra: float = 0.0 if c.echo else arm.kit.add("W05a")
	for e in arm.along(p,s.tip,17.0+7.0*extension):
		if e.uid in s.struck: continue
		s.struck[e.uid]=true
		var tip: bool = Vector2(e.pos).distance_to(s.tip)<=width+e.radius
		arm.hit(e,c,(3.0 if tip else 1.85)+extra,2.6)
		if e.hp>0 and not arm.heavy(e): arm.push(e,p.direction_to(e.pos),45.0,0.16)
	for e in arm.along(s.old,s.tip,width):
		if e.uid in s.struck or not arm.clear_line(p,e.pos): continue
		s.struck[e.uid]=true
		arm.hit(e,c,3.0+extra,3.0)
		if e.hp>0 and not arm.heavy(e): arm.push(e,p.direction_to(e.pos),67.0,0.17)
	if not s.wave and u>=0.49:
		s.wave=true
		arm.run.play_sfx("cleave")

# 一对刀扇同时甩开，反向刃经半周后补齐身后的缺口。
func _cut(arm,s: Dictionary,p: Vector2,age: float):
	var c: Dictionary = s.c
	var u: float = age/s.total
	s.phase=u
	var angle: float = s.a+s.side*PI*1.23*u
	var reach: float = s.reach*(1.0-0.71*smoothstep(0.80,1.0,u))
	for side: int in [1,-1]:
		var point: Vector2 = arm.clip(p,p+Vector2.from_angle(angle)*side*reach)
		if side==1: s.tip=point
		else: s.second=point
		_trail(s.path if side==1 else s.path_b,point,age)
		for e in arm.along(p,point,25.0):
			if e.uid in s.struck: continue
			s.struck[e.uid]=true
			arm.hit(e,c,3.0 if c.manual else 2.0)
