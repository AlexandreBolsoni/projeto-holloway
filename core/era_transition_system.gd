class_name EraTransitionSystem
extends RefCounted

const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")


static func transition_to_next_era(
	state: RefCounted,
	catalog: RefCounted,
	autosave_enabled: bool = true,
	autosave_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if not state.era_transition_ready:
		return {"ok": false, "message": "A era atual ainda não foi concluída."}

	if state.era == 1:
		var res12: Dictionary = _transition_era1_to_era2(state, catalog)
		if autosave_enabled:
			SaveManagerScript.save_game(state, autosave_path)
		return res12

	if state.era == 2:
		var res23: Dictionary = _transition_era2_to_era3(state, catalog)
		if autosave_enabled:
			SaveManagerScript.save_game(state, autosave_path)
		return res23

	return {"ok": false, "message": "Todas as 3 Eras já foram concluídas nesta campanha."}


static func _transition_era1_to_era2(state: RefCounted, catalog: RefCounted) -> Dictionary:
	# 1. Rank all nations by superpower score & determine Era 1 winning bloc organically
	var power_by_country: Dictionary = {}
	var bloc_by_country: Dictionary = {}
	var bloc_scores: Dictionary = {
		"allies": 0.0,
		"axis": 0.0,
		"comintern": 0.0,
		"sovereign_league": 0.0,
		"pacific_empire": 0.0,
		"non_aligned": 0.0
	}

	var player_score: float = _compute_player_superpower_score(state)
	power_by_country[state.player_country_id] = player_score
	bloc_by_country[state.player_country_id] = state.player_bloc
	bloc_scores[state.player_bloc] = float(bloc_scores.get(state.player_bloc, 0.0)) + player_score

	# Add decisive front victory/loss weight to player's bloc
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
		var c_def: Dictionary = catalog.get_country(cid)
		var c_stats: Dictionary = c_def.get("starting_stats", {}) as Dictionary
		var b_id: String = str(ai.get("bloc", "non_aligned"))
		var ai_score: float = (
			float(ai.get("military_power", 80.0))
			+ float(c_stats.get("industry", 45.0)) * 1.4
			+ float(ai.get("tech_power", float(c_stats.get("research", 45.0)))) * 1.2
		)
		power_by_country[cid] = ai_score
		bloc_by_country[cid] = b_id
		bloc_scores[b_id] = float(bloc_scores.get(b_id, 0.0)) + ai_score

	var winning_bloc: String = "allies"
	var best_bloc_score: float = -999999.0
	for b_id: String in ["allies", "axis", "comintern", "sovereign_league", "pacific_empire", "non_aligned"]:
		var sc: float = float(bloc_scores.get(b_id, 0.0))
		if sc > best_bloc_score:
			best_bloc_score = sc
			winning_bloc = b_id

	# 2. Split the 2 strongest powers of the winning bloc into rival Cold War poles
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

	var pole_alpha_leader: String = str((winning_members[0] as Dictionary)["id"])
	var pole_beta_leader: String = ""
	if winning_members.size() >= 2:
		pole_beta_leader = str((winning_members[1] as Dictionary)["id"])
	elif not other_members.is_empty():
		pole_beta_leader = str((other_members[0] as Dictionary)["id"])

	var alpha_name: String = str(catalog.get_country(pole_alpha_leader).get("name", pole_alpha_leader.to_upper()))
	var beta_name: String = str(catalog.get_country(pole_beta_leader).get("name", pole_beta_leader.to_upper()))

	var alpha_members: Array = [pole_alpha_leader]
	var beta_members: Array = [pole_beta_leader]

	# Assign player bloc cleanly
	if state.player_country_id == pole_alpha_leader:
		state.player_bloc = "pole_alpha"
		state.bloc_alignment_support = {"target_bloc": "pole_alpha", "level": 2}
	elif state.player_country_id == pole_beta_leader:
		state.player_bloc = "pole_beta"
		state.bloc_alignment_support = {"target_bloc": "pole_beta", "level": 2}
	else:
		# Non-leader player returns to strategic autonomy in the new Cold War order
		state.player_bloc = "non_aligned"
		state.bloc_alignment_support = {"target_bloc": "", "level": 0}

	# Reassign AI nations into pole_alpha, pole_beta, or non_aligned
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

	# 3. Post-war armistice on Era 1 fronts & recalibrate Era 2 state
	for i: int in range(state.fronts.size()):
		var f: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(f.get("status", "")) == "active":
			f["status"] = "armistice"
			f["player_divisions_assigned"] = 0
			state.fronts[i] = f

	state.era = 2
	state.turn = 1
	state.year = 1950
	state.quarter = 1
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.global_tension = 48.0
	state.arms_race_index = 24.0
	state.espionage_level = clampf(state.espionage_level + 12.0, 20.0, 100.0)

	# Grant base Era 2 tech funding boost
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 25.0

	var deprecated_count: int = 0
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		if int(bp.get("era_designed", 1)) < 2:
			deprecated_count += 1

	var record: Dictionary = {
		"from_era": 1,
		"to_era": 2,
		"winning_bloc": winning_bloc,
		"pole_alpha_leader": pole_alpha_leader,
		"pole_alpha_name": alpha_name,
		"pole_beta_leader": pole_beta_leader,
		"pole_beta_name": beta_name,
		"deprecated_blueprints": deprecated_count,
		"summary": "O bloco '%s' prevaleceu na Segunda Guerra! Suas duas maiores potências — %s (Polo Alfa) e %s (Polo Beta) — dividiram-se na Guerra Fria. Nova geração de ministros assumiu em 1950; %d projeto(s) da Era 1 sofreram depreciação (-22%%)." % [
			_era1_bloc_name(winning_bloc),
			alpha_name,
			beta_name,
			deprecated_count
		]
	}
	state.era_history.append(record)

	return {"ok": true, "transition": record}


static func _transition_era2_to_era3(state: RefCounted, catalog: RefCounted) -> Dictionary:
	# 1. Measure Cold War accumulated scientific progress
	var research_lvl: float = float(state.nation.get("research", 35.0))
	var research_pts: float = float(state.nation.get("research_points", 0.0))
	var era2_unlocked_count: int = 0
	for pid: String in state.unlocked_part_ids:
		var p: Dictionary = catalog.get_part(pid)
		if int(p.get("era_unlocked", 1)) == 2:
			era2_unlocked_count += 1

	var tech_leap_score: float = research_lvl + float(era2_unlocked_count) * 8.0 + state.espionage_level * 0.25 + minf(research_pts * 0.15, 25.0)

	# 2. Unlock Era 3 vanguard modules based on Cold War R&D legacy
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

	# 3. Close stale Era 2 fronts & escalate to Era 3 Technological War
	for i: int in range(state.fronts.size()):
		var f: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(f.get("status", "")) == "active":
			f["status"] = "armistice"
			f["player_divisions_assigned"] = 0
			state.fronts[i] = f

	state.era = 3
	state.turn = 1
	state.year = 2025
	state.quarter = 1
	state.era_transition_ready = false
	state.defensive_fronts_lost_in_era = 0
	state.global_tension = clampf(roundf((52.0 + state.arms_race_index * 0.28) * 10.0) / 10.0, 52.0, 78.0)
	state.cyber_defense_level = clampf(roundf((30.0 + research_lvl * 0.45 + float(era2_unlocked_count) * 4.0) * 10.0) / 10.0, 25.0, 95.0)
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 30.0

	var record: Dictionary = {
		"from_era": 2,
		"to_era": 3,
		"tech_leap_score": roundf(tech_leap_score * 10.0) / 10.0,
		"auto_unlocked_modules": auto_unlocked,
		"starting_cyber_defense": state.cyber_defense_level,
		"summary": "Guerra Tecnológica (2025) iniciada! Seu legado científico da Guerra Fria (índice %.1f) desbloqueou imediatamente %d módulo(s) de vanguarda (drones, radar furtivo, mísseis guiados e ciberdefesa) e estabeleceu Defesa Cibernética inicial em %.0f." % [
			tech_leap_score,
			auto_unlocked.size(),
			state.cyber_defense_level
		]
	}
	state.era_history.append(record)

	return {"ok": true, "transition": record}


static func _compute_player_superpower_score(state: RefCounted) -> float:
	var n: Dictionary = state.nation
	var divs: int = int(n.get("divisions", 4))
	var units: int = state.get_total_units_in_service()
	return (
		float(divs) * 16.0
		+ float(units) * 18.0
		+ float(n.get("industry", 40.0)) * 1.4
		+ float(n.get("research", 35.0)) * 1.3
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
