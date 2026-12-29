extends Node2D
## 击杀瞬间接手战斗纸偶。沿用原来每只虫的关节和落脚点，只参与绘制。
const Rig = preload("res://scripts/reboot/reboot_enemy_rig.gd")
const Roll = preload("res://scripts/reboot/reboot_turnover.gd")
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const LIMIT := 20

class Fold:
	var hip: Vector2
	var knee: Vector2
	var toe: Vector2
	var upper: Transform2D
	var lower: Transform2D
	var f: float
	var order: int

	# 保留图块原轴和贴图宽度。只压缩投影后的长度，两个关节始终接在一起。
	static func link_space(part:Sprite2D, axis:Vector2) -> Transform2D:
		var link := part.transform
		link.origin=Vector2.ZERO
		var end := link*axis
		return Transform2D(0,Vector2(1.0/maxf(0.001,end.length()),1),0,Vector2.ZERO)*link.rotated(-end.angle())

	func _init(leg, width:float, index:int, pairs:int):
		hip=leg.hip/width
		knee=leg.knee/width
		toe=leg.tip/width
		order=index
		f=float(index)/maxi(1,pairs-1)-0.5
		upper=link_space(leg.thigh,leg.thigh_axis)
		lower=link_space(leg.claw,leg.claw_axis)

	func apply(leg, roll:Roll, width:float):
		var pts:=roll.leg(hip,knee,toe,leg.side,f,order)
		var root:=pts[0]*width
		leg.knee=pts[1]*width
		leg.tip=pts[2]*width
		var thigh:Vector2=leg.knee-root
		var shin:Vector2=leg.tip-leg.knee
		leg.thigh.transform = Transform2D(thigh.angle(),Vector2(maxf(0.001,thigh.length()),1),0,root)*upper
		leg.claw.transform = Transform2D(shin.angle(),Vector2(maxf(0.001,shin.length()),1),0,leg.knee)*lower
		var behind := not roll.above(leg.side)
		leg.thigh.show_behind_parent=behind
		leg.claw.show_behind_parent=behind

class Fall:
	var rig: Rig
	var born: float
	var duration: float
	var ground: Vector2
	var lift: float
	var bearing: float
	var push: Vector2
	var radius: float
	var width: float
	var roll: Roll
	var back: Array[Transform2D] = []
	var arms: Array[Transform2D] = []
	var feet: Array[Fold] = []

	func _init(puppet: Rig, head: Vector2, now: float):
		rig = puppet
		var enemy := rig.actor
		born = now
		duration = 0.91 if enemy.tier == "elite" else 0.62
		ground = enemy.pos
		lift = Rig.height(enemy, now)
		radius = float(enemy.radius)
		bearing = rig.rotation
		push = head.direction_to(ground)
		if push.is_zero_approx(): push = -Vector2.from_angle(bearing)
		# 不消耗战斗随机数。横向受力决定翻向，迎面受击时邻虫交错。
		var cross := push.dot(Vector2.DOWN.rotated(bearing))
		var side := signf(cross) if absf(cross)>0.18 else (1.0 if enemy.uid%2 else -1.0)
		width=Rig.BODIES[rig.kind][2]
		var shape:Rect2=Folio.REGIONS[rig.painted_id]
		var girth:=clampf(0.9*shape.size.y/shape.size.x,0.28,0.64)
		roll=Roll.new(side,girth,1.0,4 if girth>0.46 else 5)
		match rig.kind:
			"nail_crawler","ember_shell","ram_colossus","belljar_matron","reliquary_warden":
				roll.abdomen=Roll.WING_CASE
			"furnace_mite","spore_colony": roll.abdomen=Roll.SPIDER
			"lantern_moth","pin_mantis","shears_stalker": roll.abdomen=Roll.WAIST
		roll.pigment=Color.WHITE.lerp(enemy.color,0.60)
		for part in [rig.abdomen,rig.body,rig.skull]:
			back.append(part.transform)
		for tool in rig.tools: arms.append(tool.transform)
		if rig.gait!=null:
			for i in rig.gait.legs.size():
				feet.append(Fold.new(rig.gait.legs[i],width,i>>1,rig.gait.legs.size()>>1))
		rig.z_index=0
		# 腹甲画在这只纸偶的躯干层。翅在腹甲下，近侧足在上，不跨过地面和玩家的图层。
		rig.draw.connect(_underbody)

	func _underbody():
		roll.shell(rig,Transform2D(0,Vector2.ONE*width,0,Vector2.ZERO),Color.WHITE)
		rig.draw_set_transform_matrix(Transform2D.IDENTITY)

	func pose(u: float):
		roll.pose(u)
		rig.queue_redraw()
		rig.rotation=bearing+roll.turn
		rig.position=ground+push*radius*1.21*roll.toss
		rig.position+=Vector2.DOWN.rotated(bearing)*roll.side*radius*0.58*roll.toss
		rig.position.y-=lift*(1.0-roll.toss)+radius*0.73*roll.lift
		var flash:=1.0-smoothstep(0.0,0.155,u)
		rig.modulate=Color(0.94+0.68*flash,0.88+0.57*flash,0.81+0.52*flash,roll.fade)
		var tilt:=Transform2D(0,Vector2(1.0,maxf(0.01,roll.c)),0,Vector2(0,-roll.s*roll.girth*width*0.29))
		var dorsal:bool=roll.c>0.01
		rig.body.visible=dorsal
		rig.abdomen.visible=dorsal
		rig.skull.visible=dorsal
		rig.body.transform=tilt*back[1]
		rig.abdomen.transform=tilt*back[0].rotated_local(0.14*roll.side*roll.flinch)
		rig.skull.transform=tilt*back[2].rotated_local(-0.23*roll.side*roll.flinch)
		if rig.visor!=null:
			rig.visor.visible=dorsal
			rig.visor.transform=tilt
		for i in feet.size(): feet[i].apply(rig.gait.legs[i],roll,width)
		for i in arms.size():
			var flank:=1.0 if i else -1.0
			var rot := -flank*roll.belly*(0.44 if rig.kind=="lantern_moth" else 1.21)
			var folded:=arms[i].rotated_local(rot+flank*0.28*roll.flinch+0.11*roll.spasm_at(flank))
			folded.origin=roll.project(arms[i].origin,-0.11*width)
			rig.tools[i].transform=folded
			rig.tools[i].show_behind_parent=rig.kind=="lantern_moth" or not roll.above(flank)

var falls: Array[Fall] = []
var seconds := 0.0

func _init():
	name = "FallenShells"
	material = Folio.ink(Folio.Ink.SKILL)

func take(rig: Rig, head: Vector2, now: float):
	if falls.size() >= LIMIT:
		var oldest: Fall = falls.pop_front()
		oldest.rig.free()
	rig.reparent(self, false)
	falls.append(Fall.new(rig, head, now))

func clear():
	for fall in falls:
		fall.rig.free()
	falls.clear()
	queue_redraw()

func sync(now: float):
	if falls.is_empty():
		return
	seconds = now
	for i in range(falls.size() - 1, -1, -1):
		var fall := falls[i]
		var u := (now - fall.born) / fall.duration
		if u < 0.0 or u >= 1.0:
			fall.rig.free()
			falls.remove_at(i)
		else:
			fall.pose(u)
	queue_redraw()

# 开始翻转时的短促甲屑，赶在腹面露出来前收掉。
func draw_breaks(c: CanvasItem):
	var strength := clampf(7.0 / maxf(7.0, falls.size()), 0.64, 1.0)
	for fall in falls:
		var u := (seconds - fall.born) / (fall.duration * 0.225)
		if u < 0.0 or u >= 1.0:
			continue
		var pos := fall.ground - Vector2(0, fall.lift) + fall.push * fall.radius * u * 0.8
		var idx := 8 + mini(3, floori(4.0 * sqrt(u)))
		var span := clampf(fall.radius * 2.7, 31.0, 92.0) * (1.0 + 1.48 * u)
		var strength_at := strength * (1.0 - smoothstep(0.56,1.0,u))
		MawArt.stamp(c,idx,pos,span,fall.push.angle() + fall.roll.turn * u, Color(1.26,1.19,1.12,strength_at * 0.60))

func _draw():
	var strength := clampf(6.0 / maxf(6.0, falls.size()), 0.48, 1.0)
	for fall in falls:
		var u := (seconds - fall.born) / fall.duration
		var axis := fall.push.angle()
		var at := fall.ground - Vector2(0, fall.lift)
		var r := fall.radius
		var splash := smoothstep(0.02, 0.48, u)
		var stain := at.lerp(fall.ground, splash) + fall.push * r * (0.35 + 1.12 * splash)
		Cels.once(self, Cels.SPATTER, u, stain, Vector2(3.2, 2.3) * r, axis + 0.59 + fall.roll.turn * 0.47,
				Color(0.86, 0.68, 0.56, 0.53 * strength * (1.0 - smoothstep(0.34, 0.81, u))))
