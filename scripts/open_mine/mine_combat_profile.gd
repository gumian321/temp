extends RefCounted

# Each entry is (health, outgoing damage) in the order of the playable floors.
const SCALES := [
	Vector2(1.00, 1.00), Vector2(1.85, 1.25), Vector2(3.20, 1.45),
	Vector2(5.40, 1.65), Vector2(7.20, 1.85), Vector2(6.80, 1.78),
	Vector2(8.60, 1.92), Vector2(11.00, 2.08), Vector2(14.00, 2.25)
]
const RESIDENTS := {
	"grunt": {"kind":"grunt", "hp":46.0, "speed":92.0, "contact":10.0},
	"runner": {"kind":"runner", "hp":62.0, "speed":150.0, "contact":11.0},
	"volatile_grub": {"kind":"runner", "hp":58.0, "speed":138.0, "contact":8.0, "heavy":28.0},
	"shooter": {"kind":"shooter", "hp":88.0, "speed":84.0, "contact":9.0, "shot":14.0},
	"sniper_moth": {"kind":"shooter", "hp":105.0, "speed":116.0, "contact":9.0, "heavy":28.0},
	"shield_linker": {"kind":"shooter", "hp":95.0, "speed":72.0, "contact":8.0},
	"web_spinner": {"kind":"shooter", "hp":95.0, "speed":86.0, "contact":9.0},
	"acid_bearer": {"kind":"shooter", "hp":110.0, "speed":82.0, "contact":10.0, "acid":16.0},
	"tail_biter": {"kind":"runner", "hp":98.0, "speed":146.0, "contact":11.0, "heavy":26.0},
	"iron_guard": {"kind":"guard", "hp":220.0, "speed":82.0, "contact":13.0, "heavy":28.0},
	"brood_sac": {"kind":"grunt", "hp":145.0, "speed":0.0, "contact":0.0},
	"elite": {"kind":"elite", "hp":560.0, "speed":98.0, "contact":16.0, "heavy":32.0}
}
const NAMED_HP := {
	"pit_shelf":560.0, "acid_warden":1850.0, "root_elite":4600.0, "spore_elite":5800.0,
	"magma_lord":16500.0, "jaw_den":18000.0, "queen_den":36000.0, "plague_weaver":68000.0
}
const WEAPON_RANGES := {
	"cleave":210.0, "blade":225.0, "orb":240.0, "gel_lash":245.0, "flare_claw":230.0,
	"basalt_guard":235.0, "pinch_kites":255.0, "spore":340.0, "tide_sickle":345.0,
	"shale_pit":350.0, "pool":360.0, "fault_spines":360.0, "stone_roller":370.0,
	"chain":375.0, "ember_helix":375.0, "rattle_chain":375.0, "shell":380.0,
	"gel_glob":380.0, "vigil_mine":380.0, "sanctuary":380.0, "prism":385.0,
	"lance":390.0, "roving_eye":390.0, "pressure_wave":390.0, "halochakram":390.0,
	"wraith_hook":390.0, "ossuary_mark":390.0, "hook_gust":395.0, "slipstream":450.0,
	"cinder_ray":455.0, "magma_lob":455.0, "mirror_ray":460.0, "nest":470.0,
	"shade_nest":470.0, "hunter":480.0, "sun_lance":490.0, "storm_fused":470.0,
	"blade_fused":470.0, "plague_fused":470.0, "brood_fused":470.0
}
const HEAD_RANGE := 420.0
const WEAVER_SAC_HP := 2200.0

const PIT_GUARDS := ["iron_guard", "grunt", "shooter"]
const ACID_PASSAGE := ["grunt", "acid_bearer", "runner", "shooter"]
const ACID_TRIANGLE := ["iron_guard", "shield_linker", "sniper_moth", "grunt"]
const WATCH := ["iron_guard", "sniper_moth", "sniper_moth", "grunt"]
const WEB := ["web_spinner", "tail_biter", "tail_biter", "runner"]
const DEN_GUARD := ["iron_guard", "shield_linker", "brood_sac", "volatile_grub"]
const RIFT_OUTER := ["iron_guard", "sniper_moth", "acid_bearer", "volatile_grub"]
const RIFT_DEEP := ["iron_guard", "iron_guard", "shield_linker", "sniper_moth", "brood_sac"]
const RIFT_MOLT := ["elite", "shield_linker", "tail_biter", "web_spinner"]
const ROOT_GUARD := ["iron_guard", "shield_linker", "sniper_moth", "tail_biter"]
const HUNT := ["web_spinner", "volatile_grub", "volatile_grub", "tail_biter", "runner"]
const SPORE_GUARD := ["iron_guard", "shield_linker", "acid_bearer", "sniper_moth"]
const SPORE_BROOD := ["brood_sac", "web_spinner", "tail_biter", "volatile_grub"]
const MAGMA_GUARD := ["iron_guard", "sniper_moth", "volatile_grub", "shield_linker"]
const WEAVER_FILTER := ["elite", "shield_linker", "sniper_moth", "web_spinner", "brood_sac"]
const ROOM_ROSTERS := {
	"pit_switch":["grunt", "grunt", "runner"], "pit_rail":PIT_GUARDS, "molt_first":PIT_GUARDS,
	"pit_shelf":["iron_guard", "volatile_grub", "runner", "runner"],
	"nest_west":ACID_PASSAGE, "acid_crossing":ACID_PASSAGE, "molt_edge":ACID_TRIANGLE,
	"east_beacon_n":ACID_TRIANGLE, "east_beacon_s":ACID_TRIANGLE,
	"acid_warden":["elite", "shield_linker", "acid_bearer", "acid_bearer"],
	"iron_outer":WATCH, "iron_gallery":WATCH, "iron_pocket":WEB, "molt_foundry":DEN_GUARD,
	"crystal_key":RIFT_OUTER, "crystal_cache":RIFT_OUTER, "nest_web":RIFT_OUTER,
	"crystal_core":RIFT_DEEP, "nest_deep":RIFT_DEEP, "pillar_south":RIFT_DEEP, "pillar_north":RIFT_DEEP,
	"molt_storm":RIFT_MOLT, "molt_tide":RIFT_MOLT, "molt_light":RIFT_MOLT,
	"mutation_nest":["elite", "web_spinner", "runner"],
	"root_lamp_w":ROOT_GUARD, "root_lamp_n":HUNT, "root_lamp_e":ROOT_GUARD,
	"spore_sample_n":SPORE_GUARD, "spore_sample_s":SPORE_BROOD, "spore_sample_e":SPORE_GUARD,
	"magma_iron_w":MAGMA_GUARD, "magma_iron_s":MAGMA_GUARD, "magma_lord":["elite", "shield_linker"],
	"weaver_filter_w":WEAVER_FILTER, "weaver_filter_s":WEAVER_FILTER,
	"weaver_forge":["iron_guard", "iron_guard", "shield_linker", "acid_bearer", "volatile_grub"]
}
const MUTATION_ROSTERS := {
	"A":["iron_guard", "shield_linker", "sniper_moth", "sniper_moth"],
	"B":["brood_sac", "volatile_grub", "volatile_grub", "web_spinner", "runner", "runner"],
	"C":["elite", "tail_biter", "tail_biter", "web_spinner", "acid_bearer"],
	"D":["iron_guard", "iron_guard", "shield_linker", "brood_sac", "sniper_moth"]
}
const IRONJAW_DRILL := [["grunt", "runner", "volatile_grub"], ["iron_guard", "web_spinner", "sniper_moth"]]
const RIFT_CARGO := ["tail_biter", "web_spinner", "runner", "runner"]

static func restored_hp(prior: Dictionary, legacy_max: float, current_max: float) -> float:
	var previous_max := float(prior.get("max_hp", legacy_max))
	var health := float(prior.get("hp", previous_max))
	if previous_max <= 0.0: return clampf(health, 0.0, current_max)
	return clampf(health / previous_max, 0.0, 1.0) * current_max
