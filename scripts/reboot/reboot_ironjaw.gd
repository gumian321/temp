extends Node2D
## 铁颚裁断官。身体坐标用碰撞半径作单位，战斗逻辑仍独立控制双螯朝向与冲撞命中。
const Cels = preload("res://scripts/reboot/reboot_frames.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Gait = preload("res://scripts/reboot/reboot_enemy_gait.gd")
const PAIRS := [Vector4(-0.85, 0.41, -1.68, 1.21), Vector4(-0.43, 0.60, -0.86, 1.56), Vector4(0.09, 0.52, 0.39, 1.53)]

var actor: Dictionary
var gait: Gait
var clock := -1.0
var gaze := Vector2.ZERO
var alert := 0.0
var aperture := 0.0
var emergence := 0.0

func _init(source: Dictionary):
	name = "Ironjaw"
	actor = source
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material = Folio.ink(Folio.Ink.FAUNA)
	gait = Gait.new(self, PAIRS, 1.47, 0.89, int(actor.uid), true)
	for leg in gait.legs:
		leg.thigh.self_modulate = Color(0.55, 0.53, 0.52, 1.0)
		leg.claw.self_modulate = Color(0.73, 0.70, 0.67, 1.0)

func sync(t: float, head: Vector2):
	if clock == t:
		return
	var dt := clampf(t - clock, 0.0, 0.1) if clock >= 0 and t >= clock else 0.0
	clock = t
	position = actor.pos
	rotation = float(actor.angle)
	scale = Vector2.ONE * float(actor.radius)
	var state := str(actor.state)
	var braced := state.ends_with("windup") or state in ["phase_shift", "stun", "pin_cast"]
	var fold := 0.57 if state == "charge" else (0.28 if state == "stun" else 0.0)
	gait.sync(transform, dt, fold, braced)
	# 攻击前先竖起鳃甲，昏厥时收起。二阶段从背甲下慢慢钻出触肢。
	var poised := braced and state != "stun" or state in ["charge", "hall_shear"]
	alert = move_toward(alert, float(poised), dt * (6.5 if poised else 3.8))
	var phase2 := int(actor.phase) == 2
	var reach := smoothstep(0.0, 1.05, 1.25 - float(actor.state_timer)) if state == "phase_shift" else float(phase2)
	emergence = reach if dt == 0.0 else move_toward(emergence, reach, dt * 2.2)
	var look := position.direction_to(head).rotated(-rotation)
	gaze = look if dt == 0.0 else gaze.lerp(look, 1.0 - exp(-dt * 12.0))
	var blink := pow(maxf(0.0, sin(t * 1.93 + 0.56)), 91.0)
	aperture = 0.12 if state == "stun" else lerpf(0.82 - 0.70 * blink, 1.10, alert)
	queue_redraw()

func _draw():
	if clock < 0.0:
		return
	var flash := clampf(float(actor.flash), 0, 1)
	var stunned: bool = actor.state == "stun"
	var recoil := Vector2(1.0 + flash * 0.12, 1.0 - flash * 0.09)
	var breath := sin(4.2 * clock)
	var lift := 0.023 * sin(TAU * gait.phase) * gait.activity
	var dorsal_tint := Color(0.98, 0.96, 0.93).lerp(Color("#ffc4ad"), emergence * 0.62).lerp(Color(1.52, 1.48, 1.40), flash)
	var center := Vector2(-alert * 0.045, lift)
	var furnace := clampf(alert * 0.45 + emergence * 0.65, 0.0, 1.0)
	if furnace > 0.04 and not stunned:
		Cels.loop(self, Cels.FLARE, clock, center + Vector2(-0.32, 0.0), Vector2(2.35, 1.55), 0.0, Color(1.0, 0.36, 0.18, 0.34 * furnace), 14.0)
	for side in [-1.0, 1.0]:
		if emergence > 0.01:
			var turn: float = PI + side * (0.30 + 0.15 * cos(clock * 3.28 + side))
			var anchor := Vector2(-0.9, side * 0.17)
			var length := 1.39 * emergence
			var feeler := anchor + Vector2.from_angle(turn) * length * 0.46
			var tendril_tint := dorsal_tint * Color(0.72, 0.58, 0.56, 0.96)
			Parts.paint(self, "tendril", feeler, Vector2(length, 0.52), clock + side, turn, tendril_tint)
		# 两侧鳃片压入腹侧暗面，蓄力与二阶段透出胸腔火光。
		for j in 3:
			var wave: float = sin(clock * 4.2 - j * 0.65 + side * 0.18)
			var spread: float = 0.12 + 0.42 * alert + 0.12 * emergence + 0.057 * wave
			var at := center + Vector2(-0.82 + j * 0.304, side * (0.51 + 0.29 * spread))
			var gill_shade := 0.64 + 0.08 * float(j) + 0.16 * alert
			var gill_tint := dorsal_tint * Color(gill_shade + 0.14 * furnace, gill_shade * (1.0 - 0.12 * furnace), gill_shade * (0.98 - 0.18 * furnace), 0.96)
			Folio.stamp(self, "gill", at, Vector2(0.75, 0.46), -side * spread, gill_tint)
		var arm: float = side * float(actor.pincer_spread)
		var socket := center + Vector2(0.17, side * 0.68)
		var palm := socket + Vector2.from_angle(arm) * 0.863 * recoil.x
		var activity := 0.10 if stunned else (0.44 if actor.state == "charge" else 0.86)
		var pincer_tint := dorsal_tint * (Color(1.14, 0.96, 0.84) if alert > 0.4 else Color(1.04, 1.02, 0.98))
		Parts.paint(self, "pincer", palm, Vector2(2.33, 1.27) * recoil, clock + side * 0.17, arm, pincer_tint, activity)
	var carapace := Vector2(3.07, 1.84 + 0.039 * breath) * recoil
	Parts.paint(self, "ironjaw", center, carapace, clock, 0.0, dorsal_tint, 0.16 if stunned else 0.67)
	var eye_tint := dorsal_tint.lerp(Color(1.24, 0.82, 0.56), alert * 0.55)
	Parts.eye(self, center + Vector2(0.034, 0), 0.91 + 0.18 * emergence, gaze, aperture, eye_tint)
	if stunned:
		Cels.frame(self, Cels.SHARDS, 2 + int(clock * 9) % 3, Vector2.ZERO, Vector2.ONE * 3.2, -0.3 * clock, Color("#ffe982", 0.94))

