class_name DiplomacySystem
extends RefCounted

const GameStateScript = preload("res://core/game_state.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")

const MISSION_TREASURY_COST: float = 12.0
const SECRET_PACT_COST: float = 14.0
const SECRET_PACT_TURN_FEE: float = 4.0
const SECRET_PACT_SHIPMENT: float = 8.0
const INBOUND_FLIGHT_DURATION: float = 2.4
const DEFAULT_INBOUND_COOLDOWN_WEEKS: int = 14

const PHASE_FLYING_OUTBOUND: String = "flying_outbound"
const PHASE_MEETING_AT_TARGET: String = "meeting_at_target"
const PHASE_FLYING_RETURN: String = "flying_return"
const PHASE_BRIEFING_AT_HOME: String = "briefing_at_home"
const PHASE_COMPLETED: String = "completed"

const PHASE_DURATIONS: Dictionary = {
	"flying_outbound": 2.0,
	"meeting_at_target": 1.5,
	"flying_return": 2.0,
	"briefing_at_home": 0.9
}


static func has_active_front_against(state: RefCounted, country_id: String) -> bool:
	for f_var: Variant in state.fronts:
		var f: Dictionary = f_var as Dictionary
		if str(f.get("opponent_country_id", "")) == country_id and str(f.get("status", "")) == "active":
			return true
	return false


static func get_phase_label_pt(phase: String) -> String:
	match phase:
		PHASE_FLYING_OUTBOUND:
			return "Voo de Ida"
		PHASE_MEETING_AT_TARGET:
			return "Em Reunião no Destino"
		PHASE_FLYING_RETURN:
			return "Voo de Volta"
		PHASE_BRIEFING_AT_HOME:
			return "Relatório na Capital"
		_:
			return "Concluída"


static func start_diplomatic_mission(
	state: RefCounted,
	catalog: RefCounted,
	target_country_id: String
) -> Dictionary:
	if target_country_id.is_empty() or target_country_id == state.player_country_id or not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "País-alvo indisponível para missão diplomática."}

	if has_active_front_against(state, target_country_id):
		return {"ok": false, "message": "Impossível enviar embaixadores durante guerra aberta contra este país."}

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		var cur_m: Dictionary = state.active_diplomatic_mission as Dictionary
		return {
			"ok": false,
			"blocked_by_active": true,
			"message": "Já há uma Missão Diplomática em curso com %s (Rodada %d/%d · %s). Conclua ou cancele antes de abrir nova cúpula." % [
				str(cur_m.get("target_name", "")),
				int(cur_m.get("current_round", 1)),
				int(cur_m.get("total_rounds", 2)),
				get_phase_label_pt(str(cur_m.get("phase", "")))
			]
		}

	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < MISSION_TREASURY_COST:
		return {"ok": false, "message": "Tesouro insuficiente para Missão Diplomática (custo: %s)." % CurrencyFormatterScript.fmt(MISSION_TREASURY_COST)}

	state.nation["treasury"] = roundf((treasury - MISSION_TREASURY_COST) * 10.0) / 10.0

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	var total_rounds: int = rng.next_range_int(2, 4)
	state.diplomacy_rng_state = rng.state

	var c_def: Dictionary = catalog.get_country(target_country_id)
	var c_name: String = str(c_def.get("name", target_country_id.to_upper()))

	var mission: Dictionary = {
		"target_country_id": target_country_id,
		"target_name": c_name,
		"current_round": 1,
		"total_rounds": total_rounds,
		"phase": PHASE_FLYING_OUTBOUND,
		"phase_progress": 0.0
	}
	state.active_diplomatic_mission = mission
	return {
		"ok": true,
		"mission": mission.duplicate(true),
		"message": "Missão Diplomática enviada a %s (Rodada 1/%d · Voo de Ida)." % [c_name, total_rounds]
	}


static func cancel_diplomatic_mission(state: RefCounted) -> Dictionary:
	if typeof(state.active_diplomatic_mission) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhuma missão diplomática ativa no momento."}
	var cur_m: Dictionary = state.active_diplomatic_mission as Dictionary
	var t_name: String = str(cur_m.get("target_name", ""))
	state.active_diplomatic_mission = null
	return {"ok": true, "message": "Missão Diplomática com %s encerrada antecipadamente. Aeronave liberada." % t_name}


static func advance_diplomatic_mission(
	state: RefCounted,
	catalog: RefCounted,
	delta_seconds: float
) -> Dictionary:
	if typeof(state.active_diplomatic_mission) != TYPE_DICTIONARY or delta_seconds <= 0.0:
		return {"active": false, "phase_changed": false, "completed": false}

	var remaining: float = delta_seconds
	var phase_changed: bool = false
	var round_advanced: bool = false
	var transitions: Array[String] = []

	while remaining > 0.0001 and typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		var m: Dictionary = (state.active_diplomatic_mission as Dictionary).duplicate(true)
		var phase: String = str(m.get("phase", PHASE_FLYING_OUTBOUND))
		var dur: float = maxf(0.1, float(PHASE_DURATIONS.get(phase, 1.5)))
		var cur_prog: float = float(m.get("phase_progress", 0.0))
		var needed_sec: float = (1.0 - cur_prog) * dur

		if remaining + 0.00001 < needed_sec:
			m["phase_progress"] = clampf(cur_prog + remaining / dur, 0.0, 0.9999)
			state.active_diplomatic_mission = m
			remaining = 0.0
			break

		remaining -= needed_sec
		phase_changed = true

		if phase == PHASE_FLYING_OUTBOUND:
			m["phase"] = PHASE_MEETING_AT_TARGET
			m["phase_progress"] = 0.0
			transitions.append(PHASE_MEETING_AT_TARGET)
			state.active_diplomatic_mission = m
		elif phase == PHASE_MEETING_AT_TARGET:
			# Incremental diplomatic goodwill per summit meeting
			var tid: String = str(m.get("target_country_id", ""))
			if state.ai_nations.has(tid):
				var ai_m: Dictionary = (state.ai_nations[tid] as Dictionary).duplicate(true)
				var r_val: float = clampf(float(ai_m.get("relation_with_player", 0.0)) + 2.5, -100.0, 100.0)
				ai_m["relation_with_player"] = r_val
				ai_m["stance"] = GameStateScript.relation_to_stance(r_val)
				state.ai_nations[tid] = ai_m
			m["phase"] = PHASE_FLYING_RETURN
			m["phase_progress"] = 0.0
			transitions.append(PHASE_FLYING_RETURN)
			state.active_diplomatic_mission = m
		elif phase == PHASE_FLYING_RETURN:
			m["phase"] = PHASE_BRIEFING_AT_HOME
			m["phase_progress"] = 0.0
			transitions.append(PHASE_BRIEFING_AT_HOME)
			state.active_diplomatic_mission = m
		else:
			# End of briefing_at_home
			var cur_r: int = int(m.get("current_round", 1))
			var tot_r: int = int(m.get("total_rounds", 2))
			if cur_r < tot_r:
				m["current_round"] = cur_r + 1
				m["phase"] = PHASE_FLYING_OUTBOUND
				m["phase_progress"] = 0.0
				round_advanced = true
				transitions.append(PHASE_FLYING_OUTBOUND)
				state.active_diplomatic_mission = m
			else:
				transitions.append(PHASE_COMPLETED)
				var outcome: Dictionary = _resolve_summit_outcome(state, catalog, m)
				state.active_diplomatic_mission = null
				state.last_diplomatic_outcome = outcome
				return {
					"active": false,
					"phase_changed": true,
					"round_advanced": false,
					"completed": true,
					"transitions": transitions,
					"outcome": outcome
				}

	var cur_after: Variant = state.active_diplomatic_mission
	return {
		"active": typeof(cur_after) == TYPE_DICTIONARY,
		"phase_changed": phase_changed,
		"round_advanced": round_advanced,
		"completed": false,
		"transitions": transitions
	}


static func _resolve_summit_outcome(
	state: RefCounted,
	catalog: RefCounted,
	mission: Dictionary
) -> Dictionary:
	var tid: String = str(mission.get("target_country_id", ""))
	var t_name: String = str(mission.get("target_name", tid.to_upper()))
	var tot_rounds: int = int(mission.get("total_rounds", 2))
	var ai: Dictionary = (state.ai_nations.get(tid, {}) as Dictionary).duplicate(true)
	var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
	var rel: float = float(ai.get("relation_with_player", 0.0))
	var c_def: Dictionary = catalog.get_country(tid)
	var best_res: String = _pick_primary_resource(c_def)

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	var roll: float = rng.next_float()
	state.diplomacy_rng_state = rng.state

	var outcome_type: String = "treaty_signed"
	var msg: String = ""
	var rel_delta: float = 0.0
	var tr_delta: float = 0.0
	var tension_delta: float = 0.0
	var res_key: String = ""
	var res_amt: float = 0.0

	# Neutral nation fearful of entering open war when tension is elevated or relation is cautious
	if ai_bloc == "non_aligned" and (state.global_tension >= 44.0 or rel < 15.0) and roll < 0.52:
		outcome_type = "refused_open_alliance"
		rel_delta = 4.0
		rel = clampf(rel + rel_delta, -100.0, 100.0)
		ai["refused_open_alliance"] = true
		msg = "Cúpula concluída (%d rodadas): temendo ser arrastado para a guerra, %s recusou tratado público — mas abriu canal para um Acordo Comercial Secreto por baixo dos panos!" % [tot_rounds, t_name]
	elif rel >= 8.0 or roll < 0.65:
		outcome_type = "treaty_signed"
		rel_delta = 14.0
		tr_delta = 10.0
		tension_delta = -2.5
		rel = clampf(rel + rel_delta, -100.0, 100.0)
		state.global_tension = clampf(state.global_tension + tension_delta, 0.0, 100.0)
		state.pending_diplomatic_cooling += 2.0
		state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + tr_delta) * 10.0) / 10.0
		msg = "Tratado Bilateral Assinado com %s após %d rodadas! (+14 Relação, +%s dividendos comerciais, -2,5 Tensão Global)." % [t_name, tot_rounds, CurrencyFormatterScript.fmt(tr_delta)]
	else:
		outcome_type = "counterproposal"
		rel_delta = 8.0
		tension_delta = -1.0
		res_key = best_res
		res_amt = 6.0
		rel = clampf(rel + rel_delta, -100.0, 100.0)
		state.global_tension = clampf(state.global_tension + tension_delta, 0.0, 100.0)
		var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
		stock[best_res] = roundf((float(stock.get(best_res, 0.0)) + res_amt) * 10.0) / 10.0
		state.nation["stockpile"] = stock
		msg = "Contraproposta Comercial aceita com %s (%d rodadas): +8 Relação e lote imediato de +6 %s." % [t_name, tot_rounds, _res_label_pt(best_res)]

	ai["relation_with_player"] = rel
	ai["stance"] = GameStateScript.relation_to_stance(rel)
	state.ai_nations[tid] = ai

	return {
		"outcome_id": "dip_%s_e%d_t%d_w%d_%d" % [tid, state.era, state.turn, state.current_week, tot_rounds],
		"target_country_id": tid,
		"target_name": t_name,
		"rounds_completed": tot_rounds,
		"outcome_type": outcome_type,
		"relation_delta": rel_delta,
		"new_relation": roundf(rel * 10.0) / 10.0,
		"new_stance": str(ai["stance"]),
		"treasury_delta": tr_delta,
		"tension_delta": tension_delta,
		"resource_key": res_key,
		"resource_label": _res_label_pt(res_key) if not res_key.is_empty() else "",
		"resource_amount": res_amt,
		"message": msg,
		"secret_pact_suggested": (outcome_type == "refused_open_alliance")
	}


static func declare_war_on_country(
	state: RefCounted,
	catalog: RefCounted,
	target_country_id: String,
	forced_intervention_roll: float = -1.0
) -> Dictionary:
	if target_country_id.is_empty() or target_country_id == state.player_country_id or not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "Alvo inválido para declaração de guerra."}

	if has_active_front_against(state, target_country_id):
		return {"ok": false, "message": "Sua nação já está em guerra aberta contra este país."}

	# Cancel active diplomatic mission or secret pact with invaded country
	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		var m: Dictionary = state.active_diplomatic_mission as Dictionary
		if str(m.get("target_country_id", "")) == target_country_id:
			state.active_diplomatic_mission = null
	if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY:
		var im: Dictionary = state.active_inbound_diplomatic_mission as Dictionary
		if str(im.get("sender_country_id", "")) == target_country_id:
			state.active_inbound_diplomatic_mission = null
	state.secret_pacts.erase(target_country_id)

	var c_def: Dictionary = catalog.get_country(target_country_id)
	var t_name: String = str(c_def.get("name", target_country_id.to_upper()))
	var ai_target: Dictionary = (state.ai_nations[target_country_id] as Dictionary).duplicate(true)
	var target_bloc: String = str(ai_target.get("bloc", "non_aligned"))
	var is_neutral: bool = (target_bloc == "non_aligned")

	ai_target["relation_with_player"] = -100.0
	ai_target["stance"] = "hostile"
	state.ai_nations[target_country_id] = ai_target
	state.player_invasions_launched += 1

	var front: Dictionary = BlocAIScript.open_front(state, catalog, target_country_id)
	for i: int in range(state.fronts.size()):
		var f: Dictionary = state.fronts[i] as Dictionary
		if str(f.get("id", "")) == str(front.get("id", "")):
			f["is_player_invasion"] = true
			f["plunder_resources"] = (c_def.get("resource_output", {}) as Dictionary).duplicate(true)
			state.fronts[i] = f
			front = f
			break

	var rival_intervened: bool = false
	var intervening_id: String = ""
	var intervening_name: String = ""
	var rep_penalty_approval: float = 0.0
	var lore_relation_deltas: Dictionary = {}

	if is_neutral:
		# Realpolitik + Ideological War Lore:
		# - Authoritarian/Expansionist powers (Axis: Germany, Japan) respect conquest -> relation INCREASES (+14)!
		# - Democratic/Sovereignty powers (Allies: USA, UK / Pole Alpha) condemn aggression -> relation DROPS (-22)!
		# - Comintern/Pole Beta backs ideological allies (+8) and distrusts outsiders (-16).
		rep_penalty_approval = -6.0
		state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + rep_penalty_approval, 0.0, 100.0)
		state.global_tension = clampf(roundf((state.global_tension + 10.0) * 10.0) / 10.0, 0.0, 100.0)

		for cid: String in state.ai_nations.keys():
			if cid == target_country_id:
				continue
			var other_ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
			var obloc: String = str(other_ai.get("bloc", "non_aligned"))
			var shift: float = -15.0
			if obloc == "axis" or obloc == "pacific_empire":
				shift = 14.0
			elif obloc == "allies" or obloc == "pole_alpha":
				shift = -22.0
			elif obloc == "sovereign_league":
				shift = -18.0
			elif obloc == "comintern" or obloc == "pole_beta":
				shift = 8.0 if state.player_bloc == obloc else -16.0
			lore_relation_deltas[cid] = shift
			var new_r: float = clampf(float(other_ai.get("relation_with_player", 0.0)) + shift, -100.0, 100.0)
			other_ai["relation_with_player"] = new_r
			other_ai["stance"] = GameStateScript.relation_to_stance(new_r)
			state.ai_nations[cid] = other_ai

		# Rival Bloc Intervention Check (evaluates strategic resource value + global tension + difficulty offset)
		var res_out: Dictionary = c_def.get("resource_output", {}) as Dictionary
		var strategic_val: float = (
			float(res_out.get("ore", 0.0))
			+ float(res_out.get("oil", 0.0)) * 1.45
			+ float(res_out.get("food", 0.0)) * 0.55
		) / 45.0
		var risk_offset: float = float(DifficultyConfigScript.get_params(state.difficulty_mode).get("risk_prob_offset", 0.0))
		var intervention_prob: float = clampf(0.22 + strategic_val * 0.34 + (state.global_tension / 175.0) + risk_offset, 0.08, 0.92)

		var roll_val: float = forced_intervention_roll
		if roll_val < 0.0:
			var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
			roll_val = rng.next_float()
			state.diplomacy_rng_state = rng.state

		intervening_id = _select_strongest_rival_guarantor(state, target_country_id)
		if roll_val < intervention_prob and not intervening_id.is_empty():
			rival_intervened = true
			intervening_name = str(catalog.get_country(intervening_id).get("name", intervening_id.to_upper()))
			# Reinforce invaded country's defense + open guarantor front if capacity allows
			for i: int in range(state.fronts.size()):
				var fi: Dictionary = state.fronts[i] as Dictionary
				if str(fi.get("id", "")) == str(front.get("id", "")):
					fi["enemy_strength"] = roundf((float(fi.get("enemy_strength", 60.0)) + 32.0) * 10.0) / 10.0
					state.fronts[i] = fi
					break
			var guar_ai: Dictionary = (state.ai_nations[intervening_id] as Dictionary).duplicate(true)
			guar_ai["relation_with_player"] = -85.0
			guar_ai["stance"] = "hostile"
			state.ai_nations[intervening_id] = guar_ai
			if state.get_active_fronts_count() < 2 and not has_active_front_against(state, intervening_id):
				BlocAIScript.open_front(state, catalog, intervening_id)
	else:
		# Invading a formal Bloc member
		state.global_tension = clampf(roundf((state.global_tension + 14.0) * 10.0) / 10.0, 0.0, 100.0)
		for cid: String in state.ai_nations.keys():
			if cid == target_country_id:
				continue
			var other_ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
			if str(other_ai.get("bloc", "")) == target_bloc:
				var new_r: float = clampf(float(other_ai.get("relation_with_player", 0.0)) - 40.0, -100.0, 100.0)
				other_ai["relation_with_player"] = new_r
				other_ai["stance"] = GameStateScript.relation_to_stance(new_r)
				state.ai_nations[cid] = other_ai

	var msg: String = ""
	var lore_note: String = " · Eixo aprovou (+14 Rel.), Democracias condenaram (-22 Rel.)."
	if is_neutral and rival_intervened:
		msg = "Invasão de %s iniciada (-6%% Aprov., +10 Tensão)%s · INTERVENÇÃO RIVAL: %s entrou no conflito!" % [t_name, lore_note, intervening_name]
	elif is_neutral:
		msg = "Invasão do neutro %s iniciada (-6%% Aprov., +10 Tensão)%s" % [t_name, lore_note]
	else:
		msg = "Guerra declarada contra %s! Frente de invasão aberta (+14 Tensão Global)." % t_name

	return {
		"ok": true,
		"front_id": str(front.get("id", "")),
		"is_neutral_target": is_neutral,
		"reputation_approval_delta": rep_penalty_approval,
		"lore_relation_deltas": lore_relation_deltas,
		"rival_intervened": rival_intervened,
		"intervening_country_id": intervening_id,
		"message": msg
	}


static func propose_secret_pact(
	state: RefCounted,
	catalog: RefCounted,
	target_country_id: String
) -> Dictionary:
	if target_country_id.is_empty() or target_country_id == state.player_country_id or not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "País indisponível para acordo comercial secreto."}

	if has_active_front_against(state, target_country_id):
		return {"ok": false, "message": "Impossível firmar acordo secreto com país em guerra aberta."}

	if state.secret_pacts.has(target_country_id):
		return {"ok": false, "message": "Já existe um Acordo Comercial Secreto ativo com este país."}

	var ai: Dictionary = state.ai_nations[target_country_id] as Dictionary
	if str(ai.get("bloc", "non_aligned")) != "non_aligned":
		return {"ok": false, "message": "Acordos Secretos ('por baixo dos panos') são exclusivos para nações Neutras."}

	if float(ai.get("relation_with_player", 0.0)) <= -35.0:
		return {"ok": false, "message": "Governo neutro hostil demais para aceitar canal clandestino."}

	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < SECRET_PACT_COST:
		return {"ok": false, "message": "Caixa insuficiente para abrir canal comercial secreto (custo: %s)." % CurrencyFormatterScript.fmt(SECRET_PACT_COST)}

	state.nation["treasury"] = roundf((treasury - SECRET_PACT_COST) * 10.0) / 10.0
	var c_def: Dictionary = catalog.get_country(target_country_id)
	var c_name: String = str(c_def.get("name", target_country_id.to_upper()))
	var best_res: String = _pick_primary_resource(c_def)

	# Immediate first covert delivery + ongoing discounted quarterly supply
	var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	stock[best_res] = roundf((float(stock.get(best_res, 0.0)) + 6.0) * 10.0) / 10.0
	state.nation["stockpile"] = stock

	var pact: Dictionary = {
		"country_id": target_country_id,
		"country_name": c_name,
		"resource": best_res,
		"amount_per_turn": SECRET_PACT_SHIPMENT,
		"cost_per_turn": SECRET_PACT_TURN_FEE,
		"signed_on_turn": state.turn
	}
	state.secret_pacts[target_country_id] = pact
	if state.era == 1:
		StoryletEngineScript.record_memory_tag(state, catalog, {
			"tag": "secret_pact_1940",
			"ministry": "economy",
			"treaty_name": "Acordo Comercial Secreto com %s" % c_name,
			"partner_id": target_country_id
		})

	return {
		"ok": true,
		"pact": pact.duplicate(true),
		"message": "Acordo Secreto firmado com %s! Recebeu +6 %s agora e receberá +%.0f %s/turno com desconto (%s/T), sob risco de espionagem rival." % [
			c_name,
			_res_label_pt(best_res),
			SECRET_PACT_SHIPMENT,
			_res_label_pt(best_res),
			CurrencyFormatterScript.fmt(SECRET_PACT_TURN_FEE)
		]
	}


static func evaluate_secret_pacts_turn(
	state: RefCounted,
	_catalog: RefCounted,
	forced_exposure_roll: float = -1.0
) -> Array:
	var scandals: Array = []
	if state.secret_pacts.is_empty():
		return scandals

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	var pact_ids: Array = state.secret_pacts.keys()

	for cid_var: Variant in pact_ids:
		var cid: String = str(cid_var)
		var pact: Dictionary = state.secret_pacts[cid] as Dictionary
		var c_name: String = str(pact.get("country_name", cid.to_upper()))
		var res_key: String = str(pact.get("resource", "ore"))

		var risk_offset: float = float(DifficultyConfigScript.get_params(state.difficulty_mode).get("risk_prob_offset", 0.0))
		var exposure_prob: float = clampf(
			0.18 + (state.global_tension / 420.0) - (state.espionage_level * 0.0012) + risk_offset * 0.5,
			0.05,
			0.45
		)
		var roll_v: float = forced_exposure_roll if forced_exposure_roll >= 0.0 else rng.next_float()

		if roll_v < exposure_prob:
			state.secret_pacts.erase(cid)
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) - 6.0, 0.0, 100.0)
			state.global_tension = clampf(roundf((state.global_tension + 5.0) * 10.0) / 10.0, 0.0, 100.0)

			# Rival blocs penalize clandestine trade breach
			for other_id: String in state.ai_nations.keys():
				var o_ai: Dictionary = (state.ai_nations[other_id] as Dictionary).duplicate(true)
				var obloc: String = str(o_ai.get("bloc", "non_aligned"))
				if obloc != "non_aligned" and obloc != state.player_bloc:
					var nr: float = clampf(float(o_ai.get("relation_with_player", 0.0)) - 18.0, -100.0, 100.0)
					o_ai["relation_with_player"] = nr
					o_ai["stance"] = GameStateScript.relation_to_stance(nr)
					state.ai_nations[other_id] = o_ai

			scandals.append({
				"country_id": cid,
				"country_name": c_name,
				"resource": res_key,
				"message": "ESCÂNDALO DIPLOMÁTICO: Espionagem estrangeira revelou seu Acordo Secreto de %s com %s! Acordo cancelado (-6%% Aprov., +5 Tensão, -18 Relação com blocos rivais)." % [
					_res_label_pt(res_key),
					c_name
				]
			})

	if forced_exposure_roll < 0.0:
		state.diplomacy_rng_state = rng.state
	return scandals


static func send_allied_reinforcements(
	state: RefCounted,
	catalog: RefCounted,
	target_country_id: String
) -> Dictionary:
	if target_country_id.is_empty() or target_country_id == state.player_country_id or not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "País-alvo inválido para envio de reforços."}
	if has_active_front_against(state, target_country_id):
		return {"ok": false, "message": "Impossível enviar reforços a um adversário em guerra."}

	var ai: Dictionary = (state.ai_nations[target_country_id] as Dictionary).duplicate(true)
	var rel: float = float(ai.get("relation_with_player", 0.0))
	var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
	var same_bloc: bool = (state.player_bloc != "non_aligned" and ai_bloc == state.player_bloc)
	if rel < 15.0 and not same_bloc:
		return {"ok": false, "message": "Apenas países Aliados ou Amigáveis aceitam forças expedicionárias."}

	var total_divs: int = int(state.nation.get("divisions", 0))
	var free_divs: int = state.get_free_divisions()
	if total_divs < 2 or free_divs < 1:
		return {"ok": false, "message": "Requer ao menos 1 divisão livre na reserva (mantendo no mínimo 1 divisão territorial)."}

	MilitaryOobSystemScript.change_land_divisions(state.nation, -1)
	ai["military_power"] = roundf((float(ai.get("military_power", 80.0)) + 22.0) * 10.0) / 10.0
	ai["under_attack"] = false
	var new_rel: float = clampf(rel + 14.0, -100.0, 100.0)
	ai["relation_with_player"] = new_rel
	ai["stance"] = GameStateScript.relation_to_stance(new_rel)
	state.ai_nations[target_country_id] = ai

	# Tip active AI-vs-AI war in favor of reinforced ally!
	var war_note: String = ""
	for i: int in range(state.ai_wars.size()):
		var w: Dictionary = (state.ai_wars[i] as Dictionary).duplicate(true)
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) == target_country_id:
			w["progress"] = clampf(float(w.get("progress", 0.0)) + 18.0, -100.0, 100.0)
			state.ai_wars[i] = w
			war_note = " · Avanço +18%% em %s" % str(w.get("name", ""))
			break
		elif str(w.get("defender_id", "")) == target_country_id:
			w["progress"] = clampf(float(w.get("progress", 0.0)) - 18.0, -100.0, 100.0)
			state.ai_wars[i] = w
			war_note = " · Defesa reforçada em %s" % str(w.get("name", ""))
			break

	# Reverse Lend-Lease: returns strategic materials + what the player needs most!
	var c_def: Dictionary = catalog.get_country(target_country_id)
	var c_name: String = str(c_def.get("name", target_country_id.to_upper()))
	var ally_specialty: String = _pick_primary_resource(c_def)
	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	var scarcest: String = "oil"
	var min_amt: float = float(stock.get("oil", 0.0))
	for rk: String in ["ore", "food"]:
		var rv: float = float(stock.get(rk, 0.0))
		if rv < min_amt:
			min_amt = rv
			scarcest = rk

	var gained: Dictionary = {"ore": 5.0, "oil": 5.0, "food": 5.0}
	gained[ally_specialty] = float(gained[ally_specialty]) + 10.0
	gained[scarcest] = float(gained[scarcest]) + 8.0

	for gk: String in ["ore", "oil", "food"]:
		stock[gk] = roundf((float(stock.get(gk, 0.0)) + float(gained[gk])) * 10.0) / 10.0
	state.nation["stockpile"] = stock
	state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + 15.0) * 10.0) / 10.0
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 8.0

	return {
		"ok": true,
		"gained_resources": gained,
		"treasury_gain": 15.0,
		"message": "1 Divisão enviada a %s! Retorno aliado: +%.0f Minério, +%.0f Petróleo, +%.0f Alimentos, +%s e +8 P&D%s." % [
			c_name,
			float(gained["ore"]),
			float(gained["oil"]),
			float(gained["food"]),
			CurrencyFormatterScript.fmt(15.0),
			war_note
		]
	}


static func compute_allied_defense_support(state: RefCounted) -> Dictionary:
	var ally_ids: Array[String] = []
	for cid: String in state.ai_nations.keys():
		if has_active_front_against(state, cid):
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var rel: float = float(ai.get("relation_with_player", 0.0))
		var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
		var formal_ally: bool = (state.player_bloc != "non_aligned" and ai_bloc == state.player_bloc and rel >= 15.0)
		if rel >= 40.0 or formal_ally:
			ally_ids.append(cid)
	var cnt: int = ally_ids.size()
	return {
		"ally_count": cnt,
		"ally_ids": ally_ids,
		"defense_power_bonus": minf(36.0, float(cnt) * 12.0)
	}


static func apply_allied_defense_on_attack(state: RefCounted, _catalog: RefCounted) -> Dictionary:
	var sup: Dictionary = compute_allied_defense_support(state)
	var cnt: int = int(sup.get("ally_count", 0))
	if cnt > 0:
		var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
		stock["oil"] = roundf((float(stock.get("oil", 0.0)) + 6.0) * 10.0) / 10.0
		stock["food"] = roundf((float(stock.get("food", 0.0)) + 6.0) * 10.0) / 10.0
		state.nation["stockpile"] = stock
	return sup


static func request_allied_defense_aid(
	state: RefCounted,
	catalog: RefCounted,
	ally_country_id: String
) -> Dictionary:
	if state.get_active_fronts_count() <= 0:
		return {"ok": false, "message": "Sua nação não possui frentes ativas precisando de socorro aliado."}
	if not state.ai_nations.has(ally_country_id) or has_active_front_against(state, ally_country_id):
		return {"ok": false, "message": "País indisponível para auxílio defensivo."}

	var ai: Dictionary = (state.ai_nations[ally_country_id] as Dictionary).duplicate(true)
	var rel: float = float(ai.get("relation_with_player", 0.0))
	var same_bloc: bool = (state.player_bloc != "non_aligned" and str(ai.get("bloc", "")) == state.player_bloc)
	if rel < 25.0 and not (same_bloc and rel >= 10.0):
		return {"ok": false, "message": "Relação insuficiente para acionar pacto de defesa mútua."}
	if int(ai.get("last_aid_turn", -1)) == state.turn:
		return {"ok": false, "message": "Este aliado já enviou apoio emergencial neste trimestre."}

	ai["last_aid_turn"] = state.turn
	var nr: float = clampf(rel - 4.0, -100.0, 100.0)
	ai["relation_with_player"] = nr
	ai["stance"] = GameStateScript.relation_to_stance(nr)
	state.ai_nations[ally_country_id] = ai

	var helped_front: String = ""
	for i: int in range(state.fronts.size()):
		var f: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(f.get("status", "")) != "active":
			continue
		f["progress"] = clampf(roundf((float(f.get("progress", 0.0)) + 10.0) * 10.0) / 10.0, -100.0, 100.0)
		f["enemy_strength"] = maxf(35.0, roundf((float(f.get("enemy_strength", 65.0)) - 12.0) * 10.0) / 10.0)
		helped_front = str(f.get("name", "Frente"))
		state.fronts[i] = f
		break

	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	stock["oil"] = roundf((float(stock.get("oil", 0.0)) + 6.0) * 10.0) / 10.0
	stock["food"] = roundf((float(stock.get("food", 0.0)) + 6.0) * 10.0) / 10.0
	state.nation["stockpile"] = stock

	var ally_name: String = str(catalog.get_country(ally_country_id).get("name", ally_country_id.to_upper()))
	return {
		"ok": true,
		"message": "Defesa Mútua: %s enviou escolta aérea e suprimentos para %s (+10%% avanço, -12 força inimiga, +6 Petróleo, +6 Alimentos)!" % [ally_name, helped_front]
	}


static func set_occupation_doctrine(
	state: RefCounted,
	catalog: RefCounted,
	country_id: String,
	doctrine: String
) -> Dictionary:
	if not state.conquered_tributes.has(country_id):
		return {"ok": false, "message": "Território não consta sob ocupação da sua nação."}
	if doctrine != "cooperative" and doctrine != "extractive":
		return {"ok": false, "message": "Doutrina de ocupação inválida."}

	var existing: Dictionary = (state.conquered_tributes[country_id] as Dictionary).duplicate(true)
	var c_def: Dictionary = catalog.get_country(country_id) if catalog != null else {}
	var c_name: String = str(c_def.get("name", country_id.to_upper()))
	var base_plunder: Dictionary = existing.get("base_plunder", c_def.get("resource_output", {})) as Dictionary

	var ratio: float = 0.30 if doctrine == "cooperative" else 0.70
	var tr_tribute: float = 5.0 if doctrine == "cooperative" else 12.0
	var req_garrison: bool = (doctrine == "extractive")

	var prev_doc: String = str(existing.get("doctrine", "cooperative"))
	if prev_doc != doctrine:
		if doctrine == "extractive":
			state.global_tension = clampf(roundf((state.global_tension + 3.0) * 10.0) / 10.0, 0.0, 100.0)
		else:
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + 2.0, 0.0, 100.0)

	state.conquered_tributes[country_id] = {
		"doctrine": doctrine,
		"requires_garrison": req_garrison,
		"base_plunder": base_plunder.duplicate(true),
		"ore": roundf(float(base_plunder.get("ore", 0.0)) * ratio * 10.0) / 10.0,
		"oil": roundf(float(base_plunder.get("oil", 0.0)) * ratio * 10.0) / 10.0,
		"food": roundf(float(base_plunder.get("food", 0.0)) * ratio * 10.0) / 10.0,
		"treasury": tr_tribute
	}

	if typeof(state.pending_occupation_choice) == TYPE_DICTIONARY:
		var poc: Dictionary = state.pending_occupation_choice as Dictionary
		if str(poc.get("country_id", "")) == country_id:
			state.pending_occupation_choice = null

	var doc_title: String = "Administração Cooperativa (30% recursos + $ 5M por turno · sem rebelião)" if doctrine == "cooperative" else "Extração Militar Forçada (70% recursos + $ 12M por turno · exige 1 Divisão livre de guarnição)"
	return {
		"ok": true,
		"country_id": country_id,
		"doctrine": doctrine,
		"message": "Ocupação em %s definida como %s." % [c_name, doc_title]
	}


## Inicia voo diplomático INBOUND autônomo de outra potência rumo à capital do jogador trazendo proposta bilateral.
static func try_start_inbound_ai_mission(
	state: RefCounted,
	catalog: RefCounted,
	forced_sender_id: String = "",
	force_trigger: bool = false
) -> Dictionary:
	if state == null or catalog == null:
		return {}

	if not force_trigger:
		if state.game_over or state.victory_completed or state.era_transition_ready:
			return {}
		if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY:
			return {}
		if typeof(state.pending_inbound_dilemma) == TYPE_DICTIONARY:
			return {}
		if state.inbound_mission_cooldown_weeks > 0:
			return {}

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	var sender_id: String = ""
	if not forced_sender_id.is_empty() and state.ai_nations.has(forced_sender_id) and not has_active_front_against(state, forced_sender_id):
		sender_id = forced_sender_id
	else:
		var candidates: Array[String] = []
		for cid: String in state.ai_nations.keys():
			if has_active_front_against(state, cid):
				continue
			var ai_c: Dictionary = state.ai_nations[cid] as Dictionary
			if float(ai_c.get("relation_with_player", 0.0)) <= -75.0:
				continue
			candidates.append(cid)
		if candidates.is_empty():
			return {}
		sender_id = candidates[rng.next_range_int(0, candidates.size() - 1)]

	var dilemma_candidates: Array = RandomEventSystemScript.get_eligible_events(state, catalog, "diplomatic_dilemma", true)
	if dilemma_candidates.is_empty():
		dilemma_candidates = RandomEventSystemScript.get_eligible_events(state, catalog, "diplomatic_dilemma", false)
	var picked_dilemma_id: String = "dilem_strategic_trade"
	if not dilemma_candidates.is_empty():
		var d_pick: Dictionary = dilemma_candidates[rng.next_range_int(0, dilemma_candidates.size() - 1)] as Dictionary
		picked_dilemma_id = str(d_pick.get("id", "dilem_strategic_trade"))

	state.diplomacy_rng_state = rng.state

	var s_def: Dictionary = catalog.get_country(sender_id)
	var s_name: String = str(s_def.get("name", sender_id.to_upper()))
	var s_ai: Dictionary = state.ai_nations.get(sender_id, {}) as Dictionary
	var s_bloc: String = str(s_ai.get("bloc", "non_aligned"))

	var mission: Dictionary = {
		"sender_country_id": sender_id,
		"sender_name": s_name,
		"sender_bloc": s_bloc,
		"dilemma_id": picked_dilemma_id,
		"phase": "flying_inbound",
		"progress": 0.0,
		"duration": INBOUND_FLIGHT_DURATION
	}
	state.active_inbound_diplomatic_mission = mission
	state.inbound_mission_cooldown_weeks = DEFAULT_INBOUND_COOLDOWN_WEEKS
	return {
		"ok": true,
		"mission": mission.duplicate(true),
		"message": "Aeronave diplomática de %s decolou rumo à nossa capital com proposta estratégica." % s_name
	}


static func advance_inbound_ai_mission(
	state: RefCounted,
	catalog: RefCounted,
	delta_seconds: float
) -> Dictionary:
	if state == null or typeof(state.active_inbound_diplomatic_mission) != TYPE_DICTIONARY or delta_seconds <= 0.0:
		return {"active": false, "completed": false}

	var m: Dictionary = (state.active_inbound_diplomatic_mission as Dictionary).duplicate(true)
	var dur: float = maxf(0.25, float(m.get("duration", INBOUND_FLIGHT_DURATION)))
	var next_prog: float = float(m.get("progress", 0.0)) + (delta_seconds / dur)

	if next_prog < 1.0:
		m["progress"] = next_prog
		state.active_inbound_diplomatic_mission = m
		return {
			"active": true,
			"completed": false,
			"progress": next_prog
		}

	var sid: String = str(m.get("sender_country_id", ""))
	var s_name: String = str(m.get("sender_name", sid.to_upper()))
	var s_bloc: String = str(m.get("sender_bloc", "non_aligned"))
	var dil_id: String = str(m.get("dilemma_id", "dilem_strategic_trade"))
	var raw_dil: Dictionary = catalog.get_random_event(dil_id) if catalog != null else {}
	if raw_dil.is_empty() and catalog != null and not catalog.random_events.is_empty():
		raw_dil = (catalog.random_events[0] as Dictionary).duplicate(true)

	var dilemma: Dictionary = raw_dil.duplicate(true)
	dilemma["id"] = str(dilemma.get("id", dil_id))
	dilemma["sender_country_id"] = sid
	dilemma["sender_name"] = s_name
	dilemma["sender_bloc"] = s_bloc
	dilemma["is_inbound_mission"] = true
	var bloc_lbl: String = state.get_bloc_display_name(s_bloc, catalog) if catalog != null else s_bloc
	dilemma["sender_badge"] = "MISSÃO DIPLOMÁTICA DE %s · %s" % [s_name.to_upper(), bloc_lbl.to_upper()]
	dilemma["description"] = "Emissários especiais de %s (%s) desembarcaram na capital trazendo despacho oficial: %s" % [
		s_name,
		bloc_lbl,
		str(dilemma.get("description", ""))
	]

	var ch_list: Array = []
	var orig_choices: Array = dilemma.get("choices", []) as Array
	for ci: int in range(orig_choices.size()):
		var ch_d: Dictionary = (orig_choices[ci] as Dictionary).duplicate(true)
		ch_d["tilts_favor_to_sender"] = (ci == 0)
		ch_list.append(ch_d)
	dilemma["choices"] = ch_list

	state.active_inbound_diplomatic_mission = null
	state.pending_inbound_dilemma = dilemma
	return {
		"active": false,
		"completed": true,
		"dilemma": dilemma.duplicate(true)
	}


static func resolve_inbound_dilemma(
	state: RefCounted,
	catalog: RefCounted,
	dilemma_id: String,
	choice_id: String
) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado inválido."}

	var dil: Dictionary = {}
	if typeof(state.pending_inbound_dilemma) == TYPE_DICTIONARY:
		var pend: Dictionary = state.pending_inbound_dilemma as Dictionary
		if dilemma_id.is_empty() or str(pend.get("id", "")) == dilemma_id:
			dil = pend.duplicate(true)
	if dil.is_empty():
		dil = catalog.get_random_event(dilemma_id)
	if dil.is_empty():
		return {"ok": false, "message": "Proposta diplomática estrangeira não encontrada."}

	var chosen: Dictionary = {}
	var chosen_idx: int = -1
	var choices: Array = dil.get("choices", []) as Array
	for i: int in range(choices.size()):
		var ch: Dictionary = choices[i] as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			chosen_idx = i
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção diplomática inválida."}

	var sid: String = str(dil.get("sender_country_id", ""))
	var s_name: String = str(dil.get("sender_name", sid.to_upper()))
	var s_bloc: String = str(dil.get("sender_bloc", "non_aligned"))
	var accepted: bool = bool(chosen.get("tilts_favor_to_sender", chosen_idx == 0))

	# Resolve core dilemma effects cleanly without clobbering any unrelated pending_random_event
	var saved_pre: Variant = state.pending_random_event
	state.pending_random_event = dil
	var base_res: Dictionary = RandomEventSystemScript.resolve_random_event(state, catalog, str(dil.get("id", dilemma_id)), choice_id)
	state.pending_random_event = saved_pre
	state.pending_inbound_dilemma = null

	if not bool(base_res.get("ok", false)):
		return base_res

	var favor_info: Dictionary = apply_inbound_favor_shift(state, catalog, sid, s_bloc, accepted)
	var extra_msg: String = str(favor_info.get("note", ""))
	var full_msg: String = str(base_res.get("message", ""))
	if not extra_msg.is_empty():
		full_msg += " " + extra_msg

	return {
		"ok": true,
		"dilemma_id": str(dil.get("id", dilemma_id)),
		"choice_id": choice_id,
		"sender_country_id": sid,
		"sender_name": s_name,
		"sender_bloc": s_bloc,
		"favor_tilted": accepted,
		"favor_info": favor_info,
		"message": full_msg
	}


static func apply_inbound_favor_shift(
	state: RefCounted,
	catalog: RefCounted,
	sender_id: String,
	sender_bloc: String,
	accepted: bool
) -> Dictionary:
	var note: String = ""
	var sender_name: String = str(catalog.get_country(sender_id).get("name", sender_id.to_upper())) if (catalog != null and not sender_id.is_empty()) else sender_id.to_upper()
	if accepted:
		if not sender_id.is_empty() and state.ai_nations.has(sender_id):
			var ai_s: Dictionary = (state.ai_nations[sender_id] as Dictionary).duplicate(true)
			var nr_s: float = clampf(roundf((float(ai_s.get("relation_with_player", 0.0)) + 12.0) * 10.0) / 10.0, -100.0, 100.0)
			ai_s["relation_with_player"] = nr_s
			ai_s["stance"] = GameStateScript.relation_to_stance(nr_s)
			state.ai_nations[sender_id] = ai_s

		if sender_bloc != "non_aligned" and not sender_bloc.is_empty():
			if state.player_bloc == "non_aligned":
				var cur_sup: Dictionary = state.bloc_alignment_support.duplicate(true)
				var prev_t: String = str(cur_sup.get("target_bloc", ""))
				var prev_l: int = int(cur_sup.get("level", 0))
				var new_l: int = clampi(prev_l + 1, 1, 2) if prev_t == sender_bloc else 1
				state.bloc_alignment_support = {"target_bloc": sender_bloc, "level": new_l}
			for cid: String in state.ai_nations.keys():
				if cid == sender_id:
					continue
				var o_ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
				var ob: String = str(o_ai.get("bloc", "non_aligned"))
				var shift: float = 0.0
				if ob == sender_bloc:
					shift = 4.0
				elif ob != "non_aligned":
					shift = -5.0
				if absf(shift) > 0.01:
					var nr_o: float = clampf(roundf((float(o_ai.get("relation_with_player", 0.0)) + shift) * 10.0) / 10.0, -100.0, 100.0)
					o_ai["relation_with_player"] = nr_o
					o_ai["stance"] = GameStateScript.relation_to_stance(nr_o)
					state.ai_nations[cid] = o_ai
			var b_lbl: String = state.get_bloc_display_name(sender_bloc, catalog) if catalog != null else sender_bloc
			note = "Favorecimento diplomático inclinado para %s (+12 Relação com %s, -5 com rivais)." % [b_lbl, sender_name]
		else:
			note = "Laços bilaterais estreitados com %s (+12 Relação)." % sender_name
	else:
		if not sender_id.is_empty() and state.ai_nations.has(sender_id):
			var ai_d: Dictionary = (state.ai_nations[sender_id] as Dictionary).duplicate(true)
			var nr_d: float = clampf(roundf((float(ai_d.get("relation_with_player", 0.0)) - 4.0) * 10.0) / 10.0, -100.0, 100.0)
			ai_d["relation_with_player"] = nr_d
			ai_d["stance"] = GameStateScript.relation_to_stance(nr_d)
			state.ai_nations[sender_id] = ai_d
		note = "Proposta de %s recusada em defesa da autonomia nacional (-4 Relação)." % sender_name

	return {"accepted": accepted, "note": note}


static func _select_strongest_rival_guarantor(state: RefCounted, excluded_id: String) -> String:
	var best_id: String = ""
	var best_power: float = -1.0
	for cid: String in state.ai_nations.keys():
		if cid == excluded_id:
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var b: String = str(ai.get("bloc", "non_aligned"))
		if b == "non_aligned":
			continue
		if state.player_bloc != "non_aligned" and b == state.player_bloc:
			continue
		var pwr: float = float(ai.get("military_power", 0.0))
		if pwr > best_power:
			best_power = pwr
			best_id = cid
	return best_id


static func _pick_primary_resource(country: Dictionary) -> String:
	var res: Dictionary = country.get("resource_output", {}) as Dictionary
	var oil: float = float(res.get("oil", 0.0))
	var ore: float = float(res.get("ore", 0.0))
	var food: float = float(res.get("food", 0.0))
	if oil >= ore and oil >= food:
		return "oil"
	if ore >= food:
		return "ore"
	return "food"


static func _res_label_pt(res_key: String) -> String:
	match res_key:
		"oil":
			return "Petróleo"
		"ore":
			return "Minério"
		"food":
			return "Alimentos"
		_:
			return res_key
