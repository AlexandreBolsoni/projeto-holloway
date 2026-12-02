class_name FreeModeStoryEngine
extends RefCounted
## Motor Narrativo Paramétrico do MODO LIVRE (40 Nações Contemporâneas 2026+):
## - Carrega 24 arcos regionais e situacionais (data/free_mode_storylets.json).
## - Resolve dinamicamente TODAS as variáveis vivas ({country}, {region}, {archetype}, {rival},
##   {ally}, {neighbor}, {occupied_target}, {flagship_unit}) com fallback pt-BR seguro —
##   GARANTINDO que NENHUMA chave crua "{...}" jamais chegue à interface do jogador!

const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")

const STORYLETS_PATH: String = "res://data/free_mode_storylets.json"

const ARCHETYPE_NAMES: Dictionary = {
	"peacemaker": "Diplomacia Pacificadora",
	"opportunist": "Realpolitik Oportunista",
	"regional_protector": "Proteção Regional",
	"pragmatist": "Pragmatismo Mercantil"
}

static var _cached_storylets: Array = []


static func load_storylets_catalog() -> Array:
	if not _cached_storylets.is_empty():
		return _cached_storylets.duplicate(true)
	if not FileAccess.file_exists(STORYLETS_PATH):
		return []
	var f: FileAccess = FileAccess.open(STORYLETS_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var raw: Array = (parsed as Dictionary).get("storylets", []) as Array
	for item_v: Variant in raw:
		if typeof(item_v) == TYPE_DICTIONARY:
			_cached_storylets.append((item_v as Dictionary).duplicate(true))
	return _cached_storylets.duplicate(true)


## Constrói mapa completo de variáveis dinâmicas com fallback seguro pt-BR (ZERO chaves vazias!)
static func build_context_variables(state: RefCounted) -> Dictionary:
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var country_name: String = str(pn.get("name", pid.to_upper()))
	var region_id: String = str(pn.get("region", "americas"))
	var region_label: String = str(pn.get("region_label", "Cenário Global"))
	var arch_key: String = str(pn.get("archetype", "pragmatist"))
	var arch_label: String = str(ARCHETYPE_NAMES.get(arch_key, "Pragmatismo Soberano"))

	# 1. Rival: active nation with highest tension vs player
	var rival_id: String = ""
	var rival_t: float = -1.0
	# 2. Ally: active treaty partner, else lowest tension nation
	var ally_id: String = ""
	var best_ally_t: float = 999.0
	# 3. Neighbor: nation in neighbors list or same region
	var neighbor_id: String = ""
	var raw_neighbors: Array = pn.get("neighbors", []) as Array
	for nb_v: Variant in raw_neighbors:
		var nb_cid: String = str(nb_v)
		if nb_cid != pid and state.nations.has(nb_cid) and not bool((state.nations[nb_cid] as Dictionary).get("is_eliminated", false)):
			neighbor_id = nb_cid
			break

	for cid_v: Variant in state.nations.keys():
		var cid: String = str(cid_v)
		if cid == pid:
			continue
		var nd: Dictionary = state.nations[cid] as Dictionary
		if bool(nd.get("is_eliminated", false)):
			continue
		var t_val: float = state.get_tension(pid, cid)
		if t_val > rival_t:
			rival_t = t_val
			rival_id = cid
		if neighbor_id.is_empty() and str(nd.get("region", "")) == region_id:
			neighbor_id = cid
		var has_tr: bool = (
			TreatySystemScript.has_active_treaty(state, pid, cid, TreatySystemScript.TYPE_ALLIANCE)
			or TreatySystemScript.has_active_treaty(state, pid, cid, TreatySystemScript.TYPE_TRADE_RESOURCES)
			or TreatySystemScript.has_active_treaty(state, pid, cid, TreatySystemScript.TYPE_NON_AGGRESSION)
		)
		if has_tr:
			if ally_id.is_empty() or t_val < best_ally_t:
				ally_id = cid
				best_ally_t = t_val
		elif ally_id.is_empty() and t_val < best_ally_t:
			best_ally_t = t_val
			ally_id = cid

	# 4. Occupied target: any territory owned by player != player_country_id
	var occupied_id: String = ""
	for tid: String in state.get_owned_territories(pid):
		if tid != pid:
			occupied_id = tid
			break

	# 5. Flagship 3D unit: highest-combat player blueprint in service or designed, else clean pt-BR fallback
	var flagship_name: String = "a frota moderna nacional"
	var best_pwr: float = -1.0
	for bp_v: Variant in state.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var bp_n: String = str(bp.get("name", "")).strip_edges()
		if bp_n.is_empty():
			continue
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		var pwr: float = float(stats.get("combat_power", 10.0)) + float(int(bp.get("in_service", 0))) * 5.0
		if pwr > best_pwr:
			best_pwr = pwr
			flagship_name = bp_n

	return {
		"rival_id": rival_id,
		"ally_id": ally_id,
		"neighbor_id": neighbor_id,
		"occupied_id": occupied_id,
		"tokens": {
			"{country}": country_name,
			"{region}": region_label,
			"{archetype}": arch_label,
			"{rival}": state.get_nation_name(rival_id) if not rival_id.is_empty() else "potências rivais",
			"{ally}": state.get_nation_name(ally_id) if not ally_id.is_empty() else "parceiros comerciais",
			"{neighbor}": state.get_nation_name(neighbor_id) if not neighbor_id.is_empty() else "nações vizinhas",
			"{occupied_target}": state.get_nation_name(occupied_id) if not occupied_id.is_empty() else "os territórios integrados",
			"{flagship_unit}": flagship_name
		}
	}


static func resolve_text(raw_text: String, tokens: Dictionary) -> String:
	var out: String = raw_text
	for k: Variant in tokens.keys():
		out = out.replace(str(k), str(tokens[k]))
	# Final safety sanitizer: NEVER let any raw "{...}" token reach the player UI!
	var open_i: int = out.find("{")
	while open_i != -1:
		var close_i: int = out.find("}", open_i)
		if close_i == -1:
			break
		out = out.substr(0, open_i) + "setor estratégico" + out.substr(close_i + 1)
		open_i = out.find("{")
	return out


static func has_raw_placeholder(text: String) -> bool:
	var open_i: int = text.find("{")
	if open_i == -1:
		return false
	return text.find("}", open_i) != -1


static func try_trigger_storylet(state: RefCounted, rng: RefCounted, force: bool = false) -> Dictionary:
	if state == null or state.pending_free_event != null:
		return {}
	if not force and (state.turn < 2 or not rng.chance(0.45)):
		return {}

	var catalog_s: Array = load_storylets_catalog()
	if catalog_s.is_empty():
		return {}

	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var p_region: String = str(pn.get("region", "americas"))
	var p_coastal: bool = bool(pn.get("is_coastal", true))
	var owned: Array[String] = state.get_owned_territories(pid)
	var has_occ: bool = (owned.size() > 1 or (owned.size() == 1 and owned[0] != pid))
	var has_war: bool = false
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and (str(w.get("attacker_id", "")) == pid or str(w.get("defender_id", "")) == pid):
			has_war = true
			break
	var has_treaty: bool = false
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) == "active" and (str(tr.get("party_a", "")) == pid or str(tr.get("party_b", "")) == pid):
			has_treaty = true
			break

	var eligible: Array = []
	for s_v: Variant in catalog_s:
		var s: Dictionary = s_v as Dictionary
		var sid: String = str(s.get("id", ""))
		if state.seen_storylet_ids.has(sid):
			continue
		var s_reg: String = str(s.get("region", "all"))
		if s_reg != "all" and s_reg != p_region:
			continue
		if not force and state.turn < int(s.get("min_turn", 1)):
			continue
		if bool(s.get("requires_occupied", false)) and not has_occ:
			continue
		if bool(s.get("requires_war", false)) and not has_war:
			continue
		if bool(s.get("requires_treaty", false)) and not has_treaty:
			continue
		if bool(s.get("coastal_only", false)) and not p_coastal:
			continue
		eligible.append(s)

	if eligible.is_empty():
		return {}

	var picked: Dictionary = (eligible[rng.next_range_int(0, eligible.size() - 1)] as Dictionary).duplicate(true)
	var ctx: Dictionary = build_context_variables(state)
	var tokens: Dictionary = ctx["tokens"] as Dictionary
	var resolved: Dictionary = _materialize_storylet(picked, ctx, tokens)
	state.pending_free_event = resolved
	state.seen_storylet_ids.append(str(resolved.get("id", "")))
	return resolved


static func materialize_storylet_for_state(raw_storylet: Dictionary, state: RefCounted) -> Dictionary:
	var ctx: Dictionary = build_context_variables(state)
	return _materialize_storylet(raw_storylet.duplicate(true), ctx, ctx["tokens"] as Dictionary)


static func _materialize_storylet(raw: Dictionary, ctx: Dictionary, tokens: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["is_storylet"] = true
	out["title"] = resolve_text(str(raw.get("title", "")), tokens)
	out["body"] = resolve_text(str(raw.get("body", "")), tokens)
	out["ctx_rival_id"] = str(ctx.get("rival_id", ""))
	out["ctx_ally_id"] = str(ctx.get("ally_id", ""))
	out["ctx_neighbor_id"] = str(ctx.get("neighbor_id", ""))
	out["ctx_occupied_id"] = str(ctx.get("occupied_id", ""))

	var chs: Array = []
	for ch_v: Variant in (raw.get("choices", []) as Array):
		var ch: Dictionary = (ch_v as Dictionary).duplicate(true)
		ch["label"] = resolve_text(str(ch.get("label", "")), tokens)
		ch["story_tag"] = resolve_text(str(ch.get("story_tag", "")), tokens)
		chs.append(ch)
	out["choices"] = chs
	return out


static func resolve_storylet_choice(state: RefCounted, choice_id: String) -> Dictionary:
	if state == null or typeof(state.pending_free_event) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhum arco narrativo pendente."}
	var ev: Dictionary = state.pending_free_event as Dictionary
	var chosen: Dictionary = {}
	for ch_v: Variant in (ev.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Escolha inválida."}

	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
	var eff: Dictionary = chosen.get("effects", {}) as Dictionary

	pn["treasury"] = roundf((float(pn.get("treasury", 0.0)) + float(eff.get("treasury", 0.0))) * 10.0) / 10.0
	pn["legitimacy"] = clampf(float(pn.get("legitimacy", 72.0)) + float(eff.get("legitimacy", 0.0)), 0.0, 100.0)
	pn["fear"] = clampf(float(pn.get("fear", 12.0)) + float(eff.get("fear", 0.0)), 0.0, 100.0)
	pn["industry"] = clampf(float(pn.get("industry", 55.0)) + float(eff.get("industry", 0.0)), 5.0, 100.0)
	pn["health"] = clampf(float(pn.get("health", 60.0)) + float(eff.get("health", 0.0)), 5.0, 100.0)
	pn["research_points"] = maxf(0.0, float(pn.get("research_points", 0.0)) + float(eff.get("research_points", 0.0)))
	stk["ore"] = maxf(0.0, float(stk.get("ore", 0.0)) + float(eff.get("ore", 0.0)))
	stk["oil"] = maxf(0.0, float(stk.get("oil", 0.0)) + float(eff.get("oil", 0.0)))
	stk["food"] = maxf(0.0, float(stk.get("food", 0.0)) + float(eff.get("food", 0.0)))
	pn["stockpile"] = stk
	state.nations[pid] = pn

	var rival_id: String = str(ev.get("ctx_rival_id", ""))
	if not rival_id.is_empty() and absf(float(eff.get("rival_tension", 0.0))) > 0.01:
		state.set_tension(pid, rival_id, state.get_tension(pid, rival_id) + float(eff["rival_tension"]))
	var ally_id: String = str(ev.get("ctx_ally_id", ""))
	if not ally_id.is_empty() and absf(float(eff.get("ally_tension", 0.0))) > 0.01:
		state.set_tension(pid, ally_id, state.get_tension(pid, ally_id) + float(eff["ally_tension"]))
	var nb_id: String = str(ev.get("ctx_neighbor_id", ""))
	if not nb_id.is_empty() and absf(float(eff.get("neighbor_tension", 0.0))) > 0.01:
		state.set_tension(pid, nb_id, state.get_tension(pid, nb_id) + float(eff["neighbor_tension"]))
	var occ_id: String = str(ev.get("ctx_occupied_id", ""))
	if not occ_id.is_empty() and state.territories.has(occ_id) and float(eff.get("reduce_unrest", 0.0)) > 0.0:
		var td: Dictionary = (state.territories[occ_id] as Dictionary).duplicate(true)
		td["unrest"] = maxf(0.0, float(td.get("unrest", 0.0)) - float(eff["reduce_unrest"]))
		state.territories[occ_id] = td

	var tag_txt: String = str(chosen.get("story_tag", "")).strip_edges()
	if not tag_txt.is_empty() and not state.story_tags.has(tag_txt):
		state.story_tags.append(tag_txt)

	var msg: String = "Crônica (%s): %s" % [str(ev.get("title", "")), str(chosen.get("label", ""))]
	state.push_event(msg)
	state.pending_free_event = null
	state.sync_views()
	return {"ok": true, "message": msg}
