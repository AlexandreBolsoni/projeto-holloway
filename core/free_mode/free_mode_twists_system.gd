class_name FreeModeTwistsSystem
extends RefCounted
## Motor das 10 Grandes Reviravoltas do MODO LIVRE (data/free_mode_twists.json):
## - Dispara organicamente por condições reais de estado (intriga, expansão, sobrecarga, alianças, 85% do mapa).
## - Resolve 100% das variáveis paramétricas sem deixar chaves cruas "{...}" (via FreeModeStoryEngine).
## - Zero emojis Unicode (usa exclusivamente ícones do IconRegistry).

const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")

const TWISTS_PATH: String = "res://data/free_mode_twists.json"

static var _cached_twists: Array = []


static func load_twists_catalog() -> Array:
	if not _cached_twists.is_empty():
		return _cached_twists.duplicate(true)
	if not FileAccess.file_exists(TWISTS_PATH):
		return []
	var f: FileAccess = FileAccess.open(TWISTS_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var raw: Array = (parsed as Dictionary).get("twists", []) as Array
	for item_v: Variant in raw:
		if typeof(item_v) == TYPE_DICTIONARY:
			_cached_twists.append((item_v as Dictionary).duplicate(true))
	return _cached_twists.duplicate(true)


static func check_trigger_rule(state: RefCounted, rule: String) -> bool:
	if state == null:
		return false
	var pid: String = state.player_country_id
	var owned: Array[String] = state.get_owned_territories(pid)
	var occupied_ids: Array[String] = []
	var max_unrest: float = 0.0
	for tid: String in owned:
		if tid != pid:
			occupied_ids.append(tid)
			var td: Dictionary = state.territories.get(tid, {}) as Dictionary
			max_unrest = maxf(max_unrest, float(td.get("unrest", 0.0)))
	var share: float = float(owned.size()) / maxf(1.0, float(state.territories.size()))

	match rule:
		"intrigue_exposed_or_instigated":
			return state.instigated_wars_count >= 1 or state.exposed_false_flags_count >= 1 or not state.intrigue_cooldowns.is_empty()
		"rivals_high_tension":
			var high_cnt: int = 0
			for cid_v: Variant in state.nations.keys():
				var cid: String = str(cid_v)
				if cid != pid and state.get_tension(pid, cid) >= 65.0:
					high_cnt += 1
			return high_cnt >= 2
		"occupied_ge_3":
			return occupied_ids.size() >= 3
		"turn_ge_10_tension":
			return state.turn >= 10
		"turn_ge_6_market":
			return state.turn >= 6
		"strong_ally_turn_8":
			if state.turn < 8:
				return false
			for tr_v: Variant in state.treaties:
				var tr: Dictionary = tr_v as Dictionary
				if str(tr.get("status", "")) == "active" and (str(tr.get("party_a", "")) == pid or str(tr.get("party_b", "")) == pid):
					return true
			return false
		"apogee_overstretch":
			return occupied_ids.size() >= 5 and state.overstretch_index >= 45.0
		"arms_sales_active":
			return state.arms_sales_wars_fed >= 2 or (state.turn >= 5 and state.active_wars.size() >= 2)
		"occupied_high_unrest":
			return not occupied_ids.is_empty() and max_unrest >= 50.0
		"share_ge_85":
			return share >= 0.85
		_:
			return false


static func materialize_twist_for_state(raw_twist: Dictionary, state: RefCounted) -> Dictionary:
	var ctx: Dictionary = FreeModeStoryEngineScript.build_context_variables(state)
	var tokens: Dictionary = ctx["tokens"] as Dictionary
	var out: Dictionary = raw_twist.duplicate(true)
	out["is_twist"] = true
	out["title"] = FreeModeStoryEngineScript.resolve_text(str(raw_twist.get("title", "")), tokens)
	out["body"] = FreeModeStoryEngineScript.resolve_text(str(raw_twist.get("body", "")), tokens)
	out["ctx_rival_id"] = str(ctx.get("rival_id", ""))
	out["ctx_ally_id"] = str(ctx.get("ally_id", ""))
	out["ctx_occupied_id"] = str(ctx.get("occupied_id", ""))

	var chs: Array = []
	for ch_v: Variant in (raw_twist.get("choices", []) as Array):
		var ch: Dictionary = (ch_v as Dictionary).duplicate(true)
		ch["label"] = FreeModeStoryEngineScript.resolve_text(str(ch.get("label", "")), tokens)
		ch["story_tag"] = FreeModeStoryEngineScript.resolve_text(str(ch.get("story_tag", "")), tokens)
		chs.append(ch)
	out["choices"] = chs
	return out


static func try_trigger_twist(state: RefCounted, rng: RefCounted, force_id: String = "") -> Dictionary:
	if state == null:
		return {}
	if force_id.is_empty() and state.pending_free_event != null:
		return {}
	var catalog_t: Array = load_twists_catalog()
	if catalog_t.is_empty():
		return {}

	var picked: Dictionary = {}
	if not force_id.is_empty():
		for tw_v: Variant in catalog_t:
			var tw: Dictionary = tw_v as Dictionary
			if str(tw.get("id", "")) == force_id:
				picked = tw
				break
	else:
		# Priority 1: Last Bastion (85%+ map) always triggers immediately when reached!
		for tw_v: Variant in catalog_t:
			var tw: Dictionary = tw_v as Dictionary
			var tid: String = str(tw.get("id", ""))
			if state.triggered_twists.has(tid):
				continue
			var rule: String = str(tw.get("trigger_rule", ""))
			if rule == "share_ge_85" and check_trigger_rule(state, rule):
				picked = tw
				break
		if picked.is_empty():
			var eligible: Array = []
			for tw_v2: Variant in catalog_t:
				var tw2: Dictionary = tw_v2 as Dictionary
				var tid2: String = str(tw2.get("id", ""))
				if state.triggered_twists.has(tid2):
					continue
				if check_trigger_rule(state, str(tw2.get("trigger_rule", ""))):
					eligible.append(tw2)
			if not eligible.is_empty() and rng.chance(0.55):
				picked = eligible[rng.next_range_int(0, eligible.size() - 1)] as Dictionary

	if picked.is_empty():
		return {}

	var mat: Dictionary = materialize_twist_for_state(picked, state)
	var tw_id: String = str(mat.get("id", ""))
	if not state.triggered_twists.has(tw_id):
		state.triggered_twists.append(tw_id)
	state.pending_free_event = mat
	var headline: String = "GRANDE REVIRAVOLTA · %s" % str(mat.get("title", "")).to_upper()
	state.push_event(headline)
	return mat


static func resolve_twist_choice(state: RefCounted, choice_id: String) -> Dictionary:
	if state == null or typeof(state.pending_free_event) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhuma reviravolta pendente."}
	var tw: Dictionary = state.pending_free_event as Dictionary
	var chosen: Dictionary = {}
	for ch_v: Variant in (tw.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção de reviravolta inválida."}

	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
	var eff: Dictionary = chosen.get("effects", {}) as Dictionary

	pn["treasury"] = roundf((float(pn.get("treasury", 0.0)) + float(eff.get("treasury", 0.0))) * 10.0) / 10.0
	pn["legitimacy"] = clampf(float(pn.get("legitimacy", 72.0)) + float(eff.get("legitimacy", 0.0)), 0.0, 100.0)
	pn["fear"] = clampf(float(pn.get("fear", 12.0)) + float(eff.get("fear", 0.0)), 0.0, 100.0)
	pn["approval"] = clampf(float(pn.get("approval", 62.0)) + float(eff.get("approval", 0.0)), 0.0, 100.0)
	pn["industry"] = clampf(float(pn.get("industry", 55.0)) + float(eff.get("industry", 0.0)), 5.0, 100.0)
	pn["research_points"] = maxf(0.0, float(pn.get("research_points", 0.0)) + float(eff.get("research_points", 0.0)))
	stk["ore"] = maxf(0.0, float(stk.get("ore", 0.0)) + float(eff.get("ore", 0.0)))
	stk["oil"] = maxf(0.0, float(stk.get("oil", 0.0)) + float(eff.get("oil", 0.0)))
	stk["food"] = maxf(0.0, float(stk.get("food", 0.0)) + float(eff.get("food", 0.0)))
	pn["stockpile"] = stk
	state.nations[pid] = pn

	if int(eff.get("arms_sales_delta", 0)) != 0:
		state.arms_sales_wars_fed = maxi(0, state.arms_sales_wars_fed + int(eff["arms_sales_delta"]))

	var rival_id: String = str(tw.get("ctx_rival_id", ""))
	if not rival_id.is_empty() and absf(float(eff.get("rival_tension", 0.0))) > 0.01:
		state.set_tension(pid, rival_id, state.get_tension(pid, rival_id) + float(eff["rival_tension"]))
	var ally_id: String = str(tw.get("ctx_ally_id", ""))
	if not ally_id.is_empty():
		if absf(float(eff.get("ally_tension", 0.0))) > 0.01:
			state.set_tension(pid, ally_id, state.get_tension(pid, ally_id) + float(eff["ally_tension"]))
		if bool(eff.get("cancel_ally_treaties", false)):
			TreatySystemScript.cancel_all_treaties_between(state, pid, ally_id)

	var glob_t: float = float(eff.get("global_tension_delta", 0.0))
	if absf(glob_t) > 0.01:
		for k_v: Variant in state.bilateral_tension.keys():
			var k: String = str(k_v)
			state.bilateral_tension[k] = clampf(float(state.bilateral_tension[k]) + glob_t, 5.0, 100.0)

	var glob_u: float = float(eff.get("global_unrest_delta", 0.0))
	if absf(glob_u) > 0.01:
		for tid: String in state.get_owned_territories(pid):
			if tid != pid:
				var td: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
				td["unrest"] = clampf(float(td.get("unrest", 0.0)) + glob_u, 0.0, 100.0)
				state.territories[tid] = td

	var occ_id: String = str(tw.get("ctx_occupied_id", ""))
	if not occ_id.is_empty() and state.territories.has(occ_id):
		var otd: Dictionary = (state.territories[occ_id] as Dictionary).duplicate(true)
		if bool(eff.get("release_occupied", false)) and occ_id != pid:
			var orig_o: String = str(otd.get("original_owner_id", occ_id))
			otd["owner_id"] = orig_o
			otd["unrest"] = 5.0
			otd["garrison_divisions"] = 2
			state.territories[occ_id] = otd
			if state.nations.has(orig_o):
				var on: Dictionary = (state.nations[orig_o] as Dictionary).duplicate(true)
				on["is_eliminated"] = false
				state.nations[orig_o] = on
		elif absf(float(eff.get("occupied_unrest_delta", 0.0))) > 0.01:
			otd["unrest"] = clampf(float(otd.get("unrest", 0.0)) + float(eff["occupied_unrest_delta"]), 0.0, 100.0)
			state.territories[occ_id] = otd

	if bool(eff.get("last_bastion_surge", false)):
		for cid_v: Variant in state.nations.keys():
			var cid: String = str(cid_v)
			if cid != pid and not bool((state.nations[cid] as Dictionary).get("is_eliminated", false)):
				state.set_tension(cid, pid, 95.0)

	var tag_txt: String = str(chosen.get("story_tag", "")).strip_edges()
	if not tag_txt.is_empty() and not state.story_tags.has(tag_txt):
		state.story_tags.append(tag_txt)

	var msg: String = "%s: %s" % [str(tw.get("title", "")), str(chosen.get("label", "")).get_slice(" (", 0)]
	state.push_event(msg)
	state.pending_free_event = null
	state.sync_views()
	return {"ok": true, "message": msg}
