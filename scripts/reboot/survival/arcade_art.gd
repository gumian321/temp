extends RefCounted
## 取样战斗中的真实挂点与打击时刻。神经从一节传向下一节，脱离甲壳的猎器保留自己的枢轴。
const Data=preload("res://scripts/reboot/survival/survival_evo_data.gd")
const Molt=preload("res://scripts/reboot/survival/molt_art.gd")
const AdultArt=preload("res://scripts/reboot/survival/adult_art.gd")
const BRACE:=["","pursuitTalon","rivetLeaf","seedValve","prismCorner","wingShield","mandible"]
const FX:=["","jaw","drum","web","shear","shock","ice","web","fire","shock","shock","sand","jaw","drum","ice","shear","spore","sand","spore","shear","shear","sand","acid","shear","shock","fire","ice","acid","fire","web","jaw"]

static func pigment(n: int,gear=null) -> Color:
	if gear!=null and n in gear.adults: return gear.adults[n].tint
	return Data.Book.tint(n).lerp(Data.HUE[Data.MAIN[n]],0.40)

# 同节器官各自计算待机悬挂点。发动时插值回战斗锚点，刀尖与判定轨迹不脱节。
static func rest(s,n: int,index: int,z: float,lift: Vector2,amount: float) -> Vector3:
	var seq: Array=s.kit.at(index)
	var level: int=s.kit.grade[n]
	var a: float=s.turns[index]
	var current:=lift
	var size:=z
	if seq.size()>1:
		var j:=seq.find(n)
		var sway:=sin(2.2*s.time+0.57*index+j*1.65)
		var dir: float=-1.0 if j==1 else 1.0
		var joint:=Vector2()
		var scale:=0.72
		if j==0:
			scale=0.96 if s.points.size()<=4 else 0.72
			joint=Vector2(2.5*sway,3.0*sway+41)
		else:
			joint=Vector2(-7.0+3.0*sway,dir*((78 if s.sample else 61)+6.0*sway))
			if s.points.size()>6: scale*=0.79
		if Data.mask(seq): scale*=0.8
		current=joint.rotated(a)*amount
		size=lerpf(1.0,scale,amount)
	elif level>=5:
		var excess:=minf(0.41,maxf(0,level-6)*0.05)
		size*=1.0+amount*((0.1 if level==5 else 0.21)+excess)
	if s.sample:
		# 整备图的长柄和双侧武器已有自己的悬臂。限制每种器官的待机尺寸，仍用同一套关节动画和抓取坐标。
		if n<=10:
			const FIT:=[0.0,0.52,0.49,0.48,0.46,0.47,0.54,0.42,0.55,0.48,0.41]
			size=minf(FIT[n],size)
			current.y*=0.10
			if seq.size()>1:
				var j:=seq.find(n)
				if j==1: current.x-=0.71*minf(70.0,240.0/s.points.size())
		else:
			current.y=clampf(current.y,-45,45)
			size=minf(0.76,size)
	return Vector3(current.x,current.y,size)

static func nerves(s,state,carried:=0):
	var net=state.evolution.net
	var t: float=s.time
	for i in mini(net.sockets.size(),s.points.size()-1):
		if not net.sockets[i]: continue
		var first: int=s.kit.slots[i]
		var second: int=s.kit.slots[i+1]
		if not first or not second or carried in [first,second]: continue
		var p: Vector2=s.points[i]
		var q: Vector2=s.points[i+1]
		var v: Vector2=p.direction_to(q).orthogonal()
		var col:=pigment(second,s.kit)
		var pulse:=clampf((net.draw_until.get(second,0.0)-t)*3.7,0.0,1.0)
		var drift:=fposmod(t*(2.8 if pulse else 0.93)+i*0.23,1.0)
		var mid:=p.lerp(q,0.5)+v*(6.0+2.4*sin(t*4.5+i))
		var cord:=PackedVector2Array([p,p.lerp(mid,0.47),mid,mid.lerp(q,0.53),q])
		s.thread(cord,col,1.17+pulse*0.44,0.38+0.59*pulse,false,0.94)
		var at:=p.lerp(q,drift)+v*(6.0*sin(drift*PI))
		s.hot_tip(at,p.angle_to_point(q),15.0+13.0*pulse,4.1,col,0.88)
		s.glow(at,12+16*pulse,col,0.28)
	for i in s.points.size():
		var seq: Array=s.kit.at(i)
		if seq.is_empty() or seq.size()==3 or carried in seq: continue
		var n: int=seq[0]
		var lv: int=s.kit.grade[n]
		if lv<5 or Data.mask(seq) and seq.size()>=2: continue
		var p: Vector2=s.points[i]
		var a: float=s.turns[i]
		var col:=pigment(n)
		var amp: float=clampf((net.draw_until.get(n,0.0)-t)*3.7,0.0,1.0)
		var growth:=minf(1.4,1.0+0.047*maxi(0,lv-6))
		var wing:=growth*((18.0 if lv==5 else 24.0)+6.0*seq.size())
		for side: float in [-1.0,1.0]:
			var kind: int=Data.MAIN[seq[1 if side<0 and seq.size()>1 else -1]]
			var tilt:=a+side*(1.91+0.23*amp+0.13*sin(t*2.55+side*0.47+i))
			var socket: Vector2=s.off(p,a,0,10*side)
			s.graft("strut",socket,tilt,wing*0.85,side*0.87)
			var q: Vector2=s.off(socket,tilt,wing*0.78)
			s.graft(BRACE[kind],q,tilt-side*(0.63-0.53*amp),wing*0.86,side*0.83)
			s.hot_tip(q,tilt,11+9*amp,4.6,col,0.72)
			if seq.size()>=2 and seq[1] in s.drawn:
				var other: int=seq[1]
				if other in s.drawn:
					var end: Vector2=s.drawn[other].float
					if q.distance_to(end)<84: s.slip(q,end,7,0.55,col)
		if seq.size()>=2:
			s.graft("fluted",s.off(p,a,-18),a,37.0*growth)
			s.graft("faceted",s.off(p,a,-9),a,20.0*growth,1.0,Color.WHITE.lerp(col,0.56))
		s.glow(p,23.0+amp*21,col,0.15+amp*0.14)

static func ground(s,state,view: Rect2):
	var t: float=s.time
	var zone:=view.grow(144)
	for f in state.arms.residues:
		if not zone.has_point(f.p): continue
		var col:=pigment(f.n,s.kit)
		var fade:=smoothstep(0.0,0.19,t-f.born)*smoothstep(0.0,0.48,f.until-t)
		var phase: float=f.born*1.77+f.n
		var span: float=f.r*1.92
		s.spr("g_scum",f.p,span,span*0.84,phase,0.5,0.5,Color(col,0.64*fade))
		if s.kit.original(f.n) and f.n in [8,16,22,27,28]:
			for j in 2:
				var angle:=phase+j*2.5
				var bump:=fposmod(t*1.4+j*0.45+phase,1.0)
				var spot: Vector2=s.off(f.p,angle,span*0.24)
				s.spr("g_bladder",spot,span*0.18*bump,span*0.12*bump,angle,0.5,0.5,Color(col.lightened(0.42),fade*(1.0-bump*bump)))
		if t-f.zap<0.21: s.glow(f.p,span*0.60,Data.HUE[Data.RAY],0.62*fade)
	for m in state.arms.motors:
		if m.style!="drain" or not zone.has_point(m.p): continue
		var col:=pigment(m.n,s.kit)
		var phase: float=t-m.start
		var fade:=smoothstep(0.0,0.17,phase)*smoothstep(0.0,0.37,m.until-t)
		for j in 4:
			var a:=phase*2.64+j*1.57
			var q: Vector2=s.off(m.p,a,m.r*0.58)
			s.spr("rake%d"%(j+2),q,m.r*1.18,m.r*0.37,a+1.74,0.5,0.5,Color(col,0.53*fade))
		s.shade(m.p,m.r*0.63,m.r*0.39,phase*0.32,0.87*fade)

static func _organ(s,n: int,p: Vector2,a: float,size: float,open: float):
	var i:=Data.Forms.group_of(n)
	var bit: int=1<<Data.Forms.TRIOS[i].find(n)
	Molt.form(s,i,bit,1,p,a,size,open,true)

static func attacks(s,state):
	var t: float=s.time
	var arms=state.arms
	var evo=state.evolution
	for shot in arms.strokes.values(): AdultArt.traces(s,shot)
	for path in evo.net.traces:
		var v:=clampf((t-path.born)/0.29,0,1)
		var col:=pigment(path.n,s.kit)
		var p: Vector2=path.p
		var q: Vector2=path.q
		var pos:=p.lerp(q,1.0-(1.0-v)**3)
		var cut:=p.lerp(q,maxf(0.0,1.0-(1.0-v)**3-0.38))
		s.slip(cut,pos,16.5,0.71*(1.0-v),col,path.n)
		s.hot_tip(pos,p.angle_to_point(q),27,6,col,1.0-v)
	var busy: float=clampf((arms.bloom.size()-12.0)/37.0,0.0,1.0)
	var density:=1.0-0.52*busy
	for f in arms.bloom:
		var u:=clampf((t-f.born)/f.life,0.0,1.0)
		var fade:=1.0-smoothstep(0.45,1.0,u)
		var p: Vector2=f.p
		var q: Vector2=f.q
		var a:=p.angle_to_point(q)
		var adult=state.forge.adults.get(f.n)
		var col: Color=adult.tint if adult else pigment(f.n)
		var wide: float=f.size
		if adult and f.kind in [0,1,2]:
			AdultArt.echo(s,adult,f,u,fade*density)
			continue
		match f.kind:
			0:
				var point:=p.lerp(q,smoothstep(0.0,0.58,u))
				var span:=clampf(wide*0.74,36.0,125.0)*(0.57+0.43*sin(PI*u))*fade
				if span>7: _organ(s,f.n,point,a,span,sin(PI*u))
			1:
				var style: String=FX[f.n]
				var w:=minf(wide,217.0)
				Molt.bloom(s.g,style,u,p,Vector2(w*1.94,w*1.58),sin(f.born*8.0),Color(Color.WHITE.lerp(col,0.34),density*fade*0.66))
			2:
				if f.n in [9,24] and busy<0.66:
					s.electric(p,q,fade*0.52,f.n)
				else:
					s.slip(p,q,clampf(wide*0.92,10,65),fade*density*0.82,col,f.n)
				s.facet(p.lerp(q,1.0-(1-u)**2),a,28,6,col,fade*density)
			3:
				s.spr("pressure_ward%d"%s.cel(u),p,146,146,a,0.5,0.5,Color(col,fade))
	for m in arms.motors:
		var age: float=t-m.start
		var pivot: Vector2=m.p
		var a: float=m.angle
		var amp:=smoothstep(0.0,0.11,age)*smoothstep(0.0,0.21,m.until-t)
		var n: int=m.n
		if n in state.forge.adults:
			AdultArt.satellite(s,state.forge.adults[n],m,age,amp)
			continue
		match m.style:
			"orbit","saw","leaf":
				var spin: float=age*(15.0 if m.style=="saw" else 9.5)
				if n==5:
					s.slip(arms.origin(n),pivot,8,0.65,pigment(n))
				_organ(s,n,pivot,a+spin,65.0*amp,0.86)
			"pole":
				var v:=Vector2.from_angle(a+age*3.0)*float(m.r)
				for d: float in [-1.0,1.0]:
					s.graft("redPole" if d>0 else "bluePole",pivot+v*d,v.angle()-d*1.57,51.0*amp,d)
			"drain","ghost","spore","rain","gnash","clamp":
				if m.style=="rain": pivot.y-=maxf(0.0,m.due-t)*459.0
				var z:=72.0 if m.style!="gnash" else minf(180,float(m.r))
				var open: float=0.36+0.31*sin(age*7.0+float(m.n))
				if amp>0.09: _organ(s,n,pivot,a+open*0.38,z*amp,open)
