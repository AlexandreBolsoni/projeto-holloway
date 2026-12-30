class_name ImperialOverstretchSystem
extends RefCounted
## Sistema de Sobrecarga Imperial, Rebeliões Coordenadas (Efeito Dominó) e Coalizão Global de Contenção:
## - Calcula pressão exponencial quando o jogador expande rapidamente sem Legitimidade ou guarnições.
## - Emite alerta justo com 2 turnos de antecedência (AGENTS.md) antes de rebeliões ou Coalizão Global.
## - Permite perder conquistas em cascata até cair do topo (viabilizando "O Império que Caiu").

const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const WarEligibilityServiceScript = preload("res://core/war_eligibility_service.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")


static func compute_overstretch_metrics(state: RefCounted) -> Dictionary:
	if state == null or not state.nations.has(state.player_country_id):
		return {
			"overstretch_index": 0.0,
			"occupied_count": 0,
			"territory_share": 0.0,
			"undergarrisoned_count": 0,
			"extra_upkeep": 0.0,
			"approval_drain": 0.0,
			"coalition_threat": false
		}

	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations[pid] as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var total_t: float = maxf(1.0, float(state.territories.size()))
	var share: float = float(owned.size()) / total_t
	state.peak_territory_share = maxf(state.peak_territory_share, share)

	var leg: float = float(pn.get("legitimacy", 72.0))
	var fear: float = float(pn.get("fear", 12.0))

	var occupied_count: int = 0
	var undergarrisoned_count: int = 0
	for tid: String in owned:
		if tid == pid:
			continue
		occupied_count += 1
		var td: Dictionary = state.territories.get(tid, {}) as Dictionary
		if int(td.get("garrison_divisions", 0)) < 2:
			undergarrisoned_count += 1

	var low_leg_factor: float = maxf(0.0, (65.0 - leg) / 65.0)
	var raw_idx: float = 0.0
	if occupied_count > 0:
		raw_idx = float(occupied_count) * 7.5 + float(occupied_count * occupied_count) * 1.15
		raw_idx *= (1.0 + low_leg_factor * 0.95)
		raw_idx += float(undergarrisoned_count) * 9.0
	var over_idx: float = clampf(roundf(raw_idx * 10.0) / 10.0, 0.0, 100.0)

	var extra_upkeep: float = 0.0
	if over_idx >= 35.0:
		var excess: float = (over_idx - 35.0) / 10.0
		extra_upkeep = roundf((excess * excess * 2.8) * 10.0) / 10.0

	var approval_drain: float = 0.0
	if over_idx >= 55.0:
		approval_drain = roundf(((over_idx - 50.0) * 0.14) * 10.0) / 10.0

	var coalition_threat: bool = (
		(occupied_count >= 5 and leg < 55.0)
		or (share >= 0.30 and fear >= 55.0)
		or (state.exposed_false_flags_count >= 3 and occupied_count >= 1)
		or share >= 0.50
	)

	return {
		"overstretch_index": over_idx,
		"occupied_count": occupied_count,
		"territory_share": share,
		"undergarrisoned_count": undergarrisoned_count,
		"extra_upkeep": extra_upkeep,
		"approval_drain": approval_drain,
		"coalition_threat": coalition_threat
	}


static func process_overstretch_turn(state: RefCounted, rng: RefCounted) -> Dictionary:
	var result: Dictionary = {
		"overstretch_index": 0.0,
		"extra_upkeep": 0.0,
		"approval_drain": 0.0,
		"warnings": [],
		"rebellions": [],
		"coalition_formed": false,
		"coalition_members": []
	}
	if state == null or not state.nations.has(state.player_country_id):
		return result

	var pid: String = state.player_country_id
	var m: Dictionary = compute_overstretch_metrics(state)
	var over_idx: float = float(m["overstretch_index"])
	var extra_upkeep: float = float(m["extra_upkeep"])
	var app_drain: float = float(m["approval_drain"])
	var coalition_threat: bool = bool(m["coalition_threat"])

	state.overstretch_index = over_idx
	result["overstretch_index"] = over_idx
	result["extra_upkeep"] = extra_upkeep
	result["approval_drain"] = app_drain

	var warnings: Array[String] = []
	var rebellions: Array[String] = []

	# 1. Apply fiscal/political pressure of imperial overstretch
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	if extra_upkeep > 0.0:
		pn["treasury"] = roundf((float(pn.get("treasury", 0.0)) - extra_upkeep) * 10.0) / 10.0
	if app_drain > 0.0:
		pn["approval"] = clampf(roundf((float(pn.get("approval", 60.0)) - app_drain) * 10.0) / 10.0, 0.0, 100.0)
	state.nations[pid] = pn

	# 2. Coordinated Rebellions & Domino Effect (strict 2-turn early warning before punishment!)
	var owned: Array[String] = state.get_owned_territories(pid)
	var occupied_ids: Array[String] = []
	for tid: String in owned:
		if tid != pid:
			occupied_ids.append(tid)

	if over_idx >= 55.0 and not occupied_ids.is_empty():
		if state.overstretch_warning_turns == 0:
			state.overstretch_warning_turns = 2
			var w_msg: String = "ALERTA (2 TURNOS) · SOBRECARGA IMPERIAL (%.0f/100): Agitação crescente em %d territórios ocupados. Reforce guarnições ou eleve Legitimidade!" % [over_idx, occupied_ids.size()]
			warnings.append(w_msg)
			state.push_event(w_msg)
		elif state.overstretch_warning_turns > 1:
			state.overstretch_warning_turns -= 1
			var w2_msg: String = "AVISO IMINENTE (1 TURNO) · SOBRECARGA IMPERIAL: Rebeliões coordenadas prestes a estourar em territórios mal guarnecidos!"
			warnings.append(w2_msg)
			state.push_event(w2_msg)
		else:
			# Warning elapsed -> escalate unrest and trigger domino rebellions on under-garrisoned provinces
			var newly_lost: int = 0
			for tid: String in occupied_ids:
				var td: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
				var gar: int = int(td.get("garrison_divisions", 0))
				var delta_u: float = 24.0 if gar <= 1 else (10.0 if gar == 2 else -4.0)
				var new_u: float = clampf(float(td.get("unrest", 0.0)) + delta_u, 0.0, 100.0)
				td["unrest"] = new_u
				if new_u >= 85.0 and gar <= 1 and newly_lost < 3:
					var orig_id: String = str(td.get("original_owner_id", tid))
					td["owner_id"] = orig_id
					td["garrison_divisions"] = 2
					td["unrest"] = 10.0
					state.territories[tid] = td
					if state.nations.has(orig_id):
						var orig_n: Dictionary = (state.nations[orig_id] as Dictionary).duplicate(true)
						orig_n["is_eliminated"] = false
						MilitaryOobSystemScript.change_land_divisions(orig_n, 0, 3)
						state.nations[orig_id] = orig_n
					newly_lost += 1
					var reb_msg: String = "REBELIÃO COORDENADA: %s proclamou independência e retomou o território sob sobrecarga imperial!" % str(td.get("name", tid))
					rebellions.append(reb_msg)
					state.push_event(reb_msg)
				else:
					state.territories[tid] = td
			# Domino ripple: every lost province inflames remaining occupied territories (+16 unrest)!
			if newly_lost > 0:
				for rem_tid: String in state.get_owned_territories(pid):
					if rem_tid != pid:
						var rtd: Dictionary = (state.territories[rem_tid] as Dictionary).duplicate(true)
						rtd["unrest"] = clampf(float(rtd.get("unrest", 0.0)) + float(newly_lost) * 16.0, 0.0, 100.0)
						state.territories[rem_tid] = rtd
	else:
		state.overstretch_warning_turns = 0
		# Calm unrest slowly when empire is stable
		for tid: String in occupied_ids:
			var td_c: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
			td_c["unrest"] = maxf(0.0, float(td_c.get("unrest", 0.0)) - 6.0)
			state.territories[tid] = td_c

	# 3. Global Containment Coalition (strict 2-turn early warning before coordinated wars!)
	if coalition_threat:
		if state.active_coalition_ids.is_empty():
			if state.coalition_warning_turns == 0:
				state.coalition_warning_turns = 2
				var cw1: String = "ALERTA (2 TURNOS) · COALIZÃO GLOBAL EM FORMAÇÃO: Potências livres articulam contenção contra a expansão de %s!" % state.get_nation_name(pid)
				warnings.append(cw1)
				state.push_event(cw1)
			elif state.coalition_warning_turns > 1:
				state.coalition_warning_turns -= 1
				var cw2: String = "AVISO IMINENTE (1 TURNO) · COALIZÃO GLOBAL: Ultimato diplomático emitido — contenha tensões ou enfrente ofensiva coordenada!"
				warnings.append(cw2)
				state.push_event(cw2)
			else:
				var members: Array[String] = _form_global_coalition(state, rng)
				if not members.is_empty():
					state.active_coalition_ids = members
					result["coalition_formed"] = true
					result["coalition_members"] = members
					var names: Array[String] = []
					for mid: String in members:
						names.append(state.get_nation_name(mid))
					var c_msg: String = "COALIZÃO GLOBAL DE CONTENÇÃO FORMADA: %s uniram forças em ofensiva coordenada contra %s!" % [
						", ".join(PackedStringArray(names)),
						state.get_nation_name(pid)
					]
					warnings.append(c_msg)
					state.push_event(c_msg)
		else:
			# Maintain coalition pressure if coalition is already active
			_keep_coalition_pressure(state, rng)
	else:
		state.coalition_warning_turns = 0
		if not state.active_coalition_ids.is_empty() and over_idx < 30.0:
			state.active_coalition_ids.clear()

	result["warnings"] = warnings
	result["rebellions"] = rebellions
	return result


static func _form_global_coalition(state: RefCounted, _rng: RefCounted) -> Array[String]:
	var pid: String = state.player_country_id
	var candidates: Array = []
	for cid_v: Variant in state.nations.keys():
		var cid: String = str(cid_v)
		if cid == pid:
			continue
		var nd: Dictionary = state.nations[cid] as Dictionary
		if bool(nd.get("is_eliminated", false)):
			continue
		if state.get_owned_territories(cid).is_empty():
			continue
		# Allies stay out unless player is an exposed Pact Breaker / False Flag culprit
		if TreatySystemScript.has_active_treaty(state, pid, cid, TreatySystemScript.TYPE_ALLIANCE) and state.exposed_false_flags_count < 3:
			continue
		var strength: float = float(int(nd.get("divisions", 4))) * 12.0 + float(nd.get("industry", 40.0)) + state.get_tension(cid, pid) * 0.5
		candidates.append({"id": cid, "score": strength})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var members: Array[String] = []
	var player_terrs: Array[String] = state.get_owned_territories(pid)
	for i: int in range(mini(4, candidates.size())):
		var mid: String = str((candidates[i] as Dictionary)["id"])
		members.append(mid)
		# Break non-alliance treaties under global containment emergency and jump tension to 92
		TreatySystemScript.cancel_all_treaties_between(state, mid, pid)
		state.set_tension(mid, pid, 92.0)
		if not player_terrs.is_empty():
			# Target player's reachable occupied provinces first, then reachable homeland!
			var target_tid: String = ""
			for pt: String in player_terrs:
				if pt != pid and bool(WarEligibilityServiceScript.can_start_war(state, mid, pt).get("allowed", false)):
					target_tid = pt
					break
			if target_tid.is_empty():
				for pt2: String in player_terrs:
					if bool(WarEligibilityServiceScript.can_start_war(state, mid, pt2).get("allowed", false)):
						target_tid = pt2
						break
			if not target_tid.is_empty():
				var mn: Dictionary = state.nations[mid] as Dictionary
				var send_divs: int = maxi(2, int(floori(float(int(mn.get("divisions", 4))) * 0.45)))
				TerritoryControlSystemScript.declare_territorial_war(state, mid, target_tid, false, send_divs)
	return members


static func _keep_coalition_pressure(state: RefCounted, _rng: RefCounted) -> void:
	var pid: String = state.player_country_id
	var alive: Array = []
	var player_terrs: Array[String] = state.get_owned_territories(pid)
	for m_v: Variant in state.active_coalition_ids:
		var mid: String = str(m_v)
		if not state.nations.has(mid) or bool((state.nations[mid] as Dictionary).get("is_eliminated", false)):
			continue
		alive.append(mid)
		state.set_tension(mid, pid, maxf(88.0, state.get_tension(mid, pid)))
		if not player_terrs.is_empty():
			var already_fighting: bool = false
			for w_v: Variant in state.active_wars:
				var w: Dictionary = w_v as Dictionary
				if str(w.get("status", "")) == "active" and str(w.get("attacker_id", "")) == mid and str(w.get("defender_id", "")) == pid:
					already_fighting = true
					break
			if not already_fighting:
				var target_tid: String = player_terrs[0]
				var mn: Dictionary = state.nations[mid] as Dictionary
				var send_divs: int = maxi(2, int(floori(float(int(mn.get("divisions", 4))) * 0.40)))
				TerritoryControlSystemScript.declare_territorial_war(state, mid, target_tid, false, send_divs)
	state.active_coalition_ids = alive
