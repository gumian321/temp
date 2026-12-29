extends RefCounted

const BRANCHES := [
	{"name":"铁颚与掘进", "color":Color("#f6b775"), "nodes":[
		["sharp_jaw","锐利铁颚",3,"挖掘加速 15/30/45%，力竭速度保底 40/50/65%。"],
		["jaw_stamina","强健颚肌",3,"颚能上限和当前值各加 20/40/60。"],
		["rich_nose","富矿嗅觉",2,"亮矿出矿时有 15/30% 概率翻倍。"],
		["stone_feast","吞岩回能",1,"每啃开 10 格回 3 血及一半实耗颚能，最多回 5 颚能。"],
		["blast_dash","爆破冲刺",1,"至少剩 20% 颚能时耗 12 体炸岩，震晕墙后敌人 1.2 秒。"],
		["shrapnel_dig","碎岩弹幕",1,"每啃开 3 格，前方发射 3 枚各 18 伤害的穿甲碎岩。"],
		["breach_fury","破壁狂怒",1,"啃开或炸开岩格后 4 秒全武器攻频 +45%，头炮必暴击。"],
		["greed_overload","金囊过载",1,"每携带 10 铜，全伤害 +7%，挖岩耗体 -5%，最多 6 层。"],
	]},
	{"name":"神经与机动", "color":Color("#7ddcc0"), "nodes":[
		["tunnel_slide","通道滑行",3,"空矿道移速 +25/45/65%。"],
		["keen_feeler","敏锐触须",3,"声呐冷却 -15/30/45%，吸矿半径 +45/90/140。"],
		["haste_nerve","急速神经",3,"头炮与体节攻频 +8/16/24%。"],
		["light_dash","省力疾冲",1,"冲刺只耗 3 颚能，冷却 -25%。"],
		["static_dash","雷步回路",1,"冲刺释放 3 条连锁跳电。"],
		["sonar_mark","声呐猎标",1,"扫描波令命中的敌人显形，承伤 +25% 持续 6 秒。"],
		["volt_eel","闪电泥鳅",1,"空矿道连滑 0.6 秒后每秒回 4 颚能，冲刺擦敌导电并返还一半剩余冷却。"],
		["high_overclock","满能超频",1,"颚能至少 70% 时暴击率 +25 个百分点、攻频 +30%。"],
	]},
	{"name":"武装与共鸣", "color":Color("#b4a6f6"), "nodes":[
		["sharp_eyes","锐化复眼",3,"暴击率 +10/20/30 个百分点，暴伤为 2 倍。"],
		["tough_links","坚固链节",3,"武器体节耐久上限 +25/50/75%。"],
		["heavy_head","重颚主炮",3,"头炮伤害 +25/50/80%，满级追加两枚侧翼穿甲弹。"],
		["vanguard_edge","先锋压制",1,"先锋攻频加成升至 35%，先锋击杀回 3 颚能。"],
		["venom_tail","毒刺甩尾",1,"尾刺伤害加成升至 55%，附加 3 秒流血和 20% 减速。"],
		["link_amp","联动增幅",1,"每激活一对邻接联动，全身武器伤害 +12%，联动范围 +25%。"],
		["dual_resonance","双核共鸣",1,"同一节武器可以参与两组不同的物理邻接联动。"],
		["compact_core","精悍重装",1,"活体节不超过 5 时，相对 6 每少一节体节伤害 +15%（最多 60%），挖岩耗体 -20%。"],
	]},
	{"name":"甲壳与蜕生", "color":Color("#f08c99"), "nodes":[
		["thick_shell","重甲外壳",3,"头血上限 +20/45/75，全身减伤 6/12/18%。"],
		["regen_sap","再生体液",3,"脱战 4 秒后每秒回 2/4/6 头血，体节按比例修复。"],
		["glow_pouch","萤光矿囊",2,"活武器照亮 140/190 px，阵亡保底提升到 70/85%。"],
		["blood_feast","嗜血吞噬",1,"每次击杀回 4 颚能和 2 头血。"],
		["tail_turret","活尾炮台",1,"断落的活体节仍以 60% 攻频自动开火。"],
		["low_berserk","力竭狂战",1,"颚能不高于 30% 时减伤 +25%、全伤害 +35%。"],
		["sever_counter","断尾反杀",1,"断尾触发 140 px 冲击波和 3 秒无敌加速，接回时回复 40% 血、50% 颚能并齐射。"],
		["molt_revive","蜕壳免死",1,"每趟免死一次，击退敌人并恢复半血半颚能。在补给点重置。"],
	]},
]
const COSTS := [1, 2, 3]
const REQUIRED := [0, 3, 6]

var ranks := {}
var points := 0

func _init(saved: Dictionary = {}):
	ranks = saved.get("talents", {}).duplicate()
	points = maxi(0, saved.get("talent_points", 0))

static func tier(node_index: int) -> int:
	return 0 if node_index < 3 else (1 if node_index < 6 else 2)

func rank(id: String) -> int:
	return ranks.get(id, 0)

func invested(branch: int) -> int:
	var points_spent := 0
	for index in 8:
		points_spent += rank(BRANCHES[branch].nodes[index][0]) * COSTS[tier(index)]
	return points_spent

func eligible(branch: int, index: int) -> bool:
	if branch < 0 or branch >= BRANCHES.size() or index < 0 or index >= 8: return false
	var nodes: Array = BRANCHES[branch].nodes
	var depth := tier(index)
	return points >= COSTS[depth] and invested(branch) >= REQUIRED[depth] and rank(nodes[index][0]) < nodes[index][2] \
		and (depth != 2 or rank(nodes[13 - index][0]) == 0)

func learn(branch: int, index: int) -> bool:
	if not eligible(branch, index): return false
	var id: String = BRANCHES[branch].nodes[index][0]
	ranks[id] = rank(id) + 1
	points -= COSTS[tier(index)]
	return true

func reset():
	for branch in BRANCHES.size(): points += invested(branch)
	ranks.clear()
