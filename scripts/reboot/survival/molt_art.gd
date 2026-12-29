extends RefCounted
## 组合共用猎器的关节图集。背甲、图谱和扑击都从同一组铰点长出，缺少的部件不会提前出现。
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const SIDES := [-1.0,1.0]
const BLOOMS := {"shock":Cels.SPARKS,"drum":Cels.ECHO,"web":Cels.WEB,
	"shear":Cels.SLASH,"ice":Cels.SHARDS,"sand":Cels.WAKE,"fire":Cels.FIRE,
	"spore":Cels.VENOM,"jaw":Cels.BITE,"acid":Cels.ACID}
const SOCKET := ["coil","shearAxle","fluted","bellKnee","clampBand","mealCore","fanAxle","bobbin","oilGem","faceted"]

static func body(s, links, carried := 0, preview_scale := 1.0):
	if links.paired():
		for j in links.equipped.size():
			var id: int=links.equipped[j]
			if not links.fragments.has(id): continue
			var side: float=SIDES[j]
			var base: Vector2=s.off(s.hero,s.yaw,-28,16*side)
			var angle: float=s.yaw+side*(0.39+0.04*sin(s.time*3.2))
			s.graft("wingShield",base,angle,49,side*0.78,Color.WHITE.lerp(Forms.COLORS[id],0.35))
			s.hot_tip(s.off(base,angle,23),angle,22,6,Forms.COLORS[id],0.68)
	for i in links.equipped:
		var n: int=links.leaders[i]
		if n and not s.kit.original(n): continue
		var slot: int=s.kit.mount_index(n)
		if slot<0 or slot>=s.points.size() or n==carried: continue
		var p: Vector2=s.points[slot]
		var yaw: float=s.turns[slot]
		var col: Color=Forms.COLORS[i]
		var rank: int=links.ranks[i]
		var age: float=100.0 if s.sample else s.time-links.changed_at[i]
		var lifted:=0.0
		for shot in links.attacks:
			if shot.kind==i: lifted=maxf(lifted,s.gate(shot.phase,0.0,0.18,0.67,1.0))
		var bloom: float=s.gate(age,0.0,0.21,0.35,0.91)
		for other in Forms.TRIOS[i]:
			if other==n or other==carried or not links.levels[other]: continue
			if not (links.masks[i] & (1<<Forms.TRIOS[i].find(other))): continue
			var j: int=s.kit.mount_index(other)
			if j<0 or j>=s.points.size(): continue
			var joint: Vector2=s.points[j]
			for d: float in SIDES:
				var hinge: Vector2=s.off(joint,s.turns[j],-4.0,18*d)
				s.graft("rivetLeaf",hinge,s.turns[j]+d*(2.35+0.42*lifted),17.0+rank*2.2,d*0.85,Color.WHITE.lerp(col,0.41))
				s.hot_tip(hinge,s.turns[j],11.0,3.5,col,0.6+0.35*lifted)
		var size: float=(48.0+rank*8.0)*(1.0+0.32*bloom-0.16*lifted)*preview_scale
		if s.points.size()>7: size*=0.83
		var breeze:=sin(float(s.time)*2.2+i*0.8)
		var a:=yaw+PI+0.046*breeze
		var hub: Vector2=s.off(p,a,4+1.7*breeze)
		s.glow(hub,size*0.69,col,0.18+bloom*0.48)
		form(s,i,links.masks[i],rank,hub,a,size,lifted)
		if bloom>0.0: s.glint(hub,a+age,31.0,col,bloom)

# p 是生物武器的中轴，z 是从后节到刃尖的长度。伸展只改变关节开角，不拉伸贴图。
static func form(s, i: int, mask: int, tier: int, p: Vector2, a: float, z: float, open: float, attack := false):
	var col: Color=Forms.COLORS[i]
	var c0:=bool(mask&1)
	var c1:=bool(mask&2)
	var c2:=bool(mask&4)
	var adult:=tier==3
	var t: float=s.time
	var wind:=sin(2.94*t+i*1.51)
	var tilt:=0.05*wind
	var rear: Vector2=s.off(p,a,-0.26*z)
	var center: Vector2=s.off(p,a,-0.05*z)
	var nose: Vector2=s.off(p,a,0.22*z)
	var shine:=Color.WHITE.lerp(col,0.31)
	s.shade(p,z*0.54,z*0.39,a,0.62)
	if adult:
		for d: float in SIDES:
			s.graft("splitHusk",center,a+d*(2.71+tilt-0.45*open),z*0.56,0.83*d,shine)
	match i:
		0: # 雷狱蛛王，两层蛛足从梭身分开，枝角接到锤头
			for d: float in SIDES:
				if c1:
					for j in 2:
						var pivot: Vector2=s.off(center,a,(0.14-j*0.24)*z,d*z*0.08)
						var ang:=a+d*(1.04+j*0.98+tilt+0.21*open)
						var knee: Vector2=s.off(pivot,ang,z*0.34)
						s.graft("shuttle",pivot,ang,z*0.37,0.8*d)
						s.graft("prong",knee,ang-d*(1.35+0.34*open),z*0.39,d*0.62,shine)
				if c2:
					s.graft("bough",nose,a+d*(1.46+tilt-0.63*open),z*0.50,0.8*d)
					if adult: s.graft("thunderTongue",nose,a+d*(0.91-0.45*open),z*0.55,0.70*d)
			s.graft("hammer" if c0 else "loom",rear,a,z*0.74,1.07)
		1: # 同轴剪，钩针和外钳分两次合口
			if c1: s.graft("anchor",rear,a,z*0.87,0.67)
			for d: float in SIDES:
				var base: Vector2=s.off(center,a,0,d*z*0.065)
				if c2:
					var swivel:=a+d*(1.38-0.78*open+tilt)
					var elbow: Vector2=s.off(base,swivel,z*0.39)
					s.graft("gauntlet",base,swivel,z*0.44,0.72*d)
					s.graft("crush",elbow,a-d*(0.17+0.39*open),z*0.49,d)
				if c0:
					s.graft("shearGrip",base,a+d*(2.56+0.48*open),z*0.42,d)
					s.graft("shearAnvil" if d<0 else "shearKnife",base,a+d*(0.54-0.72*open+tilt),z*0.74,0.68*d)
		2: # 玄甲，伞骨展开再沿脊抽出飞棘
			for d: float in SIDES:
				for j in 3:
					var ang:=a+d*(0.64+j*0.49+tilt+open*(0.24*j-0.43))
					if c1: s.graft("frostVane",rear,ang,z*(0.91-0.10*j),d*0.79)
					if c0:
						s.graft("parasolRib",rear,ang,z*0.67,d*0.64)
						s.graft("springQuill",s.off(rear,ang,z*(0.30+0.18*open)),ang,z*0.48,d*0.72,shine)
				if c2: s.graft("wingShield",rear,a+d*(0.64+tilt+0.53*open),z*0.72,d*0.94)
			if c2: s.graft("bastion",rear,a,z*0.78,1.03)
		3: # 龙足，膝节反折，履爪踩下后鼓槌击膜
			for d: float in SIDES:
				if c0:
					var thigh:=a+d*(2.14+tilt-0.81*open)
					var joint: Vector2=s.off(center,thigh,z*0.51)
					var shin:=a-d*(0.15+0.41*open)
					s.graft("haunch",center,thigh,z*0.54,d)
					s.graft("strut",joint,shin,z*0.60,d)
					s.graft("pursuitTalon",s.off(joint,shin,z*0.50),a+d*(0.35-open),z*0.35,d)
				if c1:
					s.graft("mallet",rear,a+d*(1.29+0.63*wind-0.58*open),z*0.51,0.92*d)
				if c2: s.graft("share",center,a+d*(0.36+tilt-0.26*open),z*0.68,d*0.79)
			if c1: s.graft("drum",rear,a,z*0.62)
		4: # 炮身后坐，膛侧孢囊逐瓣开口
			for d: float in SIDES:
				var seat: Vector2=s.off(center,a,-0.16*z,d*z*0.16)
				if c1:
					s.graft("tallow",seat,a+d*(1.85+tilt+0.32*open),z*0.54,d)
					s.graft("spout",seat,a+d*(0.49+tilt),z*0.63,d)
				if c2:
					s.graft("sac",seat,a+d*(1.11+tilt+0.43*open),z*0.46,d)
					s.graft("seedValve",seat,a+d*(0.93+0.89*open),z*0.53,d)
			if c0:
				s.graft("bore",s.off(rear,a,-z*0.16*open),a,z*0.96,0.86)
				s.graft("recoil",rear,a,z*0.50)
		5: # 砂斗在口腔两侧外翻，髓针从喉部伸出
			if c2: s.graft("stylet",rear,a,z*(0.80+0.19*open),0.69)
			for d: float in SIDES:
				if c1:
					for j in 3:
						s.graft("sandRib",rear,a+d*(1.34+j*0.52+tilt-0.28*open),z*(0.58-0.07*j),d*0.74)
				if c2: s.graft("marrowGlass",rear,a+d*2.23,z*0.42,d)
				if c0:
					var jaw:=a+d*(0.94+tilt-0.76*open)
					s.graft("toothBed",rear,jaw,z*0.92,d)
					s.graft("canine",s.off(rear,jaw,z*0.76),jaw-d*1.12,z*0.49,d)
		6: # 磁极固定在两侧，锯齿与风刃反向转
			if c1:
				for d: float in SIDES:
					var rod:=a+d*(1.47+tilt+0.31*open)
					s.graft("magnetRod",center,rod,z*0.51,d)
					s.graft("redPole" if d>0 else "bluePole",s.off(center,rod,z*0.39),a-0.27*d,z*0.42,d)
			var spin:=t*(9.0 if attack else 1.68)
			if c2:
				for j in 4: s.graft("sickle",center,a+PI*0.50*j-spin,z*0.62,0.71)
			if c0:
				for j in 7: s.graft("sawCrampon",center,a+j*TAU/7.0+spin,z*0.43)
				s.graft("ratchet",s.off(center,a+spin,-z*0.31),a+spin,z*0.62)
		7: # 卵鞘包着弩架，缝针向外伸刺
			for d: float in SIDES:
				if c2:
					s.graft("husk",center,a+d*(2.47-0.45*open+tilt),z*0.65,d)
					s.graft("egg",center,a+d*(2.36-0.31*open+tilt),z*0.46,d)
				if c1:
					var wing:=a+d*(1.34+tilt+0.44*open)
					s.graft("bowarm",center,wing,z*0.78,d*0.81)
					var ear: Vector2=s.off(center,wing,z*0.68)
					s.g.draw_line(ear,rear,Color(col,0.90),maxf(0.9,z*0.011),true)
				if c0:
					s.graft("stitchAwl",s.off(center,a,z*open*0.22,d*0.09*z),a+d*(0.31+tilt),z*0.61,d)
			if c1: s.graft("quarrel",rear,a,z*0.88,0.81)
		8: # 酸囊推动帚毛，灯蛾覆翅扇动
			for d: float in SIDES:
				if c2:
					var wing:=a+d*(1.45+0.33*sin(6.0*t)+0.37*open)
					s.graft("mothMantle",center,wing,z*0.77,d)
					s.graft("huntWing",center,wing-0.46*d,z*0.64,d*0.73)
				if c0:
					s.graft("inkHair",center,a+d*(2.88+tilt-0.49*open),z*0.62,d)
					s.graft("splitBristle",center,a+d*(2.79+tilt-0.54*open),z*0.53,d)
				if c1:
					s.graft("bladder",center,a+d*(0.73+tilt),z*0.48,d)
					s.graft("foamNozzle",center,a+d*(0.67+tilt-0.24*open),z*0.55,d)
			if c2: s.graft("wickShell",rear,a,z*0.78)
		9: # 棱角，镜翼从蜕壳下分层翻起
			for d: float in SIDES:
				if c2: s.graft("effigy",rear,a+d*(2.21+tilt-0.66*open),z*0.64,d)
				if c0:
					for j in 2:
						var swivel:=a+d*(1.06+j*0.75+tilt-0.38*open)
						s.graft("lenswing",center,swivel,z*(0.66-0.12*j),d)
						s.graft("prismCorner",s.off(center,swivel,z*0.36),swivel,z*0.29,d)
				if c1: s.graft("ramFlap",rear,a+d*(0.52+tilt+0.35*open),z*0.64,d)
			if c1: s.graft("ramBlade",rear,a,z*1.01,0.92)
	s.graft(SOCKET[i],s.off(center,a,-0.174*z),a,z*0.35,1.11,shine)
	s.glow(center,z*0.18,col,0.32+0.32*open)
	s.hot_tip(center,a+tilt,z*0.12,z*0.046,col,0.77+open*0.21)
	if adult: s.glint(nose,a+t*0.74,z*0.13,col,0.52+0.27*wind)

static func strikes(s, links):
	for shot in links.attacks:
		var col: Color=Forms.COLORS[shot.kind]
		var u: float=shot.phase
		var a: float=shot.dir.angle()
		var p: Vector2=shot.tip
		var origin: Vector2=s.arms.origin(shot.source)
		var weight:=1.34 if shot.surge else 1.0
		var age: float=s.gate(u,0.00,0.075,0.84,1.0)
		if age>0.01:
			match shot.kind:
				0,1:
					if (shot.kind==0 and shot.has(0)) or (shot.kind==1 and shot.has(1)):
						var pivot:=origin.lerp(p,0.53)+Vector2(0,minf(23,origin.distance_to(p)*0.17))
						s.chain(PackedVector2Array([origin,pivot,p]),0.87*weight,shot.kind==1,age*0.63)
					if shot.kind==0:
						if shot.has(0):
							for j in range(maxi(1,shot.history.size()-6),shot.history.size()):
								s.slip(shot.history[j-1],shot.history[j],33*weight,age*0.46,col,j)
						if shot.has(1):
							var web: float=s.gate(u,0.04,0.24,0.38,0.63)
							for d: float in SIDES:
								var point: Vector2=shot.end+shot.side*shot.radius*d*web
								s.thread(PackedVector2Array([origin,point,shot.end]),col,weight,web,false,web)
								s.graft("shuttle",point,a-d*PI*0.5,42.0*web,d)
				2:
					if shot.has(2) and u<0.73:
						for d: float in SIDES:
							var edge: Vector2=p+shot.side*d*shot.radius*1.03*age
							s.graft("bastion",edge,a+d*1.28,shot.radius*0.68*age,d*0.72)
				4:
					s.slip(shot.start,p,28*weight,0.52*age,col)
				5,8:
					if u<0.68: s.thread(PackedVector2Array([origin,p]),col,weight,age,false,age*0.64)
				6:
					if shot.has(1):
						for d: float in SIDES:
							var magnet: Vector2=shot.end+shot.side*d*shot.radius*age
							s.graft("redPole" if d>0 else "bluePole",magnet,a-d*1.57,55.0*weight*age,d)
							s.electric(magnet,p,0.53*age,int(d))
				7:
					s.thread(PackedVector2Array([origin,p]),col,weight,age,true,age)
		for f in shot.trails: _trail(s,f,col,weight)
		if age<=0.01: continue
		var z: float=shot.radius*0.74*age
		var flex: float=s.gate(u,0.02,0.36,0.63,0.84)
		match shot.kind:
			0:
				a=shot.start.angle_to_point(p)
			1:
				flex=s.gate(u,0.46,0.58,0.60,0.70)+s.gate(u,0.70,0.75,0.80,0.92)
			2: z*=1.11
			3:
				flex=1.0-absf(sin(PI*(u-0.21)/0.255))
				p.y-=51*(1.0-flex)
			4: a+=u*5.0
			5:
				z*=1.37
				flex=s.gate(u,0.29,0.47,0.50,0.62)+s.gate(u,0.63,0.77,0.84,1.0)
			8: a+=0.22*sin(u*9.0)
		if shot.surge: s.glow(p,z,col,0.36)
		form(s,shot.kind,shot.mask,shot.rank,p,a,z,flex,true)

static func bloom(canvas: CanvasItem, style: String, u: float, p: Vector2, dim: Vector2, angle: float, tint: Color):
	# 范围由猎器动作和光晕表达，落点的火星不随伤害半径拉大。
	if style=="shock":
		dim=dim.limit_length(132.0)
	Cels.once(canvas,BLOOMS[style],u,p,dim,angle,tint)

static func _trail(s, f: Dictionary, col: Color, weight: float):
	var u:=clampf((float(s.time)-float(f.born))/f.life,0.0,1.0)
	var fade:=1.0-smoothstep(0.46,1.0,u)
	var a: Vector2=f.a
	var b: Vector2=f.b
	var w: float=f.width
	var yaw:=a.angle_to_point(b)
	var pos:=a.lerp(b,u)
	if BLOOMS.has(f.style):
		var dim:=Vector2(w*2.04,w*1.69)
		if f.style in ["shock","ice","drum","shear","jaw"]: s.glow(a,w*0.76,col,0.32*fade)
		bloom(s.g,f.style,u,a,dim,0.15*sin(f.born*19.0),Color(Color.WHITE.lerp(col,0.24),fade*0.92))
		s.g.draw_set_transform_matrix(s.frame)
		return
	match f.style:
		"thread","stitch","blood":
			s.thread(PackedVector2Array([a,b]),col,0.74*weight,0.58,false,fade*0.89)
			if f.style!="thread": s.graft("stitchAwl" if f.style=="stitch" else "bloodScale",pos,yaw,42*fade)
		"arc":
			s.electric(a,b,weight*fade,int(f.born*17))
			s.glint(b,yaw,24.0*weight,col,fade*0.83)
		"grub":
			s.graft("larva",pos,yaw+sin(18.0*u)*0.25,55.0*weight*fade)
			s.graft("mandible",s.off(pos,yaw,35.0*fade),yaw,26*fade)
		"bone","shade","horn","light","frost","slash","ember":
			var id: String={"bone":"quarrel","shade":"effigy","horn":"ramBlade","light":"prismGate",
				"frost":"rimeShard","slash":"shearKnife","ember":"cinderTrack"}[f.style]
			s.slip(a,b,w*1.27,fade*0.83,col)
			if f.style=="light":
				s.g.draw_line(a,b,Color(col,0.8*fade),3.5*weight,true)
				s.g.draw_line(a,b,Color("#fffeec",0.94*fade),1.2,true)
			var tip:=a.lerp(b,minf(1.0,u*2.1))
			s.graft(id,s.off(tip,yaw,-w*1.08),yaw,w*1.38,0.78,Color(Color.WHITE,fade))
			s.hot_tip(tip,yaw,w*0.72,w*0.13,col,fade)
		"spine","wash":
			var count:=clampi(ceili(a.distance_to(b)/54.0),1,12)
			for j in count:
				var at:=a.lerp(b,(j+0.5)/count)
				var sweep:=yaw+sin(3.7*j)*0.28
				if f.style=="spine":
					s.graft("vertebra",at,sweep-1.53,w*(0.8+0.47*sin(PI*u))*fade,(1.0 if j%2 else -1.0))
				else:
					s.graft("inkWash",at,sweep,1.58*w,1.15,Color(col,0.92*fade))
		"pod":
			var landing:=a.lerp(b,smoothstep(0.0,0.70,u))-Vector2(0,47*sin(PI*minf(1.0,u/0.70)))
			s.graft("egg",landing,yaw+u*3.1,w,0.92)
			s.glow(landing,w*0.62,col,u*0.86)
