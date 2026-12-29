extends "res://scripts/reboot/hunt/hunt_brood_rig.gd"
## 同一组骨节给甲节、特殊怪、图鉴和掉落图标使用。角度在父关节局部空间中计算。
const Path = preload("res://scripts/reboot/hunt/hunt_deep_path.gd")
const DEEP_BODY := ["locust","froghopper","carver","lodestone","torchMoth","tortoise","silverfish","bombardier","weaver","sandRib"]

func _organ(n: int,p: Vector2,d: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool,enemy:=false,side:=0.0):
	match n:
		21: _spring_leg(p,d,w,wind,age,v,tint,manual)
		22: _froth_sac(p,d,w,wind,age,v,tint)
		23: _leaf_scissors(p,d,w,wind,age,v,tint,manual)
		24: _magnetic(p,d,w,wind,age,v,tint)
		25: _candle(p,d,w,wind,age,v,tint)
		26: _thorn_cap(p,d,w,wind,age,v,tint,manual)
		27: _ink_brush(p,d,w,wind,age,v,tint,manual)
		28: _gun(p,d,w,wind,age,v,tint)
		29: _shuttle_loom(p,d,w,wind,age,v,tint,manual,enemy)
		30: _jaw_rows(p,d,w,wind,age,v,tint,manual)
		_: super._organ(n,p,d,w,wind,age,v,tint,manual,enemy,side)

# A、B 各两层特征长在父部件上，各层独立插值。异化自带单独的关节和反馈。
func _buds(id: String,amount: float,p: Vector2,d: float,w: float,side: float,tint: Color,step:=0.62,wide:=1.0):
	if amount<0.01: return
	for j in 2:
		var grow:=sat(amount-j)
		if grow<0.01: break
		var a:=d+side*(0.12*j+0.045*sin(time*3.1+j))
		graft(id,off(p,d,j*w*step,j*w*side*0.14),a,w*grow*(1.0-0.14*j),side*wide,tint)

# 一段股节、一段胫节，以折叠角决定足尖高度。后膝在足尖离地时才展开。
func _spring_leg(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool,mirror_sign:=1.0):
	var hunt: Dictionary=arms.casts.get(21,{}) if manual and v.z>0.01 and arms!=null else {}
	var beats:=1 if not manual else 1+int(hunt.get("hunt_step",2))
	var cycle:=fposmod(age,Path.STEP)/Path.STEP if age>=0.0 else -1.0
	var leap:=gate(age,3*Path.STEP,3*Path.STEP+0.058,beats*Path.STEP,beats*Path.STEP+0.156) if beats>3 else 0.0
	var land:=gate(age,0.56,0.722,0.75,0.89) if manual else 0.0
	var swivel:=leap*angle_difference(a,hunt.get("turn",a))
	var force:=gate(cycle,0.22,0.79,0.99,1.23) if age>=0 and age<beats*Path.STEP else 0.0
	if age>=beats*Path.STEP: force=_release(age-beats*Path.STEP,0.02,0.185)
	elif cycle>=0 and age>=Path.STEP: force+=_release(cycle,0.02,0.28)
	for j in (2 if v.z>0.01 else 1):
		var s:=mirror_sign*(1.0 if j==0 else -1.0)
		var k:=w*(1.0+0.12*land) if j==0 else w*v.z*(0.64+0.36*leap)
		var axis:=a+swivel*(0.56 if j==0 else 0.77)-s*0.23*leap
		var brace:=maxf(wind,gate(cycle,0,0.17,0.24,0.49)*(1.0-force)) if age<beats*Path.STEP else 0.0
		var pin:=off(p,axis,0.04*k,s*k*(0.035+0.11*leap))
		var thigh:=axis-s*(1.03+0.58*brace-0.71*force+0.041*sin(3*time)+0.17*land)
		var knee:=off(pin,thigh,0.58*k)
		var shin:=axis+s*(1.34+0.52*brace-0.92*force-0.18*leap)
		var heel:=off(knee,shin,0.55*k)
		if j==1: graft("fluted",p,p.angle_to_point(pin),maxf(0.13*w,p.distance_to(pin)),2.60,tint)
		graft("haunch",pin,thigh,0.635*k,s*1.12,tint)
		graft("strut",knee,shin,0.58*k,s*1.39,tint)
		var tendon:=off(knee,thigh,-0.073*k,s*0.095*k)
		var tether:=off(heel,shin,-0.12*k)
		if v.y>0.0:
			for b in 2:
				var span:=sat(v.y-b)
				if span>0:
					var h:=off(pin,a,-0.05*k,s*k*(0.055+b*0.052))
					var e:=tether.lerp(tendon,0.43+0.17*b)
					graft("legCord",h,h.angle_to_point(e),h.distance_to(e)*span,1.27,tint)
		graft("talonPivot",off(knee,thigh,-0.24*k),thigh-s*0.31*land,0.31*k,1.51*s,tint)
		var toe:=axis+s*(0.15+0.89*brace-0.53*force)
		graft("spurTalus" if j==0 else "pursuitTalon",off(heel,toe,-0.065*k),toe,k*(0.42+0.11*land),1.31*s,tint)
		if j==1:
			var fork:=toe-s*(0.23+0.96*leap)
			graft("pursuitTalon",off(heel,fork,-0.052*k),fork,k*(0.29+0.29*leap),-1.57*s,tint)
		_buds("strut",v.x,off(heel,toe,0.15*k),toe+s*0.37,k*0.24,s,tint)
		glint(heel,toe,w*0.107,Book.tint(21),force*0.72)

func _froth_sac(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color):
	var squirt:=gate(age,0.026,0.116,0.21,0.45)
	var inhale:=maxf(wind,_release(age,0.026,0.11))
	var pulse:=0.045*sin(4.3*time)
	var dist:=w*(0.74+0.13*inhale-0.154*squirt)
	var lip:=off(p,a,dist*0.79)
	var nozzle:=a+0.12*inhale-0.21*squirt
	for side: float in SIDES:
		var angle:=a+side*(0.72-0.37*squirt+0.16*inhale+pulse)
		_buds("siphuncle",v.x,off(lip,a,-0.13*w,side*0.094*w),angle,w*0.36,side,tint,0.46,1.18)
		graft("shutter",off(p,a,0.021*w,side*w*0.085),a+side*(0.31+0.21*inhale),w*0.57,-side,tint)
	graft("broth",p,a,dist,1.1+pulse+0.12*inhale-0.28*squirt,tint)
	if v.z>0.01:
		for j in 3:
			var root:=off(p,a,dist*(0.19+j*0.17),-w*(0.215+0.062*sin(time*3.3+j)-0.11*squirt))
			graft("bladder",root,a-1.53+j*0.17,w*v.z*(0.24+0.066*j)*(1.0-0.43*squirt),1.42,tint)
	for s: float in SIDES:
		_buds("oilGem",v.y,off(p,a,dist*0.27,s*w*0.095),a-s*0.28,w*0.196,s,Color(0.52,1.32,0.54)*tint,1.1,1.3)
	graft("foamNozzle",lip,nozzle,w*(0.37+0.25*squirt),1.45-0.65*squirt+0.17*inhale,tint)
	for side: float in SIDES:
		var start:=off(p,a,dist*0.09,w*0.12*side)
		graft("foamFilm",start,a+side*(0.07-0.23*squirt),dist*0.84,-side*(0.81+0.19*inhale-0.31*squirt),Color(tint,0.87))
	if squirt>0.01:
		var lip_tip:=off(lip,nozzle,w*(0.32+0.23*squirt))
		graft("foamFilm",lip_tip,nozzle,w*0.28*squirt,0.54,tint)
	glow(lip,w*0.29,Book.tint(22),0.44*inhale+0.10)

func _leaf_scissors(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool):
	var k:=1.0 if manual else 0.73
	var age_at:=age/k
	var stamp:=Path.SHEAR_CLOSE
	var pressure:=gate(age_at,stamp-0.043,stamp+0.02,stamp+0.074,stamp+0.24)
	var pry:=gate(age_at,0.11,0.26,stamp-0.055,stamp)
	var released:=gate(age_at,stamp,stamp+0.04,stamp+0.346,stamp+0.53) if manual else 0.0
	var idle:=(0.22+0.047*sin(time*3.1))*(1.0-gate(age_at,0,0.094,stamp+0.075,stamp+0.24))
	var pivot:=off(p,a,w*(0.265+0.109*pressure-0.088*wind),w*(-0.058*pry+0.069*pressure))
	for s: float in [1.0,-1.0]:
		var open:=Path.scissor_arm(age,manual,s)+s*(idle+wind*(0.33 if s>0 else 0.74))
		var rot:=a+open
		var pin:=off(pivot,rot,0,s*w*0.024)
		var length:=w*(0.76 if s<0 else 0.655)
		# 指环和刃身刚接在同一根轴上，刃尖过轴时环柄同步越位。
		graft("shearGrip",pivot,a+PI+open*0.78+s*0.19,w*(0.443 if s<0 else 0.325),s,tint)
		graft("shearKnife" if s<0 else "shearAnvil",pin,rot,length,-s*1.12,tint)
		_buds("rivetLeaf",v.x,off(pin,rot,0.72*length),rot+0.075*s,0.263*w,-s,tint,0.53)
		_buds("canine",v.y,off(pin,rot,w*0.24),rot-0.98*s,w*0.17,s,tint,0.79)
		if v.z>0.01:
			var slot:=off(pin,rot,0.19*length,s*w*0.065)
			var peel:=s*(0.14+0.28*pry+0.61*released)
			graft("shearLiner",slot,rot+peel,length*0.92*v.z*(1.0-released),-s*1.69,tint)
			graft("shearAxle",slot,rot,w*0.086,1.8,Color(tint,0.85))
	graft("shearAxle",off(pivot,a,-w*0.14),a,w*0.29,1.49,tint)
	glint(pivot,a,w*0.163,Book.tint(23),pressure)

func _magnetic(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color):
	var press:=maxf(wind,gate(age,0,0.084,0.11,0.24))
	var draw:=gate(age,0.093,Path.POLE,0.31,0.53)
	var flip:=gate(age,Path.FLIP,0.73,0.81,1.04)*v.z
	var tips:=PackedVector2Array()
	for s: float in SIDES:
		var angle:=a+s*(0.89+0.45*press-0.57*draw-1.26*flip+0.06*sin(3.8*time))
		var elbow:=off(p,angle,w*(0.34+0.05*v.x))
		var rot:=a+s*(-0.33-press*0.23+0.88*draw-0.28*flip)
		var tip:=off(elbow,rot,w*(0.48+0.067*v.x))
		var ore:="bluePole" if s>0 else "redPole"
		graft("magnetRod",p,angle,w*(0.405+0.06*v.x),1.55*s,tint)
		_buds("recoil",v.x,elbow,rot,w*0.18,s,tint)
		var head:=off(elbow,rot,0.069*w*v.x)
		graft(ore,head,rot,0.52*w,s,tint)
		graft("polarHook",off(head,rot,w*0.236),rot+s*(0.32*draw-0.77*flip),w*0.35,-s*1.34,tint)
		_buds("magnetFilings",v.y,off(head,rot,w*0.31,s*w*0.062),rot+s*(0.99-0.7*press),w*0.26,s,tint)
		if v.z>0.01:
			var spare:=rot+s*(0.82+0.97*flip)
			graft("redPole" if s>0 else "bluePole",off(elbow,rot,0.06*w),spare,w*0.39*v.z,s,tint)
		glow(tip,w*0.235,Color("#fe694e" if s<0 else "#65d4ff"),0.13+press*0.65+draw*0.47)
		tips.append(tip)
	if press>0.31 or draw>0.12 or flip>0.25: electric(tips[0],tips[1],maxf(draw,press)*0.45+flip*0.35,24)
	graft("shearAxle",off(p,a,-0.085*w),a,w*0.25,1.40,Color("#a6bbbf")*tint)

func _lamp_moth(p: Vector2,a: float,w: float,beat: float,tint: Color):
	for s: float in SIDES:
		graft("mothMantle",p,a+s*(2.0+beat*0.66),0.84*w,s*1.28,tint)
		graft("mothMantle",p,a+s*(2.84+beat*0.19),0.60*w,s*1.22,tint)
	graft("oilGem",off(p,a,-0.49*w),a,w*0.68,1.3,tint)

func _candle(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color):
	var toss:=gate(age,0.03,0.14,0.19,0.45)
	var shutter:=maxf(wind,gate(age,0,0.15,0.29,0.63))
	var tilt:=a+0.062*sin(time*2.7)-0.37*wind+0.19*toss
	var hinge:=off(p,tilt,w*(0.30+0.085*toss))
	var wick:=off(hinge,tilt,w*(0.36+0.08*toss))
	graft("lanternStem",p,tilt,w*0.39,1.36,tint)
	var shine:=0.73+0.12*sin(time*4.6)+0.15*wind
	glow(wick,w*0.41,Book.tint(25),shine)
	# 铜灯把灯芯推出灯罩，伸出时保留细杆和衔接的铜环。
	graft("fluted",off(hinge,tilt,-0.10*w),tilt,w*(0.35+0.09*toss),0.91,tint)
	graft("shearAxle",off(hinge,tilt,0.135*w),tilt,0.178*w,1.31,tint)
	graft("oilGem",off(wick,tilt,-w*0.28),tilt,w*0.54*(1.0-0.53*toss),1.43,tint)
	for s: float in SIDES:
		var unfurl:=gate(age,0.03,0.16,0.25,0.54)
		var bowl:=tilt+s*(0.23+0.86*shutter+0.054*sin(time*3.2))
		graft("wickShell",hinge,tilt+s*(0.11+0.56*unfurl),w*0.50,s*1.21,tint)
		if v.z>0.01:
			var root:=off(wick,tilt,-0.08*w)
			graft("wingShield",root,tilt+s*(2.65-1.28*unfurl+0.11*sin(time*8.3)),w*0.65*v.z,s*1.38,tint)
		graft("shutter",hinge,bowl,0.62*w,-s*1.14,tint)
		_buds("shutter",v.x,off(hinge,bowl,0.19*w,0.12*w*s),bowl+s*0.34,w*0.36,-s,tint)
		_buds("oilGem",v.y,off(hinge,bowl,0.37*w,s*0.125*w),bowl+s*1.19,w*0.19,s,tint,0.69,1.22)
	if v.z>0.01: _lamp_moth(wick,tilt,w*0.43*v.z,sin(time*20)*0.48+0.33-0.52*toss,tint)
	glint(wick,tilt,0.11*w,Book.tint(25),0.5*shine)

func _thorn_cap(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool):
	var spread:=maxf(wind*0.79,gate(age,0.01,Path.COVER,0.958,1.133)) if manual else 0.0
	var thrust:=gate(age,0.04,Path.COVER,0.20,0.365)
	var shed:=gate(age,0.984,Path.DROP,1.14,1.22) if manual else 0.0
	var folded:=gate(age,0,0.064,0.177,0.346) if not manual else 0.0
	var post:=off(p,a,w*(0.28+0.179*thrust-0.146*wind-0.132*shed))
	graft("fluted",off(p,a,-w*0.096),a,0.49*w,1.72,tint)
	for j: int in [0,5,1,4,2,3]:
		var index: float=(j-2.5)/2.5
		var side:=signf(index)
		var lock:=Path.raise_quill(age,j) if manual else 0.0
		var fan:=a+index*(0.48+0.918*spread-0.439*folded+0.031*sin(time*3.6+j*0.28))
		var joint:=off(post,fan,w*(0.25+0.086*thrust+0.029*v.x))
		var raking:=fan+side*(0.282*(1.0-folded)-0.22*spread+0.45*shed)
		var cap:=off(joint,raking,w*(0.21+0.071*v.x))
		graft("parasolRib",post,fan,post.distance_to(joint)*1.11,side*1.18,tint)
		graft("parasolFin",joint,raking,w*(0.35+0.067*v.x),side*(0.78+0.58*spread),tint)
		_buds("fluted",v.x,cap,raking,w*0.22,side,tint,0.38,1.04)
		graft("jadeQuill",cap,raking,w*(0.22+0.15*folded),side,tint)
		_buds("jadeQuill",v.y,off(cap,raking,0.09*w),raking+0.47*side,w*0.26,side,tint,0.40)
		if v.z>0.01:
			var bearing:=raking+side*(0.71-0.976*lock+0.47*shed)
			graft("springQuill",joint,bearing,w*(0.34+0.28*lock)*v.z*(1.0-shed),1.36*side,tint)
			glint(off(joint,bearing,w*0.54),bearing,0.108*w,Book.tint(26),lock)
	graft("shearAxle",off(post,a,-0.105*w),a,0.23*w,1.35,Color("#adfddf")*tint)

func _ink_brush(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool):
	var return_at:=Path.INK_END+0.085
	var white:=manual and v.z>0.01 and age>=return_at
	var elapsed:=age-return_at if white else age-Path.INK_START
	var draw:=gate(age,0.025,0.12,0.54,0.73)
	if white: draw=maxf(draw,gate(age,0.635,0.74,1.065,1.215))
	var wave:=sin(sat(elapsed/(Path.INK_END-Path.INK_START))*TAU)*(-1.0 if white else 1.0)
	var swipe:=draw*wave
	var reverse:=gate(age,Path.INK_END-0.05,return_at,1.04,1.28)*v.z if manual else 0.0
	var handle:=a-0.49*wind-0.93*swipe+0.06*sin(time*3.1)+0.24*reverse
	var ferrule:=off(p,handle,w*(0.47+0.058*draw))
	graft("quillHandle",p,handle,w*0.55,1.42,tint)
	for j in 7:
		var slow:=sin(sat((elapsed-0.01*j)/(Path.INK_END-Path.INK_START))*TAU)*(-1.0 if white else 1.0)
		var axis_tip:=handle+(j-3)*(0.13+0.061*draw)+0.25*wind+draw*(0.91*wave-0.53*slow)+0.054*cos(time*4+j*0.67)
		graft("inkHair",ferrule,axis_tip,w*(0.56-0.053*absf(j-3)),1.03,tint)
	for s: float in SIDES:
		_buds("inkHair",v.x,off(ferrule,handle,0.056*w,0.065*w*s),handle+s*(0.56+0.16*draw)+0.25*swipe,0.42*w,s,tint)
		_buds("oilGem",v.y,off(ferrule,handle,-0.17*w,0.08*w*s),handle+0.49*s,w*0.17,s,tint*Color(0.39,0.78,2.35),0.87,1.23)
	for s: float in SIDES:
		var strand:=handle+s*(0.28+0.37*draw)+0.28*swipe-0.21*reverse
		graft("splitBristle",ferrule,strand,w*(0.47+0.16*reverse),s*0.79,tint)
	if v.z>0.01:
		var turn:=handle+0.78*draw*wave+gate(age,0.49,0.59,0.68,0.83)*1.28
		if white: glint(ferrule,turn,w*0.18,IVORY,draw)
		graft("chalkHair",off(ferrule,turn,-0.085*w),turn,(0.55+0.22*reverse)*w*v.z,0.77+0.74*reverse,tint)

func _gun(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color):
	var ready:=maxf(wind,_release(age,Path.FIRE-0.01,Path.FIRE+0.017))
	var kick:=gate(age,Path.FIRE-0.02,Path.FIRE+0.04,0.23,0.57)
	var tilt:=a-0.13*ready-0.19*kick+0.021*sin(3.1*time)
	var vent:=gate(age,Path.FIRE+0.01,0.234,0.42,0.64)
	var bore:=off(p,tilt,w*(0.21-0.344*kick+0.106*ready))
	graft("magnetRod",off(p,a,-0.076*w),a,w*0.71,2.44,tint)
	for s: float in SIDES:
		graft("strut",off(p,a,0.14*w,0.22*w*s),a-s*0.43,w*0.40,1.75*s,tint)
		graft("recoil",off(p,a,-0.046*w,s*0.123*w),a+s*(0.31+0.20*kick),w*0.46,1.36*s,tint)
		_buds("firePod",v.y,off(p,a,0.03*w,s*0.218*w),a+0.24*s,0.25*w,s,tint,0.88,1.29)
		if v.z>0.01:
			var fin:=tilt+s*(0.60+0.65*ready+0.20*kick)
			graft("bore",off(bore,tilt,0.22*w,0.085*w*s),fin,w*0.50*v.z,s,tint)
			graft("firePod",off(bore,tilt,0.22*w,0.085*w*s),fin,w*0.29*v.z,s,tint)
	graft("bore",bore,tilt,w*0.69,1.25,tint)
	for s: float in SIDES:
		var latch:=off(bore,tilt,0.18*w,0.061*w*s)
		var lift:=tilt+s*(2.79-0.94*vent)
		graft("kilnVent",latch,lift,0.336*w,s*1.45,tint)
		if vent>0:
			graft("flameTongue",latch,lift+s*0.32,0.29*w*vent,s*0.63,tint)
	var nozzle:=off(bore,tilt,w*0.687)
	_buds("clampBand",v.x,off(nozzle,tilt,-0.36*w),tilt,w*0.18,1,tint,0.74,3.2)
	graft("clampBand",off(nozzle,tilt,-w*0.094),tilt,w*0.186,3.42,tint)
	var ignited:=gate(age,Path.FIRE-0.012,Path.FIRE+0.008,0.20,0.31)
	glow(nozzle,w*0.37,Book.tint(28),0.21+0.49*ready+0.22*kick)
	graft("flameTongue",nozzle,tilt-0.12,0.55*w*ignited,1.19,tint)
	glint(nozzle,tilt,w*0.19,Book.tint(28),ignited)

func _shuttle_loom(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool,enemy: bool):
	var pose_data: Dictionary={} if enemy or arms==null else arms.casts.get(29,{})
	var knots: int=pose_data.get("stitches",5 if manual else 3)
	var reverse_at: float=0.53 if enemy else pose_data.get("pull_at",knots*Path.STITCH+0.16)
	var phase:=age-reverse_at
	var pull:=gate(phase,-0.139,-0.009,0.046,0.204) if (enemy or v.z>0.01 and manual) else 0.0
	var reach:=0.185 if enemy else Path.STITCH
	var beat:=gate(age,0,0.032,reach*(1 if enemy else knots),reverse_at)
	var advance:=gate(fposmod(age,reach)/reach,0.05,0.77,0.93,1.11)*beat
	var travel:=advance-0.60*pull
	var spindle:=off(p,a,w*(0.218+0.093*travel-0.098*wind-0.056*pull))
	var angle:=a+PI*0.5+0.21*travel-0.32*pull+0.043*sin(2.46*time)
	var span:=w*(0.52+v.x*0.10)
	var eye:=off(p,a,w*(0.45+0.235*travel-0.18*wind))
	var pinch:=gate(phase,-0.117,0.0,0.086,0.19)
	for s: float in SIDES:
		var pole:=off(spindle,angle,s*0.48*span)
		var pivot:=a+s*(0.03+0.41*wind-0.295*advance+0.26*pull+0.061*sin(time*2.4))
		var tip:=off(pole,pivot,w*0.42)
		graft("crimper",pole,pivot,w*0.50,s*1.07,tint)
		slash_thread(tip,eye,0.018*w)
		_buds("bobbin",v.x,pole,angle+PI*0.5*(1-s),0.18*w,s,tint,0.64,1.47)
		if v.z>0.01 or enemy:
			var grab:=a+s*(0.72-1.22*pinch+0.12*advance)
			graft("stitchClasp",pole,grab,w*0.54*(1.0 if enemy else v.z),s*1.4,tint)
	graft("stitchSpool",off(spindle,angle,-0.5*span),angle,span,1.02+0.53*pull,tint)
	graft("stitchAwl",eye,a,w*(0.51+0.17*advance),2.01,tint)
	for s: float in SIDES:
		_buds("canine",v.y,off(eye,a,w*0.37),a+s*0.74,w*0.213,s,tint)

func slash_thread(p: Vector2,q: Vector2,width: float):
	g.draw_line(p,q,COAL,width*2.45,true)
	g.draw_line(p,q,Color("#feaabd"),width,true)

func _jaw_rows(p: Vector2,a: float,w: float,wind: float,age: float,v: Vector3,tint: Color,manual: bool):
	var hit:=Path.BITE_AT if manual else 0.31
	var widen:=maxf(wind,gate(age,0.02,hit-0.19,hit-0.105,hit))
	var slam:=gate(age,hit-0.061,hit+0.01,hit+0.05,hit+0.18)
	var spit:=gate(age,0.665,0.758,0.794,0.908)*v.z if manual else 0.0
	var lower:=0.17+0.51*widen-0.157*slam+0.27*spit+0.034*sin(time*3.7)
	var swallow:=gate(age,hit-0.01,hit+0.103,hit+0.147,hit+0.27)
	var hinge:=off(p,a,w*(0.042+0.137*slam-0.16*swallow+0.08*spit))
	graft("gore",hinge,a,w*(0.76-0.24*widen),0.74+1.56*widen,tint)
	if v.z>0.01:
		for j in range(-2,3):
			graft("boneFork",off(hinge,a,0.16*w,j*0.04*w),a+j*(0.18+0.11*widen),w*v.z*(0.62+0.55*spit-0.074*absf(j)),1.43,tint)
	for s: float in SIDES:
		var start:=off(hinge,a,0.059*w,s*0.087*w)
		var turn:=a+s*lower
		var length:=w*(0.78+0.062*v.x)
		var angles:=turn+0.15*s
		var base:=off(start,turn,0.057*w,s*0.041*w)
		_buds("sandRib",v.x,base,angles+s*1.36,w*0.28,s,tint,0.51)
		graft("shearAxle",off(start,turn,-0.066*w),turn,0.19*w,1.53,tint)
		for j in 6:
			var root:=off(start,turn,length*(0.18+0.132*j),s*length*0.048*sin(j*0.63))
			var bite:=a-s*(0.93+0.21*widen-0.39*slam)+0.11*sin(j)*s
			graft("canine",root,bite,w*(0.18 if j%2==0 else 0.266),s*1.47,tint)
		graft("toothBed",start,turn,length,-s*1.12,tint)
		_buds("canine",v.y,off(start,turn,0.67*w),a-0.71*s,w*0.26,s,tint,0.56,1.37)
	for j in range(2,-1,-1):
		var down:=gate(age-0.042*(2-j),hit-0.096,hit+0.035,hit+0.099,hit+0.22)
		var joint:=off(p,a,w*(0.105+0.128*j-0.159*down+0.045*spit))
		for side: float in SIDES:
			graft("throatFold",joint,a+side*(1.04-0.34*down-0.32*spit),w*(0.224+0.045*j+0.054*widen),1.13*side,tint)
	glint(off(hinge,a,0.58*w),a+0.32,0.17*w,Book.tint(30),slam)

# 各种猎物的腹甲、头甲和器官分别沿脊柱运动。飞蝗收后腿，蛾子扬翅，
# 络新妇靠前两对足抽线。沙蠕的五节腹甲沿钻出的路径交错起伏。
func brood_quarry(n: int,p: Vector2,a: float,w: float,walk: float,wind: float,e: Dictionary,tint: Color,base:Vector2,facing:float):
	if n<21:
		super.brood_quarry(n,p,a,w,walk,wind,e,tint,base,facing)
		return
	var gait = e.get("footing")
	var t:=time*2.9+n
	var age:=time-float(e.get("hit_at",-5.0))
	if age>1.39: age=-1.0
	var strike: float=[0.22,0.10,0.33,0.24,0.16,0.14,0.25,0.19,0.13,0.52][n-21]
	var recoil: float=[0.16,-0.084,0.107,0.074,-0.134,0.126,0.094,-0.21,0.046,0.179][n-21]
	var thrust:=gate(age,0,strike,strike+0.035,strike+0.27)
	if n==21 and age>=0 and age<0.74:
		thrust=gate(fposmod(age,Path.STEP),0.013,0.19,0.205,0.275)*(0.72 if age<Path.STEP*2 else 1.39)
	var brace:=smoothstep(0,0.88,wind)
	var shift:=w*(-0.084*brace+recoil*thrust)
	var lean:=a+(0.038*sin(t)-0.062*brace)*(1.0-thrust)
	if n==21:
		var leap:=sin(fposmod(age,Path.STEP)*PI/Path.STEP) if age>=0.0 and age<3*Path.STEP else 0.0
		shift+=w*(0.16*thrust-0.12*brace)
		lean+=0.12*brace-0.17*leap
	if n==29: shift-=w*0.17*gate(age,0.44,0.53,0.59,0.74)
	if n==26:
		shift-=w*0.12*brace
		lean+=0.098*sin(time*7.0)*(1.0-brace)*(1.0-thrust)
	if n==23: lean+=0.24*brace-0.34*gate(age,0.151,0.342,0.389,0.60)
	match n:
		22:
			lean+=0.18*brace-0.36*thrust
			shift+=w*(0.147*brace-0.11*thrust)
		24:
			lean-=0.16*brace-0.14*thrust
			shift+=w*(0.079*thrust-0.071*brace)
		25:
			lean+=0.19*brace-0.18*thrust
			shift+=w*(0.11*brace-0.066*thrust)
		27: lean+=0.37*brace-0.38*thrust
		28: lean+=0.12*brace-0.29*thrust
	var chest:=off(p,a,shift+0.012*w*cos(walk),w*0.021*sin(t))
	if gait and not sample: gait.remember_body(time,chest,lean)
	if n==30:
		_sandworm(chest,lean,w,walk,wind,age,thrust,tint)
		return
	var z:=w*(1.0+0.026*sin(t*1.28))
	var tail:=off(chest,lean,-z*(0.56 if n!=27 else 0.66))
	var back:=n in [22,25,27,28,29]
	var neck:=off(chest,lean,0.247*w)
	var head:=off(neck,lean,0.085*w-0.043*w*brace)
	for s: float in SIDES:
		var wing_base:=off(neck,lean,-w*0.21,s*0.12*w)
		if n in [21,22,23,25]:
			var flap:=sin(time*(22.0 if n==23 else (8.0 if n==25 else 4.0))+0.12*s)
			if n==25:
				var open:=1.69+0.34*flap+0.99*brace-0.65*thrust
				graft("wingShield",wing_base,lean+s*(open+0.41),w*0.70,s*1.37,tint)
				graft("mothMantle",wing_base,lean+s*open,w*0.91,s*1.40,tint)
				graft("mothMantle",wing_base,lean+s*(open*0.41+1.93),w*0.76,s*1.38,tint)
			elif n==23:
				var rot:=lean+s*(2.17+0.40*flap+0.59*brace-0.70*thrust)
				spr("wasp_wing",wing_base,0.87*w,s*w*0.36,rot,0.10,0.5,tint)
				graft("flakeWing",wing_base,rot+s*0.44,0.60*w,1.36*s,tint)
			else:
				graft("flakeWing",wing_base,lean+s*(2.63+0.18*flap-0.47*thrust),w*0.84,s*(1.37 if n==21 else 2.09),tint)
		var pairs:=4 if n==29 else (2 if n==21 else 3)
		for j in pairs:
			var f:=float(j)/float(pairs-1)
			var phase_angle:=walk+PI*j+s*PI*0.50
			var spool:=sin(age*TAU/Path.STITCH)*gate(age,0,0.06,0.36,0.57) if n==29 else 0.0
			var stride:=cos(phase_angle)*(0.073 if n!=29 else 0.12)+spool*0.059
			if n==21: stride+=(0.27*brace-0.23*thrust)*(1.0-0.65*f)
			var span: float=[0.43,0.42,0.39,0.49,0.32,0.46,0.28,0.46,0.73][n-21]
			var thick: float=[0.82,0.86,0.65,1.12,0.60,1.13,0.54,1.07,0.66][n-21]
			var root:=off(chest,lean,(f*0.42-0.15)*w,w*s*0.102)
			var bend:=(f-0.5)*0.9+stride+0.10*thrust-0.07*wind
			var knee:=off(chest,lean,w*bend*0.81,w*s*(span*0.76+0.05*sin(phase_angle)))
			var foot:=off(p,a,w*(bend+0.05*stride),w*s*(span+0.038*sin(phase_angle+0.42)-0.039*brace))
			if gait:
				foot=gait.toe(j,s,base,facing,w)
				var press:=0.10*thrust-0.07*wind+spool*0.059
				if n==21: press+=(0.27*brace-0.23*thrust)*(1.0-0.65*f)
				foot+=Vector2(press,-0.039*brace*s).rotated(a)*w
				knee=gait.knee(j,s,root,foot,a,w)
			if n==24 and j==2:
				knee+=Vector2(0.26*thrust,0.17*s*brace).rotated(a)*w
				foot+=Vector2(0.26*brace-0.31*thrust,-s*0.18*thrust).rotated(a)*w
				graft("polarHook",foot,lean-s*(0.41+0.49*brace),0.17*w,s*1.34,tint)
			if n==28:
				knee+=Vector2(-0.18*thrust,0.16*s*brace).rotated(a)*w
				foot+=Vector2(-0.26*(1.0-f)*thrust,s*(0.17*brace+0.15*thrust)).rotated(a)*w
			if n==29:
				# 前足钩丝、后足撑地，第二次反向抽紧时腹节后坐。
				var yank:=gate(age,0.40,0.536,0.585,0.77)
				knee+=Vector2.from_angle(a)*w*((f-0.5)*0.72-0.42*f*yank)
				foot+=Vector2(w*f*(0.25*brace-0.43*yank),s*w*(0.18*brace-0.30*yank)).rotated(a)
				if not gait: foot+=Vector2.from_angle(a)*w*(f-0.5)*0.41
			if gait and not sample: gait.remember_leg(j,s,root,knee,foot)
			limb("femur",root,knee,s,thick,tint)
			limb("shin",knee,foot,s,thick*1.2,tint)
			graft("canine",foot,lean+s*(0.43+0.11*sin(phase_angle)),w*(0.14 if n==29 else 0.09),s,tint)
		if n==26:
			var prop:=gate(age,0.03,0.16,0.96,1.16)
			var hinge:=off(chest,lean,-0.29*w,s*0.13*w)
			var rib:=lean+s*(2.82-0.57*brace-1.03*prop)
			graft("parasolFin",hinge,rib,w*(0.47+0.26*prop),s*1.74,tint)
			graft("parasolRib",hinge,rib-s*0.17,w*0.52,s*1.38,tint)
		if n==21:
			_spring_leg(off(chest,lean,-0.042*w,s*0.17*w),lean+s*2.34,w*0.85,wind,age,Vector3.ZERO,tint,true,-s)
		if n==27:
			var brush:=lean+PI+s*(0.35+0.22*sin(time*4.73+s)+0.61*brace)-0.77*thrust
			graft("inkHair",tail,brush,0.64*w,s,tint)
			graft("splitBristle",tail,brush+s*(0.12+0.31*thrust),0.59*w,s,tint)
		if n==29: continue
		var stem:=off(head,lean,w*0.038,s*0.083*w)
		var axis_a:=lean+s*(0.76+0.13*sin(1.76*t+s))
		if n==23: axis_a+=s*(0.66*brace-0.78*thrust)
		var elbow:=off(stem,axis_a,0.228*w)
		limb("tibia",stem,elbow,s,0.46,tint)
		graft("magnetFilings" if n==25 else "strut",elbow,axis_a+s*(0.43+0.18*sin(2.1*t+s)),w*(0.19 if n==25 else 0.135),s*0.89,tint)
	var length:=w*(0.94 if n!=27 else 1.14)
	graft(DEEP_BODY[n-21],tail,lean,length,1.0 if n!=27 else 0.84,tint)
	graft("deepHead%d"%n,off(head,lean,-0.13*w),lean,0.36*w,1.56,tint)
	if n==29:
		for s: float in SIDES:
			graft("canine",off(head,lean,0.07*w,s*0.068*w),lean+s*(0.25-0.54*thrust),0.208*w,-s,tint)
	var attach:=off(chest,lean,-0.21*w if back else 0.21*w)
	var angle:=lean+(PI if back else 0.0)
	if n in [27,28]:
		# 帚和炮从腹下越过背板，向预警方向扫出。
		attach=off(chest,lean,-0.36*w,-0.15*w)
		angle=lean-0.22+0.16*thrust
	elif n==29:
		attach=off(chest,lean,0.31*w,0.0)
		angle=lean
	if n!=21:
		var factor: float=[0.82,0.73,0.84,0.73,0.71,0.84,0.98,0.93,0.68][n-21]
		_organ(n,attach,angle,w*factor,wind,age,Vector3.ZERO,tint,true,true)
	if wind>0.12: glow(attach,w*0.40,Color("#ff5737"),0.43*wind)

func _sandworm(p: Vector2,a: float,w: float,walk: float,wind: float,age: float,thrust: float,tint: Color):
	for i in range(5,-1,-1):
		var u:=i/5.0
		var wave:=time*5.26+walk*0.52-i*1.06
		var scale:=w*(0.62-0.34*u)
		var root:=off(p,a,-w*(0.15+u*(0.71-0.36*wind+0.13*thrust)),w*u*0.145*sin(wave))
		var gulp:=gate(age-0.039*i,0.42,0.54,0.60,0.71)
		root-=Vector2.from_angle(a)*0.18*w*gulp
		scale*=1.0+0.26*gulp
		var d:=a+0.34*u*cos(wave)+0.14*gulp
		for s: float in SIDES:
			graft("canine",off(root,d,0.06*w,s*scale*0.19),d+s*(2.18+0.28*sin(wave)),scale*0.39,s,tint)
		graft("sandRib",root,d,scale,1.89-0.14*u,tint)
	graft("deepHead30",off(p,a,0.086*w),a,w*0.55,1.64,tint)
	_jaw_rows(off(p,a,0.31*w),a,w*0.92,wind,age,Vector3.ZERO,tint,true)
