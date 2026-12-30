class_name EndingSystem
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
## Avaliador dos 10 Finais Múltiplos (6 Finais de Vitória + 4 Finais de Derrota com Aviso Prévio)
## e construtor do Dossiê Epílogo Histórico (1938–2029).

const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const NuclearEscalationSystemScript = preload("res://core/nuclear_escalation_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")


static func update_turn_streaks_and_check_defeat(
	state: RefCounted,
	catalog: RefCounted
) -> Dictionary:
	var diff: Dictionary = DifficultyConfigScript.get_params(state.difficulty_mode)
	var defeat_enabled: bool = bool(diff.get("defeat_enabled", true))
	var collapse_limit: int = int(diff.get("collapse_turn_limit", 3))
	var fronts_limit: int = int(diff.get("lost_fronts_limit", 2))

	var streaks: Dictionary = (state.collapse_streaks as Dictionary).duplicate(true)
	var approval: float = float(state.nation.get("approval", 50.0))
	var avg_loyalty: float = state.get_avg_cabinet_loyalty()
	var treasury: float = float(state.nation.get("treasury", 0.0))

	streaks["low_approval"] = int(streaks.get("low_approval", 0)) + 1 if approval < 15.0 else 0
	streaks["low_loyalty"] = int(streaks.get("low_loyalty", 0)) + 1 if avg_loyalty < 20.0 else 0
	streaks["bankruptcy"] = int(streaks.get("bankruptcy", 0)) + 1 if treasury < -150.0 else 0
	state.collapse_streaks = streaks

	var warnings: Array[String] = []
	# 2-turn preventive early alerts before critical collapse thresholds
	if state.defensive_fronts_lost_in_era == 1:
		warnings.append("ALERTA DE CAPITULAÇÃO: 1 frente defensiva rompida nesta fase! Perder uma 2ª frente defensiva causará rendição territorial.")
	else:
		for f_var: Variant in state.fronts:
			var fd: Dictionary = f_var as Dictionary
			if str(fd.get("status", "")) == "active" and not bool(fd.get("is_player_invasion", false)) and float(fd.get("progress", 0.0)) <= -60.0:
				warnings.append("FRENTE DEFENSIVA CRÍTICA (%.0f%%): reforce imediatamente para evitar rompimento!" % float(fd.get("progress", 0.0)))
				break

	if int(streaks["low_approval"]) > 0:
		warnings.append("RISCO DE GOLPE DE ESTADO: Aprovação abaixo de 15%% (%d/%d turnos para queda do governo)!" % [
			int(streaks["low_approval"]),
			collapse_limit if defeat_enabled else 3
		])
	elif approval < 22.0:
		warnings.append("PRÉ-ALERTA POLÍTICO: Aprovação em %.0f%% — se cair abaixo de 15%%, iniciará contagem de Golpe de Estado." % approval)

	if int(streaks["low_loyalty"]) > 0:
		warnings.append("MOTIM MINISTERIAL IMINENTE: Lealdade média do Gabinete abaixo de 20%% (%d/2 turnos)!" % int(streaks["low_loyalty"]))

	if int(streaks["bankruptcy"]) > 0:
		warnings.append("COLAPSO DO TESOURO: Caixa abaixo de -$ 150M (%d/%d turnos para Falência Soberana)!" % [
			int(streaks["bankruptcy"]),
			collapse_limit if defeat_enabled else 3
		])
	elif treasury < -95.0:
		warnings.append("PRÉ-ALERTA FISCAL: Caixa em -$ %.0fM — se cair abaixo de -$ 150M, iniciará contagem de Falência Soberana." % absf(treasury))

	# A guerra nuclear acaba com todos os países, então vale em qualquer dificuldade
	var nuclear: Dictionary = NuclearEscalationSystemScript.process_turn(state)
	if not str(nuclear["warning"]).is_empty():
		warnings.push_front(str(nuclear["warning"]))
	if bool(nuclear["detonated"]):
		state.game_over = true
		var nuc_rec: Dictionary = build_ending_record(state, catalog, NuclearEscalationSystemScript.ENDING_ID)
		state.ending_record = nuc_rec
		return {"defeated": true, "ending_id": NuclearEscalationSystemScript.ENDING_ID, "ending": nuc_rec, "warnings": warnings}

	if not defeat_enabled:
		# Easy Mode (Recruta): Assisted Reconstruction Package instead of abrupt Game Over!
		var needs_bailout: bool = (
			state.defensive_fronts_lost_in_era >= 2
			or int(streaks["low_approval"]) >= 3
			or int(streaks["bankruptcy"]) >= 3
			or int(streaks["low_loyalty"]) >= 2
		)
		if needs_bailout:
			state.nation["treasury"] = maxf(float(state.nation.get("treasury", 0.0)), -35.0)
			state.nation["approval"] = maxf(float(state.nation.get("approval", 50.0)), 34.0)
			state.defensive_fronts_lost_in_era = mini(state.defensive_fronts_lost_in_era, 1)
			state.collapse_streaks = {"low_approval": 0, "low_loyalty": 0, "bankruptcy": 0}
			state.easy_reconstructions_used += 1
			warnings.append("PLANO EMERGENCIAL DE RECONSTRUÇÃO (Modo Recruta): o Estado renegociou a crise e evitou a queda do governo!")
		return {"defeated": false, "warnings": warnings}

	var defeat_id: String = ""
	if state.defensive_fronts_lost_in_era >= fronts_limit:
		defeat_id = "defeat_capitulation"
	elif int(streaks["low_approval"]) >= collapse_limit or int(streaks["low_loyalty"]) >= 2:
		defeat_id = "defeat_coup"
	elif int(streaks["bankruptcy"]) >= collapse_limit:
		defeat_id = "defeat_bankruptcy"

	if not defeat_id.is_empty():
		state.game_over = true
		var record: Dictionary = build_ending_record(state, catalog, defeat_id)
		state.ending_record = record
		return {
			"defeated": true,
			"ending_id": defeat_id,
			"ending": record,
			"warnings": warnings
		}

	return {"defeated": false, "warnings": warnings}


static func evaluate_victory_ending(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var rank_info: Dictionary = compute_superpower_ranking(state, catalog)
	var player_rank: int = int(rank_info.get("player_rank", 9))
	var ally_info: Dictionary = DiplomacySystemScript.compute_allied_defense_support(state)
	var ally_count: int = int(ally_info.get("ally_count", 0))
	var conquered_count: int = state.conquered_tributes.size()
	var approval: float = float(state.nation.get("approval", 50.0))
	var health: float = float(state.nation.get("health", 50.0))
	var research: float = float(state.nation.get("research", 35.0))
	var cyber: float = state.cyber_defense_level

	var era3_units: int = 0
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		if int(bp.get("era_designed", 1)) >= 3 and int(bp.get("units_in_service", 0)) > 0:
			era3_units += int(bp.get("units_in_service", 0))

	var is_pole_leader: bool = false
	for pole_key: String in ["pole_alpha", "pole_beta"]:
		if state.cold_war_poles.has(pole_key):
			var p_dict: Dictionary = state.cold_war_poles[pole_key] as Dictionary
			if str(p_dict.get("leader_id", "")) == state.player_country_id:
				is_pole_leader = true

	var ending_id: String = "end_survivor"
	if player_rank == 1 and (conquered_count >= 2 or is_pole_leader):
		ending_id = "end_hegemony"
	elif ally_count >= 3 and approval >= 68.0 and (player_rank <= 3 or is_pole_leader):
		ending_id = "end_new_order"
	elif research >= 88.0 and cyber >= 80.0 and era3_units >= 3:
		ending_id = "end_tech_vanguard"
	elif state.player_invasions_launched == 0 and health >= 75.0 and approval >= 75.0:
		ending_id = "end_armed_peace"
	elif conquered_count >= 3 and (state.global_tension >= 75.0 or approval < 50.0):
		ending_id = "end_iron_empire"

	var rec: Dictionary = build_ending_record(state, catalog, ending_id)
	state.ending_record = rec
	return rec


static func compute_superpower_ranking(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var table: Array = []
	var n: Dictionary = state.nation
	var mp_rank_bonus: float = float(MegaprojectSystemScript.compute_permanent_bonuses(state, catalog).get("ranking_score_bonus", 0.0))
	var p_score: float = (
		float(int(n.get("divisions", 4))) * 16.0
		+ float(state.get_total_units_in_service()) * 18.0
		+ float(n.get("industry", 40.0)) * 1.4
		+ float(n.get("research", 35.0)) * 1.3
		+ float(state.conquered_tributes.size()) * 35.0
		+ float(state.completed_megaproject_ids.size()) * 22.0
		+ mp_rank_bonus
	)
	table.append({"id": state.player_country_id, "score": p_score})

	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var c_def: Dictionary = catalog.get_country(cid) if catalog != null else {}
		var c_stats: Dictionary = c_def.get("starting_stats", {}) as Dictionary
		var a_score: float = (
			float(ai.get("military_power", 80.0))
			+ float(c_stats.get("industry", 45.0)) * 1.4
			+ float(ai.get("tech_power", 45.0)) * 1.3
		)
		table.append({"id": cid, "score": a_score})

	table.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var rank: int = 1
	for i: int in range(table.size()):
		if str((table[i] as Dictionary)["id"]) == state.player_country_id:
			rank = i + 1
			break

	return {
		"player_rank": rank,
		"player_score": roundf(p_score * 10.0) / 10.0,
		"total_nations": table.size(),
		"standings": table
	}


static func build_ending_record(
	state: RefCounted,
	catalog: RefCounted,
	ending_id: String
) -> Dictionary:
	var c_def: Dictionary = catalog.get_country(state.player_country_id) if catalog != null else {}
	var c_name: String = str(c_def.get("name", state.player_country_id.to_upper()))
	var rank_info: Dictionary = compute_superpower_ranking(state, catalog)
	var meta: Dictionary = _ending_metadata(ending_id, c_name)

	var iconic_vehicle: String = "Divisões Clássicas de Infantaria"
	var best_units: int = -1
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		var u_cnt: int = int(bp.get("units_in_service", 0))
		if u_cnt > best_units:
			best_units = u_cnt
			iconic_vehicle = "%s (%d em serviço · Era %d)" % [
				str(bp.get("name", "Protótipo")),
				u_cnt,
				int(bp.get("era_designed", 1))
			]

	var timeline_highlights: Array[String] = []
	if state.timeline_mode == "divergent" and not state.alt_history_bulletins.is_empty():
		var first_bul: Dictionary = state.alt_history_bulletins[0] as Dictionary
		timeline_highlights.append("1938 · Linha Divergente: %s." % str(first_bul.get("title", "Virada Mundial")))
	else:
		timeline_highlights.append("1938 · Linha Histórica: início de mandato em %s." % c_name)

	for h_var: Variant in state.era_history:
		var h: Dictionary = h_var as Dictionary
		if int(h.get("to_era", 0)) == 2:
			timeline_highlights.append("1950 · Guerra Fria: Polo %s vs. Polo %s." % [
				str(h.get("pole_alpha_name", "Alfa")),
				str(h.get("pole_beta_name", "Beta"))
			])
		elif int(h.get("to_era", 0)) == 3:
			timeline_highlights.append("2025 · Era Orbital: Salto Tecnológico %s (%d módulos de vanguarda)." % [
				CurrencyFormatterScript.dec(float(h.get("tech_leap_score", 0.0))),
				(h.get("auto_unlocked_modules", []) as Array).size()
			])

	if not state.completed_megaproject_ids.is_empty():
		timeline_highlights.append("Obras Históricas: %d Megaprojeto(s) Nacional(is) concluído(s)." % state.completed_megaproject_ids.size())

	var mastery_lvl: int = int(state.mastery_level)
	var mastery_note: String = (" · Maestria %d/10" % mastery_lvl) if mastery_lvl > 0 else ""
	timeline_highlights.append("%s · Posição Global #%d de %d potências · Dificuldade: %s%s." % [
		state.get_date_label(),
		int(rank_info.get("player_rank", 1)),
		int(rank_info.get("total_nations", 9)),
		str(DifficultyConfigScript.get_params(state.difficulty_mode).get("label", "Médio")),
		mastery_note
	])

	var final_score: float = (
		float(state.nation.get("industry", 0.0)) * 2.0
		+ float(state.nation.get("research", 0.0)) * 2.0
		+ float(state.nation.get("health", 0.0)) * 1.2
		+ float(state.nation.get("approval", 0.0)) * 1.5
		+ float(state.get_total_units_in_service()) * 25.0
		+ float(state.conquered_tributes.size()) * 40.0
	)

	return {
		"id": ending_id,
		"is_victory": bool(meta["is_victory"]),
		"badge_icon": str(meta.get("badge_icon", "trophy")),
		"badge": str(meta["badge"]),
		"title": str(meta["title"]),
		"narrative": str(meta["narrative"]),
		"country_name": c_name,
		"player_rank": int(rank_info.get("player_rank", 1)),
		"iconic_vehicle": iconic_vehicle,
		"timeline_highlights": timeline_highlights,
		"final_score": roundf(final_score * 10.0) / 10.0,
		"ended_at_date": state.get_date_label(),
		"total_turns": state.total_turns_elapsed,
		"mastery_level": mastery_lvl,
		"is_weekly_challenge": (typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY)
	}


static func _ending_metadata(ending_id: String, country_name: String) -> Dictionary:
	match ending_id:
		"end_hegemony":
			return {
				"is_victory": true,
				"badge_icon": "trophy",
				"badge": "VITÓRIA SUPREMA · FINAL 1/10",
				"title": "Hegemonia Global Absoluta",
				"narrative": "%s reescreveu o século XXI como superpotência incontestável em terra, mar, ar e órbita, ditando o equilíbrio estratégico planetário." % country_name
			}
		"end_new_order":
			return {
				"is_victory": true,
				"badge_icon": "dove",
				"badge": "VITÓRIA DIPLOMÁTICA · FINAL 2/10",
				"title": "Arquiteto da Nova Ordem",
				"narrative": "A história celebra a liderança diplomática de %s: tratados sólidos, defesa mútua e prosperidade democrática moldaram o novo século." % country_name
			}
		"end_tech_vanguard":
			return {
				"is_victory": true,
				"badge_icon": "satellite",
				"badge": "VITÓRIA CIENTÍFICA · FINAL 3/10",
				"title": "Vanguarda Tecnológica",
				"narrative": "A Oficina Nacional e os centros científicos de %s definiram o padrão mundial de enxames autônomos, radares furtivos e ciberdefesa orbital." % country_name
			}
		"end_armed_peace":
			return {
				"is_victory": true,
				"badge_icon": "shield",
				"badge": "VITÓRIA SOBERANA · FINAL 4/10",
				"title": "Potência da Paz Armada",
				"narrative": "Enquanto impérios sangraram em guerras de agressão, %s ergueu-se como refúgio próspero, saudável e militarmente inviolável." % country_name
			}
		"end_iron_empire":
			return {
				"is_victory": true,
				"badge_icon": "sword",
				"badge": "VITÓRIA AUTORITÁRIA · FINAL 5/10",
				"title": "Império de Ferro",
				"narrative": "%s impôs sua vontade pela força das divisões e pelos tributos de ocupação — temido em todos os continentes sob tensão permanente." % country_name
			}
		"defeat_capitulation":
			return {
				"is_victory": false,
				"badge_icon": "flag_white",
				"badge": "DERROTA MILITAR · FINAL 7/10",
				"title": "Capitulação Territorial",
				"narrative": "Com duas frentes defensivas rompidas na mesma Era, o Alto Comando de %s foi forçado a assinar o armistício de rendição." % country_name
			}
		"defeat_coup":
			return {
				"is_victory": false,
				"badge_icon": "warning",
				"badge": "DERROTA POLÍTICA · FINAL 8/10",
				"title": "Golpe de Estado",
				"narrative": "Sem respaldo nas ruas nem lealdade no Gabinete, uma junta emergencial destituiu o comando institucional de %s." % country_name
			}
		"defeat_nuclear_war":
			return {
				"is_victory": false,
				"badge_icon": "warning",
				"badge": "GUERRA TOTAL · FINAL 10/10",
				"title": "O Último Dia",
				"narrative": "Uma potência lançou, e todas responderam. Em poucas horas não havia mais fronteiras para defender, nem %s, nem ninguém para contar a história." % country_name
			}
		"defeat_bankruptcy":
			return {
				"is_victory": false,
				"badge_icon": "trend_down",
				"badge": "DERROTA FISCAL · FINAL 9/10",
				"title": "Falência Soberana",
				"narrative": "O colapso prolongado do Tesouro paralisou siderúrgicas, cadeias de suprimento e forças armadas de %s, encerrando o governo." % country_name
			}
		_:
			return {
				"is_victory": true,
				"badge_icon": "medal",
				"badge": "VITÓRIA HISTÓRICA · FINAL 6/10",
				"title": "Sobrevivente da História",
				"narrative": "Entre crises mundiais, corridas armamentistas e reviravoltas inesperadas, %s atravessou de pé nove décadas de história." % country_name
			}
