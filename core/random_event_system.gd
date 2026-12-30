class_name RandomEventSystem
extends RefCounted
## Motor de 30 Eventos Aleatórios Orgânicos + 12 Dilemas Diplomáticos Bilaterais (42 eventos).
## Dispara acontecimentos mesmo quando o país está estável, respeitando janela de recarga.

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")

const DEFAULT_COOLDOWN_WEEKS: int = 9
const TRIGGER_PROBABILITY: float = 0.36


static func get_family_badge_pt(family: String) -> String:
	match family:
		"opportunity":
			return "OPORTUNIDADE NACIONAL"
		"unexpected":
			return "IMPREVISTO OPERACIONAL"
		"politics":
			return "POLÍTICA INTERNA & LORE"
		"era_milestone":
			return "MARCO HISTÓRICO DA ERA"
		"diplomatic_dilemma":
			return "DILEMA DIPLOMÁTICO"
		_:
			return "EVENTO DE ESTADO"


static func try_trigger_organic_event(
	state: RefCounted,
	catalog: RefCounted,
	force_trigger: bool = false,
	family_filter: String = ""
) -> Dictionary:
	if state == null or catalog == null or catalog.random_events.is_empty():
		return {}

	if not force_trigger:
		if state.game_over or state.victory_completed or state.era_transition_ready:
			return {}
		if typeof(state.pending_random_event) == TYPE_DICTIONARY:
			return {}
		if not state.get_unresolved_crises().is_empty():
			return {}
		if state.random_event_cooldown_weeks > 0:
			return {}

	var rng: RefCounted = SeededRngScript.new(state.event_rng_state)
	if not force_trigger:
		var roll: float = rng.next_float()
		if roll >= TRIGGER_PROBABILITY:
			state.event_rng_state = rng.state
			return {}

	var candidates: Array = get_eligible_events(state, catalog, family_filter, true)
	if candidates.is_empty():
		candidates = get_eligible_events(state, catalog, family_filter, false)
	if candidates.is_empty():
		state.event_rng_state = rng.state
		return {}

	var pick_idx: int = rng.next_range_int(0, candidates.size() - 1)
	state.event_rng_state = rng.state

	var picked: Dictionary = (candidates[pick_idx] as Dictionary).duplicate(true)
	var ev_id: String = str(picked.get("id", ""))
	if not ev_id.is_empty() and not state.seen_random_event_ids.has(ev_id):
		state.seen_random_event_ids.append(ev_id)
		if state.seen_random_event_ids.size() > 24:
			state.seen_random_event_ids.remove_at(0)

	state.pending_random_event = picked
	state.random_event_cooldown_weeks = DEFAULT_COOLDOWN_WEEKS
	return picked


static func get_eligible_events(
	state: RefCounted,
	catalog: RefCounted,
	family_filter: String = "",
	exclude_seen: bool = true
) -> Array:
	var country: Dictionary = catalog.get_country(state.player_country_id)
	var is_coastal: bool = bool(country.get("is_coastal", true))
	var at_war: bool = state.get_active_fronts_count() > 0
	var is_aligned: bool = state.player_bloc != "non_aligned"

	var result: Array = []
	for ev_var: Variant in catalog.random_events:
		var ev: Dictionary = ev_var as Dictionary
		var eid: String = str(ev.get("id", ""))
		if exclude_seen and state.seen_random_event_ids.has(eid):
			continue
		if not family_filter.is_empty() and str(ev.get("family", "")) != family_filter:
			continue
		if not _era_matches(state.era, ev):
			continue
		if bool(ev.get("requires_coastal", false)) and not is_coastal:
			continue
		if bool(ev.get("requires_at_war", false)) and not at_war:
			continue
		if bool(ev.get("requires_aligned", false)) and not is_aligned:
			continue
		if state.global_tension < float(ev.get("min_tension", 0.0)):
			continue
		result.append(ev)
	return result


static func resolve_random_event(
	state: RefCounted,
	catalog: RefCounted,
	event_id: String,
	choice_id: String
) -> Dictionary:
	var ev: Dictionary = catalog.get_random_event(event_id)
	if ev.is_empty() and typeof(state.pending_random_event) == TYPE_DICTIONARY:
		var pend: Dictionary = state.pending_random_event as Dictionary
		if str(pend.get("id", "")) == event_id:
			ev = pend.duplicate(true)
	if ev.is_empty():
		return {"ok": false, "message": "Evento não encontrado no catálogo."}

	var chosen: Dictionary = {}
	for ch_var: Variant in (ev.get("choices", []) as Array):
		var ch: Dictionary = ch_var as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção de evento inválida."}

	var effects: Dictionary = chosen.get("effects", {}) as Dictionary
	var extra_notes: Array[String] = _apply_event_effects(state, catalog, effects)

	if typeof(state.pending_random_event) == TYPE_DICTIONARY:
		var cur_p: Dictionary = state.pending_random_event as Dictionary
		if str(cur_p.get("id", "")) == event_id:
			state.pending_random_event = null

	var base_msg: String = "%s → %s." % [str(ev.get("title", "Evento")), str(chosen.get("label", "Decisão"))]
	if not extra_notes.is_empty():
		base_msg += " " + " ".join(PackedStringArray(extra_notes))

	return {
		"ok": true,
		"event_id": event_id,
		"choice_id": choice_id,
		"notes": extra_notes,
		"message": base_msg
	}


static func process_matured_loans(state: RefCounted) -> Array[String]:
	var notes: Array[String] = []
	if state.pending_loan_repayments.is_empty():
		return notes

	var remaining: Array = []
	for item_var: Variant in state.pending_loan_repayments:
		var loan: Dictionary = (item_var as Dictionary).duplicate(true)
		var due_turn: int = int(loan.get("due_total_turn", 999999))
		if state.total_turns_elapsed >= due_turn:
			var tr_amt: float = float(loan.get("treasury", 36.0))
			var ore_amt: float = float(loan.get("ore", 8.0))
			var oil_amt: float = float(loan.get("oil", 8.0))
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + tr_amt) * 10.0) / 10.0
			var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
			stock["ore"] = roundf((float(stock.get("ore", 0.0)) + ore_amt) * 10.0) / 10.0
			stock["oil"] = roundf((float(stock.get("oil", 0.0)) + oil_amt) * 10.0) / 10.0
			state.nation["stockpile"] = stock
			notes.append("Empréstimo de Guerra quitado pelo aliado: +%s, +%.0f Minério e +%.0f Petróleo!" % [
				CurrencyFormatterScript.fmt(tr_amt),
				ore_amt,
				oil_amt
			])
		else:
			remaining.append(loan)

	state.pending_loan_repayments = remaining
	return notes


static func _apply_event_effects(
	state: RefCounted,
	catalog: RefCounted,
	effects: Dictionary
) -> Array[String]:
	var notes: Array[String] = []

	# Capture former allies BEFORE any bloc betrayal change so ally_relations applies to the betrayed allies
	var pre_betrayal_bloc: String = state.player_bloc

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
	if effects.has("research_points"):
		state.nation["research_points"] = maxf(0.0, float(state.nation.get("research_points", 0.0)) + float(effects["research_points"]))
	if effects.has("divisions"):
		MilitaryOobSystemScript.change_land_divisions(state.nation, int(effects["divisions"]), 1)

	if effects.has("global_tension"):
		state.global_tension = clampf(roundf((state.global_tension + float(effects["global_tension"])) * 10.0) / 10.0, 0.0, 100.0)
	if effects.has("espionage_level"):
		state.espionage_level = clampf(state.espionage_level + float(effects["espionage_level"]), 0.0, 100.0)
	if effects.has("cyber_defense_level"):
		state.cyber_defense_level = clampf(state.cyber_defense_level + float(effects["cyber_defense_level"]), 0.0, 100.0)
	if effects.has("arms_race_index"):
		state.arms_race_index = clampf(state.arms_race_index + float(effects["arms_race_index"]), 0.0, 100.0)

	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	if effects.has("ore"):
		stock["ore"] = maxf(0.0, roundf((float(stock.get("ore", 0.0)) + float(effects["ore"])) * 10.0) / 10.0)
	if effects.has("oil"):
		stock["oil"] = maxf(0.0, roundf((float(stock.get("oil", 0.0)) + float(effects["oil"])) * 10.0) / 10.0)
	if effects.has("food"):
		stock["food"] = maxf(0.0, roundf((float(stock.get("food", 0.0)) + float(effects["food"])) * 10.0) / 10.0)
	state.nation["stockpile"] = stock

	if effects.has("cabinet_loyalty"):
		var dloy: float = float(effects["cabinet_loyalty"])
		for ministry: String in state.cabinet.keys():
			var slot: Dictionary = (state.cabinet[ministry] as Dictionary).duplicate(true)
			slot["current_loyalty"] = clampf(float(slot.get("current_loyalty", 70.0)) + dloy, 0.0, 100.0)
			state.cabinet[ministry] = slot

	if effects.has("ally_relations"):
		_shift_group_relations(state, pre_betrayal_bloc, true, float(effects["ally_relations"]))
	if effects.has("rival_relations"):
		_shift_group_relations(state, pre_betrayal_bloc, false, float(effects["rival_relations"]))

	if int(effects.get("accelerate_queue", 0)) > 0:
		var steps: int = int(effects["accelerate_queue"])
		if state.production_queue.is_empty():
			state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 10.0
			notes.append("Fila fabril livre convertida em +10 P&D.")
		else:
			var still_queued: Array = []
			var finished_count: int = 0
			for ord_var: Variant in state.production_queue:
				var ord: Dictionary = (ord_var as Dictionary).duplicate(true)
				var rem_t: int = int(ord.get("turns_remaining", 1)) - steps
				if rem_t <= 0:
					var bp_id: String = str(ord.get("blueprint_id", ""))
					var qty: int = int(ord.get("quantity", 1))
					for bi: int in range(state.blueprints.size()):
						var bp: Dictionary = (state.blueprints[bi] as Dictionary).duplicate(true)
						if str(bp.get("id", "")) == bp_id:
							bp["units_in_service"] = int(bp.get("units_in_service", 0)) + qty
							state.blueprints[bi] = bp
							break
					finished_count += qty
				else:
					ord["turns_remaining"] = rem_t
					still_queued.append(ord)
			state.production_queue = still_queued
			if finished_count > 0:
				notes.append("%d lote(s)/unidade(s) entregues antecipadamente!" % finished_count)

	if int(effects.get("unlock_random_part", 0)) > 0:
		var locked_parts: Array = []
		for p_var: Variant in catalog.all_parts:
			var p: Dictionary = p_var as Dictionary
			var pid: String = str(p.get("id", ""))
			if int(p.get("era_unlocked", 1)) <= state.era and not state.unlocked_part_ids.has(pid) and HelicopterProgramScript.is_part_available(state, p):
				locked_parts.append(p)
		if not locked_parts.is_empty():
			var rng: RefCounted = SeededRngScript.new(state.event_rng_state)
			var idx: int = rng.next_range_int(0, locked_parts.size() - 1)
			state.event_rng_state = rng.state
			var chosen_part: Dictionary = locked_parts[idx] as Dictionary
			var unlocked_id: String = str(chosen_part.get("id", ""))
			var unlocked_name: String = str(chosen_part.get("name", unlocked_id))
			state.unlocked_part_ids.append(unlocked_id)
			notes.append("Patente desbloqueada na Oficina: '%s'!" % unlocked_name)
		else:
			state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 22.0
			notes.append("Todas as peças da Era já abertas (+22 P&D extras).")

	if int(effects.get("betray_bloc", 0)) > 0:
		if state.era == 1 and pre_betrayal_bloc != "non_aligned":
			StoryletEngineScript.record_memory_tag(state, catalog, {
				"tag": "betrayed_ally_ww2",
				"ministry": "defense",
				"treaty_name": "Armistício Separado de %s" % state.get_date_label()
			})
		state.player_bloc = "non_aligned"
		state.bloc_alignment_support = {"target_bloc": "", "level": 0}
		var closed_fronts: int = 0
		for fi: int in range(state.fronts.size()):
			var f: Dictionary = (state.fronts[fi] as Dictionary).duplicate(true)
			if str(f.get("status", "")) == "active" and not bool(f.get("is_player_invasion", false)):
				f["status"] = "armistice"
				f["player_divisions_assigned"] = 0
				state.fronts[fi] = f
				closed_fronts += 1
		notes.append("Paz separada assinada (%d frente(s) encerrada(s))." % closed_fronts)

	if int(effects.get("open_hostile_war", 0)) > 0:
		var target_enemy: String = _pick_most_hostile_target(state)
		if not target_enemy.is_empty():
			var opened: Dictionary = BlocAIScript.open_front(state, catalog, target_enemy)
			notes.append("Guerra aberta: %s!" % str(opened.get("name", "Frente ativa")))

	if int(effects.get("schedule_loan_repayment", 0)) > 0:
		var due_t: int = state.total_turns_elapsed + 4
		state.pending_loan_repayments.append({
			"due_total_turn": due_t,
			"treasury": 36.0,
			"ore": 8.0,
			"oil": 8.0
		})
		notes.append("Retorno agendado em 4 turnos (+$ 36M, +8 Minério, +8 Petróleo).")

	return notes


static func _shift_group_relations(
	state: RefCounted,
	reference_bloc: String,
	for_allies: bool,
	delta: float
) -> void:
	var matched_any: bool = false
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
		var b: String = str(ai.get("bloc", "non_aligned"))
		var rel: float = float(ai.get("relation_with_player", 0.0))
		var hit: bool = false
		if for_allies:
			hit = (reference_bloc != "non_aligned" and b == reference_bloc) or rel >= 15.0
		else:
			hit = (reference_bloc != "non_aligned" and b != "non_aligned" and b != reference_bloc) or rel <= -15.0
		if hit:
			matched_any = true
			var nr: float = clampf(roundf((rel + delta) * 10.0) / 10.0, -100.0, 100.0)
			ai["relation_with_player"] = nr
			ai["stance"] = GameStateScript.relation_to_stance(nr)
			state.ai_nations[cid] = ai

	if not matched_any and not state.ai_nations.is_empty():
		var fallback_cid: String = ""
		var best_metric: float = -999.0 if for_allies else 999.0
		for cid: String in state.ai_nations.keys():
			var ai_f: Dictionary = state.ai_nations[cid] as Dictionary
			var r_val: float = float(ai_f.get("relation_with_player", 0.0))
			if (for_allies and r_val > best_metric) or (not for_allies and r_val < best_metric):
				best_metric = r_val
				fallback_cid = cid
		if not fallback_cid.is_empty():
			var ai_t: Dictionary = (state.ai_nations[fallback_cid] as Dictionary).duplicate(true)
			var nr2: float = clampf(roundf((float(ai_t.get("relation_with_player", 0.0)) + delta) * 10.0) / 10.0, -100.0, 100.0)
			ai_t["relation_with_player"] = nr2
			ai_t["stance"] = GameStateScript.relation_to_stance(nr2)
			state.ai_nations[fallback_cid] = ai_t


static func _pick_most_hostile_target(state: RefCounted) -> String:
	var best_cid: String = ""
	var lowest_rel: float = 999.0
	for cid: String in state.ai_nations.keys():
		var already_fighting: bool = false
		for f_var: Variant in state.fronts:
			var f: Dictionary = f_var as Dictionary
			if str(f.get("opponent_country_id", "")) == cid and str(f.get("status", "")) == "active":
				already_fighting = true
				break
		if already_fighting:
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if rel < lowest_rel:
			lowest_rel = rel
			best_cid = cid
	return best_cid


static func _era_matches(current_era: int, ev: Dictionary) -> bool:
	var eras: Array = ev.get("era_availability", [1, 2, 3]) as Array
	for e_v: Variant in eras:
		if int(e_v) == current_era:
			return true
	return false
