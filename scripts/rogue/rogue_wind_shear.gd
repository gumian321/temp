extends RefCounted

const ID := "pinch_kites"
const CUT := "wind_cross_cut"
const IMPACT := "wind_cross_impact"
const PRESSURE := "wind_cross_pressure"
const FOLLOW_DELAY := .062
const CUT_LIFE := .34
const IMPACT_LIFE := .21


static func half_span(grade: int, finishing: bool) -> float:
	return (55.0 + grade * 3.7) * (1.12 if finishing else 1.0)


static func width(grade: int, finishing: bool) -> float:
	return (13.0 + grade * .81) * (1.19 if finishing else 1.0)


static func diagonal(aim: Vector2, finishing: bool) -> Vector2:
	return aim.rotated(deg_to_rad(43.0 if finishing else -43.0))
