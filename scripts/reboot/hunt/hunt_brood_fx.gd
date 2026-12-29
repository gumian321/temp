extends "res://scripts/reboot/hunt/hunt_impact.gd"
## 外环招式。危险面用朱红，玩家出招保留器官的色彩。落点在岩壁内侧截断。
const WARN := Color("#ff5143")
const U := 58.0

func _streak(p: Vector2,q: Vector2,r: float,col: Color,strength: float):
	if p.distance_squared_to(q)<1.0: return
	var side := p.direction_to(q).orthogonal()*r
	g.draw_line(p,q,Color(col,strength*0.18),r*2.0)
	for s: float in SIDES: g.draw_line(p+s*side,q+s*side,Color(col,strength),1.7,true)
	slip(p,q,11,0.95*strength,col)

# 保留内部安全区。分段纹理沿波锋走，避免用实心标记把静区涂掉。
func _rim(p: Vector2,outer: float,inner: float,col: Color,alpha: float,dir := 0.0,span := PI):
	if outer<3: return
	var parts := maxi(8,ceili(span*10))
	var arc := PackedVector2Array()
	for i in parts+1:
		var a := dir+lerpf(-span,span,float(i)/parts)
		var rim := outer*(0.987+0.016*sin(i*4.85+time*2))
		arc.append(off(p,a,rim))
		if i==0: continue
		var prev := a-2.0*span/parts
		var wedge := PackedVector2Array([arc[i-1],arc[i],off(p,a,inner)])
		if inner>0.01: wedge.append(off(p,prev,inner))
		g.draw_colored_polygon(wedge,Color(col,0.19*alpha))
		if i%4!=0: slip(arc[i-1],arc[i],8.2,alpha*0.9,col,i)
	g.draw_polyline(arc,Color(col,alpha),1.6,true)
	if inner>0.0:
		g.draw_arc(p,inner,dir-span,dir+span,parts,Color(col,alpha),2.3,true)

func brood_hint(n: int,p: Vector2,q: Vector2,reach: float,wind: float,enemy := true):
	var col := WARN if enemy else Book.tint(n)
	var d := p.direction_to(q)
	var end: Vector2 = arms.clip(p,p+d*reach)
	var a := d.angle()
	var opacity := (0.46+0.50*wind) if enemy else 0.32
	var v := Book.brood_values(kit,n,enemy)
	match n:
		11,12:
			_streak(p,end,v.y*U if n==11 else 19.0,col,opacity)
		13:
			_rim(p,reach,0.0 if not enemy and kit.level("A13") else U,col,opacity)
		14:
			_rim(p,reach,0,col,opacity,a,0.86)
		15:
			_streak(p,q,35.0,col,opacity)
			_rim(q,v.y*U,0,col,opacity)
		16:
			if enemy:
				for j in [-1,0,1]:
					var at: Vector2=arms.clip(p,q+d.orthogonal()*j*141)
					_rim(at,0.72*U,0,col,opacity)
			else: _rim(q,2.4*U,0,col,opacity)
		17:
			_rim(q,v.x*U,1.9*U,col,opacity)
			_rim(q,1.9*U,0,col,opacity)
		18:
			for side in [-1,0,1]:
				var arm := d.rotated(side*0.54)
				_streak(p,arms.clip(p,p+arm*minf(148,reach)),11,col,opacity)
		19:
			if not enemy:
				var hits: Array = arms.along(p,end,15)
				if hits: q=hits.front().pos
			_streak(p,q,15,col,opacity)
			for s: float in SIDES:
				for turn in ([-0.65,0.65] if not enemy and kit.level("A19") else [0.0]):
					_streak(q,arms.clip(q,q+d.orthogonal().rotated(turn)*s*v.x*U),18,col,opacity)
		20:
			for s in ([-1,0,1] if not enemy and kit.level("A20") else [-1,1]):
				var x: Vector2 = arms.clip(p,p+d.orthogonal()*s*122)
				if not arms.clear_line(x,q): x=p
				_streak(x,arms.clip(x,q+x.direction_to(q)*90),30,col,opacity)
				spr("b20",x,72,0,x.angle_to_point(q),0.5,0.5,Color(col,opacity))
	if n not in [13,14]: glint(q,a,12.0,col,opacity)

# 沟槽和流砂放在虫群下方，齿刃与受击反馈在上方。命中位置用施放时的快照。
func brood_floor(view: Rect2):
	for f in arms.brood:
		if f.kind!="sand" and f.kind!="ridge": continue
		var age: float=time-f.start
		if age<0 or not view.grow(420).has_point(f.pos): continue
		var q: Vector2=f.q
		var hazard: bool=f.c.has("foe")
		var col := WARN if hazard else Book.tint(f.c.n)
		if f.kind=="ridge":
			var old: bool=f.get("reverse",false)
			var along: Vector2=f.d
			var tail: Vector2=f.p if not old else f.q
			var head: Vector2=f.pos if not old else f.p
			g.draw_line(tail,head,Color("#140e0b",0.86),24,true)
			slip(tail,head,26,0.37,col)
			var angle := along.angle()
			var remain := minf(8.0,tail.distance_to(head)/35.0)
			for j in ceili(remain):
				var at := head-along*(j+0.43)*35*(1.0 if not old else -1.0)
				var side:=1.0 if j%2 else -1.0
				var inset:=1.0-smoothstep(0,59,at.distance_to(f.pos)) if old else 0.0
				var shift:=off(at,angle,-15,side*(19-14*inset))
				graft("soil",shift,angle-side*(0.56+0.72*inset),42.0,side*1.24,Color(1,1,1,0.91))
			continue
		var hold: bool=f.c.alt>0
		var fade := 1.0-smoothstep(f.life-0.18,f.life,age)
		var span: float=f.r
		var size := span*gate(age,-0.02,0.12,f.life-0.11,f.life)
		var collapse := smoothstep(0.42,0.61,age)
		var turns:=0.0
		var pulse:=0.0
		if hold and age>=0.55:
			turns=clampf((age-0.55)*3.0/float(f.c.alt),0.0,3.0)
			pulse=smoothstep(0.54,1,fposmod(turns,1.0)) if turns<3.0 else 0.0
		var layers:=maxf(0.21,1.0-0.22*floorf(turns))
		var mouth := size*(0.84-0.23*collapse)*(0.64+0.36*layers)
		shade(q,mouth*1.12,mouth*0.89,0.0,0.94*fade)
		# 三片弧形塌方，缺口指向坑底，不画整圈光环。
		for j in 12:
			var angle := j*2.39996+0.42*turns
			var r := mouth*(0.52+0.17*sin(j*4.4))
			var at := off(q,angle,r)
			var dir := angle+1.90+0.21*sin(1.72*j)
			graft("scree",off(at,dir,-mouth*0.25),dir,mouth*(0.52+0.12*cos(j*1.4)),1.24,Color(1,0.92,0.83,0.78*fade))
		if hold and collapse>0.0:
			for course in range(floori(turns),3):
				var level:=mouth*(0.51+0.16*course-0.24*pulse)
				for j in 4:
					var angle:=j*PI*0.5+0.63*course+turns*0.73+0.24*pulse
					var tip:=off(q,angle,level)
					graft("funnelBlade",tip,angle+2.42+0.27*pulse,level*0.68,1.04,Color(1.11,1.04,0.92,0.93*fade*collapse))
		for j in 24:
			var v := fposmod(j*0.267+age*1.82,1.0)
			var b := j*2.39+age*2.54
			var start := off(q,b,span*(1-v)*(1.0-0.19*pulse))
			var end := off(q,b+0.19,span*maxf(0.0,0.83-v-0.27*pulse))
			var ink := fade*gate(v,-0.1,0.09,0.56,0.92)
			slip(start,end,6.4,0.84*ink,col,j)
			facet(end,b+2.4,10-7*v,4,col,0.89*ink)

func _ridge(f: Dictionary, age: float, col: Color, dye_color: Color):
	var d: Vector2=f.d
	var a := d.angle()
	var back: bool=f.get("reverse",false)
	var len := Vector2(f.p).distance_to(f.pos)
	var fade := 1.0-smoothstep(f.life-0.08,f.life,age)
	var p: Vector2=f.pos
	# 每一节先立起再沉回沟中，返程骨钩的钩尖同时翻向来路。
	for j in range(6,-1,-1):
		var k := floorf(len/33.0)-j
		if k<0.0: continue
		var at: Vector2=f.p+d*(33.0*k)
		var u := sat((len-k*33.0)/182.0)
		var z := gate(u,-0.08,0.16,0.30,1.0)
		var s := -1.0 if int(k)%2 else 1.0
		var theta := a+s*(1.13-1.49*z)
		graft("soil",off(at,a,-14),a,39.0,s,Color(dye_color,fade))
		if back:
			graft("anchor",at,theta+s*0.21,75*z,s*1.52,Color(1.32,1.11,0.85,fade))
		else:
			graft("vertebra",at,theta-s*1.20,69*z,s*1.32,Color(1.28,1.09,0.85,fade))
		var tip := off(at,theta,z*49,s*16)
		slip(at,tip,13*z,fade*0.88,GOLD,j)
		facet(tip,theta,16*z,7*z,IVORY,fade*0.94)
	for j in 10:
		var side:=1.0 if j%2 else -1.0
		var stage_j:=fposmod(age*6.4+j*0.38,1.0)
		var lift:=sin(stage_j*PI)
		var soil:=off(p,a,-stage_j*111,side*(9+38*(1.0-stage_j if back else stage_j)))
		var theta:=a+side*(-1.25 if back else 1.04)
		graft("soil",soil,theta+stage_j*side*2.1,(23+8*sin(j))*lift,1.31*side,Color(1.21,1.13,1.04,fade))
		facet(soil,theta,16*lift,5,GOLD,0.69*fade)
	var flip:=smoothstep(0.365,0.478,age) if not back and f.c.alt else 0.0
	var pivot:=p-d*(22-19*flip)
	if back or flip>0.01:
		graft("ploughHeel",pivot,a-PI*flip,88,1.38,Color(1.29,1.24,1.09) if back else Color(0.74,0.68,0.58))
		if back: graft("share",p-d*55,a,63,0.97,Color(1.27,1.14,0.98))
	else: graft("share",p-d*44,a,58,1.3,Color(dye_color,0.94))

func _flying_saw(f: Dictionary, age: float, tint: Color, col: Color):
	var p: Vector2=f.pos
	var loaded: bool=f.c.alt>0.0
	var moving := age<0.39
	var z := _release(time-float(f.get("last_contact",-3.0)),0.024,0.14)
	var w := 109.0 if moving else float(f.r)*(2.26+0.16*z)
	var dir := Vector2(f.d).angle()
	if moving:
		slip(off(p,dir,-65),p,22,0.66,col)
	elif loaded:
		var prev: Vector2=f.get("previous",p)
		if prev.distance_squared_to(p)>0.5:
			dir=prev.angle_to_point(p)
			slip(prev,p,30,0.7*z,col)
		for side: float in SIDES:
			var a := dir+side*(0.91-0.47*z)
			graft("ratchet",off(p,a,0.12*w),a-0.32*side,w*0.34,side*1.22,tint)
	var attached: bool=loaded and not f.get("clamped",{}).is_empty() and f.clamped.hp>0
	if attached:
		var tooth: Vector2=f.clamped.pos
		if p.distance_to(tooth)>1.0: dir=p.angle_to_point(tooth)
		# 轮心向咬合处偏转，外齿半径和接触点仍由真实轮位决定。
		p=off(p,dir,w*(0.039+0.047*z))
	var turn := Vector2(f.d).angle()+age*18.0
	var growths := Vector3.ZERO if f.c.has("foe") else growth(15)
	_rim_teeth(p,turn,w*0.89,growths,tint)
	_wheel(15,p,turn,w,tint)
	graft("auger",off(p,turn,-0.115*w),turn,w*0.228,1.12,tint)
	if attached:
		var at: Vector2=f.clamped.pos
		shade(at,61,49,dir,0.91)
		for s: float in SIDES:
			var edge:=off(at,dir,-3,s*(19-6*z))
			var start:=off(p,dir,-0.186*w,s*w*(0.31-0.078*z))
			graft("sawCrampon",start,start.angle_to_point(edge),start.distance_to(edge)+14,-s*1.29,tint)
			facet(edge,dir-s*0.74,14+7*z,6,IVORY,0.61+0.39*z)
	if z>0.01: glow(off(p,dir,0.24*w),0.19*w,col,0.75*z)

func _seed_flight(f: Dictionary, age: float, a: float, tint: Color, col: Color, enemy: bool):
	var u := sat(age/0.31)
	var p: Vector2=f.pos
	var air := sin(PI*u)
	var size := (83.0 if f.giant else 52.0)*(1+0.066*sin(13*age))
	var pt := p-Vector2(0,55*air)
	var spin := a+u*PI+0.08*sin(4*age)
	var open:=smoothstep(0.306,0.35,age) if f.giant and f.c.alt else 0.0
	var sq := gate(age,0.24,0.316,0.331,0.47)
	shade(p,size*0.48,size*0.28,0,0.74)
	if air>0.0: slip(off(pt,a,-32*air),pt,9,0.66*air,col)
	graft("sac",off(pt,spin,-size*0.5),spin,size,1.11-0.32*sq,tint)
	for s: float in SIDES:
		var angle := spin+s*(0.235-0.21*air+0.97*open)
		var hinge:=off(pt,spin,-size*0.43,s*size*0.075)
		graft("seedValve",hinge,angle,size*0.98,-s*1.31,tint)
		if open>0.0:
			graft("egg",off(hinge,angle,size*0.49),angle,size*0.39,1.28,tint)
		graft("podlip",hinge,angle+0.061*s,size*0.81,-s,tint)
	if enemy: _rim(f.q,0.72*U,0,col,0.76)

func _larva_flight(f: Dictionary, age: float, a: float, tint: Color, col: Color):
	var p: Vector2=f.pos
	var second: bool=f.has("turn")
	var foe: bool=f.c.has("foe")
	var side := 1.0 if f.order%2==0 else -1.0
	var beat := sin(age*47+f.order*1.7)
	# 头部在真实飞行线上。首口脱壳，短翅在转弯时打开，第二口合拢。
	var roll := (0.08 if foe else 0.39)*side+0.12*beat
	var belly := off(p,a+roll,-15.0 if not foe else -21.0)
	if second:
		var cut := sat((time-f.bite_at)/0.21)
		var elbow: Vector2=f.turn
		var flare:=smoothstep(0,0.27,cut)
		var brake:=0.0
		if not f.prey.is_empty():
			brake=1.0-smoothstep(7.0,38.0,p.distance_to(f.prey.pos))
		for s: float in SIDES:
			var angle:=a+roll+s*(2.81-1.38*flare+0.34*beat+brake*1.05)
			graft("huntWing",belly,angle,(24+5*beat)*flare*(1.0-0.31*brake),s*1.32,Color(1.2,1.34,1.21))
		graft("egg",off(belly,a+roll,-10),a+roll,17+4*beat,1.25,Color(1.3,1.42,1.12))
		if cut<1.0 and elbow.distance_to(p)>16:
			var arc := PackedVector2Array([off(elbow,f.old_dir,-21),elbow,elbow.lerp(p,0.3)+Vector2.from_angle(f.old_dir)*7,belly])
			g.draw_polyline(arc,Color(COAL,0.8*(1-cut)),5.4,true)
			g.draw_polyline(arc,Color("#bbf8e2",0.86*(1-cut)),2.1,true)
	else:
		for s: float in SIDES:
			var socket := p.lerp(belly,0.34)
			var flap := 2.56+0.22*beat+0.13*side*s
			spr("wasp_wing",socket,19 if foe else 16,s*7,a+roll+s*flap,0.12,0.50,tint)
		slip(off(belly,a+roll,-7),belly,5,0.46,col)
	graft("larva",belly,a+roll,31 if foe else 21,1.25 if foe else 1.43,tint)
	if second:
		var bite := 0.24+0.25*(0.5+0.5*beat)
		for s: float in SIDES:
			var dir := a+s*bite
			graft("mandible",off(p,a,0.0,s*2.4),dir,14.6,-s*1.46,Color(1.28,1.22,1.12))

func _shade(f: Dictionary, age: float, tint: Color, col: Color, enemy: bool):
	var p: Vector2=f.pos
	var a := Vector2(f.d).angle()
	var center: bool=f.side==0 and f.c.alt>0
	var dir := Vector2.from_angle(a)
	var crossing: Vector2=f.crossing
	var charge := sat(age/f.delay)
	var speed := sat((age-f.delay)/0.22)
	var pigment := Color("#fff3cf") if center else col
	var reveal:=smoothstep(0,0.13,charge) if center else (smoothstep(0.12,0.46,charge) if f.c.alt else 1.0)
	var show := ((1.0 if center else 0.93)-0.23*speed)*reveal
	if age<f.delay:
		if enemy:
			_streak(f.p,f.q,f.r,WARN,0.77)
		else:
			var k := 0.44 if center else 0.35
			slip(p,crossing,8.5,k+charge*0.19,pigment)
			for j in 3:
				var dot: Vector2=p.lerp(crossing,fmod(j*0.31+charge*0.62,0.96))
				facet(dot,a,18.0 if center else 13.0,3.6,pigment,0.68)
		if f.side<0:
			for s: float in SIDES:
				graft("sheath",off(crossing,a,-11,s*14*(1.0-charge)),a+s*(1.03-0.91*charge),22,-s,Color(tint,0.78))
	else:
		slip(f.p,p,13 if center else 22,0.79,pigment)
		if center and (p-crossing).dot(dir)>0:
			slip(crossing,p,7,0.85,IVORY)
	if center:
		# 两扇紫壳剥向侧面，正中的骨白脊保持到穿过交点。
		var split := gate(charge,0.08,0.52,0.71,1.16)
		for s: float in SIDES:
			graft("sheath",off(p,a,-38,s*(6+25*split)),a+s*split*0.29,47,-s,Color(1,1,1,0.51*reveal*(1-speed)))
		graft("hollowSpine",p-dir*61,a,131,1.24,Color(1.42,1.33,1.22,show))
		for j in 3:
			for s: float in SIDES:
				var root:=off(p,a,-41+29*j,s*(18+4*split))
				graft("hollowSpine",root,a+s*(0.31-0.21*speed),28,s*1.05,Color(1.48,1.56,1.49,show))
		glow(p,27,pigment,0.23*show)
	else:
		var side := 1.0 if f.side==0 else float(f.side)
		var offset := (1.0-smoothstep(0.0,0.15,age))*23
		var base := p-dir*(43+offset)
		graft("effigy",base,a,72,side,Color(tint,show))
		graft("sheath",off(base,a,12,side*6*(1.0-speed)),a+0.23*side*(1.0-charge),63,side,Color(tint,0.81*reveal))

func brood_events(state):
	for e in state.enemy_mgr.enemies if 12 in kit.live or 14 in kit.live else []:
		if e.hp<=0: continue
		if e.get("bleed_end",0)>time:
			graft("pulse",e.pos-Vector2(0,e.radius+18),PI*0.5,18,1.18)
		if e.get("frost_end",0)>time:
			for s: float in SIDES:
				graft("icepick",e.pos+Vector2(s*e.radius*0.42,0),s*0.43-1.6,23,1.4*s)
	for f in arms.brood:
		if f.c.n>=21: continue
		var age: float=time-f.start
		if age<0: continue
		var u := sat(age/f.life)
		var p: Vector2=f.pos
		var q: Vector2=f.q
		var n: int=f.c.n
		var enemy: bool=f.c.has("foe")
		var col := WARN if enemy else Book.tint(n)
		var tint := Color("#ff8873") if enemy else Color.WHITE
		var a := Vector2(f.d).angle()
		if enemy: glow(p,46,WARN,0.49)
		match f.kind:
			"ridge": _ridge(f,age,col,tint)
			"blood":
				_streak(f.p,p,4.0,WARN,0.93)
				var tip: Vector2=p.lerp(f.p,fposmod(2*u,1))
				graft("pulse",tip,p.angle_to_point(f.p),23,1.1)
			"drum":
				if enemy: _rim(p,f.r,U,col,0.61*(1-u))
			"chill": _rim(f.p,f.r,0,col,0.37+u*0.6,a,0.86)
			"wheel": _flying_saw(f,age,tint,col)
			"spore": _seed_flight(f,age,a,tint,col,enemy)
			"sand":
				if enemy and age<0.55: _rim(q,1.9*U,0,col,age/0.55)
			"larva": _larva_flight(f,age,a,tint,col)
			"splinter":
				if enemy:
					_streak(p,q,f.r,col,0.87)
				else:
					var tip := p.lerp(q,1.0-(1.0-u)**2)
					slip(p,tip,8,0.69,col)
					graft("quarrel",off(tip,a,-47),a,59,1.31)
					facet(tip,a,21,7,IVORY,0.94)
			"shade": _shade(f,age,tint,col,enemy)

func _drum_shock(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var reach := lerpf(U,float(f.r),1.0-(1.0-u)**3)
	var fill: bool=f.fill
	var a: float=f.a
	var strength := 1.0-smoothstep(0.025,0.86,u)
	# 短长交错的双层震纹，中间留出一节。在近身虫身上显示填心的震颤。
	for j in 16:
		var b := a+j*TAU/16.0+0.04*sin(j*11)
		var size := reach-(4+5.5*sin(j*7))*u
		var width := 0.18+0.12*sin(j*2.3)
		var fade := strength*(0.69+0.24*sin(j*0.83))*(0.63 if fill else 1.0)
		if j%5==2: width*=0.4
		var edge := off(p,b,size)
		var ridges := PackedVector2Array([off(p,b-0.088,size-13),off(p,b-0.05,size-1),edge,off(p,b+width*0.55,size+4),off(p,b+width,size-8)])
		g.draw_polyline(ridges,Color(COAL,fade*0.89),7.0,true)
		g.draw_polyline(ridges,Color(col,fade),3.2,true)
		slip(off(p,b-0.03,size-11),off(p,b+width,size-15.0),13.0,fade,col,j)
		if j%3: facet(edge,b,26.0,7.0,IVORY,fade)
		if j%2==0:
			for k in 3:
				var v := b-0.038*k
				slip(off(p,v,size-58+13*k),off(p,v,size-3),10.0,fade,col,j+k)
	if not fill: return
	var press:=smoothstep(0.0,0.324,u)
	var kick:=gate(u,0.104,0.296,0.38,0.71)
	var fade_in:=1.0-smoothstep(0.38,0.76,u)
	var gold:=Color("#ffe599")
	var angle:=a+0.13
	# 外波继续往外散，内侧六锤则同时向内合拢。第三拍的轮廓也能越过甲节。
	for j in 6:
		var b:=angle+j*PI/3.0
		var side: float=1.0 if j%2 else -1.0
		var source:=off(p,b,U*lerpf(2.41,1.68,press))
		var hinge:=off(p,b,U*lerpf(2.24,1.24,press),side*(15-13*press))
		var tip:=off(p,b,U*lerpf(1.74,0.36,press),side*(42-44*press))
		graft("drumRim",off(source,b,0,-29),b+PI*0.5,58,1.13,Color(1.22,1.16,1.06,fade_in))
		slip(source,tip,12,fade_in*0.61,gold,j)
		graft("parasolRib",source,source.angle_to_point(hinge),source.distance_to(hinge)*1.13,1.72,Color(1.22,1.13,1.05,fade_in))
		graft("drumJack",hinge,hinge.angle_to_point(tip),hinge.distance_to(tip)*1.16,1.29,Color(1.37,1.28,1.09,fade_in))
		if kick>0 and j%2:
			var bearing:=b+0.37
			graft("drumSplit",off(p,bearing,17),bearing+0.24*sin(j*4.3),U*(0.27+0.42*kick+0.12*cos(j*3.7)),0.76,Color(1.13,1.10,1.02,0.65*kick))
	# 两瓣向外揭起，留出中央的受击者，不用一整块光遮住它。
	for at: Vector2 in f.hits:
		var b:=p.angle_to_point(at)
		for s: float in SIDES:
			var near:=off(at,b,-14,s*(19+7*kick))
			graft("drumSplit",near,b+0.64*s,37*fade_in+24*kick,s*1.04,Color(1.5,1.43,1.31,fade_in))
		hot_tip(at,b,30,6,gold,kick)

func _hail(f: Dictionary,u: float):
	var edges: PackedVector2Array=f.path
	var tip := sat(u*3.9)
	var power := gate(u,-0.01,0.056,0.45,0.96)
	for i in range(0,mini(32,edges.size()),2):
		var p := edges[i]
		var q := edges[i+1]
		if p.distance_squared_to(q)<16: continue
		var a := p.angle_to_point(q)
		var point := p.lerp(q,tip)
		# 沿真实溅射方向崩出分离的短棱，根部保留黑缝。
		var k := 1.0 if i%4 else -1.0
		var count := clampi(ceili(p.distance_to(q)/53.0),1,4)
		var crack:=gate(u,-0.01,0.091,0.56,0.92)
		graft("frostVane",off(p,a,-12,11*k),a+k*(1.5+0.61*u),37*crack,-k*1.42,Color(0.79,0.91,1.05,crack))
		graft("icechip",p,a+k*0.61,19*crack,1.31,Color(0.58,0.85,0.93,crack))
		for j in count:
			var h := float(j)/count
			var grow := gate(u,0.17*h,0.17*h+0.08,0.29+0.29*h,0.73+0.21*h)
			var theta := a+k*0.19*sin(j*13.1+i)
			var root := off(p.lerp(q,h),a,5.0,7.5*sin(j*4.26+i))
			graft("rimeShard",root,theta+0.41*k*u,minf(42,p.distance_to(q)/count*0.95)*grow,1.29*k,Color(1.20,1.20,1.24,grow))
			facet(off(root,theta,19,13*k),theta,16*grow,7*grow,Color("#b4f2ff"),power)
		if tip<1.0: graft("rimeShard",off(point,a,-19),a+1.8*k*u,41.0*power,k,Color(1.16,1.17,1.18,power))
		var spread := gate(u,0.108,0.246,0.57,0.97)
		for s: float in SIDES:
			var flake:=off(q,a,-6-12*u,s*(8+19*u)*spread)
			graft("rimeShard",flake,a+s*(0.27+3.4*u),39*spread,s*1.28,Color(1,1,1,spread))
func _soil_pull(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var radius: float=f.r
	var late: bool=f.tick>1
	var strength := gate(u,-0.09,0.13,0.51,0.97)
	# 坑边层层向中心剥落。只在塌陷那一下露出断层，余陷三次均往内收。
	for j in 14:
		var b: float=j*2.398+f.tick*0.87+u*0.51
		var r := radius*lerpf(1.0,0.09,smoothstep(0,0.95,u))
		var pt := off(p,b,r*(0.94+0.12*cos(j)))
		var tail := off(p,b-0.28,minf(r+47,radius))
		slip(tail,pt,12 if late else 8,strength*0.87,col,j)
		facet(pt,tail.angle_to_point(pt),18*strength,7*strength,IVORY,strength)
		if j%2==0:
			graft("scree",pt,b+PI+0.28,35.0*strength,1.0,Color(1.17,1.03,1,strength))
	if late:
		for j in 5:
			var a: float=0.41*f.tick+j*TAU/5+0.89*u
			graft("funnelBlade",off(p,a,radius*0.75*(1.0-u)),a+2.59,56*strength,1.26,Color(1,0.97,0.89,strength))

func _spore_pop(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var fade := 1.0-u
	var size: float=f.r
	glow(p,size*0.44,col,0.28*fade)
	for j in 6:
		var a: float=f.a+j*2.399
		var len := size*(0.67+0.27*sin(j*4.28))
		var pt := off(p,a,len*(1.0-fade**2))
		pt.y-=24*sin(PI*u)
		graft("spittle",off(pt,a,-31*fade),a,(23+j%3*13)*fade,1.03,Color(1,1,1,fade))
	if f.giant and f.alt:
		for side: float in SIDES:
			var angle: float=f.a+side*PI*0.5
			var flip:=smoothstep(0,0.42,u)
			var pt:=off(p,angle,13+32*flip)
			pt.y-=sin(flip*PI)*13
			shade(pt,46,26,angle,0.76*fade)
			var fall:=1.0-smoothstep(0.56,1.0,u)
			graft("seedValve",off(pt,angle,-10),angle-side*(0.32+1.78*flip),69,side*1.58,Color(1.23,1.14,1.11,fall))
			graft("podlip",off(pt,angle,-12),angle-side*(0.21+2.10*flip),45,side,Color(1,1,1,fall))

func _needle_mark(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var q: Vector2=f.q
	var a := p.angle_to_point(q)
	var fade := 1.0-u
	if f.shape=="siphon":
		if f.has("marks"):
			var root: Vector2=f.root
			var v:=smoothstep(0.05,0.73,u)
			for entry: Vector2 in f.marks:
				var turn:=entry.angle_to_point(root)
				var mark:=entry.lerp(root,v)
				graft("bloodScale",off(mark,turn,-13),turn,34,1.37,Color(1.28,1.09,1,1.0-smoothstep(0.54,0.72,u)))
				g.draw_line(mark,root,Color("#ac263c",fade*0.79),2.6,true)
			var squeeze:=gate(u,0.5,0.73,0.89,1.04)
			var pulse:=root.lerp(q,smoothstep(0.67,0.96,u))
			graft("pulse",off(pulse,a,-23),a,48*squeeze,1.24,Color(1.26,1.07,1,squeeze))
			glow(pulse,31,col,squeeze*0.84)
			return
		var pt := p.lerp(q,smoothstep(0,0.95,u))
		g.draw_line(pt,q,Color("#ae2941",fade),3,true)
		graft("pulse",off(pt,a,-24),a,40,1.26,Color(1.3,1.08,1,1-smoothstep(0.64,1,u)))
		glow(pt,26,col,0.87*fade)
	elif f.n==12:
		var tip := p.lerp(q,gate(u,-0.01,0.21,0.39,0.92))
		var sections := clampi(ceili(tip.distance_to(p)/77),1,5)
		var seg := tip.distance_to(p)/sections
		for j in sections:
			var from := p.lerp(tip,float(j)/sections)
			graft("marrowGlass" if j+1<sections else "stylet",from,a,1.074*seg,0.84 if j+1<sections else 1.11,Color(1,0.93,0.97,sat(1.5*fade)))
		for entry: Vector2 in f.get("pierces",[]):
			var left := gate(u,-0.004,0.093,0.45,1.0)
			if f.alt:
				for s: float in SIDES:
					graft("mandible",off(entry,a,-16,s*19*left),a-s*0.28,32*left,-s,Color(1.0,0.64,0.62,left))
			graft("bloodScale",off(entry,a,-18),a,35*left,1.54,Color(1.18,0.92,0.91,left))
		slip(p,tip,4.3,fade*0.61,col)
	else:
		var pt := p.lerp(q,sat(u*7.0))
		slip(p.lerp(q,u*0.76),pt,13,fade,col)
		graft("quarrel",off(pt,a,-43),a,51,1.1,Color(1,1,1,sat(1.8*fade)))
		if f.get("fork",false):
			for s: float in SIDES:
				var hinge:=off(q,a,-17,s*(3+13*sat(2.2*u)))
				graft("forkCollar",hinge,a+s*(0.09+0.72*u),41,s*1.61,Color(1.19,1.25,1.12,sat(1.6*fade)))

func brood_flash(f: Dictionary,u: float):
	var p: Vector2=f.p
	var q: Vector2=f.q
	var a := p.angle_to_point(q)
	var col := WARN if f.enemy else Book.tint(f.n)
	var fade := 1.0-u
	match f.shape:
		"ring": _drum_shock(f,u,col)
		"needle","siphon": _needle_mark(f,u,col)
		"skewer":
			# 分叉后的骨钉已经到达，短暂保留断开的钉槽，避免看成主矢再次发射。
			var stop := 1.0-smoothstep(0.21,1.0,u)
			var acc := WARN if f.enemy else Color("#9ae2d7")
			var dye := Color("#ff8877") if f.enemy else Color.WHITE
			for j in 3:
				var v := p.lerp(q,0.025+0.32*j)
				var w := p.lerp(q,0.307+0.32*j)
				g.draw_line(v,w,Color(COAL,0.87*stop),7.0,true)
				g.draw_line(v,w,Color(acc,0.81*stop),3.0,true)
				slip(v,w,11.0,0.87*stop,acc,j)
			graft("quarrel",off(q,a,-47),a,58,1.33,Color(dye,stop))
			facet(off(q,a,5),a,23,6.1,acc,stop)
		"split_spine":
			slip(p,q,8,0.75*fade,IVORY)
			for j in 3:
				var at:=p.lerp(q,0.16+0.28*j)
				facet(at,a,18*fade,4.2,IVORY,fade)
		"hail": _hail(f,u)
		"fan":
			for j in 9:
				var dir := a+(j-4.0)*0.206
				var k := sat(u*3.3)
				var pt: Vector2=arms.clip(p,off(p,dir,p.distance_to(q)*(1.0-(1.0-k)**2)))
				slip(p.lerp(pt,sat(1.8*u)),pt,19,0.69*fade,col,j)
				var dye := Color("#ff886e") if f.enemy else Color.WHITE
				graft("icefin",off(pt,dir,-42*fade),dir,51*fade,0.77,Color(dye,fade))
		"seed": _spore_pop(f,u,col)
		"shell":
			var s := 1.0 if f.order%2==0 else -1.0
			var travel:=smoothstep(0,0.34,u)
			var at := off(p,f.a,-17.0-5.0*travel,s*4.1*travel)
			var tilt: float=f.a+s*(0.11+0.29*travel)
			var stay:=1.0-smoothstep(0.51,1,u)
			graft("splitHusk",at,tilt,35-3*u,s*1.54,Color(1.25,1.23,1.21,stay))
			graft("splitHusk",at,tilt-s*0.69,27,s*-1.17,Color(0.78,0.8,0.82,stay*0.86))
		"rebite":
			# 第二口只画合拢的白颚，和沿途抛出的空壳分离。
			var close := 1.0-smoothstep(0,0.32,u)
			for s: float in SIDES:
				var root := off(p,f.a,-10-9*fade,s*(4+7*close))
				graft("mandible",root,f.a-s*(0.39-0.36*close),21+3*fade,-s*1.48,Color(1,1,1,fade))
		"sink":
			# 陷砂斗沿受击区域卷入碎岩，不从中心铺开整圈裂枝。
			for j in 8:
				var b := j*2.399+u*1.1
				var rock := off(p,b,f.r*(0.78+0.15*sin(j))*fade)
				graft("scree",rock,b+1.8+u,23*fade,1.17,Color(1,0.94,0.85,fade))
		"infall": _soil_pull(f,u,col)
		"saw":
			var dir: float = q.angle_to_point(p) if p.distance_squared_to(q)>0.5 else float(f.a)+f.tick*1.82
			for j in (5 if f.get("locked",false) else 3):
				var angle := dir+sin(j)*0.55
				var spit := angle+1.39+0.25*sin(j*4.37)
				var at := off(p,angle,f.r*0.61)
				var pt := off(at,spit,(1.0-fade**2)*(39+32*sin(j*1.55)))
				slip(at.lerp(pt,0.59),pt,6.0,fade,col,j)
				facet(pt,spit,17*fade,4.6,IVORY,fade)
				if f.get("locked",false):
					graft("sawCrampon",pt,spit+u*6.2,24*fade,0.87,Color(1.17,1.1,1.0,fade))
			if f.alt and q.distance_squared_to(p)>0.5:
				slip(q,p,10,0.76*fade,GOLD)
		"burst":
			for j in 6:
				var dir := 2.399*j
				var pos := off(p,dir,f.r*0.56*(1.0-fade**2))
				graft("icechip" if f.n==14 else "pulse",pos,dir+u,25*fade,0.90,Color(1,1,1,fade))
