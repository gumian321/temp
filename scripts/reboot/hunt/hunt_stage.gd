extends "res://scripts/reboot/hunt/hunt_quarry_rig.gd"
## 地面、悬空、身体、发光四个通道，全部从同一份战斗时间线取样。
const UI = preload("res://scripts/game_ui.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")

# 每种猎物的血条离身体中心的高度，按展开的足尖、翼缘和钳口留白。
const BAR_HEIGHT := [0, 80,80,96,104,64,76,84,72,112,106,
	64,68,84,94,70,80,80,82,84,96, 90,100,96,72,120,72,76,80,102,64]

func _label(at: Vector2, text: String, col: Color, px := 15):
	var point := (at+Vector2(-115,px*0.35)).round()
	g.draw_string_outline(UI.font(),point,text,HORIZONTAL_ALIGNMENT_CENTER,230,px,5,Color("#12100f"))
	g.draw_string(UI.font(),point,text,HORIZONTAL_ALIGNMENT_CENTER,230,px,col)

func _danger(e: Dictionary):
	var n: int = e.prey
	var p: Vector2 = e.pos
	var target: Vector2 = e.target
	var a: float = e.aim
	var wind: float = e.wind
	if n>10:
		brood_hint(n,p,target,Prey.REACH[n],wind)
		return
	var shape := PackedVector2Array()
	if n in [5,7,8,9]:
		var r: float = {5:Prey.HAMMER_RADIUS,7:Prey.TRIP_RADIUS,8:48.0,9:62.0}[n]
		var centers := PackedVector2Array([target])
		if n==7:
			centers=Prey.anchors(arms,e)
		elif n==8:
			for s: float in SIDES: centers.append(arms.clip(p,off(target,a,0,s*65.0)))
		# 取两端实际接地点的外沿，避免梭线贴墙时预警折回自交。
		for center in centers:
			for j in 18:
				var k := j*TAU/18.0
				shape.append(center+Vector2.from_angle(a+k)*r*(0.98+0.035*sin(j*5.31)))
		if centers.size()>1:
			shape=Geometry2D.convex_hull(shape)
			shape.resize(shape.size()-1)
		glow(target,r*1.27,Color("#ff3828"),0.37*wind)
	else:
		var length := p.distance_to(target)
		var spread: float = {1:98,2:50,3:28,4:126,6:72,10:159}.get(n,30)
		var base := 12.0 if n in [1,4,10] else spread*0.86
		shape = PackedVector2Array([off(p,a,0,-base),off(target,a,-7,-spread),off(target,a,10,0),off(target,a,-7,spread),off(p,a,0,base)])
		if length>30:
			for s: float in SIDES:
				var at := off(p,a,length*wind,s*lerpf(base,spread,wind))
				spr("redShot",at,54,23,a,0.66,0.5,Color(1,1,1,0.70))
	g.draw_colored_polygon(shape,Color("#f33221",0.17+0.29*wind))
	shape.append(shape[0])
	g.draw_polyline(shape,Color("#ff6254",0.62+0.36*wind),1.7,true)

func floor_pass(canvas: CanvasItem, state, view: Rect2):
	use(canvas,state)
	sample = false
	if not state.chain.loose.is_empty(): _loose_tail(state)
	var cold := kit.level("A08")>0
	waves(state,view)
	if kit is Chimera: ArcadeArt.ground(self,state,view)
	brood_floor(view)
	for e: Dictionary in state.quarry.values():
		if e.hp>0 and e.state=="windup" and e.wind>0.0 and time>=e.stagger:
			_danger(e)
	for w in arms.wax:
		if not view.has_point(w.p): continue
		var alpha := sat((w.until-time)*(1.0/0.09 if w.lit else 2.5))
		spr(("coldBlob" if cold else "hotBlob")+str((w.idx-1)%8),w.p,81.5,71.5,0,0.5,0.5,Color(1,1,1,alpha))
	for i in state.snares.size():
		var snare: Dictionary = state.snares[i]
		var curve: PackedVector2Array = snare.path
		thread(curve,Color("#ff3f32"),1.5,0.5,false,sat((snare.until-time)/0.15))
		for pt: Vector2 in [snare.a,snare.b]:
			spr("o7",pt,41,0,pt.angle_to_point(snare.a.lerp(snare.b,0.5)))
	for effect in arms.fx:
		if effect.kind=="crater":
			ground_blow(effect,sat((time-effect.born)/effect.life))
		elif effect.kind=="strike":
			var z := sat((time-effect.born)/effect.life)
			shade(effect.p,39+12*z,21+6*z,0,0.62*(1.0-z))
		elif effect.kind=="fire":
			wax_join(effect,sat((time-effect.born)/effect.life))
	if not state.paused and state.aim.is_finite():
		_reticle(state.aim)
	finish()

func _loose_tail(state):
	var debris = state.chain
	var mint := Color("#99edc5")
	var age: float = time-debris.severed_at
	for i in range(debris.loose.size()-1,-1,-1):
		var row: Dictionary = debris.loose[i]
		var n: int = row.part.organ
		var p: Vector2 = row.p
		var a: float = row.a
		var awake := smoothstep(0,0.22,time-debris.waking_at-0.085*i) if debris.waking_at>=0 else 0.0
		var kick := (0.5+0.5*sin(time*5.0-i*0.77))*smoothstep(0.24,0.81,age)
		var col := Color("#aea799").lerp(Color.WHITE,awake)
		shade(p,57,42,a)
		if i>0:
			var q: Vector2 = debris.loose[i-1].p
			if p.distance_to(q)<94: limb("coxa",p,q,1,1.1,col)
		for s: float in SIDES:
			var knee := off(p,a,3+5*kick,s*(25+4*awake))
			limb("femur",p,knee,s,1.4,col)
			limb("claw",knee,off(p,a,-17+12*awake,s*(37+kick*5)),s,1.15,col)
		spr("shieldplate" if i%2==0 else "backplate",p,61,56,a,0.5,0.5,col)
		if n:
			spr("saddle",p,57,52,a,0.5,0.5,col)
			spr(Book.symbol(n,n==8 and kit.level("A08")>0),p,43,0,a)
		glow(p,35,mint,0.17+0.31*kick+0.18*awake)
		if i==0: spr("broken",off(p,a,17),39,0,a)

func _reticle(target: Vector2):
	var n := kit.focus
	if arms.left(n)>0.0: return
	if kit is Chimera and n in kit.adults:
		ArcadeArt.AdultArt.sight(self,kit.adults[n],target)
		return
	if n>10:
		var start: Vector2 = arms.origin(n)
		var reach: float = arms.brood_reach(n)
		brood_hint(n,start,arms.clip(start,start.move_toward(target,reach)),reach,0.0,false)
		return
	if not n in [2,3,5,7,10]: return
	var p: Vector2 = arms.origin(n)
	var d := p.direction_to(target)
	if d.is_zero_approx(): return
	var col := Book.tint(n)
	if n==10:
		var reach := (9+kit.add("W10a"))*58.0
		var q := p+d*reach
		var contact: Dictionary = arms.run.cave.wall_hit(p,q,1.0)
		if not contact.is_empty():
			var end := p.lerp(q,contact.time)
			var start: Vector2 = end+contact.normal*1.2
			for dir in arms.bounce_dirs(d,contact.normal,kit.level("A10")>0):
				_dashes(start,arms.clip(start,start+dir*(reach-p.distance_to(end)),1.0),col)
			q = end
			glow(q,14,col)
		_dashes(p,q,col)
		for i in [-2,-1,1,2]:
			var lateral := d.rotated(i*0.30)
			var end: Vector2 = arms.clip(p,p+lateral*minf(205.0,reach),1.0)
			_dashes(p,end,col,0.21 if absi(i)==2 else 0.14)
	elif n in [2,3]:
		var reach := 58.0*((6.4+kit.add("W03a")) if n==3 else (3-kit.add("A02",2)))
		_dashes(p,arms.clip(p,p+d*reach,30.0 if n==2 else 0.0),col,0.27)
	elif n==5:
		var q: Vector2 = arms.clip(p,p.move_toward(target,(5.4+kit.add("W05b",1))*58.0))
		_dashes(p,q,col,0.30)
		spr("o5",q,42,0,d.angle(),0.54,0.50,Color(1,1,1,0.31))
	elif n==7:
		var q: Vector2 = arms.clip(p,p.move_toward(target,313.2))
		var half: Vector2 = d.orthogonal()*(8+kit.add("W07b"))*29.0
		if kit.level("A07"):
			_dashes(p,arms.clip(p,p+d*minf(p.distance_to(q)+half.length()*0.48,289.9)),col)
		else:
			_dashes(arms.clip(q,q-half),arms.clip(q,q+half),col)

func _dashes(a: Vector2,b: Vector2,col: Color,alpha := 0.48):
	var length := a.distance_to(b)
	var d := a.direction_to(b)
	var pos := fmod(time*33,20.0)
	while pos<length:
		g.draw_line(a+d*pos,a+d*minf(pos+8.0,length),Color(col,alpha),1.5,true)
		pos += 20.0

static func _quarry_position(e: Dictionary,now: float) -> Vector2:
	var p: Vector2 = e.pos
	if e.get("air_until",0.0)>now:
		p.y -= sin(PI*(e.air_until-now)/0.48)*22.0
	return p

func enemies(canvas: CanvasItem,state,view: Rect2):
	use(canvas,state)
	sample = false
	for drop:Dictionary in state.loot:
		if view.has_point(drop.source):
			drop.fall.draw(self,time-drop.born)
	if not state.chain.loose.is_empty():
		var point: Vector2 = state.chain.nearest(cent.head)
		var prompt := "接回中" if state.chain.waking_at>=0 else "靠近接回  ·  %d 节"%state.chain.loose.size()
		if point.distance_to(cent.head)<=385 or state.chain.waking_at>=0:
			_label(point-Vector2(0,63),prompt,Color("#9ff4c8"),18)
	for e: Dictionary in state.quarry.values():
		if e.hp<=0 or not view.has_point(e.pos): continue
		var p := _quarry_position(e,time)
		var n: int = e.prey
		var w := (108.0 if n==2 else 98.0)*float(e.get("body_scale",1.0))
		quarry(n,p,e.angle,w,e.walk,e.wind,e)
	finish()

# 与普通虫血条同层，贴身时让出金牙上缘，仍然受洞穴迷雾遮挡。
func health_bars(canvas: CanvasItem,state,view: Rect2):
	var head: Vector2 = state.centipede.head
	for e: Dictionary in state.quarry.values():
		if e.hp<=0 or not view.has_point(e.pos): continue
		var p := _quarry_position(e,state.elapsed)
		var height: float = BAR_HEIGHT[e.prey]
		if e.prey in [1,8,29]:
			var release: float = state.elapsed-float(e.get("hit_at",-1.0))
			var reach := maxf(smoothstep(0.0,0.56,e.wind),1.0-smoothstep(0.04,0.30,release))
			height += reach*36.0
		var bar := p-Vector2(0,height*float(e.get("body_scale",1.0)))
		var close := 1.0-smoothstep(52.0,90.0,absf(bar.x-head.x))
		var overlap := bar.y-head.y
		bar.y -= maxf(0.0,overlap+40.0)*close*(1.0-smoothstep(30.0,84.0,overlap))
		var life := clampf(float(e.hp)/maxf(1.0,e.max_hp),0.0,1.0)
		canvas.draw_rect(Rect2(bar-Vector2(43,4),Vector2(86,8)),Color("#111213"))
		canvas.draw_rect(Rect2(bar-Vector2(41,2),Vector2(82*life,4)),Color("#ffb760"))

func _prize(drop: Dictionary):
	var n: int = drop.n
	var age: float = time-drop.born
	var p: Vector2 = drop.p
	var col := Book.tint(n)
	var u: float = drop.progress
	if not drop.pulled:
		shade(drop.rest,53,19,0.0)
		var rise := smoothstep(0,0.36,age)
		spr("shine",p,95*rise,173*rise,0,0.5,0.54,Color(GOLD,0.58))
	else:
		for i in range(1,drop.path.size()):
			var f: float = float(i)/drop.path.size()
			var last: Vector2 = drop.path[i-1]
			var next: Vector2 = drop.path[i]
			if last.distance_to(next)>0.1:
				spr("amberShot",last.lerp(next,0.5),last.distance_to(next)+19,12*f,last.angle_to_point(next),0.5,0.5,Color(GOLD,f*0.77))
		glow(arms.run.chain.landing(arms.run,n),43,GOLD,0.48+0.34*u)
	glow(p,67,col,0.52)
	var w := (63.0+35.0*smoothstep(0,0.27,age))*(1-0.47*u)
	var angle := lerp_angle(drop.a,-0.53,smoothstep(0,0.40,age))+0.09*sin(5*age)-0.27*u
	spr(Book.symbol(n),p+Vector2(1,4),w*1.08,0,angle,0.5,0.5,Color("#161111"))
	spr(Book.symbol(n),p,w,0,angle)
	glint(off(p,angle,w*0.28),angle,24,GOLD,0.75)

func player_pass(canvas: CanvasItem,state,tendrils: Array,tint: Color):
	hunter(canvas,state,tendrils,tint)
	effects(canvas,state)
	if kit is Chimera:
		# 地刺要靠头部位置来躲。金牙在己方的斩击、光束和合击上方，敌方弹道仍在最前。
		use(canvas,state)
		if kit.live.size()>=7: shade(hero,57,44,yaw,0.85)
		fangs(tendrils)
		finish()

func effects(canvas: CanvasItem,state,light := false):
	use(canvas,state)
	sample = false
	hero = cent.head
	points = PackedVector2Array(cent.segment_positions)
	turns = PackedFloat32Array(cent.segment_angles)
	yaw = cent.facing.angle()
	for door in arms.doors:
		if not light: gate_pair(door)
	for w in arms.wires: silk_wire(w,light)
	for link in arms.links: discharge(link,light)
	for b in arms.bolts: bolt(b,light)
	if not light: brood_events(state)
	for effect in arms.fx:
		var u := sat((time-effect.born)/effect.life)
		var p: Vector2 = effect.p
		var a: float = effect.get("a",0.0)
		var n: int = effect.get("n",0)
		var cold := n==8 and kit.level("A08")>0
		var col := Book.tint(n,cold)
		if effect.kind=="brood":
			if not light: brood_flash(effect,u)
			continue
		if effect.kind=="fire":
			ember(effect,u,light)
			continue
		if effect.kind=="jet":
			wax_jet(effect,u,light)
			continue
		if light:
			match effect.kind:
				"crater":
					var ink := ICE if effect.style=="cold" else (Color("#95d6f9") if effect.style=="anchor" else Color("#ff994d"))
					if effect.style!="cold": glow(p,0.72*effect.r,ink,gate(u,0,0.08,0.17,0.54)*(0.13 if effect.style in ["bell","wall"] else 0.29))
				"strike": glow(p,76,Book.tint(9),strike_power(effect,u)*0.77)
				"molt","flint","burst":
					var stacked: bool=effect.kind=="flint" and n in [18,20,21,22,24,26,27,28,29,30]
					glow(p,47 if effect.kind=="molt" else (16 if stacked else 26),col,(0.23 if stacked else 0.73)*(1.0-u))
			continue
		match effect.kind:
			"crater": spray_blow(effect,u)
			"refract": refraction(effect,u)
			"lock","rebound","pluck","reverse_cut": close_contact(effect,u)
			"flint","burst":
				var key := "fang"
				match n:
					3: key="hook"
					4,9: key="wind"
					6,10: key="prism"
					8: key="ice" if cold else "wax"
				var dim := 137.0 if effect.get("strong",true) else 86.0
				if n in [4,9,10]: dim*=0.48 if n!=9 else 0.39
				if n>10: dim*=0.47 if n in [12,13,14,18,19] else 0.65
				var stacked := n in [18,20,21,22,24,26,27,28,29,30]
				var strength := (0.46 if n==18 else 0.62) if stacked else 1.0
				spr("hit_"+effect.get("style",key)+str(cel(u)),p,dim,dim,a,0.5,0.5,Color(1,1,1,strength))
			"strike": strike_bolt(effect,u)
			"fork": electric(p,effect.to,1.0-u,effect.seed)
			"quarry_cut": quarry_cut(p,a,effect.r,u,n)
			"jaws": clamp_wave(effect,u)
			"ram": ram_surge(effect,u)
			"windup","slice": pressure(effect,u)
			"slash":
				var tip := p.lerp(effect.to,sat(u*2.77))
				var from := p.lerp(tip,u*0.84)
				var edge := Color("#ffb673")
				var width := 6.1*(1-u)
				if from.distance_to(tip)>0.4:
					g.draw_line(from,tip,Color(edge,1-u),width,true)
					g.draw_line(from,tip,Color("#fff8df",1-u),width*0.43,true)
				glint(tip,a,16*(1-u),edge,0.96*(1-u))
			"dash": rush_slip(p,a,u,n)
			"target": landing(p,a,effect.r,u)
			"rend": spr("rend%d"%cel(u),p,125,125 if effect.idx%2 else -125,a)
			"chip":
				spr("broken",p,52.0+69*u,0,a+u*0.9,0.5,0.5,Color(1,1,1,1.0-u))
			"follow":
				for s: float in SIDES:
					var angle := a+s*0.42*(1-2*u)
					spr("tusk",off(p,angle,-34,17*s*(1-u)),47,-s*29,angle,0.09,0.32,Color(1,1,1,1-u))
			"molt","shed":
				var source: Vector2 = arms.origin(n) if effect.kind=="molt" else p
				var rise: bool = effect.kind=="molt"
				var distance := (103.0 if rise else 84.0)*(1.0-(1.0-u)**3)
				for j in (11 if rise else 6):
					var dir := a+j*2.399+u*0.39
					var at := off(source,dir,distance*(0.50+0.19*(j%4)))
					at.y += -u*41.0 if rise else u*u*47.0
					var length := (32.0 if rise else 13.0)*(1.0-u)
					spr("amberShot" if rise else "broken",at,length*1.38,length,dir,0.51,0.51,Color(col,1-u))
				glow(source,71,col,(0.46 if rise else 0.18)*(1.0-u))
			"grow":
				var tip: Vector2 = cent.tail_pos
				glow(tip,62,GOLD,0.55*(1.0-u))
				for s: float in SIDES:
					spr("backplate",off(tip,cent.tail_angle,-u*36,s*u*52),42,37,cent.tail_angle+u*s,0.5,0.5,Color(IVORY,1.0-u))
			"ward":
				glow(p,49,Color("#9ce7e6"),1-u)
				spr("pressure_ward%d"%cel(u),p,181,181,yaw)
			"snap": silk_snap(p,effect.to,u)
	if not light:
		for drop in state.loot: _prize(drop)
	finish()

func enemy_shot(canvas: CanvasItem,p: Vector2,a: float,radius: float,n := 0,bloom := false):
	if n in [8,9,10] and not bloom:
		# 此通道传入屏幕坐标。独立绘制三种弹头，危险的红色弹芯始终位于碰撞中心。
		var old_frame := frame
		var old_canvas := g
		frame=Transform2D.IDENTITY
		g=canvas
		var key := "wax" if n==8 else ("rod" if n==9 else "mirror")
		var d := a if n!=9 else a+0.18*sin(p.x*0.11)
		graft(key,off(p,d,-2.41*radius),d,3.6*radius,1.12 if n!=9 else 1.55,Color("#ff9e7c"))
		if n==9:
			for s: float in SIDES: graft("rod",p,d+PI+s*0.53,2.31*radius,s,Color("#ffa286"))
		frame=old_frame
		g=old_canvas
	canvas.draw_set_transform(p,a)
	var size := Vector2(178,88)*(radius/5.2)
	if n in [8,9,10]: size*=0.58 if not bloom else 0.77
	canvas.draw_texture_rect(crops.spitBloom,Rect2(-size*Vector2(119.0/178,0.5),size),false)
	canvas.draw_set_transform(Vector2.ZERO)

# 使用洞穴的遮挡贴图，给长尾和实际命中点补光。只为远离头灯的动作增加少量射线源。
func light_sources(state,lights: Array):
	var weapon = state.arms
	var suit: Kit = state.kit
	for n in suit.live:
		var index: int = weapon.anchor_index(n)+1
		if index>0 and index<lights.size():
			lights[index].mine_light_bonus = 136.0 if n==suit.focus else 66.0
	for row in state.chain.loose:
		if row.part.organ: lights.append({"position":row.p,"hp":1.0,"mine_light_bonus":-25.0})
	for drop in state.loot:
		lights.append({"position":drop.p,"hp":1.0,"mine_light_bonus":21.0})
	var points := PackedVector2Array()
	var first: Vector2 = state.centipede.head
	for n in [3,5,7]:
		if not n in suit.live: continue
		var pose_data: Dictionary = weapon.casts.get(n,{})
		if pose_data.is_empty() or pose_data.start+pose_data.life<state.elapsed: continue
		if n in [3,5]:
			var target: Vector2 = pose_data.swing.tip if pose_data.has("swing") else pose_data.target
			if n==5 and pose_data.get("double",false) and state.elapsed>pose_data.start+pose_data.stamp:
				target=pose_data.second
			var root: Vector2 = weapon.origin(n)
			if root.distance_to(target)>192: points.append(root.lerp(target,0.57))
			points.append(target)
			if n==5 and pose_data.get("double",false): points.append(pose_data.target)
		elif pose_data.has("wire"):
			points.append(pose_data.wire.b)
	for f in weapon.brood:
		if state.elapsed<f.start: continue
		if f.kind in ["wheel","spore","shade","larva","sand","heel","froth","bubble","guide","lure","brush","stitch","gullet","vomit","leaf","petal"]:
			points.append(f.pos)
		elif f.kind=="magnet":
			for tip in f.positions: points.append(tip)
		elif f.kind=="mortar":
			points.append(f.q)
			points.append(mortar_point(f,state.elapsed-f.start))
	for bolt in weapon.bolts:
		points.append(bolt.p)
	for link in weapon.links:
		points.append(link.one.pos)
		if not link.two.is_empty(): points.append(link.two.pos)
	for effect in weapon.fx:
		if effect.kind in ["fire","crater","strike"]:
			points.append(effect.p)
	for wire in weapon.wires:
		points.append(wire.a)
		points.append(wire.b)
	for i in range(0,weapon.wax.size(),2):
		points.append(weapon.wax[i].p)
	var accepted:=PackedVector2Array()
	for p in points:
		if p.distance_squared_to(first)<280.0*280.0 or p.distance_squared_to(first)>790.0*790.0: continue
		var skip:=false
		for previous in accepted:
			if previous.distance_squared_to(p)<86.0*86.0:
				skip=true
				break
		if skip: continue
		accepted.append(p)
		lights.append({"position":p,"hp":1.0,"mine_light_bonus":16.0})
		if accepted.size()>=5: break


func enemy_cords(canvas: CanvasItem,state,view: Rect2):
	use(canvas,state)
	var mgr=state.enemy_mgr
	var i:=0
	for tether in mgr.tethers:
		if not view.has_point(tether.to) and not view.has_point(tether.from): continue
		var curl:=soft("ward%d"%i,tether.from,tether.to,0.47,1 if i%2 else -1)
		thread(curl,Color("#bf84d4"),1.21,0.30)
		var at:=curl[1+int(fmod(time*22+i*4,12))]
		glow(at,17,Color("#d4a3ff"),0.68)
		i+=1
	i=0
	for drip in mgr.siphon_streams:
		if not view.has_point(drip.to) and not view.has_point(drip.from): continue
		var curl:=soft("siphon%d"%i,drip.from,drip.to,0.52,1 if i%2 else -1)
		thread(curl,Color("#67cc92"),0.87,0.22)
		var v:=1+int(fmod(time*29+i*3,12))
		spr("blueShot",curl[v],36,14,curl[v].angle_to_point(curl[v+1]),0.67,0.5,Color("#b7f877"))
		i+=1
	i=0
	for pin in mgr.specimen_pins:
		if pin.kind!="tether": continue
		var ratio: float = cent.head.distance_to(pin.pos)/maxf(pin.radius,1.0)
		var curl:=soft("spike%d"%i,pin.pos,cent.head,clampf(1-ratio,0.13,0.94),-1,true)
		chain(curl,0.82,false,ratio*0.64)
		i+=1
	finish()


# 扩散光由洞窟的光晕缓冲处理。此处只叠加火舌根部、刃尖和放电触点的小面积亮芯。
func radiance(canvas: CanvasItem,state,gain: float):
	use(canvas,state)
	sample=false
	for effect in arms.fx:
		var p: Vector2=effect.p
		var u := sat((time-effect.born)/effect.life)
		match effect.kind:
			"fire":
				var r := float(effect.get("r",90.0 if effect.boom else 46.0))*0.94
				var tilt := 0.051*cos(u*29+int(effect.get("idx",0)))-0.18
				var k := gate(u,0,0.157,0.521,1)*gain*(0.31 if effect.boom else (0.12 if effect.get("n",0)==8 else 0.53))
				var col := ICE if effect.cold else WAX
				var base := Color("#5693ef" if effect.cold else "#e83a1f")
				spr("shine",p-Vector2(0,r*0.31),r*2.82,r*2.72,tilt,0.5,0.5,Color(base,0.37*k))
				spr("shine",p-Vector2(0,r*0.12),r*2,r*1.22,tilt,0.5,0.5,Color(col,0.41*k))
				spr("shine",p,r*1.92,r*0.72,tilt,0.5,0.5,Color(col,0.44*k))
			"slash":
				var tip := p.lerp(effect.to,sat(u*2.77))
				glow(tip,30,Color("#ffbc76"),(1-u)*gain)
			"strike": glow(p,42,Color("#ccaaff"),strike_power(effect,u)*0.53*gain)
			"flint":
				var cold: bool = effect.n==8 and kit.level("A08")>0
				var stacked: bool=effect.n in [18,20,21,22,24,26,27,28,29,30]
				glow(p,18 if stacked else 26,Book.tint(effect.n,cold),gain*(0.11 if stacked else 0.39)*(1-u))
	for link in arms.links:
		var k := 1-sat((time-link.fire)/0.19)
		for e in [link.one,link.two]:
			if not e.is_empty() and e.hp>0: glow(e.pos,43,Color("#ae9aff"),gain*((0.045 if link.two.is_empty() else 0.36)+0.49*k))
	for b in arms.bolts:
		if b.blade: continue
		spr("shine",b.p,49,27,b.dir.angle(),0.57,0.5,Color("#75efff",0.36*gain))
	finish()

