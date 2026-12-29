extends RefCounted
## 体节的身份与它当前排在第几节分开。负号是卸下武器的空甲，正号是对应猎器。
## 运动、碰撞、绘制、散热、断落都使用 centipede.segments 里同一份实体。
const Book = preload("res://scripts/reboot/hunt/hunt_data.gd")
const Kit = preload("res://scripts/reboot/hunt/hunt_kit.gd")
const PICKUP_DELAY := 0.85
const PICKUP_RADIUS := 132.0
var pieces := {}
var loose: Array[Dictionary] = []
var root := 0
var severed_at := -10.0
var waking_at := -1.0
var rejoined_at := -10.0
var growth_at := -10.0
var saved_focus := 0
var cuts := 0
var pickups := 0
var maximum := 0

func _piece(key: int) -> Dictionary:
	if not pieces.has(key):
		pieces[key] = {"id":"graft_%d"%key, "family":"plate%d"%key, "level":1, "evolved":"",
			"organ":maxi(key,0), "link":key, "cooldown":0.0, "pulse":0.0, "overheat":0.0}
	return pieces[key]

func index_of(cent, n: int) -> int:
	if n<=0 or not pieces.has(n): return -1
	return cent.mounted_index(pieces[n])

# 反向撞钟会重写足迹，窄道倒车会消耗足迹。为尚未接上的体节也留空位，
# 顺着最后一截的切线延伸，前方碰壁时沿墙转向。运动器和断节共用这条路径。
func reserve(cent, count: int):
	var history: Array = cent.history
	var need: float = (count+2)*cent.body_spacing
	if history.size()>ceili(need/3.5)+12: return
	var end: Vector2 = cent.head
	var tangent: Vector2 = -cent.facing
	for point: Vector2 in history:
		var length := end.distance_to(point)
		if length<0.001: continue
		need-=length
		if need<=0.0: return
		tangent=end.direction_to(point)
		end=point
	while need>0:
		var width: float = cent.body_spacing
		var goal := end+tangent*width
		if not cent.terrain.clear_segment(end,goal,27):
			var found := false
			for i in range(1,17):
				for s: float in [-1.0,1.0]:
					var d := tangent.rotated(s*i*PI/16)
					if cent.terrain.clear_segment(end,end+d*width,27):
						tangent=d
						goal=end+tangent*width
						found=true
						break
				if found: break
			if not found: return
		for j in range(1,16): history.append(end.lerp(goal,j/15.0))
		need-=width
		end=goal

# 岩壁前瞬间掉头可能把一小段足迹折回原点。保留折返前的身体，
# 后段从最后一个分得开的关节重新沿岩壁找位置，防止停下后多节一直挤在一点。
func unfold(cent, count: int) -> bool:
	reserve(cent,count)
	var last: Vector2=cent.head
	for i in count:
		var next: Vector2=cent.path_sample((i+1)*cent.body_spacing).point
		if last.distance_to(next)<22 or cent.terrain.wall_blocked(next,25):
			var from: Vector2=cent.head
			var remain: float=i*cent.body_spacing
			var index:=0
			for p: Vector2 in cent.history:
				var width:=from.distance_to(p)
				if width>remain: break
				remain-=width
				from=p
				index+=1
			cent.history.resize(maxi(index,1))
			if from.distance_to(last)>0.01: cent.history.append(last)
			reserve(cent,count)
			return true
		last=next
	return false

func landing(r, n: int) -> Vector2:
	var cent = r.centipede
	if r.survival!=null and r.survival.arcade:
		# 同款缴获会直接强化原器官，飞向它所在的甲节。已收进背包的也不会自动装回。
		var mounted: int = r.kit.mount_index(n)
		if mounted>=0 and mounted<cent.segment_count(): return cent.segment_positions[mounted]
		if r.kit.in_bag(n): return cent.head
	if not r.kit.can_fit(n): return cent.head
	var index: int = r.kit.free_socket(n)
	if index<cent.segment_count(): return cent.segment_positions[index]
	reserve(cent,index+1)
	return cent.path_sample((index+1)*cent.body_spacing).point

func fit(r, show_growth := false):
	var cent = r.centipede
	var was: int = cent.segments.size()
	var kit: Kit = r.kit
	var count := kit.connected()
	cent.segments.clear()
	for i in count:
		var n := kit.slots[i]
		cent.segments.append(_piece(n if n else -kit.worn[i]))
	cent.refresh_segment_poses()
	maximum = maxi(maximum,count)
	# 沿洞壁上的旧足迹向尾部延伸，绝不把整条蜈蚣拉直或重置头部速度。
	if count>was:
		unfold(cent,count)
		var trail: Array = cent.motion.cave_trail(cent)
		for i in range(was,count):
			var a := Vector2(trail[i].direction).angle()
			var previous: Vector2 = cent.head if i==0 else cent.motion.centers[i-1]
			cent.motion.centers[i] = cent.ground_position(previous,trail[i].point,27)
			cent.motion.spine[i] = a
			cent.motion.route[i] = a
			cent.motion.orientations[i] = a
			cent.segments[i].pulse = 1.0
		cent.refresh_segment_poses()
		if show_growth:
			growth_at = r.elapsed
			r.arms.flash("grow",cent.tail_pos,0.74)
	if r.arms.cent != null:
		# 体节增减不计入行程，不白送铺蜡、布丝或摆锤。
		r.arms.sync_mounts()
		if r.evolution!=null: r.evolution.refresh(r)

func split(r, n: int):
	if not loose.is_empty(): return
	var cent = r.centipede
	var start := index_of(cent,n)
	if start<0: return
	root = n
	severed_at = r.elapsed
	cuts += 1
	waking_at = -1.0
	r.kit.cut = start
	# 断开的节保留原有顺序，重接前不能把武器搬进或搬出它们。
	for i in range(start,cent.segments.size()):
		var part: Dictionary = cent.segments[i]
		var id: int = part.organ
		var a: float = cent.segment_angles[i]
		var p: Vector2 = cent.segment_positions[i]
		var dir := Vector2.from_angle(a)
		var recoil := dir.orthogonal()*(-1.0 if n%2 else 1.0)*67.0-dir*36.0
		loose.append({"part":part,"p":p,"a":a,"from":p,"to":cent.ground_position(p,p+recoil,27),
			"manual":r.arms.left(id) if id else 0.0,"auto":maxf(0,r.arms.auto.get(id,0.0)-r.elapsed) if id else 0.0,
			"nav":{}})
		if id:
			r.kit.adrift.append(id)
			r.arms.unequip(id)
	r.kit.refresh()
	fit(r)
	r.arms.flash("shed",loose.front().p,0.65,{"n":n,"a":loose.front().a})
	r.announce("%s断开  ·  绕回亮起的断节就能接回"%Book.name_of(n),3.6)
	r.trigger_hitstop(0.062)
	r.play_sfx("rock")

func nearest(head: Vector2) -> Vector2:
	var best := INF
	var found := Vector2.INF
	for row in loose:
		var dist := head.distance_squared_to(row.p)
		if dist<best:
			found = row.p
			best = dist
	return found

func join(r, collected: bool):
	if loose.is_empty(): return
	var n := root
	var size := loose.size()
	if collected:
		pickups += 1
		r.kit.durability[n] = 3
		r.kit.broken.erase(n)
		if r.kit.broken.is_empty(): r.kit.due = 0
	for row in loose:
		var id: int = row.part.organ
		if id:
			r.arms.ready[id] = r.elapsed+row.manual
			r.arms.auto[id] = r.elapsed+row.auto
		row.part.overheat = 0.0
		row.part.pulse = 1.0
	loose.clear()
	r.kit.adrift.clear()
	r.kit.cut = -1
	r.kit.refresh()
	if r.kit.focus==0 and saved_focus in r.kit.live: r.kit.focus=saved_focus
	root = 0
	waking_at = -1.0
	rejoined_at = r.elapsed
	fit(r)
	r.no_wear_until = r.elapsed+4.5
	r.centipede.invuln_timer = maxf(r.centipede.invuln_timer,0.90)
	r.arms.flash("molt",r.arms.origin(n),0.62,{"n":n})
	r.announce("接回 %d 节  ·  %s恢复了"%[size,Book.name_of(n)],2.6)
	r.play_sfx("chest")

func step(r, dt: float):
	if loose.is_empty(): return
	var age: float = r.elapsed-severed_at
	if age<PICKUP_DELAY:
		for row in loose:
			row.p = Vector2(row.from).lerp(row.to,1.0-(1.0-clampf(age/0.30,0,1))**3)
		return
	var cent = r.centipede
	if cent.is_coiling() or cent.is_dashing() or not r.arms.rush.is_empty(): return
	var prefix: int = r.kit.connected()
	if waking_at<0:
		for row in loose:
			if cent.head.distance_to(row.p)<=PICKUP_RADIUS and r.cave.clear_segment(cent.head,row.p,12):
				waking_at=r.elapsed
				unfold(cent,prefix+loose.size())
				r.play_sfx("gem")
				break
		if waking_at<0: return
	var joined := true
	reserve(cent,prefix+loose.size())
	# 断节飞回期间仍能掉头。先疏开这段时间新形成的折返，等关节沿轨迹分开再接合。
	var prev: Vector2 = cent.head
	for i in prefix:
		var p: Vector2 = cent.segment_positions[i]
		if prev.distance_squared_to(p)<22.0**2:
			# 反向撞钟后，轨迹已分开时长尾的实体仍可能在赶向目标关节。
			# 留给运动器追上去的时间，不能只凭轨迹判定已经可以接回。
			unfold(cent,prefix+loose.size())
			joined=false
			break
		prev=p
	var leader: Vector2 = cent.tail_pos if prefix else cent.head
	for i in loose.size():
		var row := loose[i]
		var local: float = r.elapsed-waking_at-i*0.085
		if local<=0:
			joined = false
			continue
		var distance: float = (prefix+i+1)*cent.body_spacing
		var goal: Dictionary = cent.path_sample(distance)
		var p: Vector2 = row.p
		var aim: Vector2 = goal.point
		var dist := p.distance_to(aim)
		var step := p.distance_to(aim)
		var d := p.direction_to(aim)
		if dist>5.0 and not r.cave.clear_segment(p,aim,24):
			# 优先沿头部已经走过的通路绕过拐角，避免每节都独立寻路时被岩角挡住。
			var waypoint := Vector2.INF
			var stop := mini(cent.history.size()-1,ceili((distance+dist*2.0+400.0)/3.5))
			var center := mini(stop,roundi(distance/4.0))
			for offset in range(0,maxi(center,stop-center)+1,9):
				for index: int in [center+offset,center-offset]:
					if index<0 or index>stop: continue
					var point: Vector2 = cent.history[index]
					if p.distance_to(point)>14.0 and r.cave.clear_segment(p,point,24):
						waypoint=point
						break
				if waypoint.is_finite(): break
			if waypoint.is_finite():
				d=p.direction_to(waypoint)
				step=p.distance_to(waypoint)
			else:
				d=r.cave.direction(p,aim,24,row.nav)
				if d.is_zero_approx() and row.nav.get("cave_no_route",false):
					# 反向撞钟改写足迹，回收物又可能停在导航格外的凹角。
					# 沿断开时的关节原位退回开阔处，每一段仍按真实半径验墙。
					var from_index: int=row.get("return_index",i)
					while from_index>=0:
						var old: Vector2=loose[from_index].from
						if p.distance_squared_to(old)>8.0*8.0 and r.cave.clear_segment(p,old,24):
							d=p.direction_to(old)
							step=p.distance_to(old)
							break
						from_index-=1
					row.return_index=from_index
		row.p=cent.ground_position(p,p+d*minf(step,dt*1020.0*smoothstep(0,0.16,local)),24)
		row.a=lerp_angle(row.a,Vector2(row.p).angle_to_point(leader),1.0-exp(-dt*17.0))
		leader=row.p
		if local<0.28 or dist>23.0: joined=false
	if joined and not unfold(cent,prefix+loose.size()): join(r,true)
