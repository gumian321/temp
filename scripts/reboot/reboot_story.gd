extends RefCounted
## 《铁颚洞穴 · 蜕壳录》剧情对白、通讯提示、镇馆标本名录与暗巢手记数据。

const GUARDIAN_SPECIMENS := {
	"qinglong": {"name": "雷脊龙螈 · 01号", "direction": "东", "title": "东柱高压导电标本"},
	"zhuque": {"name": "炽羽蛾皇 · 02号", "direction": "南", "title": "南柱焦炉磷火母体"},
	"baihu": {"name": "断钢猎虎甲 · 03号", "direction": "西", "title": "西柱重刃突袭标本"},
	"xuanwu": {"name": "玄甲重鳌 · 04号", "direction": "北", "title": "北柱震波甲壳标本"},
}

const SPEAKERS := {
	"protagonist": {
		"name": "编号 47 · 千足",
		"title": "叛逃百足标本",
		"portrait": "protagonist",
		"color": Color("#9ff0ff"),
	},
	"sui": {
		"name": "穗 · 实习标本师",
		"title": "暗巢维护员",
		"portrait": "sui",
		"color": Color("#ffd891"),
	},
	"ling": {
		"name": "铃 · 黑市掘洞贩",
		"title": "夹层走私商",
		"portrait": "ling",
		"color": Color("#9ef0a8"),
	},
	"ironjaw": {
		"name": "钳姬 09 · 铁颚裁断官",
		"title": "第 1 层考官",
		"portrait": "officer",
		"color": Color("#ff8f73"),
	},
}

const STORY_BEATS := {
	"run_intro_ch1": [
		{
			"speaker": "sui",
			"line": "47 号，四方镇柱锁着升降闸！东侧雷脊龙螈、南侧炽羽蛾皇、西侧断钢猎虎甲、北侧玄甲重鳌——选一路打倒失控的镇馆标本，冲碎柱心！",
		},
		{
			"speaker": "protagonist",
			"line": "……我会咬穿暗脉，击碎拦路的虫群。四柱一倒，就回中央找钳姬。",
		},
	],
	"first_wall_break": [
		{
			"speaker": "sui",
			"line": "按 R 听听岩层回声。顺着裂缝冲开暗脉，深处可能藏着古裂藏金窟或育王巢——要是听见卵壳空响，记得先留条退路！",
		},
	],
	"first_vault_breach": [
		{
			"speaker": "sui",
			"line": "古裂岩门碎开了！里面的标本箱藏着高阶遗蜕，快把武器喂到满级试试「超武蜕变」吧！",
		},
	],
	"first_evolution": [
		{
			"speaker": "sui",
			"line": "天哪……你的体节竟然自己蜕变成全新形态了！学派说杂牌拼接只会崩溃，他们根本不懂活物的韧性。",
		},
	],
	"merchant_met": [
		{
			"speaker": "ling",
			"line": "嘘——小声点，47 号！只要铜币到位，违禁器官和保命药我都有。不过我一笔生意做完就钻洞跑路，被 09 号撞见可不是闹着玩的。",
		},
	],
	"boss_ironjaw_intro": [
		{
			"speaker": "ironjaw",
			"line": "编号 47。你以为毁了四具镇馆标本就能走？它们的烙印，现在全在我的双螯之下。",
		},
		{
			"speaker": "sui",
			"line": "小心她的黑铁金纹巨螯冲锋！引她撞碎场上的铜岩柱，趁她甲壳崩裂眩晕时立刻「百足盘绕」绞杀集火，落地的标本三钉也能打碎破阵！",
		},
	],
	"boss_ironjaw_phase2": [
		{
			"speaker": "ironjaw",
			"line": "甲壳裂了……有点意思！那就别怪我打开双螯全功率，把你工工整整剪成切片！",
		},
	],
	"boss_ironjaw_defeated": [
		{
			"speaker": "ironjaw",
			"line": "怎么可能……我明明按标准配方打磨了三年……你身上那些乱七八糟拼出来的体节，凭什么比我更强……",
		},
		{
			"speaker": "sui",
			"line": "47 号，铜窟的升降闸开了！我们先回暗巢修整，把新收录的标本记入手账——下一层「酸蚀育茧室」就在上面等着我们。",
		},
	],
}

const HUB_BARKS := {
	"default": [
		"油灯调暗一点……刚才 09 号巡检队从通风管上面走过去了。每次你在实战里首次击败奇虫、发现秘迹或觉醒超武，我都会记入「博物手账」并发你一笔铜币赏金！",
		"按 E 就能随时调整体节顺序：首段挂引信破甲，中段侧舷齐射，尾段借甩尾势能重创追兵。用滚轮选一节武器，朝指针按右键就能放招。每招各算各的冷却！",
		"出战前可以挑适合你的巡检强度。若是初次探洞，「标准」档最稳妥；等骨瓷和齿颚打磨锋利了，再去挑战高赏金的「猛烈」与「炼狱」吧。",
	],
	"after_ch1_clear": [
		"你从铜窟活着回来了……我把这一路见过的标本拓片都收进「博物手账」了。原来被判定为「残次品」的我们，也能把规则咬出缺口。",
		"上方「酸蚀育茧室」的通气阀传来甜甜的腐酸味……趁升降闸还在蓄压，不妨在手账里查查右键招式，看看还有哪些超武尚未点亮。",
		"刚才铃偷偷捎信说，她在高危矿层闻到了更多违禁遗蜕的味道。调高出战难度能带回更多铜币，但也千万小心她们的夹击！",
	],
}

static func speaker(id: String) -> Dictionary:
	return SPEAKERS.get(id, SPEAKERS["sui"])

static func guardian_name(id: String, fallback := "") -> String:
	if GUARDIAN_SPECIMENS.has(id):
		return str(GUARDIAN_SPECIMENS[id].name)
	return fallback if not fallback.is_empty() else id

static func beat(id: String) -> Array:
	return STORY_BEATS.get(id, [])

static func hub_bark(cleared_ch1: bool, index: int) -> String:
	var list: Array = HUB_BARKS["after_ch1_clear"] if cleared_ch1 else HUB_BARKS["default"]
	return str(list[posmod(index, list.size())])
