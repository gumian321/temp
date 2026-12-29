extends "res://scripts/reboot/hunt/hunt_rig.gd"
## 使用工坊笔触和武器自己的时钟。短促动作按战斗事件的进度采样，不依赖显示帧数。
const SILK := Color("#d66243")
const ICE := Color("#76f2ff")
const WAX := Color("#ff8d31")
const SCAR := Color("#ff3c23")
const MINT := Color("#74c4ba")

static func grain(i: int) -> float:
	var x := sin(i*63.5719+0.913)*33851.798
	return x-floorf(x)

static func cel(u: float, count := 13) -> int:
	return clampi(floori(u*count),0,count-1)

func wax_join(f: Dictionary,u: float):
	if u>=0.45: return
	var p: Vector2 = f.p
	var q: Vector2 = f.from
	var length := q.distance_to(p)
	if length<1.0: return
	var index := cel(u/0.45)
	var name := "coldJoin" if f.cold else "hotJoin"
	var dir := q.angle_to_point(p)
	var heat := gate(u,0,0.04,0.22,0.45)
	var tip := q.lerp(p,sat(u/0.146))
	spr(name+str(index),q.lerp(p,0.5),length*172.0/102.0,44.5,dir,0.5,0.5,Color(1,1,1,0.78))
	var dye := Color("#8dd8ff") if f.cold else Color("#ffbb68")
	for j in 3:
		var at := q.lerp(tip,0.31*j)
		graft("wax",at,dir+0.11*sin(j*5),minf(32,length*0.46),1.27-j*0.13,Color(dye,0.96*heat))
	slip(q,tip,13,0.95*heat,dye)
	graft("wick",off(tip,dir,-24),dir-0.19,34*heat,1.31,Color(dye,heat))

# 七束冰焰共用一个起点。先让火芯离开交汇处，各自拖出薄尾，叠加层只点亮前端。
func wax_jet(f: Dictionary,u: float,light: bool):
	var p: Vector2=f.p
	var q: Vector2=f.to
	var fan: bool=f.get("spray",false)
	var incline := p.angle_to_point(q)
	var distance := p.distance_to(q)
	if distance<1: return
	var lift := 13.0 if fan else 27.0
	var pt := p.lerp(q,u)-Vector2(0,sin(u*PI)*lift)
	var d := (q-p-Vector2(0,lift*PI*cos(u*PI))).angle()
	var shade_col := ICE if f.cold else WAX
	var reach := gate(u,0,0.22 if fan else 0.1,0.91,1.0)
	if light:
		glow(pt,14 if fan else 22,shade_col,(0.28 if fan else 0.44)*reach)
		return
	var scale_jet := (0.34+0.66*reach) if fan else 1.0
	var len := minf(69.0 if fan else 86.0,distance*0.78)*scale_jet
	var root := off(pt,d,-len*0.84)
	var alpha := reach if fan else 0.95
	if alpha<=0.004: return
	# 落点、弧高和数目由这一发的飞行事件决定。喷出的冰焰保留各自的墨边。
	var tail := off(root,d,-minf(distance*u*0.57,35.0))
	slip(tail,pt,7.0 if fan else 10.0,alpha*0.78,shade_col,int(incline*11))
	spr("icyBloom" if f.cold else "geoBloom",pt,len*1.91,len*0.74,d,119.0/178,0.5,Color(1,1,1,alpha*0.62))
	graft("wax",root,d,len,0.87+0.16*sin(u*6.26+incline),Color(shade_col,alpha))
	facet(off(pt,d,-0.28*len),d,0.33*len,len*0.051,IVORY,alpha)
	if fan:
		for s: float in SIDES:
			var curl := d+s*(0.31+sin(incline*3+u*12)*0.121)
			var ember_root := off(pt,curl,-len*0.94)
			graft("wax",ember_root,curl,len*0.49,s*0.83,Color(shade_col,alpha*0.82))
			facet(off(ember_root,curl,-8*s*u),curl,9*alpha,2.7,IVORY,alpha)

func ember(f: Dictionary,u: float,light: bool):
	var p: Vector2 = f.p
	var r := float(f.get("r",90.0 if f.boom else 46.0))*0.94
	var id := int(f.get("idx",0))
	var col := ICE if f.cold else WAX
	var base := Color("#5693ef" if f.cold else "#e83a1f")
	var fire := gate(u,0,0.157,0.521,1)
	var tilt := 0.051*cos(u*29+id)-0.18
	var surface: bool = not f.boom and f.get("n",0)==8
	var height := 0.39 if surface else (0.61 if f.boom else 1.0)
	var at := p-Vector2(0,r*0.31*height)
	if light:
		if surface: fire*=0.23
		elif f.boom: fire*=0.36
		spr("shine",at,r*2.82,r*2.72,tilt,0.5,0.5,Color(base,fire*0.15))
		spr("shine",p-Vector2(0,r*0.12),r*2,r*1.22,tilt,0.5,0.5,Color(col,fire*0.13))
		return
	spr("shine",p+Vector2(0,3),r*1.82,r*0.66,tilt,0.5,0.5,Color("#090608",fire*0.83))
	if f.boom and f.cold:
		var roll:=gate(u,0.0,0.081,0.22,0.63)
		for s: float in SIDES:
			var edge:=off(p,0,s*r*(0.04+0.19*roll),-6*roll)
			var angle:=-PI*0.5+s*(1.41-0.82*roll)
			graft("waxPeel",edge,angle,r*(0.26+0.32*roll),s*1.37,Color(0.87,1.18,1.26,roll))
	if surface:
		var dir := Vector2(f.from).angle_to_point(p)
		if p.distance_squared_to(f.from)<1.0: dir=0.16*sin(id*9.1)
		var stain := Color("#80e6ff") if f.cold else Color("#ffb559")
		for j in 3:
			var x := 0.23*(j-1)
			var root := off(p,dir,(x-0.21)*r,sin(j*5.7+id)*r*0.11)
			graft("wax",root,dir+x,0.42*r*fire,1.33,Color(stain,fire))
			if f.cold and j==1:
				var curl:=gate(u,0,0.08,0.19,0.44)
				graft("waxPeel",root,dir-0.85*curl,r*0.61,1.33,Color(0.94,1.09,1.23,curl))
			facet(off(root,dir,0.27*r),dir,0.18*r,0.047*r,IVORY,0.83*fire)
	# 三支火舌错峰冒起。两帧混合，横向镜像时仍绕同一个蜡口摆动。
	var tex := "wax_ice" if f.cold else "wax_fire"
	for j in 3:
		var x: float = [0.0,-0.272,0.287][j]
		var h := u-j*0.059-0.018*grain(id)
		if h<0: continue
		var t := sat(h/(1-j*0.066))
		var y := minf(6.9999,t*7.2)
		var z := floori(y)
		var turn := tilt+x*1.24+sin(id+j+t*9)*0.123
		var size := (1.21 if j==0 else 0.76)*r*(0.41+0.63*gate(t,0.03,0.38,0.56,0.979))
		var sign_x := -1.0 if (id+j)%2==0 else 1.0
		var alpha := gate(t,0,0.12,0.72,0.997)
		if surface:
			alpha*=(1.0-smoothstep(0.41,0.87,t))*(0.92 if j==0 else 0.66)
		if f.boom:
			size*=0.78
			alpha*=0.69
		var m := off(p,0.027,x*r,2.4)
		for k in 2:
			var weight := (y-z if k else 1-y+z)*alpha
			if weight>0.01:
				spr(tex+str(z+k),m,sign_x*size*(0.54 if surface else 0.74),size*height,turn,0.51,0.91,Color(1,1,1,weight))
	var particle := "wax_frost" if f.cold else "wax_fleck"
	spr(particle+str(cel(u,8)),p-Vector2(0,r*(0.396+0.633*u)*height),r*1.53,r*(0.82+0.51*u)*height,tilt,0.5,0.5,Color(1,1,1,0.87*fire))
	hot_tip(p,tilt,r*0.77,r*0.131,col,fire*(0.28 if surface else 1.0))

func pressure(f: Dictionary,u: float):
	var p: Vector2 = f.p
	var a: float = f.a
	var k := 1-u
	if f.kind=="windup":
		for s: float in SIDES:
			var q := off(p,a,77+37*k,s*64*k)
			slip(off(q,a,19,s*43),q,18,0.88*sin(PI*u),Color("#ffc578"),int(s))
		return
	var r: float = f.r
	var fan: bool = f.style=="violet"
	var clarity := _wind_strength() if fan else 1.0
	k*=clarity
	var cold: bool = f.style=="cold"
	var style := "violet" if fan else ("cold" if cold else "iron")
	var extent := PI/3 if fan else (0.91 if cold else 1.14)
	var col := Color("#e1bdff" if fan else ("#9fe7f7" if cold else ("#ffbf65" if f.style=="amber" else "#f0e6d1")))
	var size := 244*r/85
	spr("pressure_"+style+str(cel(u)),p,size,size,a,0.5,0.5,Color(1,1,1,clarity))
	for j in 3:
		var v := (u-j*0.073)*1.42
		if v<=0 or v>=1: continue
		var angle := a+(j-1)*0.36*extent+0.11
		var tip := off(p,angle,r*(0.24+0.81*(1-(1-v)**2)),8*sin(PI*v))
		var q := off(tip,angle,-minf(75,r*0.66),14*(j-1))
		slip(q,tip,21 if fan else 15,k*(1 if j==1 else 0.7),col,j)
		if j==1:
			spr(("veer" if fan else "rake")+str(cel(v,8)),tip,74,40,angle,0.5,0.5,Color(Color.WHITE if fan else col,0.6*k))

func rush_slip(p: Vector2,a: float,u: float,n: int):
	for s: float in SIDES:
		var tip := off(p,a,58*u,s*23+sin(s*3+u*4)*2)
		slip(off(tip,a,-49*(1-u),4*s),tip,7.5*(1-u),0.46*(1-u),Color("#95d6f9" if n==3 else "#ffce81"),int(s))

func landing(p: Vector2,a: float,r: float,u: float):
	var col := Color("#ffaf7a")
	for j in 5:
		var axis := a+j*TAU/5+0.19*sin(3*j)
		var tip := off(p,axis,r*(1+0.15*(1-u)))
		slip(off(tip,axis,24+8*(1-u)),tip,9,0.82,col,j)
		facet(tip,axis+PI,12,4,col,0.86)

# 长梭的梭眼始终压住绊线。出梭沿实线路径滑开，碰撞的回抽由最后一次真实触点驱动。
func _travelling_loom(w: Dictionary,dist: PackedFloat32Array,age: float,fade: float):
	var total:=float(dist[-1])
	if total<94 or fade<=0.015: return
	var path: PackedVector2Array=w.path
	var since:=time-float(w.touch)
	var hit:=gate(since,0,0.086,0.112,0.37) if w.touch>=0.0 else 0.0
	var tension:=clampf(float(w.get("tension",0))*2.14,-1,1)
	var load:=maxf(hit,absf(tension))
	var open:=gate(age,-0.011,0.176,0.242,0.687)
	var fraction:=0.205+0.54*open+0.05*sin(age*5.9)+0.13*absf(tension)
	if hit>0.0:
		var pull:=sat(Vector2(path[0]).distance_to(w.mark)/total)-0.44*smoothstep(0.055,0.338,since)
		fraction=lerpf(fraction,clampf(pull,0.15,0.77),hit)
	var along:=clampf(total*fraction,41.0,total-37.0)
	var point:=Cord.sample_at(path,dist,along)
	var axis:=Cord.sample_at(path,dist,along-12).angle_to_point(Cord.sample_at(path,dist,along+12))
	var reach:=minf(94.0,total*0.43)
	var arm:=off(point,axis,-reach*0.23)
	var ink:=Color(1.18,1.11,1.05,fade)
	for side: float in SIDES:
		var bow:=15.0+10.0*open+25.0*load
		var edge:=off(arm,axis,6,side*bow)
		var ahead:=Cord.sample_at(path,dist,minf(total,along+91.0))
		var rear:=Cord.sample_at(path,dist,maxf(0.0,along-99.0))
		slip(rear,edge,4.1,fade*0.82,Color("#e4795b"),int(side))
		slip(edge,ahead,3.4,fade*0.92,Color("#ffe3b5"),int(side))
		var angle:=axis+side*(0.43+0.25*open+0.84*load)-tension*0.48
		graft("loomReed",arm,angle,reach*0.65,-side*0.95,ink)
		if load>0.09:
			graft("shuttle",edge,axis+side*1.17,reach*0.44*load,side*1.24,ink)
	graft("loomShoe",off(point,axis,-reach*0.49),axis,reach,1.18,ink)
	glint(off(point,axis,reach*0.35),axis,11+7*load,Color("#ff9969"),fade)

func silk_wire(w: Dictionary, light: bool):
	var age: float = time-w.start
	var fade := sat((w.until-time)*4)
	var path: PackedVector2Array = w.path
	var heat := 1-smoothstep(0.0,0.31,time-w.touch)
	if light:
		if heat>0.1: glow(w.mark,23,Book.tint(7),heat)
		return
	if path.size()<3: return
	thread(path,SILK,1.31 if w.tied else 1.14,0.79,true,fade)
	if heat>0.01:
		for s: float in SIDES:
			var angle := Vector2(path[0]).angle_to_point(path[-1])+s*1.36
			graft("shuttle",w.mark,angle,31*heat,s,Color(1.19,1.0,0.88,heat))
	var dist := Cord.lengths(path)
	if w.tied: _travelling_loom(w,dist,age,fade)
	var v := dist[-1]*fposmod(age*0.723,1)
	var p := Cord.sample_at(path,dist,v)
	var d := p.angle_to_point(Cord.sample_at(path,dist,v+0.1))
	glint(p,d,9,Color("#ff6a52"),0.91*fade)
	for i in 2:
		var at := path[-1] if i else path[0]
		var dir := (path[0] if i else path[-1]).angle_to_point(at)
		if w.tied and i==0:
			# 只在活动端装梭，瞬时角度由真实线首的切线给出。
			var end := Cord.sample_at(path,dist,minf(dist[-1],54.0))
			var bearing := at.angle_to_point(end)
			var taut := smoothstep(103,272,dist[-1])
			var tension:=float(w.get("tension",0.0))
			var shift:=sat(2.14*absf(tension))
			var swing := bearing+(0.56-0.47*taut)*sin(age*6.1)+heat*0.42-0.58*tension
			var joint := Cord.sample_at(path,dist,minf(dist[-1]*0.34,31.0+21*shift-13*heat))
			var far := Cord.sample_at(path,dist,minf(dist[-1],84.0))
			var ink := Color(1.19,1.0,0.93,fade)
			# 根座贴住甲节，活动梭沿真实线头挑起，两片梭臂遇到张力时在丝的两侧夹紧。
			shade(joint,36,17,swing,0.92*fade)
			graft("loom",off(at,bearing,-15),bearing,at.distance_to(joint)+26,1.44,ink)
			for side: float in SIDES:
				var turn := swing+side*(0.63-0.31*taut+0.16*heat)
				var from := off(joint,bearing,-8,8*side)
				graft("prong",from,turn,44+7*taut,-side,ink)
				slip(off(from,turn,32),far,4.1,fade*0.95,Color("#ff9976"),int(side))
			graft("shuttle",off(joint,swing,-17),swing,58,1.21,Color(1.36,0.89,0.79,fade))
			graft("lineClutch",off(joint,swing,-32),swing,73+9*shift,1.56,Color(1.27,1.19,1.09,fade))
			if shift>0.12:
				for j in 4:
					var dist_j:=minf(dist[-1],83+49*j+13*sin(age*7+j))
					var on_line:=Cord.sample_at(path,dist,dist_j)
					var across:=bearing+signf(tension)*1.51+0.13*j
					var edge:=off(on_line,across,(22+5*j)*shift)
					graft("soil",edge,across+0.72*j,21*shift,1.36,Color(0.84,0.82,0.78,fade*0.91))
					facet(edge,across,15,5,Color("#ffa86d"),fade*shift)
			slip(joint,far,8.5,fade*(0.38+0.59*heat),Color("#ff674c"))
			glint(joint,bearing,11+6*heat,Color("#ffad66"),fade)
		else:
			if w.tied:
				for side: float in SIDES:
					var tilt:=dir+PI+side*(0.36+0.66*heat+0.29*smoothstep(0.03,0.26,age))
					graft("loomReed",at,tilt,62,side*1.21,Color(1.16,1.1,1,fade))
				graft("loomShoe",off(at,dir,-62),dir,73,1.37,Color(1.12,1.12,1.07,fade))
			else:
				spr("o7",at,32,0,dir,0.106,0.53,Color(1,1,1,0.89*fade))
			glint(at,dir,7,Color("#ff6635"),0.54*fade)

func silk_snap(a: Vector2,b: Vector2,u: float):
	var ease := smoothstep(0,0.92,u)
	var alpha := 1-smoothstep(0.45,1,u)
	var k := 1.23
	for s: float in SIDES:
		var start := a if s<0 else b
		var dir := start.angle_to_point(b if s<0 else a)
		var q := off(start,dir,a.distance_to(b)*0.49*(1-ease),k*s*18*sin(PI*ease))
		var path := Cord.pattern(start,q,3*u,"silk",0.74+0.26*u,s,0.19+0.87*sin(PI*u),(2+u*4)*k,s*k*14*sin(PI*u)*sin(3*PI*u),0,0,0.55)
		thread(path,SILK,k,0.64,false,alpha)
		for j in range(-1,2):
			var tip := off(q,dir,k*(10+j*3),j*6*k)
			facet(tip,dir+0.27*j,13*k,1.23*k,Color("#ff9a6c"),0.96*alpha)
	spr("hit_fang%d"%cel(u),a.lerp(b,0.5),145,145,a.angle_to_point(b))

func discharge(link: Dictionary,light: bool):
	var p: Vector2 = link.one.pos
	var solo: bool = link.two.is_empty()
	var boost := 1-sat((time-link.fire)/0.19)
	if link.one.hp<=0 and (solo or link.two.hp<=0): return
	if solo:
		glow(p,44,Color("#bba3ff"),(0.09+0.71*boost)*(0.53 if light else 1.0))
		return
	var q: Vector2 = link.two.pos
	if p.distance_to(q)>link.reach+link.one.radius+link.two.radius or not arms.clear_line(p,q): return
	var col := Color("#ae9aff")
	if light:
		electric(p,q,0.32+0.57*boost,link.one.uid)
		return
	electric(p,q,0.57+0.43*boost,link.one.uid)
	if boost>0: glint(p.lerp(q,1-boost),time,16*boost,col,boost)
	for z: Vector2 in [p,q]:
		glow(z,57,col,0.29+0.45*boost)
		glint(z,time,12+7*boost,col,0.85)

func bolt(b: Dictionary,light: bool):
	var d: float = b.dir.angle()
	if b.blade:
		if light:
			glow(b.p,26,IVORY,0.33)
			return
		# 只在实际截弹后出现。反切刃沿原弹道倒飞，后掠副羽从弹头枢轴向两侧翻开。
		var flight:=Vector2(b.get("intercept_at",b.trail[0])).distance_to(b.p)
		var cut:=smoothstep(0.0,54.0,flight)*(1.0-0.38*smoothstep(142.0,266.0,flight))
		var pin := off(b.p,d,-32)
		for s: float in SIDES:
			var angle:=d+PI+s*(0.19+0.68*cut)
			var tail:=off(pin,angle,84.0)
			var drag:=off(tail,d,-42,s*11)
			slip(drag,tail,13,0.92,Color("#d6c5ff"),int(s))
			slip(off(pin,d,-63,s*15),pin,8,0.89,IVORY,int(s))
			graft("fanReturn",pin,angle,83+9*cut,-s*1.12,Color(1.32,1.28,1.34))
		graft("riposte",off(b.p,d,-80),d,83,1.19,Color(1.27,1.24,1.29))
		facet(b.p,d,17,4.5,IVORY,0.96)
		return
	if b.fork and not light:
		graft("mirror",off(b.p,d,-31),d,39,0.81)
		slip(off(b.p,d,-49),b.p,9.1,0.90,IVORY)
	var travel := Vector2(b.trail[0]).distance_to(b.p)
	if not light and travel>6:
		slip(b.trail[0],b.p,23,0.53,Book.tint(10),int(b.get("lane",0)))
	var length := clampi(13+15*roundi((travel-13)/15.0),13,73)
	var style := "glass" if b.c.manual else "flank"
	spr(style+("" if length==73 else str(length))+"Bloom",b.p,178,88,d,119.0/178,0.5,Color(1,1,1,(0.41 if light else 0.68) if b.fork else (0.73 if light else 0.96)))
	if b.ref and not b.c.echo and kit.level("W10b") and not light: glint(b.p,d,14,IVORY,0.83)

func clamp_wave(f: Dictionary,u: float):
	var k := gate(u,0,0.09,0.32,1)
	var y: float = f.width*(1.0-smoothstep(0,0.56,u))
	if f.get("lock",false): k*=0.27
	for s: float in SIDES:
		var base := off(f.p,f.a,14.0,s*y)
		var tip := off(f.p,f.a,f.r*(0.76+0.24*smoothstep(0,0.52,u)),s*(y+19-9*u))
		for j in 3:
			var at := off(base,f.a,32*j,s*(22*j-11))
			slip(at,tip,29 if j==0 else 14,k*(0.79-j*0.17),Color("#ff7c4e") if j!=1 else IVORY,j)
		glint(tip,f.a,22,Book.tint(1),k)
	if u>0.27 and not f.get("lock",false):
		var p := off(f.p,f.a,0.78*f.r)
		spr("hit_fang%d"%cel((u-0.27)/0.73),p,217,188,f.a)

func ram_surge(f: Dictionary,u: float):
	var heat := gate(u,0,0.09,0.34,1)
	var end := Vector2(f.p).lerp(f.to,1.0-(1-u)**4)
	for s: float in SIDES:
		var tip := off(end,f.a,-13.0,s*f.width*0.6)
		slip(off(f.p,f.a,u*85,s*f.width),tip,42,heat,Book.tint(2),int(s))
		slip(off(end,f.a,-67,s*f.width),end,21,heat,IVORY,2)
		for i in 7:
			var p := off(f.p.lerp(end,i/7.0),f.a,-16*u,s*f.width*(0.48+u*0.77+0.19*sin(i*13)))
			facet(p,f.a-s*0.43,22,7,Book.tint(2),heat)
	glint(end,f.a,28,GOLD,heat)


# 波前取判定半径，不把一圈画成一张放大的贴图。每片碎岩有固定方位与独立的起落。
func wave_band(p: Vector2,r: float,u: float,view: Rect2,hostile: bool,alpha := 1.0):
	if r<1 or u<0 or u>=1 or not view.intersects(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2)): return
	var id := 7 if hostile else 3
	var ink := SCAR if hostile else MINT
	var ash := Color("#ffab68" if hostile else "#c3fae5")
	var scale := sat((r+27)/108)
	var fade := alpha*(1-0.58*smoothstep(0.86,1,u) if hostile else gate(u,0.01,0.17,0.42,0.992)*0.6)
	if fade<0.005: return
	for group in 2:
		var count := 31 if group else 25
		for i in count:
			var j := 17*i+id*509+group*379
			var a := (i+grain(j+31)*0.85)*TAU/count+group*0.12
			var z := off(p,a,r+(grain(j+27)-0.55)*(25 if hostile else 30)*scale)
			if not view.has_point(z): continue
			var cycle := u*(2.8+1.6*grain(j+13))+grain(j+78)
			var age := cycle-floorf(cycle)
			var rise := sin(age*PI)
			var length := TAU*r/count*(0.78+0.61*grain(j))
			var size := (9+24*grain(j+2))*scale
			var spin := a+(grain(j+36)-0.5)*1.81
			if not group:
				if hostile:
					var q := off(z,a,-size*0.37)
					spr("shine",q,size*2.28,length*1.94,a,0.5,0.5,Color("#200b08",0.84*fade))
					spr("shine",q,58*scale,length*2.66,a,0.5,0.5,Color(ink,0.54*fade))
					var width := (39+size*1.13)*(0.4+0.92*sqrt(age))
					spr("dust%d"%(i%4),q,width,0.79*width,a,0.5,0.5,Color("#cf8466",gate(age,0,0.13,0.25,1)*0.89*fade))
				spr("rake%d"%(i%5+2),off(z,a,-size*0.26),size*1.67,length*0.78,spin,0.5,0.5,Color(ink,(0.62+0.29*rise)*fade))
				continue
			if not hostile:
				facet(off(z,a,8),spin,size*0.71,2.81,ash,0.94*fade)
				spr("sonar%d"%(i%7),z,size,12,spin,0.5,0.5,Color(1,1,1,0.95*fade))
				continue
			var pos := off(z,a,-4+age*9)
			var key := str((i+id)%6)
			var turn := spin+(age-0.5)*(1.94 if i%2 else -1.59)
			var alt := (3+13*grain(j+64))*rise*scale
			var w := size*(0.57+0.44*rise)
			var rock := pos-Vector2(0,alt)
			spr("rockDark"+key,pos+Vector2(4,4),w*1.3,w*0.62,spin,0.5,0.5,Color(1,1,1,0.81*fade))
			spr("rockHeat"+key,off(pos,spin,2),w*1.53,w*0.93,turn,0.5,0.5,Color(1,1,1,0.89*fade))
			spr("rockStone"+key,rock,w,0,turn,0.5,0.5,Color(1,1,1,0.96*fade))
			spr("rockHeat"+key,rock,w,0,turn,0.5,0.5,Color(1,1,1,(0.89-0.42*age)*fade))
			facet(rock,turn+(0.37 if i%2 else -0.49),w*0.72,2.68,ash,(0.5+0.49*rise)*fade)
			hot_tip(off(z,a,2),a+0.58-grain(j),(0.47+0.32*rise)*size,(1.2+2.7*grain(j+6))*scale,ink,0.88*fade)
			if r<=41: continue
			for k in 2:
				var flake := off(z,a,14*scale*(grain(j+6*k)-0.6),(grain(j+63+k)-0.47)*length)
				var h := u*(4.7+grain(j+k)*3)+grain(j-9+k)
				var life := h-floorf(h)
				var air := sin(PI*life)
				facet(flake-Vector2(0,15*air),spin-life,2+10*air,(1.74 if k else 3.15)*air,ash if k else Color("#ff5933"),air*fade)

func waves(state,view: Rect2):
	var progress := sat((time-state.sonar_time)/state.SONAR_LIFE)
	if progress<1:
		wave_band(state.sonar_from,progress*state.SONAR_REACH,progress,view,false)
	if state.hunt==null: return
	for h in state.hunt.hazards:
		if h.shape!="wave": continue
		var age := time-float(h.start)
		var active := age-float(h.wind)
		if age<0 or active>h.duration: continue
		var p: Vector2 = h.a
		var r: float = state.hunt.wave_radius(active)
		if active>=0:
			# 虫头受击后波仍会扫过甲节。命中过的波衰减，保留体节危险提示。
			wave_band(p,r,sat(active/h.duration),view,true,0.58 if h.hit else 1.0)
			continue
		var u := sat(age/maxf(0.001,h.wind))
		# 蓄力时以淡色提示波及范围，散开的碎岩才是实际命中带。
		var boundary: float = state.hunt.wave_radius(h.duration)
		var shape:=PackedVector2Array()
		for j in 27:
			var length:=boundary*(1.0+0.033*sin(3.56*j+7)+0.025*cos(1.517*j+7))
			shape.append(off(p,j*TAU/27,length))
		g.draw_colored_polygon(shape,Color("#ea341f",0.09*(0.6+0.38*u)))
		glow(p,80.0,SCAR,0.21+u*0.26)
		for j in 19:
			var dir := TAU*(j+0.63*grain(j+38))/19.0
			var pos := off(p,dir,boundary*(0.964+0.05*grain(j+12)))
			var swell := 0.5+0.5*cos(u*7.4+j)
			slip(off(pos,dir,-29,8),pos,13,0.45+0.52*swell,Color("#ff6754"),j)
			facet(pos,dir+0.164,11+10*swell,4.7,Color("#fe8c75"),0.87)

