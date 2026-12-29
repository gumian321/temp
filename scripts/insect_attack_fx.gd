extends RefCounted
const CombatArt=preload("res://scripts/combat_art.gd")
## Bounded visual elasticity only: never writes simulation positions or consumes RNG.
const AttackShaders = preload("res://scripts/attack_shader_layer.gd")
const Tether = preload("res://scripts/tether_motion.gd")
const SkillArt = preload("res://scripts/skill_effect_art.gd")
const MAX_CONTROLS = 32
const CURVE_SEGMENTS = 18

static func organ_scale(family: String, pulse_left: float, time: float) -> Vector2:
	if not is_finite(pulse_left) or not is_finite(time): return Vector2.ONE
	var pulse = clampf(pulse_left / 0.18, 0.0, 1.0)
	var age = (1.0-pulse)*PI
	var elastic = sin(age*2.0)*pulse
	var breath = sin(time*3.0)*0.012
	var sac = family in ["cannon","flak","missile","rocket","nuke","flame","emp","blackhole","sonic"]
	var amount = 0.15 if sac else 0.075
	return Vector2(1.0 + elastic*amount + breath, 1.0 - elastic*amount*0.65 - breath*0.5)

static func control_alpha(control: Dictionary) -> float:
	var life = float(control.get("life",0.0))
	var duration = float(control.get("duration",0.0))
	if not is_finite(life) or not is_finite(duration) or duration <= 0: return 0.0
	return clampf(life / minf(0.16,duration),0,1)

static func curve_points(start: Vector2, end: Vector2, age: float, kind: String, strand: int = 0) -> PackedVector2Array:
	var points = PackedVector2Array()
	if not start.is_finite() or not end.is_finite() or not is_finite(age): return points
	var side = start.direction_to(end).orthogonal()
	var length = start.distance_to(end)
	var bend = minf(25.0,length*0.15)
	for i in range(CURVE_SEGMENTS+1):
		var t = float(i)/CURVE_SEGMENTS
		var wave = sin(t*PI)
		var offset = wave*(bend*sin(age*13.0+strand*1.6)*(1.0-t)*0.65 + (strand-1)*3.0)
		if kind == "tendril": offset += sin(t*PI*4.0-age*18.0)*wave*2.4
		points.append(start.lerp(end,t)+side*offset)
	# Explicit endpoints stay planted, including at zero distance.
	points[0]=start;points[CURVE_SEGMENTS]=end
	return points

static func ownership_color(kind: String, friendly: bool) -> Color:
	if not friendly: return SkillArt.HOSTILE_TINT
	return Color("c4fff2") if kind == "tendril" else Color.WHITE

static func paint_rope(canvas,motion:Dictionary,zoom:float,kind:String,friendly:bool=true,strands:int=1):
	var curve=Tether.points(motion)
	var alpha=Tether.alpha(motion)
	if curve.is_empty() or alpha<=0:return
	var bounds=Rect2(canvas.world(curve[0]),Vector2.ZERO)
	for i in curve.size():
		curve[i]=canvas.world(curve[i])
		bounds=bounds.expand(curve[i])
	if not bounds.grow(12*zoom).intersects(canvas.get_viewport_rect()):return
	var painter=AttackShaders.route(canvas,kind,not friendly)
	SkillArt.tether(painter,curve,kind,zoom,Color(ownership_color(kind,friendly),alpha),strands>1)

static func paint_released(canvas,released:Array,zoom:float):
	for motion in released:paint_rope(canvas,motion,zoom,motion.kind,motion.friendly)

static func paint(canvas, controls: Array, zoom: float):
	var source_canvas=canvas
	var count = mini(MAX_CONTROLS,controls.size())
	for i in range(count):
		canvas=source_canvas
		var effect: Dictionary = controls[i]
		var target: Dictionary = effect.get("target",{})
		var alpha = 1.0 if effect.has("tether") else control_alpha(effect)
		if target.is_empty() or float(target.get("hp",0))<=0 or alpha<=0: continue
		var start: Vector2 = canvas.world(Vector2(effect.origin)+Vector2(effect.get("tether",{}).get("emitter_offset",Vector2.ZERO)))
		var end: Vector2 = canvas.world(target.position)
		if not start.is_finite() or not end.is_finite(): continue
		var bounds = Rect2(start,Vector2.ZERO).expand(end).grow(60.0)
		if not bounds.intersects(canvas.get_viewport_rect()): continue
		var kind = str(effect.get("kind","silk"))
		var friendly = bool(effect.get("friendly",true))
		canvas=AttackShaders.route(canvas,kind,not friendly)
		var color = ownership_color(kind,friendly)
		var age = maxf(0,float(effect.duration)-float(effect.life))
		var radius = clampf(float(target.get("radius",18)),12,34)*zoom
		if effect.has("tether"):
			paint_rope(source_canvas,effect.tether,zoom,kind,friendly,3 if kind=="silk" else 1)
		else:
			SkillArt.tether(canvas,curve_points(start,end,age,kind,1),kind,zoom,Color(color,alpha),kind=="silk")
		var heading := start.angle_to_point(end)
		var wrap := "skill_wrap" if kind=="silk" else "skill_discharge"
		CombatArt.stamp(canvas,wrap,end,Vector2(2.05,1.55)*radius,heading,Color(color,alpha*.82))
		CombatArt.stamp(canvas,"glint",start,Vector2(12,9)*zoom,heading,Color(color,alpha*.74))
