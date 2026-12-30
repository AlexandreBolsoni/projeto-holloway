class_name ProductionPlanner
extends RefCounted
## Planejador Consolidado de Produção Global & Automação Segura (Oficina + Recrutamento):
## - Consolida custos simultâneos, estoques e filas ativas/pausadas de Tanques, Aviões e Navios.
## - Permite marcar até 4 projetos principais em produção automatizada (semanal ou por turno),
##   validando sempre o saldo positivo do Tesouro e estoques antes de enfileirar novas unidades.
## - Controla o Recrutamento Automático de Divisões com trava fiscal via EconomySystem.preview_turn().

const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")

const MAX_AUTO_PROJECTS: int = 4
const MAX_QUEUED_PER_BLUEPRINT: int = 6
const MIN_TREASURY_FLOOR: float = 25.0
const MOBILIZE_TREASURY_COST: float = 20.0


static func compute_global_summary(state: RefCounted) -> Dictionary:
	var service_by_type: Dictionary = {"tank": 0, "aircraft": 0, "helicopter": 0, "ship": 0, "total": 0}
	var queued_by_type: Dictionary = {"tank": 0, "aircraft": 0, "helicopter": 0, "ship": 0, "total": 0}
	var bp_type_by_id: Dictionary = {}
	var fleet_oil: float = 0.0
	var active_blueprints: int = 0
	var archived_blueprints: int = 0

	if state == null:
		return {
			"service_by_type": service_by_type,
			"queued_by_type": queued_by_type,
			"active_orders": 0,
			"paused_orders": 0,
			"cost_per_turn": 0.0,
			"remaining_treasury_total": 0.0,
			"ore_per_turn": 0.0,
			"fleet_oil_per_turn": 0.0,
			"fleet_upkeep_per_turn": 0.0,
			"auto_rules_enabled": 0,
			"active_blueprints": 0,
			"archived_blueprints": 0
		}

	for bp_v: Variant in state.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var bid: String = str(bp.get("id", ""))
		var vtype: String = str(bp.get("vehicle_type", "tank"))
		bp_type_by_id[bid] = vtype
		if bool(bp.get("archived", false)):
			archived_blueprints += 1
		else:
			active_blueprints += 1
		var u_cnt: int = int(bp.get("units_in_service", 0))
		service_by_type[vtype] = int(service_by_type.get(vtype, 0)) + u_cnt
		service_by_type["total"] = int(service_by_type["total"]) + u_cnt
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		fleet_oil += float(u_cnt) * float(stats.get("fuel_use", 2.0))

	var active_orders: int = 0
	var paused_orders: int = 0
	var cost_per_turn: float = 0.0
	var remaining_treasury_total: float = 0.0
	for ord_v: Variant in state.production_queue:
		var ord: Dictionary = ord_v as Dictionary
		var bid: String = str(ord.get("blueprint_id", ""))
		var vtype: String = str(ord.get("vehicle_type", bp_type_by_id.get(bid, "tank")))
		queued_by_type[vtype] = int(queued_by_type.get(vtype, 0)) + 1
		queued_by_type["total"] = int(queued_by_type["total"]) + 1
		var cpt: float = float(ord.get("cost_per_turn", 0.0))
		var t_rem: int = maxi(1, int(ord.get("turns_remaining", 1)))
		if bool(ord.get("paused", false)):
			paused_orders += 1
		else:
			active_orders += 1
			cost_per_turn += cpt
			remaining_treasury_total += cpt * float(t_rem)

	var auto_enabled: int = 0
	for r_v: Variant in state.auto_production_rules:
		var r: Dictionary = r_v as Dictionary
		if bool(r.get("enabled", false)):
			auto_enabled += 1

	var total_units: int = int(service_by_type["total"])
	return {
		"service_by_type": service_by_type,
		"queued_by_type": queued_by_type,
		"active_orders": active_orders,
		"paused_orders": paused_orders,
		"cost_per_turn": roundf(cost_per_turn * 10.0) / 10.0,
		"remaining_treasury_total": roundf(remaining_treasury_total * 10.0) / 10.0,
		"ore_per_turn": float(active_orders) * 4.0,
		"fleet_oil_per_turn": roundf(fleet_oil * 10.0) / 10.0,
		"fleet_upkeep_per_turn": roundf(float(total_units) * 1.8 * 10.0) / 10.0,
		"auto_rules_enabled": auto_enabled,
		"active_blueprints": active_blueprints,
		"archived_blueprints": archived_blueprints
	}


static func get_auto_rule(state: RefCounted, blueprint_id: String) -> Dictionary:
	if state == null:
		return {}
	for r_v: Variant in state.auto_production_rules:
		var r: Dictionary = r_v as Dictionary
		if str(r.get("blueprint_id", "")) == blueprint_id:
			return r.duplicate(true)
	return {}


static func set_auto_production_rule(
	state: RefCounted,
	blueprint_id: String,
	enabled: bool,
	cadence: String = "quarterly",
	quantity: int = 1
) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado indisponível."}
	var target_bp: Dictionary = {}
	for bp_v: Variant in state.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if str(bp.get("id", "")) == blueprint_id:
			target_bp = bp
			break
	if target_bp.is_empty():
		return {"ok": false, "message": "Protótipo não encontrado para automação."}
	if enabled and bool(target_bp.get("archived", false)):
		return {"ok": false, "message": "Desarquive o projeto antes de ativar a produção automática."}

	var clean_cadence: String = "weekly" if cadence == "weekly" else "quarterly"
	var clean_qty: int = clampi(quantity, 1, 4)

	var found_idx: int = -1
	var enabled_other_cnt: int = 0
	for i: int in range(state.auto_production_rules.size()):
		var r: Dictionary = state.auto_production_rules[i] as Dictionary
		if str(r.get("blueprint_id", "")) == blueprint_id:
			found_idx = i
		elif bool(r.get("enabled", false)):
			enabled_other_cnt += 1

	if enabled and enabled_other_cnt >= MAX_AUTO_PROJECTS:
		return {
			"ok": false,
			"message": "Limite de %d projetos principais em produção automática atingido. Desative outro projeto primeiro." % MAX_AUTO_PROJECTS
		}

	var rule_obj: Dictionary = {
		"blueprint_id": blueprint_id,
		"enabled": enabled,
		"cadence": clean_cadence,
		"quantity": clean_qty
	}
	if found_idx >= 0:
		state.auto_production_rules[found_idx] = rule_obj
	else:
		state.auto_production_rules.append(rule_obj)

	var bp_name: String = str(target_bp.get("name", "Projeto"))
	var cad_pt: String = "por semana" if clean_cadence == "weekly" else "por turno"
	if enabled:
		return {
			"ok": true,
			"rule": rule_obj,
			"message": "Produção automática ATIVADA para '%s' (%dx %s, com trava de saldo positivo)." % [bp_name, clean_qty, cad_pt]
		}
	return {
		"ok": true,
		"rule": rule_obj,
		"message": "Produção automática desativada para '%s'." % bp_name
	}


static func process_auto_production(state: RefCounted, catalog: RefCounted, cadence: String) -> Array[String]:
	var events: Array[String] = []
	if state == null or catalog == null or state.auto_production_rules.is_empty():
		return events

	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
	for r_v: Variant in state.auto_production_rules:
		var rule: Dictionary = r_v as Dictionary
		if not bool(rule.get("enabled", false)):
			continue
		if str(rule.get("cadence", "quarterly")) != cadence:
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

		var queued_for_bp: int = 0
		for ord_v: Variant in state.production_queue:
			var ord: Dictionary = ord_v as Dictionary
			if str(ord.get("blueprint_id", "")) == bp_id:
				queued_for_bp += 1
		if queued_for_bp >= MAX_QUEUED_PER_BLUEPRINT:
			continue

		var stats: Dictionary = target_bp.get("stats", {}) as Dictionary
		var cost_info: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(stats)
		var unit_cpt: float = float(cost_info.get("cost_per_turn", 8.0))
		var started_cnt: int = 0
		var budget_blocked: bool = false

		for _k: int in range(qty):
			if queued_for_bp + started_cnt >= MAX_QUEUED_PER_BLUEPRINT:
				break
			var prev: Dictionary = EconomySystemScript.preview_turn(state, catalog, mults)
			var treasury: float = float(state.nation.get("treasury", 0.0))
			var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
			var ore: float = float(stock.get("ore", 0.0))
			var net_after: float = float(prev.get("net_treasury", 0.0)) - unit_cpt
			if treasury < MIN_TREASURY_FLOOR or ore < 6.0 or net_after < 0.0:
				budget_blocked = true
				break
			var st_res: Dictionary = WeaponDesignerScript.start_production(state, bp_id)
			if bool(st_res.get("ok", false)):
				started_cnt += 1

		var bp_name: String = str(target_bp.get("name", "Projeto"))
		if started_cnt > 0:
			events.append("Auto-produção enfileirou +%d× %s (saldo fiscal preservado)." % [started_cnt, bp_name])
		elif budget_blocked:
			events.append("Auto-produção de '%s' aguardando superávit de caixa ou minério." % bp_name)

	return events


static func set_auto_recruit_config(
	state: RefCounted,
	enabled: bool,
	target_divisions: int = 12,
	min_treasury_reserve: float = 40.0
) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado indisponível."}
	var tgt: int = clampi(target_divisions, 2, 60)
	var resv: float = clampf(min_treasury_reserve, 20.0, 400.0)
	state.auto_recruit_config = {
		"enabled": enabled,
		"target_divisions": tgt,
		"min_treasury_reserve": resv
	}
	if enabled:
		return {
			"ok": true,
			"message": "Auto-recrutamento ATIVO até %d divisões (reserva mínima $ %.0fM + saldo positivo)." % [tgt, resv]
		}
	return {"ok": true, "message": "Auto-recrutamento de divisões desativado."}


static func process_auto_recruit(state: RefCounted, catalog: RefCounted) -> Array[String]:
	var events: Array[String] = []
	if state == null or catalog == null:
		return events
	var cfg: Dictionary = state.auto_recruit_config
	if not bool(cfg.get("enabled", false)):
		return events

	var target_divs: int = clampi(int(cfg.get("target_divisions", 12)), 2, 60)
	var min_res: float = clampf(float(cfg.get("min_treasury_reserve", 40.0)), 20.0, 400.0)
	var cur_divs: int = int(state.nation.get("divisions", 0))
	if cur_divs >= target_divs:
		return events

	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
	var prev: Dictionary = EconomySystemScript.preview_turn(state, catalog, mults)
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	var ore: float = float(stock.get("ore", 0.0))
	var food: float = float(stock.get("food", 0.0))
	var net_cash: float = float(prev.get("net_treasury", 0.0))

	if treasury >= (min_res + MOBILIZE_TREASURY_COST) and ore >= 10.0 and food >= 12.0 and net_cash >= 2.0:
		var mob: Dictionary = BlocAIScript.mobilize_division(state)
		if bool(mob.get("ok", false)):
			events.append("Auto-recrutamento formou +1 Divisão (%d/%d, caixa seguro)." % [int(state.nation.get("divisions", 0)), target_divs])
	return events
