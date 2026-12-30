class_name EraTransitionSystem
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
## Diretor de Transição das 6 Fases Históricas + Endgame Infinito (1938–2035+):
## Fase 1 (era_1_ww2: 1938–1945 · 32T) -> Fase 2 (peace_1_rebuild: 1946–1952 · 28T)
## -> Fase 3 (era_2_coldwar: 1953–1989 · 48T) -> Fase 4 (peace_2_global: 1990–2024 · 44T)
## -> Fase 5 (era_3_ww3: 2025–2035 · 40T) -> Fase 6 (endgame_infinite: 2035+ · infinito).

const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")


static func transition_to_next_era(
	state: RefCounted,
	catalog: RefCounted,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	return transition_to_next_phase(state, catalog, autosave_enabled, autosave_path)


static func transition_to_next_phase(
	state: RefCounted,
	catalog: RefCounted,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado da campanha indisponível."}
	if not state.era_transition_ready and not state.victory_completed:
		return {"ok": false, "message": "A fase atual ainda não foi concluída."}

	var res: Dictionary = {"ok": false, "message": "Fase inválida."}
	match int(state.phase_index):
		1:
			res = _transition_phase1_to_peace1(state, catalog)
		2:
			res = _transition_peace1_to_era2_coldwar(state, catalog)
		3:
			res = _transition_era2_to_peace2(state, catalog)
		4:
			res = _transition_peace2_to_era3_ww3(state, catalog)
		5:
			res = enter_endgame_infinite(state, catalog, false, autosave_path)
		_:
			return {"ok": false, "message": "A campanha já está no Modo Infinito (Nova Ordem 2035+)."}

	if bool(res.get("ok", false)) and autosave_enabled:
		SaveManagerScript.save_game(state, autosave_path)
	return res


static func enter_endgame_infinite(
	state: RefCounted,
	_catalog: RefCounted = null,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado indisponível."}
	if typeof(state.ending_record) == TYPE_DICTIONARY and bool((state.ending_record as Dictionary).get("is_victory", false)):
		state.achieved_victory_record = (state.ending_record as Dictionary).duplicate(true)

	_sign_armistice_on_all_fronts(state)
	state.apply_phase_setup(6)
	state.era_transition_ready = false
	state.victory_completed = false
	state.defensive_fronts_lost_in_era = 0
	state.war_exhaustion_turns = 0
	state.turns_since_last_election = 8
	state.global_tension = clampf(state.global_tension * 0.72, 32.0, 58.0)
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 40.0

	var rec: Dictionary = {
		"from_phase": 5,
		"to_phase": 6,
		"from_era": 3,
		"to_era": 3,
		"phase_id": "endgame_infinite",
		"summary": "Nova Ordem Global (2035+) iniciada! A campanha agora prossegue sem limite de turnos, com eventos globais recorrentes, eleições periódicas, expansão orbital repetível e dossiê exportável do seu império."
	}
	state.era_history.append(rec)
	if autosave_enabled:
		SaveManagerScript.save_game(state, autosave_path)
	return {"ok": true, "transition": rec}


static func _transition_phase1_to_peace1(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var winning_bloc: String = _compute_winning_era1_bloc(state, catalog)
	_sign_armistice_on_all_fronts(state)

	state.apply_phase_setup(2)
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.war_exhaustion_turns = 0
	state.turns_since_last_election = 10
	state.global_tension = 28.0
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 18.0
	state.cold_war_poles["winning_era1_bloc"] = winning_bloc

	var rec: Dictionary = {
		"from_phase": 1,
		"to_phase": 2,
		"from_era": 1,
		"to_era": 1,
		"phase_id": "peace_1_rebuild",
		"winning_bloc": winning_bloc,
		"summary": "Armistício de 1945 assinado! O bloco '%s' emergiu vitorioso da 2ª Guerra Mundial. Inicia-se a Paz I — Reconstrução & Diplomacia (1946–1952 · 28 turnos): hora de erguer Megaprojetos Nacionais, recuperar a economia e preparar o país para as eleições e a nova ordem. A Oficina de Helicópteros está aberta." % _era1_bloc_name(winning_bloc)
	}
	state.era_history.append(rec)
	return {"ok": true, "transition": rec}


static func _transition_peace1_to_era2_coldwar(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var power_by_country: Dictionary = _rank_all_superpowers(state, catalog)
	var bloc_by_country: Dictionary = {}
	bloc_by_country[state.player_country_id] = state.player_bloc
	for cid: String in state.ai_nations.keys():
		bloc_by_country[cid] = str((state.ai_nations[cid] as Dictionary).get("bloc", "non_aligned"))

	var winning_bloc: String = str(state.cold_war_poles.get("winning_era1_bloc", ""))
	if winning_bloc.is_empty():
		winning_bloc = _compute_winning_era1_bloc(state, catalog)

	var winning_members: Array = []
	var other_members: Array = []
	for cid: String in power_by_country.keys():
		var entry: Dictionary = {"id": cid, "score": float(power_by_country[cid])}
		if str(bloc_by_country.get(cid, "")) == winning_bloc:
			winning_members.append(entry)
		else:
			other_members.append(entry)

	winning_members.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	other_members.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	var pole_alpha_leader: String = str((winning_members[0] as Dictionary)["id"]) if not winning_members.is_empty() else state.player_country_id
	var pole_beta_leader: String = ""
	if winning_members.size() >= 2:
		pole_beta_leader = str((winning_members[1] as Dictionary)["id"])
	elif not other_members.is_empty():
		pole_beta_leader = str((other_members[0] as Dictionary)["id"])

	var alpha_name: String = str(catalog.get_country(pole_alpha_leader).get("name", pole_alpha_leader.to_upper()))
	var beta_name: String = str(catalog.get_country(pole_beta_leader).get("name", pole_beta_leader.to_upper()))
	var alpha_members: Array = [pole_alpha_leader]
	var beta_members: Array = [pole_beta_leader]

	if state.player_country_id == pole_alpha_leader:
		state.player_bloc = "pole_alpha"
		state.bloc_alignment_support = {"target_bloc": "pole_alpha", "level": 2}
	elif state.player_country_id == pole_beta_leader:
		state.player_bloc = "pole_beta"
		state.bloc_alignment_support = {"target_bloc": "pole_beta", "level": 2}
	else:
		state.player_bloc = "non_aligned"
		state.bloc_alignment_support = {"target_bloc": "", "level": 0}

	# Reassign AI nations into rival Cold War poles AND upgrade AI arsenal to Era 2 parity!
	var toggle_pole: int = 0
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
		var old_bloc: String = str(ai.get("bloc", "non_aligned"))
		var new_bloc: String = "non_aligned"

		if cid == pole_alpha_leader:
			new_bloc = "pole_alpha"
		elif cid == pole_beta_leader:
			new_bloc = "pole_beta"
		elif old_bloc == "non_aligned":
			new_bloc = "non_aligned"
		else:
			if toggle_pole % 2 == 0:
				new_bloc = "pole_alpha"
				alpha_members.append(cid)
			else:
				new_bloc = "pole_beta"
				beta_members.append(cid)
			toggle_pole += 1

		ai["bloc"] = new_bloc
		ai["weapon_tier"] = 2
		ai["military_power"] = maxf(108.0, roundf((float(ai.get("military_power", 90.0)) * 1.18 + 14.0) * 10.0) / 10.0)
		ai["tech_power"] = maxf(58.0, roundf((float(ai.get("tech_power", 48.0)) + 14.0) * 10.0) / 10.0)

		var new_rel: float = 5.0
		if state.player_bloc == new_bloc and new_bloc != "non_aligned":
			new_rel = 40.0
		elif (state.player_bloc == "pole_alpha" and new_bloc == "pole_beta") or (state.player_bloc == "pole_beta" and new_bloc == "pole_alpha"):
			new_rel = -35.0
		ai["relation_with_player"] = new_rel
		ai["stance"] = GameStateScript.relation_to_stance(new_rel)
		state.ai_nations[cid] = ai

	state.cold_war_poles = {
		"winning_era1_bloc": winning_bloc,
		"pole_alpha": {
			"leader_id": pole_alpha_leader,
			"leader_name": alpha_name,
			"members": alpha_members
		},
		"pole_beta": {
			"leader_id": pole_beta_leader,
			"leader_name": beta_name,
			"members": beta_members
		}
	}

	_sign_armistice_on_all_fronts(state)
	state.apply_phase_setup(3)
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.war_exhaustion_turns = 0
	state.global_tension = 48.0
	state.arms_race_index = 24.0
	state.espionage_level = clampf(state.espionage_level + 12.0, 20.0, 100.0)
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 25.0

	var deprecated_count: int = 0
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		if int(bp.get("era_designed", 1)) < 2:
			deprecated_count += 1

	var record: Dictionary = {
		"from_phase": 2,
		"to_phase": 3,
		"from_era": 1,
		"to_era": 2,
		"phase_id": "era_2_coldwar",
		"winning_bloc": winning_bloc,
		"pole_alpha_leader": pole_alpha_leader,
		"pole_alpha_name": alpha_name,
		"pole_beta_leader": pole_beta_leader,
		"pole_beta_name": beta_name,
		"deprecated_blueprints": deprecated_count,
		"summary": "A Paz Pós-Guerra chegou ao fim em 1953! %s (Polo Alfa) e %s (Polo Beta) dividiram o planeta na Guerra Fria (48 turnos). Nova geração de ministros assumiu, a Oficina liberou projetos da Era II e %d projeto(s) da Era I entraram em depreciação (-22%%)." % [
			alpha_name,
			beta_name,
			deprecated_count
		]
	}
	state.era_history.append(record)
	return {"ok": true, "transition": record}


static func _transition_era2_to_peace2(state: RefCounted, _catalog: RefCounted) -> Dictionary:
	_sign_armistice_on_all_fronts(state)
	state.apply_phase_setup(4)
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.war_exhaustion_turns = 0
	state.turns_since_last_election = 10
	state.global_tension = 30.0
	state.arms_race_index = roundf(state.arms_race_index * 0.65 * 10.0) / 10.0
	state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + 25.0) * 10.0) / 10.0
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 22.0

	var rec: Dictionary = {
		"from_phase": 3,
		"to_phase": 4,
		"from_era": 2,
		"to_era": 2,
		"phase_id": "peace_2_global",
		"summary": "Distensão Global (1990–2024 · 44 turnos)! Com o arrefecimento da Guerra Fria, abre-se a Paz II — Globalização, Semicondutores, Energia Limpa e IA. Disputas agora passam por Megaprojetos tecnológicos, comércio mundial e eleições periódicas."
	}
	state.era_history.append(rec)
	return {"ok": true, "transition": rec}


static func _transition_peace2_to_era3_ww3(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var research_lvl: float = float(state.nation.get("research", 35.0))
	var research_pts: float = float(state.nation.get("research_points", 0.0))
	var era2_unlocked_count: int = 0
	for pid: String in state.unlocked_part_ids:
		var p: Dictionary = catalog.get_part(pid)
		if int(p.get("era_unlocked", 1)) == 2:
			era2_unlocked_count += 1

	var mp_bonus: float = float(state.completed_megaproject_ids.size()) * 6.0
	var tech_leap_score: float = research_lvl + float(era2_unlocked_count) * 8.0 + state.espionage_level * 0.25 + minf(research_pts * 0.15, 25.0) + mp_bonus

	var vanguard_candidates: Array[String] = [
		"af_autonomous_drone",
		"aav_stealth_aesa",
		"apay_guided_hypersonic",
		"arm_active_cyber",
		"sarm_cyber_aegis",
		"wpn_guided_atgm"
	]
	var auto_unlocked: Array[String] = []
	var unlock_budget: int = 1
	if tech_leap_score >= 85.0:
		unlock_budget = vanguard_candidates.size()
	elif tech_leap_score >= 65.0:
		unlock_budget = 4
	elif tech_leap_score >= 48.0:
		unlock_budget = 2

	for i: int in range(mini(unlock_budget, vanguard_candidates.size())):
		var mod_id: String = vanguard_candidates[i]
		if not state.unlocked_part_ids.has(mod_id):
			state.unlocked_part_ids.append(mod_id)
			auto_unlocked.append(mod_id)

	# Upgrade AI nations to Era 3 Technological Warfare parity!
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
		ai["weapon_tier"] = 3
		ai["military_power"] = maxf(148.0, roundf((float(ai.get("military_power", 120.0)) * 1.22 + 18.0) * 10.0) / 10.0)
		ai["tech_power"] = maxf(76.0, roundf((float(ai.get("tech_power", 62.0)) + 16.0) * 10.0) / 10.0)
		state.ai_nations[cid] = ai

	_sign_armistice_on_all_fronts(state)
	state.apply_phase_setup(5)
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.war_exhaustion_turns = 0
	state.global_tension = clampf(roundf((52.0 + state.arms_race_index * 0.28) * 10.0) / 10.0, 52.0, 78.0)
	state.cyber_defense_level = clampf(maxf(state.cyber_defense_level, roundf((30.0 + research_lvl * 0.45 + float(era2_unlocked_count) * 4.0) * 10.0) / 10.0), 25.0, 98.0)
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 30.0

	var record: Dictionary = {
		"from_phase": 4,
		"to_phase": 5,
		"from_era": 2,
		"to_era": 3,
		"phase_id": "era_3_ww3",
		"tech_leap_score": roundf(tech_leap_score * 10.0) / 10.0,
		"auto_unlocked_modules": auto_unlocked,
		"starting_cyber_defense": state.cyber_defense_level,
		"summary": "3ª Guerra Tecnológica (2025–2035 · 40 turnos) iniciada! Seu salto científico (índice %s) desbloqueou %d módulo(s) de vanguarda da Era III e elevou a Ciberdefesa para %.0f." % [
			CurrencyFormatterScript.dec(tech_leap_score),
			auto_unlocked.size(),
			state.cyber_defense_level
		]
	}
	state.era_history.append(record)
	return {"ok": true, "transition": record}


static func _sign_armistice_on_all_fronts(state: RefCounted) -> void:
	for i: int in range(state.fronts.size()):
		var f: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(f.get("status", "")) == "active":
			f["status"] = "armistice"
			f["player_divisions_assigned"] = 0
			state.fronts[i] = f
	for j: int in range(state.ai_wars.size()):
		var aw: Dictionary = (state.ai_wars[j] as Dictionary).duplicate(true)
		if str(aw.get("status", "")) == "active":
			aw["status"] = "resolved"
			state.ai_wars[j] = aw
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
		ai["under_attack"] = false
		state.ai_nations[cid] = ai


static func _rank_all_superpowers(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var power_by_country: Dictionary = {}
	power_by_country[state.player_country_id] = _compute_player_superpower_score(state)
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var c_def: Dictionary = catalog.get_country(cid)
		var c_stats: Dictionary = c_def.get("starting_stats", {}) as Dictionary
		var ai_score: float = (
			float(ai.get("military_power", 80.0))
			+ float(c_stats.get("industry", 45.0)) * 1.4
			+ float(ai.get("tech_power", float(c_stats.get("research", 45.0)))) * 1.2
		)
		power_by_country[cid] = ai_score
	return power_by_country


static func _compute_winning_era1_bloc(state: RefCounted, catalog: RefCounted) -> String:
	var bloc_scores: Dictionary = {
		"allies": 0.0,
		"axis": 0.0,
		"comintern": 0.0,
		"sovereign_league": 0.0,
		"pacific_empire": 0.0,
		"non_aligned": 0.0
	}
	var power_by_country: Dictionary = _rank_all_superpowers(state, catalog)
	bloc_scores[state.player_bloc] = float(bloc_scores.get(state.player_bloc, 0.0)) + float(power_by_country[state.player_country_id])

	for f_var: Variant in state.fronts:
		var front: Dictionary = f_var as Dictionary
		var st: String = str(front.get("status", ""))
		if st == "won":
			bloc_scores[state.player_bloc] = float(bloc_scores.get(state.player_bloc, 0.0)) + 75.0
		elif st == "lost":
			bloc_scores[state.player_bloc] = float(bloc_scores.get(state.player_bloc, 0.0)) - 45.0
		elif st == "active":
			bloc_scores[state.player_bloc] = float(bloc_scores.get(state.player_bloc, 0.0)) + float(front.get("progress", 0.0)) * 0.6

	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var b_id: String = str(ai.get("bloc", "non_aligned"))
		bloc_scores[b_id] = float(bloc_scores.get(b_id, 0.0)) + float(power_by_country.get(cid, 80.0))

	var winning_bloc: String = "allies"
	var best_bloc_score: float = -999999.0
	for b_id: String in ["allies", "axis", "comintern", "sovereign_league", "pacific_empire", "non_aligned"]:
		var sc: float = float(bloc_scores.get(b_id, 0.0))
		if sc > best_bloc_score:
			best_bloc_score = sc
			winning_bloc = b_id
	return winning_bloc


static func _compute_player_superpower_score(state: RefCounted) -> float:
	var n: Dictionary = state.nation
	var divs: int = int(n.get("divisions", 4))
	var units: int = state.get_total_units_in_service()
	return (
		float(divs) * 16.0
		+ float(units) * 18.0
		+ float(n.get("industry", 40.0)) * 1.4
		+ float(n.get("research", 35.0)) * 1.3
		+ float(state.completed_megaproject_ids.size()) * 22.0
	)


static func _era1_bloc_name(bloc_id: String) -> String:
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
		_:
			return "Não-Alinhados"
