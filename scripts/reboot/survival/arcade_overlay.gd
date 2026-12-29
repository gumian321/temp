extends "res://scripts/reboot/hunt/hunt_overlay.gd"
## 百节蜕神只显示本局的成长和甲节，不打开 Hunt 的营地、拆卸损毁与结算。
const Data = preload("res://scripts/reboot/survival/survival_evo_data.gd")
const AdultArt=preload("res://scripts/reboot/survival/adult_art.gd")
const Adult=AdultArt.W
const STAGES := ["原型","异化 5","霸主 6","秘传成体","四节接力","双器嵌合","自由组合"]
var forge
var mixing:=false
var parts_to_try: Array=[]
var show_log:=false
var confirm_retreat:=false

func setup(host):
	forge=host.run.forge
	super.setup(host)
	name="SurvivalOverlay"

func _center(n: int,col: int=0) -> Color:
	if n in forge.adults: return forge.adults[n].tint
	return Data.HUE[Data.MAIN[n] if not col else Data.SUB[n]]

func _adult(w: Adult,p: Vector2,z: float,tint:=Color.WHITE):
	specimen.use(self,r,board)
	specimen.time=clock
	specimen.sample=true
	AdultArt.icon(specimen,w,p,z,-0.22,tint)
	specimen.finish()
	draw_set_transform_matrix(board)

func part(n: int,p: Vector2,w: float,col:=Color.WHITE):
	if n in forge.adults: _adult(forge.adults[n],p,1.14*w,col)
	else: super.part(n,p,w,col)

func letter(n: int,p: Vector2,w: float):
	var col:=_center(n)
	glow(p,w*1.46,col,0.24)
	if n in forge.adults:
		part(n,p,w)
		return
	var tex: AtlasTexture=Stage.crops[Book.symbol(n)]
	var safe:=minf(w,w*tex.region.size.aspect()*1.03)
	part(n,p,safe)

func first_hunt():
	heading("百 节 蜕 神","首只武器虫带着你选的搭档    ·    每三分钟迎战首领    ·    活过半小时")
	action("title","返回标题",Rect2(57,44,142,47))
	action("molt","试装演练   V",Rect2(1214,44,170,47),false,true,18,true)
	var n:=k.starter
	var col:=_center(n)
	var i:=Forms.group_of(n)
	var a: int=Data.NEXT[n]
	var partner: int=r.opening_choice if r.opening_choice else a
	var group:=Forms.partners(n)
	for j in 30:
		var m:=j+1
		var box:=Rect2(58+(j%6)*134,155+floori(j/6.0)*118,126,109)
		var over:=register("pick%d"%m,box)
		var at:=box.get_center()
		plaque(box,_center(m) if m==n or over else DIM,m==n or over)
		letter(m,at-Vector2(0,13),68 if m==n else 59)
		title(Book.name_of(m),at+Vector2(0,33),122,16,col if n==m else PAPER,3)
		draw_rect(Rect2(box.position+Vector2(8,8),Vector2(16,3)),_center(m))
	plaque(Rect2(889,155,494,581),col)
	title(Book.name_of(n),Vector2(1136,197),433,28,PAPER,4)
	title(Data.FAC[Data.MAIN[n]]+"    /    "+Data.FAC[Data.SUB[n]],Vector2(1136,234),434,17,col)
	letter(n,Vector2(1014,342),127)
	_adult(Adult.new(Forms.TRIOS[i]),Vector2(1249,343),148)
	title("→",Vector2(1131,341),58,33,GOLD)
	title("右键 · "+Book.bug(n).active,Vector2(1014,430),235,16,MUTE)
	title("秘传 · "+Forms.NAMES[i],Vector2(1252,430),232,17,Forms.COLORS[i])
	_text("自动    "+Book.STYLE[n],Vector2(920,479),448,17,PAPER)
	_text("异化    "+Data.MUTATION[n]+"    Lv.5",Vector2(920,518),448,17,MINT)
	_text("霸主    "+Data.APEX[n]+"    Lv.6",Vector2(920,555),448,17,col)
	paragraph(Data.TRAIT[n],Vector2(921,590),421,16,MUTE,22)
	title("秘传配方",Vector2(1136,659),380,16,GOLD)
	title(Forms.recipe(i),Vector2(1136,695),473,19,PAPER)
	_text("首猎缴获",Vector2(60,779),180,19,GOLD)
	var paths: Array=[a]
	for peer in group:
		if peer not in paths: paths.append(peer)
	for j in paths.size():
		var m: int=paths[j]
		action("next%d"%m,Book.name_of(m),Rect2(175+j*198,750,187,55),false,true,18,partner==m)
	var kind:=Data.reaction(n,partner)
	var route:=Book.name_of(n)+" → "+Book.name_of(partner)
	var extra: String=Data.LINK[kind]+"，"+Data.WORK[kind] if kind else "同套秘传，升至 5 级后可以嵌合"
	_text(route+"    "+extra,Vector2(60,840),822,17,MINT)
	action("start","进入虫潮    ↵",Rect2(889,762,494,76),true,true,27)
	title("WASD 移动    ·    自动攻击    ·    右键出招",Vector2(1136,865),498,16,MUTE)

func _cycle_prey(direction: int):
	r.set_start(1+posmod(k.starter-1+direction,30))
	r.opening_choice=0

func _card_n(id: String) -> int:
	return int(id.substr(1)) if id.begins_with("H") else 0

func _overload(lv: int) -> String:
	var text:="过载 · 基础伤害 +20%。"
	if Data.base_size(lv+1)>Data.base_size(lv): text+="攻击范围扩大。"
	var next:=Data.overdrive_hits(lv+1)
	if next>Data.overdrive_hits(lv):
		text+="追击提升至 %d 次。"%next if next<=Data.EXTRA_LIMIT else "强化全部 %d 次追击。"%Data.EXTRA_LIMIT
	elif next<Data.EXTRA_LIMIT:
		text+="再升一级多一次追击。"
	return text

func choice():
	heading("择 器 蜕 壳",r.reason+"    ·    5 级异化    ·    两件异化猎器接通时，双方直升 6 级霸主")
	for j in k.hand.size():
		var key:=k.hand[j]
		var n:=_card_n(key)
		var lv: int=forge.weapon_grade(n)
		var col:=_center(n) if n else MINT
		var box:=Rect2(84+431*j,166,408,485)
		var over:=register("take%d"%j,box)
		var p:=box.get_center()
		plaque(box,col,over)
		keycap(str(j+1),box.position+Vector2(34,31),34,over)
		var label: String="新猎器" if not lv else ("强化" if lv<4 else ("异化" if lv==4 else ("霸主" if lv==5 else "过载")))
		if not n: label="基因  ·  "+Book.TYPES[Book.card(key).type]
		title(label,p-Vector2(0,201),252,19,col)
		var art: String=key
		if n: art="A%02d"%n if lv>=4 else Book.specific(n)[1 if lv in [2,3] else 0]
		if n in forge.adults:
			glow(p-Vector2(0,89),227,col,0.26)
			_adult(forge.adults[n],p-Vector2(0,89),147)
		else: draw_texture_rect(Stage.crops[art],Rect2(p-Vector2(147,170),Vector2(294,156)),false)
		if n and n not in forge.adults:
			var icon:=p+Vector2(-145,-45)
			wash(icon,87,76,0.85)
			letter(n,icon,70)
		var head: String=forge.weapon_name(n) if n else Book.card(key).name
		title(head,p+Vector2(0,10),385,28,PAPER,4)
		var msg: String
		if n in forge.adults:
			var w: Adult=forge.adults[n]
			title("完全变态    ·    Lv.%d → %d"%[lv,lv+1],p+Vector2(0,54),360,18,col)
			msg="强化成体的攻击力。"+("再升一级追加一次追击。" if w.excess%2==0 else "追加一次追击。")
			if w.excess>=12: msg="强化成体和全部六次追击的伤害。"
			msg+="右键 · "+w.ult+"。"
		elif n:
			var rise:=lv==4 and bool(forge.resonant(n))
			var text: String=Data.FAC[Data.MAIN[n]]+"    ·    "+("Lv.%d → %d"%[lv,6 if rise else lv+1] if lv else ("装入新节" if k.free_socket(n)>=0 else "放入背包"))
			title(text,p+Vector2(0,54),360,18,col)
			if not lv:
				var slot:=k.free_socket(n)
				var prev: int=k.slots[slot-1] if slot>0 else 0
				var law:=Data.reaction(prev,n)
				msg=Book.STYLE[n]+"。"+("与"+Book.name_of(prev)+"相邻可触发"+Data.LINK[law]+"，"+Data.WORK[law]+"。" if law else "可在整备中调整相邻顺序。")
				if n==r.hunters.opening and not r.hunters.encounters and not k.route and k.target<0:
					title("首猎也能缴获  ·  同名再升两级",p+Vector2(0,198),357,17,GOLD)
				elif n==forge.wished(): title("当前追踪",p+Vector2(0,198),340,17,MINT)
			elif lv<=3: msg="伤害增加 30%，攻击速度增加 10%。5 级自动觉醒「"+Data.MUTATION[n]+"」。"
			elif lv==4: msg="自动觉醒「"+Data.MUTATION[n]+"」。"+("相邻共鸣，直升 6 级「"+Data.APEX[n]+"」。" if rise else "与相邻的 5 级猎器接通，双方可直升霸主。")
			elif lv==5: msg="基因催化 · "+Data.APEX[n]+"。"+Data.TRAIT[n]+"。"
			else: msg=_overload(lv)
		else:
			title("本局生效",p+Vector2(0,54),364,17,col)
			msg=Book.card(key).text
		paragraph(msg,box.position+Vector2(35,337),328,18,PAPER,29)
	action("reroll","重抽   R    × %d"%k.rerolls,Rect2(554,687,332,56),false,k.rerolls>0,19)
	action("recipes","串联与秘传   C",Rect2(265,687,265,56))
	action("bag","整备与嵌合   E",Rect2(910,687,265,56))
	_strip(806,false)

func _strip(y: float,editing: bool):
	var count:=k.slots.size()
	var step:=minf(132.0,1310.0/maxi(1,count))
	var h:=98.0 if editing else 76.0
	var center:=Vector2(720-step*(count-1)/2.0,y)
	var ghost:Array=k.slots.duplicate()
	var held:=drag_id if drag_active else moving
	var target:=_cell(hit)
	var ghost_msg:=""
	var place:=k.mount_index(held)
	if editing and held and target>=0 and target<count and place!=target:
		if place>=0: ghost[place]=ghost[target]
		ghost[target]=forge.root_of(held)
	for i in count:
		var at:=center+Vector2(i*step,0)
		var seq: Array=forge.at(i)
		var n:=k.slots[i]
		var box:=Rect2(at-Vector2(step*0.45,h*0.50),Vector2(step*0.90,h))
		var over:=false
		if editing: over=register("body%d"%i,box) or target==i
		var tint:=_center(n) if n else DIM
		plaque(box,tint,over or inspect in seq)
		if n:
			if seq.size()==2:
				for j in 2: letter(seq[j],at+Vector2((j-0.5)*36,-10),43)
			else: letter(n,at+Vector2(0,-10),51 if editing else 41)
			var name: String="共生" if seq.size()==2 else forge.weapon_name(n)
			title(name,at+Vector2(0,h*0.28),115,15,tint)
			if seq.size()!=2: title(str(forge.weapon_grade(n)),at+Vector2(39,-h*0.30),32,16,GOLD,4)
		else: title("空节",at,109,17,MUTE)
		title(str(i+1),at+Vector2(-43,-h*0.31),24,15,GOLD)
		if i>=count-1: continue
		var before: int=r.evolution.net.sockets[i]
		var law:=0
		for a in forge.pack(ghost[i]):
			for b in forge.pack(ghost[i+1]):
				if not law: law=Data.reaction(a,b)
		var middle:=at+Vector2(step*0.5,0)
		var color:=MINT if law else DIM
		if law!=before:
			color=GOLD if law else RUST
			ghost_msg+="  %d→%d  %s"%[i+1,i+2,Data.LINK[law] if law else "将断开"]
		if law or before:
			draw_line(middle-Vector2(11,1),middle+Vector2(11,1),color,2)
			title(Data.LINK[law] if law else "断开",middle-Vector2(0,h*0.5+17),128,15,color,3)
		if editing and forge.can_fuse(i,i+1)=="":
			var full: bool=seq.size()+forge.at(i+1).size()==3
			action("fuse%d"%i,"蜕神 · 1 核" if full else "嵌合",Rect2(middle.x-57,y+h*0.5+5,114,40),true,true,16)
	if ghost_msg: title("松开后"+ghost_msg,Vector2(720,y-98),1270,17,GOLD,4)

func _preview_transform(bounds: Rect2) -> Transform2D:
	var count: int=r.centipede.segment_count()
	var z:=minf((bounds.size.x-38)/(Stage.PREVIEW_STEP*count+225.0),(bounds.size.y-12.0)/281.0)
	return board*Transform2D(0,Vector2.ONE*z,0,bounds.get_center()+Vector2(-11.0,10.0)*z)

func equipment():
	if mixing:
		_mixing_board()
		return
	var n: int=inspect if inspect in k.durability else (k.focus if k.focus else k.live.front())
	n=forge.weapon(n)
	var seq: Array=forge.pack(n)
	var i:=k.mount_index(n)
	heading("百 节 整 备","拖动武器交换甲节    ·    相邻两件 5 级可嵌合    ·    再接一件 5 级，消耗一枚晶核完全变态")
	action("resume","返回选牌   E" if back_to=="cards" else "继续战斗   E",Rect2(1192,40,190,52),true)
	_text("蜕神晶核   × %d"%forge.cores,Vector2(61,64),248,21,GOLD)
	plaque(Rect2(60,148,739,308),GOLD)
	var mat:=_preview_transform(Rect2(60,157,739,298))
	model.preview(self,r,mat,clock,false,drag_id if drag_active else 0)
	draw_set_transform_matrix(board)
	var space: Transform2D=board.affine_inverse()*mat
	for j in model.points.size():
		var point: Vector2=space*model.points[j]
		var w:=clampf(space.x.length()*Stage.PREVIEW_STEP,33.0,69.0)
		var chosen:=register("segment%d"%j,Rect2(point-Vector2(w,w)*0.5,Vector2(w,w)))
		if chosen or j==i: glow(point,w*1.42,GOLD,0.42)
		wash(point-Vector2(0,26),38,28,0.85)
		title(str(j+1),point-Vector2(0,26),33,16,GOLD if j==i else PAPER,4)
	_text("甲节   %d / 10      猎器   %d      已接通   %d 处"%[k.slots.size(),k.hotbar.size(),r.evolution.net.links],Vector2(82,171),677,16,MUTE)
	plaque(Rect2(821,148,561,308),_center(n))
	var label: String=forge.label(n)
	title(label,Vector2(1101,183),521,24,_center(n))
	if seq.size()==3:
		var w: Adult=forge.adults[n]
		var type: String="秘传" if w.secret>=0 else "自由组合"
		var src:=PackedStringArray()
		for part_id in seq: src.append(Book.name_of(part_id))
		var location: String="背包" if i<0 else "第 %d 节"%(i+1)
		title("%s  ·  完全变态    Lv.%d    /    %s"%[type,forge.weapon_grade(n),location],Vector2(1101,221),510,17,GOLD)
		title(" ＋ ".join(src),Vector2(1101,255),510,16,MUTE)
		paragraph("普攻 · "+w.description()+"。",Vector2(847,288),502,18,PAPER,25)
		_text("右键 · "+w.ult+"     "+("每 6 秒" if r.arms.left(n)<=0.0 else "%.1f 秒后就绪"%r.arms.left(n)),Vector2(847,358),508,18,w.tint)
	else:
		for j in seq.size():
			var m: int=seq[j]
			var x:=1101+(j-(seq.size()-1)*0.5)*174
			action("gear%d"%m,Book.name_of(m)+"  "+str(forge.grade[m])+"级",Rect2(x-85,212,170,39),false,true,16,m==n)
		var status: String=Data.FAC[Data.MAIN[n]]+" · "+Data.FAC[Data.SUB[n]]+"    "+("背包" if i<0 else "第 %d 节"%(i+1))
		_text(status,Vector2(847,278),510,16,MUTE)
		var info: String=Book.STYLE[n]+"。"
		if forge.grade[n]>=6: info+=Data.TRAIT[n]+"。"
		elif forge.grade[n]>=5: info+="自动异化 · "+Data.MUTATION[n]+"。"
		else: info+="再升 %d 级自动异化。"%(5-forge.grade[n])
		paragraph(info,Vector2(847,314),500,17,PAPER,25)
	action("focus","设为右键",Rect2(842,390,158,44),false,i>=0,17,k.focus==n)
	if k.sandbox: action("mix","自选三件",Rect2(1012,390,163,44),true,true,17)
	else: action("stow","卸至背包" if i>=0 else "选节装回",Rect2(1012,390,163,44),false,i<0 or seq.size()<k.live.size(),17)
	action("recipes","串联图谱  C",Rect2(1187,390,173,44),false,true,17)
	_strip(567,true)
	if not (drag_active or moving):
		var hint:="身体和下方甲节都能拖动。点选武器，再点目标甲节也能换位。"
		if i>=0 and i+1<k.slots.size() and k.slots[i+1]:
			var kind: int=r.evolution.net.sockets[i]
			var feed: String=forge.can_fuse(i,i+1)
			hint=("第 %d → %d 节     "%[i+1,i+2])+Data.LINK[kind]+("  ·  "+Data.WORK[kind] if kind else "  ·  试试换个顺序")+("    "+feed if feed else "    可以合体")
		if hit.begins_with("fuse"):
			var index:=int(hit.substr(4))
			var parts: Array=forge.at(index)+forge.at(index+1)
			if parts.size()==2:
				hint="嵌合保留至本局结束    ·    双招保留，伤害 ×1.35，同节接力间隔减半    ·    后一节腾空"
			elif parts.size()==3:
				var result:=Adult.new(parts)
				hint="消耗 1 枚晶核，本局不能拆分    ·    合为 "+result.title+"    ·    普攻 "+Adult.ACTION[result.kind]+"    ·    右键 "+result.ult
		title(hint,Vector2(719,479),1282,16,GOLD if hit.begins_with("fuse") else MUTE)
	if k.sandbox:
		for j in STAGES.size():
			action("sample%d"%j,STAGES[j],Rect2(65+j*189,691,178,53),false,true,18,k.sample_stage==j)
		action("prev","‹  上一件",Rect2(65,792,183,54))
		action("next","下一件  ›",Rect2(259,792,183,54))
		action("launch","用这件开局",Rect2(995,792,381,54),true,true,21)
		title("试装等级只在练习中有效",Vector2(710,816),542,18,MINT)
	else:
		_bag()
		action("retreat","确认撤离" if confirm_retreat else "结束本局",Rect2(61,796,165,50),confirm_retreat)
		action("history","收起卡牌" if show_log else "本局卡牌  Tab",Rect2(242,796,197,50),false,true,17)
		action("light",game._bloom_caption(),Rect2(456,796,166,50))
		action("shift","空节挪到尾部",Rect2(642,796,193,50),false,0 in k.slots,17)
		action("resume2","返回选牌    ↵" if back_to=="cards" else "继续战斗    ↵",Rect2(1031,790,348,62),true,true,22)

func _mixing_board():
	heading("自 选 三 件","点选三件猎器预览完全变态    ·    再点一次取消选中    ·    仅用于试装")
	model.handles.clear()
	action("cancel_mix","返回   Esc",Rect2(1192,40,190,52),false)
	for id in range(1,31):
		var box:=Rect2(58+((id-1)%6)*134,155+((id-1)/6)*118,126,109)
		var marked:=parts_to_try.find(id)
		var tint: Color=Data.HUE[Data.MAIN[id]]
		var over:=register("material%d"%id,box)
		plaque(box,tint if marked>=0 or over else DIM,marked>=0 or over)
		var p:=box.get_center()
		if marked>=0: glow(p,93,tint,0.38)
		super.part(id,p-Vector2(0,14),56)
		title(Book.name_of(id),p+Vector2(0,33),122,16,tint if marked>=0 else PAPER,3)
		if marked>=0: keycap(str(marked+1),box.position+Vector2(18,19),26,true)
	var complete:=parts_to_try.size()==3
	var w:=Adult.new(parts_to_try) if complete else null
	var col:=w.tint if complete else GOLD
	plaque(Rect2(889,155,494,581),col)
	title("已选  %d / 3"%parts_to_try.size(),Vector2(1136,199),461,20,GOLD)
	var names:=PackedStringArray()
	for id in parts_to_try: names.append(Book.name_of(id))
	title(" ＋ ".join(names),Vector2(1136,243),464,17,PAPER)
	if complete:
		glow(Vector2(1136,395),267,col,0.25)
		_adult(w,Vector2(1136,395),231)
		title(("秘传" if w.secret>=0 else "自由组合")+"  ·  "+w.title,Vector2(1136,536),461,25,col)
		paragraph(w.description()+"。",Vector2(930,582),409,18,PAPER,29)
		title("右键 · "+w.ult,Vector2(1136,686),461,20,GOLD)
	else:
		title("还差 %d 件猎器"%(3-parts_to_try.size()),Vector2(1136,412),456,26,MUTE)
		title("相同的三件材料，顺序不影响成品",Vector2(1136,465),468,17,PAPER)
	action("clear_mix","清空",Rect2(59,786,178,56))
	action("test_mix","试装成品    ↵",Rect2(997,786,383,56),true,complete,21)

func _try_mix():
	if parts_to_try.size()!=3: return
	var stage:=3 if Data.secret(parts_to_try)>=0 else 6
	game.start_survival(parts_to_try[0],stage,0,parts_to_try.slice(1))

func _bag():
	_text("背包",Vector2(69,716),107,19,GOLD)
	var slot := 0
	if show_log:
		var info:=PackedStringArray()
		for id in k.ranks:
			if id[0] not in ["W","A"]: info.append(Book.card(id).name+" ×"+str(k.ranks[id]))
		paragraph("    ".join(info) if info else "还没有选过通用卡牌。",Vector2(183,697),1165,17,PAPER,24)
		return
	var reserve:=k.durability.keys().filter(func(n): return k.in_bag(n) and n==forge.root_of(n))
	var stride:=minf(60.0,1190.0/maxi(1,reserve.size()))
	for n in reserve:
		var p:=Vector2(188+slot*stride,709)
		var over:=register("inspect%d"%n,Rect2(p-Vector2(stride*0.48,32),Vector2(stride*0.96,71)))
		if over or inspect in forge.pack(n): glow(p,83,_center(n))
		letter(n,p,minf(stride*0.83,45))
		title(str(forge.weapon_grade(n)),p+Vector2(0,33),55,15,GOLD)
		slot+=1
	if slot==0:
		_text("暂时没有备用猎器。十节装满时，新猎器会放在这里。",Vector2(188,716),1148,17,MUTE)

func _hunter_hud(at: Vector2) -> float:
	if r.quarry.is_empty():
		var due: float=r.next_quarry-r.hunt.tide.age(r.elapsed)
		if due<=12.0:
			var hint: String="武器虫来袭  ·  %d 秒"%ceili(maxf(0.0,due))
			if not r.hunters.encounters and not k.route and k.target<0:
				hint="首猎  "+Book.name_of(r.hunters.opening)+"   ·   %d 秒"%ceili(maxf(0.0,due))
			title(hint,at,302,17,GOLD,4)
		return 97.0
	var e: Dictionary=r.quarry.values().front()
	var n: int=e.prey
	if r.marked: arrow(r.marked,GOLD,0.0)
	var status: String="缴获 "+Book.name_of(n)+("  +2 级" if forge.grade[n] else "  Lv.2")
	var col:=GOLD
	if e.hp<=0:
		status="回收中  ·  "+Book.name_of(n)
		col=MINT
	elif e.state in ["aim_rush","rush"]:
		status="瞄准中" if e.attack_at-r.elapsed>r.Hunters.LOCK else "突袭  ·  横移闪避"
		col=Color("#ff9473")
	elif e.state=="windup":
		status=("连招  ·  " if e.combo>1 else "躲开  ·  ")+Book.name_of(n)
		col=Color("#ff9473")
	elif e.state in ["stun","open"]:
		status="破绽  ·  反击"
		col=MINT
	wash(at+Vector2(0,19),318,86,0.88)
	super.part(n,at+Vector2(-102,14),53)
	title("精英  ·  "+e.name,at+Vector2(21,0),232,18,PAPER,4)
	title(status,at+Vector2(21,28),238,17,col,4)
	draw_rect(Rect2(at+Vector2(-119,47),Vector2(238,4)),COAL)
	draw_rect(Rect2(at+Vector2(-119,47),Vector2(238*clampf(e.hp/e.max_hp,0,1),4)),GOLD)
	return 143.0

func hud():
	belt()
	var evo=r.evolution
	var n:=k.focus
	var now: float=r.elapsed
	var seq: Array=forge.pack(n)
	var col:=_center(n)
	var text: String=Book.name_of(n)+"   ·   右键 "+Book.bug(n).active
	if seq.size()==3:
		var w: Adult=forge.adults[n]
		var cd: float=r.arms.left(n)
		text=w.title+"   ·   "+("右键 "+w.ult if cd<=0.0 else "奥义 %.1f 秒"%cd)
		if cd>0.0: col=MUTE
	elif n and forge.grade[n]>=5:
		text=(Data.APEX[n] if forge.grade[n]>=6 else Data.MUTATION[n])+"   ·   右键 "+Book.bug(n).active
	wash(Vector2(720,754),479,43,0.83)
	title(text,Vector2(720,754),630,18,col,4)
	var right:=Vector2(1180,26)
	wash(right,315,56,0.79)
	title("击杀 %d     反爆 %d%%"%[r.kills,evo.heat],right,288,17,PAPER,4)
	draw_rect(Rect2(1068,43,224,3),COAL)
	draw_rect(Rect2(1068,43,2.24*evo.heat,3),RUST)
	var combo_y:=97.0
	if k.sandbox:
		title("试装 · "+STAGES[k.sample_stage]+"    E 切换形态",right+Vector2(0,42),302,16,MINT,4)
	else:
		combo_y=_hunter_hud(right+Vector2(0,42))
	if evo.net.name_until>now:
		title(evo.net.last_name,Vector2(1180,combo_y),376,17,MINT,4)
	if r.ping and now<r.ping_until and r.ping!=r.marked: arrow(r.ping,MINT,59.0)
	if k.hotbar.size()<=10:
		_text("右键  释放当前招式",Vector2(25,812),270,17,PAPER,HORIZONTAL_ALIGNMENT_LEFT,4)
		_text("滚轮  切换猎器",Vector2(25,838),270,15,MUTE,HORIZONTAL_ALIGNMENT_LEFT,4)
		for j in k.slots.size()-1:
			if forge.can_fuse(j,j+1)=="":
				title("E 可嵌合    第 %d 和 %d 节"%[j+1,j+2],Vector2(1285,843),295,17,GOLD,4)
				break

func result():
	var a: Dictionary=r.report
	var verdict: String="洞 窟 称 神" if a.victory else ("收 甲 撤 离" if a.retreat else "蜕 壳 未 竟")
	heading(verdict,"百节蜕神     ·     "+r.survival.clock(a.elapsed)+" / 30:00     ·     击杀 %d     ·     首领 %d / 9"%[r.kills,r.survival.slain])
	plaque(Rect2(82,158,1276,375),GOLD)
	model.preview(self,r,_preview_transform(Rect2(103,167,1234,354)),clock)
	draw_set_transform_matrix(board)
	title(r.evolution.names(),Vector2(720,509),1203,20,GOLD,4)
	var tiles: Array=[
		["猎器",a.collected],["嵌合",a.assembled],["霸主",a.apex],["完全变态",a.terminals],
		["接力追击",a.chains],["最高跳数",a.depth],["右键奥义",a.ultimates],["过热反爆",a.heat]]
	for i in tiles.size():
		var p:=Vector2(160+160*i,614)
		title(tiles[i][0],p,150,18,MUTE)
		title(str(tiles[i][1]),p+Vector2(0,45),148,31,GOLD if tiles[i][1] else DIM)
	title("武器虫缴获  %d     猎器虫卵  %d     升级选牌  %d     本局培养的器官不带入下一局"%[a.bounties,a.eggs,k.turn],Vector2(720,715),1218,17,MUTE)
	action("title","返回标题",Rect2(362,784,304,64))
	action("again","再来一局   ↵",Rect2(693,784,374,64),true,true,22)

func _cell(id: String) -> int:
	if id.begins_with("segment"): return int(id.substr(7))
	return super._cell(id)

func _try_on(n: int,i := -1):
	moving=0
	if n not in k.durability: return
	inspect=n
	if k.mount_index(n)!=i and not r.equip(n,i): note("不能装在这一节")

func _back():
	moving=0
	confirm_retreat=false
	if r.overlay=="kit" and back_to=="cards":
		r.overlay=back_to
		back_to=""
	elif r.overlay=="kit" and k.sandbox:
		game.start_survival(k.starter)
		return
	else: super._back()
	tick(0.0)

func activate(id: String):
	if id.is_empty(): return
	if mixing:
		if id=="cancel_mix": mixing=false
		elif id=="clear_mix": parts_to_try.clear()
		elif id=="test_mix":
			_try_mix()
			return
		elif id.begins_with("material"):
			var n:=int(id.substr(8))
			if n in parts_to_try: parts_to_try.erase(n)
			elif parts_to_try.size()<3: parts_to_try.append(n)
			else: parts_to_try[2]=n
		tick(0.0)
		return
	if id=="mix" and k.sandbox:
		mixing=true
		moving=0
		parts_to_try=[k.starter]
		tick(0.0)
		return
	if id!="retreat": confirm_retreat=false
	if id=="title":
		game.show_title()
		return
	elif id=="again":
		game.start_survival(k.starter)
		return
	elif id=="molt":
		game.start_survival(k.starter,3)
		return
	elif id in ["prev","next","molt_prev","molt_next"] and k.sandbox:
		game.start_survival(1+posmod(k.starter-1+(-1 if "prev" in id else 1),30),k.sample_stage)
		return
	elif id.begins_with("sample"):
		game.start_survival(k.starter,int(id.substr(6)))
		return
	elif id=="launch":
		var first:=k.starter
		var host=game
		host.start_survival(first)
		host.run.start_first_hunt()
		return
	elif id.begins_with("pick"):
		r.set_start(int(id.substr(4)))
		r.opening_choice=0
	elif id.begins_with("next"):
		r.opening_choice=int(id.substr(4))
	elif id=="start": r.start_first_hunt()
	elif id=="recipes": game.open_survival_guide()
	elif id=="bag":
		back_to=r.overlay
		r.overlay="kit"
		show_log=false
	elif id.begins_with("take"): r.pick_level_choice(int(id.substr(4)))
	elif id=="reroll": r.repeat_hand()
	elif id in ["resume","resume2"]:
		if back_to=="cards": _back()
		else: r.resume()
	elif id=="retreat":
		if confirm_retreat: r.retire()
		else:
			confirm_retreat=true
			note("再按一次结束本局")
	elif id=="history": show_log=not show_log
	elif id=="light": game.cycle_bloom()
	elif id=="shift":
		var free:=0
		for i in k.slots.size():
			if not k.slots[i]: continue
			if i!=free: r.equip(k.slots[i],free)
			free+=1
		moving=0
	elif id=="stow":
		var i:=k.mount_index(inspect)
		if i>=0:
			if r.equip(0,i): inspect=k.live.front()
		elif k.free_socket(inspect)>=0: r.equip(inspect)
		else: moving=inspect
	elif id=="focus":
		inspect=forge.weapon(inspect)
		r.select_slot(k.hotbar.find(inspect))
		forge.desired=inspect
		moving=0
		note("当前右键和优先强化 · "+forge.weapon_name(inspect))
	elif id.begins_with("gear"):
		inspect=forge.weapon(int(id.substr(4)))
		moving=0
	elif id.begins_with("inspect"):
		inspect=int(id.substr(7))
		moving=inspect if moving!=inspect else 0
	elif _cell(id)>=0: _pick_cell(_cell(id))
	elif id.begins_with("fuse"):
		var i:=int(id.substr(4))
		if r.fuse(i,i+1):
			moving=0
			inspect=k.slots[i]
			note(forge.label(inspect)+"   ·   后一节已空出")
	elif id.begins_with("slot"): r.select_slot(int(id.substr(4)))
	tick(0.0)

func open_bag():
	back_to=""
	confirm_retreat=false
	show_log=false
	super.open_bag()

func handle(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if mixing:
			if key in [KEY_ESCAPE,KEY_E]: activate("cancel_mix")
			elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _try_mix()
			return true
		if r.overlay=="intro" and key in [KEY_UP,KEY_DOWN]:
			_cycle_prey(-6 if key==KEY_UP else 6)
			return true
		if key==KEY_TAB:
			if r.overlay=="": open_bag()
			if r.overlay=="kit": show_log=not show_log
			return true
		if r.overlay=="cards" and key==KEY_E:
			activate("bag")
			return true
		if r.overlay=="kit" and key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			activate("resume")
			return true
		if r.overlay=="kit" and key==KEY_ESCAPE and moving:
			moving=0
			return true
	return super.handle(event)
