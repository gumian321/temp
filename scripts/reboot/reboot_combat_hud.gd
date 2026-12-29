extends Control
## 《铁颚洞穴 · 蜕壳录》方案一实战 HUD：Hollow Knight 极简骨刻墨绘风，零程序几何线框，全部使用手绘骨槽、虫首骨冠、手撕羊皮残片与干笔墨痕。
const UI = preload("res://scripts/game_ui.gd")
const MawArt = preload("res://scripts/reboot/reboot_maw_art.gd")
const Catalog = preload("res://scripts/reboot/reboot_catalog.gd")
const Icons = preload("res://scripts/reboot/reboot_skill_icons.gd")

const BONE_INK = preload("res://assets/reboot/ui/hud_bone_ink.png")
const TORN_STRIPS = preload("res://assets/reboot/ui/torn_strips.png")
const RIGHT_MOUSE = preload("res://assets/reboot/ui/maw_mouse.svg")

const INTRO_SECONDS := 8.0
const SRC_SKULL_CREST := Rect2(75, 51, 361, 277)
const SRC_BONE_BAR := Rect2(486, 100, 789, 167)
const SRC_FLOURISH := Rect2(349, 360, 646, 66)
const SRC_ICON_DASH := Rect2(75, 495, 266, 215)
const SRC_ICON_COIL := Rect2(689, 492, 231, 216)
const SRC_KEYCAP := Rect2(983, 524, 285, 156)
const SRC_BRUSH_WASH := Rect2(82, 797, 866, 141)

const STARK_WHITE := Color("#f4efe4")
const BONE_MUTED := Color("#c6beb0")
const BONE_DIM := Color("#8d867a")
const INDIA_INK := Color("#181512")
const DEEP_SOOT := Color("#0e0c0a")
const HP_CRIMSON := Color("#a63026")
const HP_HIT := Color("#d9483b")
const HP_TRAIL := Color("#e2d6be")
const SHIELD_VERDIGRIS := Color("#489684")
const RECLAIM_JADE := Color("#66b894")
const CHALK_GOLD := Color("#e8c688")

var ui_ref
var last_upgrade := -100.0
var face: Font

func _draw() -> void:
	if ui_ref == null or ui_ref.game == null or ui_ref.game.run == null:
		return
	face = UI.font()
	var r = ui_ref.game.run
	if r.centipede == null:
		return
	_health(r)
	if "kit" in r and r.hunting_starter():
		return
	_objective(r)
	if not "kit" in r:
		_actions(r)

func _text(s: String, center: Vector2, w: float, px := 17, color := STARK_WHITE, outline := 5, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var x0: float = center.x - w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (center.x - w if align == HORIZONTAL_ALIGNMENT_RIGHT else center.x)
	var pos := Vector2(roundf(x0), roundf(center.y + px * 0.36))
	if outline > 0:
		draw_string_outline(face, pos, s, align, w, px, outline, Color(DEEP_SOOT, color.a * 0.96))
	draw_string(face, pos, s, align, w, px, color)

func _brush_wash(center: Vector2, span: Vector2, alpha := 0.52, tint := Color.WHITE) -> void:
	if alpha <= 0.005:
		return
	var dst := Rect2(center - span * 0.5, span)
	draw_texture_rect_region(TORN_STRIPS, dst, SRC_BRUSH_WASH, Color(tint.r, tint.g, tint.b, alpha))

func _keycap(label: String, center: Vector2, sz := Vector2(48, 25), px := 14) -> void:
	var dst := Rect2((center - sz * 0.5).round(), sz.round())
	draw_texture_rect_region(BONE_INK, Rect2(dst.position + Vector2(1.0, 2.0), dst.size), SRC_KEYCAP, Color(0.03, 0.02, 0.02, 0.52))
	draw_texture_rect_region(BONE_INK, dst, SRC_KEYCAP, Color.WHITE)
	var text_pos := Vector2(dst.position.x, roundf(dst.get_center().y + px * 0.35))
	draw_string(face, text_pos, label, HORIZONTAL_ALIGNMENT_CENTER, dst.size.x, px, INDIA_INK)

func _bone_hollow_slot(bar_rect: Rect2) -> Rect2:
	return Rect2(
		bar_rect.position.x + bar_rect.size.x * 0.109,
		bar_rect.position.y + bar_rect.size.y * 0.281,
		bar_rect.size.x * 0.776,
		bar_rect.size.y * 0.431
	)

func _draw_clipped_icon_fill(src: Rect2, dst: Rect2, fill_ratio: float, base_alpha := 0.36, lit_tint := Color.WHITE) -> void:
	draw_texture_rect_region(BONE_INK, dst, src, Color(1.0, 1.0, 1.0, base_alpha))
	var r: float = clampf(fill_ratio, 0.0, 1.0)
	if r <= 0.005:
		return
	if r >= 0.995:
		draw_texture_rect_region(BONE_INK, dst, src, lit_tint)
		return
	var cut_src_h: float = src.size.y * r
	var cut_dst_h: float = dst.size.y * r
	var sub_src := Rect2(src.position.x, src.end.y - cut_src_h, src.size.x, cut_src_h)
	var sub_dst := Rect2(dst.position.x, dst.end.y - cut_dst_h, dst.size.x, cut_dst_h)
	draw_texture_rect_region(BONE_INK, sub_dst, sub_src, lit_tint)

func _health(r) -> void:
	var cent = r.centipede
	var fb = r.feedback
	if ui_ref.game.world_view != null and "hit_readout" in ui_ref.game.world_view and ui_ref.game.world_view.hit_readout != null:
		fb = ui_ref.game.world_view.hit_readout
	var hp: float = maxf(0.0, float(cent.hp))
	var cap: float = maxf(1.0, float(cent.max_hp))
	var ratio: float = clampf(hp / cap, 0.0, 1.0)
	var t: float = float(r.elapsed)
	var age: float = t - float(fb.hurt_at)
	var hit: float = 1.0 - smoothstep(0.03, 0.34, age)
	var shield: float = float(r.centipede.temp_shield)

	# 1. 先在 bone_bar 镂空内槽绘制暗底、白骨残影、暗红生机与铜绿护盾段
	var crest_rect := Rect2(12.0, 9.0, 84.0, 64.0)
	var bar_rect := Rect2(81.0, 13.0, 264.0, 56.0)
	var slot := _bone_hollow_slot(bar_rect)

	draw_rect(slot, Color("#13100e", 0.94))

	var trail_ratio: float = clampf(float(fb.trail_hp(t, hp)) / cap, 0.0, 1.0)
	if trail_ratio > ratio + 0.002:
		draw_rect(Rect2(slot.position, Vector2(slot.size.x * trail_ratio, slot.size.y)), HP_TRAIL.lerp(Color.WHITE, hit * 0.6))

	if ratio > 0.001:
		var hp_w: float = slot.size.x * ratio
		var hp_col: Color = HP_CRIMSON.lerp(HP_HIT, hit)
		if ratio <= 0.29:
			hp_col = hp_col.lerp(HP_HIT, 0.35 + 0.35 * sin(t * 11.0))
		draw_rect(Rect2(slot.position, Vector2(hp_w, slot.size.y)), hp_col)
		draw_rect(Rect2(slot.position, Vector2(hp_w, 3.0)), Color(1.0, 0.92, 0.85, 0.14))
		draw_rect(Rect2(Vector2(slot.position.x, slot.end.y - 4.0), Vector2(hp_w, 4.0)), Color(0.0, 0.0, 0.0, 0.24))

	if float(fb.hurt_at) >= 0.0 and age < 0.76 and hp > float(fb.after_hp) + 0.9:
		var rx0: float = slot.position.x + slot.size.x * clampf(float(fb.after_hp) / cap, 0.0, 1.0)
		var rx1: float = slot.position.x + slot.size.x * ratio
		if rx1 > rx0 + 0.5:
			draw_rect(Rect2(Vector2(rx0, slot.position.y), Vector2(rx1 - rx0, slot.size.y)), Color(RECLAIM_JADE, 0.90 * (1.0 - smoothstep(0.2, 0.76, age))))

	if shield > 0.0:
		var sh_frac: float = clampf(shield / cap, 0.06, 0.55)
		var sx0: float = ratio if (ratio + sh_frac <= 1.0) else maxf(0.0, 1.0 - sh_frac)
		var sx1: float = minf(1.0, sx0 + sh_frac)
		if sx1 > sx0 + 0.005:
			var srect := Rect2(Vector2(slot.position.x + slot.size.x * sx0, slot.position.y), Vector2(slot.size.x * (sx1 - sx0), slot.size.y))
			draw_rect(srect, SHIELD_VERDIGRIS)
			draw_rect(Rect2(srect.position, Vector2(srect.size.x, 3.0)), Color(1.0, 1.0, 1.0, 0.16))

	# 2. 叠印手绘骨肋血槽与左侧虫首骨冠（完美咬合左端 C 型骨窝）
	var bone_tint := Color.WHITE.lerp(Color("#ffd6cc"), hit * 0.42)
	draw_texture_rect_region(BONE_INK, bar_rect, SRC_BONE_BAR, bone_tint)
	draw_texture_rect_region(BONE_INK, crest_rect, SRC_SKULL_CREST, bone_tint)

	# 3. 骨槽正下方：一条纤细 3px 粉白经验墨线 + 纯净无框白字数值
	var xp_track := Rect2(slot.position.x + 2.0, 68.0, slot.size.x - 10.0, 3.0)
	draw_rect(xp_track, Color("#24201c", 0.72))
	var xp_ratio: float = clampf(float(r.xp) / maxf(1.0, float(r.xp_next)), 0.0, 1.0)
	var banked: bool = float(r.xp) >= float(r.xp_next)
	if xp_ratio > 0.005:
		var xp_col: Color = CHALK_GOLD if (banked and sin(t * 10.0) > 0.0) else Color("#e6decb", 0.92)
		draw_rect(Rect2(xp_track.position, Vector2(xp_track.size.x * xp_ratio, xp_track.size.y)), xp_col)

	var hp_str := "%d/%d" % [ceili(hp), roundi(cap)]
	_text(hp_str, Vector2(slot.position.x + 2.0, 82.0), 116.0, 16, STARK_WHITE, 5, HORIZONTAL_ALIGNMENT_LEFT)

	var meta_parts: Array[String] = ["%d级" % int(r.level)]
	var guarded: bool = t - float(fb.block_at) < 0.51 and float(fb.block_at) > float(fb.hurt_at)
	if guarded:
		meta_parts.append("挡 %d" % ceili(float(fb.blocked)))
	elif shield > 0.0:
		meta_parts.append("盾 %d" % ceili(shield))
	if banked:
		meta_parts.append("蜕壳 %d秒" % ceili(r.next_choice_at - t) if ("kit" in r or r.survival != null) and r.next_choice_at > t else "蜕壳就绪")
	var meta_col: Color = CHALK_GOLD if (guarded or banked) else ( Color("#82cbb9") if shield > 0.0 else BONE_MUTED )
	var meta := " · ".join(meta_parts)
	if "kit" in r and meta_parts.size()>=3: meta = "  ".join(meta_parts)
	var meta_right := xp_track.end.x
	var meta_width := 148.0
	if r.survival != null and r.survival.arcade:
		# 高等级、护盾、待蜕壳同时显示时，保留两段文字之间的留白。
		var hp_end := xp_track.position.x + ceilf(face.get_string_size(hp_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		var measured := ceilf(face.get_string_size(meta, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		meta_right = maxf(meta_right, hp_end + 16.0 + measured)
		meta_width = maxf(meta_width, measured + 1.0)
	_text(meta, Vector2(meta_right, 82.0), meta_width, 13, meta_col, 4, HORIZONTAL_ALIGNMENT_RIGHT)

func _objective(r) -> void:
	var mid: float = size.x * 0.5
	var hunt = r.hunt
	var t: float = float(r.elapsed)
	var index: int = hunt.near if hunt.near_guard() else hunt.target(r.centipede.head)
	var boss: bool = not r.enemy_mgr.boss.is_empty() and hunt.engaged
	if r.survival != null:
		_survive(r, mid)
	else:
		_pillars(r, mid, index, boss, t)
	_clock_and_chain(r, t)
	_boss_bar(r, mid, boss)

func _survive(r, mid: float):
	var s = r.survival
	var t: float = s.tide.age(r.elapsed)
	var remain: float = s.next_in(r.elapsed)
	var alert: bool = remain <= s.WARNING or t >= s.DURATION - 60.0
	var color := Color("#ffac76") if alert else CHALK_GOLD
	_brush_wash(Vector2(mid, 31), Vector2(490, 66), 0.66)
	_text(s.clock(t),Vector2(mid-50,24),140,28,STARK_WHITE)
	_text("/  30:00",Vector2(mid+54,25),120,19,BONE_MUTED)
	var countdown: String = s.clock(ceilf(remain))
	if s.round_no==s.ROUNDS:
		_text("再撑 %s"%countdown,Vector2(mid,51),375,16,color)
	elif not s.hunt_mode:
		_text("%s  ·  %s 后来袭"%[s.next_name(),countdown],Vector2(mid,51),375,16,color)
	elif not s.has_boss() or alert:
		_text(("下轮  " if s.has_boss() else "首领  ")+countdown,Vector2(mid,51),375,16,color)
	var strip := Rect2(mid-167,38,334,2)
	draw_rect(strip,Color(BONE_DIM,0.45))
	draw_rect(Rect2(strip.position,Vector2(strip.size.x*t/s.DURATION,2)),color)
	for j in range(1,10):
		draw_rect(Rect2(strip.position+Vector2(j*33.4,-1),Vector2(2,4)),color if s.round_no>=j else BONE_MUTED)
	var links = s.links
	if s.arcade:
		var net=links.net
		var left:=HORIZONTAL_ALIGNMENT_LEFT
		var gold:=CHALK_GOLD
		_text("C  串联图谱    ·    晶核 %d"%r.forge.cores,Vector2(24,276),284,16,gold,4,left)
		_text("接通 %d 处    ·    嵌合 %d 节"%[net.links,links.active_count()-net.links],Vector2(24,301),281,16,BONE_MUTED,4,left)
		if links.track>=0:
			var idx: int=links.track
			_text("%s · %s"%[links.NAMES[idx],links.progress(idx)],Vector2(24,327),282,16,links.COLORS[idx],4,left)
		elif r.forge.wish:
			_text("搭档  "+r.Book.name_of(r.forge.wish),Vector2(24,327),266,16,gold,4,left)
		return
	if s.hunt_mode:
		var target: int=links.recommended()
		_text("C  蜕变图谱  %d / %d" % [links.active_count(),links.SLOTS],Vector2(24,279),237,16,CHALK_GOLD,4,HORIZONTAL_ALIGNMENT_LEFT)
		if links.trial_group>=0:
			_text("%s  ·  %s"%[links.form_name(target),links.Forms.FORMS[links.ranks[target]]],Vector2(24,303),273,16,links.COLORS[target],4,HORIZONTAL_ALIGNMENT_LEFT)
			return
		_text("%s  ·  %s"%[links.form_name(target),links.progress(target)],Vector2(24,303),269,16,links.COLORS[target],4,HORIZONTAL_ALIGNMENT_LEFT)
		var need: int=links.missing(target)
		if need>0:
			var hint: String="追猎  "+r.Book.bug(need).bug
			if need in r.kit.adrift: hint="接回断节"
			elif need in r.kit.broken: hint="E  修复"+r.Book.name_of(need)
			elif r.kit.in_bag(need): hint="E  装备"+r.Book.name_of(need)
			_text(hint,Vector2(24,326),269,16,BONE_MUTED,4,HORIZONTAL_ALIGNMENT_LEFT)
		elif links.paired():
			_text("＋  "+links.NAMES[links.equipped[1]],Vector2(24,326),269,16,links.COLORS[links.equipped[1]],4,HORIZONTAL_ALIGNMENT_LEFT)
		return
	var i: int = links.recommended()
	var focus: Color = links.COLORS[i]
	_brush_wash(Vector2(132,291),Vector2(255,61),0.54)
	_text("C  组合生效   %d / %d" % [links.active_count(),links.SLOTS],Vector2(24,279),237,16,CHALK_GOLD,4,HORIZONTAL_ALIGNMENT_LEFT)
	_text("%s  ·  %s" % [links.NAMES[i],links.progress(i)],Vector2(24,302),254,15,focus,4,HORIZONTAL_ALIGNMENT_LEFT)

func _pillars(r, mid: float, index: int, boss: bool, t: float):
	var hunt = r.hunt
	var target_title := "回到中央" if not boss else "击败钳姬"
	if index >= 0:
		target_title = "%s方 · 击败%s" % [hunt.DIRECTIONS[index], hunt.NAMES[index]]
		if hunt.sites[index].stage == hunt.OPEN:
			target_title = "空格撞碎%s柱" % hunt.NAMES[index]

	# 顶部中央：彻底无框！纯净白字标题 + 手绘骨枝分隔纹 + 四枚哑光封蜡圆点
	var full_title := "破柱 %d/4 · %s" % [int(hunt.broken), target_title]
	_brush_wash(Vector2(mid, 28.0), Vector2(390.0, 44.0), 0.38)
	_text(full_title, Vector2(mid, 23.0), 460.0, 20, STARK_WHITE, 5)

	var fl_sz := Vector2(268.0, 27.0)
	draw_texture_rect_region(BONE_INK, Rect2(Vector2(mid - fl_sz.x * 0.5, 34.0), fl_sz), SRC_FLOURISH, Color(1.0, 1.0, 1.0, 0.92))

	for pi in 4:
		var psite: Dictionary = hunt.sites[pi]
		var pcol: Color = hunt.COLORS[pi]
		var ppos := Vector2(mid + (float(pi) - 1.5) * 18.0, 56.0)
		var is_cur: bool = pi == index
		draw_circle(ppos + Vector2(0.0, 1.0), 5.6, Color(DEEP_SOOT, 0.72))
		if psite.stage == hunt.BROKEN:
			draw_circle(ppos, 4.4, Color("#2f2c27", 0.90))
		elif psite.stage == hunt.OPEN:
			var pulse: float = 0.65 + 0.35 * sin(t * 9.0)
			draw_circle(ppos, 5.8, Color(CHALK_GOLD, 0.38 * pulse))
			draw_circle(ppos, 4.6, pcol.lerp(STARK_WHITE, 0.50))
		else:
			if is_cur:
				draw_circle(ppos, 6.0, Color(STARK_WHITE, 0.34))
			draw_circle(ppos, 4.6 if is_cur else 4.2, pcol.darkened(0.08) if is_cur else Color(pcol.darkened(0.16), 0.84))

func _clock_and_chain(r, t: float):
	var time_str := "%02d:%02d" % [int(t / 60.0), int(t) % 60]
	if r.survival != null:
		time_str = "首领  %d/%d" % [r.survival.slain,r.survival.ROUNDS]
	_text(time_str, Vector2(size.x - 22.0, 25.0), 120.0, 22, STARK_WHITE, 5, HORIZONTAL_ALIGNMENT_RIGHT)

	var chain: int = int(r.feedback.chain)
	var k_age: float = t - float(r.feedback.killed_at)
	if chain >= 2 and k_age < 1.1:
		var ca: float = 1.0 - smoothstep(0.8, 1.1, k_age)
		var c_px: int = 18 + roundi(3.0 * (1.0 - smoothstep(0.0, 0.18, k_age)))
		_text("连杀 %d" % chain, Vector2(size.x - 22.0, 52.0), 150.0, c_px, Color(STARK_WHITE, ca), 5, HORIZONTAL_ALIGNMENT_RIGHT)

func _boss_bar(r, mid: float, boss: bool):
	var hunt = r.hunt
	if not hunt.near_guard() and not boss:
		return
	var foe: Dictionary = hunt.sites[hunt.near].actor if hunt.near_guard() else r.enemy_mgr.boss
	if foe.is_empty() or float(foe.hp) <= 0.0:
		return
	var stunned: bool = str(foe.state) == "stun"
	var foe_name: String = str(hunt.NAMES[hunt.near]) if hunt.near_guard() else "铁颚裁断官 · 钳姬 09"
	var tip := "破防 · 集中火力" if stunned else "阶段 %d" % int(foe.get("phase", 1))
	var color := HP_CRIMSON
	if hunt.near_guard():
		tip = str(hunt.TIPS[hunt.near]) if str(foe.tier) == "guardian" else "冲撞或靠近自动攻击"
		if r.survival != null:
			foe_name = str(foe.name)
			if not hunt.hazards.is_empty():
				tip = str(hunt.TIPS[hunt.hazards.front().index])
		color = hunt.COLORS[hunt.near].darkened(0.14)
	elif not hunt.hazards.is_empty():
		tip = str(hunt.TECHNIQUES[hunt.hazards[0].index])
	var ratio: float = clampf(float(foe.hp) / maxf(1.0, float(foe.max_hp)), 0.0, 1.0)

	var compact: bool = "ink" in r
	if not compact:
		_brush_wash(Vector2(mid, 76.0), Vector2(410.0, 26.0), 0.52)
		_text("%s  ·  %s  ·  %d%%" % [foe_name, tip, ceili(ratio * 100.0)], Vector2(mid, 76.0), 440.0, 14, CHALK_GOLD if stunned else STARK_WHITE, 4)
	var b_rect := Rect2(mid - 196.0, 62.0 if compact else 86.0, 392.0, 32.0)
	var b_slot := _bone_hollow_slot(b_rect)
	draw_rect(b_slot, Color("#14110f", 0.94))
	if ratio > 0.001:
		var fill_col: Color = CHALK_GOLD if stunned else color
		draw_rect(Rect2(b_slot.position, Vector2(b_slot.size.x * ratio, b_slot.size.y)), fill_col)
		draw_rect(Rect2(b_slot.position, Vector2(b_slot.size.x * ratio, 2.5)), Color(1.0, 1.0, 1.0, 0.16))
	draw_texture_rect_region(BONE_INK, b_rect, SRC_BONE_BAR, Color.WHITE)
	if not hunt.near_guard():
		var mid_slot_x: float = roundf(b_slot.get_center().x)
		draw_line(Vector2(mid_slot_x, b_slot.position.y - 1.0), Vector2(mid_slot_x, b_slot.end.y + 1.0), Color(STARK_WHITE, 0.82), 2.0)

func _active_slot(r, mid: float, icon_y: float, key_y: float) -> void:
	var seg: Dictionary = r.actives.selected(r.centipede)
	if seg.is_empty():
		_text("装备武器后解锁", Vector2(mid, icon_y), 190, 16, BONE_MUTED)
		return
	var t := float(r.elapsed)
	var skills: Array = r.centipede.active_segments()
	var left: float = r.actives.remaining(seg.id, t)
	var cd: float = r.actives.durations.get(seg.id, 1.0)
	var selected := Vector2(mid - 71.0, icon_y - 1.0)
	var ready := left <= 0.0
	var flash := 1.0 - smoothstep(0.0, 0.21, t - float(r.actives.changed_at))
	var denied := 1.0 - smoothstep(0.0, 0.31, t - float(r.actives.denied_at))
	var id: String = seg.evolved if seg.evolved != "" else seg.id
	var ink := Color("#fff1c6") if ready else Color(0.74, 0.71, 0.66, 0.60)
	_brush_wash(Vector2(mid, icon_y), Vector2(271, 75), 0.68)
	Icons.Parts.fit(self, id, selected, 58.0 + flash * 6.0, t, 0.0, ink)
	if ready:
		MawArt._shine(self, selected + Vector2(15, -18), 21.0, 0.58 + 0.36 * sin(t * 4.0), Color.WHITE)
	else:
		_text("%.1f" % (ceilf(left * 10.0) * 0.1), selected, 68, 24, STARK_WHITE.lerp(HP_HIT, denied), 6)
		var ratio := clampf(1.0 - left / cd, 0.0, 1.0)
		draw_texture_rect_region(BONE_INK, Rect2(selected.x - 29, selected.y + 22, 58 * ratio, 6),
			Rect2(SRC_BRUSH_WASH.position, SRC_BRUSH_WASH.size * Vector2(ratio, 1.0)), CHALK_GOLD)
	var label := Vector2(mid + 30, icon_y - 12)
	_text(Catalog.active_name(seg) + "  Lv.%d" % r.centipede.active_rank(seg.id),
		label, 160, 18, Color("#ffe4a5") if ready else BONE_MUTED, 5)
	var subtitle := "滚轮切换  %d/%d" % [skills.find(seg) + 1, skills.size()] if skills.size() > 1 else "指向目标施放"
	_text(subtitle, label + Vector2(0, 24), 156, 14, STARK_WHITE, 4)
	_keycap("右键", Vector2(mid, key_y), Vector2(58, 25), 14)

func _actions(r) -> void:
	var cent = r.centipede
	var mid: float = size.x * 0.5
	var t: float = float(r.elapsed)
	var icon_y: float = size.y - 68.0
	var key_y: float = size.y - 24.0
	var gap_x := 164.0

	# 1. 左：冲刺飞翼骨印 + 空格残页键帽
	var dash_c := Vector2(mid - gap_x, icon_y)
	var dash_sz := Vector2(68.0, 55.0)
	var dash_dst := Rect2((dash_c - dash_sz * 0.5).round(), dash_sz)
	var charges: int = maxi(1, int(cent.dash_max_charges))
	var cur_charges: int = int(cent.dash_charges)
	var dash_partial: float = float(cent.dash_recharge_timer) / maxf(0.1, float(cent.dash_cooldown))
	var dash_vis_ratio: float = 1.0 if cur_charges > 0 else clampf(dash_partial, 0.0, 1.0)
	_draw_clipped_icon_fill(SRC_ICON_DASH, dash_dst, dash_vis_ratio, 0.34, Color.WHITE)
	if charges > 1:
		for ci in charges:
			var dp := Vector2(dash_c.x + (float(ci) - float(charges - 1) * 0.5) * 9.0, dash_dst.position.y - 8.0)
			draw_circle(dp, 2.4, STARK_WHITE if ci < cur_charges else Color(BONE_DIM, 0.38))
	_keycap("空格", Vector2(dash_c.x, key_y), Vector2(54.0, 25.0), 14)

	_active_slot(r, mid, icon_y, key_y)

	# 3. 右：百足盘绕骨印 + Q 残页键帽
	var coil_c := Vector2(mid + gap_x, icon_y - 1.0)
	var coil_sz := Vector2(60.0, 56.0)
	var coil_dst := Rect2((coil_c - coil_sz * 0.5).round(), coil_sz)
	var coil_ready: bool = cent.can_coil()
	var coil_ratio: float = clampf(float(cent.coil_charge) / maxf(1.0, float(cent.coil_max)), 0.0, 1.0)
	var coil_tint: Color = Color("#fff3d6") if coil_ready else Color.WHITE
	_draw_clipped_icon_fill(SRC_ICON_COIL, coil_dst, coil_ratio, 0.34, coil_tint)
	if not coil_ready and coil_ratio > 0.02:
		_text("%d%%" % floori(coil_ratio * 100.0), Vector2(coil_c.x, coil_dst.position.y - 11.0), 48.0, 11, BONE_MUTED, 4)
	elif coil_ready:
		_text("就绪", Vector2(coil_c.x, coil_dst.position.y - 11.0), 48.0, 11, CHALK_GOLD, 4)
	_keycap("Q", Vector2(coil_c.x, key_y), Vector2(40.0, 25.0), 14)

	var tip: String = str(r.nearby_interact_prompt())
	var finds = ui_ref.game.world_view.chambers
	var rooms = finds.hollows
	var quiet: bool = finds.reporting or rooms.looting or (rooms.reporting and not r.discoveries.hollows.last.has("nest"))
	var prompt := false
	if not tip.is_empty():
		tip = tip.replace("[F]", "F  ")
	elif not quiet and not r.paused and r.active:
		var seg: Dictionary = r.actives.selected(cent)
		if not seg.is_empty():
			if t - r.actives.changed_at < 2.1:
				tip = Catalog.active_desc(seg)
			elif t < INTRO_SECONDS and r.actives.casts == 0:
				prompt = true
				tip = "瞄准后按右键施放「%s」" % Catalog.active_name(seg)
	if not tip.is_empty():
		var tip_y := size.y - 134.0
		var tw: float = clampf(ceilf(face.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 48.0, 200.0, minf(size.x - 240.0, 864.0))
		_brush_wash(Vector2(mid, tip_y), Vector2(tw + 28.0, 30.0), 0.62)
		_text(tip, Vector2(mid, tip_y), tw, 16, STARK_WHITE, 5)
		if prompt:
			var mouse := Rect2(mid - tw * 0.5 - 14.0, tip_y - 18, 32, 36)
			draw_texture_rect_region(RIGHT_MOUSE, mouse, Rect2(0, 0, 128, 144))
			draw_texture_rect_region(RIGHT_MOUSE, mouse, Rect2(128, 0, 128, 144))
			draw_texture_rect_region(RIGHT_MOUSE, mouse, Rect2(256, 0, 128, 144), Color(CHALK_GOLD, 0.68 + 0.30 * sin(t * 6)))

	# 右下角：零框手撕羊皮 R 键帽 + 纯白「寻路」
	var sonar_on: bool = float(r.sonar_until) > t
	_keycap("R", Vector2(size.x - 86.0, key_y), Vector2(34.0, 24.0), 14)
	_text("声呐中" if sonar_on else ("声呐" if r.survival != null else "寻路"), Vector2(size.x - 20.0, key_y), 64.0, 16, CHALK_GOLD if sonar_on else STARK_WHITE, 5, HORIZONTAL_ALIGNMENT_RIGHT)
