class_name FreeModeAIBrain
extends RefCounted
## Cérebro Autônomo (Utility AI) das 35 Nações IA no MODO LIVRE (docs/LORE_BIBLE.md):
## - Avalia 7 decisões pontuadas por ciclo para cada país não-jogável:
##   1. econ_rd (Economia/P&D/Guarnição)
##   2. propose_treaty (Propor Tratado ao Jogador ou outra IA)
##   3. mediate_peace (Mediar Paz / Reduzir Tensão)
##   4. instigate_friction (Instigar Atrito Regional)
##   5. declare_war (Declarar Guerra respeitando Tratados)
##   6. reclaim_or_seize (Contra-invadir território ocupado ou invadir território desguarnecido — inclusive do jogador!)
##   7. anti_hegemony_coalition (Conter qualquer potência hegemônica/temida)
## - 4 Personalidades Diplomáticas: peacemaker, opportunist, regional_protector, pragmatist.

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")
const TerritorialAccessSystemScript = preload("res://core/territorial_access_system.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const WarEligibilityServiceScript = preload("res://core/war_eligibility_service.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const MAX_DECISION_JITTER: float = 4.5

const DECISIONS: Array[String] = [
	"econ_rd",
	"propose_treaty",
	"mediate_peace",
	"instigate_friction",
	"declare_war",
	"reclaim_or_seize",
	"anti_hegemony_coalition"
]


static func _build_turn_snapshot(state: RefCounted) -> Dictionary:
	# Snapshot imutável (GEO-3 · Seção 3.5): todas as 39 nações IA avaliam intenções sobre o mesmo estado do turno!
	return {
		"turn": int(state.turn),
		"nations": (state.nations as Dictionary).duplicate(true),
		"territories": (state.territories as Dictionary).duplicate(true),
		"bilateral_tension": (state.bilateral_tension as Dictionary).duplicate(true),
		"active_wars": (state.active_wars as Array).duplicate(true)
	}


static func _country_sub_seed(base_state: int, cid: String, turn_idx: int) -> int:
	var h: int = 2166136261
	for i: int in range(cid.length()):
		h = int((h ^ cid.unicode_at(i)) * 16777619) & 0x7fffffff
	return maxi(1, (absi(base_state) ^ h ^ (turn_idx * 7919)) % 2147483647)


static func process_all_ai_turn(state: RefCounted, rng: RefCounted, custom_order: Array = []) -> Dictionary:
	var summary: Dictionary = {
		"actions_taken": 0,
		"treaties_signed": 0,
		"proposals_to_player": 0,
		"wars_opened": 0,
		"reclamations_launched": 0,
		"coalition_actions": 0,
		"corridors_requested": 0,
		"decisions_by_type": {},
		"decision_plans": {}
	}
	if state == null:
		return summary

	var nation_ids: Array = custom_order.duplicate() if not custom_order.is_empty() else state.nations.keys()
	if custom_order.is_empty():
		nation_ids.sort()

	# Fase 1: Manutenção de guarnições + captura do snapshot imutável do turno
	for cid_m: Variant in nation_ids:
		var cid_s: String = str(cid_m)
		if cid_s == state.player_country_id or not state.nations.has(cid_s):
			continue
		var nm: Dictionary = state.nations[cid_s] as Dictionary
		if bool(nm.get("is_eliminated", false)) or state.get_owned_territories(cid_s).is_empty():
			continue
		_maintain_ai_garrisons(state, cid_s)

	var snapshot: Dictionary = _build_turn_snapshot(state)
	var base_rng_state: int = int(rng.state) if rng != null else int(state.rng_state)

	# Fase 2: Avaliação SIMULTÂNEA sobre o snapshot imutável (zero viés de ordem alfabética!)
	var planned_actions: Dictionary = {}
	for cid_v: Variant in nation_ids:
		var cid: String = str(cid_v)
		if cid == state.player_country_id or not state.nations.has(cid):
			continue
		var n: Dictionary = (snapshot["nations"] as Dictionary).get(cid, {}) as Dictionary
		if bool(n.get("is_eliminated", false)) or state.get_owned_territories(cid).is_empty():
			continue
		var country_rng: RefCounted = SeededRngScript.new(_country_sub_seed(base_rng_state, cid, int(state.turn)))
		planned_actions[cid] = _evaluate_best_decision(state, cid, country_rng, snapshot)

	# Fase 3: Resolução em ordem estável determinística (sorted country_id)
	var exec_ids: Array = planned_actions.keys()
	exec_ids.sort()
	for cid_e_v: Variant in exec_ids:
		var cid: String = str(cid_e_v)
		var best: Dictionary = planned_actions[cid] as Dictionary
		var dec_id: String = str(best.get("decision", "econ_rd"))
		var country_rng_exec: RefCounted = SeededRngScript.new(_country_sub_seed(base_rng_state + 97, cid, int(state.turn)))
		var executed: Dictionary = _execute_decision(state, cid, best, country_rng_exec)

		summary["actions_taken"] = int(summary["actions_taken"]) + 1
		var dbt: Dictionary = summary["decisions_by_type"] as Dictionary
		dbt[dec_id] = int(dbt.get(dec_id, 0)) + 1
		summary["decisions_by_type"] = dbt
		(summary["decision_plans"] as Dictionary)[cid] = dec_id
		state.ai_decision_counts[dec_id] = int(state.ai_decision_counts.get(dec_id, 0)) + 1

		if bool(executed.get("treaty_signed", false)):
			summary["treaties_signed"] = int(summary["treaties_signed"]) + 1
		if bool(executed.get("proposal_sent", false)):
			summary["proposals_to_player"] = int(summary["proposals_to_player"]) + 1
		if bool(executed.get("war_opened", false)):
			summary["wars_opened"] = int(summary["wars_opened"]) + 1
		if bool(executed.get("reclamation", false)):
			summary["reclamations_launched"] = int(summary["reclamations_launched"]) + 1
		if bool(executed.get("coalition", false)):
			summary["coalition_actions"] = int(summary["coalition_actions"]) + 1
		if bool(executed.get("corridor_requested", false)):
			summary["corridors_requested"] = int(summary["corridors_requested"]) + 1

	# Avança rng principal de forma estável independentemente da ordem de entrada
	if rng != null:
		rng.next_int()

	return summary


static func _maintain_ai_garrisons(state: RefCounted, cid: String) -> void:
	var n: Dictionary = state.nations[cid] as Dictionary
	var free_d: int = state.get_unassigned_divisions(cid)
	var owned: Array[String] = state.get_owned_territories(cid)
	if owned.is_empty():
		return

	# Ensure at least 2 divisions guard capital and 1 division guards each conquered territory if available
	for tid: String in owned:
		if free_d <= 0:
			break
		var td: Dictionary = state.territories[tid] as Dictionary
		var desired: int = 3 if tid == cid else 2
		var cur_g: int = int(td.get("garrison_divisions", 0))
		if cur_g < desired:
			var add_d: int = mini(free_d, desired - cur_g)
			TerritoryControlSystemScript.set_territory_garrison(state, cid, tid, add_d)
			free_d -= add_d

	# Recruit extra division if wealthy and below target strength
	if float(n.get("treasury", 0.0)) >= 95.0 and int(n.get("divisions", 0)) < (7 + owned.size() * 2):
		TerritoryControlSystemScript.recruit_division(state, cid)


static func _snap_tension(snapshot: Dictionary, a: String, b: String) -> float:
	var pk: String = FreeModeStateScript.pair_key(a, b)
	return float((snapshot.get("bilateral_tension", {}) as Dictionary).get(pk, 12.0))


static func _evaluate_best_decision(state: RefCounted, cid: String, rng: RefCounted, snapshot: Dictionary = {}) -> Dictionary:
	var snap_nations: Dictionary = snapshot.get("nations", state.nations) as Dictionary
	var snap_terrs: Dictionary = snapshot.get("territories", state.territories) as Dictionary
	var snap_wars: Array = snapshot.get("active_wars", state.active_wars) as Array
	var n: Dictionary = snap_nations.get(cid, state.nations[cid]) as Dictionary
	var arch: String = str(n.get("archetype", "pragmatist"))
	var neighbors: Array = n.get("neighbors", []) as Array
	var my_divs: int = int(n.get("divisions", 6))
	var my_tr: float = float(n.get("treasury", 100.0))

	# Base utility scores (0..100) tailored by the 4 canonical personalities
	var scores: Dictionary = {
		"econ_rd": 44.0 + (12.0 if my_tr < 90.0 else 0.0) + (8.0 if arch == "pragmatist" else 0.0),
		"propose_treaty": 36.0 + (18.0 if arch == "peacemaker" else (14.0 if arch == "pragmatist" else 6.0)),
		"mediate_peace": 26.0 + (22.0 if arch == "peacemaker" else 4.0),
		"instigate_friction": 22.0 + (24.0 if arch == "opportunist" else (8.0 if arch == "regional_protector" else 0.0)),
		"declare_war": 14.0 + (16.0 if arch == "opportunist" else (10.0 if arch == "regional_protector" else -8.0)),
		"reclaim_or_seize": 16.0 + (18.0 if arch == "opportunist" or arch == "regional_protector" else 4.0),
		"anti_hegemony_coalition": 10.0
	}

	var best_treaty_target: String = ""
	var best_treaty_type: String = TreatySystemScript.TYPE_TRADE_RESOURCES
	var best_friction_target: String = ""
	var best_war_target_tid: String = ""
	var best_reclaim_tid: String = ""
	var best_coalition_target: String = ""
	var best_mediate_pair: Array = []

	# Scan neighbors & key global actors for targets
	var candidates: Array[String] = []
	for nb_v: Variant in neighbors:
		var nb: String = str(nb_v)
		if state.nations.has(nb) and nb != cid and not candidates.has(nb):
			candidates.append(nb)
	if not candidates.has(state.player_country_id) and state.player_country_id != cid:
		candidates.append(state.player_country_id)

	# 1. Check for hegemonic / feared / pact-breaker threat (Coalition!)
	var sorted_oids: Array = snap_nations.keys()
	sorted_oids.sort()
	for oid_v: Variant in sorted_oids:
		var oid: String = str(oid_v)
		if oid == cid:
			continue
		var on: Dictionary = snap_nations[oid] as Dictionary
		if bool(on.get("is_eliminated", false)):
			continue
		var owned_cnt: int = state.get_owned_territories(oid).size()
		var o_fear: float = float(on.get("fear", 10.0))
		var o_leg: float = float(on.get("legitimacy", 70.0))
		if owned_cnt >= 3 or o_fear >= 58.0 or o_leg <= 36.0:
			var threat_sc: float = 54.0 + float(owned_cnt) * 8.0 + (o_fear - 40.0) * 0.45
			if arch == "regional_protector" or arch == "peacemaker":
				threat_sc += 10.0
			if threat_sc > float(scores["anti_hegemony_coalition"]):
				scores["anti_hegemony_coalition"] = threat_sc
				best_coalition_target = oid

	# 2. Check for vulnerable / occupied / unguarded territories (Reclaim or Seize — estritamente elegíveis!)
	var best_reclaim_score: float = 0.0
	var sorted_tids: Array = snap_terrs.keys()
	sorted_tids.sort()
	for tid_v: Variant in sorted_tids:
		var tid: String = str(tid_v)
		var td: Dictionary = snap_terrs[tid] as Dictionary
		var owner_id: String = str(td.get("owner_id", ""))
		if owner_id == cid or owner_id.is_empty():
			continue
		var is_near: bool = candidates.has(tid) or candidates.has(owner_id)
		var is_occupied_foreign: bool = (str(td.get("original_owner_id", "")) != owner_id)
		var g_divs: int = int(td.get("garrison_divisions", 0))
		if not is_near and not is_occupied_foreign:
			continue
		# Elegibilidade única (GEO-2): remove alvos sem rota válida ou bloqueados por tratado!
		var elig_r: Dictionary = WarEligibilityServiceScript.can_start_war(state, cid, tid)
		if not bool(elig_r.get("allowed", false)):
			continue
		var tens: float = _snap_tension(snapshot, cid, owner_id)
		var vuln_sc: float = 0.0
		if g_divs == 0 and (tens >= 28.0 or is_occupied_foreign):
			vuln_sc = 64.0 + tens * 0.35 + (14.0 if is_occupied_foreign else 0.0)
		elif is_occupied_foreign and g_divs <= 2 and my_divs >= g_divs + 3:
			vuln_sc = 56.0 + tens * 0.30
		if arch == "peacemaker" and not is_occupied_foreign:
			vuln_sc -= 22.0
		if vuln_sc > best_reclaim_score and my_divs >= 4:
			best_reclaim_score = vuln_sc
			best_reclaim_tid = tid
	if best_reclaim_score > 0.0:
		scores["reclaim_or_seize"] = best_reclaim_score

	# 3. Check neighbors for Treaty, Friction, or War (filtrando alvos inalcançáveis!)
	var best_t_sc: float = 0.0
	var best_f_sc: float = 0.0
	var best_w_sc: float = 0.0
	var best_corridor_request: Dictionary = {}
	candidates.sort()
	for target_id: String in candidates:
		var tn: Dictionary = snap_nations.get(target_id, {}) as Dictionary
		if tn.is_empty() or bool(tn.get("is_eliminated", false)):
			continue
		var tens: float = _snap_tension(snapshot, cid, target_id)
		var t_leg: float = float(tn.get("legitimacy", 70.0))
		var t_breakers: int = int(tn.get("pact_breaker_count", 0))

		# Treaty utility
		var table_full: bool = target_id == state.player_country_id and not TreatySystemScript.can_queue_proposal(state, cid)
		if tens <= 42.0 and not table_full and not TreatySystemScript.has_active_treaty(state, cid, target_id):
			var tsc: float = float(scores["propose_treaty"]) + (30.0 - tens) * 0.45 + (t_leg - 50.0) * 0.25 - float(t_breakers) * 28.0
			if target_id == state.player_country_id and state.pending_ai_proposals.size() < 4:
				tsc += 10.0
			if tsc > best_t_sc:
				best_t_sc = tsc
				best_treaty_target = target_id
				best_treaty_type = TreatySystemScript.TYPE_ALLIANCE if (tens <= 16.0 and t_leg >= 65.0) else (TreatySystemScript.TYPE_TRADE_RESOURCES if arch == "pragmatist" else TreatySystemScript.TYPE_NON_AGGRESSION)

		# Friction utility
		if tens < 78.0 and not TreatySystemScript.has_active_treaty(state, cid, target_id):
			var fsc: float = float(scores["instigate_friction"]) + (tens * 0.45) + (float(tn.get("fear", 12.0)) * 0.20)
			if fsc > best_f_sc:
				best_f_sc = fsc
				best_friction_target = target_id

		# Direct War utility (WarEligibilityService garante rota real + ausência de tratado!)
		var elig_w: Dictionary = WarEligibilityServiceScript.can_start_war(state, cid, target_id)
		if bool(elig_w.get("allowed", false)) and tens >= 58.0 and my_divs >= 5:
			var def_g: int = int((snap_terrs.get(target_id, {}) as Dictionary).get("garrison_divisions", 3))
			var wsc: float = float(scores["declare_war"]) + (tens - 40.0) * 0.75 + float(my_divs - def_g) * 4.0
			if wsc > best_w_sc:
				best_w_sc = wsc
				best_war_target_tid = target_id
		elif bool(elig_w.get("blocked_by_geography", false)) and tens >= 62.0 and my_divs >= 6 and best_corridor_request.is_empty():
			var mg: Array = elig_w.get("missing_grantors", []) as Array
			if mg.size() == 1:
				best_corridor_request = {"grantor": str(mg[0]), "target": target_id}

	if best_t_sc > 0.0:
		scores["propose_treaty"] = best_t_sc
	else:
		scores["propose_treaty"] = 0.0
	if best_f_sc > 0.0:
		scores["instigate_friction"] = best_f_sc
	else:
		scores["instigate_friction"] = 0.0
	if best_w_sc > 0.0:
		scores["declare_war"] = best_w_sc
	else:
		scores["declare_war"] = 0.0

	# 4. Check for active wars to mediate (from immutable snapshot)
	for w_v: Variant in snap_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and str(w.get("attacker_id", "")) != cid and str(w.get("defender_id", "")) != cid:
			best_mediate_pair = [str(w["attacker_id"]), str(w["defender_id"])]
			scores["mediate_peace"] = float(scores["mediate_peace"]) + 28.0
			break

	# Pick top decision with calibrated low jitter (0..4.5) and deterministic tie-break
	var picked_dec: String = "econ_rd"
	var top_val: float = -999.0
	for dec: String in DECISIONS:
		var v: float = float(scores.get(dec, 0.0)) + rng.next_float() * MAX_DECISION_JITTER
		if v > top_val:
			top_val = v
			picked_dec = dec

	return {
		"decision": picked_dec,
		"treaty_target": best_treaty_target,
		"treaty_type": best_treaty_type,
		"friction_target": best_friction_target,
		"war_target_tid": best_war_target_tid,
		"reclaim_tid": best_reclaim_tid,
		"coalition_target": best_coalition_target,
		"mediate_pair": best_mediate_pair,
		"corridor_request": best_corridor_request
	}


static func _execute_decision(state: RefCounted, cid: String, plan: Dictionary, rng: RefCounted) -> Dictionary:
	var dec: String = str(plan.get("decision", "econ_rd"))
	var n: Dictionary = (state.nations[cid] as Dictionary).duplicate(true)

	match dec:
		"propose_treaty":
			var tgt: String = str(plan.get("treaty_target", ""))
			var ttype: String = str(plan.get("treaty_type", TreatySystemScript.TYPE_TRADE_RESOURCES))
			if tgt.is_empty():
				return _do_econ_rd(state, cid)
			if tgt == state.player_country_id:
				var prop: Dictionary = TreatySystemScript.queue_ai_proposal(
					state,
					cid,
					ttype,
					"%s propõe %s para fortalecer comércio e segurança mútua." % [state.get_nation_name(cid), str(TreatySystemScript.get_treaty_spec(ttype)["label"])]
				)
				if prop.is_empty():
					return _do_econ_rd(state, cid)
				return {"proposal_sent": true}
			var acc_p: float = TreatySystemScript.compute_acceptance_chance(state, cid, tgt, ttype)
			if rng.chance(acc_p):
				var s_res: Dictionary = TreatySystemScript.sign_treaty(state, cid, tgt, ttype, true)
				return {"treaty_signed": bool(s_res.get("ok", false))}
			return _do_econ_rd(state, cid)

		"mediate_peace":
			var mp: Array = plan.get("mediate_pair", []) as Array
			if mp.size() == 2:
				state.shift_tension(str(mp[0]), str(mp[1]), -10.0)
				n["legitimacy"] = clampf(float(n.get("legitimacy", 70.0)) + 2.0, 0.0, 100.0)
				state.nations[cid] = n
				return {"mediated": true}
			# Cool tension with most tense neighbor
			var nbs: Array = n.get("neighbors", []) as Array
			if not nbs.is_empty():
				var nb0: String = str(nbs[rng.next_range_int(0, nbs.size() - 1)])
				state.shift_tension(cid, nb0, -6.0)
				return {"mediated": true}
			return _do_econ_rd(state, cid)

		"instigate_friction":
			var ft: String = str(plan.get("friction_target", ""))
			if not ft.is_empty():
				var nt: float = state.shift_tension(cid, ft, 8.0 + roundf(rng.next_float() * 7.0))
				# Se tensão >= 82, só abre guerra se WarEligibilityService aprovar rota real + tratados!
				if nt >= 82.0 and bool(WarEligibilityServiceScript.can_start_war(state, cid, ft).get("allowed", false)):
					var wr: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, cid, ft, false)
					return {"war_opened": bool(wr.get("ok", false))}
				# Se bloqueada apenas por geografia, IA pode solicitar corredor ao aliado intermediário!
				var creq: Dictionary = plan.get("corridor_request", {}) as Dictionary
				if not creq.is_empty() and str(creq.get("grantor", "")) != state.player_country_id:
					var cr_res: Dictionary = MilitaryAccessSystemScript.request_military_access(
						state, str(creq["grantor"]), cid, str(creq["target"]),
						MilitaryAccessSystemScript.SCOPE_OFFENSIVE_STAGING, 20.0, 6, 8, false
					)
					return {"friction": true, "corridor_requested": true, "corridor_granted": bool(cr_res.get("ok", false))}
				return {"friction": true}
			return _do_econ_rd(state, cid)

		"declare_war":
			var wtid: String = str(plan.get("war_target_tid", ""))
			if not wtid.is_empty():
				var wr2: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, cid, wtid, false)
				return {"war_opened": bool(wr2.get("ok", false))}
			return _do_econ_rd(state, cid)

		"reclaim_or_seize":
			var rtid: String = str(plan.get("reclaim_tid", ""))
			if not rtid.is_empty():
				var rr: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, cid, rtid, false)
				return {"war_opened": bool(rr.get("ok", false)), "reclamation": bool(rr.get("ok", false))}
			return _do_econ_rd(state, cid)

		"anti_hegemony_coalition":
			var ctgt: String = str(plan.get("coalition_target", ""))
			if not ctgt.is_empty():
				state.shift_tension(cid, ctgt, 12.0)
				if float(n.get("treasury", 0.0)) >= 25.0:
					TerritoryControlSystemScript.recruit_division(state, cid)
				var owned_by_heg: Array[String] = state.get_owned_territories(ctgt)
				if not owned_by_heg.is_empty() and state.get_tension(cid, ctgt) >= 72.0:
					for h_tid: String in owned_by_heg:
						if bool(WarEligibilityServiceScript.can_start_war(state, cid, h_tid).get("allowed", false)):
							var cr: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, cid, h_tid, true)
							return {"coalition": true, "war_opened": bool(cr.get("ok", false))}
				return {"coalition": true}
			return _do_econ_rd(state, cid)

		_:
			return _do_econ_rd(state, cid)


static func _do_econ_rd(state: RefCounted, cid: String) -> Dictionary:
	var n: Dictionary = (state.nations[cid] as Dictionary).duplicate(true)
	n["industry"] = clampf(roundf((float(n.get("industry", 50.0)) + 1.1) * 10.0) / 10.0, 0.0, 100.0)
	n["research"] = clampf(roundf((float(n.get("research", 50.0)) + 1.0) * 10.0) / 10.0, 0.0, 100.0)
	n["research_points"] = float(n.get("research_points", 0.0)) + 6.0
	state.nations[cid] = n
	return {"econ_rd": true}
