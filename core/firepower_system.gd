class_name FirepowerSystem
extends RefCounted
## Poder de fogo de qualquer país, com a mesma régua nos dois modos.
## Soma o poder real das formações de terra, ar e mar e aplica o fator da inteligência.

const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")


static func get_player_firepower(state: RefCounted) -> Dictionary:
	return _from_nation(
		state.nation, state.blueprints, int(state.era),
		IntelligenceSystemScript.firepower_factor(IntelligenceSystemScript.get_level(state)), false
	)


static func get_country_firepower(state: RefCounted, country_id: String) -> Dictionary:
	if country_id == state.player_country_id:
		return get_player_firepower(state)
	if "nations" in state:
		if not (state.nations as Dictionary).has(country_id):
			return {"total": 0.0, "land": 0.0, "air": 0.0, "naval": 0.0, "intel_factor": 1.0}
		return _from_nation(state.nations[country_id] as Dictionary, [], 3, 1.0, true)
	# História: rivais usam um valor único, já na escala de 16 pontos por divisão
	var ai: Dictionary = state.ai_nations.get(country_id, {}) as Dictionary
	return {"total": float(ai.get("military_power", 0.0)), "land": 0.0, "air": 0.0, "naval": 0.0, "intel_factor": 1.0}


## O que o jogador enxerga: valor exato do próprio país e faixa estimada dos outros.
static func describe_country(state: RefCounted, country_id: String) -> String:
	var total: float = float(get_country_firepower(state, country_id)["total"])
	if country_id == state.player_country_id:
		return "%d" % roundi(total)
	var r: Dictionary = IntelligenceSystemScript.estimate_range(IntelligenceSystemScript.get_level(state), total, country_id)
	return "%d a %d" % [int(r["low"]), int(r["high"])]


## Colocação do jogador entre todos os países, pelo valor real.
static func get_player_rank(state: RefCounted) -> Dictionary:
	var mine: float = float(get_player_firepower(state)["total"])
	var others: Dictionary = (state.nations if "nations" in state else state.ai_nations) as Dictionary
	var rank: int = 1
	var total: int = 1
	for cid_v: Variant in others.keys():
		var cid: String = str(cid_v)
		if cid == state.player_country_id or bool((others[cid] as Dictionary).get("is_eliminated", false)):
			continue
		total += 1
		if float(get_country_firepower(state, cid)["total"]) > mine:
			rank += 1
	return {"rank": rank, "total": total}


static func _from_nation(nation: Dictionary, blueprints: Array, era: int, intel: float, is_ai: bool) -> Dictionary:
	if not nation.has("force_structure"):
		var flat: float = float(int(nation.get("divisions", 0))) * 16.0 * intel
		return {"total": flat, "land": flat, "air": 0.0, "naval": 0.0, "intel_factor": intel}
	var by: Dictionary = MilitaryOobSystemScript.compute_branch_power(nation, blueprints, era, is_ai)
	var land: float = (float(by["infantry"]) + float(by["armored"])) * intel
	var air: float = float(by["air"]) * intel
	var naval: float = float(by["naval"]) * intel
	return {
		"total": roundf((land + air + naval) * 10.0) / 10.0,
		"land": roundf(land * 10.0) / 10.0,
		"air": roundf(air * 10.0) / 10.0,
		"naval": roundf(naval * 10.0) / 10.0,
		"intel_factor": intel
	}
