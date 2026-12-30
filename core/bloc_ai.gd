class_name BlocAI
extends RefCounted

const GameStateScript = preload("res://core/game_state.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")

const ERA1_BLOCS: Array[String] = ["allies", "axis", "comintern"]
const ERA23_BLOCS: Array[String] = ["pole_alpha", "pole_beta"]


static func get_available_blocs(era: int, state: RefCounted = null) -> Array[String]:
	var blocs: Array[String] = []
	if era >= 2:
		blocs.assign(ERA23_BLOCS)
		return blocs
	blocs.assign(ERA1_BLOCS)
	if state != null and (state.active_alt_scenarios.has("alt_sovereign_south") or state.player_bloc == "sovereign_league"):
		blocs.append("sovereign_league")
	return blocs


## Fonte única da verdade para todos os países integrantes de um bloco/aliança (Jogador + IA).
static func get_bloc_members(state: RefCounted, catalog: RefCounted, bloc_id: String) -> Array:
	var members: Array = []
	if state == null:
		return members
	if state.player_bloc == bloc_id:
		var p_def: Dictionary = catalog.get_country(state.player_country_id) if catalog != null else {}
		members.append({
			"id": state.player_country_id,
			"name": str(p_def.get("name", state.player_country_id.to_upper())),
			"is_player": true
		})
	var ai_keys: Array = state.ai_nations.keys()
	ai_keys.sort()
	for cid_var: Variant in ai_keys:
		var cid: String = str(cid_var)
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		if str(ai.get("bloc", "non_aligned")) == bloc_id:
			var c_def: Dictionary = catalog.get_country(cid) if catalog != null else {}
			members.append({
				"id": cid,
				"name": str(c_def.get("name", cid.to_upper())),
				"is_player": false
			})
	return members


static func get_all_bloc_rosters(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var rosters: Dictionary = {}
	if state == null:
		return rosters
	var seen_blocs: Array[String] = get_available_blocs(state.era, state)
	if not seen_blocs.has(state.player_bloc):
		seen_blocs.append(state.player_bloc)
	for cid_var: Variant in state.ai_nations.keys():
		var b: String = str((state.ai_nations[cid_var] as Dictionary).get("bloc", "non_aligned"))
		if not seen_blocs.has(b):
			seen_blocs.append(b)
	for b_id: String in seen_blocs:
		var m_list: Array = get_bloc_members(state, catalog, b_id)
		if not m_list.is_empty():
			rosters[b_id] = m_list
	return rosters


static func support_or_align_bloc(
	state: RefCounted,
	target_bloc: String,
	catalog: RefCounted = null
) -> Dictionary:
	var valid_blocs: Array[String] = get_available_blocs(state.era, state)
	if not valid_blocs.has(target_bloc):
		return {"ok": false, "message": "Bloco geopolítico inválido para a Era %d." % state.era}

	var bloc_label: String = _resolve_bloc_label(state, target_bloc, catalog)
	var current_target: String = str(state.bloc_alignment_support.get("target_bloc", ""))
	var current_level: int = int(state.bloc_alignment_support.get("level", 0))

	if state.player_bloc != "non_aligned" and state.player_bloc == target_bloc:
		return {"ok": false, "message": "Sua nação já está formalmente alinhada ao %s." % bloc_label}

	if state.player_bloc != "non_aligned" and state.player_bloc != target_bloc:
		return {"ok": false, "message": "Ação exclusiva para países não-alinhados."}

	if current_level == 1 and current_target == target_bloc:
		state.player_bloc = target_bloc
		state.bloc_alignment_support = {"target_bloc": target_bloc, "level": 2}
		state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 15.0
		var stockpile: Dictionary = state.nation.get("stockpile", {}) as Dictionary
		stockpile["oil"] = float(stockpile.get("oil", 0.0)) + 10.0
		stockpile["ore"] = float(stockpile.get("ore", 0.0)) + 10.0
		state.nation["stockpile"] = stockpile
		state.global_tension = clampf(state.global_tension + 4.5, 0.0, 100.0)
		_shift_bloc_relations(state, target_bloc, 25.0, -25.0, valid_blocs)
		return {
			"ok": true,
			"level": 2,
			"message": "Alinhamento formal concluído com %s! Recebeu +15 P&D e suprimentos estratégicos." % bloc_label
		}

	state.bloc_alignment_support = {"target_bloc": target_bloc, "level": 1}
	state.global_tension = clampf(state.global_tension + 2.0, 0.0, 100.0)
	_shift_bloc_relations(state, target_bloc, 18.0, -12.0, valid_blocs)
	return {
		"ok": true,
		"level": 1,
		"message": "Apoio logístico declarado a %s! Auxílio trimestral ativado. Acione novamente para alinhamento formal." % bloc_label
	}


static func run_espionage_operation(state: RefCounted, target_country_id: String) -> Dictionary:
	if state.era < 2:
		return {"ok": false, "message": "Operações de espionagem estratégica liberam a partir da Era 2 (Guerra Fria)."}
	if not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "Alvo inválido para operação de inteligência."}
	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < 16.0:
		return {"ok": false, "message": "Tesouro insuficiente para operação de inteligência (custo: $ 16M)."}

	state.nation["treasury"] = roundf((treasury - 16.0) * 10.0) / 10.0
	state.espionage_level = clampf(state.espionage_level + 6.0, 0.0, 100.0)
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 14.0
	state.arms_race_index = clampf(state.arms_race_index + 3.0, 0.0, 100.0)
	state.global_tension = clampf(state.global_tension + 2.5, 0.0, 100.0)

	var ai: Dictionary = state.ai_nations[target_country_id] as Dictionary
	var rel: float = clampf(float(ai.get("relation_with_player", 0.0)) - 8.0, -100.0, 100.0)
	ai["relation_with_player"] = rel
	ai["stance"] = GameStateScript.relation_to_stance(rel)
	state.ai_nations[target_country_id] = ai

	return {"ok": true, "message": "Operação de inteligência concluída: +14 P&D e Espionagem +6 (Tensão +2.5)."}


static func reaffirm_neutrality(state: RefCounted) -> Dictionary:
	if state.player_bloc != "non_aligned":
		return {"ok": false, "message": "Sua nação já integra um bloco formal."}
	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < 10.0:
		return {"ok": false, "message": "Tesouro insuficiente para conferência de neutralidade (custo: $ 10M)."}
	state.nation["treasury"] = roundf((treasury - 10.0) * 10.0) / 10.0
	state.bloc_alignment_support = {"target_bloc": "", "level": 0}
	state.pending_diplomatic_cooling += 3.0
	state.global_tension = clampf(state.global_tension - 3.0, 0.0, 100.0)
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var rel: float = clampf(float(ai.get("relation_with_player", 0.0)) + 4.0, -100.0, 100.0)
		ai["relation_with_player"] = rel
		ai["stance"] = GameStateScript.relation_to_stance(rel)
		state.ai_nations[cid] = ai
	return {"ok": true, "message": "Neutralidade armada reafirmada. Tensão Global reduzida em 3 pontos."}


static func diplomatic_outreach(state: RefCounted, target_country_id: String) -> Dictionary:
	if not state.ai_nations.has(target_country_id):
		return {"ok": false, "message": "País alvo indisponível para diplomacia."}
	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < 12.0:
		return {"ok": false, "message": "Tesouro insuficiente para missão diplomática (custo: $ 12M)."}
	state.nation["treasury"] = roundf((treasury - 12.0) * 10.0) / 10.0
	var ai: Dictionary = state.ai_nations[target_country_id] as Dictionary
	var rel: float = clampf(float(ai.get("relation_with_player", 0.0)) + 14.0, -100.0, 100.0)
	ai["relation_with_player"] = rel
	ai["stance"] = GameStateScript.relation_to_stance(rel)
	state.ai_nations[target_country_id] = ai
	state.pending_diplomatic_cooling += 2.0
	return {"ok": true, "message": "Missão diplomática enviada. Relação bilateral melhorada (+14)."}


static func mobilize_division(state: RefCounted) -> Dictionary:
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var stockpile: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	var ore: float = float(stockpile.get("ore", 0.0))
	var food: float = float(stockpile.get("food", 0.0))
	if treasury < 20.0 or ore < 8.0 or food < 8.0:
		return {"ok": false, "message": "Recursos insuficientes para mobilizar divisão (requer $ 20M no Caixa, 8 Minério e 8 Alimentos)."}
	state.nation["treasury"] = roundf((treasury - 20.0) * 10.0) / 10.0
	stockpile["ore"] = roundf((ore - 8.0) * 10.0) / 10.0
	stockpile["food"] = roundf((food - 8.0) * 10.0) / 10.0
	state.nation["stockpile"] = stockpile
	MilitaryOobSystemScript.change_land_divisions(state.nation, 1)
	state.global_tension = clampf(state.global_tension + 1.2, 0.0, 100.0)
	return {"ok": true, "message": "Nova divisão mobilizada! Total agora: %d divisões." % int(state.nation["divisions"])}


static func adjust_front_divisions(state: RefCounted, front_id: String, delta: int) -> Dictionary:
	for i: int in range(state.fronts.size()):
		var front: Dictionary = state.fronts[i] as Dictionary
		if str(front.get("id", "")) != front_id or str(front.get("status", "")) != "active":
			continue
		var current_assigned: int = int(front.get("player_divisions_assigned", 0))
		if delta > 0:
			var free_divs: int = state.get_free_divisions()
			if free_divs < delta:
				return {"ok": false, "message": "Sem divisões disponíveis na reserva para reforçar esta frente."}
			front["player_divisions_assigned"] = current_assigned + delta
		elif delta < 0:
			if current_assigned + delta < 0:
				return {"ok": false, "message": "A frente não possui tantas divisões alocadas."}
			front["player_divisions_assigned"] = current_assigned + delta
		state.fronts[i] = front
		return {"ok": true, "message": "Divisões na frente ajustadas para %d." % int(front["player_divisions_assigned"])}
	return {"ok": false, "message": "Frente ativa não encontrada."}


static func assign_max_divisions_to_front(state: RefCounted, front_id: String) -> Dictionary:
	var free_divs: int = state.get_free_divisions()
	if free_divs <= 0:
		return {"ok": false, "message": "Não há divisões livres na reserva para enviar."}
	return adjust_front_divisions(state, front_id, free_divs)


static func launch_front_offensive(state: RefCounted, catalog: RefCounted, front_id: String) -> Dictionary:
	for i: int in range(state.fronts.size()):
		var front: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(front.get("id", "")) != front_id or str(front.get("status", "")) != "active":
			continue

		var assigned: int = int(front.get("player_divisions_assigned", 0))
		if assigned <= 0:
			var free_d: int = state.get_free_divisions()
			if free_d > 0:
				assigned = maxi(1, ceili(float(free_d) * 0.5))
				front["player_divisions_assigned"] = assigned
			else:
				return {"ok": false, "message": "Aloque ao menos 1 divisão nesta frente antes de lançar a ofensiva."}

		if bool(front.get("offensive_launched", false)):
			return {"ok": false, "message": "Ofensiva já está em marcha nesta frente! Acione o relógio (1x/5x/10x) ou avance o turno."}

		var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
		var cur_oil: float = float(stock.get("oil", 0.0))
		var fueled: bool = (cur_oil >= 3.0)
		if fueled:
			stock["oil"] = roundf((cur_oil - 3.0) * 10.0) / 10.0
			state.nation["stockpile"] = stock

		front["offensive_launched"] = true
		front["offensive_fueled"] = fueled
		var enemy_str: float = maxf(25.0, float(front.get("enemy_strength", 70.0)))
		var player_str: float = float(assigned) * 15.5 + float(state.get_total_units_in_service()) * 6.0
		var fuel_mult: float = 1.0 if fueled else 0.55
		var opening_push: float = clampf(((player_str * fuel_mult) / maxf(20.0, player_str + enemy_str)) * 12.0, 2.5, 9.5)
		var new_prog: float = clampf(float(front.get("progress", 0.0)) + opening_push, -100.0, 100.0)
		front["progress"] = roundf(new_prog * 10.0) / 10.0
		state.fronts[i] = front

		var opp_id: String = str(front.get("opponent_country_id", ""))
		var opp_name: String = str(catalog.get_country(opp_id).get("name", opp_id.to_upper())) if catalog != null else opp_id.to_upper()
		var fuel_note: String = "(-3 Petróleo · +15% poder de assalto)" if fueled else "(Sem Petróleo: eficiência reduzida! Compre no Mercado Global ou expanda Refinarias)"
		return {
			"ok": true,
			"fueled": fueled,
			"opening_push": roundf(opening_push * 10.0) / 10.0,
			"progress": float(front["progress"]),
			"message": "OFENSIVA LANÇADA contra %s com %d DIV! Avanço inicial %s%% %s." % [
				opp_name,
				assigned,
				CurrencyFormatterScript.dec(opening_push, true),
				fuel_note
			]
		}
	return {"ok": false, "message": "Frente ativa não encontrada para lançar ofensiva."}


static func open_front(
	state: RefCounted,
	catalog: RefCounted,
	opponent_country_id: String
) -> Dictionary:
	for f_var: Variant in state.fronts:
		var existing: Dictionary = f_var as Dictionary
		if str(existing.get("opponent_country_id", "")) == opponent_country_id and str(existing.get("status", "")) == "active":
			return existing

	var opp_country: Dictionary = catalog.get_country(opponent_country_id)
	var opp_name: String = str(opp_country.get("name", opponent_country_id.to_upper()))
	var ai_data: Dictionary = state.ai_nations.get(opponent_country_id, {}) as Dictionary
	var opp_power: float = float(ai_data.get("military_power", 90.0))

	var initial_assigned: int = _allocate_initial_divisions_for_new_front(state)

	var front_id: String = "front_%d" % state.next_front_seq
	state.next_front_seq += 1

	var era_scale: float = 0.58 if state.era == 1 else (0.64 if state.era == 2 else 0.72)
	var enemy_strength: float = clampf(opp_power * era_scale, 45.0, 210.0)
	var new_front: Dictionary = {
		"id": front_id,
		"opponent_country_id": opponent_country_id,
		"name": "Frente contra %s" % opp_name,
		"progress": 0.0,
		"enemy_strength": roundf(enemy_strength * 10.0) / 10.0,
		"player_divisions_assigned": initial_assigned,
		"offensive_launched": false,
		"offensive_fueled": true,
		"status": "active",
		"opened_on_turn": state.turn
	}
	state.fronts.append(new_front)
	return new_front


static func _allocate_initial_divisions_for_new_front(state: RefCounted) -> int:
	var free_divs: int = state.get_free_divisions()
	if free_divs > 0:
		var desired: int = ceili(float(free_divs) * 0.5)
		return clampi(desired, 1, free_divs)

	var donor_idx: int = -1
	var max_assigned: int = 1
	for i: int in range(state.fronts.size()):
		var f: Dictionary = state.fronts[i] as Dictionary
		if str(f.get("status", "")) != "active":
			continue
		var assigned: int = int(f.get("player_divisions_assigned", 0))
		if assigned > max_assigned:
			max_assigned = assigned
			donor_idx = i
	if donor_idx != -1:
		var donor: Dictionary = state.fronts[donor_idx] as Dictionary
		donor["player_divisions_assigned"] = int(donor.get("player_divisions_assigned", 1)) - 1
		state.fronts[donor_idx] = donor
		return 1
	return 0


static func process_turn(
	state: RefCounted,
	catalog: RefCounted,
	rng: RefCounted
) -> Dictionary:
	# 1. Phase-calibrated Global Tension & Arms Race evolution (Peace phases cool down; Endgame Infinite oscillates dynamically)
	var era_drift: float = 2.4 if state.era == 1 else (1.3 if state.era == 2 else 2.1)
	if state.is_peace_phase:
		era_drift = -0.6 if state.global_tension > 36.0 else 0.35
	elif state.is_endgame_infinite:
		era_drift = 1.4 + sin(float(state.turn) * 0.45) * 1.1
	var defense_share: int = int(state.budget.get("defense", 25))
	var science_share: int = int(state.budget.get("science", 25))
	var rearm_signal: float = 1.6 if defense_share >= 35 else 0.0
	var prod_signal: float = float(state.production_queue.size()) * 0.6
	var cooling: float = state.pending_diplomatic_cooling
	state.pending_diplomatic_cooling = 0.0

	if state.era == 2:
		var race_gain: float = (1.1 if state.is_peace_phase else 2.2) + (1.4 if science_share >= 25 else 0.4) + float(state.production_queue.size()) * 0.8
		state.arms_race_index = clampf(roundf((state.arms_race_index + race_gain) * 10.0) / 10.0, 0.0, 100.0)
	elif state.era == 3:
		if state.global_tension >= 65.0:
			state.cyber_defense_level = clampf(state.cyber_defense_level - 1.2, 0.0, 100.0)

	var tension_delta: float = era_drift + rearm_signal + prod_signal - cooling
	state.global_tension = clampf(roundf((state.global_tension + tension_delta) * 10.0) / 10.0, 0.0, 100.0)

	# 2. Update AI nations' military power, tech power, Era weapon tier & relations
	var most_hostile_id: String = ""
	var lowest_relation: float = 999.0

	var diff_params: Dictionary = DifficultyConfigScript.get_effective_params(state.difficulty_mode, int(state.mastery_level))
	var ai_growth_mult: float = float(diff_params.get("ai_growth_mult", 1.0))
	var counterattack_enabled: bool = bool(diff_params.get("counterattack_enabled", true))
	var sabotage_enabled: bool = bool(diff_params.get("sabotage_enabled", false)) or int(state.mastery_level) >= 9

	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
		var current_power: float = float(ai.get("military_power", 80.0))
		var current_tech: float = float(ai.get("tech_power", 45.0))
		ai["weapon_tier"] = maxi(int(ai.get("weapon_tier", 1)), state.era)

		var base_mil_step: float = (0.75 + rng.next_float() * 0.55) if state.is_peace_phase else ((1.5 + (state.global_tension / 55.0) + rng.next_float() * 1.2) if state.era != 2 else (0.95 + rng.next_float() * 0.85))
		var base_tech_step: float = ((1.9 if state.is_peace_phase else 0.7) if state.era == 1 else (2.4 if state.era == 2 else 2.0)) + rng.next_float() * 0.5
		var mil_growth: float = base_mil_step * ai_growth_mult
		var tech_growth: float = base_tech_step * ai_growth_mult
		ai["military_power"] = roundf((current_power + mil_growth) * 10.0) / 10.0
		ai["tech_power"] = clampf(roundf((current_tech + tech_growth) * 10.0) / 10.0, 0.0, 100.0)

		var rel: float = float(ai.get("relation_with_player", 0.0))
		if not state.is_peace_phase and state.global_tension >= 58.0 and _are_rival_blocs(state.player_bloc, ai_bloc):
			rel -= (2.5 if state.era == 2 else 4.5)
		elif not state.is_peace_phase and state.global_tension >= 68.0 and state.player_bloc == "non_aligned" and ai_bloc != "non_aligned":
			var sup_target: String = str(state.bloc_alignment_support.get("target_bloc", ""))
			if not sup_target.is_empty() and sup_target != ai_bloc:
				rel -= 3.5
			elif sup_target.is_empty():
				rel -= 1.5

		rel = clampf(roundf(rel * 10.0) / 10.0, -100.0, 100.0)
		ai["relation_with_player"] = rel
		ai["stance"] = GameStateScript.relation_to_stance(rel)
		state.ai_nations[cid] = ai

		if rel < lowest_relation and (ai_bloc != "non_aligned" or rel <= -55.0):
			lowest_relation = rel
			most_hostile_id = cid

	# 2B. Anti-Snowball Brake #4: Anti-Hegemonic Coalition (embargo + defensive pact against runaway player)
	var coalition_events: Array[String] = evaluate_anti_hegemony_coalition(state, catalog)

	# 2C. Anti-Snowball Brake #5 (Hard Mode): Hostile AI Sabotage with 1-turn advance intelligence warning
	var sabotage_events: Array[String] = _process_ai_sabotage_step(state, catalog, most_hostile_id, lowest_relation, sabotage_enabled, rng)

	# 3. Direct war threshold is strongly deterred in Peace Phases & Era 2, escalated in War Phases + opportunistic counter-front
	var opened_fronts: Array = []
	var active_count: int = state.get_active_fronts_count()
	var front_tension_threshold: float = 93.0 if state.is_peace_phase else (68.0 if state.era == 1 else (86.0 if state.era == 2 else 70.0))
	var forced_tension_threshold: float = 97.0 if state.is_peace_phase else (80.0 if state.era == 1 else (94.0 if state.era == 2 else 82.0))

	var unguarded_border_opportunity: bool = (
		counterattack_enabled
		and not state.is_peace_phase
		and active_count == 1
		and state.get_free_divisions() == 0
		and state.global_tension >= 64.0
		and lowest_relation <= -58.0
	)

	if active_count < 2 and not most_hostile_id.is_empty() and (state.global_tension >= front_tension_threshold or unguarded_border_opportunity):
		var hostile_ai: Dictionary = state.ai_nations[most_hostile_id] as Dictionary
		var hostile_rel: float = float(hostile_ai.get("relation_with_player", 0.0))
		var should_open: bool = (hostile_rel <= -45.0) or unguarded_border_opportunity or (state.global_tension >= forced_tension_threshold and active_count == 0)
		if should_open:
			var already_fighting: bool = false
			for f_var: Variant in state.fronts:
				var f: Dictionary = f_var as Dictionary
				if str(f.get("opponent_country_id", "")) == most_hostile_id and str(f.get("status", "")) == "active":
					already_fighting = true
					break
			if not already_fighting:
				var created_front: Dictionary = open_front(state, catalog, most_hostile_id)
				opened_fronts.append(created_front.duplicate(true))

	# 4. Autonomous AI-vs-AI Wars (muted during Peace Phases so post-war reconstruction feels authentic!)
	var ai_war_events: Array = []
	if not state.is_peace_phase:
		var war_rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
		ai_war_events = process_ai_wars_step(state, catalog, war_rng, 1.0)
		state.diplomacy_rng_state = war_rng.state

	return {
		"tension_delta": roundf(tension_delta * 10.0) / 10.0,
		"global_tension": state.global_tension,
		"arms_race_index": state.arms_race_index,
		"opened_fronts": opened_fronts,
		"ai_war_events": ai_war_events,
		"coalition_events": coalition_events,
		"sabotage_events": sabotage_events
	}


## Avalia e atualiza a Coalizão Anti-Hegemônica (ativa quando jogador conquista >= 3 países ou dispara >= 1.38x acima do #2).
static func evaluate_anti_hegemony_coalition(state: RefCounted, catalog: RefCounted) -> Array[String]:
	var events: Array[String] = []
	if state == null:
		return events

	var coal: Dictionary = (state.anti_hegemony_coalition as Dictionary).duplicate(true)
	var was_active: bool = bool(coal.get("active", false))
	var conquered_cnt: int = state.conquered_tributes.size()

	var eff_p: Dictionary = DifficultyConfigScript.get_effective_params(state.difficulty_mode, int(state.mastery_level))
	var conquest_req: int = int(eff_p.get("coalition_conquest_req", 3))
	var lead_ratio: float = float(eff_p.get("coalition_lead_ratio", 1.38))

	var rank_info: Dictionary = EndingSystemScript.compute_superpower_ranking(state, catalog)
	var standings: Array = rank_info.get("standings", []) as Array
	var is_runaway_leader: bool = false
	if state.total_turns_elapsed >= 12 and int(rank_info.get("player_rank", 9)) == 1 and standings.size() >= 2:
		var p_sc: float = float((standings[0] as Dictionary).get("score", 0.0))
		var second_sc: float = maxf(1.0, float((standings[1] as Dictionary).get("score", 1.0)))
		if p_sc >= second_sc * lead_ratio and (state.player_invasions_launched >= 1 or state.global_tension >= 65.0):
			is_runaway_leader = true

	var should_trigger: bool = (conquered_cnt >= conquest_req) or is_runaway_leader
	if should_trigger and not was_active:
		var members: Array = []
		for cid: String in state.ai_nations.keys():
			if state.conquered_tributes.has(cid):
				continue
			var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
			var rel: float = float(ai.get("relation_with_player", 0.0))
			var same_formal_bloc: bool = (state.player_bloc != "non_aligned" and str(ai.get("bloc", "")) == state.player_bloc)
			if not same_formal_bloc and rel < 25.0:
				members.append(cid)
				var new_rel: float = clampf(roundf((rel - 18.0) * 10.0) / 10.0, -100.0, 100.0)
				ai["relation_with_player"] = new_rel
				ai["stance"] = GameStateScript.relation_to_stance(new_rel)
				state.ai_nations[cid] = ai
		if not members.is_empty():
			coal["active"] = true
			coal["members"] = members
			coal["calm_turns"] = 0
			state.anti_hegemony_coalition = coal
			events.append("COALIZÃO ANTI-HEGEMÔNICA FORMADA: %d nações firmaram embargo coordenado e pacto de defesa mútua para conter sua hegemonia!" % members.size())
	elif was_active:
		# Dissolve fairly if tension cools (< 48), no active offensive invasions, and conquered < 3 for 6 turns
		var peaceful_now: bool = (state.get_active_fronts_count() == 0 and state.global_tension < 48.0 and conquered_cnt < 3)
		var calm: int = int(coal.get("calm_turns", 0))
		calm = (calm + 1) if peaceful_now else 0
		coal["calm_turns"] = calm
		if calm >= 6:
			coal["active"] = false
			coal["members"] = []
			coal["calm_turns"] = 0
			events.append("DISTENSÃO GLOBAL: após 6 trimestres pacíficos, a Coalizão Anti-Hegemônica suspendeu o embargo conjunto.")
		state.anti_hegemony_coalition = coal
	return events


static func _process_ai_sabotage_step(
	state: RefCounted,
	catalog: RefCounted,
	hostile_id: String,
	lowest_rel: float,
	sabotage_enabled: bool,
	rng: RefCounted
) -> Array[String]:
	var out: Array[String] = []
	if not sabotage_enabled:
		state.pending_ai_sabotage_warning = null
		return out

	var eff_sab: Dictionary = DifficultyConfigScript.get_effective_params(state.difficulty_mode, int(state.mastery_level))
	var cyber_req: float = float(eff_sab.get("sabotage_cyber_req", 65.0))

	# Resolve previously warned sabotage (fair 1-turn advance notice!)
	if typeof(state.pending_ai_sabotage_warning) == TYPE_DICTIONARY:
		var warn_d: Dictionary = state.pending_ai_sabotage_warning as Dictionary
		state.pending_ai_sabotage_warning = null
		var att_name: String = str(warn_d.get("attacker_name", "Potência Rival"))
		var mp_b: Dictionary = MegaprojectSystemScript.compute_permanent_bonuses(state, catalog)
		if state.cyber_defense_level >= cyber_req or bool(mp_b.get("blocks_ai_sabotage", false)):
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + 2.0, 0.0, 100.0)
			out.append("CONTRA-INTELIGÊNCIA: sabotagem de %s neutralizada pelo escudo cibernético (+2%% Aprovação)!" % att_name)
		else:
			state.nation["industry"] = clampf(float(state.nation.get("industry", 40.0)) - 3.5, 0.0, 100.0)
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) - 14.0) * 10.0) / 10.0
			out.append("SABOTAGEM EXECUTADA por %s: -3,5 Indústria e -$ 14M em danos de infraestrutura!" % att_name)
		return out

	# Roll new 1-turn advance warning when a rival is deeply hostile
	if not hostile_id.is_empty() and lowest_rel <= -50.0 and state.turn >= 3 and rng.chance(0.28):
		var c_def: Dictionary = catalog.get_country(hostile_id) if catalog != null else {}
		var h_name: String = str(c_def.get("name", hostile_id.to_upper()))
		state.pending_ai_sabotage_warning = {
			"attacker_id": hostile_id,
			"attacker_name": h_name
		}
		out.append("ALERTA DE INTELIGÊNCIA (1T): agentes de %s preparam sabotagem industrial! Eleve Ciberdefesa (>= %.0f) ou melhore relações." % [h_name, cyber_req])
	return out


static func get_active_ai_wars(state: RefCounted) -> Array:
	var list: Array = []
	for w_var: Variant in state.ai_wars:
		var w: Dictionary = w_var as Dictionary
		if str(w.get("status", "")) == "active":
			list.append(w)
	return list


static func find_active_ai_war_for(state: RefCounted, country_id: String) -> Dictionary:
	for w_var: Variant in state.ai_wars:
		var w: Dictionary = w_var as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) == country_id or str(w.get("defender_id", "")) == country_id:
			return w
	return {}


static func open_ai_war(
	state: RefCounted,
	catalog: RefCounted,
	attacker_id: String,
	defender_id: String
) -> Dictionary:
	for w_var: Variant in state.ai_wars:
		var ex: Dictionary = w_var as Dictionary
		if str(ex.get("status", "")) != "active":
			continue
		var a0: String = str(ex.get("attacker_id", ""))
		var d0: String = str(ex.get("defender_id", ""))
		if (a0 == attacker_id and d0 == defender_id) or (a0 == defender_id and d0 == attacker_id):
			return ex

	var att_name: String = str(catalog.get_country(attacker_id).get("name", attacker_id.to_upper())) if catalog != null else attacker_id.to_upper()
	var def_name: String = str(catalog.get_country(defender_id).get("name", defender_id.to_upper())) if catalog != null else defender_id.to_upper()
	var wid: String = "aiwar_%d" % state.next_ai_war_seq
	state.next_ai_war_seq += 1

	var war_entry: Dictionary = {
		"id": wid,
		"attacker_id": attacker_id,
		"defender_id": defender_id,
		"attacker_name": att_name,
		"defender_name": def_name,
		"name": "%s × %s" % [att_name, def_name],
		"progress": 0.0,
		"status": "active",
		"opened_on_turn": state.turn
	}
	state.ai_wars.append(war_entry)

	if state.ai_nations.has(defender_id):
		var def_ai: Dictionary = state.ai_nations[defender_id] as Dictionary
		def_ai["under_attack"] = true
		state.ai_nations[defender_id] = def_ai

	return war_entry


static func process_ai_wars_step(
	state: RefCounted,
	catalog: RefCounted,
	rng: RefCounted,
	step_scale: float = 1.0
) -> Array:
	var events: Array = []
	var active_wars: Array = get_active_ai_wars(state)

	# Advance existing AI-vs-AI fronts
	for i: int in range(state.ai_wars.size()):
		var w: Dictionary = (state.ai_wars[i] as Dictionary).duplicate(true)
		if str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		if not state.ai_nations.has(att_id) or not state.ai_nations.has(def_id):
			w["status"] = "resolved"
			state.ai_wars[i] = w
			continue

		var att_ai: Dictionary = state.ai_nations[att_id] as Dictionary
		var def_ai: Dictionary = state.ai_nations[def_id] as Dictionary
		var att_score: float = float(att_ai.get("military_power", 90.0)) + float(att_ai.get("tech_power", 50.0)) * 0.35
		var def_score: float = float(def_ai.get("military_power", 90.0)) + float(def_ai.get("tech_power", 50.0)) * 0.35
		var swing: float = ((att_score - def_score) / maxf(40.0, att_score + def_score)) * 28.0 + (rng.next_float() - 0.5) * 14.0
		var new_prog: float = clampf(float(w.get("progress", 0.0)) + swing * step_scale, -100.0, 100.0)
		w["progress"] = roundf(new_prog * 10.0) / 10.0

		if absf(new_prog) >= 100.0:
			w["status"] = "resolved"
			var winner_id: String = att_id if new_prog >= 100.0 else def_id
			var loser_id: String = def_id if new_prog >= 100.0 else att_id
			var win_ai: Dictionary = state.ai_nations[winner_id] as Dictionary
			var lose_ai: Dictionary = state.ai_nations[loser_id] as Dictionary
			win_ai["military_power"] = roundf((float(win_ai.get("military_power", 90.0)) + 14.0) * 10.0) / 10.0
			lose_ai["military_power"] = maxf(45.0, roundf((float(lose_ai.get("military_power", 90.0)) - 12.0) * 10.0) / 10.0)
			lose_ai["under_attack"] = false
			win_ai["under_attack"] = false
			state.ai_nations[winner_id] = win_ai
			state.ai_nations[loser_id] = lose_ai
			var win_name: String = str(w.get("attacker_name", "")) if winner_id == att_id else str(w.get("defender_name", ""))
			var lose_name: String = str(w.get("defender_name", "")) if winner_id == att_id else str(w.get("attacker_name", ""))
			events.append("Desfecho Internacional: %s impôs vitória militar sobre %s!" % [win_name, lose_name])
		else:
			def_ai["under_attack"] = (new_prog > -10.0)
			att_ai["under_attack"] = (new_prog < -15.0)
			state.ai_nations[def_id] = def_ai
			state.ai_nations[att_id] = att_ai

		state.ai_wars[i] = w

	# Ignite new autonomous rival-bloc wars when tension rises (USA x Japan, Germany x UK, Germany x USSR, etc.)
	active_wars = get_active_ai_wars(state)
	var min_tension_for_ai_war: float = 41.0 if state.era == 1 else (58.0 if state.era == 2 else 46.0)
	if active_wars.size() < 3 and state.global_tension >= min_tension_for_ai_war:
		var historical_pairs: Array = [
			["deu", "gbr"],
			["jpn", "usa"],
			["deu", "ussr"],
			["deu", "usa"],
			["jpn", "gbr"],
			["ussr", "jpn"]
		]
		var picked_pair: Array = []
		for p_var: Variant in historical_pairs:
			var pair: Array = p_var as Array
			var c_a: String = str(pair[0])
			var c_b: String = str(pair[1])
			if not state.ai_nations.has(c_a) or not state.ai_nations.has(c_b):
				continue
			var b_a: String = str((state.ai_nations[c_a] as Dictionary).get("bloc", "non_aligned"))
			var b_b: String = str((state.ai_nations[c_b] as Dictionary).get("bloc", "non_aligned"))
			if not _are_rival_blocs(b_a, b_b):
				continue
			if not find_active_ai_war_for(state, c_a).is_empty() and not find_active_ai_war_for(state, c_b).is_empty():
				continue
			var dup: bool = false
			for aw_var: Variant in active_wars:
				var aw: Dictionary = aw_var as Dictionary
				var x0: String = str(aw.get("attacker_id", ""))
				var y0: String = str(aw.get("defender_id", ""))
				if (x0 == c_a and y0 == c_b) or (x0 == c_b and y0 == c_a):
					dup = true
					break
			if not dup:
				picked_pair = [c_a, c_b]
				break

		# Fallback for dynamic Era 2 / Era 3 poles
		if picked_pair.is_empty():
			var ai_ids: Array = state.ai_nations.keys()
			for idx_a: int in range(ai_ids.size()):
				var id_a: String = str(ai_ids[idx_a])
				var bl_a: String = str((state.ai_nations[id_a] as Dictionary).get("bloc", "non_aligned"))
				if bl_a == "non_aligned":
					continue
				for idx_b: int in range(idx_a + 1, ai_ids.size()):
					var id_b: String = str(ai_ids[idx_b])
					var bl_b: String = str((state.ai_nations[id_b] as Dictionary).get("bloc", "non_aligned"))
					if _are_rival_blocs(bl_a, bl_b) and find_active_ai_war_for(state, id_a).is_empty():
						picked_pair = [id_a, id_b]
						break
				if not picked_pair.is_empty():
					break

		if not picked_pair.is_empty() and (active_wars.is_empty() or rng.next_float() < 0.65):
			var opened_w: Dictionary = open_ai_war(state, catalog, str(picked_pair[0]), str(picked_pair[1]))
			events.append("GUERRA MUNDIAL EM CURSO: %s entrou em confronto armado contra %s!" % [
				str(opened_w.get("attacker_name", "")),
				str(opened_w.get("defender_name", ""))
			])

	return events


static func _shift_bloc_relations(
	state: RefCounted,
	favored_bloc: String,
	ally_delta: float,
	rival_delta: float,
	valid_blocs: Array[String]
) -> void:
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var ai_bloc: String = str(ai.get("bloc", "non_aligned"))
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if ai_bloc == favored_bloc:
			rel += ally_delta
		elif valid_blocs.has(ai_bloc):
			rel += rival_delta
		rel = clampf(rel, -100.0, 100.0)
		ai["relation_with_player"] = rel
		ai["stance"] = GameStateScript.relation_to_stance(rel)
		state.ai_nations[cid] = ai


static func _are_rival_blocs(bloc_a: String, bloc_b: String) -> bool:
	if bloc_a == "non_aligned" or bloc_b == "non_aligned":
		return false
	return bloc_a != bloc_b


static func _resolve_bloc_label(state: RefCounted, bloc_id: String, catalog: RefCounted) -> String:
	if catalog != null:
		return state.get_bloc_display_name(bloc_id, catalog)
	match bloc_id:
		"allies":
			return "Bloco Aliado"
		"axis":
			return "Bloco do Eixo"
		"comintern":
			return "Bloco Oriental"
		"sovereign_league":
			return "Liga Soberana do Sul"
		"pacific_empire":
			return "Império do Pacífico"
		"pole_alpha":
			return "Polo Alfa"
		"pole_beta":
			return "Polo Beta"
		_:
			return "Não-Alinhado"
