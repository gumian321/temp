extends "res://scripts/reboot/survival/molt_attack.gd"
## 每个成体只有一个动作时钟、一个出招收据。秘传沿用十条判定轨迹，六类自由器官
## 以同一时钟驱动各自的关节和碰撞。命中不再进入任何材料的觉醒或霸主分支。
const Body = preload("res://scripts/reboot/survival/adult_weapon.gd")
const Data = Body.Data
const SPAN := [1.13,0.94,1.07,1.24,1.48,1.18,1.25,1.12,1.46,0.97,0.91,0.81,1.05,0.86,1.08,0.95]
const PEAK := [0.54,0.58,0.27,0.21,0.37,0.47,0.38,0.32,0.32,0.24,0.38,0.44,0.49,0.35,0.42,0.47]
const POWER := [1.40,1.58,1.91,1.23,1.44,1.70,1.83,1.62,1.48,1.85,2.02,2.30,1.86,2.20,2.08,2.16]
var body: Body
var ctx: Dictionary
var axis:=0.0
var connected:=false
var impact:=false

func begin(r,weapon: Body,aim: Vector2,manual: bool,pace: float):
	body=weapon
	var a=r.arms
	kind=body.kind
	source=body.root
	surge=manual
	ctx=a.act(source,manual)
	ctx.adult=true
	ctx.damage_scale=body.damage_scale
	if body.secret>=0:
		super.launch(r,kind,source,7,3,surge,aim)
	else:
		born=r.elapsed
		now=born
		start=a.origin(source)
		dir=start.direction_to(aim)
		if dir.is_zero_approx(): dir=Vector2.from_angle(a.heading(source))
		side=dir.orthogonal()
		var limit:=body.reach*(1.19 if surge else 1.0)
		var distance:=clampf(start.distance_to(aim),62.0,limit) if kind in [Body.POD,Body.EEL] else limit
		end=a.clip(start,start+dir*distance,5.0)
		tip=start
		radius=float([104,77,160,44,157,154][kind-Body.HARPOON])*(1.34 if surge else 1.0)
		r.play_sfx(Body.SOUNDS[kind])
	axis=dir.angle()
	life=SPAN[kind]*(1.04 if surge else clampf(pace,0.58,0.93))
	radius*=body.size
	# 伤害保留三份投入的等级、调参和无限过载，不借用某个原件的攻击倍率。
	damage=POWER[kind]*(2.10 if surge else 1.0)*(1.0+0.052*r.survival.slain)
	if kind==Body.SCYTHE:
		tip=a.clip(start,start+dir.rotated(-1.53)*start.distance_to(end))

func advance(r,links) -> bool:
	var before:=last_phase
	if body.secret>=0:
		super.advance(r,links)
		# 灯蛾按弧形墨迹实际经过的三个点飞掠。镜角在穿刺命中时已经抵达终点。
		if kind==Body.MOTH:
			var u:=clampf((phase-0.025)/0.095,0.0,3.0)
			var i:=mini(2,int(u))
			tip=(start if i==0 else tracks[i-1]).lerp(tracks[i],u-i)
		if kind==Body.MIRROR: tip=start.lerp(end,smoothstep(0.09,0.24,phase))
	else:
		now=r.elapsed
		phase=clampf((now-born)/life,0.0,1.0)
		for j in range(trails.size()-1,-1,-1):
			if now>=trails[j].born+trails[j].life: trails.remove_at(j)
		if phase>last_phase:
			match kind:
				Body.HARPOON: _anchor(r,links)
				Body.SCYTHE: _reap(r,links)
				Body.POD: _flower(r,links)
				Body.LANCE: _drill(r,links)
				Body.SHIELD: _wall(r,links)
				Body.EEL: _bite(r,links)
			last_phase=phase
	if not impact and before<PEAK[kind] and phase>=PEAK[kind]:
		impact=true
		if surge:
			r.arms.domain(source,body.secret,end,true)
			r.shake(0.45)
			r.trigger_hitstop(0.035)
		if body.excess>=2:
			var hits:=body.excess/2
			var at:=tip if kind in [Body.SCYTHE,Body.DRAGON,Body.WHEEL,Body.SHIELD] else end
			for j in mini(Data.EXTRA_LIMIT,hits):
				r.arms.defer_projection(source,at,0.64+0.09*maxi(0,hits-Data.EXTRA_LIMIT),0.06*(1+j),Data.IDLE)
	return phase<1.0 or not trails.is_empty()

func _hit(r,links,e: Dictionary,mul: float,origin: Vector2,tag:="",execute:=0.0):
	var a=r.arms
	if not a.live(e): return
	if not tag.is_empty():
		if not marks.has(tag): marks[tag]={}
		if e.uid in marks[tag]: return
		marks[tag][e.uid]=true
	var factor:=damage*mul
	if a.heavy(e):
		factor*=1.47
	elif execute>0.0 and e.tier=="fodder" and not e.has("prey") and e.hp<=e.max_hp*execute:
		factor=maxf(factor,e.hp*0.30)
	var coated:=e.has("carapace")
	ctx.impact_pos=origin
	a.hit(e,ctx,factor)
	if coated and not e.has("carapace"): links.hot_hits+=1
	links.hits+=1
	contacts+=1
	if e.hp<=0: links.molt_kills+=1
	if body.secret<0 and not marks.has(e.uid):
		marks[e.uid]=true
		match body.nerve:
			Data.PULL:
				if kind!=Body.HARPOON: a.push(e,Vector2(e.pos).direction_to(origin),minf(90.0,origin.distance_to(e.pos)*0.67),0.16)
			Data.EDGE:
				e.armor_shred=maxf(e.get("armor_shred",0.0),1.6)
				e.armored=false
			Data.FIELD:
				e.burn_s=maxf(e.get("burn_s",0.0),1.8)
				e.burn_dps=maxf(e.get("burn_dps",0.0),42.0*body.strength)
			Data.RAY:
				if not connected:
					connected=true
					_leap(r,links,e.pos,5 if surge else 2,237,0.72,"arc",true)
			Data.WARD: a.slow(e,0.68,1.25)
			Data.LIFE:
				if not connected:
					connected=true
					_siphon(r,e.pos,3.0 if surge else 1.0)

func _siphon(r,p: Vector2,amount: float):
	_trace("blood",p,r.centipede.head,13.0,0.38)
	r.centipede.heal(amount*r.hunt.tide.values.global.sustain*0.01)

# 两程独立扫掠。伸出的倒刺在回程拉拽，转折帧也保留远端的判定。
func _anchor(r,links):
	var old:=tip
	tip=start.lerp(end,smoothstep(0.12,0.38,phase)-smoothstep(0.49,0.89,phase))
	if phase>0.12 and last_phase<0.38:
		for e in r.arms.along(old,end if phase>=0.38 else tip,radius*0.67):
			_hit(r,links,e,1.52,tip,"pierce")
	if _cross(0.38):
		_gather(r,end,radius*1.85,radius*1.2,0.19,0.22)
		_area(r,links,end,radius*1.65,1.65,"web")
	if phase>0.49 and last_phase<0.89:
		for e in r.arms.along(end if last_phase<=0.49 else old,tip,radius):
			if marks.get("tow",{}).has(e.uid): continue
			_hit(r,links,e,2.4,tip,"tow")
			var at: Vector2=e.pos
			r.arms.push(e,at.direction_to(start),at.distance_to(start)*0.65,0.22)
	if _cross(0.91): _area(r,links,start,radius*1.87,2.0 if surge else 1.20,"shear")

# 以弧度细分而不是用每帧两端连一条弦。低帧率下仍能扫到刃尖外缘的目标。
func _reap(r,links):
	var span:=start.distance_to(end)
	var front:=smoothstep(0.20,0.62,phase)
	var back:=smoothstep(0.63,0.89,phase) if surge else 0.0
	if _cross(0.20): history.append(tip)
	for rev in (2 if surge else 1):
		var u:=back if rev else front
		var prev:=smoothstep(0.63,0.89,last_phase) if rev else smoothstep(0.20,0.62,last_phase)
		if u<=prev: continue
		var count:=ceili((u-prev)*17.0)
		for j in count:
			var angle:=lerpf(-1.53,1.53,lerpf(prev,u,(j+1.0)/count))*(-1.0 if rev else 1.0)
			var v:=dir.rotated(angle)
			tip=r.arms.clip(start,start+v*span)
			history.append(tip)
			for e in r.arms.along(start,tip,radius*0.85):
				_hit(r,links,e,2.87 if rev else 2.6,tip,"back" if rev else "cut",0.22 if rev else 0.0)
	if _cross(0.44): _lane(r,links,start,end,radius,1.35,"wake","slash")
	if _cross(0.63): _area(r,links,start,radius*1.82,1.26,"shear")

func _flower(r,links):
	var fly:=smoothstep(0.18,0.49,phase)
	tip=start.lerp(end,fly)-Vector2(0,105*sin(PI*fly))
	if _cross(0.49):
		_area(r,links,end,radius,2.52,"fire")
		r.arms.residue(source,end,radius*0.69,1.6,0.68)
	for j in (7 if surge else 4):
		var q: Vector2=r.arms.clip(end,end+dir.rotated(j*2.4)*radius*(0.61+0.15*(j%3)))
		if _cross(0.49): _trace("pod",end,q,35,life*(0.13+0.044*j))
		if _cross(0.62+0.044*j): _area(r,links,q,radius*0.71,1.18,"spore")

func _drill(r,links):
	tip=start.lerp(end,smoothstep(0.28,0.35,phase))
	for j in (5 if surge else 3):
		if _cross(0.35+0.088*j):
			_lane(r,links,start,end,radius*(1.0+j*0.13),1.31,"drill%d"%j,"light")
	if _cross(0.57):
		for s: float in [-1.0,1.0]:
			var pivot:=start.lerp(end,0.42)
			_lane(r,links,pivot,pivot+dir.rotated(s*0.51)*328,radius,1.28,"fork","light")
		_area(r,links,end,radius*2.93,1.68,"shock")

func _wall(r,links):
	tip=start.lerp(end,smoothstep(0.13,0.59,phase))
	if phase<=0.70:
		var bullets: Array=r.enemy_mgr.enemy_bullets
		for j in range(bullets.size()-1,-1,-1):
			if bullets[j].get("piercing",false) or tip.distance_squared_to(bullets[j].pos)>radius*radius: continue
			if not r.arms.clear_line(tip,bullets[j].pos): continue
			bullets.remove_at(j)
			blocked+=1
	if _cross(0.42):
		for e in r.arms.along(start,end,radius*0.86):
			_hit(r,links,e,2.27,tip,"slam")
			r.arms.push(e,dir,118.0,0.17)
	if _cross(0.61):
		for j in range(-3,4):
			_lane(r,links,tip,tip+dir.rotated(0.36*j)*244,36,1.27,"ice","frost")
		_area(r,links,tip,radius*1.42,1.84+minf(1.32,blocked*0.21),"ice")
		if blocked:
			r.evolution.charge(r,mini(54,blocked*9))
			r.evolution.net.block(r,source,tip)

func _bite(r,links):
	var extension:=smoothstep(0.12,0.45,phase)-smoothstep(0.73,1.0,phase)
	tip=r.arms.clip(start,start.lerp(end,extension)+side*sin(extension*PI)*49.0)
	if _cross(0.26): _gather(r,end,radius*1.4,radius*0.87,0.16,0.34)
	if _cross(0.47) or (surge and _cross(0.72)):
		var old:=contacts
		_area(r,links,end,radius,3.38,"jaw",0.32)
		if contacts>old: _siphon(r,end,minf(4.0,(contacts-old)*0.8))
	if _cross(0.78): _lane(r,links,end,start,radius*0.47,1.72,"swallow","bone")
