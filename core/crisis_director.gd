class_name CrisisDirector
extends RefCounted

const DifficultyConfigScript = preload("res://core/difficulty_config.gd")

const MAX_ACTIVE_CRISES: int = 2


static func evaluate_turn(state: RefCounted, catalog: RefCounted) -> Dictionary:
	# Decrement cooldowns
	var updated_cooldowns: Dictionary = {}
	for cid: String in state.crisis_cooldowns.keys():
		var cd: int = int(state.crisis_cooldowns[cid]) - 1
		if cd > 0:
			updated_cooldowns[cid] = cd
	state.crisis_cooldowns = updated_cooldowns

	var new_warnings: Array = []
	var resolved_warnings: Array = []
	var triggered_crises: Array = []

	var surviving_warnings: Array = []
	var warned_ids: Dictionary = {}

	# Step A: Advance existing warnings
	for w_var: Variant in state.active_warnings:
		var warning: Dictionary = (w_var as Dictionary).duplicate(true)
		var crisis_id: String = str(warning.get("crisis_id", ""))
		var crisis: Dictionary = catalog.get_crisis(crisis_id)
		if crisis.is_empty():
			continue

		if not _is_trigger_met(state, crisis):
			# Player resolved the underlying condition before crisis struck
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + 2.0, 0.0, 100.0)
			resolved_warnings.append({
				"crisis_id": crisis_id,
				"title": str(crisis.get("warning_title", "Alerta contido"))
			})
			continue

		var turns_left: int = int(warning.get("turns_remaining", 1)) - 1
		if turns_left <= 0:
			if state.get_unresolved_crises().size() < MAX_ACTIVE_CRISES and not _has_active_crisis(state, crisis_id):
				var active_entry: Dictionary = {
					"crisis_id": crisis_id,
					"appeared_on_turn": state.turn,
					"resolved": false,
					"chosen_option_id": ""
				}
				state.active_crises.append(active_entry)
				state.crisis_cooldowns[crisis_id] = int(crisis.get("cooldown_turns", 4))
				triggered_crises.append({
					"crisis_id": crisis_id,
					"title": str(crisis.get("title", "Crise Nacional"))
				})
			else:
				# Hold at imminent (1 turn) if player already has 2 active crises
				warning["turns_remaining"] = 1
				surviving_warnings.append(warning)
				warned_ids[crisis_id] = true
		else:
			warning["turns_remaining"] = turns_left
			surviving_warnings.append(warning)
			warned_ids[crisis_id] = true

	# Step B: Detect newly met triggers and issue warnings (across Era 1 + Era 2/3 crises)
	for c_var: Variant in catalog.all_crises:
		var crisis: Dictionary = c_var as Dictionary
		var crisis_id: String = str(crisis.get("id", ""))
		if warned_ids.has(crisis_id):
			continue
		if _has_active_crisis(state, crisis_id):
			continue
		if state.crisis_cooldowns.has(crisis_id):
			continue
		if not _is_era_eligible(state.era, crisis):
			continue
		if not _is_trigger_met(state, crisis):
			continue

		var lead_turns: int = int(crisis.get("warning_lead_turns", 2))
		if str(crisis.get("severity", "severe")) == "severe":
			lead_turns = int(DifficultyConfigScript.get_params(state.difficulty_mode).get("severe_warning_turns", 2))

		var warn_entry: Dictionary = {
			"crisis_id": crisis_id,
			"turns_remaining": lead_turns,
			"triggered_on_turn": state.turn,
			"title": str(crisis.get("warning_title", "Alerta")),
			"message": str(crisis.get("warning_message", ""))
		}
		surviving_warnings.append(warn_entry)
		warned_ids[crisis_id] = true
		new_warnings.append(warn_entry.duplicate(true))

	state.active_warnings = surviving_warnings

	# Clean up already resolved crises from previous turns
	var kept_crises: Array = []
	for ac_var: Variant in state.active_crises:
		var ac: Dictionary = ac_var as Dictionary
		if not bool(ac.get("resolved", false)):
			kept_crises.append(ac)
	state.active_crises = kept_crises

	return {
		"new_warnings": new_warnings,
		"resolved_warnings": resolved_warnings,
		"triggered_crises": triggered_crises
	}


static func resolve_crisis(
	state: RefCounted,
	catalog: RefCounted,
	crisis_id: String,
	choice_id: String
) -> Dictionary:
	var crisis: Dictionary = catalog.get_crisis(crisis_id)
	if crisis.is_empty():
		return {"ok": false, "message": "Crise não encontrada no catálogo."}

	var chosen: Dictionary = {}
	var choices: Array = crisis.get("choices", []) as Array
	for ch_var: Variant in choices:
		var ch: Dictionary = ch_var as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção de resposta inválida."}

	var found_idx: int = -1
	for i: int in range(state.active_crises.size()):
		var ac: Dictionary = state.active_crises[i] as Dictionary
		if str(ac.get("crisis_id", "")) == crisis_id and not bool(ac.get("resolved", false)):
			found_idx = i
			break
	if found_idx == -1:
		return {"ok": false, "message": "Crise não está ativa no momento."}

	var effects: Dictionary = chosen.get("effects", {}) as Dictionary
	_apply_effects(state, effects)

	var updated: Dictionary = (state.active_crises[found_idx] as Dictionary).duplicate(true)
	updated["resolved"] = true
	updated["chosen_option_id"] = choice_id
	state.active_crises[found_idx] = updated

	return {
		"ok": true,
		"message": "Decisão aplicada para '%s': %s." % [str(crisis.get("title", "")), str(chosen.get("label", ""))]
	}


static func _apply_effects(state: RefCounted, effects: Dictionary) -> void:
	if effects.has("treasury"):
		state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + float(effects["treasury"])) * 10.0) / 10.0
	if effects.has("approval"):
		state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + float(effects["approval"]), 0.0, 100.0)
	if effects.has("health"):
		state.nation["health"] = clampf(float(state.nation.get("health", 50.0)) + float(effects["health"]), 0.0, 100.0)
	if effects.has("sanitation"):
		state.nation["sanitation"] = clampf(float(state.nation.get("sanitation", 50.0)) + float(effects["sanitation"]), 0.0, 100.0)
	if effects.has("industry"):
		state.nation["industry"] = clampf(float(state.nation.get("industry", 40.0)) + float(effects["industry"]), 0.0, 100.0)
	if effects.has("research"):
		state.nation["research"] = clampf(float(state.nation.get("research", 35.0)) + float(effects["research"]), 0.0, 100.0)
	if effects.has("global_tension"):
		state.global_tension = clampf(state.global_tension + float(effects["global_tension"]), 0.0, 100.0)
	if effects.has("cyber_defense_level"):
		state.cyber_defense_level = clampf(state.cyber_defense_level + float(effects["cyber_defense_level"]), 0.0, 100.0)
	if effects.has("arms_race_index"):
		state.arms_race_index = clampf(state.arms_race_index + float(effects["arms_race_index"]), 0.0, 100.0)

	var stockpile: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	if effects.has("ore"):
		stockpile["ore"] = maxf(0.0, float(stockpile.get("ore", 0.0)) + float(effects["ore"]))
	if effects.has("oil"):
		stockpile["oil"] = maxf(0.0, float(stockpile.get("oil", 0.0)) + float(effects["oil"]))
	if effects.has("food"):
		stockpile["food"] = maxf(0.0, float(stockpile.get("food", 0.0)) + float(effects["food"]))
	state.nation["stockpile"] = stockpile

	if effects.has("cabinet_loyalty"):
		var delta_loy: float = float(effects["cabinet_loyalty"])
		for ministry: String in state.cabinet.keys():
			var slot: Dictionary = state.cabinet[ministry] as Dictionary
			slot["current_loyalty"] = clampf(float(slot.get("current_loyalty", 70.0)) + delta_loy, 0.0, 100.0)
			state.cabinet[ministry] = slot


static func _is_era_eligible(current_era: int, crisis: Dictionary) -> bool:
	var eras: Array = crisis.get("era_availability", [1, 2, 3]) as Array
	for e_var: Variant in eras:
		if int(e_var) == current_era:
			return true
	return false


static func _has_active_crisis(state: RefCounted, crisis_id: String) -> bool:
	for ac_var: Variant in state.active_crises:
		var ac: Dictionary = ac_var as Dictionary
		if str(ac.get("crisis_id", "")) == crisis_id and not bool(ac.get("resolved", false)):
			return true
	return false


static func _is_trigger_met(state: RefCounted, crisis: Dictionary) -> bool:
	var trig: Dictionary = crisis.get("trigger", {}) as Dictionary
	var metric: String = str(trig.get("metric", ""))
	var op: String = str(trig.get("operator", "<"))
	var threshold: float = float(trig.get("threshold", 0.0))
	var value: float = _read_metric(state, metric)

	match op:
		"<":
			return value < threshold
		"<=":
			return value <= threshold
		">":
			return value > threshold
		">=":
			return value >= threshold
		_:
			return false


static func _read_metric(state: RefCounted, metric: String) -> float:
	var stockpile: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	match metric:
		"health":
			return float(state.nation.get("health", 50.0))
		"sanitation":
			return float(state.nation.get("sanitation", 50.0))
		"treasury":
			return float(state.nation.get("treasury", 0.0))
		"approval":
			return float(state.nation.get("approval", 50.0))
		"min_loyalty":
			return state.get_min_cabinet_loyalty()
		"oil":
			return float(stockpile.get("oil", 0.0))
		"food":
			return float(stockpile.get("food", 0.0))
		"ore":
			return float(stockpile.get("ore", 0.0))
		"global_tension":
			return state.global_tension
		"arms_race_index":
			return state.arms_race_index
		"cyber_defense_level":
			return state.cyber_defense_level
		_:
			return 0.0
