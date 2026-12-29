extends "res://scripts/open_mine/mine_p3_work.gd"

func _job_spec(job: String) -> Dictionary:
	if run.cave.spec.act == 2:
		match job:
			"beacon": return {"name":"净化信标","duration":1.6,"priority":1}
			"seam": return {"name":"开采矿脉","duration":1.2,"priority":1}
			"drill": return {"name":"启动深层钻机","duration":1.8,"priority":1}
	return super._job_spec(job)

func _extra_site_action(site: Dictionary) -> Dictionary:
	if site.kind == "seam" and run.chapter.can_collect_seam(site): return _make("seam",site)
	return super._extra_site_action(site)

func _commit_extra(choice: Dictionary) -> bool:
	if choice.job == "seam": return run.chapter.collect_seam(choice.site)
	return super._commit_extra(choice)
