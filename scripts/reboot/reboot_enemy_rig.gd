extends Node2D
## 重启版与试招场共用的敌人纸偶。所有可见部件均为贴图，局部 X 轴朝前。
const Parts = preload("res://scripts/reboot/reboot_parts.gd")
const Gait = preload("res://scripts/reboot/reboot_enemy_gait.gd")
const SkillFX = preload("res://scripts/reboot/reboot_skill_fx.gd")
const Folio = preload("res://scripts/reboot/reboot_folio.gd")

# 标本均以喙朝右。躯干宽度按碰撞半径缩放，武器根部的坐标相对于各自切片。
const BODIES := {
	"shard_larva": [Folio.BROOD, Folio.REGIONS["shard_larva"], 2.66],
	"nail_crawler": [Folio.BROOD, Folio.REGIONS["nail_crawler"], 2.94],
	"vial_hopper": [Folio.BROOD, Folio.REGIONS["vial_hopper"], 2.85],
	"furnace_mite": [Folio.BROOD, Folio.REGIONS["furnace_mite"], 2.48],
	"ram_colossus": [Folio.BROOD, Folio.REGIONS["ram_colossus"], 2.94],
	"belljar_matron": [Folio.BROOD, Folio.REGIONS["belljar_matron"], 2.88],
	"pin_mantis": [Folio.HUNTERS, Folio.REGIONS["pin_mantis"], 2.86],
	"shears_stalker": [Folio.HUNTERS, Folio.REGIONS["shears_stalker"], 2.65],
	"lantern_moth": [Folio.HUNTERS, Folio.REGIONS["lantern_moth"], 2.52],
	"ember_shell": [Folio.CARAPACE, Folio.REGIONS["ember_shell"], 2.59],
	"cold_shell": [Folio.CARAPACE, Folio.REGIONS["cold_shell"], 2.59],
	"dew_slime": [Folio.CARAPACE, Folio.REGIONS["dew_slime"], 2.72],
	"spore_colony": [Folio.CARAPACE, Folio.REGIONS["spore_colony"], 2.54],
	"reliquary_warden": [Folio.CARAPACE, Folio.REGIONS["reliquary_warden"], 2.74],
}
const TOOLS := {
	"pin_mantis": [Folio.REGIONS.lance_tip, Vector2(33, 91), 1.69],
	"shears_stalker": [Folio.REGIONS.shears_tip, Vector2(39, 67), 1.50],
	"lantern_moth": [Folio.REGIONS.moth_wing, Vector2(24, 183), 2.06],
}

const SHORT := [Vector4(-0.52, 0.26, -1.0, 1.19), Vector4(0.0, 0.43, 0.0, 1.43), Vector4(0.58, 0.31, 1.01, 1.23)]
const BEETLE := [Vector4(-0.66, 0.43, -1.21, 1.38), Vector4(-0.1, 0.53, 0.04, 1.57), Vector4(0.49, 0.32, 0.91, 1.35)]
const HEAVY := [Vector4(-0.66, 0.39, -1.06, 1.33), Vector4(-0.03, 0.53, -0.04, 1.47), Vector4(0.56, 0.37, 1.02, 1.25)]
const MITE := [Vector4(-0.67, 0.29, -1.35, 1.04), Vector4(-0.27, 0.5, -0.51, 1.54), Vector4(0.18, 0.45, 0.46, 1.51), Vector4(0.58, 0.31, 1.19, 1.14)]
const HOPPER := [Vector4(-0.24, 0.39, -1.29, 1.43), Vector4(0.18, 0.26, -0.03, 1.39), Vector4(0.65, 0.26, 1.08, 1.09)]
const HUNTER := [Vector4(-0.45, 0.21, -1.31, 1.22), Vector4(0.07, 0.16, 0.14, 1.23)]
const RUNNER := [Vector4(-0.46, 0.18, -1.2, 1.09), Vector4(-0.01, 0.16, 0.05, 1.27), Vector4(0.45, 0.14, 0.95, 1.1)]
const WARDEN := [Vector4(-0.53, 0.4, -1.12, 1.22), Vector4(0.49, 0.38, 1.12, 1.22)]
# 髋部布局、一个完整步态行进的距离、肢节粗细
const GAITS := {
	"shard_larva": [SHORT, 1.35, 1.45], "nail_crawler": [BEETLE, 1.45, 1.48],
	"vial_hopper": [HOPPER, 1.54, 1.2], "furnace_mite": [MITE, 1.36, 1.24],
	"ram_colossus": [HEAVY, 1.27, 1.8], "belljar_matron": [HEAVY, 1.1, 1.54],
	"pin_mantis": [HUNTER, 1.69, 1.06], "shears_stalker": [RUNNER, 1.54, 1.17],
	"ember_shell": [HEAVY, 1.30, 1.45], "dew_slime": [SHORT, 1.22, 1.34],
	"spore_colony": [MITE, 1.32, 1.19], "reliquary_warden": [WARDEN, 1.45, 1.13],
}

# 每种昆虫的腹甲末端与头节起点。独立的足、翅与刀臂挂在背甲下方。
# 腹节与首节在相邻甲片下重叠少许，转向时接缝不会透出洞底。
const JOINTS := {
	"shard_larva": Vector2(0.34, 0.63),
	"nail_crawler": Vector2(0.43, 0.59),
	"vial_hopper": Vector2(0.30, 0.66),
	"furnace_mite": Vector2(0.37, 0.62),
	"ram_colossus": Vector2(0.33, 0.58),
	"belljar_matron": Vector2(0.42, 0.67),
	"pin_mantis": Vector2(0.38, 0.69),
	"shears_stalker": Vector2(0.29, 0.73),
	"lantern_moth": Vector2(0.26, 0.62),
	"ember_shell": Vector2(0.33, 0.61),
	"dew_slime": Vector2(0.34, 0.66),
	"spore_colony": Vector2(0.31, 0.64),
	"reliquary_warden": Vector2(0.23, 0.73),
}

class Visor extends Node2D:
	var look := Vector2.ZERO
	var aperture := 0.0

	func _draw():
		Parts.eye(self, Vector2.ZERO, 1.05, look, aperture, Color.WHITE)

var visor: Visor
var abdomen: Sprite2D
var skull: Sprite2D
var hinge: Vector2
var tail_joint: Vector2
var head_joint: Vector2
var painted_id: String
var actor: Dictionary
var kind: String
var body: Sprite2D
var tools: Array[Sprite2D] = []
var gait: Gait
var seen := 0
var last_time := -1.0
var rest_scale: Vector2
var arm_angle := 0.0

func _init(source: Dictionary):
	actor = source
	kind = actor.kind if BODIES.has(actor.kind) else "shard_larva"
	if GAITS.has(kind):
		var layout: Array = GAITS[kind]
		gait = Gait.new(self, layout[0], layout[1], layout[2], actor.uid)
		for leg in gait.legs:
			leg.thigh.self_modulate = Color(0.54, 0.57, 0.63, 1.0)
			leg.claw.self_modulate = Color(0.70, 0.74, 0.80, 1.0)
	if TOOLS.has(kind):
		var tool: Array = TOOLS[kind]
		for i in 2:
			var sprite := _sprite(Folio.HUNTERS, tool[0], tool[2])
			sprite.centered = false
			sprite.offset = -Vector2(tool[1])
			sprite.self_modulate = Color(0.84, 0.87, 0.92, 1.0)
			tools.append(sprite)
	var art: Array = BODIES[kind]
	hinge = JOINTS[kind]
	abdomen = _sprite(art[0], art[1], art[2])
	abdomen.self_modulate = Color(0.86, 0.88, 0.92, 1.0)
	skull = _sprite(art[0], art[1], art[2])
	skull.self_modulate = Color(1.03, 1.02, 1.0, 1.0)
	body = _sprite(art[0], art[1], art[2])
	body.self_modulate = Color(0.96, 0.98, 1.0, 1.0)
	rest_scale = body.scale
	_cut(kind)
	if kind == "reliquary_warden":
		visor = Visor.new()
		visor.material = body.material
		add_child(visor)

func _cut(id: String):
	painted_id = id
	var src: Rect2 = Folio.REGIONS[id]
	_slice(abdomen, src, 0.0, hinge.x + 0.047, hinge.x)
	_slice(body, src, hinge.x, hinge.y, 0.5)
	_slice(skull, src, hinge.y - 0.041, 1.0, hinge.y)
	tail_joint = Vector2((hinge.x - 0.5) * src.size.x, 0)
	head_joint = Vector2((hinge.y - 0.5) * src.size.x, 0)

func _slice(part: Sprite2D, src: Rect2, x0: float, x1: float, pivot: float):
	var start := Vector2(src.size.x * x0, 0)
	part.centered = false
	part.region_rect = Rect2(src.position + start, Vector2(src.size.x * (x1 - x0), src.size.y))
	part.offset = start - src.size * Vector2(pivot, 0.5)

func _joints(t: float, state: String, wave: float, pulse: float):
	var clock := t * 4.7 + float(actor.uid) * 2.143
	var breathe := sin(clock)
	var windup := state.ends_with("windup")
	var thrust := state in ["pin_lunge", "dash", "roll_burst", "charge", "hop"]
	var recoil := 0.13 * float(actor.flash)
	var swivel := 0.041 * sin(clock * 0.79) - wave * 0.095
	var swing := 0.046 * sin(clock - 1.1) + wave * 0.13
	var widen := 0.04 * breathe
	match kind:
		"dew_slime", "shard_larva":
			swing += 0.17 * sin(clock * 1.8)
			widen += pulse * 0.11
		"belljar_matron", "spore_colony":
			widen += (0.11 if state == "siphon" else 0.047) * sin(clock * 1.6)
		"nail_crawler", "ram_colossus":
			swivel *= 0.54 if not windup else 1.8
		"vial_hopper":
			swing += -0.15 if windup else 0.008 * float(actor.hop_z)
	var pose := body.transform
	abdomen.position = pose * tail_joint
	abdomen.rotation = body.rotation + swing
	abdomen.scale = body.scale * Vector2(1.0 - 0.55 * widen, 1.0 + widen)
	skull.position = pose * head_joint
	skull.rotation = body.rotation + swivel
	skull.scale = body.scale * Vector2(1.0 - recoil + (0.16 if thrust else (-0.13 if windup else 0.023 * breathe)), 1.0)


func _sprite(sheet: Texture2D, region: Rect2, width: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = sheet
	piece.material = Folio.ink(Folio.Ink.FAUNA)
	piece.region_enabled = true
	piece.region_rect = region
	piece.region_filter_clip_enabled = true
	piece.scale = Vector2.ONE * (width / region.size.x)
	add_child(piece)
	return piece

static func height(e: Dictionary, t: float) -> float:
	return float(e.hop_z) + SkillFX.lift(e, t)

func sync(t: float, head := Vector2.INF, dense := false):
	if t == last_time:
		return
	var delta := maxf(t - last_time, 0.0) if last_time >= 0.0 else 0.0
	var state: String = actor.state
	var lift := height(actor, t)
	position = actor.pos - Vector2(0, lift)
	rotation = actor.angle
	# 被活饵钳夹起、被锯齿咬住或遭到贴身鼓击的虫仍用原骨架，抬到器官上层。
	if actor.has("hunt_front_until"):
		z_index=4 if t<actor.hunt_front_until else 0  # 猎器绘制在 body_canvas 的第 3 层。
	# 远处虫群错帧更新步足和身躯。位置、朝向、近身敌人、精英和起招始终逐帧同步。
	if dense and actor.has("spawn_wave") and last_time >= 0.0 and delta < 0.056 and state == "chase" and actor.tier != "elite" and actor.fuse < 0.0 and actor.flash < 0.8:
		var dist := head.distance_squared_to(position)
		if dist > 206.0 * 206.0:
			var stride := 4 if dist > 474.0 * 474.0 else (3 if dist > 344.0 * 344.0 else 2)
			if (seen + int(actor.uid)) % stride != 0:
				return
	last_time = t
	var airborne := float(actor.get("suspended_until", 0.0)) > t
	var braced: bool = state in ["stun", "windup", "pin_windup", "snip_windup"] or actor.pinned_timer > 0.0 or actor.get("fixed", false)
	var fold := clampf(lift / 23.0, 0.0, 1.0)
	if state == "hop_windup":
		fold = 0.66 * smoothstep(0.0, 0.24, 0.24 - float(actor.state_timer))
	elif state == "hop":
		fold = 0.66 + 0.34 * fold if actor.state_timer > 0.19 else fold
	elif state in ["pin_lunge", "roll_burst"]:
		fold = 0.76
	scale = Vector2.ONE * float(actor.radius)
	var pulse := 0.0
	var wave := 0.0
	if gait != null:
		gait.sync(transform, delta, fold, braced or airborne)
		wave = sin(TAU * gait.phase) * gait.activity
		pulse = sin(2.0 * TAU * gait.phase) * gait.activity
	var flash := float(actor.flash)
	var pose := Vector2(1.0 + 0.10 * flash, 1.0 - 0.085 * flash)
	if actor.has("hunt_beat"):
		var beat := t-float(actor.hunt_beat)
		var press := (1.0-smoothstep(0.038,0.153,beat)) if beat>=0 else 0.0
		pose*=Vector2(1.0-0.22*press,1.0+0.14*press)
	body.position = Vector2(-0.05 * flash, 0.035 * wave)
	body.rotation = 0.035 * wave
	match kind:
		"shard_larva", "dew_slime":
			body.position.x += 0.05 * pulse
			pose *= Vector2(1.14, 0.89) if state == "roll_burst" else Vector2(1.0 + 0.065 * pulse, 1.0 - 0.05 * pulse)
		"vial_hopper":
			pose *= Vector2(0.84, 1.17) if state == "hop_windup" else Vector2(1.0 + lift * 0.005, 1.0 - lift * 0.003)
		"ram_colossus":
			if state == "windup":
				body.position.x -= 0.12 * smoothstep(0.0, 0.78, 0.78 - float(actor.state_timer))
		"reliquary_warden":
			body.position.y += 0.05 * sin(t * 4.2 + actor.wobble)
			visor.position = body.position
			if head.is_finite():
				visor.look = position.direction_to(head).rotated(-rotation)
			var blink := pow(maxf(0, cos(2.04 * t + float(actor.wobble))), 58.0)
			visor.aperture = 1.0 - 0.87 * blink
			visor.queue_redraw()
		"ember_shell":
			var skin := "cold_shell" if actor.get("quenched", false) else "ember_shell"
			if painted_id != skin:
				_cut(skin)
		"belljar_matron":
			if state == "siphon":
				pose *= 1.0 + 0.035 * sin(t * 9.0)
	if not tools.is_empty():
		_move_tools(t, delta, state, wave)
	var is_elite: bool = actor.get("tier", "") == "elite"
	var tint := Color(1.13, 1.01, 0.80) if is_elite else Color(0.92, 0.95, 0.99)
	match kind:
		"ember_shell":
			if actor.get("quenched", false):
				tint = tint * Color(0.80, 0.88, 0.98)
			else:
				var ember_pulse := 0.5 + 0.5 * sin(t * 5.4 + float(actor.uid))
				tint = tint.lerp(Color(1.16, 0.86, 0.70), 0.45 + 0.25 * ember_pulse)
		"dew_slime":
			tint = tint * Color(0.86, 1.02, 0.99)
		"spore_colony":
			tint = tint * Color(0.94, 1.02, 0.85)
		"belljar_matron":
			if state == "siphon":
				tint = tint.lerp(Color(0.82, 1.12, 0.95), 0.55)
	if state.ends_with("windup"):
		var tension := 0.5 + 0.5 * sin(t * 18.0 + float(actor.uid))
		tint = tint.lerp(Color(1.22, 0.78, 0.62), 0.36 + 0.22 * tension)
	if actor.has("spawn_wave"):
		tint = Color(1.23, 0.70, 0.55) if actor.get("rush_until", 0.0) > t else Color(1.08, 0.84, 0.72)
	if flash > 0.25:
		tint = Color(1.30, 1.24, 1.18)
	elif actor.poison_timer > 0.0:
		tint = Color("#c9ffd3")
	elif actor.frenzy_timer > 0.0:
		tint = Color("#ffdbd0")
	if actor.fuse >= 0.0:
		var heat := 0.5 + 0.5 * absf(sin(t * 24.0))
		tint = tint.lerp(Color("#ff5b3b"), 0.55 + 0.35 * heat)
		pose *= 1.0 + 0.18 * heat
	modulate = tint
	body.scale = rest_scale * pose
	_joints(t, state, wave, pulse)

func _move_tools(t: float, dt: float, state: String, wave: float):
	var anchor := Vector2(0.64, 0.12)
	var target := 0.36 + 0.065 * sin(t * 6.1 + actor.wobble)
	var spread := 1.0
	var blade_col := Color(0.84, 0.87, 0.92, 1.0)
	match kind:
		"lantern_moth":
			var beat := t * TAU * 5.8 + float(actor.uid) * 1.7
			anchor = Vector2(0.36, 0.14)
			target = 2.08 + 0.27 * sin(beat)
			spread = 0.73 + 0.27 * cos(beat)
			blade_col = Color(0.95, 0.92, 0.86, 0.96)
		"pin_mantis":
			anchor = Vector2(0.3, 0.24)
			target = 0.41 + 0.074 * sin(t * 4.7 + actor.wobble)
			if state == "pin_windup":
				target = 0.43 + 0.44 * smoothstep(0.0, 0.68, 0.68 - float(actor.state_timer))
				blade_col = Color(1.18, 0.88, 0.72, 1.0)
			elif state == "pin_lunge":
				target = 0.065
				anchor.x += 0.18
				blade_col = Color(1.22, 0.98, 0.84, 1.0)
		"shears_stalker":
			if state == "snip_windup":
				target = 0.36 + 0.42 * smoothstep(0.0, 0.48, 0.5 - float(actor.state_timer))
				blade_col = Color(1.18, 0.86, 0.72, 1.0)
			elif state == "chase" and actor.skill_cd > 2.23:
				target = -0.08
				blade_col = Color(1.15, 0.96, 0.84, 1.0)
	arm_angle = target if dt <= 0.0 or kind == "lantern_moth" else move_toward(arm_angle, target, dt * 13.0)
	for i in tools.size():
		var side := -1.0 if i == 0 else 1.0
		var unit := float(TOOLS[kind][2]) / tools[i].region_rect.size.x
		tools[i].self_modulate = blade_col
		tools[i].transform = Transform2D(side * arm_angle + wave * 0.055, Vector2(spread, -side) * unit, 0.0, body.position + (anchor * Vector2(1, side)).rotated(body.rotation))
