extends "res://scripts/reboot/hunt/hunt_brood_fx.gd"
## 预警和地面痕迹。所有坐标来自战斗事件，断崖、落脚与回笔共享碰撞路线。
const AMBER := Color("#ffbd56")
const NORTH := Color("#ff7350")
const SOUTH := Color("#60c8ff")
const PALE_INK := Color("#f4efd7")
const WET_INK := Color("#0a1014")

func _footprint(p: Vector2,a: float,r: float,col: Color,alpha: float):
	var base:=off(p,a,-r*0.73)
	graft("tread",base,a,r*1.63,1.28,Color(col,alpha))
	for j in [-1,0,1]:
		var angle: float=a+0.58*j
		slip(off(p,angle,0.61*r),off(p,angle,r),r*0.15,alpha,col,j)

# 用折角、鳍片和端部的短排线提示边界。侧面保留缺口供玩家读地形。
func _brackets(p: Vector2,r: float,angle: float,col: Color,alpha: float,teeth:=false):
	shade(p,r*1.42,r*1.23,angle,0.25*alpha)
	glow(p,r*1.46,col,alpha*0.37)
	for side: float in SIDES:
		for j in range(-3,4):
			var a:=angle+side*(PI*0.5+0.371*j)
			var tip:=off(p,a,r)
			var point:=off(p,a,r*(0.87 if j%2 else 0.75))
			if teeth:
				graft("canine",tip,a+PI-0.21*side,r*(0.39 if j%2 else 0.27),side*1.91,Color(col,alpha))
			else:
				facet(tip,a+0.98*signf(j),r*0.23,4.2,col,alpha)
				slip(tip,point,8.0,alpha,col,j)
			if j%2==0:
				g.draw_line(off(tip,a,-r*0.027,-r*0.12),tip,Color(col,alpha*0.84),2.2,true)
				g.draw_line(tip,off(tip,a,-r*0.027,r*0.12),Color(col,alpha*0.84),1.9,true)

func _fan_hint(p: Vector2,a: float,r: float,spread: float,count: int,col: Color,alpha: float):
	var last:=p
	for j in count+1:
		var turn:=a+lerpf(-spread,spread,j/float(count))
		var tip: Vector2=arms.clip(p,off(p,turn,r))
		if p.distance_squared_to(tip)>14.0:
			slip(p,tip,14.0,alpha*(0.49 if j%2 else 1.0),col,j)
			facet(tip,turn+0.18,16.0,5.0,col,alpha)
			if j==0 or j==count: g.draw_line(p,tip,Color(col,alpha),2.0,true)
		if j and absf((last-p).cross(tip-p))>2.0:
			g.draw_colored_polygon(PackedVector2Array([p,last,tip]),Color(col,alpha*0.14))
			g.draw_line(last,tip,Color(col,0.84*alpha),2.0,true)
		last=tip

func _ink_hint(line: PackedVector2Array,r: float,col: Color,alpha: float):
	if line.size()<2 or line[0].distance_squared_to(line[-1])<1.0: return
	g.draw_polyline(line,Color(col,0.19*alpha),2.0*r)
	for side: float in SIDES:
		var edge:=PackedVector2Array()
		for j in line.size():
			var normal:=line[maxi(j-1,0)].direction_to(line[mini(line.size()-1,j+1)]).orthogonal()
			edge.append(line[j]+normal*r*side)
		g.draw_polyline(edge,Color(col,0.79*alpha),1.8,true)
		for j in range(1,edge.size(),5):
			slip(edge[j],line[j],5,alpha*0.61,col,j)
	g.draw_polyline(line,Color(col,alpha*0.86),2.4,true)

func brood_hint(n: int,p: Vector2,q: Vector2,reach: float,wind: float,enemy:=true):
	if n<=20:
		super.brood_hint(n,p,q,reach,wind,enemy)
		return
	var d:=p.direction_to(q)
	if d.is_zero_approx(): d=Vector2.RIGHT
	var a:=d.angle()
	var col:=WARN if enemy else Book.tint(n)
	var alpha: float=0.54+wind*0.45 if enemy else 0.37
	var v:=Book.brood_values(kit,n,enemy)
	var alt: bool=not enemy and kit.level("A"+str(n))>0
	match n:
		21:
			for j in 3:
				var foot:=Path.landing(p,q,j)
				var intensity:=alpha*(1.0 if j==2 else 0.73)
				_footprint(foot,a,v.x*U,col,intensity)
				if enemy: _brackets(foot,v.x*U,a,col,intensity)
		22:
			_brackets(q,(v.x+0.5)*U,a,col,alpha)
			for j in 4:
				var at:=off(q,a+j*2.41,(0.43+0.15*sin(j*7.0))*v.x*U)
				graft("scum",at,a+j,31,1.31,Color(col,0.89*alpha))
		23:
			_fan_hint(p,a,reach,0.96,10,col,alpha)
			if alt:
				var length: float=p.distance_to(arms.clip(p,p+d*reach))
				for s: float in SIDES:
					for j in range(0,24,2):
						slip(Path.leaf(p,d,length,j/24.0,s),Path.leaf(p,d,length,(j+1)/24.0,s),9.0,alpha,col)
		24:
			var x: Vector2=arms.clip(q,q-d.orthogonal()*v.x*0.5*U)
			var y: Vector2=arms.clip(q,q+d.orthogonal()*v.x*0.5*U)
			_streak(x,y,43.0,col,alpha)
			facet(x,a,48,21,WARN if enemy else NORTH,alpha)
			facet(y,a,48,21,WARN if enemy else SOUTH,alpha)
			if alt:
				for j in 12:
					var turn:=j*PI/6
					facet(q+v.x*0.5*U*(d.orthogonal()*cos(turn)+0.65*d*sin(turn)),a+turn,15,4,NORTH if j<6 else SOUTH,alpha)
		25:
			_brackets(q,v.x*U,a,col,alpha)
			for s: float in SIDES:
				graft("mothMantle",q,a+s*2.0,49,s*1.28,Color(col,alpha))
		26:
			_fan_hint(p,a,reach,PI*0.5,12,col,alpha)
			if alt:
				for j in 6:
					var dir:=Path.petal(d,j)
					slip(p+dir*reach*0.78,arms.clip(p,p+dir*(reach+U*1.55)),10,alpha,col)
		27:
			var route: PackedVector2Array=arms.ink_route(p,q,d,reach,enemy)
			_ink_hint(route,v.x*U,col,alpha)
			if alt:
				_ink_hint(arms.ink_route(p,route[-1],p.direction_to(route[-1]),p.distance_to(route[-1]),false,true),v.x*U,PALE_INK,0.72*alpha)
		28:
			_brackets(q,(v.x+0.48)*U,a,col,alpha)
			for j in range(0,12,2):
				slip(Path.arch(p,q,j/12.0,164),Path.arch(p,q,(j+1)/12.0,164),8,alpha,col)
			if alt:
				for j in 5: facet(arms.clip(q,Path.cinder(q,d,j)),a-0.91+j*0.46,21,7,col,alpha)
		29:
			if not enemy:
				var start: Dictionary=arms.first_pin(p,q,reach)
				if start: q=start.pos
			_streak(p,q,36 if enemy else 17,col,alpha)
			for s: float in SIDES:
				graft("suture",off(q,a,-41,17*s),a-0.36*s,63,s*1.62,Color(col,alpha))
		30:
			_brackets(q,(v.x+0.4)*U,a,col,alpha,true)
			if alt: _fan_hint(q,a,4.45*U,0.98,4,col,alpha*0.72)
	if n not in [23,26,27]: glint(q,a,13.0,col,alpha)

# 浓墨底层留下飞白的断纹。内层每道刷毛跟随笔锋转弯，不能抹成等宽的发光带。
func _wash(path: PackedVector2Array,r: float,white: bool,enemy: bool,alpha: float):
	if path.size()<2 or path[0].distance_squared_to(path[-1])<1.0: return
	var tint:=WARN if enemy else (PALE_INK if white else WET_INK)
	var ink:=WET_INK if white else (Color("#ffd3a6") if enemy else Color("#a2d4d8"))
	for index in range(-5,6):
		var points:=PackedVector2Array()
		for j in path.size():
			var normal:=path[maxi(j-1,0)].direction_to(path[mini(j+1,path.size()-1)]).orthogonal()
			var z:=0.93+0.079*sin(j*0.74+index*0.29)
			points.append(path[j]+normal*(index*r*0.18*z+2.86*sin(j*0.60+index)))
		var size:=r*(0.244 if abs(index)<4 else 0.128)
		if white and index in [-2,0,3]:
			for j in range(1,points.size()):
				var split:=sin(0.63*j+index*3.7)
				if split>0.48: continue
				g.draw_line(points[j-1],points[j],Color(tint,alpha*0.89),size*(0.53-0.37*split),true)
		else:
			g.draw_polyline(points,Color(tint,alpha*(0.86 if abs(index)<4 else 0.59)),size,true)
		if index%2==0:
			for j in range(1+absi(index),points.size(),6):
				var end:=points[mini(j+4,points.size()-1)]
				slip(points[j-1],end,4.5 if index else 10.0,alpha*(0.87 if abs(index)>2 else 0.51),ink,index)
		if absi(index)==5:
			g.draw_polyline(points,Color(ink,alpha*0.73),1.7,true)
			for j in range(0,points.size(),3):
				var w:=float(j%5)+3.4
				facet(points[j]+Vector2.from_angle(j)*w*2.2,j*0.72,1.87*w,w,tint,alpha)

func _foam_ground(f: Dictionary,age: float,col: Color):
	var p: Vector2=f.q
	var r: float=f.r
	var u:=sat((age-Path.THROW)/0.13)
	var strength:=1.0-smoothstep(f.life-0.12,f.life,age)
	if f.c.has("foe"): _brackets(p,r,f.d.angle(),col,0.75)
	elif age<Path.THROW:
		for j in 7:
			var dir:=j*TAU/7.0
			var at:=off(p,dir,r*0.96)
			graft("foamFilm",off(at,dir,0,-r*0.21),dir+PI/2.0,r*0.41,0.67,Color(1,1,1,0.76))
	if u<0.01: return
	shade(p,r*1.54,r*1.48,0,0.96*strength)
	var ink:=Color("#4b6e2b") if not f.c.has("foe") else Color("#a03218")
	spr("g_scum",p,r*2.1*u,r*1.8*u,0.37,0.50,0.50,Color(ink.lightened(0.12),strength*0.81))
	for j in 16:
		var a:=j*2.399
		var along:=r*(0.71+0.16*sin(j*13.1))*u
		var blob:=off(p,a,along)
		var size:=r*(0.57+0.21*sin(j*4.11+age*7.34))*u
		spr("g_scum",blob,size,0.78*size,a,0.5,0.5,Color(col,0.44*strength))
		var pulse:=fposmod(j*0.618+age*1.7,1.0)
		var cell:=off(p,a,r*(0.22+0.68*pulse))
		spr("g_bladder",cell,size*0.51*pulse,size*0.26*pulse,a,0.5,0.5,Color(1,1,1,strength*(1.0-pulse**4)))
		facet(blob,a+PI*0.5,r*0.17,4,col,0.78*strength)

func brood_floor(view: Rect2):
	super.brood_floor(view)
	var nearby:=view.grow(540)
	for f in arms.fx:
		if f.get("shape","")!="inscription" or not nearby.has_point(f.p): continue
		var fade:=smoothstep(0,0.52,f.life-(time-f.born))
		_wash(f.path,f.r,f.white,f.enemy,0.93*fade)
	for f in arms.brood:
		if f.c.n<21 or not nearby.has_point(f.pos): continue
		var age: float=time-f.start
		if age<0: continue
		var enemy: bool=f.c.has("foe")
		var col:=WARN if enemy else Book.tint(f.c.n)
		var a: float=f.c.dir.angle()
		var q: Vector2=f.q
		var r: float=f.r
		match f.kind:
			"heel":
				if f.c.manual and f.tick<3:
					for j in range(f.tick,3):
						var aim:=Path.landing(f.p,q,j)
						_footprint(aim,a,r,col,0.81 if enemy else 0.42)
						if enemy: _brackets(aim,r,a,col,0.68)
				else: _footprint(f.dest,f.takeoff.angle_to_point(f.dest),r,PALE_INK if f.tick>=3 else col,0.75)
				shade(f.pos,r*0.80,r*0.29,a,0.92)
			"froth": _foam_ground(f,age,col)
			"shear":
				if age<Path.SHEAR_CLOSE:
					_fan_hint(f.p,a,r,0.96 if f.c.manual else 0.62,8,col,0.53 if enemy else 0.22)
			"magnet":
				if age<Path.POLE: _streak(f.poles[0],f.poles[1],43,col,0.69 if enemy else 0.32)
			"lure":
				if enemy: _brackets(q,r,a,col,0.73)
				else:
					for k in 6:
						var az:=a+TAU*k/6.0+0.14*age
						var wing:=off(q,az,r*0.91)
						graft("wickShell",wing,az+1.91,r*0.28,1.24,Color(1.3,1.12,0.86,0.76))
				for j in 9:
					var angle:=j*2.399+0.29*time
					var u:=fposmod(j*0.384+age*1.2,1.0)
					slip(off(q,angle,r*(1.0-u)),off(q,angle+0.11,r*(0.77-u)),6,0.83*sin(PI*u),col,j)
			"parasol":
				if f.c.manual: _fan_hint(f.pos,a,r,PI*0.5,12,col,0.66 if enemy else 0.21)
			"brush":
				if enemy: _ink_hint(f.route,r,WARN,0.63)
				_wash(f.path,r,f.white,enemy,0.93)
			"mortar":
				if f.rain:
					var depth:=sat(age/f.life)
					var az: float=f.p.angle_to_point(q)
					var size:=r*(0.87+0.62*depth)
					shade(q,size,size*0.47,az,0.53+0.46*depth)
					graft("cinderTrack",off(q,az,-size*0.54),az,size,0.64+0.94*depth,Color(1,1,1,0.42+0.58*depth))
					facet(q,az,9+20*depth,5+6*depth,AMBER,0.77)
				else:
					if enemy: _brackets(q,r,a,col,0.85)
					else:
						for j in 5:
							var dir:=a+j*TAU/5.0
							graft("cinderTrack",off(q,dir,r,-0.21*r),dir+PI*0.53,r*0.39,1.21,Color(1.4,1.24,1.09,0.81))
					shade(f.pos,31,14,a,0.7)
			"stitch":
				if enemy: _streak(f.p,q,36,WARN,0.79)
			"gullet":
				if not f.tick:
					_brackets(q,r,a,col,0.84 if enemy else 0.58,true)
				var lift:=gate(age,0.0,0.21,0.53,0.84)
				shade(q,1.73*r,1.45*r,a,lift)
				spr("g_gore",q,2.0*r*lift,1.79*r*lift,a,0.5,0.5,Color(1,1,1,lift))
