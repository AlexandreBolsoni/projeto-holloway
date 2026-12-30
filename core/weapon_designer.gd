class_name WeaponDesigner
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const GameStateScript = preload("res://core/game_state.gd")

const BASE_PRODUCTION_TURNS: int = 2
const DOUBLED_PRODUCTION_TURNS: int = 4
const MIN_AIRCRAFT_RANGE_KM: int = 300
const MIN_HELICOPTER_RANGE_KM: int = 220
const HELICOPTER_POWER_PER_TON: float = 0.8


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


static func evaluate_helicopter_design(
	fuselage_id: String,
	rotor_id: String,
	engine_id: String,
	mission_id: String,
	industry_level: float,
	research_level: float,
	catalog: RefCounted,
	complexity_reduction: int = 0
) -> Dictionary:
	var fuselage: Dictionary = catalog.get_part(fuselage_id)
	var rotor: Dictionary = catalog.get_part(rotor_id)
	var engine: Dictionary = catalog.get_part(engine_id)
	var mission: Dictionary = catalog.get_part(mission_id)

	if fuselage.is_empty() or rotor.is_empty() or engine.is_empty() or mission.is_empty():
		return _missing_part_error("Fuselagem, Rotor, Motor e Missão")

	var parts: Array = [fuselage, rotor, engine, mission]
	var total_weight: int = _sum_int(parts, "weight")
	var lift_capacity: int = int(rotor.get("lift_capacity", 0))
	var engine_power: int = int(engine.get("thrust", 0))
	var rotor_demand: int = int(rotor.get("power_demand", 0))
	var required_power: int = ceili(float(total_weight) * HELICOPTER_POWER_PER_TON) + rotor_demand
	var effective_range_km: int = maxi(0, _sum_int(parts, "range_km"))
	var parts_cost: int = _sum_int(parts, "industrial_cost")
	var total_complexity: int = maxi(0, _sum_int(parts, "complexity") - complexity_reduction)

	var blocking_codes: Array[String] = []
	var warning_codes: Array[String] = []
	var opinions: Array[String] = []

	# Regra 1: o rotor precisa sustentar o peso total em voo pairado
	if total_weight > lift_capacity:
		blocking_codes.append("WEIGHT_EXCEEDS_LIFT")
		opinions.append(
			"BLOQUEIO DE SUSTENTAÇÃO (Peso vs. Rotor): O helicóptero pesa %d t e o rotor sustenta só %d t em voo pairado. Sugestão: monte %s ou reduza a carga para %s."
			% [
				total_weight, lift_capacity,
				_suggest_part_min("helicopter", "rotor", "lift_capacity", total_weight, catalog, "um rotor de maior sustentação"),
				_suggest_part_lighter("helicopter", "mission", int(mission.get("weight", 0)), catalog, "um conjunto de missão mais leve")
			]
		)

	# Regra 2: o motor precisa mover o peso e ainda vencer o arrasto do rotor
	if engine_power < required_power:
		blocking_codes.append("INSUFFICIENT_ROTOR_POWER")
		opinions.append(
			"BLOQUEIO DE POTÊNCIA (Motor vs. Rotor): O motor entrega %d e são necessários %d (%d do peso + %d para girar o rotor). Sugestão: instale %s ou um rotor que exija menos potência."
			% [
				engine_power, required_power, required_power - rotor_demand, rotor_demand,
				_suggest_part_min("helicopter", "engine", "thrust", required_power, catalog, "um motor mais potente")
			]
		)

	# Regra 3: alcance mínimo de operação
	if effective_range_km < MIN_HELICOPTER_RANGE_KM:
		blocking_codes.append("INSUFFICIENT_RANGE")
		var missing_km: int = MIN_HELICOPTER_RANGE_KM - effective_range_km
		opinions.append(
			"BLOQUEIO DE ALCANCE (Combustível vs. Missão): Alcance efetivo de %d km (mínimo %d km). Sugestão: adote a fuselagem %s ou um conjunto de missão mais leve."
			% [
				effective_range_km, MIN_HELICOPTER_RANGE_KM,
				_suggest_part_min("helicopter", "fuselage", "range_km", int(fuselage.get("range_km", 0)) + missing_km, catalog, "com tanques maiores")
			]
		)

	var ind_res: Dictionary = _evaluate_industry_and_research(parts_cost, total_complexity, industry_level, research_level, warning_codes, opinions)
	var production_turns: int = int(ind_res["production_turns"])
	var failure_risk: int = int(ind_res["failure_risk"])

	var can_build: bool = blocking_codes.is_empty()
	if can_build and warning_codes.is_empty():
		opinions.append(
			"PARECER DE ASAS ROTATIVAS APROVADO: Rotor com folga (%d t / %d t), potência %d/%d e alcance de %d km. Produção em %d turnos e 0%% de risco de pane."
			% [total_weight, lift_capacity, engine_power, required_power, effective_range_km, production_turns]
		)

	var firepower: int = _sum_int(parts, "firepower")
	var defense: int = _sum_int(parts, "defense")
	var stealth: int = _sum_int(parts, "stealth")
	var cyber_bonus: int = _sum_int(parts, "cyber_bonus")
	var mobility: int = maxi(10, int(floori(float(effective_range_km) / 24.0)) + maxi(0, engine_power - required_power))
	var combat_score: float = roundf((0.46 * float(firepower) + 0.28 * float(defense) + 0.26 * (float(mobility) + float(stealth) * 0.9 + float(cyber_bonus) * 0.6)) * 10.0) / 10.0

	return {
		"vehicle_type": "helicopter",
		"can_build": can_build,
		"blocking_codes": blocking_codes,
		"warning_codes": warning_codes,
		"opinions": opinions,
		"stats": {
			"total_weight": total_weight,
			"lift_capacity": lift_capacity,
			"engine_thrust": engine_power,
			"required_thrust": required_power,
			"effective_range_km": effective_range_km,
			"min_range_km": MIN_HELICOPTER_RANGE_KM,
			"parts_cost": parts_cost,
			"total_complexity": total_complexity,
			"failure_risk": failure_risk,
			"production_turns": production_turns,
			"firepower": firepower,
			"defense": defense,
			"hp": int(fuselage.get("hp", 40)),
			"mobility": mobility,
			"fuel_use": int(engine.get("fuel_use", 2)),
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
	if not HelicopterProgramScript.is_part_available(state, part):
		return {"ok": false, "message": HelicopterProgramScript.locked_message()}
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
	if vehicle_type == "helicopter" and not HelicopterProgramScript.is_available(state):
		return {"ok": false, "message": HelicopterProgramScript.locked_message(), "evaluation": {}}
	for k: String in slot_parts.keys():
		var pid: String = str(slot_parts[k])
		if not state.unlocked_part_ids.has(pid):
			return {"ok": false, "message": "Peça ainda não pesquisada: %s." % str(catalog.get_part(pid).get("name", "peça desconhecida")), "evaluation": {}}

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
	elif vehicle_type == "helicopter":
		eval_result = evaluate_helicopter_design(
			str(slot_parts.get("fuselage", "")),
			str(slot_parts.get("rotor", "")),
			str(slot_parts.get("engine", "")),
			str(slot_parts.get("mission", "")),
			ind_lvl,
			res_lvl,
			catalog,
			complexity_reduction
		)
	elif vehicle_type == "ship":
		var is_coastal: bool = true
		var found_coastal_meta: bool = false
		if "nations" in state and typeof(state.get("nations")) == TYPE_DICTIONARY:
			var nations_d: Dictionary = state.get("nations") as Dictionary
			if nations_d.has(state.player_country_id):
				var nd: Dictionary = nations_d[state.player_country_id] as Dictionary
				is_coastal = bool(nd.get("is_coastal", true))
				found_coastal_meta = true
		if not found_coastal_meta and "nation" in state and typeof(state.get("nation")) == TYPE_DICTIONARY and (state.get("nation") as Dictionary).has("is_coastal"):
			is_coastal = bool((state.get("nation") as Dictionary).get("is_coastal", true))
			found_coastal_meta = true
		if not found_coastal_meta and catalog != null:
			var country: Dictionary = catalog.get_country(state.player_country_id)
			if not country.is_empty():
				is_coastal = bool(country.get("is_coastal", true))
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

	var clean_name: String = GameStateScript.sanitize_display_name(blueprint_name, 32)
	if clean_name.is_empty():
		var prefix: String = "Blindado" if vehicle_type == "tank" else ("Aeronave" if vehicle_type == "aircraft" else ("Helicóptero" if vehicle_type == "helicopter" else "Navio"))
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
		"units_in_service": 0,
		"archived": false
	}
	state.blueprints.append(blueprint)
	return {
		"ok": true,
		"message": "Protótipo '%s' registrado na Oficina (Era %d)." % [clean_name, state.era],
		"blueprint": blueprint,
		"evaluation": eval_result
	}


static func get_production_cost_breakdown(stats: Dictionary) -> Dictionary:
	var prod_turns: int = maxi(1, int(stats.get("production_turns", BASE_PRODUCTION_TURNS)))
	var parts_cost: float = float(stats.get("parts_cost", 30.0))
	var cost_per_turn: float = roundf((parts_cost * 0.35) * 10.0) / 10.0
	var total_treasury: float = roundf((cost_per_turn * float(prod_turns)) * 10.0) / 10.0
	var ore_per_turn: float = 4.0
	var total_ore: float = ore_per_turn * float(prod_turns)
	return {
		"production_turns": prod_turns,
		"cost_per_turn": cost_per_turn,
		"total_treasury_cost": total_treasury,
		"ore_per_turn": ore_per_turn,
		"total_ore_cost": total_ore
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
	if bool(target_bp.get("archived", false)):
		return {"ok": false, "message": "Projeto arquivado. Desarquive antes de abrir nova linha de produção."}

	var stats: Dictionary = target_bp.get("stats", {}) as Dictionary
	var breakdown: Dictionary = get_production_cost_breakdown(stats)
	var prod_turns: int = int(breakdown["production_turns"])
	var cost_per_turn: float = float(breakdown["cost_per_turn"])

	var order_id: String = "ord_%d" % state.next_order_seq
	state.next_order_seq += 1
	var order: Dictionary = {
		"id": order_id,
		"blueprint_id": blueprint_id,
		"blueprint_name": str(target_bp.get("name", "Armamento")),
		"vehicle_type": str(target_bp.get("vehicle_type", "tank")),
		"turns_remaining": prod_turns,
		"total_turns": prod_turns,
		"cost_per_turn": cost_per_turn,
		"paused": false
	}
	state.production_queue.append(order)
	return {
		"ok": true,
		"message": "Linha de produção iniciada para '%s' (%d turnos · $ %sM por turno · Total $ %sM)." % [
			str(target_bp.get("name", "")),
			prod_turns,
			CurrencyFormatterScript.dec(cost_per_turn),
			CurrencyFormatterScript.dec(float(breakdown["total_treasury_cost"]))
		],
		"order": order
	}


static func toggle_pause_production(state: RefCounted, order_id: String) -> Dictionary:
	for i: int in range(state.production_queue.size()):
		var order: Dictionary = state.production_queue[i] as Dictionary
		if str(order.get("id", "")) == order_id:
			var now_paused: bool = not bool(order.get("paused", false))
			order["paused"] = now_paused
			state.production_queue[i] = order
			var nm: String = str(order.get("blueprint_name", "Projeto"))
			return {
				"ok": true,
				"paused": now_paused,
				"message": ("Produção de '%s' PAUSADA (alivia despesas imediatamente)." % nm) if now_paused else ("Produção de '%s' RETOMADA." % nm)
			}
	return {"ok": false, "message": "Ordem de produção não encontrada."}


static func cancel_production_order(state: RefCounted, order_id: String) -> Dictionary:
	for i: int in range(state.production_queue.size()):
		var order: Dictionary = state.production_queue[i] as Dictionary
		if str(order.get("id", "")) == order_id:
			var nm: String = str(order.get("blueprint_name", "Projeto"))
			var cpt: float = float(order.get("cost_per_turn", 0.0))
			var total_t: int = maxi(1, int(order.get("total_turns", 2)))
			var rem_t: int = clampi(int(order.get("turns_remaining", 1)), 1, total_t)
			var elapsed_t: int = maxi(1, total_t - rem_t + 1)
			var refund_treasury: float = roundf(cpt * float(elapsed_t) * 0.60 * 10.0) / 10.0
			var refund_ore: float = roundf(2.5 * float(elapsed_t) * 10.0) / 10.0
			state.production_queue.remove_at(i)
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + refund_treasury) * 10.0) / 10.0
			var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
			stock["ore"] = roundf((float(stock.get("ore", 0.0)) + refund_ore) * 10.0) / 10.0
			state.nation["stockpile"] = stock
			return {
				"ok": true,
				"refund_treasury": refund_treasury,
				"refund_ore": refund_ore,
				"message": "Produção de '%s' cancelada. Reembolso de materiais: +$ %sM e +%s de minério." % [nm, CurrencyFormatterScript.dec(refund_treasury), CurrencyFormatterScript.dec(refund_ore)]
			}
	return {"ok": false, "message": "Ordem de produção não encontrada."}


static func archive_blueprint(state: RefCounted, blueprint_id: String, archived: bool) -> Dictionary:
	for i: int in range(state.blueprints.size()):
		var bp: Dictionary = state.blueprints[i] as Dictionary
		if str(bp.get("id", "")) == blueprint_id:
			bp["archived"] = archived
			state.blueprints[i] = bp
			if archived:
				for j: int in range(state.auto_production_rules.size()):
					var r: Dictionary = state.auto_production_rules[j] as Dictionary
					if str(r.get("blueprint_id", "")) == blueprint_id:
						r["enabled"] = false
						state.auto_production_rules[j] = r
			var nm: String = str(bp.get("name", "Projeto"))
			return {
				"ok": true,
				"archived": archived,
				"message": ("Protótipo '%s' arquivado." % nm) if archived else ("Protótipo '%s' restaurado para a lista ativa." % nm)
			}
	return {"ok": false, "message": "Protótipo não encontrado."}


static func retire_obsolete_units(state: RefCounted, blueprint_id: String, quantity: int = 1) -> Dictionary:
	var req_qty: int = maxi(1, quantity)
	for i: int in range(state.blueprints.size()):
		var bp: Dictionary = state.blueprints[i] as Dictionary
		if str(bp.get("id", "")) == blueprint_id:
			var cur_units: int = int(bp.get("units_in_service", 0))
			if cur_units <= 0:
				return {"ok": false, "message": "Não há unidades em serviço deste modelo para aposentar."}
			var actual: int = mini(cur_units, req_qty)
			bp["units_in_service"] = cur_units - actual
			state.blueprints[i] = bp
			var stats: Dictionary = bp.get("stats", {}) as Dictionary
			var parts_cost: float = float(stats.get("parts_cost", 30.0))
			var ore_back: float = maxf(4.0 * float(actual), roundf(parts_cost * 0.22 * float(actual) * 10.0) / 10.0)
			var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
			stock["ore"] = roundf((float(stock.get("ore", 0.0)) + ore_back) * 10.0) / 10.0
			state.nation["stockpile"] = stock
			return {
				"ok": true,
				"retired_count": actual,
				"ore_recovered": ore_back,
				"message": "%d unidade(s) de '%s' aposentada(s): manutenção/petróleo reduzidos e +%s de minério reciclado." % [
					actual, str(bp.get("name", "")), CurrencyFormatterScript.dec(ore_back)
				]
			}
	return {"ok": false, "message": "Projeto não encontrado."}


static func export_obsolete_units(
	state: RefCounted,
	catalog: RefCounted,
	blueprint_id: String,
	quantity: int = 1,
	buyer_country_id: String = ""
) -> Dictionary:
	var req_qty: int = maxi(1, quantity)
	for i: int in range(state.blueprints.size()):
		var bp: Dictionary = state.blueprints[i] as Dictionary
		if str(bp.get("id", "")) == blueprint_id:
			var cur_units: int = int(bp.get("units_in_service", 0))
			if cur_units <= 0:
				return {"ok": false, "message": "Não há unidades em serviço deste modelo para exportar."}
			var chosen_buyer: String = buyer_country_id
			if chosen_buyer.is_empty():
				chosen_buyer = _pick_export_buyer(state, catalog)
			if chosen_buyer.is_empty():
				return {"ok": false, "message": "Nenhuma nação compradora disponível (todas em hostilidade aberta)."}

			var actual: int = mini(cur_units, req_qty)
			bp["units_in_service"] = cur_units - actual
			state.blueprints[i] = bp

			var stats: Dictionary = bp.get("stats", {}) as Dictionary
			var parts_cost: float = float(stats.get("parts_cost", 30.0))
			var dep: float = state.get_era_deprecation_factor(int(bp.get("era_designed", 1)))
			var sale_mult: float = 0.85 if dep >= 1.0 else (0.72 if dep >= 0.70 else 0.58)
			var revenue: float = maxf(8.0 * float(actual), roundf(parts_cost * 0.52 * sale_mult * float(actual) * 10.0) / 10.0)
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + revenue) * 10.0) / 10.0

			var buyer_name: String = chosen_buyer.to_upper()
			if catalog != null:
				var c_def: Dictionary = catalog.get_country(chosen_buyer)
				if not c_def.is_empty():
					buyer_name = str(c_def.get("name", buyer_name))
			if state.ai_nations.has(chosen_buyer):
				var ai: Dictionary = (state.ai_nations[chosen_buyer] as Dictionary).duplicate(true)
				var new_rel: float = clampf(float(ai.get("relation_with_player", 0.0)) + 4.0 * float(actual), -100.0, 100.0)
				ai["relation_with_player"] = new_rel
				ai["stance"] = GameStateScript.relation_to_stance(new_rel)
				ai["military_power"] = float(ai.get("military_power", 80.0)) + 3.0 * float(actual)
				state.ai_nations[chosen_buyer] = ai

			return {
				"ok": true,
				"exported_count": actual,
				"buyer_id": chosen_buyer,
				"buyer_name": buyer_name,
				"revenue": revenue,
				"message": "%d unidade(s) de '%s' vendida(s) para %s: +$ %sM no Tesouro e +%d relação diplomática!" % [
					actual, str(bp.get("name", "")), buyer_name, CurrencyFormatterScript.dec(revenue), 4 * actual
				]
			}
	return {"ok": false, "message": "Projeto não encontrado."}


static func _pick_export_buyer(state: RefCounted, catalog: RefCounted) -> String:
	var best_id: String = ""
	var best_score: float = -99999.0
	for cid: String in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid] as Dictionary
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if rel <= -45.0:
			continue
		var ind: float = 50.0
		if catalog != null:
			var c_def: Dictionary = catalog.get_country(cid)
			var st_d: Dictionary = c_def.get("starting_stats", {}) as Dictionary
			ind = float(st_d.get("industry", 50.0))
		# Prefer less-industrialized non-hostile nations willing to buy surplus hardware
		var sc: float = (100.0 - ind) + rel * 0.45
		if sc > best_score:
			best_score = sc
			best_id = cid
	return best_id


static func advance_production(state: RefCounted) -> Array[String]:
	var completed_names: Array[String] = []
	var remaining: Array = []

	for order_var: Variant in state.production_queue:
		var order: Dictionary = order_var as Dictionary
		if bool(order.get("paused", false)):
			remaining.append(order)
			continue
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
