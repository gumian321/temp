extends RefCounted
## 一次共生攻击。伤害结算和绘制共用起点、末端、挥动时间和命中记录。
## 不持有 run 或 links 的强引用，结算后不会把整局对象留在内存中。
const Forms = preload("res://scripts/reboot/survival/molt_book.gd")
const DURATIONS := [1.13,0.94,1.07,1.24,1.48,1.18,1.25,1.12,1.46,0.97]
const SOUNDS := ["arc","cleave","coil","rock","fireball","pin","blade","pin","jet","laser"]
var kind := 0
var mask := 0
var rank := 0
var surge := false
var source := 0
var born := 0.0
var life := 0.0
var now := 0.0
var phase := 0.0
var start := Vector2.ZERO
var end := Vector2.ZERO
var dir := Vector2.RIGHT
var side := Vector2.DOWN
var tip := Vector2.ZERO
var radius := 0.0
var damage := 0.0
var blocked := 0
var caught := 0
var last_phase := -1.0
var marks := {}
var trails: Array[Dictionary] = []
var tracks: Array[Vector2] = []
var contacts := 0
var history := PackedVector2Array()

func has(j: int) -> bool:
	return bool(mask & (1<<j))

func launch(r, i: int, n: int, bits: int, tier: int, burst: bool, aim: Vector2):
	kind=i
	source=n
	mask=bits
	rank=tier
	surge=burst
	born=r.elapsed
	now=born
	life=DURATIONS[i]
	var arm=r.arms
	start=arm.origin(n)
	tip=start
	dir=start.direction_to(aim)
	if dir.is_zero_approx(): dir=r.centipede.facing
	side=dir.orthogonal()
	var reach := float([314,374,244,436,446,375,392,424,415,505][kind])
	var dist := clampf(start.distance_to(aim),96.0,reach)
	if kind in [2,3,6,7,9]: dist=reach
	end=arm.clip(start,start+dir*dist,6.0)
	radius=(110.0+22.0*tier)*(1.22 if burst else 1.0)
	var boss: int = r.survival.slain if r.survival!=null else 0
	damage=[0.0,102.0,203.0,366.0][tier]*(1.0+0.12*boss)*r.centipede.stats.damage*(1.45 if burst else 1.0)
	for j in 3:
		var p := start.lerp(end,(j+1.0)/3.0)
		if kind==8: p+=side*sin((j+1)*PI/3.0)*98.0
		tracks.append(arm.clip(start,p,4.0))
	r.play_sfx(SOUNDS[i])

func _cross(at: float) -> bool:
	return last_phase<at and phase>=at

func _trace(style: String, a: Vector2, b: Vector2, width: float, duration := 0.26):
	trails.append({"style":style,"a":a,"b":b,"width":width,"born":now,"life":duration})

func _hit(r, links, e: Dictionary, mul: float, origin: Vector2, tag := "", execute := 0.0):
	if not r.arms.live(e): return
	if tag!="":
		if not marks.has(tag): marks[tag]={}
		if e.uid in marks[tag]: return
		marks[tag][e.uid]=true
	var value := damage*mul
	if r.arms.heavy(e):
		value*=1.3 if rank==1 else 1.5
	elif execute>0.0 and e.tier=="fodder" and not e.has("prey") and e.hp<=e.max_hp*execute:
		value=maxf(value,e.hp*10.0)
	var coated:=rank==3 and e.has("carapace")
	links._strike(r,e,value,origin)
	if coated and not e.has("carapace"): links.broken_plate(r,kind)
	contacts+=1
	if e.hp<=0: links.molt_kills+=1

func _gather(r, center: Vector2, span: float, distance: float, span_time: float, freeze := 0.0):
	for e in r.arms.around(center,span):
		if e.has("prey") or r.arms.heavy(e): continue
		var p: Vector2=e.pos
		if freeze>0.0: e.pinned_timer=maxf(e.pinned_timer,freeze)
		if distance>0.0: r.arms.push(e,p.direction_to(center),minf(p.distance_to(center)*0.86,distance),span_time)
		if caught<7: _trace("thread",p,center,1.1,span_time+0.12)
		caught+=1

func _area(r, links, center: Vector2, span: float, mul: float, style := "shock", execute := 0.0):
	_trace(style,center,center,span,0.35)
	for e in r.arms.around(center,span):
		_hit(r,links,e,mul,center,"",execute)

func _lane(r, links, a: Vector2, b: Vector2, width: float, mul: float, tag: String, style := "slash"):
	var point: Vector2=r.arms.clip(a,b)
	_trace(style,a,point,width,0.29)
	for e in r.arms.along(a,point,width):
		_hit(r,links,e,mul,a,tag)

func _leap(r, links, p: Vector2, count: int, span: float, mul: float, style: String, heavy := false):
	var used := {}
	for j in count:
		var best := {}
		var score := INF
		for e in r.arms.around(p,span):
			if used.has(e.uid): continue
			var d := p.distance_squared_to(e.pos)*(0.015 if heavy and r.arms.heavy(e) else 1.0)
			if d<score:
				best=e
				score=d
		if best.is_empty(): break
		used[best.uid]=true
		var q: Vector2=best.pos
		_trace(style,p,q,12.0,0.39)
		if style=="stitch" and not r.arms.heavy(best): best.pinned_timer=maxf(best.pinned_timer,1.6)
		_hit(r,links,best,mul,p)
		p=q

func advance(r, links) -> bool:
	now=r.elapsed
	phase=clampf((now-born)/life,0.0,1.0)
	for j in range(trails.size()-1,-1,-1):
		if now>=trails[j].born+trails[j].life: trails.remove_at(j)
	if phase>last_phase:
		match kind:
			0: _web(r,links)
			1: _shear(r,links)
			2: _parasol(r,links)
			3: _quake(r,links)
			4: _kiln(r,links)
			5: _maw(r,links)
			6: _saw(r,links)
			7: _loom(r,links)
			8: _ink(r,links)
			9: _prism(r,links)
		last_phase=phase
	return phase<1.0 or not trails.is_empty()

# 锤头转过外侧，双梭沿落点张网。网收紧后才结算锤击和分叉雷。
func _web(r, links):
	var u := smoothstep(0.0,0.52,phase)
	tip=r.arms.clip(start,start.lerp(end,u)+side*sin(u*PI)*(120.0+0.30*start.distance_to(end)))
	if rank==3 and phase>0.66:
		tip=end.lerp(start,smoothstep(0.81,1.0,phase))-Vector2(0,107.0*smoothstep(0.66,0.73,phase)*(1.0-smoothstep(0.73,0.79,phase)))
	elif phase>0.70: tip=end.lerp(start,smoothstep(0.70,1.0,phase))
	if has(0) and phase<0.55:
		for e in r.arms.along(history[-1] if history else start,tip,37.0):
			_hit(r,links,e,0.68,tip,"swing")
		history.append(tip)
	if _cross(0.24) and has(1):
		_gather(r,end,radius*1.45,radius*1.2,0.27,0.67)
	if _cross(0.54):
		if has(0): _area(r,links,end,radius,1.78+minf(caught*0.05,0.45))
		if has(1) and not has(0): _area(r,links,end,radius,1.1,"web")
		if has(2): _leap(r,links,end,3+rank*2,216,1.4,"arc",true)
	if _cross(0.79) and rank==3:
		_leap(r,links,end,6 if surge else 3,235.0,1.05,"arc")
		_area(r,links,end,radius*1.18,1.50 if surge else 0.85)

func _shear(r, links):
	tip=start.lerp(end,smoothstep(0.0,0.19,phase))
	var pivot:=start.lerp(end,0.55)
	if has(1):
		tip=tip.lerp(pivot,smoothstep(0.19,0.51,phase))
		if _cross(0.19):
			for e in r.arms.along(start,end,radius*0.62):
				var p: Vector2=e.pos
				_hit(r,links,e,0.82,start)
				if e.hp>0 and not e.has("prey"): r.arms.push(e,p.direction_to(pivot),p.distance_to(pivot)*0.91,0.23)
	else:
		pivot=end
	if _cross(0.48) and has(2):
		_gather(r,pivot,radius,0.0,0.22,1.4)
		_area(r,links,pivot,radius,1.16,"shear")
	if _cross(0.58) and has(0):
		_area(r,links,pivot,radius,2.1,"shear",0.40 if rank==3 else 0.25)
	if _cross(0.75) and rank==3:
		_lane(r,links,r.arms.clip(pivot,pivot-side*radius),pivot+side*radius,radius*0.62,2.2 if surge else 1.22,"cleave")
		_area(r,links,pivot,radius*0.84,1.1,"shear",0.50)
	tip=tip.lerp(start,smoothstep(0.77,1.0,phase))

func _parasol(r, links):
	tip=start.lerp(end,0.58*smoothstep(0.0,0.28,phase))
	if has(2) and phase<=0.70:
		var bullets: Array=r.enemy_mgr.enemy_bullets
		for j in range(bullets.size()-1,-1,-1):
			var p: Vector2=bullets[j].pos
			if tip.distance_to(p)>radius*1.38 or not r.arms.clear_line(tip,p): continue
			bullets.remove_at(j)
			blocked+=1
			_trace("ice",p,p,39.0)
	if _cross(0.27) and has(1):
		for e in r.arms.around(tip,radius*1.34):
			r.arms.slow(e,0.68,2.3)
			if not r.arms.heavy(e): e.pinned_timer=maxf(e.pinned_timer,0.72)
			_hit(r,links,e,1.40,tip)
		_trace("ice",tip,tip,radius*1.34,0.43)
	if _cross(0.58) and has(0):
		for j in range(-3,4):
			var dest:=tip+dir.rotated(j*0.39)*310.0
			_lane(r,links,tip,dest,37.0,1.62+minf(0.70,blocked*0.14),"quill","frost")
	if _cross(0.72):
		if has(2):
			r.centipede.add_temp_shield((3.0+minf(8,blocked*1.5))*float(r.hunt.tide.values.global.shield)*0.01)
			_area(r,links,tip,radius*1.15,0.82+minf(0.8,blocked*0.16),"ice")
		if rank==3:
			_area(r,links,tip,radius*(1.82 if surge else 1.42),1.50+minf(1.2,blocked*0.21),"ice")

func _quake(r, links):
	var count:=3 if rank==3 else (2 if has(0) else 1)
	for j in count:
		var k:=2 if j==count-1 else j
		var at:=0.21+0.255*j
		var point:=tracks[k]
		if phase>at-0.2:
			tip=(start if j==0 else tracks[j-1]).lerp(point,smoothstep(at-0.20,at,phase))
		if _cross(at):
			if has(0): _area(r,links,point,radius*(1.16 if surge else 0.86),1.05)
			if has(2): _lane(r,links,start,point,radius*0.5,0.85,"spine%d"%j,"spine")
			if rank==3 and j==count-1:
				for signum: float in [-1.0,1.0]:
					_lane(r,links,point,point+side*signum*235.0,66,1.1,"crest","spine")
		if has(1) and _cross(at+0.145): _area(r,links,point,radius*1.27,1.14,"drum")

func _kiln(r, links):
	var u:=smoothstep(0.0,0.37,phase)
	tip=start.lerp(end,u)-Vector2(0,115.0*sin(u*PI))
	if has(1):
		for j in 3:
			if _cross(0.11+j*0.115):
				_area(r,links,tracks[j],radius*0.60,0.68,"fire")
				for e in r.arms.around(tracks[j],radius*0.6):
					e.burn_s=maxf(float(e.get("burn_s",0.0)),2.1)
					e.burn_dps=maxf(float(e.get("burn_dps",0.0)),damage*0.25)
	if _cross(0.37) and has(0):
		_area(r,links,end,radius*1.09,1.89,"fire")
	if has(2):
		for j in (5 if rank==3 else 3):
			var pos: Vector2=r.arms.clip(end,end+Vector2.from_angle(float(j)*2.4)*radius*0.81)
			if _cross(0.38): _trace("pod",end,pos,46.0,life*(0.13+0.062*j))
			if _cross(0.51+0.062*j): _area(r,links,pos,radius*0.74,0.98,"spore")
	if rank==3 and _cross(0.84):
		_lane(r,links,end,start,radius*(0.81 if surge else 0.52),1.85,"fuse","ember")

func _maw(r, links):
	tip=end
	if has(1) and _cross(0.13):
		_gather(r,end,radius*1.53,radius*1.27,0.33,0.56)
		_area(r,links,end,radius*1.42,0.7,"sand")
	if _cross(0.47) or (rank==3 and _cross(0.77)):
		if has(0): _area(r,links,end,radius,1.85,"jaw",0.42 if rank==3 else 0.25)
		if has(2):
			var total := 0
			for e in r.arms.around(end,radius*1.20,true):
				if total>=rank+3: break
				_trace("blood",e.pos,r.centipede.head,12.0,0.44)
				_hit(r,links,e,1.26,end)
				total+=1
			var amount:=minf(4,total)*float(r.hunt.tide.values.global.sustain)*0.01
			var extra:=maxf(0.0,r.centipede.hp+amount-r.centipede.max_hp)
			r.centipede.heal(amount)
			if rank==3: r.centipede.add_temp_shield(extra*float(r.hunt.tide.values.global.shield)*0.01)

func _saw(r, links):
	var old:=tip
	var motion:=smoothstep(0.02,0.38,phase)-smoothstep(0.64,0.96,phase)
	tip=r.arms.clip(start,start.lerp(end,motion)+side*sin(motion*PI)*58.0*(1.0 if phase<0.5 else -1.0))
	if has(1) and _cross(0.12):
		_gather(r,end,radius*1.38,radius*1.12,0.31)
		_lane(r,links,r.arms.clip(end,end-side*radius),end+side*radius,55,0.98,"pole","arc")
	if has(0):
		for e in r.arms.along(old,tip,69.0):
			_hit(r,links,e,1.07,tip,"out" if phase<0.5 else "back")
	if has(2) and (_cross(0.32) or _cross(0.73)):
		_area(r,links,tip,radius,1.02,"shear")
	if rank==3 and (_cross(0.43) or _cross(0.55) or (surge and _cross(0.62))):
		_area(r,links,end,radius*0.75,0.87,"shear")

func _loom(r, links):
	tip=start.lerp(end,smoothstep(0,0.28,phase))
	if _cross(0.17) and has(0):
		_leap(r,links,start,3+2*rank,350.0,1.15,"stitch")
	if _cross(0.32) and has(1):
		_lane(r,links,start,end,54.0,1.42,"arrow","bone")
		for j in (3 if rank==3 else 1):
			var hub:=tracks[j if rank==3 else 1]
			for s: float in [-1.0,1.0]:
				_lane(r,links,hub,hub+side*radius*1.3*s,33.0,1.30,"cross","bone")
	if has(2) and (_cross(0.44) or (rank==3 and _cross(0.69))):
		_leap(r,links,tracks[1],3+rank*2,320,1.33,"grub",rank==3)

func _ink(r, links):
	tip=tracks[1]
	if has(2) and _cross(0.08):
		_gather(r,tip,radius*1.56,radius*1.38,0.46,0.79)
	if has(0):
		for j in 3:
			if _cross(0.12+j*0.095):
				_lane(r,links,start if j==0 else tracks[j-1],tracks[j],69.0,1.57,"ink","wash")
				for e in r.arms.around(tracks[j],radius*0.77): r.arms.slow(e,0.54,2.40)
	if has(1):
		for j in 3:
			if _cross(0.32+j*0.16): _area(r,links,tracks[1],radius,0.68,"acid")
	if _cross(0.79) and has(2):
		_area(r,links,tracks[1],radius*1.13,1.51,"fire")
	if rank==3:
		for j in 3:
			if _cross(0.78+0.06*j): _area(r,links,tracks[j],radius*0.82,0.77,"acid")

func _prism(r, links):
	var center:=start.lerp(end,0.51)
	tip=start.lerp(end,smoothstep(0.09,0.50,phase))
	if _cross(0.24) and has(1):
		_lane(r,links,start,end,79.0,1.83,"ram","horn")
	if _cross(0.43) and has(2):
		for j in (3 if rank==3 else 1):
			var axis:=dir.rotated(float(j+1)*PI/4.0 if rank==3 else PI/2)
			var a: Vector2=r.arms.clip(center,center-axis*radius*1.42)
			_lane(r,links,a,center+axis*radius*1.42,49,1.39,"shade%d"%j,"shade")
	if _cross(0.57) and has(0):
		for s: float in [-1.0,1.0]:
			for j in 3:
				var v:=dir.rotated(s*(0.52+j*0.64))
				var p: Vector2=r.arms.clip(center,center+v*300.0)
				_lane(r,links,center,p,32,1.47,"prism","light")
				if rank==3:
					_lane(r,links,p,p+v.rotated(s*1.63)*238.0,32,1.35,"facet","light")
