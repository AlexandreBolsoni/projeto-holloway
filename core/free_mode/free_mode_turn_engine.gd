class_name FreeModeTurnEngine
extends RefCounted
## Motor de Turnos Determinístico do MODO LIVRE (Sandbox 36 Nações):
## Ordem fixa:
## 1. Coleta de recursos/receita das 36 nações + manutenção imperial (overextension) + bônus de Gabinete.
## 2. Benefícios e contagem regressiva de Tratados Vinculantes.
## 3. Utility AI autônoma para todas as 35 nações não-jogáveis.
## 4. Resolução de guerras territoriais ativas e atualização dinâmica de owner_id.
## 5. 10 Grandes Reviravoltas do Modo Livre + avaliação dos 8 Finais do Modo Livre + Autosave independente.

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")
const FreeModeAIBrainScript = preload("res://core/free_mode/free_mode_ai_brain.gd")
const FreeModeNationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const FreeModeEventSystemScript = preload("res://core/free_mode/free_mode_event_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const FreeModeEndingEngineScript = preload("res://core/free_mode/free_mode_ending_engine.gd")
const ImperialOverstretchSystemScript = preload("res://core/free_mode/imperial_overstretch_system.gd")
const FreeModeTwistsSystemScript = preload("res://core/free_mode/free_mode_twists_system.gd")
const FreeModeEndingsScript = preload("res://core/free_mode/free_mode_endings.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")


static func advance_turn(
	state: RefCounted,
	autosave_enabled: bool = true,
	autosave_path: String = FreeModeStateScript.DEFAULT_SAVE_PATH
) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado do Modo Livre inválido."}

	var rng: RefCounted = SeededRngScript.new(state.rng_state)
	var processed_turn: int = state.turn
	var processed_date: String = state.get_date_label()

	# 1. Economy & Resource Collection for all nations (scaling by owned territories + Oil Industry!)
	var player_eco: Dictionary = _process_all_nations_economy(state)
	var prod_res: Dictionary = FreeModeNationalOpsScript.process_production_queue_turn(state)
	var prod_notes: Array[String] = prod_res.get("notes", []) as Array[String]
	var completed_units: Array = prod_res.get("completed_units", []) as Array

	# 1B. Fiscal-Safe Automation (Auto-Recruit Divisions & Auto-Production Blueprints!)
	var auto_notes: Array[String] = FreeModeNationalOpsScript.process_auto_recruit_safe(state)
	for ap_m: String in FreeModeNationalOpsScript.process_auto_production_safe(state):
		auto_notes.append(ap_m)

	# 2. Binding Treaties delivery & expiration + Military Access corridor countdown/revocation grace
	var treaty_notes: Array[String] = TreatySystemScript.process_turn_benefits(state)
	for ma_note: String in MilitaryAccessSystemScript.process_turn_access_updates(state):
		treaty_notes.append(ma_note)
	for pn_txt: String in prod_notes:
		treaty_notes.append(pn_txt)
	for an_txt: String in auto_notes:
		treaty_notes.append(an_txt)

	# 3. Autonomous Utility AI for all non-player nations
	TreatySystemScript.expire_old_proposals(state)
	var ai_summary: Dictionary = FreeModeAIBrainScript.process_all_ai_turn(state, rng)

	# 4. Resolve active territorial wars & ownership transfers
	var war_reports: Array = TerritoryControlSystemScript.resolve_all_wars_turn(state, rng)

	# 4B. Imperial Overstretch + Coordinated Rebellions (Domino) + Global Containment Coalition!
	var overstretch_res: Dictionary = ImperialOverstretchSystemScript.process_overstretch_turn(state, rng)

	# 5. 10 Grandes Reviravoltas -> Parametric Storylets (24 arcs) -> Contemporary Event
	var twist_ev: Dictionary = FreeModeTwistsSystemScript.try_trigger_twist(state, rng)
	var twist_msg: String = ("GRANDE REVIRAVOLTA · %s" % str(twist_ev.get("title", ""))) if not twist_ev.is_empty() else ""
	var triggered_ev: Dictionary = twist_ev
	if triggered_ev.is_empty():
		triggered_ev = FreeModeStoryEngineScript.try_trigger_storylet(state, rng, false)
	if triggered_ev.is_empty():
		triggered_ev = FreeModeEventSystemScript.try_trigger_event(state, rng, false)

	# 6. Advance calendar (quarterly, infinite sandbox!)
	state.rng_state = rng.state
	state.turn += 1
	state.current_week = 1
	state.quarter += 1
	if state.quarter > 4:
		state.quarter = 1
		state.year += 1

	# 7. Evaluate the 8 Canonical Free Mode Endings + Sync Story-Mode compatible views!
	var ending_res: Dictionary = evaluate_free_mode_endings(state)
	state.sync_views()

	# 8. Build rich TurnReportModal-compatible summary report!
	var bloc_actions: Array[String] = []
	for tn: String in treaty_notes:
		bloc_actions.append(tn)
	if int(ai_summary.get("treaties_signed", 0)) > 0:
		bloc_actions.append("Diplomacia global: %d novo(s) tratado(s) assinado(s) entre potências." % int(ai_summary["treaties_signed"]))
	if int(ai_summary.get("proposals_to_player", 0)) > 0:
		bloc_actions.append("Chancelarias estrangeiras enviaram %d nova(s) proposta(s) diplomática(s)." % int(ai_summary["proposals_to_player"]))
	if not twist_msg.is_empty():
		bloc_actions.append(twist_msg)
	for ow_v: Variant in (overstretch_res.get("warnings", []) as Array):
		bloc_actions.append(str(ow_v))
	for reb_v: Variant in (overstretch_res.get("rebellions", []) as Array):
		bloc_actions.append(str(reb_v))
	if not triggered_ev.is_empty() and twist_ev.is_empty():
		bloc_actions.append("Novo evento contemporâneo: %s." % str(triggered_ev.get("title", "")))

	var formatted_combats: Array = []
	for wr_v: Variant in war_reports:
		var wr: Dictionary = wr_v as Dictionary
		var tid_w: String = str(wr.get("territory_id", ""))
		var out_w: String = str(wr.get("outcome", ""))
		formatted_combats.append({
			"front_name": state.get_nation_name(tid_w),
			"outcome": "CONQUISTADO por %s" % state.get_nation_name(str(wr.get("new_owner", ""))) if out_w == "captured" else "DEFESA MANTIDA",
			"progress": 100.0 if out_w == "captured" else -100.0
		})

	var modal_report: Dictionary = {
		"turn": processed_turn,
		"date_label": processed_date,
		"economy": {
			"gross_revenue": float(player_eco.get("gross_revenue", 0.0)),
			"upkeep": float(player_eco.get("upkeep", 0.0)),
			"overextension_cost": float(player_eco.get("overextension", 0.0)),
			"net_treasury": float(player_eco.get("net_treasury", 0.0)),
			"delta_health": float(player_eco.get("delta_health", 0.0)),
			"delta_sanitation": 0.0,
			"delta_industry": float(player_eco.get("delta_industry", 0.0)),
			"delta_research": 0.0,
			"research_points_gain": float(player_eco.get("research_points_gain", 0.0))
		},
		"completed_tanks": completed_units,
		"bloc_ai": {
			"actions": bloc_actions,
			"global_tension": state.global_tension
		},
		"combat_reports": formatted_combats,
		"crises": {}
	}
	state.last_turn_report = modal_report

	var save_res: Dictionary = {"ok": true, "skipped": true}
	if autosave_enabled:
		save_res = FreeModeStateScript.save_game(state, autosave_path)

	return {
		"ok": true,
		"turn": processed_turn,
		"date_label": processed_date,
		"next_date_label": state.get_date_label(),
		"player_economy": player_eco,
		"treaty_notes": treaty_notes,
		"auto_notes": auto_notes,
		"completed_units": completed_units,
		"ai_summary": ai_summary,
		"war_reports": war_reports,
		"overstretch": overstretch_res,
		"twist_message": twist_msg,
		"triggered_event": triggered_ev,
		"ending": ending_res,
		"report": modal_report,
		"autosave": save_res
	}


static func _process_all_nations_economy(state: RefCounted) -> Dictionary:
	var player_summary: Dictionary = {}
	for cid_v: Variant in state.nations.keys():
		var cid: String = str(cid_v)
		var n: Dictionary = (state.nations[cid] as Dictionary).duplicate(true)
		if bool(n.get("is_eliminated", false)):
			continue
		var owned: Array[String] = state.get_owned_territories(cid)
		if owned.is_empty():
			n["is_eliminated"] = true
			state.nations[cid] = n
			continue

		var ind: float = float(n.get("industry", 50.0))
		var hlt: float = float(n.get("health", 60.0))
		var app: float = float(n.get("approval", 60.0))
		var divs: int = int(n.get("divisions", 5))
		var stk: Dictionary = (n.get("stockpile", {}) as Dictionary).duplicate(true)

		var change: Dictionary = FreeModeNationalOpsScript.compute_resource_change(state, cid)
		var occupied_cnt: int = 0
		for tid: String in owned:
			if tid != cid:
				occupied_cnt += 1

		stk["ore"] = maxf(0.0, roundf((float(stk.get("ore", 0.0)) + float(change["ore"])) * 10.0) / 10.0)
		stk["oil"] = maxf(0.0, roundf((float(stk.get("oil", 0.0)) + float(change["oil"])) * 10.0) / 10.0)
		stk["food"] = maxf(0.0, roundf((float(stk.get("food", 0.0)) + float(change["food"])) * 10.0) / 10.0)
		n["stockpile"] = stk

		var gross_rev: float = (18.0 + ind * 0.95 + float(occupied_cnt) * 8.0) * (0.72 + app * 0.004)
		var overext: float = (5.0 * float(occupied_cnt) + 1.8 * float(occupied_cnt * occupied_cnt)) if occupied_cnt > 0 else 0.0
		var upkeep: float = 12.0 + float(divs) * 1.35 + hlt * 0.14 + overext
		var net_tr: float = roundf((gross_rev - upkeep) * 10.0) / 10.0
		n["treasury"] = roundf((float(n.get("treasury", 0.0)) + net_tr) * 10.0) / 10.0

		if cid == state.player_country_id:
			var b_sci: float = float(state.budget.get("science", 25))
			var b_ind: float = float(state.budget.get("industry", 25))
			var b_hlt: float = float(state.budget.get("health", 25))
			var rp_gain: float = roundf(b_sci * 0.42)
			var d_ind: float = roundf(((b_ind - 22.0) * 0.05) * 10.0) / 10.0
			var d_hlt: float = roundf(((b_hlt - 22.0) * 0.05) * 10.0) / 10.0
			n["research_points"] = float(n.get("research_points", 0.0)) + rp_gain
			n["industry"] = clampf(roundf((ind + d_ind) * 10.0) / 10.0, 5.0, 100.0)
			n["health"] = clampf(roundf((hlt + d_hlt) * 10.0) / 10.0, 5.0, 100.0)
			player_summary = {
				"gross_revenue": roundf(gross_rev * 10.0) / 10.0,
				"upkeep": roundf(upkeep * 10.0) / 10.0,
				"overextension": roundf(overext * 10.0) / 10.0,
				"net_treasury": net_tr,
				"delta_industry": d_ind,
				"delta_health": d_hlt,
				"research_points_gain": rp_gain,
				"territories_owned": owned.size()
			}
		# v1.7.2 F1: Efetivos, recuperação de feridos, fila de treino e paridade IA pay-as-you-step
		if n.has("force_structure"):
			var has_war_n: bool = false
			var has_def_war_n: bool = false
			for aw_v: Variant in state.active_wars:
				var aw: Dictionary = aw_v as Dictionary
				if str(aw.get("status", "")) == "active":
					if str(aw.get("attacker_id", "")) == cid or str(aw.get("defender_id", "")) == cid:
						has_war_n = true
					if str(aw.get("defender_id", "")) == cid:
						has_def_war_n = true
			var has_sup: bool = float(stk.get("food", 0.0)) > 0.0
			MilitaryOobSystemScript.process_personnel_turn(n, cid, hlt, float(n.get("sanitation", 60.0)), has_sup, not has_war_n)
			MilitaryOobSystemScript.sync_land_assignments_from_free_mode(n, cid, state.territories, state.active_wars)
			MilitaryOobSystemScript.assign_air_naval_support(n, cid, state.active_wars, state.nations)
			if cid == state.player_country_id:
				MilitaryOobSystemScript.rebalance_equipment_allocations(n, state.blueprints, 3, state.territories, state.active_wars, state.bilateral_tension, cid)
			else:
				MilitaryOobSystemScript.process_ai_equipment_turn(n, has_def_war_n)
		state.nations[cid] = n

	return player_summary


static func _evaluate_free_mode_twists(state: RefCounted, rng: RefCounted) -> String:
	var pid: String = state.player_country_id
	var owned: Array[String] = state.get_owned_territories(pid)
	var share: float = float(owned.size()) / maxf(1.0, float(state.territories.size()))

	# Twist #10: O Último Bastião (>= 85% do mapa)
	if share >= 0.85 and not state.triggered_twists.has("twist_last_bastion"):
		state.triggered_twists.append("twist_last_bastion")
		for cid_v: Variant in state.nations.keys():
			var cid: String = str(cid_v)
			if cid != pid and not bool((state.nations[cid] as Dictionary).get("is_eliminated", false)):
				state.set_tension(cid, pid, 95.0)
		var m10: String = "REVIRAVOLTA · O ÚLTIMO BASTIÃO: As últimas nações livres do globo uniram-se em frente final contra sua hegemonia!"
		state.push_event(m10)
		return m10

	# Twist #3: A Primavera das Províncias (>= 4 territórios ocupados)
	if owned.size() >= 5 and not state.triggered_twists.has("twist_provinces_spring") and rng.chance(0.30):
		state.triggered_twists.append("twist_provinces_spring")
		var occ_hit: int = 0
		for tid: String in owned:
			if tid != pid and occ_hit < 3:
				var td: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
				td["unrest"] = clampf(float(td.get("unrest", 0.0)) + 25.0, 0.0, 100.0)
				state.territories[tid] = td
				occ_hit += 1
		var m3: String = "REVIRAVOLTA · A PRIMAVERA DAS PROVÍNCIAS: Movimentos autonomistas agitam %d territórios ocupados — reforce guarnições!" % occ_hit
		state.push_event(m3)
		return m3

	# Twist #4: Cúpula da Paz em Genebra (turno 10+)
	if state.turn >= 10 and not state.triggered_twists.has("twist_geneva_summit") and rng.chance(0.22):
		state.triggered_twists.append("twist_geneva_summit")
		for k_v: Variant in state.bilateral_tension.keys():
			var k: String = str(k_v)
			state.bilateral_tension[k] = maxf(5.0, float(state.bilateral_tension[k]) - 6.0)
		var m4: String = "REVIRAVOLTA · CÚPULA DA PAZ EM GENEBRA: A Suíça convocou conferência global reduzindo tensões mundiais (-6)."
		state.push_event(m4)
		return m4

	return ""


static func evaluate_free_mode_endings(state: RefCounted) -> Dictionary:
	return FreeModeEndingsScript.evaluate_endings(state)
