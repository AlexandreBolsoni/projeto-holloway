class_name AlternateHistoryDirector
extends RefCounted
## Motor determinístico de História Alternativa (Linha Histórica 1938 vs. Linha Divergente).

const SeededRngScript = preload("res://core/seeded_rng.gd")

const TIMELINE_HISTORICAL: String = "historical"
const TIMELINE_DIVERGENT: String = "divergent"


static func normalize_timeline(mode: String) -> String:
	if mode.strip_edges().to_lower() == TIMELINE_DIVERGENT:
		return TIMELINE_DIVERGENT
	return TIMELINE_HISTORICAL


static func roll_scenarios_for_seed(
	catalog: RefCounted,
	campaign_seed: int,
	desired_count: int = -1
) -> Array[String]:
	var selected: Array[String] = []
	if catalog == null or catalog.alt_history_scenarios.is_empty():
		return selected

	var rng: RefCounted = SeededRngScript.new(campaign_seed + 31337)
	var target_count: int = desired_count if desired_count > 0 else rng.next_range_int(1, 2)

	var pool: Array = catalog.alt_history_scenarios.duplicate(true)
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = rng.next_range_int(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var claimed_countries: Dictionary = {}
	for entry_var: Variant in pool:
		if selected.size() >= target_count:
			break
		var cand: Dictionary = entry_var as Dictionary
		var cid: String = str(cand.get("id", ""))
		if cid.is_empty():
			continue
		if not _is_compatible_with_all(cand, selected, catalog, claimed_countries):
			continue
		selected.append(cid)
		var b_changes: Dictionary = cand.get("bloc_changes", {}) as Dictionary
		for country_key: String in b_changes.keys():
			claimed_countries[country_key] = true

	return selected


static func _is_compatible_with_all(
	candidate: Dictionary,
	already_selected: Array[String],
	catalog: RefCounted,
	claimed_countries: Dictionary
) -> bool:
	var cand_id: String = str(candidate.get("id", ""))
	var cand_incomp: Array = candidate.get("incompatible_with", []) as Array
	for existing_id: String in already_selected:
		for inc_v: Variant in cand_incomp:
			if str(inc_v) == existing_id:
				return false
		var existing_def: Dictionary = catalog.get_alt_scenario(existing_id)
		var ex_incomp: Array = existing_def.get("incompatible_with", []) as Array
		for ex_v: Variant in ex_incomp:
			if str(ex_v) == cand_id:
				return false

	var b_changes: Dictionary = candidate.get("bloc_changes", {}) as Dictionary
	for c_key: String in b_changes.keys():
		if claimed_countries.has(c_key):
			return false
	return true


static func build_preview_bulletins(
	catalog: RefCounted,
	scenario_ids: Array
) -> Array:
	var out: Array = []
	if catalog == null:
		return out
	for raw_id: Variant in scenario_ids:
		var sid: String = str(raw_id)
		var scen: Dictionary = catalog.get_alt_scenario(sid)
		if scen.is_empty():
			continue
		var bloc_changes: Dictionary = scen.get("bloc_changes", {}) as Dictionary
		out.append({
			"id": sid,
			"newspaper_name": str(scen.get("newspaper_name", "DIÁRIO DO ESTADO")),
			"dateline": str(scen.get("dateline", "EDIÇÃO EXTRAORDINÁRIA · JANEIRO DE 1938")),
			"title": str(scen.get("title", "")),
			"headline": str(scen.get("headline", "BOLETIM EXTRAORDINÁRIO · 1938")),
			"body": str(scen.get("body", "")),
			"bloc_changes": bloc_changes.duplicate(true)
		})
	return out


static func apply_timeline_setup(
	state: RefCounted,
	catalog: RefCounted,
	timeline_mode: String,
	forced_scenario_ids: Array = []
) -> Array:
	var norm_mode: String = normalize_timeline(timeline_mode)
	state.timeline_mode = norm_mode
	state.active_alt_scenarios = []
	state.alt_history_bulletins = []
	state.ai_bilateral_relations = {}

	if norm_mode == TIMELINE_HISTORICAL and forced_scenario_ids.is_empty():
		return []

	var scenario_ids: Array[String] = []
	if not forced_scenario_ids.is_empty():
		for raw_id: Variant in forced_scenario_ids:
			var sid: String = str(raw_id)
			if not sid.is_empty():
				scenario_ids.append(sid)
		if norm_mode == TIMELINE_HISTORICAL and not scenario_ids.is_empty():
			state.timeline_mode = TIMELINE_DIVERGENT
	else:
		scenario_ids = roll_scenarios_for_seed(catalog, state.seed)

	if scenario_ids.is_empty():
		return []

	var bulletins: Array = []
	var all_relation_shifts: Array = []
	var total_tension_delta: float = 0.0

	for sid: String in scenario_ids:
		var scen: Dictionary = catalog.get_alt_scenario(sid)
		if scen.is_empty():
			continue
		state.active_alt_scenarios.append(sid)

		var bloc_changes: Dictionary = scen.get("bloc_changes", {}) as Dictionary
		for target_cid: String in bloc_changes.keys():
			var new_bloc: String = str(bloc_changes[target_cid])
			if target_cid == state.player_country_id:
				state.player_bloc = new_bloc
				if new_bloc != "non_aligned":
					state.bloc_alignment_support = {"target_bloc": new_bloc, "level": 2}
				else:
					state.bloc_alignment_support = {"target_bloc": "", "level": 0}
			elif state.ai_nations.has(target_cid):
				var ai_d: Dictionary = (state.ai_nations[target_cid] as Dictionary).duplicate(true)
				ai_d["bloc"] = new_bloc
				state.ai_nations[target_cid] = ai_d

		for rs_var: Variant in (scen.get("relation_shifts", []) as Array):
			all_relation_shifts.append((rs_var as Dictionary).duplicate(true))

		total_tension_delta += float(scen.get("tension_delta", 0.0))

		for raw_tag: Variant in (scen.get("initial_memory_tags", []) as Array):
			var t_str: String = str(raw_tag).strip_edges()
			if not t_str.is_empty() and not state.memory_tags.has(t_str):
				state.memory_tags.append(t_str)
				if not state.memory_ledger.has(t_str):
					var def_slot: Dictionary = state.cabinet.get("defense", {}) as Dictionary
					var def_m: Dictionary = catalog.get_minister_for_era(str(def_slot.get("minister_id", "")), 1)
					state.memory_ledger[t_str] = {
						"tag": t_str,
						"era_recorded": 1,
						"phase_recorded": 1,
						"year": 1938,
						"quarter": 1,
						"recorded_date": "1938 T1",
						"ministry": "defense",
						"minister_id": str(def_slot.get("minister_id", "")),
						"minister_name": str(def_m.get("name", "Chancelaria de 1938")),
						"treaty_name": str(scen.get("title", "Virada Geopolítica de 1938"))
					}

		bulletins.append({
			"id": sid,
			"newspaper_name": str(scen.get("newspaper_name", "DIÁRIO DO ESTADO")),
			"dateline": str(scen.get("dateline", "EDIÇÃO EXTRAORDINÁRIA · JANEIRO DE 1938")),
			"title": str(scen.get("title", "")),
			"headline": str(scen.get("headline", "BOLETIM EXTRAORDINÁRIO · 1938")),
			"body": str(scen.get("body", "")),
			"bloc_changes": bloc_changes.duplicate(true)
		})

	# Recompute baseline relations with the updated 1938 blocs first
	for ai_cid: String in state.ai_nations.keys():
		var ai_entry: Dictionary = (state.ai_nations[ai_cid] as Dictionary).duplicate(true)
		var ai_bloc: String = str(ai_entry.get("bloc", "non_aligned"))
		var base_rel: float = state.compute_initial_bloc_relation(state.player_bloc, ai_bloc)
		ai_entry["relation_with_player"] = base_rel
		ai_entry["stance"] = state.relation_to_stance(base_rel)
		state.ai_nations[ai_cid] = ai_entry

	# Apply explicit bilateral lore shifts (player<->AI and AI<->AI)
	for shift_var: Variant in all_relation_shifts:
		var sh: Dictionary = shift_var as Dictionary
		var ca: String = str(sh.get("a", ""))
		var cb: String = str(sh.get("b", ""))
		var delta: float = float(sh.get("delta", 0.0))
		if ca == state.player_country_id and state.ai_nations.has(cb):
			_nudge_player_ai_relation(state, cb, delta)
		elif cb == state.player_country_id and state.ai_nations.has(ca):
			_nudge_player_ai_relation(state, ca, delta)
		elif not ca.is_empty() and not cb.is_empty():
			var pair_key: String = _pair_key(ca, cb)
			state.ai_bilateral_relations[pair_key] = float(state.ai_bilateral_relations.get(pair_key, 0.0)) + delta

	state.global_tension = clampf(roundf((state.global_tension + total_tension_delta) * 10.0) / 10.0, 0.0, 100.0)
	state.alt_history_bulletins = bulletins.duplicate(true)
	return bulletins


static func _nudge_player_ai_relation(state: RefCounted, ai_cid: String, delta: float) -> void:
	var ai_entry: Dictionary = (state.ai_nations[ai_cid] as Dictionary).duplicate(true)
	var nr: float = clampf(roundf((float(ai_entry.get("relation_with_player", 0.0)) + delta) * 10.0) / 10.0, -100.0, 100.0)
	ai_entry["relation_with_player"] = nr
	ai_entry["stance"] = state.relation_to_stance(nr)
	state.ai_nations[ai_cid] = ai_entry


static func _pair_key(a: String, b: String) -> String:
	return "%s:%s" % [a, b] if a < b else "%s:%s" % [b, a]
