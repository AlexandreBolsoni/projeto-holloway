class_name CabinetSystem
extends RefCounted

const APPOINT_TREASURY_COST: float = 15.0
const APPOINT_APPROVAL_PENALTY: float = 5.0
const APPOINT_COOLDOWN_TURNS: int = 2


static func compute_multipliers(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var multipliers: Dictionary = {
		"defense": 1.0,
		"economy": 1.0,
		"health": 1.0,
		"science": 1.0,
		"total_salary": 0.0,
		"avg_engagement": 50.0,
		"armored_doctrine_bonus": 0.0,
		"modular_complexity_reduction": 0
	}
	var engagement_sum: float = 0.0
	var count: int = 0

	for ministry: String in ["defense", "economy", "health", "science"]:
		if not state.cabinet.has(ministry):
			continue
		var slot: Dictionary = state.cabinet[ministry] as Dictionary
		var minister_id: String = str(slot.get("minister_id", ""))
		var minister: Dictionary = catalog.get_minister(minister_id)
		if minister.is_empty():
			continue

		var competence: float = float(minister.get("competence", 60.0))
		var doctrine_bonus: float = float(minister.get("doctrine_bonus", 0.08))
		var loyalty: float = float(slot.get("current_loyalty", 70.0))
		var loyalty_penalty: float = -0.10 if loyalty < 35.0 else 0.0

		var mult: float = clampf(0.75 + 0.005 * competence + doctrine_bonus + loyalty_penalty, 0.70, 1.40)
		multipliers[ministry] = mult
		multipliers["total_salary"] = float(multipliers["total_salary"]) + float(minister.get("salary", 7.0))
		engagement_sum += float(minister.get("popular_engagement", 55.0))
		count += 1

		var doctrine: String = str(minister.get("doctrine", ""))
		if doctrine == "armored_spearhead":
			multipliers["armored_doctrine_bonus"] = 0.12
		elif doctrine == "modular_engineering":
			multipliers["modular_complexity_reduction"] = 4

	if count > 0:
		multipliers["avg_engagement"] = engagement_sum / float(count)
	return multipliers


static func apply_turn_effects(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var mults: Dictionary = compute_multipliers(state, catalog)
	var avg_engagement: float = float(mults.get("avg_engagement", 50.0))
	var spending_rate: float = float(state.budget.get("spending_rate", 1.0))
	var treasury: float = float(state.nation.get("treasury", 0.0))

	var approval_delta: float = (avg_engagement - 52.0) / 10.0
	if spending_rate >= 1.15:
		approval_delta -= 2.5
	if treasury < 0.0:
		approval_delta -= 4.0

	state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + approval_delta, 0.0, 100.0)

	var current_approval: float = float(state.nation.get("approval", 50.0))
	var loyalty_changes: Dictionary = {}
	var ministry_budget_keys: Dictionary = {
		"defense": "defense",
		"economy": "industry",
		"health": "health",
		"science": "science"
	}

	for ministry: String in ["defense", "economy", "health", "science"]:
		if not state.cabinet.has(ministry):
			continue
		var slot: Dictionary = state.cabinet[ministry] as Dictionary
		var b_key: String = str(ministry_budget_keys[ministry])
		var share: int = int(state.budget.get(b_key, 25))
		var delta: float = 0.0
		if share < 15:
			delta -= 5.0
		elif share >= 25:
			delta += 2.0
		if current_approval < 35.0:
			delta -= 3.0
		var new_loyalty: float = clampf(float(slot.get("current_loyalty", 70.0)) + delta, 0.0, 100.0)
		slot["current_loyalty"] = new_loyalty
		state.cabinet[ministry] = slot
		loyalty_changes[ministry] = delta

	return {
		"multipliers": mults,
		"approval_delta": approval_delta,
		"loyalty_changes": loyalty_changes
	}


static func appoint_minister(
	state: RefCounted,
	catalog: RefCounted,
	ministry: String,
	minister_id: String
) -> Dictionary:
	var minister: Dictionary = catalog.get_minister_for_era(minister_id, state.era)
	if minister.is_empty():
		return {"ok": false, "message": "Ministro não encontrado no catálogo."}
	if str(minister.get("ministry", "")) != ministry:
		return {"ok": false, "message": "Este candidato pertence a outra pasta ministerial."}

	var current_slot: Dictionary = state.cabinet.get(ministry, {}) as Dictionary
	if str(current_slot.get("minister_id", "")) == minister_id:
		return {"ok": false, "message": "Este ministro já ocupa a pasta selecionada."}

	var last_turn: int = int(current_slot.get("appointed_on_turn", -10))
	if state.turn > 1 and (state.turn - last_turn) < APPOINT_COOLDOWN_TURNS:
		return {
			"ok": false,
			"message": "Pasta em período de transição. Aguarde %d turno(s) para nova troca." % [APPOINT_COOLDOWN_TURNS - (state.turn - last_turn)]
		}

	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < APPOINT_TREASURY_COST:
		return {"ok": false, "message": "Tesouro insuficiente (custo: $ %.0fM)." % APPOINT_TREASURY_COST}

	state.nation["treasury"] = treasury - APPOINT_TREASURY_COST
	state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) - APPOINT_APPROVAL_PENALTY, 0.0, 100.0)
	state.cabinet[ministry] = {
		"minister_id": minister_id,
		"current_loyalty": float(minister.get("loyalty", 70.0)),
		"appointed_on_turn": state.turn
	}
	return {
		"ok": true,
		"message": "%s assumiu a pasta (%s)." % [str(minister.get("name", "")), str(minister.get("doctrine_label", ""))]
	}
