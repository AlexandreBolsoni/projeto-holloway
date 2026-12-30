class_name FreeModeNationalOps
extends RefCounted
## Operações Nacionais do Modo Livre (Espelho das Funcionalidades do Modo História):
## - Gabinete (4 pastas: Defesa, Economia, Saúde, Ciência) usando ministros do CatalogLoader.
## - País (Orçamento, Indústria Petrolífera Nacional 0-3, Mercado Global de Suprimentos).
## - Oficina Modular de Armamentos (Tanques, Aviões, Navios com validação matemática do WeaponDesigner).

const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")

const OIL_UPGRADE_COSTS: Array[float] = [45.0, 75.0, 115.0]
const OIL_UPGRADE_BONUS: Array[float] = [0.0, 3.0, 6.0, 10.0]


## Quanto cada recurso muda em um turno: o que os territórios produzem menos o que tropas e fábricas gastam.
## Território ocupado rende 65%.
static func compute_resource_change(state: RefCounted, country_id: String) -> Dictionary:
	var n: Dictionary = state.nations.get(country_id, {}) as Dictionary
	var ro: Dictionary = n.get("resource_output", {}) as Dictionary
	var divs: float = float(n.get("divisions", 5))
	var gain: Dictionary = {"ore": 0.0, "oil": 0.0, "food": 0.0}
	for tid: String in state.get_owned_territories(country_id):
		var t_ro: Dictionary = (state.nations.get(tid, {}) as Dictionary).get("resource_output", ro) as Dictionary
		var mult: float = 1.0 if tid == country_id else 0.65
		gain["ore"] += float(t_ro.get("ore", 8.0)) * mult
		gain["oil"] += float(t_ro.get("oil", 6.0)) * mult
		gain["food"] += float(t_ro.get("food", 10.0)) * mult
	if country_id == state.player_country_id and state.oil_industry_level > 0:
		gain["oil"] += OIL_UPGRADE_BONUS[clampi(state.oil_industry_level, 0, 3)]
	return {
		"ore": gain["ore"] - divs * 0.4 - float(n.get("industry", 50.0)) * 0.08,
		"oil": gain["oil"] - divs * 0.55,
		"food": gain["food"] - divs * 0.65
	}


static func preview_player_economy(state: RefCounted) -> Dictionary:
	if state == null or not state.nations.has(state.player_country_id):
		return {"gross_revenue": 0.0, "upkeep": 0.0, "overextension": 0.0, "net_treasury": 0.0, "research_points_gain": 0.0}
	var pid: String = state.player_country_id
	var n: Dictionary = state.nations[pid] as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var occupied_cnt: int = maxi(0, owned.size() - (1 if owned.has(pid) else 0))
	var ind: float = float(n.get("industry", 50.0))
	var hlt: float = float(n.get("health", 60.0))
	var app: float = float(n.get("approval", 60.0))
	var divs: int = int(n.get("divisions", 5))
	var spend_rate: float = clampf(float(state.budget.get("spending_rate", 1.0)), 0.7, 1.3)
	var gross_rev: float = (18.0 + ind * 0.95 + float(occupied_cnt) * 8.0) * (0.72 + app * 0.004)
	var overext: float = (5.0 * float(occupied_cnt) + 1.8 * float(occupied_cnt * occupied_cnt)) if occupied_cnt > 0 else 0.0
	var prod_cpt: float = 0.0
	for ord_v: Variant in state.production_queue:
		var ord: Dictionary = ord_v as Dictionary
		if not bool(ord.get("paused", false)):
			prod_cpt += float(ord.get("cost_per_turn", 0.0))
	var upkeep: float = (12.0 + float(divs) * 1.35 + hlt * 0.14) * spend_rate + overext + prod_cpt
	var net_tr: float = roundf((gross_rev - upkeep) * 10.0) / 10.0
	var rp_gain: float = roundf(float(state.budget.get("science", 25)) * 0.42 * spend_rate)
	return {
		"gross_revenue": roundf(gross_rev * 10.0) / 10.0,
		"upkeep": roundf(upkeep * 10.0) / 10.0,
		"overextension": roundf(overext * 10.0) / 10.0,
		"net_treasury": net_tr,
		"research_points_gain": rp_gain
	}


static func process_auto_recruit_safe(state: RefCounted) -> Array[String]:
	var notes: Array[String] = []
	if state == null or not state.nations.has(state.player_country_id):
		return notes
	var cfg: Dictionary = state.auto_recruit_config
	if not bool(cfg.get("enabled", false)):
		return notes
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations[pid] as Dictionary
	var cur_divs: int = int(pn.get("divisions", 0))
	var target_divs: int = clampi(int(cfg.get("target_divisions", 12)), 2, 60)
	if cur_divs >= target_divs:
		return notes
	var min_res: float = clampf(float(cfg.get("min_treasury_reserve", 40.0)), 20.0, 400.0)
	var treasury: float = float(pn.get("treasury", 0.0))
	var stk: Dictionary = pn.get("stockpile", {}) as Dictionary
	var ore: float = float(stk.get("ore", 0.0))
	var food: float = float(stk.get("food", 0.0))
	var prev: Dictionary = preview_player_economy(state)
	var net_cash: float = float(prev.get("net_treasury", 0.0))

	# Strict fiscal safety guard: NEVER recruit if treasury would drop below reserve or balance is negative!
	if treasury >= (min_res + 20.0) and ore >= 10.0 and food >= 12.0 and net_cash >= 2.0:
		var mob: Dictionary = TerritoryControlSystemScript.recruit_division(state, pid)
		if bool(mob.get("ok", false)):
			var new_d: int = int((state.nations[pid] as Dictionary).get("divisions", cur_divs + 1))
			var msg: String = "Auto-recrutamento formou +1 Divisão (%d/%d, caixa monetário protegido)." % [new_d, target_divs]
			notes.append(msg)
			state.push_event(msg)
			state.sync_views()
	return notes


static func process_auto_production_safe(state: RefCounted) -> Array[String]:
	var notes: Array[String] = []
	if state == null or state.auto_production_rules.is_empty():
		return notes
	state.sync_views()
	var pid: String = state.player_country_id
	for r_v: Variant in state.auto_production_rules:
		var rule: Dictionary = r_v as Dictionary
		if not bool(rule.get("enabled", false)):
			continue
		var bp_id: String = str(rule.get("blueprint_id", ""))
		var qty: int = clampi(int(rule.get("quantity", 1)), 1, 4)
		var target_bp: Dictionary = {}
		for bp_v: Variant in state.blueprints:
			var bp: Dictionary = bp_v as Dictionary
			if str(bp.get("id", "")) == bp_id and not bool(bp.get("archived", false)):
				target_bp = bp
				break
		if target_bp.is_empty():
			continue

		var queued_cnt: int = 0
		for ord_v: Variant in state.production_queue:
			if str((ord_v as Dictionary).get("blueprint_id", "")) == bp_id:
				queued_cnt += 1
		if queued_cnt >= 6:
			continue

		var stats: Dictionary = target_bp.get("stats", {}) as Dictionary
		var cost_info: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(stats)
		var unit_cpt: float = float(cost_info.get("cost_per_turn", 8.0))
		var started: int = 0
		for _k: int in range(qty):
			if queued_cnt + started >= 6:
				break
			var prev: Dictionary = preview_player_economy(state)
			var pn: Dictionary = state.nations[pid] as Dictionary
			var tr_now: float = float(pn.get("treasury", 0.0))
			var ore_now: float = float((pn.get("stockpile", {}) as Dictionary).get("ore", 0.0))
			if tr_now < 35.0 or ore_now < 8.0 or (float(prev.get("net_treasury", 0.0)) - unit_cpt) < 0.0:
				break
			var sr: Dictionary = WeaponDesignerScript.start_production(state, bp_id)
			if bool(sr.get("ok", false)):
				started += 1
				state.commit_nation_view()
		if started > 0:
			var m: String = "Auto-produção enfileirou +%dx %s (saldo fiscal seguro)." % [started, str(target_bp.get("name", "Projeto"))]
			notes.append(m)
			state.push_event(m)
	return notes


static func appoint_minister(state: RefCounted, catalog: RefCounted, ministry: String, minister_id: String) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado ou catálogo indisponível."}
	var m_def: Dictionary = catalog.get_minister_for_era(minister_id, 3)
	if m_def.is_empty():
		m_def = catalog.get_minister(minister_id)
	if m_def.is_empty():
		return {"ok": false, "message": "Ministro não encontrado no catálogo."}
	var slot: Dictionary = (state.player_cabinet.get(ministry, {}) as Dictionary).duplicate(true)
	if str(slot.get("minister_id", "")) == minister_id:
		return {"ok": false, "message": "%s já ocupa esta pasta." % str(m_def.get("name", minister_id))}
	state.player_cabinet[ministry] = {
		"minister_id": minister_id,
		"loyalty": float(m_def.get("loyalty", 72.0)),
		"engagement": float(m_def.get("engagement", 72.0))
	}
	var msg: String = "%s nomeado(a) para a pasta de %s." % [str(m_def.get("name", minister_id)), ministry.to_upper()]
	state.push_event(msg)
	return {"ok": true, "message": msg}


static func compute_cabinet_multipliers(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var out: Dictionary = {
		"defense_mult": 1.0,
		"economy_mult": 1.0,
		"health_mult": 1.0,
		"science_mult": 1.0,
		"complexity_reduction": 0
	}
	if state == null or catalog == null:
		return out
	var key_map: Dictionary = {
		"defense": "defense_mult",
		"economy": "economy_mult",
		"health": "health_mult",
		"science": "science_mult"
	}
	for m_key_v: Variant in key_map.keys():
		var m_key: String = str(m_key_v)
		var slot: Dictionary = state.player_cabinet.get(m_key, {}) as Dictionary
		var mid: String = str(slot.get("minister_id", ""))
		if mid.is_empty():
			continue
		var m_def: Dictionary = catalog.get_minister_for_era(mid, 3)
		if m_def.is_empty():
			m_def = catalog.get_minister(mid)
		var comp: float = float(m_def.get("competence", 70.0))
		var loy: float = float(slot.get("loyalty", float(m_def.get("loyalty", 70.0))))
		var eff: float = clampf(0.84 + (comp * 0.65 + loy * 0.35) / 260.0, 0.85, 1.32)
		out[str(key_map[m_key])] = roundf(eff * 100.0) / 100.0
		if m_key == "science" and comp >= 78.0:
			out["complexity_reduction"] = 1
	return out


static func set_budget(state: RefCounted, defense: int, industry: int, health: int, science: int, spending_rate: float = 1.0) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	var d: int = maxi(5, defense)
	var ind: int = maxi(5, industry)
	var h: int = maxi(5, health)
	var s: int = maxi(5, science)
	var total: int = d + ind + h + s
	if total <= 0:
		total = 100
	var nd: int = int(roundf(float(d) * 100.0 / float(total)))
	var ni: int = int(roundf(float(ind) * 100.0 / float(total)))
	var nh: int = int(roundf(float(h) * 100.0 / float(total)))
	var ns: int = 100 - nd - ni - nh
	state.budget = {
		"defense": nd,
		"industry": ni,
		"health": nh,
		"science": maxi(5, ns),
		"spending_rate": clampf(spending_rate, 0.7, 1.3)
	}
	return {"ok": true, "budget": state.budget.duplicate(true), "message": "Orçamento atualizado: Def %d%% · Ind %d%% · Saúde %d%% · Ciência %d%%." % [nd, ni, nh, maxi(5, ns)]}


static func invest_oil_industry(state: RefCounted) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	if state.oil_industry_level >= 3:
		return {"ok": false, "message": "Indústria Petrolífera Nacional já atingiu o Nível Máximo (3/3 · +10 PET/T)."}
	var cost: float = OIL_UPGRADE_COSTS[state.oil_industry_level]
	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	if float(pn.get("treasury", 0.0)) < cost:
		return {"ok": false, "message": "Caixa insuficiente para expandir refinarias (requer $ %.0fM)." % cost}
	pn["treasury"] = roundf((float(pn["treasury"]) - cost) * 10.0) / 10.0
	state.nations[pid] = pn
	state.oil_industry_level += 1
	var bonus: float = OIL_UPGRADE_BONUS[state.oil_industry_level]
	var msg: String = "Indústria Petrolífera elevada ao Nível %d/3 (+%.0f PET permanentes por turno)!" % [state.oil_industry_level, bonus]
	state.push_event(msg)
	return {"ok": true, "level": state.oil_industry_level, "message": msg}


static func buy_market_lot(state: RefCounted, resource_key: String, seller_id: String = "") -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var price: float = 22.0 if resource_key == "oil" else (18.0 if resource_key == "ore" else 16.0)
	var qty: float = 12.0
	if float(pn.get("treasury", 0.0)) < price:
		return {"ok": false, "message": "Caixa insuficiente no Mercado Global (requer $ %.0fM)." % price}
	pn["treasury"] = roundf((float(pn["treasury"]) - price) * 10.0) / 10.0
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
	stk[resource_key] = roundf((float(stk.get(resource_key, 0.0)) + qty) * 10.0) / 10.0
	pn["stockpile"] = stk
	state.nations[pid] = pn
	if not seller_id.is_empty() and state.nations.has(seller_id):
		var sn: Dictionary = (state.nations[seller_id] as Dictionary).duplicate(true)
		sn["treasury"] = roundf((float(sn.get("treasury", 0.0)) + price * 0.8) * 10.0) / 10.0
		state.nations[seller_id] = sn
		state.shift_tension(pid, seller_id, -2.0)
	var r_lbl: String = "Petróleo" if resource_key == "oil" else ("Minério" if resource_key == "ore" else "Alimentos")
	var msg: String = "Lote comercial adquirido: +%.0f %s por $ %.0fM." % [qty, r_lbl, price]
	return {"ok": true, "message": msg}


static func unlock_part(state: RefCounted, catalog: RefCounted, part_id: String) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado ou catálogo indisponível."}
	if state.unlocked_parts.has(part_id):
		return {"ok": false, "message": "Componente já desbloqueado na Oficina."}
	var part: Dictionary = catalog.get_part(part_id)
	if part.is_empty():
		return {"ok": false, "message": "Componente não encontrado."}
	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var rp_cost: float = float(part.get("research_cost", 15.0))
	if float(pn.get("research_points", 0.0)) < rp_cost:
		return {"ok": false, "message": "P&D insuficiente para pesquisar '%s' (requer %.0f P&D)." % [str(part.get("name", part_id)), rp_cost]}
	pn["research_points"] = roundf((float(pn["research_points"]) - rp_cost) * 10.0) / 10.0
	state.nations[pid] = pn
	state.unlocked_parts.append(part_id)
	var msg: String = "Peça desbloqueada na Oficina: %s (−%.0f P&D)." % [str(part.get("name", part_id)), rp_cost]
	return {"ok": true, "message": msg}


static func ensure_starter_parts_unlocked(state: RefCounted, catalog: RefCounted) -> void:
	if state == null or catalog == null:
		return
	for p_v: Variant in catalog.all_parts:
		var p: Dictionary = p_v as Dictionary
		if float(p.get("research_cost", 1.0)) <= 0.0:
			var pid_str: String = str(p.get("id", ""))
			if not pid_str.is_empty() and not state.unlocked_parts.has(pid_str):
				state.unlocked_parts.append(pid_str)


static func evaluate_design(
	state: RefCounted,
	catalog: RefCounted,
	vehicle_type: String,
	slot_parts: Dictionary
) -> Dictionary:
	if state == null or catalog == null:
		return {"valid": false, "engineer_summary": "Estado ou catálogo indisponível.", "stats": {}}
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var ind: float = float(pn.get("industry", 55.0))
	var res: float = float(pn.get("research", 55.0))
	var coastal: bool = bool(pn.get("is_coastal", true))
	var mults: Dictionary = compute_cabinet_multipliers(state, catalog)
	var comp_red: int = int(mults.get("complexity_reduction", 0))

	var raw: Dictionary = {}
	if vehicle_type == "aircraft":
		raw = WeaponDesignerScript.evaluate_aircraft_design(
			str(slot_parts.get("airframe", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("avionics", "")),
			str(slot_parts.get("payload", "")),
			ind, res, catalog, comp_red
		)
	elif vehicle_type == "helicopter":
		raw = WeaponDesignerScript.evaluate_helicopter_design(
			str(slot_parts.get("fuselage", "")),
			str(slot_parts.get("rotor", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("mission", "")),
			ind, res, catalog, comp_red
		)
	elif vehicle_type == "ship":
		raw = WeaponDesignerScript.evaluate_ship_design(
			str(slot_parts.get("hull", "")),
			str(slot_parts.get("propulsion", "")),
			str(slot_parts.get("armor", "")),
			str(slot_parts.get("weapons", "")),
			ind, res, coastal, catalog, comp_red
		)
	else:
		raw = WeaponDesignerScript.evaluate_tank_design(
			str(slot_parts.get("chassis", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("armor", "")),
			str(slot_parts.get("armament", "")),
			ind, res, catalog, comp_red
		)

	var ops: Array = raw.get("opinions", []) as Array
	var summary: String = str(ops[0]) if not ops.is_empty() else "Projeto avaliado pela engenharia."
	return {
		"valid": bool(raw.get("can_build", false)),
		"engineer_summary": summary,
		"opinions": ops,
		"stats": raw.get("stats", {}) as Dictionary
	}


static func create_and_produce_blueprint(
	state: RefCounted,
	catalog: RefCounted,
	vehicle_type: String,
	bp_name: String,
	slot_parts: Dictionary
) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado ou catálogo indisponível."}
	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var report: Dictionary = evaluate_design(state, catalog, vehicle_type, slot_parts)
	if not bool(report.get("valid", false)):
		return {"ok": false, "report": report, "message": str(report.get("engineer_summary", "Projeto rejeitado pela engenharia."))}

	var stats: Dictionary = report.get("stats", {}) as Dictionary
	var prod_cost: float = maxf(18.0, float(stats.get("parts_cost", 28.0)) * 0.7)
	var ore_cost: float = maxf(6.0, float(stats.get("total_weight", 24.0)) * 0.25)
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
	if float(pn.get("treasury", 0.0)) < prod_cost:
		return {"ok": false, "report": report, "message": "Caixa insuficiente para iniciar lote (requer $ %.0fM)." % prod_cost}
	if float(stk.get("ore", 0.0)) < ore_cost:
		return {"ok": false, "report": report, "message": "Minério insuficiente para iniciar lote (requer %.0f MIN)." % ore_cost}

	pn["treasury"] = roundf((float(pn["treasury"]) - prod_cost) * 10.0) / 10.0
	stk["ore"] = roundf((float(stk.get("ore", 0.0)) - ore_cost) * 10.0) / 10.0
	pn["stockpile"] = stk
	state.nations[pid] = pn

	var bp_id: String = "fmbp_%d" % state.next_blueprint_seq
	state.next_blueprint_seq += 1
	var clean_name: String = bp_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Projeto %s #%d" % [vehicle_type.to_upper(), state.next_blueprint_seq - 1]
	var bp: Dictionary = {
		"id": bp_id,
		"name": clean_name,
		"vehicle_type": vehicle_type,
		"parts": slot_parts.duplicate(true),
		"combat_power": float(stats.get("combat_power", 40.0)),
		"production_cost": prod_cost,
		"ore_cost": ore_cost
	}
	state.blueprints.append(bp)

	var ord_id: String = "fmord_%d" % state.next_order_seq
	state.next_order_seq += 1
	state.production_queue.append({
		"id": ord_id,
		"blueprint_id": bp_id,
		"name": clean_name,
		"vehicle_type": vehicle_type,
		"turns_remaining": 2
	})
	var msg: String = "Aprovado pelos engenheiros! '%s' entrou na linha de produção (entrega em 2 turnos)." % clean_name
	state.push_event(msg)
	return {"ok": true, "blueprint": bp, "report": report, "message": msg}


static func process_production_queue_turn(state: RefCounted) -> Dictionary:
	var notes: Array[String] = []
	var completed_units: Array = []
	if state == null or state.production_queue.is_empty():
		return {"notes": notes, "completed_units": completed_units}
	var remaining: Array = []
	var pid: String = state.player_country_id
	var pn: Dictionary = (state.nations[pid] as Dictionary).duplicate(true)
	var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)

	for ord_v: Variant in state.production_queue:
		var ord: Dictionary = (ord_v as Dictionary).duplicate(true)
		if bool(ord.get("paused", false)):
			remaining.append(ord)
			continue
		var cpt: float = float(ord.get("cost_per_turn", 0.0))
		if cpt > 0.0:
			pn["treasury"] = roundf((float(pn.get("treasury", 0.0)) - cpt) * 10.0) / 10.0
			stk["ore"] = maxf(0.0, roundf((float(stk.get("ore", 0.0)) - 4.0) * 10.0) / 10.0)
		ord["turns_remaining"] = int(ord.get("turns_remaining", 1)) - 1
		if int(ord["turns_remaining"]) <= 0:
			var bp_id: String = str(ord.get("blueprint_id", ""))
			var vtype: String = str(ord.get("vehicle_type", "tank"))
			var bp_name: String = str(ord.get("blueprint_name", str(ord.get("name", "Modelo"))))
			var matched_bp: bool = false
			for bi: int in range(state.blueprints.size()):
				var bp: Dictionary = (state.blueprints[bi] as Dictionary).duplicate(true)
				if str(bp.get("id", "")) == bp_id:
					bp["units_in_service"] = int(bp.get("units_in_service", 0)) + 1
					vtype = str(bp.get("vehicle_type", vtype))
					bp_name = str(bp.get("name", bp_name))
					state.blueprints[bi] = bp
					matched_bp = true
					break
			if not matched_bp:
				state.arsenal[vtype] = int(state.arsenal.get(vtype, 0)) + 1
			completed_units.append({"name": bp_name, "vehicle_type": vtype, "status": "delivered"})
			var done_msg: String = "OFICINA: Nova unidade '%s' (%s) entregue às Forças Armadas!" % [bp_name, vtype.to_upper()]
			notes.append(done_msg)
			state.push_event(done_msg)
		else:
			remaining.append(ord)

	pn["stockpile"] = stk
	state.nations[pid] = pn
	state.production_queue = remaining
	state.sync_views()
	return {"notes": notes, "completed_units": completed_units}
