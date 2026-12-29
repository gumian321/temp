extends "res://scripts/reboot/hunt/hunt_deep_ground.gd"

func mortar_point(f: Dictionary,age: float) -> Vector2:
	if f.rain: return Path.arch(f.lift,f.q,sat(age/f.life),54.0+12.0*f.order)
	return Path.arch(f.p,f.q,sat((age-Path.FIRE)/(f.life-Path.FIRE)),164.0 if f.c.manual else 81.0)

# 共享飞行轨迹，阴影留在地面。背足抬起时折叠，落地前才蹬直。
func _air_foot(f: Dictionary,age: float,col: Color,tint: Color):
	var u:=sat(age/Path.STEP-f.tick)
	var p: Vector2=f.takeoff
	var q: Vector2=f.dest
	var a:=p.angle_to_point(q)
	var leap: bool=f.tick>=3
	var third: bool=f.tick==2
	var height:=99.0 if leap else ((122.0 if third else 61.0) if f.c.manual else 56.0)
	var length:=((98.0 if third else 68.0) if not leap else 83.0) if f.c.manual else 55.0
	# 第一、二步轻弹，第三步拔高后下砸。追击先蹬转，画出的路径仍通向实际锁定点。
	var v:=smoothstep(0.11,1.0,u) if leap else (u**1.53 if third else u)
	var tip:=Path.arch(p,q,v,height)
	var highlight:=PALE_INK if leap else col
	for j in 7:
		var t0:=maxf(v-0.065*(j+1),0)
		var t1:=maxf(v-0.065*j,0)
		if t1<=0: break
		var first:=Path.arch(p,q,t0,height)
		var second:=Path.arch(p,q,t1,height)
		slip(first,second,19-j*1.7,0.86-j*0.095,highlight,j)
		if leap:
			g.draw_line(first+Vector2(1,8),second+Vector2(1,8),Color(col,0.82-j*0.1),3.2,true)
			facet(first+Vector2(1,16+4*sin(j*2.3)),a,12,4,PALE_INK,0.92-j*0.11)
	var yaw:=lerp_angle(f.c.dir.angle(),a,smoothstep(0.0,0.32,u)) if leap else a
	var spring:=sin(v*PI)
	var s:=1.0 if cos(yaw)>0 else -1.0
	var tilt:=yaw+s*(0.52*cos(PI*v)-0.15)
	var ankle:=off(tip,tilt,-0.62*length)
	var knee:=off(ankle,yaw,-length*(0.28+0.62*spring),s*length*(-0.91+0.52*spring))
	var hip:=off(knee,yaw,-length*(0.61-0.24*spring),s*length*(0.04+0.91*spring))
	var alpha:=gate(u,-0.05 if leap else 0.0,0.108,0.97,1.13)
	if leap:
		var pivot:=1.0-smoothstep(0.15,0.63,u)
		for side: float in SIDES:
			var bearing:=yaw+side*0.44
			graft("heelFurrow",off(p,bearing,-f.r*0.69),bearing,f.r*1.04,side*1.27,Color(1.5,1.4,1.32,pivot))
			var toe:=yaw+side*(0.61-0.34*sin(PI*u))
			graft("pursuitTalon",ankle,toe,0.93*length,side*1.29,Color(1.41,1.32,1.16,alpha))
	if leap:
		graft("legCord",hip,hip.angle_to_point(ankle),hip.distance_to(ankle),2.8,Color(1.8,1.5,1.2,alpha))
		var spur:=ankle.lerp(knee,0.29)
		var curl:=a+0.13*s+0.42*s*(1.0-spring)
		graft("spurTalus",spur,curl,length*0.79,s*1.19,Color(1.86,1.74,1.5,alpha))
		graft("shearAxle",off(spur,curl,-9),curl,20,1.53,Color(1.18,1.13,0.98,alpha))
	graft("haunch",hip,hip.angle_to_point(knee),hip.distance_to(knee),s,Color(tint,alpha*0.79))
	graft("strut",knee,knee.angle_to_point(ankle),knee.distance_to(ankle),s*1.4,Color(tint,alpha))
	graft("talonPivot",off(knee,knee.angle_to_point(ankle),-11),knee.angle_to_point(ankle),length*0.48,s*1.51,Color(tint,alpha))
	if not leap: graft("spurTalus",ankle,tilt,length*0.88,s*1.58,Color(tint,alpha))
	hot_tip(tip,a,19,7,highlight,alpha*0.91)

func _acid_flight(f: Dictionary,age: float,col: Color,tint: Color):
	var u:=sat(age/Path.THROW)
	if u>=1.0: return
	var previous: Vector2=Path.arch(f.p,f.q,u,54.0)
	for j in 6:
		var v:=u*(1.0-0.085*j)
		var pos:=Path.arch(f.p,f.q,v,54.0-5.0*j)
		var next:=Path.arch(f.p,f.q,minf(v+0.04,1.0),54.0-5.0*j)
		var a:=pos.angle_to_point(next)
		var w:=68.0/(1.0+j*0.41)
		if j:
			g.draw_line(pos,previous,Color(col,0.57),5.4-j*0.63,true)
			g.draw_line(pos-Vector2(0,3),previous,Color(IVORY,0.66),1.4,true)
		previous=pos
		glow(pos,w*0.69,col,0.30)
		spr("g_bladder",pos,w,0.43*w,a,0.5,0.5,Color(tint,0.81))
		graft("foamFilm",off(pos,a,-0.48*w),a,w,0.72,tint)

func _bubble_skin(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.pos
	var lift:=smoothstep(0,0.65,u)
	var shake:=sin(time*33.1+f.order*2.0)*u*u
	var size:=39.0+lift*55+11*shake
	var center:=p-Vector2(0,12+lift*16.0)
	var turn:=0.21*sin(time*4.2+f.order)
	var length:=p.distance_to(f.p)
	if length>8 and length<118:
		# 膜粘在发泡点，虫走远后丝从中间断掉。
		var snap:=smoothstep(79,118,length)
		var low: Vector2=f.p+Vector2(0,7)
		var neck:=center+Vector2(0,15)
		var mid:=low.lerp(neck,0.47)+Vector2(0,13*(1.0-snap))
		for edge: Vector2 in [low,neck]:
			var tip:=mid.lerp(edge,snap)
			g.draw_line(edge,tip,Color(col,0.69),4.9-3.1*length/118.0,true)
			g.draw_line(edge-Vector2(0,2),tip,Color(IVORY,0.63),1.3,true)
			if snap>0.01: spr("g_bladder",tip,13,11,turn,0.5,0.5,Color(1,1,1,1.0-snap))
	glow(center,size*0.54,col,0.22)
	spr("g_bladder",center,size,size*(0.84-0.09*shake),turn,0.5,0.5,Color(1.23,1.46,1.09,0.26))
	graft("foamFilm",off(center,turn,-0.56*size),turn,1.12*size,1.09-0.14*shake,Color(1.18,1.29,1.07))
	for j in 2:
		var at:=off(center,turn,size*(0.31+j*0.09),(-0.18+j*0.22)*size)
		spr("g_bladder",at,0.19*size,0.17*size,turn,0.5,0.5,Color(1,1,1,0.79))
	glint(center-Vector2(0.21,0.32)*size,turn,13,col,0.57+0.4*shake)

# 两刃走过的扇面就是结算区，夹紧的瞬间两根副刃才离轴。
func _field_shears(f: Dictionary,age: float,col: Color,tint: Color):
	var p: Vector2=f.p
	var a: float=f.c.dir.angle()
	var length: float=f.r
	var z:=1.0 if f.c.manual else 0.73
	var phase:=age/z
	var stop:=Path.SHEAR_CLOSE
	var alpha:=gate(age,0,0.074,(stop+0.072)*z,f.life)
	var release:=smoothstep(stop-0.077,stop,phase)
	var fall:=smoothstep(stop+0.054,stop+0.182,phase)
	for s: float in [1.0,-1.0]:
		var angle:=a+Path.scissor_arm(age,f.c.manual,s)
		var end: Vector2=arms.clip(p,off(p,angle,length*(1.0-0.48*fall)))
		var w:=p.distance_to(end)
		# 余刃交叉处只留墨口，不外推命中范围。
		if phase>Path.SHEAR_OPEN:
			for j in range(4,0,-1):
				var delay:=age-0.014*j*z
				var rot:=a+Path.scissor_arm(delay,f.c.manual,s)
				var tail: Vector2=arms.clip(p,off(p,rot,w))
				slip(p.lerp(tail,0.31),tail,21,(0.36-0.060*j)*alpha,col,j)
		var joint:=off(p,angle,0,s*3.0)
		graft("shearAnvil" if s>0 else "shearKnife",joint,angle,w,-s*0.85,Color(tint,alpha))
		if f.c.alt:
			var pin:=off(p,angle,w*0.31,s*0.041*w)
			graft("shearAxle",pin,angle,24,1.42,Color(tint,alpha))
			if phase<stop:
				graft("shearLiner",pin,angle+s*(0.084+0.31*release),w*0.68,-s*1.67,Color(1.42,1.4,1.21,alpha))
			else:
				slip(pin,off(pin,angle,w*0.39),17,alpha,WET_INK)
		hot_tip(end,angle,26,6,col,alpha)
	graft("shearAxle",off(p,a,-21),a,42,1.44,Color(tint,alpha))

func _detached_leaf(f: Dictionary,u: float,col: Color):
	var path: PackedVector2Array=f.path
	var p: Vector2=f.pos
	var s: float=f.side
	var last:=path[maxi(0,path.size()-9)]
	var turn: float=last.angle_to_point(p) if p.distance_to(last)>0.01 else f.c.dir.angle()-s*PI*0.5
	var a:=lerp_angle(f.c.dir.angle()-s*0.27,turn,smoothstep(0,0.29,u))-s*PI*smoothstep(0.28,0.88,u)
	var alpha:=1.0-smoothstep(0.84,1.0,u)
	var trail:=path.slice(maxi(0,path.size()-25))
	if trail.size()>1:
		g.draw_polyline(trail,Color(WET_INK,alpha*0.86),18,true)
		g.draw_polyline(trail,Color(col,alpha*0.94),4.0,true)
		for j in range(2,trail.size(),3):
			slip(trail[j-2],trail[j],13,alpha*j/trail.size(),PALE_INK,j)
	# 离轴后保持同一片衬刃的钩尖、销孔和长度比例。
	var span:=lerpf(minf(f.p.distance_to(f.q)*0.68,156),97,smoothstep(0.0,0.23,u))
	var origin:=off(p,a,-span*lerpf(0.92,0.5,smoothstep(0,0.21,u)))
	graft("shearLiner",origin,a,span,s*1.62,Color(1.42,1.44,1.23,alpha))
	graft("shearAxle",origin,a,span*0.32,1.46,Color(1.2,1.15,1.08,alpha))
	hot_tip(off(origin,a,span),a,20,7,col,alpha)

func _iron_force(f: Dictionary,age: float,col: Color,tint: Color):
	var phase:=smoothstep(0.0,Path.POLE,age)
	var alpha:=gate(age,0.0,0.115,f.life-0.081,f.life)
	var swap:=sat((age-Path.FLIP)/(f.life-Path.FLIP)) if f.c.alt else 0.0
	var ends: Array[Vector2]=[]
	for j in 2:
		var s:=2.0*j-1.0
		var at: Vector2=f.p.lerp(f.positions[j],phase)
		ends.append(at)
		var hue:=col if f.c.has("foe") else (NORTH if not j else SOUTH)
		var a: float=f.c.dir.angle()-s*(0.41+PI*swap)
		if swap>0.0:
			var path:=PackedVector2Array([at])
			for i in 8:
				var tip:=Path.pole(f.q,f.c.dir,f.r,maxf(0,swap-0.026*(i+1)),s)
				path.append(arms.clip(f.q,tip))
			g.draw_polyline(path,Color(hue,0.24*alpha),24,true)
			g.draw_polyline(path,Color(hue,alpha),5.4,true)
			for i in range(1,path.size(),2):
				slip(path[i-1],path[i],17,alpha,PALE_INK,i)
		glow(at,58,hue,0.86*alpha)
		for k in 10:
			var t:=fposmod(time*2.42+k*0.297,1.0)
			var rot:=k*2.398+s*(0.27+swap*2)
			var chip:=off(at,rot,27+(1-t)*51)
			facet(chip,rot+0.27,18.0*t,4.7,hue,alpha)
			if k%2==0: graft("magnetFilings",chip,rot+PI,31,1.73,Color(hue,alpha*0.91))
		graft("redPole" if not j else "bluePole",off(at,a,-39),a,81,s*1.16,Color(tint,alpha))
		graft("polarHook",at,a+s*(0.26-0.52*swap),54,-s*1.64,Color(tint,alpha))
		hot_tip(off(at,a,32),a,18,8,hue,alpha)
	if swap==0 and phase>0.74:
		for j: float in SIDES:
			var d: Vector2=f.c.dir*(6.0*j)
			slip(ends[0]+d,ends[1]+d,6.1,alpha*0.57,NORTH if j>0 else SOUTH,int(j))
		if phase>=0.99: electric(ends[0],ends[1],alpha*0.32,11)
		var pull:=gate(age,Path.POLE,0.29,0.46,Path.FLIP)
		for drawn: Dictionary in f.drawn:
			var target: Vector2=drawn.e.pos
			var dir: float=drawn.from.angle_to_point(drawn.pole)
			var hue:=NORTH if drawn.north else SOUTH
			for j in 3:
				var root:=off(target,dir,-24-11*j,12*(j-1))+Vector2(0,16)
				var lean:=dir+(0.63-0.53*pull)*(j-1)
				graft("magnetFilings",root,lean,35,1.52,Color(hue,0.91*pull))
				facet(off(root,lean,23),lean,19,4.1,hue,pull)

func _soul_light(f: Dictionary,age: float,col: Color,tint: Color):
	var t:=sat(age/Path.THROW)
	var p:=Path.arch(f.p,f.q,t,86.0)-Vector2(0,38*t+5*sin(time*5.2))
	var a:=PI*0.5+0.16*sin(time*4.15)+1.1*(1.0-t)
	var u:=sat((age-Path.THROW)/(f.life-Path.THROW))
	var w:=58.0+12.0*u
	glow(p,104+34*u,col,0.88)
	if t>=1.0:
		slip(f.q,p,17,0.89,col)
		for j in (5 if f.c.alt else 3):
			var yaw:=time*2.7+j*2.399
			var at:=p+Vector2(cos(yaw),sin(yaw)*0.64)*(61+21*sin(j*1.92))*(1.0-u**4)
			_lamp_moth(at,yaw+PI*0.54,23.0+8.0*sin(j),sin(time*25+j),tint)
			facet(at,yaw+0.72,12,6,col,0.85)
	graft("lanternStem",off(p,a,-w*0.95),a,w*0.81,1.21,tint)
	graft("oilGem",off(p,a,-w*0.47),a,w,1.17,tint)
	for s: float in SIDES:
		graft("shutter",off(p,a,-0.61*w),a+s*(0.38+0.35*u),w*0.94,s*1.43,tint)
		if f.c.alt:
			var fold:=a+s*(2.37-1.02*u*u+0.09*sin(time*9.0))
			var hinge:=off(p,a,-0.19*w,s*0.14*w)
			graft("wingShield",hinge,fold,w*(0.7+0.62*t),s*1.61,tint)
			graft("wickShell",hinge,a+s*(0.34+0.37*u),w*0.76,s*1.42,tint)
	glint(p,a,23+21*u,col,0.74+u*0.26)

func _lantern_return(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.pos
	var a: float=f.d.angle()
	var strength:=gate(u,0.0,0.12,0.94,1.08)
	var hover:=sin(PI*u)
	var aloft:=p-Vector2(0,22.0*hover)
	var beat:=cos(u*TAU*2.73)
	shade(p,56,21,a,strength)
	# 接收点在灯爆时锁死，玩家随后离开时不能让空甲跟着走。
	var receiver: Vector2=f.q
	graft("wingShield",off(receiver,a,-49,-8),a-0.27,96,-1.32,Color(1.33,1.25,1.17,strength*0.76))
	graft("wickShell",off(receiver,a,-56),a,74,-1.27,Color(1.14,1.19,1.03,strength))
	for s: float in SIDES:
		var line:=PackedVector2Array()
		for j in 16:
			var v:=sat(u-0.034*j)
			var z:=smoothstep(0,1,v)
			var along: Vector2=f.p.lerp(f.q,z)-Vector2(0,22.0*sin(PI*v))
			line.append(off(along,a,0,s*sin(PI*v)*(12.0+sin(v*16)*19.0)))
		g.draw_polyline(line,Color("#b46719",0.52*strength),10.0,true)
		g.draw_polyline(line,Color("#ffeab6",0.89*strength),2.6,true)
		for j in range(1,16,3):
			facet(line[j],a+s,17,6,PALE_INK,strength*(1.0-j/17.0))
	glow(aloft,81,col,0.91*strength)
	for s: float in SIDES:
		var angle:=a+s*(1.62+0.53*beat)
		var wing:=off(aloft,a,-3,5*s)
		var length:=63.0+18.0*hover
		graft("mothMantle",wing,angle,length,1.38*s,Color(1.92,1.78,1.54,strength))
		graft("flakeWing",wing,angle+0.35*s,length*0.82,1.32*s,Color(1.88,1.65,1.13,strength))
		graft("mothMantle",wing,a+s*(2.41+0.28*beat),length*0.8,s*1.24,Color(1.62,1.51,1.31,strength))
		slip(wing,off(wing,angle,length),10,0.93*strength,AMBER)
		hot_tip(off(wing,angle,length*0.82),angle,24,8,AMBER,strength)
	graft("oilGem",off(aloft,a,-31),a,61,1.12,Color(1.67,1.46,1.19,strength))
	hot_tip(off(aloft,a,19),a,42,13,AMBER,strength)

# 伞面在身前拦截，透过鳍片可见内侧的虫群和未被拦下的穿刺弹。
func _field_canopy(f: Dictionary,age: float,col: Color,tint: Color):
	var a: float=f.c.dir.angle()
	var p: Vector2=f.pos
	var r: float=f.r
	if not f.c.manual:
		# 把伞肋收成一束，三根棘尖从同一枚伞扣推出。
		var spike:=gate(age,0.045,Path.COVER,0.174,f.life)
		var closed:=smoothstep(0,0.113,age)
		var fade:=1.0-smoothstep(0.20,f.life,age)
		for j in range(-1,2):
			var angle:=a+j*lerpf(0.48,0.052,closed)
			var tip: Vector2=arms.clip(p,off(p,angle,r*(0.31+0.69*spike)*(1.0-0.22*absf(j))))
			var length:=p.distance_to(tip)
			graft("parasolRib",p,angle,length*0.57,0.83,Color(tint,fade))
			graft("springQuill",p.lerp(tip,0.41),angle,length*0.59,1.04,Color(tint,fade))
		return
	var alpha:=gate(age,0,0.065,f.life-0.03,f.life+0.012)
	var unfold:=smoothstep(0,Path.COVER,age)
	var contacts: Dictionary=f.get("rib_hits",{})
	var drop:=smoothstep(Path.DROP-0.073,Path.DROP,age) if f.c.alt else 0.0
	for j in 6:
		var side:=1.0 if j>=3 else -1.0
		var axis:=a+(j-2.5)*PI/6.0*unfold
		var recoil:=sat(1.0-(time-float(contacts.get(j,-1.0)))/0.235)
		var tip: Vector2=arms.clip(p,off(p,axis,r*unfold*(1.0-0.165*recoil)))
		var joint:=p.lerp(tip,0.53+0.072*recoil)
		var origin:=p.lerp(tip,0.146)
		var rib:=origin.distance_to(joint)
		var lock:=Path.raise_quill(age,j) if f.c.alt else 0.0
		var flex:=axis+side*(0.43*recoil+0.091*(1.0-unfold))
		graft("parasolRib",origin,axis,rib*1.13,side*0.72,Color(tint,alpha*0.64))
		# 镂空扇腹，只在外沿重叠甲片。哪一肋中弹就让哪一肋折起。
		for edge: float in SIDES:
			var rot:=flex+edge*(0.31+0.15*lock+0.23*drop)
			var dest: Vector2=arms.clip(joint,off(joint,rot,rib*1.18))
			var length:=joint.distance_to(dest)
			graft("parasolFin",joint,rot,length,edge*(1.21-0.46*lock),Color(tint,alpha*(0.86-0.21*lock)))
			graft("jadeQuill",off(joint,rot,length*0.37),rot,length*0.68,edge*0.86,Color(tint,alpha))
			if recoil>0.03: glint(dest,rot,23,col,recoil)
		if f.c.alt:
			var swivel:=flex+side*(0.62-0.81*lock)
			var hinge:=joint.lerp(p,drop)
			var blade:=rib*(0.75+0.53*lock)
			var head: Vector2=arms.clip(hinge,off(hinge,swivel,blade))
			graft("springQuill",hinge,swivel,head.distance_to(hinge),side*(0.99+0.55*lock),Color(1.12+0.55*lock,1.23+0.53*lock,1.09+0.36*lock,alpha))
			hot_tip(head,swivel,27,8,col,lock*alpha)
		else:
			graft("shearAxle",off(joint,axis,-10),axis,21,1.41,Color(tint,alpha))

func _petal_flight(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.pos
	var a: float=f.d.angle()
	var spin:=a+PI*1.5*(1.0-u)**2
	var last: Vector2=p.move_toward(f.p,91)
	var strength:=1.0-smoothstep(0.79,1.0,u)
	slip(last,p,26.0,strength,col,f.index)
	graft("parasolFin",off(p,spin,-48),spin,74.0,1.35,Color(1.13,1.27,1.22,strength))
	graft("springQuill",off(p,spin,-31),spin,89,1.42,Color(1.42,1.45,1.34,strength))
	glint(off(p,spin,37),spin,14,col,strength)

func _ink_tip(f: Dictionary,col: Color,tint: Color):
	var p: Vector2=f.pos
	var line: PackedVector2Array=f.route
	var a:=line[maxi(0,f.tick-1)].angle_to_point(line[mini(line.size()-1,f.tick+1)])
	var hair: String="chalkHair" if f.white else "inkHair"
	var ink:=PALE_INK if f.white else (WARN if f.c.has("foe") else WET_INK)
	var r: float=f.r
	for j in range(-3,4):
		var off_y:=j*0.23*r
		var brush_a:=a+0.11*j+0.13*sin(time*15+j)
		var length:=r*(1.32+0.32*sin(j*8.0+1.72))
		graft(hair,off(p,a,-length*0.78,off_y),brush_a,length,0.92,tint)
		facet(off(p,a,24.0+21.0*sin(j*18.0+time*19),off_y*1.21),a,15.0,9.0,ink,0.95)
		slip(off(p,a,-r*1.8,off_y*1.28),off(p,a,0,off_y),8.0,0.61,col,j)
	for s: float in SIDES:
		var tip:=off(p,a,-r*0.80,s*0.61*r)
		var turn:=a+s*0.17
		graft("splitBristle",tip,turn,r*1.41,s*0.93,tint)
		if not f.c.has("foe") and not f.white:
			slip(off(tip,turn,r*0.49),off(tip,turn,r*1.37),6,0.97,Color("#bfeaf6"))
	if f.white: glint(p,a,16.0,PALE_INK,0.79)

func _burning_shell(f: Dictionary,age: float,col: Color,tint: Color):
	if not f.rain and age<Path.FIRE:
		glow(f.p,54,col,age/Path.FIRE)
		return
	var p:=mortar_point(f,age)
	var a:=mortar_point(f,age-0.032).angle_to_point(p)
	var length:=38.0 if f.rain else (69.0 if f.c.manual else 45.0)
	var size:=13.0 if f.rain else 24.0
	for j in range(9,0,-1):
		var last:=mortar_point(f,age-j*0.017)
		var next:=mortar_point(f,age-(j-1)*0.017)
		var alpha: float=1.0-j*0.087
		slip(last,next,alpha*size*1.54,alpha,col,j)
		if not f.rain:
			shade(last,19,15,a,0.4)
			facet(last+Vector2(sin(j*6.7+time*4.3),cos(j*2.33))*19,a,17*alpha,7*alpha,AMBER,alpha)
	glow(p,length,col,0.89)
	for s: float in SIDES:
		graft("flameTongue",off(p,a,-length*0.22),a+PI+s*0.22,length*(0.88+0.17*sin(time*31+s)),s*1.21,tint)
	var spin:=a+age*13.0 if f.rain else a
	graft("kilnChip" if f.rain else "firePod",off(p,spin,-length*0.51),spin,length,1.21,tint)
	if not f.rain and f.c.alt:
		var split:=smoothstep(Path.PEAK-0.086,Path.PEAK+0.041,age)
		for s: float in SIDES:
			var base:=off(p,a,-length*0.30,s*length*(0.09+0.13*split))
			graft("kilnVent",base,a+s*(0.124+0.91*split),length*0.98,s*1.32,Color(tint,1.0-smoothstep(0.46,0.54,age)))
	hot_tip(off(p,a,length*0.31),a,length*0.46,length*0.147,AMBER,0.93)

func _suture_path(p: Vector2,q: Vector2,col: Color,tension: float,alpha: float):
	var length:=p.distance_to(q)
	if length<1.0: return
	var side:=p.direction_to(q).orthogonal()
	var line:=PackedVector2Array()
	for j in 11:
		var u:=j*0.1
		var slack:=minf(length*0.18,37.0)*(1.0-tension)
		line.append(p.lerp(q,u)+side*sin(PI*u)*slack*sin(time*13.2+u*3))
	g.draw_polyline(line,Color("#1b1013",0.89*alpha),8.0,true)
	g.draw_polyline(line,Color(col,alpha),3.5+2.2*tension,true)
	g.draw_polyline(line,Color(PALE_INK,alpha*0.97),1.11,true)
	for j in range(1,10,2):
		var angle:=line[j-1].angle_to_point(line[j+1])
		facet(line[j],angle+0.86,10+10*tension,3,col,alpha)

# 反抽前外翻两半骨扣，受力时向同一根线咬合。受击后的缝线跟随被钉住的脚。
func _thread_lock(p: Vector2,a: float,tight: float,size: float,tint: Color):
	for s: float in SIDES:
		var angle:=a+s*(0.79-1.02*tight)
		var heel:=off(p,a,-size*0.31,s*size*(0.12+0.12*tight))
		graft("stitchClasp",heel,angle,size*0.86,s*1.46,tint)
	graft("sewKnot",off(p,a,-size*0.19),a,size*0.41,1.52,tint)

func _weaving(f: Dictionary,age: float,col: Color,tint: Color):
	var path: PackedVector2Array=f.thread
	var pull: bool=f.get("pull",false)
	var left: int=f.left if pull else path.size()-1
	var alt: bool=f.c.alt>0
	var tension:=0.02 if not pull else smoothstep(f.at-0.106,f.at,age)
	for j in range(1,left+1):
		var p:=path[j-1]
		var q:=path[j]
		var taut:=tension if j==left else 0.04
		_suture_path(p,q,col,taut,1.0)
		var tilt:=q.angle_to_point(p)
		if alt:
			_thread_lock(q,tilt,taut,46.0+10*taut,Color(1.18,1.05,1))
		else:
			graft("suture",off(q,tilt,-23),tilt,55,1.49,tint)
			graft("sewKnot",off(q,tilt,-19),tilt+0.73,29,1.51,tint)
	if not pull:
		var a: float=path[-1].angle_to_point(f.needle)
		var pos: Vector2=f.pos
		_suture_path(path[-1],pos,col,0.77,1.0)
		graft("stitchAwl",off(pos,a,-70),a,85,1.79,tint)
		hot_tip(off(pos,a,13),a,17,6,col,0.93)
		if f.foe and f.tick>0:
			_thread_lock(f.q,f.q.angle_to_point(f.p),smoothstep(0.37,0.53,age),61,tint)
	elif alt and left>0:
		var loc:=path[left].lerp(path[left-1],tension**2*0.56)
		var a:=path[left].angle_to_point(path[left-1])
		hot_tip(loc,a,41,9,PALE_INK,tension)

func _seam_return(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var q: Vector2=f.q
	var a:=p.angle_to_point(q)
	var slice:=1.0-smoothstep(0.072,0.47,u)
	var tip:=p.lerp(q,smoothstep(0,0.20,u))
	if slice>0.0:
		slip(p,q,29,slice,col)
		_thread_lock(tip,a,1.0,56,Color(1.62,1.2,1.18,slice))
		for s: float in SIDES:
			var edge:=off(tip,a,-29,32*s*slice)
			slip(edge,off(tip,a,18,-s*14),16,slice,PALE_INK)
	# 空针、重敌与已死目标都没有缚足图案。
	for e in f.get("bound",[]):
		if e.hp<=0 or e.pinned_timer<=0: continue
		var at: Vector2=e.pos+Vector2(0,clampf(e.radius*0.69,7,17))
		var size:=clampf(e.radius+7,20,43)*(1.19-0.19*smoothstep(0,0.19,u))
		var alpha:=1.0-smoothstep(0.72,1.0,u)
		for s: float in SIDES:
			var cross_angle:=0.49*s+0.17*sin(a)
			graft("crossStitch",off(at,cross_angle,-size),cross_angle,size*2,0.87,Color(1.46,1.29,1.15,alpha))
			graft("stitchAwl",at+Vector2(s*size*0.97,-size*0.85),1.55+s*0.15,size*1.29,1.32,Color(1.34,1.17,1.12,alpha))

func _throat_slot(p: Vector2,a: float,j: int) -> Vector2:
	return off(p,a,-41-16*j,(j%2*2-1)*(28+5*j))

func _sand_maw(f: Dictionary,age: float,col: Color,tint: Color):
	var p: Vector2=f.q
	var a: float=f.c.dir.angle()
	var r: float=f.r
	var hit:=Path.BITE_AT if f.c.manual else 0.31
	var up:=gate(age,0.0,hit*0.54,hit+0.066,hit+0.26)
	var shut:=smoothstep(hit-0.122,hit,age)
	var expel:=gate(age,0.615,0.729,0.774,0.87) if f.c.alt else 0.0
	var power:=maxf(up,expel)
	if power<=0.006: return
	var spread:=0.87-0.61*shut+0.3*expel
	for s: float in SIDES:
		var length:=r*1.84
		var jaw:=off(p,a,-length*0.50,s*r*spread)
		var z:=a+s*(0.13*(1.0-shut)+0.25*expel)
		for j in 8:
			var base:=off(jaw,z,(0.055+0.124*j)*length)
			var size: float=(r*0.48 if j in [1,3,6] else r*0.32)*power
			var rot:=a-s*(1.25+0.39*shut-0.65*expel+0.11*sin(j*1.34))
			graft("canine",base,rot,size,s*1.54,Color(tint,power))
			facet(off(base,rot,size*0.83),rot,16,4,col,power)
			if j%2==0:
				graft("sandRib",base,z+s*1.42,power*r*0.42,-s*1.7,Color(tint,power))
		graft("toothBed",jaw,z,length,-s*0.74,Color(tint,power))
		slip(jaw,off(jaw,z,length),11,power*0.76,col)
	# 吞食数量来自结算。先显出骨核，五支基础骨刺之后才依次送出。
	var eaten:=mini(3,int(f.get("eaten",0))) if f.c.alt else 0
	for j in range(2,-1,-1):
		var delay:=0.031*j
		var gulp:=gate(age-delay,hit-0.082,hit+0.044,hit+0.081,hit+0.218)
		var at:=off(p,a,r*(-0.021-0.22*j-0.19*gulp))
		for side: float in SIDES:
			graft("throatFold",at,a+side*(2.18-0.84*gulp),r*(0.27+0.37*spread),side*1.12,Color(tint,power*0.83))
	if expel:
		for j in range(-2,3):
			graft("boneFork",off(p,a,-43,7*j),a+j*0.43*expel,76*expel,1.41,Color(1.43,1.22,1.13))
		glow(p,r*0.51,col,expel*0.41)
	for j in eaten:
		var glow_up:=smoothstep(hit+0.018*j,hit+0.104+0.035*j,age)
		var release_time:=0.765+0.019*(j+5)
		var seat:=_throat_slot(p,a,j)
		if age>release_time: continue
		var at:=p.lerp(seat,glow_up)
		graft("mealCore",off(at,a,-19),a,41*glow_up,1.53,Color(1.31,1.25,1.07))
		glow(at,24,AMBER,0.42*glow_up)

func _bone_spray(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.pos
	var a: float=f.d.angle()
	var fade:=1.0-smoothstep(0.81,1.0,u)
	var length:=61.0+12*sin(f.index*1.98)
	if f.index>=5:
		var slot:=_throat_slot(f.p,f.throat,f.index-5)
		var tail:=p.move_toward(f.p,52).lerp(slot,1.0-smoothstep(0.0,0.26,u))
		slip(tail,p,17,fade,AMBER)
		graft("mealBarb",off(p,a,-length*0.83),a,1.15*length,1.48,Color(1.33,1.26,1.12,fade))
		graft("mealCore",off(p,a,-length*0.84),a,33,1.48,Color(1.35,1.24,1.06,fade))
	else:
		slip(p.move_toward(f.p,87),p,11,fade,col)
		graft("boneFork",off(p,a,-length*0.71),a,length,1.55,Color(1.39,1.32,1.18,fade))
	hot_tip(off(p,a,length*0.23),a,19,6,PALE_INK,0.94*fade)

func brood_events(state):
	super.brood_events(state)
	for f in arms.brood:
		if f.c.n<21: continue
		var age: float=time-f.start
		if age<0: continue
		var u:=sat(age/f.life)
		var hazard: bool=f.c.has("foe")
		var col:=WARN if hazard else Book.tint(f.c.n)
		var tint:=Color("#ff917f") if hazard else Color.WHITE
		match f.kind:
			"heel": _air_foot(f,age,col,tint)
			"froth": _acid_flight(f,age,col,tint)
			"bubble": _bubble_skin(f,u,col)
			"shear": _field_shears(f,age,col,tint)
			"leaf": _detached_leaf(f,u,col)
			"magnet": _iron_force(f,age,col,tint)
			"lure": _soul_light(f,age,col,tint)
			"guide": _lantern_return(f,u,col)
			"parasol": _field_canopy(f,age,col,tint)
			"petal": _petal_flight(f,u,col)
			"brush": _ink_tip(f,col,tint)
			"mortar": _burning_shell(f,age,col,tint)
			"stitch": _weaving(f,age,col,tint)
			"gullet": _sand_maw(f,age,col,tint)
			"vomit": _bone_spray(f,u,col)

# 接触痕迹只取已经结算的位置。扫击留刃痕，落物留下材质不同的碎片。
func _tread_crack(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var a: float=f.a
	var strength:=1.0-u
	var r: float=f.r
	var rebound: bool=f.index>=3
	var ink:=PALE_INK if rebound else col
	var burst:=1.0-(1.0-u)**3
	var weight:=1.00 if f.index==2 else (0.70 if f.manual and f.index<2 else 0.92)
	if rebound:
		for s: float in SIDES:
			var claw:=a+s*0.35
			graft("heelFurrow",off(p,claw,-r*0.76),claw,r*1.59,s*1.42,Color(1.44,1.4,1.34,strength))
	else: _footprint(p,a,r*weight,ink,strength*0.76)
	for j in (9 if f.index==2 else 5):
		var angle:=a+2.399*j
		var edge:=r*weight*(0.68+0.30*sin(j*1.65))
		var at:=off(p,angle,edge*burst)-Vector2(0,22*sin(u*PI))
		facet(at,angle+u*4,23*strength,11*strength,COAL,0.89)
		facet(at,angle+u*4,19*strength,7*strength,ink,strength)
	if f.index==2 or rebound:
		if not rebound: graft("spurTalus",off(p,a,-r*0.6),a,r*1.29,1.28,Color(1.38,1.34,1.23,strength))
		glint(p,a,34*strength,ink,strength)

func _spray_froth(f: Dictionary,u: float,col: Color):
	var pop: bool=f.shape=="pop"
	var r: float=f.r
	var p: Vector2=f.p
	var strength:=1.0-u
	for j in (13 if pop else 9):
		var a: float=f.index*0.75+j*2.399
		var gap:=r*(0.58+0.31*sin(j*5.4))
		var at:=off(p,a,gap*(0.27+0.83*u if pop else 0.88))
		var ball:=at-Vector2(0,(62 if pop else 34)*sin(PI*u)*(0.7+0.3*sin(j)))
		if pop:
			slip(p,ball,11,strength,col,j)
			facet(ball,a,14,6,PALE_INK,strength)
		else:
			spr("g_bladder",ball,22.0*strength+6,22.0*strength+5,a,0.5,0.5,Color(1.41,1.45,1.21,strength))
		spr("g_scum",ball,29.0*strength,16.0*strength,a,0.5,0.5,Color(col,0.87*strength))
	if pop: glow(p,87,col,strength*0.87)

func _falling_ember(f: Dictionary,u: float,col: Color):
	var p: Vector2=f.p
	var split: bool=f.shape=="firework"
	var rain: bool=f.get("rain",false)
	if not rain and not split: u=sat(u*1.40)
	if u>=1.0: return
	var r: float=f.r*(0.76 if split else 1.0)
	var strength:=1.0-u
	var t:=1.0-strength**3
	if not split:
		shade(p,r*1.61,r*1.21,0,strength)
		# 灰烬先沿地表滚开，再被热浪卷起。压低烟尘亮度，给五个落点让出空间。
		for j in 8:
			var turn:=j*2.399+0.5
			var dust:=off(p,turn,r*(0.81+0.15*sin(1.6*j))*t)-Vector2(0,r*0.48*u)
			var ash:=Color("#5c5049") if j%2 else Color("#36241c")
			spr("g_scum",dust,r*0.82*t,r*0.67*t,turn+0.74*u,0.5,0.5,Color(ash,0.88*strength))
			facet(dust,turn+3*u,r*0.34*t,r*0.18*t,COAL,0.77*strength)
	for j in (6 if rain else 9):
		var a:=j*2.399+0.26
		var v:=0.74+0.28*sin(j*12.81)
		var root:=off(p,a,r*v*t*0.6)
		var top:=off(p,a,r*v*t)-Vector2(0,sin(u*PI)*r*(0.31+v*0.51))
		var direction:=root.angle_to_point(top)
		var w:=r*(0.29+0.12*sin(3.4*j))*strength
		if not split:
			graft("flameTongue",root,direction,maxf(w,root.distance_to(top)*0.67),0.57,Color(1.31,1.02,0.88,strength*strength))
			slip(root,top,w*0.51,strength,col,j)
		graft("kilnChip",top,a+u*8,w*0.72,1.42,Color(1.3,1.18,1.11,strength))
		facet(top,a,15,6,AMBER,strength)
	glow(p,r*0.89,col,strength*(0.57 if rain else 0.33))
	if split:
		for s: float in SIDES:
			graft("kilnVent",off(p,f.a,-19,s*(10+52*t)),f.a+s*(0.86+2.3*u),66*strength,s*1.62,Color(1.22,1.12,1.01,strength))
		return
	if rain:
		graft("kilnChip",off(p,f.a,-17),f.a+0.16,38*strength,1.71,Color(1.29,1.13,0.85,strength))
		slip(p,p-Vector2(0,r*0.79*t),r*0.36,strength,AMBER)
		glint(p,-1.34,24*strength,AMBER,strength)
		var az: float=f.a+(f.order-2)*0.73
		graft("cinderTrack",off(p,az,-r*0.71),az,r*1.29,1.34,Color(1.35,1.14,1.06,strength))
		return
	for j in 7:
		var a:=2.399*j
		var tip:=off(p,a,r*(0.19+t*0.87))-Vector2(0,r*(0.47+0.35*cos(j*9.8))*sin(u*PI))
		slip(p,tip,14*strength,0.97*strength,AMBER,j)
		facet(tip,a+3*u,13*strength,6,PALE_INK,strength)
	var flame:=0.66*(1.0-smoothstep(0,0.48,u))
	for j in range(-2,3):
		var angle: float=-1.55+0.45*j
		var w: float=r*flame*(0.78+0.29*cos(j*2.0))
		graft("flameTongue",off(p,angle,-0.16*w),angle,w,0.96,Color(1.49,1.29,1.0,strength))
	hot_tip(p,-1.42,r*0.41*flame,r*0.11*flame,AMBER,flame)

func brood_flash(f: Dictionary,u: float):
	if f.n<21:
		super.brood_flash(f,u)
		return
	var p: Vector2=f.p
	var a: float=f.a
	var q: Vector2=f.q
	var r: float=f.r
	var col:=WARN if f.enemy else Book.tint(f.n)
	var strength:=1.0-u
	var t:=1.0-strength*strength
	match f.shape:
		"print": _tread_crack(f,u,col)
		"fizz","pop": _spray_froth(f,u,col)
		"snip":
			var pivot:=p.lerp(q,0.65)
			var rot:=a-0.94+0.18*u
			var len:=p.distance_to(q)*0.53
			for s: float in SIDES:
				var tear:=off(pivot,rot,0,s*(3+11*t))
				graft("snipFiber",tear,rot+(PI if s<0 else 0),len*(0.69+0.42*t),s*0.97,Color(1.17,1.13,1,strength))
				for j in 4:
					var chip:=off(tear,rot,s*len*(0.17*j+0.22)*t,s*(32+20*sin(j*2.41))*t)
					facet(chip,a+s*(1.34+u*5),28*strength,6,col,strength)
			hot_tip(pivot,rot,len*0.71,9,PALE_INK,strength)
		"bridge":
			for s: float in SIDES:
				var anchor:=p if s<0 else q
				var hue:=NORTH if s<0 else SOUTH
				if f.enemy: hue=WARN
				for j: int in [-1,1]:
					var start:=off(p.lerp(q,0.5),a,8*j)
					var tip:=start.lerp(anchor,t)
					slip(start,tip,7,strength*0.72,hue,j)
					hot_tip(tip,start.angle_to_point(tip),16,5,hue,strength*0.81)
		"switch":
			for j in 2:
				var end: Vector2=f.path[j]
				var hue:=NORTH if j==0 else SOUTH
				slip(p,end,31,strength,hue)
				glint(end,a+u,48,hue,strength)
		"lampfire","gift":
			var home: bool=f.shape=="gift"
			if home: p=cent.head
			var w:=83.0 if home else r
			var spread:=1.0-t if home else t
			if not home: strength*=1.0-smoothstep(0.12,0.61,u)
			for j in (6 if home else 7):
				var angle:=j*2.399+u
				var at:=off(p,angle,w*spread)
				_lamp_moth(at,angle+PI*float(home),w*0.34,cos(u*12.0+j),Color(1.74,1.45,1.12,strength))
				slip(p,at,13,strength*0.83,col,j)
			if home:
				for s: float in SIDES:
					var tip:=off(p,a,-0.61*w,s*(0.09+0.35*(1.0-t))*w)
					graft("wingShield",tip,a+s*(1.32-1.16*t),1.34*w,s*1.63,Color(1.56,1.48,1.34,smoothstep(0,0.36,strength)))
					graft("wickShell",tip,a+s*(0.66-0.59*t),0.85*w,1.19*s,Color(1.35,1.28,1.12,strength))
			glint(p,a,w*0.58*strength,col,strength)
		"cold_wick":
			graft("wingShield",off(p,a,-49,-8),a-0.27-0.82*u,96*strength,-1.32,Color(0.55,0.57,0.58,strength))
			for j in 9:
				var ash:=off(p,j*2.399,23+21*u)-Vector2(0,48*t)
				facet(ash,a+j+u,13*strength,6,Color("#b1aaa0"),strength)
		"ink_dot":
			var mark:=Color(WET_INK,0.94*strength)
			spr("g_scum",p,53-24*u,37-19*u,a,0.5,0.5,mark)
			graft("splitBristle",off(p,a,-17),a,42,1.34,Color(1,1,1,strength))
			for j in 3:
				facet(off(p,a,27*t,(j-1)*23*t),a+j*0.17,17,5,WET_INK,strength)
		"quill": slip(p,q,38,strength,col)
		"unfurl","shed":
			var shed: bool=f.shape=="shed"
			for j in (6 if shed else 12):
				var turn:=a+(TAU*j/6.0 if shed else PI*(j-5.5)/12)
				var root:=off(p,turn,r*(1.0-t if shed else 0.53+0.39*t))
				var top:=off(root,turn,41*strength)
				slip(root,top,21,strength,col,j)
				hot_tip(top,turn,34*strength,8,col,strength)
		"parry":
			for j in range(-2,3):
				var end:=off(p,a+j*0.54,-93*t)
				slip(p,end,12,strength,col,j)
				facet(end,a+u*2,16,6,col,strength)
			glint(p,a,34*strength,PALE_INK,strength)
		"firework","ember": _falling_ember(f,u,col)
		"pin":
			for s: float in SIDES:
				graft("suture",off(p,a,-28,21*u*s),a-s*0.74,64*strength,s*1.8,Color(col,strength))
			glint(p,a,21*strength,col,strength)
		"tighten": _seam_return(f,u,col)
		"gnash":
			for food in f.food:
				var at: Vector2=food.lerp(p,t)
				slip(food,at,17,strength,col)
				graft("sandRib",at,a-u*5,51*strength,1.27,Color(1,1,1,strength))
			for j in 11:
				var at:=off(p,a,r*(j*0.17-0.85))
				var s:=1.0 if j%2 else -1.0
				var needle:=off(at,a,0,s*r*(0.27+0.37*sin(j))*t)
				slip(at,needle,14,strength,col,j)
				facet(needle,a-j,16*strength,9*strength,PALE_INK,strength)
			slip(off(p,a,-r),off(p,a,r),29*strength,strength,col)
		"expel":
			for j in f.count:
				var sign_j:=1.0 if j%2 else -1.0
				var turn: float=a+sign_j*0.98*ceilf(j*0.5)/ceilf((f.count-1)*0.5)
				var wait: float=0.019*j/0.33
				if u<wait: continue
				slip(p,off(p,turn,r*(t-wait)),9,strength,AMBER if j>=5 else col,j)
			hot_tip(p,a,r*0.53*strength,12*strength,PALE_INK,strength)
