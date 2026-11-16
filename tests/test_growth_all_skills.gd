extends "res://tests/test_growth_offer_audit.gd"
func routes()->Array:return Array(preload("res://scripts/reward_pacing.gd").OFFENSIVE)
func profiles()->Array:return [true]
func seed_count()->int:return 2
func draw_count()->int:return 48
func require_completion()->bool:return true
func audit_name()->String:return "all-skills"
