class_name WeaponDesigner
extends RefCounted

const BASE_PRODUCTION_TURNS: int = 2
const DOUBLED_PRODUCTION_TURNS: int = 4
const MIN_AIRCRAFT_RANGE_KM: int = 300


static func evaluate_tank_design(
	chassis_id: String,
	engine_id: String,
	armor_id: String,
	armament_id: String,
	industry_level: float,
	research_level: float,
	catalog: RefCounted,
	complexity_reduction: int = 0
) -> Dictionary:
	var chassis: Dictionary = catalog.get_part(chassis_id)
	var engine: Dictionary = catalog.get_part(engine_id)
	var armor: Dictionary = catalog.get_part(armor_id)
	var armament: Dictionary = catalog.get_part(armament_id)

	if chassis.is_empty() or engine.is_empty() or armor.is_empty() or armament.is_empty():
		return _missing_part_error("Chassi, Motor, Blindagem e Armamento")

	var total_weight: int = _sum_int([chassis, engine, armor, armament], "weight")
	var engine_thrust: int = int(engine.get("thrust", 0))
	var weapon_recoil: int = int(armament.get("recoil", 0))
	var chassis_recoil_limit: int = int(chassis.get("recoil_limit", 0))
	var parts_cost: int = _sum_int([chassis, engine, armor, armament], "industrial_cost")
	var total_complexity: int = maxi(0, _sum_int([chassis, engine, armor, armament], "complexity") - complexity_reduction)

	var blocking_codes: Array[String] = []
	var warning_codes: Array[String] = []
	var opinions: Array[String] = []

	# Rule 1: peso_total <= empuxo_motor (BLOCKING)
	if total_weight > engine_thrust:
		blocking_codes.append("WEIGHT_EXCEEDS_THRUST")
		var excess_weight: int = total_weight - engine_thrust
		var stronger_engine: String = _suggest_part_min("tank", "engine", "thrust", total_weight, catalog, "um motor de maior potência")
		var lighter_armor: String = _suggest_part_lighter("tank", "armor", int(armor.get("weight", 0)), catalog, "uma blindagem mais leve")
		opinions.append(
			"BLOQUEIO ESTRUTURAL (Peso vs. Motor): O projeto pesa %d t, excedendo em %d t o empuxo do motor (%d t). Sugestão dos engenheiros: instale %s ou reduza a blindagem para %s."
			% [total_weight, excess_weight, engine_thrust, stronger_engine, lighter_armor]
		)

	# Rule 2: recuo_arma <= limite_chassi (BLOCKING)
	if weapon_recoil > chassis_recoil_limit:
		blocking_codes.append("RECOIL_EXCEEDS_CHASSIS")
		var excess_recoil: int = weapon_recoil - chassis_recoil_limit
		var heavier_chassis: String = _suggest_part_min("tank", "chassis", "recoil_limit", weapon_recoil, catalog, "um chassi mais reforçado")
		var lighter_weapon: String = _suggest_part_max("tank", "armament", "recoil", chassis_recoil_limit, catalog, "um armamento de menor recuo")
		opinions.append(
			"BLOQUEIO ESTRUTURAL (Recuo vs. Chassi): O recuo do armamento (%d) supera em %d o limite do chassi (%d). Sugestão dos engenheiros: adote %s ou troque o canhão por %s."
			% [weapon_recoil, excess_recoil, chassis_recoil_limit, heavier_chassis, lighter_weapon]
		)

	var ind_res: Dictionary = _evaluate_industry_and_research(parts_cost, total_complexity, industry_level, research_level, warning_codes, opinions)
	var production_turns: int = int(ind_res["production_turns"])
	var failure_risk: int = int(ind_res["failure_risk"])

	var can_build: bool = blocking_codes.is_empty()
	if can_build and warning_codes.is_empty():
		opinions.append(
			"PARECER APROVADO: Projeto equilibrado (%d t / %d t de empuxo, recuo %d / %d). Produção em série em %d turnos e 0%% de risco de falha mecânica."
			% [total_weight, engine_thrust, weapon_recoil, chassis_recoil_limit, production_turns]
		)

	var firepower: int = int(armament.get("firepower", 0))
	var defense: int = int(armor.get("defense", 0))
	var hp: int = int(chassis.get("hp", 0))
	var thrust_margin: int = maxi(0, engine_thrust - total_weight)
	var mobility: int = int(chassis.get("mobility_bonus", 0)) + int(floori(float(thrust_margin) * 0.5))
	var fuel_use: int = int(engine.get("fuel_use", 2))
	var cyber_bonus: int = _sum_int([chassis, engine, armor, armament], "cyber_bonus")
	var stealth: int = _sum_int([chassis, engine, armor, armament], "stealth")
	var combat_score: float = roundf((0.45 * float(firepower) + 0.35 * float(defense) + 0.20 * (0.4 * float(hp) + float(mobility)) + float(cyber_bonus + stealth) * 0.25) * 10.0) / 10.0

	return {
		"vehicle_type": "tank",
		"can_build": can_build,
		"blocking_codes": blocking_codes,
		"warning_codes": warning_codes,
		"opinions": opinions,
		"stats": {
			"total_weight": total_weight,
			"engine_thrust": engine_thrust,
			"weapon_recoil": weapon_recoil,
			"chassis_recoil_limit": chassis_recoil_limit,
			"parts_cost": parts_cost,
			"total_complexity": total_complexity,
			"failure_risk": failure_risk,
			"production_turns": production_turns,
			"firepower": firepower,
			"defense": defense,
			"hp": hp,
			"mobility": mobility,
			"fuel_use": fuel_use,
			"stealth": stealth,
			"cyber_bonus": cyber_bonus,
			"combat_score": combat_score
		}
	}


static func evaluate_aircraft_design(
	airframe_id: String,
	engine_id: String,
	avionics_id: String,
	payload_id: String,
	industry_level: float,
	research_level: float,
	catalog: RefCounted,
	complexity_reduction: int = 0
) -> Dictionary:
	var airframe: Dictionary = catalog.get_part(airframe_id)
	var engine: Dictionary = catalog.get_part(engine_id)
	var avionics: Dictionary = catalog.get_part(avionics_id)
	var payload: Dictionary = catalog.get_part(payload_id)

	if airframe.is_empty() or engine.is_empty() or avionics.is_empty() or payload.is_empty():
		return _missing_part_error("Fuselagem, Propulsão, Aviônica e Armamento")

	var total_weight: int = _sum_int([airframe, engine, avionics, payload], "weight")
	var lift_capacity: int = int(airframe.get("lift_capacity", 0))
	var engine_thrust: int = int(engine.get("thrust", 0))
	var required_thrust: int = ceili(float(total_weight) * 0.85)
	var effective_range_km: int = maxi(0, _sum_int([airframe, engine, avionics, payload], "range_km"))
	var parts_cost: int = _sum_int([airframe, engine, avionics, payload], "industrial_cost")
	var total_complexity: int = maxi(0, _sum_int([airframe, engine, avionics, payload], "complexity") - complexity_reduction)

	var blocking_codes: Array[String] = []
	var warning_codes: Array[String] = []
	var opinions: Array[String] = []

	# Rule 1: Sustentação aerodinâmica (peso_total <= sustentacao_asa)
	if total_weight > lift_capacity:
		blocking_codes.append("WEIGHT_EXCEEDS_LIFT")
		var better_frame: String = _suggest_part_min("aircraft", "airframe", "lift_capacity", total_weight, catalog, "uma fuselagem de maior sustentação")
		var lighter_payload: String = _suggest_part_lighter("aircraft", "payload", int(payload.get("weight", 0)), catalog, "uma carga bélica mais leve")
		opinions.append(
			"BLOQUEIO AERODINÂMICO (Peso vs. Sustentação): A aeronave pesa %d t, superando a sustentação da fuselagem (%d t). Sugestão: adote %s ou reduza a carga para %s."
			% [total_weight, lift_capacity, better_frame, lighter_payload]
		)

	# Rule 2: Empuxo mínimo e Alcance operacional (>= 300 km)
	if engine_thrust < required_thrust or effective_range_km < MIN_AIRCRAFT_RANGE_KM:
		blocking_codes.append("INSUFFICIENT_RANGE_OR_THRUST")
		var better_eng: String = _suggest_part_min("aircraft", "engine", "thrust", required_thrust, catalog, "uma propulsão aérea mais potente")
		opinions.append(
			"BLOQUEIO DE VOO (Alcance / Propulsão): Alcance efetivo de %d km (mínimo %d km) e empuxo %d (necessário %d). Sugestão: instale %s ou alivie o armamento."
			% [effective_range_km, MIN_AIRCRAFT_RANGE_KM, engine_thrust, required_thrust, better_eng]
		)

	var ind_res: Dictionary = _evaluate_industry_and_research(parts_cost, total_complexity, industry_level, research_level, warning_codes, opinions)
	var production_turns: int = int(ind_res["production_turns"])
	var failure_risk: int = int(ind_res["failure_risk"])

	var can_build: bool = blocking_codes.is_empty()
	if can_build and warning_codes.is_empty():
		opinions.append(
			"PARECER AERONÁUTICO APROVADO: Sustentação equilibrada (%d t / %d t) e alcance operacional de %d km. Produção em %d turnos e 0%% de risco de pane."
			% [total_weight, lift_capacity, effective_range_km, production_turns]
		)

	var firepower: int = _sum_int([airframe, engine, avionics, payload], "firepower")
	var defense: int = _sum_int([airframe, engine, avionics, payload], "defense")
	var hp: int = int(airframe.get("hp", 50))
	var stealth: int = _sum_int([airframe, engine, avionics, payload], "stealth")
	var cyber_bonus: int = _sum_int([airframe, engine, avionics, payload], "cyber_bonus")
	var fuel_use: int = int(engine.get("fuel_use", 2))
	var mobility: int = maxi(10, int(floori(float(effective_range_km) / 22.0)) + maxi(0, engine_thrust - total_weight))
	var combat_score: float = roundf((0.46 * float(firepower) + 0.28 * float(defense) + 0.26 * (float(mobility) + float(stealth) * 0.9 + float(cyber_bonus) * 0.6)) * 10.0) / 10.0

	return {
		"vehicle_type": "aircraft",
		"can_build": can_build,
		"blocking_codes": blocking_codes,
		"warning_codes": warning_codes,
		"opinions": opinions,
		"stats": {
			"total_weight": total_weight,
			"lift_capacity": lift_capacity,
			"engine_thrust": engine_thrust,
			"required_thrust": required_thrust,
			"effective_range_km": effective_range_km,
			"min_range_km": MIN_AIRCRAFT_RANGE_KM,
			"parts_cost": parts_cost,
			"total_complexity": total_complexity,
			"failure_risk": failure_risk,
			"production_turns": production_turns,
			"firepower": firepower,
			"defense": defense,
			"hp": hp,
			"mobility": mobility,
			"fuel_use": fuel_use,
			"stealth": stealth,
			"cyber_bonus": cyber_bonus,
			"combat_score": combat_score
		}
	}


static func evaluate_ship_design(
	hull_id: String,
	propulsion_id: String,
	armor_id: String,
	weapons_id: String,
	industry_level: float,
	research_level: float,
	is_coastal: bool,
	catalog: RefCounted,
	complexity_reduction: int = 0
) -> Dictionary:
	var hull: Dictionary = catalog.get_part(hull_id)
	var propulsion: Dictionary = catalog.get_part(propulsion_id)
	var armor: Dictionary = catalog.get_part(armor_id)
	var weapons: Dictionary = catalog.get_part(weapons_id)

	if hull.is_empty() or propulsion.is_empty() or armor.is_empty() or weapons.is_empty():
		return _missing_part_error("Casco, Propulsão Naval, Blindagem e Armamento Naval")

	var total_weight: int = _sum_int([hull, propulsion, armor, weapons], "weight")
	var prop_thrust: int = int(propulsion.get("thrust", 0))
	var weapon_recoil: int = int(weapons.get("recoil", 0))
	var hull_recoil_limit: int = int(hull.get("recoil_limit", 0))
	var parts_cost: int = _sum_int([hull, propulsion, armor, weapons], "industrial_cost")
	var total_complexity: int = maxi(0, _sum_int([hull, propulsion, armor, weapons], "complexity") - complexity_reduction)

	var blocking_codes: Array[String] = []
	var warning_codes: Array[String] = []
	var opinions: Array[String] = []

	# Rule 0: Automatic block for landlocked nations
	if not is_coastal:
		blocking_codes.append("LANDLOCKED_NO_NAVY")
		opinions.append(
			"BLOQUEIO GEOGRÁFICO (Sem Saída para o Mar): Sua nação não possui litoral nem estaleiros oceânicos para construir navios de guerra. Sugestão: concentre investimentos da Oficina em Tanques e Aviões."
		)

	# Rule 1: Deslocamento vs. Propulsão naval
	if total_weight > prop_thrust:
		blocking_codes.append("DISPLACEMENT_EXCEEDS_PROPULSION")
		var better_prop: String = _suggest_part_min("ship", "propulsion", "thrust", total_weight, catalog, "uma propulsão naval mais forte")
		var lighter_arm: String = _suggest_part_lighter("ship", "armor", int(armor.get("weight", 0)), catalog, "uma blindagem naval mais leve")
		opinions.append(
			"BLOQUEIO NAVAL (Deslocamento vs. Propulsão): Deslocamento de %d kt supera a propulsão (%d kt). Sugestão: instale %s ou troque a blindagem por %s."
			% [total_weight, prop_thrust, better_prop, lighter_arm]
		)

	# Rule 2: Estabilidade / Recuo vs. Casco
	if weapon_recoil > hull_recoil_limit:
		blocking_codes.append("RECOIL_EXCEEDS_HULL")
		var better_hull: String = _suggest_part_min("ship", "hull", "recoil_limit", weapon_recoil, catalog, "um casco mais resistente")
		var lighter_wpn: String = _suggest_part_max("ship", "weapons", "recoil", hull_recoil_limit, catalog, "uma bateria naval mais leve")
		opinions.append(
			"BLOQUEIO NAVAL (Recuo vs. Casco): Recuo da bateria (%d) excede a estabilidade do casco (%d). Sugestão: utilize %s ou reduza para %s."
			% [weapon_recoil, hull_recoil_limit, better_hull, lighter_wpn]
		)

	var ind_res: Dictionary = _evaluate_industry_and_research(parts_cost, total_complexity, industry_level, research_level, warning_codes, opinions)
	var production_turns: int = int(ind_res["production_turns"])
	var failure_risk: int = int(ind_res["failure_risk"])

	var can_build: bool = blocking_codes.is_empty()
	if can_build and warning_codes.is_empty():
		opinions.append(
			"PARECER NAVAL APROVADO: Estaleiros liberados (%d / %d kt de deslocamento, recuo %d / %d). Construção em %d turnos e 0%% de falha."
			% [total_weight, prop_thrust, weapon_recoil, hull_recoil_limit, production_turns]
		)

	var firepower: int = _sum_int([hull, propulsion, armor, weapons], "firepower")
	var defense: int = _sum_int([hull, propulsion, armor, weapons], "defense")
	var hp: int = int(hull.get("hp", 100))
	var cyber_bonus: int = _sum_int([hull, propulsion, armor, weapons], "cyber_bonus")
	var fuel_use: int = int(propulsion.get("fuel_use", 2))
	var mobility: int = maxi(8, int(floori(float(maxi(0, prop_thrust - total_weight)) * 0.45)) + 12)
	var combat_score: float = roundf((0.44 * float(firepower) + 0.36 * float(defense) + 0.20 * (0.35 * float(hp) + float(mobility) + float(cyber_bonus) * 0.8)) * 10.0) / 10.0

	return {
		"vehicle_type": "ship",
		"can_build": can_build,
		"blocking_codes": blocking_codes,
		"warning_codes": warning_codes,
		"opinions": opinions,
		"stats": {
			"total_weight": total_weight,
			"engine_thrust": prop_thrust,
			"weapon_recoil": weapon_recoil,
			"chassis_recoil_limit": hull_recoil_limit,
			"parts_cost": parts_cost,
			"total_complexity": total_complexity,
			"failure_risk": failure_risk,
			"production_turns": production_turns,
			"firepower": firepower,
			"defense": defense,
			"hp": hp,
			"mobility": mobility,
			"fuel_use": fuel_use,
			"cyber_bonus": cyber_bonus,
			"combat_score": combat_score
		}
	}


static func unlock_part(state: RefCounted, catalog: RefCounted, part_id: String) -> Dictionary:
	var part: Dictionary = catalog.get_part(part_id)
	if part.is_empty():
		return {"ok": false, "message": "Peça não encontrada no catálogo."}
	if int(part.get("era_unlocked", 1)) > state.era:
		return {"ok": false, "message": "Tecnologia exclusiva da Era %d." % int(part.get("era_unlocked", 1))}
	if state.unlocked_part_ids.has(part_id):
		return {"ok": false, "message": "Esta peça já foi pesquisada."}
	var cost: float = float(part.get("research_cost", 0))
	var points: float = float(state.nation.get("research_points", 0.0))
	if points < cost:
		return {"ok": false, "message": "Pontos de P&D insuficientes (necessário: %.0f, atual: %.0f)." % [cost, points]}
	state.nation["research_points"] = points - cost
	state.unlocked_part_ids.append(part_id)
	return {"ok": true, "message": "Tecnologia desbloqueada: %s." % str(part.get("name", ""))}


static func create_blueprint(
	state: RefCounted,
	catalog: RefCounted,
	blueprint_name: String,
	chassis_id: String,
	engine_id: String,
	armor_id: String,
	armament_id: String,
	complexity_reduction: int = 0
) -> Dictionary:
	return create_vehicle_blueprint(
		state,
		catalog,
		"tank",
		blueprint_name,
		{
			"chassis": chassis_id,
			"engine": engine_id,
			"armor": armor_id,
			"armament": armament_id
		},
		complexity_reduction
	)


static func create_vehicle_blueprint(
	state: RefCounted,
	catalog: RefCounted,
	vehicle_type: String,
	blueprint_name: String,
	slot_parts: Dictionary,
	complexity_reduction: int = 0
) -> Dictionary:
	for k: String in slot_parts.keys():
		var pid: String = str(slot_parts[k])
		if not state.unlocked_part_ids.has(pid):
			return {"ok": false, "message": "Peça ainda não pesquisada: %s." % pid, "evaluation": {}}

	var ind_lvl: float = float(state.nation.get("industry", 40.0))
	var res_lvl: float = float(state.nation.get("research", 35.0))
	var eval_result: Dictionary = {}

	if vehicle_type == "aircraft":
		eval_result = evaluate_aircraft_design(
			str(slot_parts.get("airframe", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("avionics", "")),
			str(slot_parts.get("payload", "")),
			ind_lvl,
			res_lvl,
			catalog,
			complexity_reduction
		)
	elif vehicle_type == "ship":
		var country: Dictionary = catalog.get_country(state.player_country_id)
		var is_coastal: bool = bool(country.get("is_coastal", true))
		eval_result = evaluate_ship_design(
			str(slot_parts.get("hull", "")),
			str(slot_parts.get("propulsion", "")),
			str(slot_parts.get("armor", "")),
			str(slot_parts.get("weapons", "")),
			ind_lvl,
			res_lvl,
			is_coastal,
			catalog,
			complexity_reduction
		)
	else:
		eval_result = evaluate_tank_design(
			str(slot_parts.get("chassis", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("armor", "")),
			str(slot_parts.get("armament", "")),
			ind_lvl,
			res_lvl,
			catalog,
			complexity_reduction
		)

	if not bool(eval_result.get("can_build", false)):
		return {
			"ok": false,
			"message": "Projeto bloqueado pelos engenheiros. Corrija os gargalos estruturais.",
			"evaluation": eval_result
		}

	var clean_name: String = blueprint_name.strip_edges()
	if clean_name.is_empty():
		var prefix: String = "Blindado" if vehicle_type == "tank" else ("Aeronave" if vehicle_type == "aircraft" else "Navio")
		clean_name = "%s Modelo %d" % [prefix, state.next_blueprint_seq]

	var bp_id: String = "bp_%d" % state.next_blueprint_seq
	state.next_blueprint_seq += 1

	var blueprint: Dictionary = {
		"id": bp_id,
		"name": clean_name,
		"vehicle_type": vehicle_type,
		"era_designed": state.era,
		"parts": slot_parts.duplicate(true),
		"chassis_id": str(slot_parts.get("chassis", "")),
		"engine_id": str(slot_parts.get("engine", "")),
		"armor_id": str(slot_parts.get("armor", "")),
		"armament_id": str(slot_parts.get("armament", "")),
		"created_turn": state.turn,
		"stats": (eval_result.get("stats", {}) as Dictionary).duplicate(true),
		"units_in_service": 0
	}
	state.blueprints.append(blueprint)
	return {
		"ok": true,
		"message": "Protótipo '%s' registrado na Oficina (Era %d)." % [clean_name, state.era],
		"blueprint": blueprint,
		"evaluation": eval_result
	}


static func start_production(state: RefCounted, blueprint_id: String) -> Dictionary:
	var target_bp: Dictionary = {}
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		if str(bp.get("id", "")) == blueprint_id:
			target_bp = bp
			break
	if target_bp.is_empty():
		return {"ok": false, "message": "Projeto de armamento não encontrado."}

	var stats: Dictionary = target_bp.get("stats", {}) as Dictionary
	var prod_turns: int = int(stats.get("production_turns", BASE_PRODUCTION_TURNS))
	var parts_cost: float = float(stats.get("parts_cost", 30.0))
	var cost_per_turn: float = roundf((parts_cost * 0.35) * 10.0) / 10.0

	var order_id: String = "ord_%d" % state.next_order_seq
	state.next_order_seq += 1
	var order: Dictionary = {
		"id": order_id,
		"blueprint_id": blueprint_id,
		"blueprint_name": str(target_bp.get("name", "Armamento")),
		"turns_remaining": prod_turns,
		"total_turns": prod_turns,
		"cost_per_turn": cost_per_turn
	}
	state.production_queue.append(order)
	return {
		"ok": true,
		"message": "Linha de produção iniciada para '%s' (%d turnos, %.1f/turno)." % [str(target_bp.get("name", "")), prod_turns, cost_per_turn],
		"order": order
	}


static func advance_production(state: RefCounted) -> Array[String]:
	var completed_names: Array[String] = []
	var remaining: Array = []

	for order_var: Variant in state.production_queue:
		var order: Dictionary = order_var as Dictionary
		var turns_left: int = int(order.get("turns_remaining", 1)) - 1
		if turns_left <= 0:
			var bp_id: String = str(order.get("blueprint_id", ""))
			for i: int in range(state.blueprints.size()):
				var bp: Dictionary = state.blueprints[i] as Dictionary
				if str(bp.get("id", "")) == bp_id:
					bp["units_in_service"] = int(bp.get("units_in_service", 0)) + 1
					state.blueprints[i] = bp
					completed_names.append(str(bp.get("name", "Armamento")))
					break
		else:
			order["turns_remaining"] = turns_left
			remaining.append(order)

	state.production_queue = remaining
	return completed_names


static func _evaluate_industry_and_research(
	parts_cost: int,
	total_complexity: int,
	industry_level: float,
	research_level: float,
	warning_codes: Array[String],
	opinions: Array[String]
) -> Dictionary:
	var production_turns: int = BASE_PRODUCTION_TURNS
	var ind_floor: int = int(floori(industry_level))
	if parts_cost > ind_floor:
		warning_codes.append("COST_EXCEEDS_INDUSTRY")
		production_turns = DOUBLED_PRODUCTION_TURNS
		opinions.append(
			"ALERTA INDUSTRIAL (Custo vs. Indústria): O custo das peças (%d) supera o nível industrial atual (%d). Protótipo liberado, mas a produção em série levará o dobro do tempo (%d turnos em vez de %d) até expandir a indústria."
			% [parts_cost, ind_floor, DOUBLED_PRODUCTION_TURNS, BASE_PRODUCTION_TURNS]
		)

	var res_floor: int = int(floori(research_level))
	var failure_risk: int = clampi(maxi(0, total_complexity - res_floor), 0, 100)
	if failure_risk > 0:
		warning_codes.append("COMPLEXITY_FAILURE_RISK")
		opinions.append(
			"ALERTA TÉCNICO (Complexidade vs. Pesquisa): Complexidade total (%d) acima do nível de Pesquisa (%d). Se apressar o lançamento agora, haverá %d%% de risco de falha mecânica em combate. Sugestão: invista em Ciência ou use componentes mais simples."
			% [total_complexity, res_floor, failure_risk]
		)

	return {"production_turns": production_turns, "failure_risk": failure_risk}


static func _missing_part_error(slots_label: String) -> Dictionary:
	return {
		"can_build": false,
		"blocking_codes": ["MISSING_PART"],
		"warning_codes": [],
		"opinions": ["ERRO: Selecione um componente válido para cada um dos 4 slots (%s)." % slots_label],
		"stats": {}
	}


static func _sum_int(parts: Array, key: String) -> int:
	var total: int = 0
	for p_var: Variant in parts:
		var p: Dictionary = p_var as Dictionary
		total += int(p.get(key, 0))
	return total


static func _suggest_part_min(vehicle_type: String, slot: String, metric: String, min_required: int, catalog: RefCounted, fallback: String) -> String:
	var list: Array = catalog.get_parts_by_slot_for_era(slot, vehicle_type, 3)
	var best_name: String = fallback
	var best_val: int = 999999
	for p_var: Variant in list:
		var p: Dictionary = p_var as Dictionary
		var v: int = int(p.get(metric, 0))
		if v >= min_required and v < best_val:
			best_val = v
			best_name = "'%s' (%d)" % [str(p.get("name", "")), v]
	return best_name


static func _suggest_part_lighter(vehicle_type: String, slot: String, current_weight: int, catalog: RefCounted, fallback: String) -> String:
	var list: Array = catalog.get_parts_by_slot_for_era(slot, vehicle_type, 3)
	var best_name: String = fallback
	var closest: int = -1
	for p_var: Variant in list:
		var p: Dictionary = p_var as Dictionary
		var w: int = int(p.get("weight", 0))
		if w < current_weight and w > closest:
			closest = w
			best_name = "'%s' (%d t)" % [str(p.get("name", "")), w]
	return best_name


static func _suggest_part_max(vehicle_type: String, slot: String, metric: String, max_allowed: int, catalog: RefCounted, fallback: String) -> String:
	var list: Array = catalog.get_parts_by_slot_for_era(slot, vehicle_type, 3)
	var best_name: String = fallback
	var highest: int = -1
	for p_var: Variant in list:
		var p: Dictionary = p_var as Dictionary
		var v: int = int(p.get(metric, 0))
		if v <= max_allowed and v > highest:
			highest = v
			best_name = "'%s' (%d)" % [str(p.get("name", "")), v]
	return best_name
