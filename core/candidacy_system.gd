class_name CandidacySystem
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

const GameStateScript = preload("res://core/game_state.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const AlternateHistoryDirectorScript = preload("res://core/alternate_history_director.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")

const CAMPAIGN_DAYS: Array[int] = [1, 4, 7, 10, 14]
const BASE_PILLARS: Array[String] = ["health", "industry", "defense", "science", "diplomacy"]
const REPERCUSSION_MULTIPLIER: float = 1.5


static func start_candidacy(
	country_id: String,
	catalog: RefCounted,
	campaign_seed: int = 193801,
	enable_expanded_pool: bool = false,
	active_scenarios: Array = [],
	difficulty_mode: String = "medium",
	timeline_mode: String = "historical",
	mastery_level: int = 0,
	legacy_dossier_id: String = ""
) -> Dictionary:
	var country: Dictionary = catalog.get_country(country_id)
	var stats: Dictionary = country.get("starting_stats", {}) as Dictionary
	var base_approval: float = float(stats.get("approval", 60.0))
	var initial_polling: float = clampf(roundf((44.0 + (base_approval - 50.0) * 0.30) * 10.0) / 10.0, 38.0, 56.0)

	var norm_timeline: String = AlternateHistoryDirectorScript.normalize_timeline(timeline_mode)
	var resolved_scenarios: Array = active_scenarios.duplicate()
	if norm_timeline == AlternateHistoryDirectorScript.TIMELINE_DIVERGENT and resolved_scenarios.is_empty():
		var rolled: Array[String] = AlternateHistoryDirectorScript.roll_scenarios_for_seed(catalog, campaign_seed)
		for s_id: String in rolled:
			resolved_scenarios.append(s_id)

	var use_expanded: bool = enable_expanded_pool or not resolved_scenarios.is_empty()
	var rng: RefCounted = SeededRngScript.new(campaign_seed)
	var by_pillar: Dictionary = _group_debates_by_pillar(catalog, use_expanded, country_id, resolved_scenarios)

	# Deterministically shuffle the 5 pillars via Fisher-Yates using SeededRng
	var pillars: Array[String] = BASE_PILLARS.duplicate()
	for i: int in range(pillars.size() - 1, 0, -1):
		var j: int = rng.next_range_int(0, i)
		var tmp: String = pillars[i]
		pillars[i] = pillars[j]
		pillars[j] = tmp

	var priority_by_pillar: Dictionary = {}
	if use_expanded:
		priority_by_pillar = _collect_priority_debates(catalog, country_id, resolved_scenarios)

	var selected_ids: Array[String] = []
	for p: String in pillars:
		if priority_by_pillar.has(p):
			var prio_deb: Dictionary = priority_by_pillar[p] as Dictionary
			selected_ids.append(str(prio_deb.get("id", "")))
			continue
		var bucket: Array = by_pillar.get(p, []) as Array
		if not bucket.is_empty():
			var pick_idx: int = rng.next_range_int(0, bucket.size() - 1)
			var picked_deb: Dictionary = bucket[pick_idx] as Dictionary
			selected_ids.append(str(picked_deb.get("id", "")))

	var alt_bulletins: Array = []
	if norm_timeline == AlternateHistoryDirectorScript.TIMELINE_DIVERGENT and not resolved_scenarios.is_empty():
		alt_bulletins = AlternateHistoryDirectorScript.build_preview_bulletins(catalog, resolved_scenarios)

	return {
		"country_id": country_id,
		"campaign_seed": campaign_seed,
		"difficulty_mode": DifficultyConfigScript.normalize_mode(difficulty_mode),
		"timeline_mode": norm_timeline,
		"mastery_level": clampi(mastery_level, 0, DifficultyConfigScript.MAX_MASTERY_LEVEL),
		"legacy_dossier_id": legacy_dossier_id.strip_edges(),
		"active_scenarios": resolved_scenarios,
		"alt_bulletins": alt_bulletins,
		"bulletin_acknowledged": alt_bulletins.is_empty(),
		"prologue_memory_tags": [],
		"debate_index": 0,
		"day": CAMPAIGN_DAYS[0],
		"total_days": 14,
		"total_debates": selected_ids.size(),
		"pillar_sequence": pillars,
		"selected_debate_ids": selected_ids,
		"pending_repercussion": {},
		"polling_pct": initial_polling,
		"completed": false,
		"promises": [],
		"budget_weights": {"defense": 25, "industry": 25, "health": 25, "science": 25},
		"start_bonuses": {"treasury": 0.0, "research_points": 0.0, "ore": 0.0, "oil": 0.0, "food": 0.0, "health": 0.0, "tension_delta": 0.0},
		"history": []
	}


static func acknowledge_bulletin(session: Dictionary) -> void:
	session["bulletin_acknowledged"] = true


static func get_current_debate(session: Dictionary, catalog: RefCounted) -> Dictionary:
	var selected_ids: Array = session.get("selected_debate_ids", []) as Array
	var idx: int = int(session.get("debate_index", 0))
	if idx < 0 or idx >= selected_ids.size():
		return {}

	var deb_id: String = str(selected_ids[idx])
	var raw_deb: Dictionary = _find_debate_by_id(catalog, deb_id)
	if raw_deb.is_empty():
		return {}

	var debate: Dictionary = raw_deb.duplicate(true)
	debate["day"] = CAMPAIGN_DAYS[mini(idx, CAMPAIGN_DAYS.size() - 1)]
	debate["is_repercussion"] = false
	debate["vote_multiplier"] = 1.0
	debate["repercussion_title"] = ""
	debate["repercussion_reason"] = ""

	var rep: Dictionary = session.get("pending_repercussion", {}) as Dictionary
	if not rep.is_empty() and int(rep.get("target_index", -1)) == idx:
		_apply_repercussion_to_debate(debate, rep)

	return debate


static func get_choice_id_for_stance(session: Dictionary, catalog: RefCounted, stance: String) -> String:
	var deb: Dictionary = get_current_debate(session, catalog)
	var choices: Array = deb.get("choices", []) as Array
	for ch_var: Variant in choices:
		var ch: Dictionary = ch_var as Dictionary
		if str(ch.get("stance", "")) == stance:
			return str(ch.get("id", ""))
	if not choices.is_empty():
		return str((choices[0] as Dictionary).get("id", ""))
	return ""


static func answer_debate(session: Dictionary, catalog: RefCounted, choice_id: String) -> Dictionary:
	if bool(session.get("completed", false)):
		return {"ok": false, "message": "A campanha eleitoral já foi concluída."}

	var debate: Dictionary = get_current_debate(session, catalog)
	if debate.is_empty():
		return {"ok": false, "message": "Debate atual não encontrado."}

	var chosen: Dictionary = {}
	for c_var: Variant in (debate.get("choices", []) as Array):
		var c: Dictionary = c_var as Dictionary
		if str(c.get("id", "")) == choice_id:
			chosen = c
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Postura de debate inválida."}

	var country: Dictionary = catalog.get_country(str(session.get("country_id", "")))
	var c_stats: Dictionary = country.get("starting_stats", {}) as Dictionary
	var vote_mult: float = float(debate.get("vote_multiplier", 1.0))

	var vote_delta: float = float(chosen.get("vote_delta", 0.0))
	var need_metric: String = str(chosen.get("need_metric", ""))
	if not need_metric.is_empty():
		var m_val: float = float(c_stats.get(need_metric, 100.0))
		if m_val < float(chosen.get("need_below", 0.0)):
			vote_delta = roundf((vote_delta + float(chosen.get("need_bonus_votes", 0.0)) * vote_mult) * 10.0) / 10.0

	var new_polling: float = clampf(roundf((float(session.get("polling_pct", 48.0)) + vote_delta) * 10.0) / 10.0, 15.0, 95.0)
	session["polling_pct"] = new_polling

	# Accumulate budget shifts
	var bw: Dictionary = session.get("budget_weights", {}) as Dictionary
	var b_shift: Dictionary = chosen.get("budget_shift", {}) as Dictionary
	for k: String in b_shift.keys():
		bw[k] = clampi(int(bw.get(k, 25)) + int(b_shift[k]), 10, 55)
	session["budget_weights"] = bw

	# Accumulate Turn 1 bonuses
	var sb: Dictionary = session.get("start_bonuses", {}) as Dictionary
	var c_bonus: Dictionary = chosen.get("start_bonus", {}) as Dictionary
	for bk: String in c_bonus.keys():
		sb[bk] = float(sb.get(bk, 0.0)) + float(c_bonus[bk])
	session["start_bonuses"] = sb

	# Record campaign promise if present
	var prom_var: Variant = chosen.get("promise", null)
	if typeof(prom_var) == TYPE_DICTIONARY:
		var prom: Dictionary = (prom_var as Dictionary).duplicate(true)
		prom["pillar"] = str(debate.get("pillar", ""))
		prom["status"] = "active"
		(session["promises"] as Array).append(prom)

	var mem_var: Variant = chosen.get("memory_tag_add", null)
	if typeof(mem_var) == TYPE_DICTIONARY:
		if not session.has("prologue_memory_tags"):
			session["prologue_memory_tags"] = []
		(session["prologue_memory_tags"] as Array).append((mem_var as Dictionary).duplicate(true))

	var cur_idx: int = int(session.get("debate_index", 0))
	var cur_pillar: String = str(debate.get("pillar", ""))
	var chosen_stance: String = str(chosen.get("stance", "balanced"))

	(session["history"] as Array).append({
		"debate_id": str(debate.get("id", "")),
		"pillar": cur_pillar,
		"choice_id": choice_id,
		"stance": chosen_stance,
		"is_repercussion": bool(debate.get("is_repercussion", false)),
		"vote_multiplier": vote_mult,
		"vote_delta": vote_delta,
		"polling_after": new_polling
	})

	var next_idx: int = cur_idx + 1
	session["debate_index"] = next_idx
	var total_count: int = (session.get("selected_debate_ids", []) as Array).size()

	if next_idx >= total_count:
		session["completed"] = true
		session["day"] = int(session.get("total_days", 14))
		session["pending_repercussion"] = {}
	else:
		session["day"] = CAMPAIGN_DAYS[mini(next_idx, CAMPAIGN_DAYS.size() - 1)]
		_configure_next_branch_and_repercussion(session, next_idx, cur_pillar, chosen_stance, str(chosen.get("tag", "")), str(chosen.get("label", "")))

	return {
		"ok": true,
		"vote_delta": vote_delta,
		"vote_multiplier": vote_mult,
		"is_repercussion": bool(debate.get("is_repercussion", false)),
		"polling_pct": new_polling,
		"completed": bool(session["completed"])
	}


static func _configure_next_branch_and_repercussion(
	session: Dictionary,
	next_idx: int,
	prev_pillar: String,
	prev_stance: String,
	prev_tag: String,
	prev_label: String
) -> void:
	if prev_stance == "balanced":
		session["pending_repercussion"] = {}
		return

	var preferred_next_pillar: String = ""
	if prev_pillar == "health" and prev_stance == "austere":
		preferred_next_pillar = "industry"
	elif prev_pillar == "industry" and prev_stance == "austere":
		preferred_next_pillar = "health"
	elif prev_pillar == "defense" and prev_stance == "promise":
		preferred_next_pillar = "diplomacy"
	elif prev_pillar == "science" and prev_stance == "promise":
		preferred_next_pillar = "industry"

	if not preferred_next_pillar.is_empty():
		_pull_remaining_pillar_to_index(session, preferred_next_pillar, next_idx)

	session["pending_repercussion"] = {
		"target_index": next_idx,
		"prev_pillar": prev_pillar,
		"prev_stance": prev_stance,
		"prev_tag": prev_tag,
		"prev_label": prev_label,
		"multiplier": REPERCUSSION_MULTIPLIER
	}


static func _pull_remaining_pillar_to_index(session: Dictionary, target_pillar: String, target_idx: int) -> void:
	var pillars: Array = session.get("pillar_sequence", []) as Array
	var deb_ids: Array = session.get("selected_debate_ids", []) as Array
	for k: int in range(target_idx, pillars.size()):
		if str(pillars[k]) == target_pillar:
			if k != target_idx:
				var tmp_p: Variant = pillars[target_idx]
				pillars[target_idx] = pillars[k]
				pillars[k] = tmp_p
				var tmp_id: Variant = deb_ids[target_idx]
				deb_ids[target_idx] = deb_ids[k]
				deb_ids[k] = tmp_id
			break


static func _apply_repercussion_to_debate(debate: Dictionary, rep: Dictionary) -> void:
	var mult: float = float(rep.get("multiplier", REPERCUSSION_MULTIPLIER))
	var prev_pillar: String = str(rep.get("prev_pillar", ""))
	var prev_stance: String = str(rep.get("prev_stance", ""))
	var prev_label: String = str(rep.get("prev_label", ""))
	var cur_pillar: String = str(debate.get("pillar", ""))

	debate["is_repercussion"] = true
	debate["vote_multiplier"] = mult
	debate["repercussion_title"] = "Repercussão da sua fala anterior"

	var reason: String = ""
	if prev_pillar == "health" and prev_stance == "austere":
		reason = "Após defender '%s', sindicatos e imprensa cobram coerência entre o corte na Saúde e sua política neste debate (peso %s× nas urnas)." % [prev_label, CurrencyFormatterScript.dec(mult)]
	elif prev_pillar == "defense" and prev_stance == "promise":
		reason = "Após prometer rearme pesado ('%s'), embaixadas e eleitores cobram explicações sobre o risco de escalada internacional (peso %s× nas urnas)." % [prev_label, CurrencyFormatterScript.dec(mult)]
	elif prev_stance == "austere":
		reason = "Sua postura austera anterior ('%s') acirrou o eleitorado: manter a linha fiscal reforça o Caixa, enquanto recuar ou compensar vale %s× mais votos." % [prev_label, CurrencyFormatterScript.dec(mult)]
	else:
		reason = "Sua promessa ambiciosa anterior ('%s') elevou os holofotes sobre como seu governo sustentará o programa (peso %s× nas urnas)." % [prev_label, CurrencyFormatterScript.dec(mult)]

	debate["repercussion_reason"] = reason

	var choices: Array = debate.get("choices", []) as Array
	for i: int in range(choices.size()):
		var ch: Dictionary = (choices[i] as Dictionary).duplicate(true)
		var raw_v: float = float(ch.get("vote_delta", 0.0))
		ch["base_vote_delta"] = raw_v
		ch["vote_multiplier"] = mult
		ch["vote_delta"] = roundf(raw_v * mult * 10.0) / 10.0

		var ch_stance: String = str(ch.get("stance", "balanced"))
		var sb: Dictionary = (ch.get("start_bonus", {}) as Dictionary).duplicate(true)

		if prev_stance == "austere":
			if ch_stance == "austere":
				ch["label"] = str(ch.get("label", "")) + " (Coerência Fiscal)"
				ch["description"] = str(ch.get("description", "")) + " Mantém coerência austera (+$ 8M extras no Caixa T1)."
				sb["treasury"] = float(sb.get("treasury", 0.0)) + 8.0
			elif ch_stance == "promise":
				ch["label"] = str(ch.get("label", "")) + " (Compensação Social)"
				ch["description"] = str(ch.get("description", "")) + " Recupera com força o voto popular após a contenção anterior."
		elif prev_pillar == "defense" and prev_stance == "promise" and cur_pillar == "diplomacy":
			if ch_stance == "promise":
				ch["label"] = str(ch.get("label", "")) + " (Dissuasão Soberana)"
				ch["description"] = str(ch.get("description", "")) + " Sustenta o rearme prometido com compromisso firme perante o país."
			elif ch_stance == "balanced":
				ch["label"] = str(ch.get("label", "")) + " (Garantias de Paz)"
				ch["description"] = str(ch.get("description", "")) + " Acalma chancelarias vizinhas após o anúncio militar (-2 Tensão extra)."
				sb["tension_delta"] = float(sb.get("tension_delta", 0.0)) - 2.0
		elif prev_stance == "promise" and ch_stance == "austere":
			ch["label"] = str(ch.get("label", "")) + " (Freio Orçamentário)"
			ch["description"] = str(ch.get("description", "")) + " Compensa o custo da promessa anterior (+$ 6M extras no Caixa T1)."
			sb["treasury"] = float(sb.get("treasury", 0.0)) + 6.0

		ch["start_bonus"] = sb
		choices[i] = ch
	debate["choices"] = choices


static func _group_debates_by_pillar(
	catalog: RefCounted,
	include_situational: bool = false,
	country_id: String = "",
	active_scenarios: Array = []
) -> Dictionary:
	var grouped: Dictionary = {}
	for p: String in BASE_PILLARS:
		grouped[p] = []

	var country: Dictionary = catalog.get_country(country_id) if not country_id.is_empty() else {}
	var is_coastal: bool = bool(country.get("is_coastal", true))

	for d_var: Variant in catalog.candidacy_debates:
		var d: Dictionary = d_var as Dictionary
		var is_sit: bool = bool(d.get("is_situational", false))
		if is_sit and not include_situational:
			continue
		if is_sit:
			var scen_req: String = str(d.get("scenario_req", ""))
			if not scen_req.is_empty() and not active_scenarios.has(scen_req):
				continue
			var c_req: String = str(d.get("country_req", ""))
			if not c_req.is_empty() and c_req != country_id:
				continue
			if bool(d.get("coastal_req", false)) and not is_coastal:
				continue

		var p: String = str(d.get("pillar", ""))
		if not grouped.has(p):
			grouped[p] = []
		(grouped[p] as Array).append(d)
	return grouped


static func _collect_priority_debates(
	catalog: RefCounted,
	country_id: String,
	active_scenarios: Array
) -> Dictionary:
	var prio: Dictionary = {}
	# First priority: debates reacting directly to active 1938 Alternate History scenarios
	var c_def_p: Dictionary = catalog.get_country(country_id) if not country_id.is_empty() else {}
	var is_coastal_p: bool = bool(c_def_p.get("is_coastal", true))
	for d_var: Variant in catalog.candidacy_debates:
		var d: Dictionary = d_var as Dictionary
		if bool(d.get("coastal_req", false)) and not is_coastal_p:
			continue
		var s_req: String = str(d.get("scenario_req", ""))
		var aff_hit: bool = false
		for aff_v: Variant in (d.get("alt_scenarios_affinity", []) as Array):
			if active_scenarios.has(str(aff_v)):
				aff_hit = true
				break
		if (not s_req.is_empty() and active_scenarios.has(s_req)) or aff_hit:
			var pil: String = str(d.get("pillar", ""))
			if not prio.has(pil):
				prio[pil] = d
	# Second priority: national-identity debate for the chosen country
	for d_var2: Variant in catalog.candidacy_debates:
		var d2: Dictionary = d_var2 as Dictionary
		var c_req: String = str(d2.get("country_req", ""))
		if not c_req.is_empty() and c_req == country_id:
			var pil2: String = str(d2.get("pillar", ""))
			if not prio.has(pil2):
				prio[pil2] = d2
	return prio


static func _find_debate_by_id(catalog: RefCounted, deb_id: String) -> Dictionary:
	for d_var: Variant in catalog.candidacy_debates:
		var d: Dictionary = d_var as Dictionary
		if str(d.get("id", "")) == deb_id:
			return d
	return {}


static func finalize_into_game_state(
	session: Dictionary,
	catalog: RefCounted,
	campaign_seed: int = 193801,
	difficulty_mode: String = "",
	timeline_mode: String = "",
	forced_scenarios: Array = [],
	mastery_level: int = -1,
	legacy_dossier_id: String = ""
) -> RefCounted:
	var cid: String = str(session.get("country_id", "bra"))
	var eff_diff: String = difficulty_mode if not difficulty_mode.is_empty() else str(session.get("difficulty_mode", "medium"))
	var eff_timeline: String = timeline_mode if not timeline_mode.is_empty() else str(session.get("timeline_mode", "historical"))
	var eff_scenarios: Array = forced_scenarios if not forced_scenarios.is_empty() else (session.get("active_scenarios", []) as Array)
	var eff_mastery: int = mastery_level if mastery_level >= 0 else int(session.get("mastery_level", 0))
	var eff_dossier: String = legacy_dossier_id.strip_edges() if not legacy_dossier_id.strip_edges().is_empty() else str(session.get("legacy_dossier_id", "")).strip_edges()

	var gs: RefCounted = GameStateScript.create_new(cid, catalog, campaign_seed, eff_diff, eff_timeline, eff_scenarios, eff_mastery)
	if not eff_dossier.is_empty():
		LegacyProfileManagerScript.apply_legacy_directive(gs, eff_dossier)

	var polling: float = float(session.get("polling_pct", 50.0))
	var base_app: float = float(gs.nation.get("approval", 60.0))
	var mandate_shift: float = (polling - 50.0) * 0.45
	gs.nation["approval"] = clampf(roundf((base_app + mandate_shift) * 10.0) / 10.0, 38.0, 82.0)

	var bw: Dictionary = session.get("budget_weights", {"defense": 25, "industry": 25, "health": 25, "science": 25}) as Dictionary
	var normalized_budget: Dictionary = _normalize_budget_100(bw)
	for k: String in ["defense", "industry", "health", "science"]:
		gs.budget[k] = int(normalized_budget[k])

	var sb: Dictionary = session.get("start_bonuses", {}) as Dictionary
	gs.nation["treasury"] = roundf((float(gs.nation.get("treasury", 100.0)) + float(sb.get("treasury", 0.0))) * 10.0) / 10.0
	gs.nation["research_points"] = float(gs.nation.get("research_points", 20.0)) + float(sb.get("research_points", 0.0))
	gs.nation["health"] = clampf(float(gs.nation.get("health", 50.0)) + float(sb.get("health", 0.0)), 0.0, 100.0)
	gs.global_tension = clampf(gs.global_tension + float(sb.get("tension_delta", 0.0)), 0.0, 100.0)

	var stock: Dictionary = gs.nation.get("stockpile", {}) as Dictionary
	for rk: String in ["ore", "oil", "food"]:
		stock[rk] = maxf(0.0, float(stock.get(rk, 0.0)) + float(sb.get(rk, 0.0)))
	gs.nation["stockpile"] = stock

	gs.campaign_promises = (session.get("promises", []) as Array).duplicate(true)
	gs.alt_bulletin_acknowledged = bool(session.get("bulletin_acknowledged", false))

	for raw_mem: Variant in (session.get("prologue_memory_tags", []) as Array):
		if typeof(raw_mem) != TYPE_DICTIONARY:
			continue
		var md: Dictionary = raw_mem as Dictionary
		var t_key: String = str(md.get("tag", "")).strip_edges()
		if t_key.is_empty():
			continue
		if not gs.memory_tags.has(t_key):
			gs.memory_tags.append(t_key)
		var min_k: String = str(md.get("ministry", "defense"))
		var slot_d: Dictionary = gs.cabinet.get(min_k, {}) as Dictionary
		var min_def: Dictionary = catalog.get_minister_for_era(str(slot_d.get("minister_id", "")), 1)
		gs.memory_ledger[t_key] = {
			"tag": t_key,
			"era_recorded": 1,
			"phase_recorded": 1,
			"year": 1938,
			"quarter": 1,
			"recorded_date": "1938 T1",
			"ministry": min_k,
			"minister_id": str(slot_d.get("minister_id", "")),
			"minister_name": str(min_def.get("name", "Conselho de Estado")),
			"treaty_name": str(md.get("treaty_name", t_key))
		}
	return gs


static func evaluate_promises_for_turn(state: RefCounted) -> Array:
	var events: Array = []
	if state.campaign_promises.is_empty():
		return events

	for i: int in range(state.campaign_promises.size()):
		var p: Dictionary = (state.campaign_promises[i] as Dictionary).duplicate(true)
		if str(p.get("status", "active")) != "active":
			continue

		var metric: String = str(p.get("metric", ""))
		var target: float = float(p.get("target", 0.0))
		var deadline: int = int(p.get("deadline_turn", 4))
		var cur_val: float = _read_promise_metric(state, metric)
		var met: bool = (cur_val >= target) if str(p.get("operator", ">=")) == ">=" else (cur_val <= target)
		var use_total: bool = bool(p.get("use_total_turns", false))
		var expired: bool = (state.total_turns_elapsed >= deadline) if use_total else (state.turn >= deadline and state.phase_index == 1)

		if met:
			p["status"] = "fulfilled"
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + 8.0, 0.0, 100.0)
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + 20.0) * 10.0) / 10.0
			events.append({
				"id": str(p.get("id", "")),
				"status": "fulfilled",
				"title": str(p.get("title", "")),
				"message": "Promessa cumprida ('%s'): +8%% Aprovação e +$ 20M de credibilidade!" % str(p.get("title", ""))
			})
		elif expired:
			p["status"] = "broken"
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) - 10.0, 0.0, 100.0)
			events.append({
				"id": str(p.get("id", "")),
				"status": "broken",
				"title": str(p.get("title", "")),
				"message": "Promessa descumprida ('%s'): -10%% Aprovação popular." % str(p.get("title", ""))
			})
		state.campaign_promises[i] = p

	return events


## Inicia Eleição Periódica de Meio de Mandato / Período de Paz (3 debates rápidos cobrando situação real e promessas).
static func start_midterm_election(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var cid: String = state.player_country_id
	var app: float = float(state.nation.get("approval", 55.0))
	var tr: float = float(state.nation.get("treasury", 50.0))
	var fulfilled_cnt: int = 0
	var broken_cnt: int = 0
	for p_v: Variant in state.campaign_promises:
		var pd: Dictionary = p_v as Dictionary
		if str(pd.get("status", "")) == "fulfilled":
			fulfilled_cnt += 1
		elif str(pd.get("status", "")) == "broken":
			broken_cnt += 1

	var init_poll: float = 46.0 + (app - 50.0) * 0.32 + float(fulfilled_cnt) * 3.5 - float(broken_cnt) * 4.5
	if tr < 0.0:
		init_poll -= 4.0
	init_poll = clampf(roundf(init_poll * 10.0) / 10.0, 34.0, 64.0)

	# Rank pillars from weakest to strongest so the 3 debates confront real governance bottlenecks!
	var pillar_scores: Array = [
		{"p": "health", "v": float(state.nation.get("health", 50.0))},
		{"p": "industry", "v": float(state.nation.get("industry", 40.0))},
		{"p": "science", "v": float(state.nation.get("research", 35.0))},
		{"p": "defense", "v": float(state.nation.get("divisions", 4)) * 7.0},
		{"p": "diplomacy", "v": 100.0 - state.global_tension}
	]
	pillar_scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["v"]) < float(b["v"]))

	var rng: RefCounted = SeededRngScript.new(state.seed + state.total_turns_elapsed * 97 + 13)
	var by_pillar: Dictionary = _group_debates_by_pillar(catalog, true, cid, state.active_alt_scenarios)
	var chosen_pillars: Array[String] = []
	var selected_ids: Array[String] = []
	for i: int in range(mini(3, pillar_scores.size())):
		var pil: String = str((pillar_scores[i] as Dictionary)["p"])
		var bucket: Array = by_pillar.get(pil, []) as Array
		if not bucket.is_empty():
			chosen_pillars.append(pil)
			var pick_idx: int = rng.next_range_int(0, bucket.size() - 1)
			selected_ids.append(str((bucket[pick_idx] as Dictionary).get("id", "")))

	return {
		"mode": "midterm",
		"country_id": cid,
		"campaign_seed": state.seed,
		"difficulty_mode": state.difficulty_mode,
		"timeline_mode": state.timeline_mode,
		"active_scenarios": state.active_alt_scenarios.duplicate(true),
		"year_label": state.get_date_label(),
		"phase_name": state.get_phase_display_name(),
		"debate_index": 0,
		"day": 1,
		"total_days": 7,
		"total_debates": selected_ids.size(),
		"pillar_sequence": chosen_pillars,
		"selected_debate_ids": selected_ids,
		"pending_repercussion": {},
		"polling_pct": init_poll,
		"completed": false,
		"promises": [],
		"budget_weights": {
			"defense": int(state.budget.get("defense", 25)),
			"industry": int(state.budget.get("industry", 25)),
			"health": int(state.budget.get("health", 25)),
			"science": int(state.budget.get("science", 25))
		},
		"start_bonuses": {"treasury": 0.0, "research_points": 0.0, "ore": 0.0, "oil": 0.0, "food": 0.0, "health": 0.0, "tension_delta": 0.0},
		"history": []
	}


## Aplica o resultado da Eleição Periódica diretamente no GameState vivo (sem reiniciar o save!).
static func apply_midterm_election_to_state(state: RefCounted, session: Dictionary) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado indisponível."}
	var polling: float = float(session.get("polling_pct", 50.0))
	var app_shift: float = roundf((polling - 48.0) * 0.42 * 10.0) / 10.0
	state.nation["approval"] = clampf(roundf((float(state.nation.get("approval", 50.0)) + app_shift) * 10.0) / 10.0, 20.0, 96.0)

	var bw: Dictionary = session.get("budget_weights", {}) as Dictionary
	if not bw.is_empty():
		var norm_b: Dictionary = _normalize_budget_100(bw)
		for k: String in ["defense", "industry", "health", "science"]:
			state.budget[k] = int(norm_b[k])

	var sb: Dictionary = session.get("start_bonuses", {}) as Dictionary
	state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + float(sb.get("treasury", 0.0)) * 0.65) * 10.0) / 10.0
	state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + float(sb.get("research_points", 0.0))
	state.global_tension = clampf(state.global_tension + float(sb.get("tension_delta", 0.0)), 0.0, 100.0)

	var new_promises: Array = session.get("promises", []) as Array
	var added_promises: int = 0
	for p_v: Variant in new_promises:
		if added_promises >= 2:
			break
		var p: Dictionary = (p_v as Dictionary).duplicate(true)
		var metric: String = str(p.get("metric", ""))
		var cur_m: float = _read_promise_metric(state, metric)
		# Calibrate promise target relative to live national state (+8 points or +2 divisions)
		if metric in ["health", "sanitation", "industry", "research", "approval"]:
			p["target"] = minf(92.0, maxf(float(p.get("target", 55.0)), roundf(cur_m + 6.0)))
		elif metric == "divisions":
			p["target"] = cur_m + 2.0
		p["deadline_turn"] = state.total_turns_elapsed + 12
		p["use_total_turns"] = true
		p["status"] = "active"
		state.campaign_promises.append(p)
		added_promises += 1

	state.turns_since_last_election = 0
	state.pending_midterm_election = false
	return {
		"ok": true,
		"polling_pct": polling,
		"approval_delta": app_shift,
		"new_promises_count": added_promises,
		"message": "Mandato renovado com %s%% dos votos (%s%% Aprovação, %d nova(s) meta(s) de mandato)!" % [
			CurrencyFormatterScript.dec(polling),
			CurrencyFormatterScript.dec(app_shift, true),
			added_promises
		]
	}


static func _read_promise_metric(state: RefCounted, metric: String) -> float:
	match metric:
		"health":
			return float(state.nation.get("health", 0.0))
		"sanitation":
			return float(state.nation.get("sanitation", 0.0))
		"industry":
			return float(state.nation.get("industry", 0.0))
		"approval":
			return float(state.nation.get("approval", 0.0))
		"divisions":
			return float(state.nation.get("divisions", 0))
		"blueprints_count":
			return float(state.blueprints.size())
		"research":
			return float(state.nation.get("research", 0.0))
		_:
			return 0.0


static func _normalize_budget_100(weights: Dictionary) -> Dictionary:
	var keys: Array[String] = ["defense", "industry", "health", "science"]
	var sum_w: float = 0.0
	for k: String in keys:
		sum_w += maxf(5.0, float(weights.get(k, 25)))
	var out: Dictionary = {}
	var total_assigned: int = 0
	for k: String in keys:
		var raw_pct: float = (maxf(5.0, float(weights.get(k, 25))) / sum_w) * 100.0
		var snapped: int = clampi(int(roundf(raw_pct / 5.0)) * 5, 10, 55)
		out[k] = snapped
		total_assigned += snapped
	var diff: int = 100 - total_assigned
	out["industry"] = clampi(int(out["industry"]) + diff, 5, 70)
	return out
