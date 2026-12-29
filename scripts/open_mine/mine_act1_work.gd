extends "res://scripts/open_mine/mine_p1_work.gd"

func _job_spec(job: String) -> Dictionary:
	if job == "beacon": return {"name":"校准照明信标","duration":1.6,"priority":1}
	if job == "shaft": return {"name":"钻穿升降井","duration":1.5,"priority":1}
	return super._job_spec(job)

func _extra_site_action(site: Dictionary) -> Dictionary:
	if site.kind == "beacon" and run.chapter.can_calibrate(site):
		return _make("beacon",site)
	return {}

func _commit_extra(choice: Dictionary) -> bool:
	return choice.job == "beacon" and run.chapter.calibrate_beacon(choice.site)
