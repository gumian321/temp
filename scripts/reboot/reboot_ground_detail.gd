extends "res://scripts/open_mine/mine_ground_detail.gd"
## 复用岩壁边缘选点和破墙后的失效逻辑。矿缝滴水和草根用局内时钟分散播放，并垫入潮湿墙根暗影。
const Cels := preload("res://scripts/reboot/reboot_frames.gd")
const Folio := preload("res://scripts/reboot/reboot_folio.gd")
const CombatArt := preload("res://scripts/combat_art.gd")
var tick := -1
var clock := 0.0

func _init():
	super._init()
	material = Folio.ink(Folio.Ink.GROUND)

func update(world, view: Rect2, complete: bool):
	super.update(world, view, complete)
	clock = float(world.game.run.elapsed)
	var now := floori(clock * 9.0)
	if now != tick:
		tick = now
		queue_redraw()

func _draw():
	var shadow_art := CombatArt.texture("shadow")
	var shadow_crop: Rect2 = shadow_art.region
	shadow_crop.size.y = 115.0
	for y in range(window.position.y, window.end.y):
		for x in range(window.position.x, window.end.x):
			var d: Dictionary = patches[Vector2i(x, y)]
			if d.is_empty() or (not full and not d.lean):
				continue
			var at: Vector2 = d.at
			var w := float(d.width) * 0.67
			var alpha := float(d.opacity)
			var mirror := bool(d.mirror)
			var variant := int(d.variant)
			var seep := variant % 2 == 0
			var phase := Cels.phase(at)
			# Damp rock-foot ambient occlusion cushion anchoring seepage & sedge into the wall lip.
			var pad := Vector2(w * 1.42, w * 0.62)
			draw_texture_rect_region(shadow_art.atlas, Rect2(at + Vector2(0.0, w * 0.10) - pad * 0.5, pad),
				shadow_crop, Color(0.0, 0.0, 0.0, alpha * (0.48 if seep else 0.40)))
			if full and variant >= 2:
				Folio.fit(self, "gravel" if seep else "moss", at + Vector2((-0.24 if mirror else 0.24) * w, w * 0.14),
					w * 0.46, (phase - 0.5) * 0.4, Color(0.58, 0.56, 0.52, alpha * 0.72))
			if seep:
				var shift := int(phase * 24.0)
				var cycle := (tick + shift) % 24
				if cycle < 8:
					var span := Vector2(1.0, 0.61) * w
					var tint := Color(0.76, 0.86, 0.88, alpha * 0.96)
					Cels.frame(self, Cels.SEEP, cycle, at, span, 0.0, tint, mirror)
				else:
					var pulse := 0.34 + 0.14 * sin(clock * 2.4 + phase * TAU)
					var span := Vector2(0.86, 0.50) * w
					Cels.frame(self, Cels.SEEP, 0, at + Vector2(0.0, w * 0.05), span, 0.0, Color(0.64, 0.76, 0.78, alpha * pulse), mirror)
			else:
				var wave := 0.5 + 0.5 * sin(clock * 2.15 + phase * TAU)
				var cel := clampi(int(roundf(wave * 7.0)), 0, 7)
				var span := Vector2(1.0, 0.54) * w
				var tint := Color(0.76, 0.83, 0.74, alpha * 0.94)
				Cels.frame(self, Cels.SEDGE, cel, at, span, (phase - 0.5) * 0.16, tint, mirror)
