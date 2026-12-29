extends "res://scripts/reboot/hunt/hunt_head.gd"
## 怪物和甲节共用器官。wind 是怪物的蓄势，age 是相对真实发招的秒数，休息时为负。
## 每个器官拥有各自的铰点、受力方向、收招时间。专属卡随关节生长，不占用飞行物的位置。

func _wheel(n: int, at: Vector2, angle: float, w: float, lit: Color):
	for s: float in SIDES:
		spr("lobe%d"%n,at,w,s*w*0.7,angle,0.60,0.5,lit)

# 绞骨轮的外齿沿轮缘分布。蓄力时轴心会后缩，齿根、轮瓣必须跟同一个轴。
func _rim_teeth(hub: Vector2, spin: float, w: float, growths: Vector3, tint: Color):
	for i in 3:
		if growths[i]<=0.0: continue
		for level in (1 if i==2 else 2):
			var amount:=clampf(growths[i]-level,0.0,1.0)
			if amount<0.01: continue
			var angle:=spin+(i*2+level)*TAU/10.0
			var length:=w*amount*(0.41 if i==2 else 0.31)
			for s: float in SIDES:
				var bearing:=angle+(PI if s<0 else 0.0)
				var root:=off(hub,bearing,w*0.185)
				spr("bud15%d"%i,root,length,length*0.39,bearing+0.45,0.09,0.54,tint)

# 接触后的短促回弹。一次绘制只读时间，不用绘制帧推进物理或随机数。
func _release(age: float, stay: float, end: float) -> float:
	return (1.0-smoothstep(stay,end,age)) if age>=0.0 else 0.0

func _growth_tip(n: int, kind: int, level: float, p: Vector2, a: float, w: float, side: float, tint: Color):
	if level<0.01: return
	for j in (1 if kind==2 else 2):
		var k := sat(level-j)
		if k<0.01: break
		var start := off(p,a,j*w*0.18,j*side*w*0.22)
		var turn := a+side*j*0.18
		if kind==1 or j>0:
			var spine := off(start,turn,w*k*0.77)
			g.draw_line(p,spine,Color(COAL,tint.a),w*k*0.105,true)
			g.draw_line(p,spine,Color(IVORY,tint.a),w*k*0.034,true)
		spr("bud%d%d"%[n,kind],start,w*k,-side*w*0.39*k,turn,0.08,0.52,tint)

func _plough(p: Vector2, d: float, w: float, v: Vector3, wind: float, age: float, tint: Color):
	var plunge := _release(age,0.09,0.34)
	var heave := gate(age,0.03,0.16,0.25,0.48)
	var hinge := off(p,d,w*(0.11-0.06*wind+0.11*plunge))
	var roll:=gate(age,0.381,0.487,0.738,0.91)*v.z
	var angle := d-0.58*wind+0.41*plunge-0.29*heave+0.35*roll
	graft("bellows",hinge,angle,w*0.45,0.84,tint)
	spr("axis11",p,0.64*w,w*0.5,d,0.14,0.5,tint)
	for s: float in SIDES:
		for j in 4:
			var t := age-0.049*(3-j)
			var rise := gate(t,0.0,0.067,0.092,0.29)
			var base := off(hinge,angle,j*0.115*w,s*w*(0.049+0.016*j))
			var tooth := angle+s*(0.38+0.69*rise-0.27*wind+0.055*sin(time*3+j))
			graft("vertebra",base,tooth,w*(0.28+j*0.013),s,tint)
			if j==2: _growth_tip(11,0,v.x,base,tooth,w*0.32,s,tint)
	var blade := off(hinge,angle,0.34*w)
	var distal:=angle-0.31*plunge+0.49*heave
	graft("share",blade,distal,w*0.43,1.12+0.36*plunge,tint)
	var pin:=off(blade,distal,0.23*w)
	graft("ploughHeel",pin,distal-0.52*wind+2.94*roll,w*(0.28+0.13*heave+0.11*roll),1.36,tint)
	for s: float in SIDES:
		_growth_tip(11,1,v.y,off(blade,angle,0,s*w*0.067),angle+s*0.64,w*0.34,s,tint)
		if v.z>0:
			var hook := angle+s*(2.53-0.78*gate(age,0.35,0.48,0.51,0.60))
			graft("anchor",off(blade,angle,w*0.31,s*w*0.06),hook,w*v.z*0.36,-s,tint)

func _pump(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color):
	var push := _release(age,0.075,0.203)
	var feed := gate(age,0.06,0.19,0.22,0.33)
	var slide:=gate(age,0.0,0.039,0.089,0.24)
	var piston := off(p,d,w*(0.31+0.24*push-0.12*wind))
	var barrel := off(p,d,w*(0.38+0.12*push))
	graft("stylet",piston,d,w*(0.45+0.18*push),1.08,tint)
	graft("syrinx",barrel,d+PI,w*(0.32+0.14*push),1.35,tint)
	for j in 2:
		var start:=off(piston,d,w*(-0.26+0.093*j+0.116*slide*j))
		graft("marrowGlass",start,d,w*(0.34+0.08*slide),1.43-0.52*j,tint)
	for s: float in SIDES:
		var tap := off(p,d,w*0.09,s*w*0.044)
		var dir := d+s*(0.43+0.26*feed-0.25*push+0.11*wind+0.05*sin(time*4.1))
		graft("pulse",off(tap,dir,w*0.26),dir+PI,0.33*w,s*(1.03+0.58*feed),tint)
		_growth_tip(12,0,v.x,barrel,d+s*2.79,w*0.32,s,tint)
		_growth_tip(12,1,v.y,tap,dir+s*0.39,w*0.35,s,tint)
		if v.z>0.01:
			graft("stylet",off(piston,d,w*0.08,s*w*0.039),d+s*(0.31-0.21*push),w*v.z*0.30,s*1.21,tint)
	if feed>0.0:
		var start := off(p,d,0.16*w)
		graft("pulse",piston.lerp(start,feed),d+PI,0.16*w,1.0,Color(tint,feed))

func _resonator(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,triple: bool,tint: Color):
	var beat:=mini(2,floori(age/0.36)) if triple and age>0.0 else 0
	var t:=age-beat*0.36
	var hit:=_release(t,0.038,0.143)
	var lift:=maxf(wind,gate(t,0.055,0.183,0.303,0.36) if beat<2 and triple else 0.0)
	var bounce:=sin(t*107.0)*_release(t,0.0,0.221)
	var center:=off(p,d,w*(0.418-0.093*hit+0.084*lift))
	var rad:=w*(0.66+0.055*lift+0.072*hit)
	for s: float in SIDES:
		var support:=off(p,d,w*0.09,s*0.061*w)
		var strut:=d+s*(0.77+0.31*lift-0.14*hit)
		_growth_tip(13,0,v.x,support,strut,w*0.48,s,tint)
		_growth_tip(13,1,v.y,off(center,d,-0.09*w,s*w*0.17),d+s*(0.56+0.29*hit),w*0.45,s,tint)
		if s<0 or v.z>0.01:
			var arm:=off(p,d,0.06*w,-s*w*0.175)
			graft("parasolRib",center,center.angle_to_point(arm),center.distance_to(arm)*1.1,s*1.68,tint)
	graft("drum",off(center,d,-rad*0.5),d,rad,1.18,tint)
	# 框沿承力，鼓膜独立下陷回弹。双侧鼓槌抬高时露出膜下的六枚扣槌。
	var skin:=rad*(0.78-0.22*hit+0.12*bounce)
	var dent:=off(center,d,-0.102*w*hit)
	graft("membrane",off(dent,d,-skin*0.5),d,skin,1.09+0.19*bounce,tint)
	if v.z>0.01:
		for j in 6:
			var ray:=d+j*TAU/6.0+0.19
			var root:=off(center,ray,w*(0.34+0.093*lift-0.07*hit))
			graft("parasolRib",off(center,ray,w*0.216),ray,w*(0.163+0.091*lift-0.06*hit),1.70,Color(tint,v.z))
			var aim:=ray+PI+0.91*(1.0-hit)+lift*0.32
			graft("drumJack",root,aim,w*0.255*v.z,1.17,tint)
		graft("resonance",off(dent,d,-w*0.17),d,w*0.34*v.z,1.08,Color(tint,0.53+0.47*hit))
	for s: float in SIDES:
		if s>0 and v.z<=0.01: continue
		var root:=off(p,d,0.06*w,-s*w*0.175)
		var lift_time:=lift*(1.0 if s<0 else 0.69)
		var elbow:=off(root,d+s*(1.23+0.86*lift_time-0.77*hit),w*0.32)
		var strike:=elbow.angle_to_point(dent)
		var angle:=strike+s*((1.05+lift_time*0.62)*(1.0-hit)+0.05*sin(time*5.4))
		graft("parasolRib",root,root.angle_to_point(elbow),root.distance_to(elbow),1.34*s,tint)
		graft("drumJack",elbow,angle,lerpf(w*0.39,maxf(w*0.19,elbow.distance_to(dent)*1.13),hit)*(v.z if s>0 else 1.0),-s*1.12,tint)

func _pinions(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color,one_side: float):
	var flick := _release(age,0.04,0.26)
	var backbeat:=gate(age,0.05,0.17,0.19,0.36)
	spr("axis14",p,w*0.74,w*0.48,d,0.15,0.5,tint)
	for s: float in SIDES:
		if one_side!=0.0 and s!=one_side: continue
		var joint := off(p,d,0.038*w,s*w*0.036)
		var coxa := d+s*(0.46+0.52*wind-0.31*flick+0.17*sin(time*8.1+s*0.23))
		var wrist := off(joint,coxa,w*0.34)
		graft("frostVane",joint,coxa,w*0.43,-s*1.61,tint)
		graft("rimeShard",wrist,coxa+s*(0.4+0.65*backbeat-0.56*flick),w*0.43,s*1.19,tint)
		# 每根鳞羽有独立的根、相位与旋转。拍落沿指骨由内向外传播。
		for j in range(4,-1,-1):
			var t := age-0.021*j
			var rest := sin(time*6.3-j*0.47+s*0.15)
			var shove := gate(t,-0.003,0.041,0.057,0.23)
			var lift := maxf(wind,gate(t,0.089,0.19,0.225,0.316))
			var stem := joint.lerp(wrist,1.0-j*0.166)
			var angle := d+s*(-0.12+0.249*j+0.79*lift-0.65*shove+0.069*rest)
			var length := w*(0.54-j*0.046+0.017*rest)
			graft("frostVane" if j%2 else "icefin",stem,angle,length,-s*(1.2 if j%2 else 1.0),tint)
			if v.z>0.01 and j in [0,2,4]:
				var flake:=off(stem,angle,length*(0.59-0.23*shove))
				graft("rimeShard",flake,angle+s*(0.06+0.68*lift),0.27*w*v.z,s*1.43,tint)
			if j==0: _growth_tip(14,1,v.y,off(stem,angle,0.27*w),angle,w*0.37,s,tint)
			if j==3: _growth_tip(14,0,v.x,stem,angle+s*0.34,w*0.47,s,tint)
		if v.z>0.0:
			var extra := d+s*(1.18+0.51*wind+0.32*sin(time*5.7)-0.64*flick)
			for i in 3: graft("icepick",joint,extra-s*i*0.29,w*v.z*(0.43+0.054*i),-s*0.67,tint)

func _saw_joint(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color,enemy: bool):
	var launch := _release(age,0.18,0.39)
	var pull := gate(age,0.16,0.27,0.32,0.44)
	var at := off(p,d,w*(0.44-0.15*wind-0.12*pull))
	var spin := d+time*2.1+wind*4.86+(0.0 if age<0 else age*13.0)
	graft("bellows",p,d,p.distance_to(at)+0.08*w,0.73,tint)
	for s: float in SIDES:
		var claw:=d+s*(0.34+0.81*launch-0.17*wind)
		graft("ratchet",p,claw,w*0.45,-s,tint)
		graft("sawCrampon",off(p,claw,0.32*w),claw-s*(0.51+1.02*pull),0.29*w,-s*1.46,tint)
	# 齿盘离轴后露出卡爪。飞行和驻锯阶段由同一个轮轴方法画齿。
	var radius := w*(1.0-0.83*launch)
	_rim_teeth(at,spin,radius,v,tint)
	_wheel(15,at,spin,radius,tint)
	graft("auger",off(at,d,-w*0.134),d+0.055*sin(time*8),w*0.26,1.0,tint)
	if v.z>0.0 and not enemy:
		for s: float in SIDES:
			graft("ratchet",off(at,d,-0.054*w,w*s*0.034),d+s*(0.5+0.41*launch),w*v.z*0.32,-s,tint)

func _pod(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color):
	var spit := _release(age,0.09,0.23)
	var grow := gate(age,0.11,0.27,0.30,0.365)
	var breath := 0.052*sin(time*4.4)
	var size := w*(0.64+0.12*wind-0.41*spit+0.048*grow+breath)
	var at := off(p,d,w*(0.13-0.05*wind))
	graft("auger",off(p,d,-0.013*w),d,0.27*w,1.5,tint)
	graft("sac",at,d,size,1.05+0.24*wind-0.21*spit,tint)
	for s: float in SIDES:
		var root := off(p,d,w*0.063,s*w*0.064)
		var dir := d+s*(0.15+0.68*spit+0.14*wind+breath)
		var shell:=dir+s*(0.036+0.29*spit-0.096*grow)
		graft("seedValve",root,shell,w*(0.73+0.12*wind),-s*1.24,tint)
		graft("podlip",off(root,shell,0.24*w),dir-s*0.064,w*(0.49+0.079*wind),-s,tint)
		_growth_tip(16,0,v.x,off(root,dir,w*0.26),dir+0.15*s,w*0.39,s,tint)
		_growth_tip(16,1,v.y,root,dir+s*0.46,w*0.42,s,tint)
		if v.z>0:
			graft("sac",off(root,dir,w*0.058,w*s*0.068),dir+s*0.59,w*(0.265+0.10*grow)*v.z,s,tint)

func _sieve(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,manual: bool,tint: Color):
	var bite := _release(age,0.087,0.31)
	var cave := gate(age,0.39,0.55,0.62,0.8) if manual else 0.0
	var root:=off(p,d,w*(0.15-0.086*wind+0.11*bite))
	graft("bellows",p,d,0.34*w,1.36,tint)
	# 斜着看进漏斗，前后排齿片有各自的销轴，卷砂时向内拧。
	var crank:=0.13*sin(time*2.46)+wind*0.36-bite*0.93-1.13*cave
	for layer in 2:
		for j in 7:
			var phase_j:=j*TAU/7.0+crank
			if (cos(phase_j)>0.0)!=(layer==1): continue
			var s:=1.0 if sin(phase_j)>0.0 else -1.0
			var lag:=0.019*(j%3)
			var latch:=maxf(_release(age-lag,0.066,0.23),gate(age-lag,0.41,0.55,0.63,0.79) if manual else 0.0)
			var axis:=off(root,d,0.112*w*cos(phase_j),0.136*w*sin(phase_j))
			var turn:=d+sin(phase_j)*(0.41+0.22*wind-0.32*latch)+0.24*cos(phase_j)
			var length:=w*(0.63+0.11*cos(phase_j)-0.14*latch)
			var color:=tint*(Color(0.65,0.6,0.56) if layer==0 else Color.WHITE)
			graft("funnelBlade",axis,turn,length,-s*1.18,color)
			if v.z>0.01:
				var hinge:=off(axis,turn,0.72*length)
				graft("scree",hinge,turn-s*(0.17+0.71*latch),w*0.26*v.z,s*1.18,tint)
			if j in [2,5]: _growth_tip(17,1,v.y,axis,turn+0.44*s,w*0.52,s,tint)
	for s: float in SIDES:
		_growth_tip(17,0,v.x,off(root,d,0,s*w*0.04),d+s*(0.51+wind*0.54),w*0.39,s,tint)
	graft("auger",off(p,d,-0.032*w),d+0.16*crank,w*0.36,1.17,tint)

func _nursery(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,manual: bool,enemy: bool,tint: Color):
	var count := 3 if enemy else (8 if manual else 4+int(v.x))
	var end := (count-1)*0.055
	var lid := maxf(0.79*wind,_release(age,end+0.015,end+0.206))
	var pulse := (0.5+0.5*cos(age*TAU/0.055))*lid if age>=0 and age<end+0.055 else 0.0
	var length := w*(0.61+v.x*0.055)
	var base := off(p,d,-w*0.03*pulse)
	var mouth := off(base,d,length*0.95)
	graft("rack",base,d,length,1.02,tint)
	# 真实孵化间隔 55 ms，后发的幼虫在前一个空位后面。剩余仓格随收招装填。
	var slots := ceili(count*0.5)
	for j in count:
		var k := sat(1.0-(age-j*0.055+0.012)/0.033) if age>=0 else 1.0
		k=maxf(k,smoothstep(end+0.034,end+0.168,age))
		var socket := off(base,d,length*(0.71-(j>>1)*0.62/slots),(1.0 if (j%2) else -1.0)*w*0.055)
		graft("egg",socket,d,w*0.122*k,1.02,tint)
		var side:=1.0 if j%2 else -1.0
		if j%2==0 or v.z>0.01:
			graft("splitHusk",socket,d+side*(0.32+0.96*(1.0-k)),w*0.16,side*1.42,tint)
	var hinge := off(base,d,0.037*w,-0.092*w)
	var lift := d-0.05-1.24*lid+0.025*sin(time*4.2)-0.16*pulse
	if v.z>0:
		graft("hatch",off(p,d,0.05*w,0.107*w),d+0.36+0.81*lid,length*0.68*v.z,-1.0,tint)
	graft("hatch",hinge,lift,length*0.84,1.0,tint)
	_growth_tip(18,0,v.x,hinge,lift-0.42,w*0.38,-1,tint)
	for s: float in SIDES:
		var tooth := d+s*(0.33+0.37*pulse+0.07*sin(time*8.7))
		var tip := off(mouth,d,0.0,s*0.04*w)
		graft("mandible",tip,tooth,w*0.24,-s,tint)
		if v.z>0.01:
			graft("huntWing",tip,tooth+s*(1.77-0.83*lid-0.34*pulse),w*0.38*v.z,s,tint)
		_growth_tip(18,1,v.y,tip,tooth,w*0.29,s,tint)

func _yew(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color):
	var snap := _release(age,0.0,0.22)
	var draw := maxf(wind,gate(age,-0.003,0.018,0.029,0.09))
	var ring := snap*sin(age*96.0)
	var axle := off(p,d,w*(0.49-0.064*snap))
	var bolt := off(p,d,w*(0.15-0.12*draw+0.25*gate(age,0.01,0.064,0.077,0.12)))
	var reload := 1.0-gate(age,0.036,0.074,0.17,0.33)
	for s: float in SIDES:
		var angle := d+s*(1.82+0.48*draw-0.15*ring+0.028*sin(time*2.1+s))
		var tip := off(axle,angle,w*0.395)
		if v.z>0.0:
			var fork := angle-s*0.66
			var bow := off(axle,fork,w*0.319*v.z)
			g.draw_line(bow,bolt,Color("#76d7ca",0.79*v.z),maxf(0.6,0.015*w),true)
			graft("bowarm",axle,fork,w*0.34*v.z,s,tint)
		var string := PackedVector2Array([tip,tip.lerp(bolt,0.5)+Vector2.from_angle(d)*w*0.062*ring,bolt])
		g.draw_polyline(string,COAL,w*0.032,true)
		g.draw_polyline(string,Color("#ade5d5"),w*0.013,true)
		graft("bowarm",axle,angle,w*0.425,s,tint)
		_growth_tip(19,0,v.x,off(axle,angle,w*0.185),angle+s*0.81,w*0.26,s,tint)
		_growth_tip(19,1,v.y,off(bolt,d,w*0.37),d+s*0.51,w*0.30*reload,s,tint)
	graft("auger",off(axle,d,-w*0.132),d,w*0.24,1.22,tint)
	graft("quarrel",bolt,d,w*0.68,1.0,Color(tint,reload))
	for s: float in SIDES:
		var catch_pin:=off(axle,d,0.015*w,s*w*(0.022+0.066*snap))
		graft("forkCollar",catch_pin,d+s*(0.071+0.72*snap),w*0.23,s*1.26,tint)

func _slough(p: Vector2,d: float,w: float,v: Vector3,wind: float,age: float,tint: Color,one_side: float,delay: float):
	var shed := gate(age,0,delay*0.52,delay,delay+0.18)
	var shoot := gate(age,delay,delay+0.062,delay+0.105,delay+0.221)
	var lift:=gate(age,0,delay*0.27,delay,delay+0.12)
	var rib := off(p,d,w*(0.08-0.1*shed+0.22*shoot))
	if one_side==0.0 and v.z>0.01:
		var spine:=off(p,d,0.09*w,-w*0.12*lift)
		graft("hollowSpine",spine,d-0.14*lift,w*v.z*(0.61+0.27*lift),1.05,Color(tint,1.0-shoot))
	for s: float in SIDES:
		if one_side!=0.0 and s!=one_side: continue
		var end := rib
		for i in 3:
			var u := gate(age,delay*0.12+0.042*i,delay*0.57+0.042*i,delay+0.014*i,delay+0.176+0.015*i)
			var circle := 0.026*sin(time*4.6-i*0.48)+wind*0.07
			var dir := d+s*((0.53-i*0.39)*(0.78+wind+u*1.65)+circle)
			var joint := off(end,d,0.0,(circle+u*0.08)*w*s if i==0 else 0.0)
			graft("sheath",joint,dir,w*(0.381-i*0.035),-s,tint)
			if i==1: _growth_tip(20,0,v.x,joint,dir+s*2.4,w*0.33,s,tint)
			if i==2: _growth_tip(20,1,v.y,joint,dir+s*0.43,w*0.36,s,tint)
			end=off(joint,dir,w*0.211)
	graft("effigy",rib,d,w*0.66,1.0,Color(tint,0.9-0.74*shoot))
	if v.z>0:
		graft("hollowSpine",off(rib,d,0.12*w),d,w*v.z*(0.62+0.17*shed),1.21,Color(1.35,1.26,1.29,1.0-0.94*shoot))

func _organ(n: int,p: Vector2,d: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool,enemy := false,side := 0.0):
	match n:
		11: _plough(p,d,w,v,wind,age,tint)
		12: _pump(p,d,w,v,wind,age,tint)
		13: _resonator(p,d,w,v,wind,age,manual,tint)
		14: _pinions(p,d,w,v,wind,age,tint,side)
		15: _saw_joint(p,d,w,v,wind,age,tint,enemy)
		16: _pod(p,d,w,v,wind,age,tint)
		17: _sieve(p,d,w,v,wind,age,manual,tint)
		18: _nursery(p,d,w,v,wind,age,manual,enemy,tint)
		19: _yew(p,d,w,v,wind,age,tint)
		20: _slough(p,d,w,v,wind,age,tint,side,Book.brood_values(kit,n,enemy).x)

func brood_mount(n: int,p: Vector2,a: float,c: Dictionary):
	var m := movement(n,p,a)
	var u := phase(c)
	var side := 1.0 if n%2 else -1.0
	var idle := a+side*(0.47+0.12*Sway.drift(time*2.1,n))+m.spring(0,m.bend*0.54,14)
	var age := time-float(c.start) if not c.is_empty() else -1.0
	var width := 93.0 if n in [13,14,15,18] else 100.0
	var aim := gate(u,0,0.065 if n in [12,14,19] else 0.115,0.65,1)
	var d := m.steer("axis",c.get("start",-1.0),idle,c.get("a",idle),aim)
	var joint := off(p,d,-width*0.12)
	bind_piece(n,joint,d,width,side)
	_organ(n,joint,d,width,0.0,age,growth(n),Color.WHITE,c.get("manual",false))

func brood_quarry(n: int,p: Vector2,a: float,w: float,walk: float,wind: float,e: Dictionary,tint: Color,base:Vector2,facing:float):
	var gait = e.get("footing")
	var tick := time*2.2+n
	var age := time-float(e.get("hit_at",-3.0))
	if age>1.13: age=-1.0
	var kick := _release(age,0.057,0.31)
	var beat := _release(fposmod(age,0.36),0.039,0.17) if age>=0 and n==13 and age<0.99 else kick
	var dig := smoothstep(0.21,0.92,wind)
	var pull := [0.084,0.105,0.022,0.026,0.14,0.06,0.098,0.035,0.078,0.027]
	var push := [0.15,0.14,-0.084,-0.116,-0.094,-0.089,0.154,-0.042,-0.11,0.13]
	var move: float = -pull[n-11]*dig+push[n-11]*beat
	match n:
		11: move+=0.089*kick-0.082*dig
		12: move+=0.13*kick-0.08*dig-0.086*gate(age,0.19,0.28,0.38,0.57)
		13: move+=0.124*dig-0.088*beat
		14: move+=0.073*dig-0.096*beat
		15: move-=0.14*beat
		16: move+=0.14*dig-0.16*beat
		17: move+=0.13*dig-0.12*gate(age,0.11,0.19,0.25,0.43)
		18: move+=0.026*sin(age*TAU/0.055)*gate(age,0,0.021,0.17,0.26)
		19: move-=0.11*beat
		20: move+=0.109*gate(age,0.12,0.26,0.29,0.48)
	var chest := off(p,a,w*(move-0.016*sin(tick)))
	if gait and not sample: gait.remember_body(time,chest,a)
	var open := gate(age,0.13,0.32,0.45,0.74) if n==17 else 0.0
	var pairs := 8 if n==15 else 3
	for s: float in SIDES:
		if n in [13,14,18]:
			var tilt := a+s*(2.47+0.19*sin(time*(17 if n==14 else 10))+0.32*wind-0.36*beat)
			if n==13: tilt+=s*(0.22*dig-0.49*beat)
			if n==14: tilt+=s*(0.34*dig-0.52*beat)
			if n==18:
				tilt+=s*(0.46*dig-0.66*beat)
				graft("huntWing",off(chest,a,0.035*w,s*w*0.091),tilt-s*0.28,w*0.58,s*1.17,tint)
			spr("moth_wing" if n==14 else "wasp_wing",off(chest,a,w*0.18,s*9),w*0.83,s*w*(0.41 if n==14 else 0.30),tilt,0.10,0.5,Color(tint,0.78))
		for j in pairs:
			var phase_id := walk+j*(1.45 if n==15 else PI)+s*PI*0.5
			var x := (float(j)/(pairs-1)-0.5)*0.62
			var reach := 0.33 if n==15 else (0.58 if n in [19,20] else 0.44)
			if n==19 and j==0: reach=0.70
			if n==12: reach=0.52 if j==2 else 0.37
			if n==11 and j==2: reach=0.39+0.19*dig-0.16*kick
			if n==15: reach-=0.15*dig-0.11*gate(age,0.025*j,0.065+0.025*j,0.17+0.025*j,0.32+0.025*j)
			if n==13: reach+=0.14*dig+0.16*beat*(1.0-0.22*j)
			if n==19 and j==0: reach+=0.19*dig-0.22*kick
			if n==17 and j==2: reach+=0.20*dig-0.18*kick+0.1*open
			var hip := off(chest,a,x*w*0.69,s*w*0.10)
			var knee := off(chest,a,w*(x+0.041*cos(phase_id)),w*s*(reach*0.77+0.024*sin(phase_id)))
			var foot := off(p,a,w*(x*1.46+0.078*cos(phase_id)+(0.17*dig-0.28*kick if n==11 and j==2 else 0.0)),w*s*(reach+0.042*sin(phase_id)))
			if gait:
				foot=gait.toe(j,s,base,facing,w)
				var lateral:float=reach-gait.spread(n,j)
				foot+=Vector2(0.17*dig-0.28*kick if n==11 and j==2 else 0.0,s*lateral).rotated(a)*w
				knee=gait.knee(j,s,hip,foot,a,w)
			match n:
				11:
					if j==0: foot-=Vector2.from_angle(a)*0.19*w*kick
				12:
					if j==2: foot+=Vector2(0.17*dig-0.079*kick,s*0.16*kick).rotated(a)*w
				15:
					if (j==0 or j==pairs-1):
						graft("sawCrampon",foot,a+s*(0.82-0.54*beat),w*0.21,-s*1.24,tint)
				16:
					knee+=Vector2(0.041*j*beat,s*(0.19*dig-0.079*beat)).rotated(a)*w
				17:
					if j==2: knee+=Vector2(0.09*dig+0.16*kick,s*(0.19*dig-0.28*open)).rotated(a)*w
				19:
					if j==0: foot+=Vector2(-0.11*dig-0.24*beat,0.12*s*dig).rotated(a)*w
				20:
					foot+=Vector2(-0.19*kick,0.13*s*dig).rotated(a)*w
			var girth := 0.61 if n in [12,20] else (1.48 if n==11 or (n==19 and j==0) else 1.06)
			if gait and not sample: gait.remember_leg(j,s,hip,knee,foot)
			limb("femur",hip,knee,s,girth,tint)
			limb("shin",knee,foot,s,1.22*girth,tint)
			if n==11 and j==2:
				var scoop := a-s*0.48+s*(wind-kick)*0.72+0.13*sin(phase_id)
				spr("spade",knee,w*0.43,s*w*0.224,scoop,0.16,0.54,tint)
			if n==17 and j==2: graft("funnelBlade",foot,a-s*(0.54+kick*0.74-0.42*open),w*0.37,-s,tint)
		var root := off(chest,a,w*0.31,s*0.072*w)
		var distal := off(root,a+s*(0.71+0.15*sin(tick+s)),w*0.22)
		limb("tibia",root,distal,s,0.49,tint)
		limb("shin",distal,off(distal,a+s*(1.33+0.33*sin(tick*1.5+s)),w*0.15),s,0.58,tint)
	var tail := n in [13,15,16,18]
	var main := off(chest,a,w*(-0.13 if tail else (0.33 if n==12 else 0.26)))
	var axis_angle := a+(PI if tail else 0.0)+0.08*sin(tick*1.37)*(1.0-dig)
	if n==11: axis_angle+=0.19*dig-0.31*beat
	if n==12: axis_angle+=0.17*(dig-beat)
	if n==13: axis_angle+=0.30*dig-0.41*beat
	if n==15: axis_angle+=0.44*dig-0.54*beat
	if n==17: axis_angle+=0.23*dig-0.32*open
	if n==16 or n==18: axis_angle+=0.34*dig-0.29*kick
	if n in [14,20]:
		for s: float in SIDES:
			var glide := gate(age,0.15,0.31,0.36,0.53)
			var flare := 1.55+wind*0.74+0.27*sin(time*8)-kick*1.15 if n==14 else 2.2-dig*0.95-glide*1.44
			var hinge := off(chest,a,0.02*w,w*(0.133+glide*0.1)*s)
			_organ(n,hinge,a+s*flare,w*0.78,wind,age,Vector3.ZERO,tint,true,true,s)
	spr("b%d"%n,chest,w,0,a,0.5,0.5,tint)
	if n==20:
		var reveal:=gate(age,0.0,0.076,0.19,0.35)
		graft("hollowSpine",off(chest,a,-w*0.35),a+0.18*(dig-reveal),w*(0.74+0.41*reveal),1.11,Color(tint,0.52+0.47*reveal))
	if n not in [14,20]:
		_organ(n,main,axis_angle,w*(0.91 if n in [15,19] else 0.78),wind,age,Vector3.ZERO,tint,true,true)
	if wind>0.15: glow(main,w*0.49,Color("#ff5633"),0.57*wind)
