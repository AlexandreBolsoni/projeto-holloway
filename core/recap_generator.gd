class_name RecapGenerator
extends RefCounted
## Resumo Telegráfico "Anteriormente em..." (3 Frases Dinâmicas + Gancho de Suspensão):
## - Extrai estado vivo real do GameState ao retomar uma carreira salva.
## - 100% offline, determinístico e em Português do Brasil (pt-BR), sem texto estático genérico.

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")


static func build_recap(state: RefCounted, catalog: RefCounted) -> Dictionary:
	if state == null:
		return {
			"title": "ANTERIORMENTE NA CAMPANHA...",
			"subtitle": "",
			"sentences": [],
			"cliffhanger_hook": ""
		}

	var cid: String = state.player_country_id
	var c_def: Dictionary = catalog.get_country(cid) if catalog != null else {}
	var c_name: String = str(c_def.get("name", cid.to_upper()))

	var s1: String = _build_last_milestone_sentence(state, catalog, c_name)
	var s2: String = _build_imminent_alert_sentence(state, catalog)
	var s3: String = build_cliffhanger_hook(state, catalog)

	var sentences: Array[String] = [s1, s2, s3]
	var phase_name: String = state.get_phase_display_name()
	var turn_str: String = "%d/∞" % state.turn if state.is_endgame_infinite else "%d/%d" % [state.turn, state.max_turns_in_era]
	var subtitle: String = "%s · %s · Turno %s (%s)" % [
		c_name.to_upper(),
		phase_name,
		turn_str,
		state.get_date_label()
	]
	if typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY:
		var wc: Dictionary = state.weekly_challenge_meta as Dictionary
		subtitle = "DESAFIO DA SEMANA (%s) · %s · Turno %d/%d" % [
			str(wc.get("week_key", "")),
			c_name.to_upper(),
			state.turn,
			state.max_turns_in_era
		]

	return {
		"title": "ANTERIORMENTE EM %s..." % c_name.to_upper(),
		"subtitle": subtitle,
		"country_id": cid,
		"country_name": c_name,
		"era": state.era,
		"sentences": sentences,
		"cliffhanger_hook": s3
	}


static func build_cliffhanger_hook(state: RefCounted, catalog: RefCounted = null) -> String:
	if state == null:
		return ""

	if typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY:
		var wc: Dictionary = state.weekly_challenge_meta as Dictionary
		var rem_wc: int = maxi(1, state.max_turns_in_era - state.turn + 1)
		return "Faltam %d turno(s) para o veredito final do Desafio '%s' — cada decisão define sua pontuação exportável." % [
			rem_wc,
			str(wc.get("title", "Desafio da Semana"))
		]

	if typeof(state.active_megaproject) == TYPE_DICTIONARY:
		var mp: Dictionary = state.active_megaproject as Dictionary
		var inv: int = int(mp.get("turns_invested", 0))
		var dur: int = maxi(1, int(mp.get("duration_turns", 10)))
		var mp_name: String = str(mp.get("name", "Megaprojeto Nacional"))
		var status_note: String = " (pausado)" if bool(mp.get("paused", false)) else ""
		return "O Megaprojeto '%s' está em %d/%d turnos%s; sustentá-lo consolidará um bônus permanente para o século." % [
			mp_name,
			inv,
			dur,
			status_note
		]

	for f_var: Variant in state.fronts:
		var f: Dictionary = f_var as Dictionary
		if str(f.get("status", "")) == "active":
			var opp_id: String = str(f.get("opponent_country_id", ""))
			var opp_name: String = str(catalog.get_country(opp_id).get("name", opp_id.to_upper())) if catalog != null else opp_id.to_upper()
			var prog: float = float(f.get("progress", 0.0))
			return "A frente contra %s está em %+.0f%% de avanço — a próxima ofensiva ou reforço pode decidir a campanha." % [
				opp_name,
				prog
			]

	if state.era_transition_ready:
		return "A fase atual atingiu seu marco final: acione a transição para inaugurar o próximo capítulo histórico."

	if state.is_endgame_infinite:
		return "Na Nova Ordem Global (2035+), sua nação disputa a hegemonia contínua com projetos repetíveis e crises permanentes."

	var rem_turns: int = maxi(1, state.max_turns_in_era - state.turn + 1)
	return "Restam %d turno(s) nesta fase (%s) antes da próxima virada geopolítica global." % [
		rem_turns,
		state.get_phase_short_label()
	]


static func _build_last_milestone_sentence(state: RefCounted, catalog: RefCounted, country_name: String) -> String:
	if not state.completed_megaproject_ids.is_empty():
		var last_mp_id: String = str(state.completed_megaproject_ids[state.completed_megaproject_ids.size() - 1])
		var mp_def: Dictionary = catalog.get_megaproject(last_mp_id) if catalog != null else {}
		var mp_title: String = str(mp_def.get("name", last_mp_id))
		return "Marco recente: %s concluiu o Megaprojeto '%s' (%d obra(s) histórica(s) entregue(s))." % [
			country_name,
			mp_title,
			state.completed_megaproject_ids.size()
		]

	if not state.conquered_tributes.is_empty():
		var keys: Array = state.conquered_tributes.keys()
		var last_cid: String = str(keys[keys.size() - 1])
		var occ_name: String = str(catalog.get_country(last_cid).get("name", last_cid.to_upper())) if catalog != null else last_cid.to_upper()
		var doc: String = str((state.conquered_tributes[last_cid] as Dictionary).get("doctrine", "cooperative"))
		var doc_lbl: String = "Administração Cooperativa" if doc == "cooperative" else "Extração Militar Forçada"
		return "Marco territorial: %s administra %s sob %s (%d território(s) ocupado(s))." % [
			country_name,
			occ_name,
			doc_lbl,
			keys.size()
		]

	if not state.secret_pacts.is_empty():
		var p_keys: Array = state.secret_pacts.keys()
		var p_cid: String = str(p_keys[0])
		var p_dict: Dictionary = state.secret_pacts[p_cid] as Dictionary
		var p_name: String = str(p_dict.get("country_name", ""))
		if p_name.is_empty():
			p_name = str(catalog.get_country(p_cid).get("name", p_cid.to_upper())) if catalog != null else p_cid.to_upper()
		return "Diplomacia oculta: %s mantém um Acordo Comercial Secreto ativo com %s sob vigilância internacional." % [
			country_name,
			p_name
		]

	var best_bp: Dictionary = {}
	var best_units: int = 0
	for bp_v: Variant in state.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var u_cnt: int = int(bp.get("units_in_service", 0))
		if u_cnt > best_units:
			best_units = u_cnt
			best_bp = bp
	if not best_bp.is_empty():
		return "Arsenal nacional: o projeto '%s' lidera a Oficina com %d unidade(s) em serviço ativo." % [
			str(best_bp.get("name", "Protótipo")),
			best_units
		]

	if state.timeline_mode == "divergent" and not state.alt_history_bulletins.is_empty():
		var b0: Dictionary = state.alt_history_bulletins[0] as Dictionary
		return "Linha Divergente de 1938: o mundo segue sob o impacto de '%s' com %s em %s." % [
			str(b0.get("title", "Virada Mundial")),
			country_name,
			state.get_bloc_display_name(state.player_bloc, catalog)
		]

	return "Situação de Estado: %s opera com Indústria %.0f, Pesquisa %.0f e %d divisão(ões) mobilizada(s)." % [
		country_name,
		float(state.nation.get("industry", 40.0)),
		float(state.nation.get("research", 35.0)),
		int(state.nation.get("divisions", 4))
	]


static func _build_imminent_alert_sentence(state: RefCounted, _catalog: RefCounted) -> String:
	if not state.active_warnings.is_empty():
		var w0: Dictionary = state.active_warnings[0] as Dictionary
		return "Alerta pendente (%dT): %s exige correção antes de virar crise severa." % [
			int(w0.get("turns_remaining", 1)),
			str(w0.get("title", "Alerta do Diretor de Crises"))
		]

	if not state.get_unresolved_crises().is_empty():
		return "Despacho urgente: há %d crise(s) aberta(s) aguardando resposta imediata do Alto Comando." % state.get_unresolved_crises().size()

	if typeof(state.active_flashpoint) == TYPE_DICTIONARY:
		var fp: Dictionary = state.active_flashpoint as Dictionary
		return "Incidente ao vivo no mapa: '%s' pressiona a postura internacional do país." % str(fp.get("title", "Incidente de Neutralidade"))

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY:
		var dm: Dictionary = state.active_diplomatic_mission as Dictionary
		return "Comitiva em voo: sua missão diplomática para %s está na rodada %d/%d." % [
			str(dm.get("target_name", "Parceiro")),
			int(dm.get("current_round", 1)),
			int(dm.get("total_rounds", 2))
		]

	if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY:
		var im: Dictionary = state.active_inbound_diplomatic_mission as Dictionary
		return "Emissário estrangeiro em aproximação: aeronave diplomática de %s ruma para a capital." % str(im.get("sender_name", "Potência"))

	if bool((state.anti_hegemony_coalition as Dictionary).get("active", false)):
		return "Coalizão Anti-Hegemônica ativa: potências rivais coordenam embargo comercial e defesa reforçada."

	if state.war_exhaustion_turns >= 5:
		return "Fadiga de Guerra em %d turnos contínuos — prolongar o conflito drenará Aprovação e Tesouro." % state.war_exhaustion_turns

	if state.is_peace_phase and state.turns_since_last_election >= 11:
		var rem_el: int = maxi(1, 16 - state.turns_since_last_election)
		return "Calendário eleitoral: faltam %d turno(s) para o próximo Pleito Nacional de renovação de mandato." % rem_el

	return "Termômetro atual: Caixa em %s, Aprovação popular em %.0f%% e Tensão Global em %.0f/100." % [
		CurrencyFormatterScript.fmt(float(state.nation.get("treasury", 0.0))),
		float(state.nation.get("approval", 60.0)),
		state.global_tension
	]
