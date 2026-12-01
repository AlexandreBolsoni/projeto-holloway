class_name NeutralityFlashpoints
extends RefCounted
## Diretor de Neutralidade Pressionada (6 Flashpoints Animados no Mapa) & Pedidos de Esclarecimento (Fogo Amigo):
## - Quando a nação permanece neutra enquanto o mundo arde, anima incidentes concretos no Mapa 2.5D/3D
##   (comboio mercante levando minério interceptado por submarino, violação aérea, bloqueio portuário, etc.).
## - Gera coordenadas oceânicas/fronteiriças reais para animação em WorldMap25D + UnitMiniatures3D.
## - Resolve também incidentes acidentais de patrulha / fogo amigo exigindo nota oficial de esclarecimento.

const SeededRngScript = preload("res://core/seeded_rng.gd")
const GameStateScript = preload("res://core/game_state.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")

const FLASHPOINT_ANIM_DURATION_SEC: float = 2.2
const FLASHPOINT_COOLDOWN_TURNS: int = 5
const CLARIFICATION_COOLDOWN_TURNS: int = 6

const LOGICAL_W: float = 2048.0
const LOGICAL_H: float = 1024.0
const LAT_MAX: float = 83.0
const LAT_MIN: float = -60.0

# Approximate logical 2048x1024 capital centers fallback when map_anchors.json is not passed directly
const DEFAULT_COUNTRY_PIXELS: Dictionary = {
	"bra": Vector2(752.0, 688.0),
	"deu": Vector2(1084.0, 224.0),
	"ussr": Vector2(1310.0, 198.0),
	"usa": Vector2(468.0, 310.0),
	"gbr": Vector2(1016.0, 212.0),
	"che": Vector2(1068.0, 256.0),
	"bol": Vector2(648.0, 682.0),
	"irn": Vector2(1322.0, 356.0),
	"jpn": Vector2(1812.0, 332.0)
}


static func lonlat_to_logical_px(lon: float, lat: float) -> Vector2:
	var clat: float = clampf(lat, LAT_MIN, LAT_MAX)
	var px: float = ((lon + 180.0) / 360.0) * (LOGICAL_W - 1.0)
	var py: float = ((LAT_MAX - clat) / (LAT_MAX - LAT_MIN)) * (LOGICAL_H - 1.0)
	return Vector2(px, py)


static func try_trigger_flashpoint(
	state: RefCounted,
	catalog: RefCounted,
	force_id: String = ""
) -> Dictionary:
	if state == null or catalog == null or catalog.neutrality_flashpoints.is_empty():
		return {}

	var is_forced: bool = not force_id.is_empty()
	if not is_forced:
		if state.game_over or state.victory_completed or state.era_transition_ready:
			return {}
		if state.is_peace_phase and state.global_tension < 65.0:
			return {}
		if typeof(state.active_flashpoint) == TYPE_DICTIONARY or typeof(state.pending_clarification_dispatch) == TYPE_DICTIONARY:
			return {}
		if not state.get_unresolved_crises().is_empty():
			return {}
		if state.flashpoint_cooldown_turns > 0:
			return {}
		# Neutrality pressure specifically targets players staying out of war while tension/AI wars rage!
		var staying_neutral: bool = (state.player_bloc == "non_aligned") or (state.get_active_fronts_count() == 0)
		var world_burning: bool = (state.global_tension >= 44.0) or not state.ai_wars.is_empty()
		if not staying_neutral or not world_burning:
			return {}

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	if not is_forced and not rng.chance(0.32):
		state.diplomacy_rng_state = rng.state
		return {}

	var p_country: Dictionary = catalog.get_country(state.player_country_id)
	var is_coastal: bool = bool(p_country.get("is_coastal", true))
	var pool: Array = []
	for entry_v: Variant in catalog.neutrality_flashpoints:
		var entry: Dictionary = entry_v as Dictionary
		if str(entry.get("kind", "")) != "neutrality_flashpoint":
			continue
		var eid: String = str(entry.get("id", ""))
		if is_forced:
			if eid == force_id:
				pool.append(entry)
				break
			continue
		if bool(entry.get("requires_coastal", false)) and not is_coastal:
			continue
		if state.global_tension < float(entry.get("min_tension", 40.0)):
			continue
		pool.append(entry)

	if pool.is_empty():
		state.diplomacy_rng_state = rng.state
		return {}

	var picked_raw: Dictionary = (pool[rng.next_range_int(0, pool.size() - 1)] as Dictionary).duplicate(true)
	var aggressor_id: String = _select_belligerent_aggressor(state, rng)
	var partner_id: String = _select_trade_partner(state, aggressor_id)
	state.diplomacy_rng_state = rng.state

	if aggressor_id.is_empty():
		return {}

	var agg_name: String = str(catalog.get_country(aggressor_id).get("name", aggressor_id.to_upper()))
	var part_name: String = str(catalog.get_country(partner_id).get("name", partner_id.to_upper()))

	var coords: Dictionary = _compute_flashpoint_map_coords(state.player_country_id, aggressor_id, partner_id, p_country, str(picked_raw.get("anim_type", "")))
	var fp: Dictionary = _instantiate_dispatch_tokens(picked_raw, {
		"aggressor_country": agg_name,
		"partner_country": part_name,
		"target_country": agg_name
	})
	fp["aggressor_id"] = aggressor_id
	fp["aggressor_name"] = agg_name
	fp["partner_id"] = partner_id
	fp["partner_name"] = part_name
	fp["origin_px"] = coords["origin_px"]
	fp["dest_px"] = coords["dest_px"]
	fp["intercept_px"] = coords["intercept_px"]
	fp["phase"] = "animating_on_map"
	fp["anim_progress"] = 0.0
	fp["anim_duration"] = FLASHPOINT_ANIM_DURATION_SEC

	state.active_flashpoint = fp.duplicate(true)
	state.flashpoint_cooldown_turns = FLASHPOINT_COOLDOWN_TURNS
	return fp


static func advance_flashpoint_animation(state: RefCounted, delta_sec: float) -> Dictionary:
	if state == null or typeof(state.active_flashpoint) != TYPE_DICTIONARY:
		return {"active": false, "completed_animation": false}
	var fp: Dictionary = (state.active_flashpoint as Dictionary).duplicate(true)
	if str(fp.get("phase", "")) != "animating_on_map":
		return {"active": true, "completed_animation": false, "awaiting_decision": true, "flashpoint": fp}

	var dur: float = maxf(0.2, float(fp.get("anim_duration", FLASHPOINT_ANIM_DURATION_SEC)))
	var next_p: float = clampf(float(fp.get("anim_progress", 0.0)) + maxf(0.0, delta_sec) / dur, 0.0, 1.0)
	fp["anim_progress"] = next_p
	var finished_now: bool = (next_p >= 1.0)
	if finished_now:
		fp["phase"] = "awaiting_decision"
	state.active_flashpoint = fp
	return {
		"active": true,
		"completed_animation": finished_now,
		"awaiting_decision": finished_now,
		"flashpoint": fp
	}


static func complete_flashpoint_animation_immediately(state: RefCounted) -> Dictionary:
	return advance_flashpoint_animation(state, 99.0)


static func resolve_flashpoint(
	state: RefCounted,
	catalog: RefCounted,
	flashpoint_id: String,
	choice_id: String
) -> Dictionary:
	if state == null or typeof(state.active_flashpoint) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhum incidente de neutralidade ativo."}
	var fp: Dictionary = state.active_flashpoint as Dictionary
	if not flashpoint_id.is_empty() and str(fp.get("id", "")) != flashpoint_id:
		return {"ok": false, "message": "ID de incidente divergente."}

	var chosen: Dictionary = {}
	for ch_v: Variant in (fp.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Escolha inválida para o incidente de neutralidade."}

	var aggressor_id: String = str(fp.get("aggressor_id", ""))
	var partner_id: String = str(fp.get("partner_id", ""))
	var effects: Dictionary = chosen.get("effects", {}) as Dictionary
	var extra_notes: Array[String] = _apply_dispatch_effects(state, catalog, effects, aggressor_id, partner_id, aggressor_id)

	state.active_flashpoint = null
	var msg: String = "%s → %s." % [str(fp.get("title", "Incidente")), str(chosen.get("label", "Decisão"))]
	if not extra_notes.is_empty():
		msg += " " + " ".join(PackedStringArray(extra_notes))
	return {
		"ok": true,
		"flashpoint_id": str(fp.get("id", "")),
		"choice_id": choice_id,
		"aggressor_id": aggressor_id,
		"entered_war": int(effects.get("open_war_aggressor", 0)) > 0,
		"message": msg
	}


static func try_trigger_clarification_dispatch(
	state: RefCounted,
	catalog: RefCounted,
	force_id: String = ""
) -> Dictionary:
	if state == null or catalog == null or catalog.neutrality_flashpoints.is_empty():
		return {}

	var is_forced: bool = not force_id.is_empty()
	if not is_forced:
		if state.game_over or state.victory_completed or state.era_transition_ready:
			return {}
		if typeof(state.active_flashpoint) == TYPE_DICTIONARY or typeof(state.pending_clarification_dispatch) == TYPE_DICTIONARY:
			return {}
		if not state.get_unresolved_crises().is_empty():
			return {}
		if state.clarification_cooldown_turns > 0:
			return {}
		if state.global_tension < 52.0:
			return {}

	var rng: RefCounted = SeededRngScript.new(state.diplomacy_rng_state)
	if not is_forced and not rng.chance(0.24):
		state.diplomacy_rng_state = rng.state
		return {}

	var p_country: Dictionary = catalog.get_country(state.player_country_id)
	var is_coastal: bool = bool(p_country.get("is_coastal", true))
	var pool: Array = []
	for entry_v: Variant in catalog.neutrality_flashpoints:
		var entry: Dictionary = entry_v as Dictionary
		if str(entry.get("kind", "")) != "clarification_dispatch":
			continue
		var eid: String = str(entry.get("id", ""))
		if is_forced:
			if eid == force_id:
				pool.append(entry)
				break
			continue
		if bool(entry.get("requires_coastal", false)) and not is_coastal:
			continue
		if state.global_tension < float(entry.get("min_tension", 50.0)):
			continue
		pool.append(entry)

	if pool.is_empty():
		state.diplomacy_rng_state = rng.state
		return {}

	var picked_raw: Dictionary = (pool[rng.next_range_int(0, pool.size() - 1)] as Dictionary).duplicate(true)
	var target_id: String = _select_clarification_target(state, rng)
	state.diplomacy_rng_state = rng.state
	if target_id.is_empty():
		return {}

	var t_name: String = str(catalog.get_country(target_id).get("name", target_id.to_upper()))
	var disp: Dictionary = _instantiate_dispatch_tokens(picked_raw, {
		"target_country": t_name,
		"aggressor_country": t_name,
		"partner_country": t_name
	})
	disp["target_id"] = target_id
	disp["target_name"] = t_name

	state.pending_clarification_dispatch = disp.duplicate(true)
	state.clarification_cooldown_turns = CLARIFICATION_COOLDOWN_TURNS
	return disp


static func resolve_clarification_dispatch(
	state: RefCounted,
	catalog: RefCounted,
	dispatch_id: String,
	choice_id: String
) -> Dictionary:
	if state == null or typeof(state.pending_clarification_dispatch) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhum pedido de esclarecimento pendente."}
	var disp: Dictionary = state.pending_clarification_dispatch as Dictionary
	if not dispatch_id.is_empty() and str(disp.get("id", "")) != dispatch_id:
		return {"ok": false, "message": "ID de pedido de esclarecimento divergente."}

	var chosen: Dictionary = {}
	for ch_v: Variant in (disp.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção inválida para o pedido de esclarecimento."}

	var target_id: String = str(disp.get("target_id", ""))
	var effects: Dictionary = chosen.get("effects", {}) as Dictionary
	var notes: Array[String] = _apply_dispatch_effects(state, catalog, effects, target_id, "", target_id)

	state.pending_clarification_dispatch = null
	var msg: String = "%s → %s." % [str(disp.get("title", "Nota Oficial")), str(chosen.get("label", "Respondido"))]
	if not notes.is_empty():
		msg += " " + " ".join(PackedStringArray(notes))
	return {
		"ok": true,
		"dispatch_id": str(disp.get("id", "")),
		"choice_id": choice_id,
		"target_id": target_id,
		"message": msg
	}


static func _apply_dispatch_effects(
	state: RefCounted,
	catalog: RefCounted,
	effects: Dictionary,
	aggressor_id: String,
	partner_id: String,
	target_id: String
) -> Array[String]:
	var notes: Array[String] = []
	if effects.has("treasury"):
		state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + float(effects["treasury"])) * 10.0) / 10.0
	if effects.has("approval"):
		state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + float(effects["approval"]), 0.0, 100.0)
	if effects.has("espionage_level"):
		state.espionage_level = clampf(state.espionage_level + float(effects["espionage_level"]), 0.0, 100.0)
	if effects.has("global_tension"):
		state.global_tension = clampf(roundf((state.global_tension + float(effects["global_tension"])) * 10.0) / 10.0, 0.0, 100.0)

	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	if effects.has("ore"):
		stock["ore"] = maxf(0.0, roundf((float(stock.get("ore", 0.0)) + float(effects["ore"])) * 10.0) / 10.0)
	if effects.has("oil"):
		stock["oil"] = maxf(0.0, roundf((float(stock.get("oil", 0.0)) + float(effects["oil"])) * 10.0) / 10.0)
	if effects.has("food"):
		stock["food"] = maxf(0.0, roundf((float(stock.get("food", 0.0)) + float(effects["food"])) * 10.0) / 10.0)
	state.nation["stockpile"] = stock

	if effects.has("cabinet_loyalty"):
		var dl: float = float(effects["cabinet_loyalty"])
		for m_k: String in state.cabinet.keys():
			var sl: Dictionary = (state.cabinet[m_k] as Dictionary).duplicate(true)
			sl["current_loyalty"] = clampf(float(sl.get("current_loyalty", 70.0)) + dl, 0.0, 100.0)
			state.cabinet[m_k] = sl

	if effects.has("aggressor_rel") and not aggressor_id.is_empty():
		_nudge_ai_relation(state, aggressor_id, float(effects["aggressor_rel"]))
	if effects.has("partner_rel") and not partner_id.is_empty():
		_nudge_ai_relation(state, partner_id, float(effects["partner_rel"]))
	if effects.has("target_rel") and not target_id.is_empty():
		_nudge_ai_relation(state, target_id, float(effects["target_rel"]))
		# Severe hostility after refusing apology on already tense target can escalate!
		var cur_t_rel: float = float((state.ai_nations.get(target_id, {}) as Dictionary).get("relation_with_player", 0.0))
		if float(effects["target_rel"]) <= -20.0 and cur_t_rel <= -80.0 and not DiplomacySystemScript.has_active_front_against(state, target_id):
			state.embargoed_by_countries[target_id] = true
			notes.append("%s cortou comércio bilateral após a resposta hostil!" % str(catalog.get_country(target_id).get("name", target_id.to_upper())))

	if effects.has("rival_of_aggressor_rel") and not aggressor_id.is_empty():
		var agg_bloc: String = str((state.ai_nations.get(aggressor_id, {}) as Dictionary).get("bloc", "non_aligned"))
		var boost: float = float(effects["rival_of_aggressor_rel"])
		for cid: String in state.ai_nations.keys():
			if cid == aggressor_id:
				continue
			var ob: String = str((state.ai_nations[cid] as Dictionary).get("bloc", "non_aligned"))
			if ob != "non_aligned" and ob != agg_bloc:
				_nudge_ai_relation(state, cid, boost)

	if int(effects.get("impose_aggressor_embargo", 0)) > 0 and not aggressor_id.is_empty():
		state.embargoed_by_countries[aggressor_id] = true
		var a_nm: String = str(catalog.get_country(aggressor_id).get("name", aggressor_id.to_upper()))
		notes.append("%s bloqueou vendas para nós no Mercado Global!" % a_nm)

	if int(effects.get("open_war_aggressor", 0)) > 0 and not aggressor_id.is_empty():
		var war_res: Dictionary = DiplomacySystemScript.declare_war_on_country(state, catalog, aggressor_id, 0.99)
		if bool(war_res.get("ok", false)):
			notes.append("Guerra declarada contra %s!" % str(catalog.get_country(aggressor_id).get("name", aggressor_id.to_upper())))
			StoryletEngineScript.record_memory_tag(state, catalog, {
				"tag": "entered_war_from_flashpoint",
				"ministry": "defense",
				"treaty_name": "Resposta Soberana ao Incidente"
			})

	return notes


static func _nudge_ai_relation(state: RefCounted, cid: String, delta: float) -> void:
	if not state.ai_nations.has(cid):
		return
	var ai: Dictionary = (state.ai_nations[cid] as Dictionary).duplicate(true)
	var nr: float = clampf(roundf((float(ai.get("relation_with_player", 0.0)) + delta) * 10.0) / 10.0, -100.0, 100.0)
	ai["relation_with_player"] = nr
	ai["stance"] = GameStateScript.relation_to_stance(nr)
	state.ai_nations[cid] = ai


static func _select_belligerent_aggressor(state: RefCounted, rng: RefCounted) -> String:
	var candidates: Array[String] = []
	var worst_id: String = ""
	var worst_rel: float = 999.0
	for cid: String in state.ai_nations.keys():
		if DiplomacySystemScript.has_active_front_against(state, cid) or state.conquered_tributes.has(cid):
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var b: String = str(ai.get("bloc", "non_aligned"))
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if state.player_bloc != "non_aligned" and b == state.player_bloc:
			continue
		if rel < worst_rel:
			worst_rel = rel
			worst_id = cid
		if b != "non_aligned" and rel < 15.0:
			candidates.append(cid)
	if not candidates.is_empty():
		return candidates[rng.next_range_int(0, candidates.size() - 1)]
	return worst_id


static func _select_trade_partner(state: RefCounted, aggressor_id: String) -> String:
	var agg_bloc: String = str((state.ai_nations.get(aggressor_id, {}) as Dictionary).get("bloc", ""))
	if state.ai_nations.has("che") and aggressor_id != "che":
		var che_rel: float = float((state.ai_nations["che"] as Dictionary).get("relation_with_player", 0.0))
		if che_rel > -20.0:
			return "che"
	var best_id: String = ""
	var best_rel: float = -999.0
	for cid: String in state.ai_nations.keys():
		if cid == aggressor_id:
			continue
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		if not agg_bloc.is_empty() and agg_bloc != "non_aligned" and str(ai.get("bloc", "")) == agg_bloc:
			continue
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if rel > best_rel:
			best_rel = rel
			best_id = cid
	return best_id if not best_id.is_empty() else "gbr"


static func _select_clarification_target(state: RefCounted, rng: RefCounted) -> String:
	var pool: Array[String] = []
	for cid: String in state.ai_nations.keys():
		if DiplomacySystemScript.has_active_front_against(state, cid) or state.conquered_tributes.has(cid):
			continue
		pool.append(cid)
	if pool.is_empty():
		return ""
	return pool[rng.next_range_int(0, pool.size() - 1)]


static func _compute_flashpoint_map_coords(
	player_id: String,
	aggressor_id: String,
	partner_id: String,
	player_country: Dictionary,
	anim_type: String
) -> Dictionary:
	var home_px: Vector2 = DEFAULT_COUNTRY_PIXELS.get(player_id, Vector2(1024.0, 512.0)) as Vector2
	var agg_px: Vector2 = DEFAULT_COUNTRY_PIXELS.get(aggressor_id, Vector2(1084.0, 224.0)) as Vector2
	var part_px: Vector2 = DEFAULT_COUNTRY_PIXELS.get(partner_id, Vector2(1068.0, 256.0)) as Vector2

	var routes: Array = player_country.get("coast_patrol_routes", []) as Array
	if (anim_type == "naval_convoy_torpedo" or anim_type == "port_blockade") and not routes.is_empty():
		var r0: Array = routes[0] as Array
		if r0.size() >= 2:
			var wp0: Dictionary = r0[0] as Dictionary
			var wp_last: Dictionary = r0[r0.size() - 1] as Dictionary
			var port_px: Vector2 = lonlat_to_logical_px(float(wp0.get("lon", 0.0)), float(wp0.get("lat", 0.0)))
			var sea_px: Vector2 = lonlat_to_logical_px(float(wp_last.get("lon", 0.0)), float(wp_last.get("lat", 0.0)))
			var further_sea: Vector2 = sea_px.lerp(part_px, 0.22)
			var hit_px: Vector2 = port_px.lerp(further_sea, 0.72) if anim_type == "naval_convoy_torpedo" else port_px.lerp(sea_px, 0.45)
			return {
				"origin_px": {"x": port_px.x, "y": port_px.y},
				"dest_px": {"x": further_sea.x, "y": further_sea.y},
				"intercept_px": {"x": hit_px.x, "y": hit_px.y}
			}

	var mid_px: Vector2 = home_px.lerp(agg_px, 0.32)
	if anim_type == "capital_counterintel" or anim_type == "embargo_ultimatum":
		mid_px = home_px
	return {
		"origin_px": {"x": agg_px.x, "y": agg_px.y},
		"dest_px": {"x": home_px.x, "y": home_px.y},
		"intercept_px": {"x": mid_px.x, "y": mid_px.y}
	}


static func _instantiate_dispatch_tokens(raw_def: Dictionary, tokens: Dictionary) -> Dictionary:
	var out: Dictionary = raw_def.duplicate(true)
	out["title"] = _replace_toks(str(out.get("title", "")), tokens)
	out["description"] = _replace_toks(str(out.get("description", "")), tokens)
	var out_choices: Array = []
	for ch_v: Variant in (out.get("choices", []) as Array):
		var ch: Dictionary = (ch_v as Dictionary).duplicate(true)
		ch["label"] = _replace_toks(str(ch.get("label", "")), tokens)
		ch["description"] = _replace_toks(str(ch.get("description", "")), tokens)
		out_choices.append(ch)
	out["choices"] = out_choices
	return out


static func _replace_toks(txt: String, tokens: Dictionary) -> String:
	var s: String = txt
	for k: String in tokens.keys():
		s = s.replace("{%s}" % k, str(tokens[k]))
	return s
