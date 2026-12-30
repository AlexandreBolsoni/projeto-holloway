class_name StoryletEngine
extends RefCounted
## Motor Orientado a Dados de Storylets Modulares & Cicatrizes Intergeracionais (memory_tags + memory_ledger):
## - Avalia pré-condições de estado, faixas de Era/Fase e tags de memória histórica.
## - Grava metadados vivos (ministro em exercício, país parceiro/rival, tratado e data) em state.memory_ledger.
## - Interpola {minister_name}, {treaty_name}, {recorded_date}, {partner_country} e {rival_country} sem hardcoding na UI.

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")


static func get_family_badge_pt(family: String) -> String:
	match family:
		"opportunity":
			return "OPORTUNIDADE NACIONAL"
		"unexpected":
			return "IMPREVISTO OPERACIONAL"
		"politics":
			return "POLÍTICA INTERNA & ESTADO"
		"era_milestone":
			return "MARCO HISTÓRICO DA ERA"
		"dramatic_twist":
			return "REVIRAVOLTA ESTRATÉGICA"
		"intergenerational_scar":
			return "CICATRIZ INTERGERACIONAL"
		"faustian_pact":
			return "PACTO FAUSTIANO · ALTO RISCO"
		_:
			return "DESPACHO NARRATIVO"


static func has_memory_tag(state: RefCounted, tag_id: String) -> bool:
	if state == null or tag_id.is_empty():
		return false
	return (state.memory_tags as Array).has(tag_id)


static func record_memory_tag(
	state: RefCounted,
	catalog: RefCounted,
	tag_entry: Variant,
	override_partner_id: String = ""
) -> void:
	if state == null:
		return
	var tag_id: String = ""
	var ministry_key: String = "defense"
	var treaty_name: String = ""
	var explicit_partner: String = override_partner_id

	if typeof(tag_entry) == TYPE_STRING:
		tag_id = str(tag_entry).strip_edges()
	elif typeof(tag_entry) == TYPE_DICTIONARY:
		var td: Dictionary = tag_entry as Dictionary
		tag_id = str(td.get("tag", "")).strip_edges()
		ministry_key = str(td.get("ministry", "defense"))
		treaty_name = str(td.get("treaty_name", ""))
		if explicit_partner.is_empty():
			explicit_partner = str(td.get("partner_id", ""))

	if tag_id.is_empty():
		return
	if not (state.memory_tags as Array).has(tag_id):
		state.memory_tags.append(tag_id)

	# Preserve original historical timestamp/minister if already recorded earlier!
	if state.memory_ledger.has(tag_id) and treaty_name.is_empty():
		return

	var minister_name: String = _resolve_active_minister_name(state, catalog, ministry_key)
	var partner_country: String = _resolve_partner_country_name(state, catalog, explicit_partner)
	var rival_country: String = _resolve_rival_country_name(state, catalog)
	if treaty_name.is_empty():
		treaty_name = _default_treaty_title_for_tag(tag_id)

	state.memory_ledger[tag_id] = {
		"tag": tag_id,
		"recorded_era": state.era,
		"recorded_phase": state.phase_index,
		"recorded_year": state.year,
		"recorded_date": state.get_date_label(),
		"minister_name": minister_name,
		"treaty_name": treaty_name,
		"partner_country": partner_country,
		"rival_country": rival_country
	}


static func remove_memory_tag(state: RefCounted, tag_id: String) -> void:
	if state == null or tag_id.is_empty():
		return
	state.memory_tags.erase(tag_id)


static func get_eligible_storylets(
	state: RefCounted,
	catalog: RefCounted,
	allowed_families: Array = [],
	exclude_recent: bool = true
) -> Array:
	var out: Array = []
	if state == null or catalog == null or catalog.storylets.is_empty():
		return out

	var country_def: Dictionary = catalog.get_country(state.player_country_id)
	var is_coastal: bool = bool(country_def.get("is_coastal", true))
	var at_war: bool = state.get_active_fronts_count() > 0
	var is_aligned: bool = (state.player_bloc != "non_aligned")
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var approval: float = float(state.nation.get("approval", 50.0))
	var industry: float = float(state.nation.get("industry", 40.0))
	var research: float = float(state.nation.get("research", 35.0))

	for st_var: Variant in catalog.storylets:
		var st_def: Dictionary = st_var as Dictionary
		var sid: String = str(st_def.get("id", ""))
		if sid.is_empty():
			continue

		var fam: String = str(st_def.get("family", "opportunity"))
		if not allowed_families.is_empty() and not allowed_families.has(fam):
			continue

		var once_only: bool = bool(st_def.get("once_per_campaign", false))
		if once_only and state.completed_unique_storylet_ids.has(sid):
			continue
		if exclude_recent and not once_only and state.seen_storylet_ids.has(sid):
			continue

		var era_rng: Array = st_def.get("era_range", [1, 3]) as Array
		if era_rng.size() >= 2:
			if state.era < int(era_rng[0]) or state.era > int(era_rng[1]):
				continue

		var ph_rng: Array = st_def.get("phase_range", []) as Array
		if ph_rng.size() >= 2:
			if state.phase_index < int(ph_rng[0]) or state.phase_index > int(ph_rng[1]):
				continue

		# Check required & forbidden memory_tags
		var req_tags: Array = st_def.get("memory_tags_require", []) as Array
		var all_req_ok: bool = true
		for rt_v: Variant in req_tags:
			if not has_memory_tag(state, str(rt_v)):
				all_req_ok = false
				break
		if not all_req_ok:
			continue

		var forb_tags: Array = st_def.get("memory_tags_forbid", []) as Array
		var any_forb: bool = false
		for ft_v: Variant in forb_tags:
			if has_memory_tag(state, str(ft_v)):
				any_forb = true
				break
		if any_forb:
			continue

		# Check state preconditions
		var pre: Dictionary = st_def.get("preconditions", {}) as Dictionary
		if bool(pre.get("requires_coastal", false)) and not is_coastal:
			continue
		if bool(pre.get("requires_at_war", false)) and not at_war:
			continue
		if bool(pre.get("requires_peace", false)) and at_war:
			continue
		if bool(pre.get("requires_aligned", false)) and not is_aligned:
			continue
		if state.global_tension < float(pre.get("min_tension", 0.0)):
			continue
		if state.global_tension > float(pre.get("max_tension", 100.0)):
			continue
		if treasury < float(pre.get("min_treasury", -99999.0)):
			continue
		if treasury > float(pre.get("max_treasury", 999999.0)):
			continue
		if approval < float(pre.get("min_approval", 0.0)):
			continue
		if approval > float(pre.get("max_approval", 100.0)):
			continue
		if industry < float(pre.get("min_industry", 0.0)):
			continue
		if research < float(pre.get("min_research", 0.0)):
			continue

		var c_in: Array = pre.get("country_in", []) as Array
		if not c_in.is_empty() and not c_in.has(state.player_country_id):
			continue
		var s_in: Array = pre.get("scenario_in", []) as Array
		if not s_in.is_empty():
			var scen_match: bool = false
			for sc_v: Variant in s_in:
				if state.active_alt_scenarios.has(str(sc_v)):
					scen_match = true
					break
			if not scen_match:
				continue

		out.append(st_def)
	return out


static func pick_weighted_storylet(
	state: RefCounted,
	catalog: RefCounted,
	rng: RefCounted,
	allowed_families: Array = []
) -> Dictionary:
	var candidates: Array = get_eligible_storylets(state, catalog, allowed_families, true)
	if candidates.is_empty():
		candidates = get_eligible_storylets(state, catalog, allowed_families, false)
	if candidates.is_empty():
		return {}

	var total_w: float = 0.0
	for c_var: Variant in candidates:
		var c: Dictionary = c_var as Dictionary
		total_w += maxf(0.1, float(c.get("weight", 1.0)))

	var roll: float = rng.next_float() * total_w
	var acc: float = 0.0
	var chosen_raw: Dictionary = candidates[candidates.size() - 1] as Dictionary
	for c_var: Variant in candidates:
		var c: Dictionary = c_var as Dictionary
		acc += maxf(0.1, float(c.get("weight", 1.0)))
		if roll <= acc:
			chosen_raw = c
			break

	return activate_storylet_instance(state, catalog, chosen_raw)


static func activate_storylet_instance(
	state: RefCounted,
	catalog: RefCounted,
	raw_storylet: Dictionary
) -> Dictionary:
	if raw_storylet.is_empty():
		return {}
	var rendered: Dictionary = instantiate_storylet(state, catalog, raw_storylet)
	var sid: String = str(rendered.get("id", ""))
	if not sid.is_empty() and not state.seen_storylet_ids.has(sid):
		state.seen_storylet_ids.append(sid)
		if state.seen_storylet_ids.size() > 20:
			state.seen_storylet_ids.remove_at(0)
	state.pending_storylet = rendered.duplicate(true)
	return rendered


static func instantiate_storylet(
	state: RefCounted,
	catalog: RefCounted,
	raw_storylet: Dictionary
) -> Dictionary:
	var inst: Dictionary = raw_storylet.duplicate(true)
	var ctx: Dictionary = _build_interpolation_context(state, catalog, inst)
	inst["title"] = _interpolate_tokens(str(inst.get("title", "")), ctx)
	inst["description"] = _interpolate_tokens(str(inst.get("description", "")), ctx)
	inst["is_storylet"] = true
	if ctx.has("primary_scar_tag"):
		inst["scar_origin_date"] = str(ctx.get("recorded_date", ""))
		inst["scar_origin_treaty"] = str(ctx.get("treaty_name", ""))

	var raw_choices: Array = inst.get("choices", []) as Array
	var out_choices: Array = []
	for ch_v: Variant in raw_choices:
		var ch: Dictionary = (ch_v as Dictionary).duplicate(true)
		ch["label"] = _interpolate_tokens(str(ch.get("label", "")), ctx)
		ch["description"] = _interpolate_tokens(str(ch.get("description", "")), ctx)
		var tags_add: Array = ch.get("memory_tags_add", []) as Array
		var adds_scar: bool = false
		for t_item: Variant in tags_add:
			var t_str: String = str(t_item) if typeof(t_item) == TYPE_STRING else str((t_item as Dictionary).get("tag", ""))
			if not t_str.is_empty() and not t_str.begins_with("scar_resolved_"):
				adds_scar = true
				break
		ch["adds_permanent_scar"] = adds_scar
		out_choices.append(ch)
	inst["choices"] = out_choices
	return inst


static func resolve_storylet(
	state: RefCounted,
	catalog: RefCounted,
	storylet_id: String,
	choice_id: String
) -> Dictionary:
	var st_def: Dictionary = {}
	if typeof(state.pending_storylet) == TYPE_DICTIONARY:
		var pend: Dictionary = state.pending_storylet as Dictionary
		if str(pend.get("id", "")) == storylet_id:
			st_def = pend.duplicate(true)
	if st_def.is_empty() and catalog != null:
		var raw_cat: Dictionary = catalog.get_storylet(storylet_id)
		if not raw_cat.is_empty():
			st_def = instantiate_storylet(state, catalog, raw_cat)
	if st_def.is_empty():
		return {"ok": false, "message": "Storylet '%s' não encontrado." % storylet_id}

	var chosen: Dictionary = {}
	for ch_v: Variant in (st_def.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Escolha '%s' inválida para o storylet." % choice_id}

	var effects: Dictionary = chosen.get("effects", {}) as Dictionary
	var notes: Array[String] = _apply_storylet_effects(state, catalog, effects)

	var added_tags: Array[String] = []
	for t_add_v: Variant in (chosen.get("memory_tags_add", []) as Array):
		record_memory_tag(state, catalog, t_add_v)
		var t_name: String = str(t_add_v) if typeof(t_add_v) == TYPE_STRING else str((t_add_v as Dictionary).get("tag", ""))
		if not t_name.is_empty():
			added_tags.append(t_name)
			if not t_name.begins_with("scar_resolved_"):
				notes.append("Memória Histórica registrada nos arquivos do Estado.")

	for t_rem_v: Variant in (chosen.get("memory_tags_remove", []) as Array):
		remove_memory_tag(state, str(t_rem_v))

	if bool(st_def.get("once_per_campaign", false)) and not state.completed_unique_storylet_ids.has(storylet_id):
		state.completed_unique_storylet_ids.append(storylet_id)

	if typeof(state.pending_storylet) == TYPE_DICTIONARY:
		var cur_p: Dictionary = state.pending_storylet as Dictionary
		if str(cur_p.get("id", "")) == storylet_id:
			state.pending_storylet = null

	var msg: String = "%s → %s." % [str(st_def.get("title", "Despacho")), str(chosen.get("label", "Confirmado"))]
	if not notes.is_empty():
		msg += " " + " ".join(PackedStringArray(notes))

	return {
		"ok": true,
		"storylet_id": storylet_id,
		"choice_id": choice_id,
		"added_tags": added_tags,
		"notes": notes,
		"message": msg
	}


static func _apply_storylet_effects(
	state: RefCounted,
	catalog: RefCounted,
	effects: Dictionary
) -> Array[String]:
	var notes: Array[String] = []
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
		_shift_relations(state, true, float(effects["ally_relations"]))
	if effects.has("rival_relations"):
		_shift_relations(state, false, float(effects["rival_relations"]))

	if int(effects.get("accelerate_queue", 0)) > 0:
		var steps: int = int(effects["accelerate_queue"])
		if state.production_queue.is_empty():
			state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 10.0
			notes.append("Fila fabril livre convertida em +10 P&D.")
		else:
			for q_i: int in range(state.production_queue.size()):
				var ord: Dictionary = (state.production_queue[q_i] as Dictionary).duplicate(true)
				ord["turns_remaining"] = maxi(1, int(ord.get("turns_remaining", 2)) - steps)
				state.production_queue[q_i] = ord
			notes.append("Cronograma fabril adiantado em %dT!" % steps)

	if int(effects.get("unlock_random_part", 0)) > 0 and catalog != null:
		var locked: Array[String] = []
		for p_v: Variant in catalog.all_parts:
			var p: Dictionary = p_v as Dictionary
			var pid: String = str(p.get("id", ""))
			if int(p.get("era_unlocked", 1)) <= state.era and not state.unlocked_part_ids.has(pid) and HelicopterProgramScript.is_part_available(state, p):
				locked.append(pid)
		if not locked.is_empty():
			var rng: RefCounted = SeededRngScript.new(state.event_rng_state)
			var pick_p: String = locked[rng.next_range_int(0, locked.size() - 1)]
			state.event_rng_state = rng.state
			state.unlocked_part_ids.append(pick_p)
			var p_name: String = str(catalog.get_part(pick_p).get("name", pick_p))
			notes.append("Patente desbloqueada na Oficina: %s!" % p_name)
		else:
			state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + 16.0
			notes.append("Todas as peças da Era liberadas (+16 P&D bônus).")

	return notes


static func _shift_relations(state: RefCounted, target_allies: bool, delta: float) -> void:
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
		var rel: float = float(ai.get("relation_with_player", 0.0))
		var same_b: bool = (state.player_bloc != "non_aligned" and str(ai.get("bloc", "")) == state.player_bloc)
		var is_ally: bool = same_b or rel >= 20.0
		if (target_allies and is_ally) or (not target_allies and not is_ally):
			var nr: float = clampf(roundf((rel + delta) * 10.0) / 10.0, -100.0, 100.0)
			ai["relation_with_player"] = nr
			ai["stance"] = GameStateScript.relation_to_stance(nr)
			state.ai_nations[cid] = ai


static func _build_interpolation_context(state: RefCounted, catalog: RefCounted, st_def: Dictionary) -> Dictionary:
	var reqs: Array = st_def.get("memory_tags_require", []) as Array
	if not reqs.is_empty():
		var primary_tag: String = str(reqs[0])
		if state.memory_ledger.has(primary_tag):
			var entry: Dictionary = (state.memory_ledger[primary_tag] as Dictionary).duplicate(true)
			entry["primary_scar_tag"] = primary_tag
			return entry

	return {
		"recorded_date": state.get_date_label(),
		"minister_name": _resolve_active_minister_name(state, catalog, "defense"),
		"treaty_name": "Protocolo de Estado",
		"partner_country": _resolve_partner_country_name(state, catalog, ""),
		"rival_country": _resolve_rival_country_name(state, catalog)
	}


static func _interpolate_tokens(raw_txt: String, ctx: Dictionary) -> String:
	var txt: String = raw_txt
	txt = txt.replace("{minister_name}", str(ctx.get("minister_name", "Ministro de Estado")))
	txt = txt.replace("{treaty_name}", str(ctx.get("treaty_name", "Protocolo de Estado")))
	txt = txt.replace("{recorded_date}", str(ctx.get("recorded_date", "1939 T1")))
	txt = txt.replace("{partner_country}", str(ctx.get("partner_country", "Suíça")))
	txt = txt.replace("{rival_country}", str(ctx.get("rival_country", "Potência Rival")))
	return txt


static func _resolve_active_minister_name(state: RefCounted, catalog: RefCounted, ministry_key: String) -> String:
	if state == null or catalog == null:
		return "Ministro de Estado"
	var slot: Dictionary = state.cabinet.get(ministry_key, {}) as Dictionary
	var mid: String = str(slot.get("minister_id", ""))
	if mid.is_empty():
		return "Ministro de Estado"
	var m_def: Dictionary = catalog.get_minister_for_era(mid, state.era)
	var m_name: String = str(m_def.get("name", ""))
	return m_name if not m_name.is_empty() else "Ministro de Estado"


static func _resolve_partner_country_name(state: RefCounted, catalog: RefCounted, explicit_id: String) -> String:
	if catalog == null or state == null:
		return "Suíça"
	if not explicit_id.is_empty():
		var c_ex: Dictionary = catalog.get_country(explicit_id)
		if not c_ex.is_empty():
			return str(c_ex.get("name", explicit_id.to_upper()))
	if not state.secret_pacts.is_empty():
		var sp_keys: Array = state.secret_pacts.keys()
		var sp_id: String = str(sp_keys[0])
		var c_sp: Dictionary = catalog.get_country(sp_id)
		if not c_sp.is_empty():
			return str(c_sp.get("name", sp_id.to_upper()))
	var best_id: String = ""
	var best_rel: float = -999.0
	for cid: String in state.ai_nations.keys():
		var rel: float = float((state.ai_nations[cid] as Dictionary).get("relation_with_player", 0.0))
		if rel > best_rel:
			best_rel = rel
			best_id = cid
	if not best_id.is_empty():
		return str(catalog.get_country(best_id).get("name", best_id.to_upper()))
	return "Suíça"


static func _resolve_rival_country_name(state: RefCounted, catalog: RefCounted) -> String:
	if catalog == null or state == null:
		return "Potência Rival"
	var worst_id: String = ""
	var worst_rel: float = 999.0
	for cid: String in state.ai_nations.keys():
		var rel: float = float((state.ai_nations[cid] as Dictionary).get("relation_with_player", 0.0))
		if rel < worst_rel:
			worst_rel = rel
			worst_id = cid
	if not worst_id.is_empty():
		return str(catalog.get_country(worst_id).get("name", worst_id.to_upper()))
	return "Potência Rival"


static func _default_treaty_title_for_tag(tag_id: String) -> String:
	match tag_id:
		"secret_pact_1940":
			return "Protocolo Comercial Secreto"
		"hired_rogue_scientists":
			return "Operação Cátedra Sigilosa"
		"crushed_workers_strike":
			return "Decreto de Intervenção Sindical"
		"betrayed_ally_ww2":
			return "Ruptura de Aliança em Guerra"
		"censored_free_press":
			return "Lei de Censura de Imprensa"
		"purged_general_staff":
			return "Expurgo do Estado-Maior"
		"looted_occupied_vaults":
			return "Confisco Especial de Ouro Bélico"
		"granted_corporate_monopoly":
			return "Carta de Monopólio Metalúrgico"
		"nuclear_black_budget":
			return "Diretriz Urânio Sombra"
		"sheltered_war_refugees":
			return "Estatuto Humanitário Universitário"
		"faustian_foreign_syndicate":
			return "Hipoteca Soberana de Emergência"
		"faustian_military_junta":
			return "Estatuto de Salvação Nacional"
		_:
			return "Protocolo Histórico de Estado"
