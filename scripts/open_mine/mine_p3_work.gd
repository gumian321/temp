extends "res://scripts/open_mine/mine_act1_work.gd"

const DEPTH_WORK := {
	"blast_core":{"name":"取得爆破芯","duration":1.2,"priority":2},
	"blast_gate":{"name":"埋设爆破雷","duration":1.8,"priority":1},
	"pillar":{"name":"拆除共振卵柱","duration":1.5,"priority":1},
}

func _job_spec(job: String) -> Dictionary:
	return DEPTH_WORK[job] if DEPTH_WORK.has(job) else super._job_spec(job)

func _extra_site_action(site: Dictionary) -> Dictionary:
	var chapter = run.chapter
	match site.kind:
		"blast_core":
			if not chapter.events.has(site.id): return _make("blast_core",site)
		"blast_gate":
			if chapter.can_arm_gate(site): return _make("blast_gate",site)
		"pillar":
			if not chapter.pillar_broken(site.id): return _make("pillar",site)
	return super._extra_site_action(site)

func _commit_extra(choice: Dictionary) -> bool:
	match choice.job:
		"blast_core": return run.chapter.note_blast_core(choice.site)
		"blast_gate": return run.chapter.arm_gate(choice.site)
		"pillar": return run.chapter.break_pillar(choice.site.id)
	return super._commit_extra(choice)
