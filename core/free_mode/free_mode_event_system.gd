class_name FreeModeEventSystem
extends RefCounted
## Eventos Aleatórios Contemporâneos Exclusivos do MODO LIVRE (2026+):
## - Totalmente coerentes com o cenário contemporâneo (semicondutores, comércio marítimo,
##   aviação civil, ciberdefesa, petróleo, mediação global — zero anacronismos da 2ª Guerra!).

const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const EVENTS_PATH: String = "res://data/free_mode_events.json"


static func load_events_catalog() -> Array:
	if not FileAccess.file_exists(EVENTS_PATH):
		return []
	var f: FileAccess = FileAccess.open(EVENTS_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var raw: Array = (parsed as Dictionary).get("events", []) as Array
	var out: Array = []
	for e_v: Variant in raw:
		if typeof(e_v) == TYPE_DICTIONARY:
			out.append((e_v as Dictionary).duplicate(true))
	return out


static func try_trigger_event(state: RefCounted, rng: RefCounted, force_trigger: bool = false) -> Dictionary:
	if state == null or typeof(state.pending_free_event) == TYPE_DICTIONARY:
		return {}
	if not force_trigger and (state.turn < 2 or not rng.chance(0.42)):
		return {}

	var pool: Array = load_events_catalog()
	if pool.is_empty():
		return {}

	var candidates: Array = []
	for e_v: Variant in pool:
		var ev: Dictionary = e_v as Dictionary
		if not state.recent_free_event_ids.has(str(ev.get("id", ""))):
			candidates.append(ev)
	if candidates.is_empty():
		state.recent_free_event_ids.clear()
		candidates = pool

	var pick_idx: int = rng.next_range_int(0, candidates.size() - 1)
	var chosen: Dictionary = (candidates[pick_idx] as Dictionary).duplicate(true)
	state.pending_free_event = chosen
	var eid: String = str(chosen.get("id", ""))
	state.recent_free_event_ids.append(eid)
	if state.recent_free_event_ids.size() > 6:
		state.recent_free_event_ids.remove_at(0)
	state.push_event("EVENTO: %s" % str(chosen.get("title", "")))
	return chosen


static func resolve_event(state: RefCounted, choice_id: String) -> Dictionary:
	if state == null or typeof(state.pending_free_event) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhum evento pendente no Modo Livre."}
	var ev: Dictionary = state.pending_free_event as Dictionary
	var chosen: Dictionary = {}
	for ch_v: Variant in (ev.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		if str(ch.get("id", "")) == choice_id:
			chosen = ch
			break
	if chosen.is_empty():
		return {"ok": false, "message": "Opção de evento inválida."}

	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
	var eff: Dictionary = chosen.get("effects", {}) as Dictionary

	if eff.has("treasury"):
		pn["treasury"] = roundf((float(pn.get("treasury", 0.0)) + float(eff["treasury"])) * 10.0) / 10.0
	if eff.has("research_points"):
		pn["research_points"] = maxf(0.0, float(pn.get("research_points", 0.0)) + float(eff["research_points"]))
	if eff.has("industry"):
		pn["industry"] = clampf(float(pn.get("industry", 50.0)) + float(eff["industry"]), 5.0, 100.0)
	if eff.has("health"):
		pn["health"] = clampf(float(pn.get("health", 60.0)) + float(eff["health"]), 5.0, 100.0)
	if eff.has("approval"):
		pn["approval"] = clampf(float(pn.get("approval", 60.0)) + float(eff["approval"]), 5.0, 100.0)
	if eff.has("legitimacy"):
		pn["legitimacy"] = clampf(float(pn.get("legitimacy", 70.0)) + float(eff["legitimacy"]), 0.0, 100.0)
	if eff.has("fear"):
		pn["fear"] = clampf(float(pn.get("fear", 12.0)) + float(eff["fear"]), 0.0, 100.0)
	if eff.has("divisions"):
		MilitaryOobSystemScript.change_land_divisions(pn, int(eff["divisions"]), 1)
	for rk: String in ["ore", "oil", "food"]:
		if eff.has(rk):
			stk[rk] = maxf(0.0, roundf((float(stk.get(rk, 0.0)) + float(eff[rk])) * 10.0) / 10.0)
	pn["stockpile"] = stk

	state.nations[pid] = pn
	state.pending_free_event = null
	state.sync_views()

	var msg: String = "%s — Decisão aplicada: %s." % [str(ev.get("title", "")), str(chosen.get("label", ""))]
	state.push_event(msg)
	return {"ok": true, "message": msg}
