class_name EconomySystem
extends RefCounted

const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

const OIL_INDUSTRY_TIERS: Array = [
	{
		"level": 1,
		"name": "Prospecção & Refinarias Estatais",
		"description": "Perfuração nacional e ampliação de refinarias próprias para reduzir dependência externa.",
		"cost_treasury": 35.0,
		"req_industry": 30.0,
		"req_rd": 0.0,
		"oil_bonus_total": 3.0,
		"oil_bonus_delta": 3.0
	},
	{
		"level": 2,
		"name": "Complexo Petroquímico & Cracking",
		"description": "Unidades de craqueamento catalítico e oleodutos internos elevando o rendimento nacional.",
		"cost_treasury": 55.0,
		"req_industry": 45.0,
		"req_rd": 15.0,
		"oil_bonus_total": 6.0,
		"oil_bonus_delta": 3.0
	},
	{
		"level": 3,
		"name": "Combustível Sintético & Offshore",
		"description": "Usinas de liquefação sintética (carvão/gás) e plataformas marítimas para autossuficiência plena.",
		"cost_treasury": 80.0,
		"req_industry": 60.0,
		"req_rd": 30.0,
		"oil_bonus_total": 10.0,
		"oil_bonus_delta": 4.0
	}
]


static func get_oil_industry_bonus(level: int) -> float:
	var lvl: int = clampi(level, 0, OIL_INDUSTRY_TIERS.size())
	if lvl <= 0:
		return 0.0
	var tier: Dictionary = OIL_INDUSTRY_TIERS[lvl - 1] as Dictionary
	return float(tier.get("oil_bonus_total", 0.0))


static func get_next_oil_industry_tier(state: RefCounted) -> Dictionary:
	if state == null:
		return {}
	var cur: int = clampi(int(state.oil_industry_level), 0, OIL_INDUSTRY_TIERS.size())
	if cur >= OIL_INDUSTRY_TIERS.size():
		return {}
	return (OIL_INDUSTRY_TIERS[cur] as Dictionary).duplicate(true)


static func invest_national_oil_industry(state: RefCounted, _catalog: RefCounted = null) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado da campanha indisponível."}
	var next_tier: Dictionary = get_next_oil_industry_tier(state)
	if next_tier.is_empty():
		return {"ok": false, "message": "Indústria Petrolífera Nacional já atingiu o nível máximo (Nível 3 · +10 Petróleo/T)."}

	var cost_tr: float = float(next_tier.get("cost_treasury", 35.0))
	var req_ind: float = float(next_tier.get("req_industry", 30.0))
	var req_rd: float = float(next_tier.get("req_rd", 0.0))

	var cur_tr: float = float(state.nation.get("treasury", 0.0))
	var cur_ind: float = float(state.nation.get("industry", 0.0))
	var cur_rd: float = float(state.nation.get("research_points", 0.0))

	if cur_tr < cost_tr:
		return {"ok": false, "message": "Caixa insuficiente para o programa petrolífero (requer %s)." % CurrencyFormatterScript.fmt(cost_tr)}
	if cur_ind < req_ind:
		return {"ok": false, "message": "Indústria insuficiente para construir refinarias (requer Indústria %.0f, atual %.0f)." % [req_ind, cur_ind]}
	if cur_rd < req_rd:
		return {"ok": false, "message": "Pontos de P&D insuficientes para tecnologia de refino (requer %.0f P&D, atual %.0f)." % [req_rd, cur_rd]}

	state.nation["treasury"] = roundf((cur_tr - cost_tr) * 10.0) / 10.0
	if req_rd > 0.0:
		state.nation["research_points"] = maxf(0.0, roundf((cur_rd - req_rd) * 10.0) / 10.0)
	state.oil_industry_level = int(next_tier.get("level", state.oil_industry_level + 1))

	# Immediate initial batch of fuel from commissioning test wells/refineries
	var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	var initial_batch: float = float(next_tier.get("oil_bonus_delta", 3.0)) * 2.0
	stock["oil"] = roundf((float(stock.get("oil", 0.0)) + initial_batch) * 10.0) / 10.0
	state.nation["stockpile"] = stock

	return {
		"ok": true,
		"level": state.oil_industry_level,
		"oil_bonus_total": get_oil_industry_bonus(state.oil_industry_level),
		"message": "%s (Nível %d/3) concluído! Produção permanente +%d Petróleo/T e lote imediato +%.0f Petróleo." % [
			str(next_tier.get("name", "Indústria Petrolífera")),
			state.oil_industry_level,
			int(roundf(get_oil_industry_bonus(state.oil_industry_level))),
			initial_batch
		]
	}


## Previsão fiscal 100% read-only sem clonar GameState.to_dict() (zero GC/alocação ao ajustar orçamento).
static func preview_turn(
	state: RefCounted,
	catalog: RefCounted,
	multipliers: Dictionary,
	draft_budget: Dictionary = {}
) -> Dictionary:
	return _compute_turn_core(state, catalog, multipliers, draft_budget, false)


static func process_turn(
	state: RefCounted,
	catalog: RefCounted,
	multipliers: Dictionary
) -> Dictionary:
	return _compute_turn_core(state, catalog, multipliers, {}, true)


static func _compute_turn_core(
	state: RefCounted,
	catalog: RefCounted,
	multipliers: Dictionary,
	budget_override: Dictionary,
	mutate_state: bool
) -> Dictionary:
	var country: Dictionary = catalog.get_country(state.player_country_id)
	var resource_output: Dictionary = country.get("resource_output", {}) as Dictionary
	var stockpile: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	var eff_budget: Dictionary = budget_override if not budget_override.is_empty() else state.budget

	var industry: float = float(state.nation.get("industry", 40.0))
	var health: float = float(state.nation.get("health", 50.0))
	var sanitation: float = float(state.nation.get("sanitation", 50.0))
	var research: float = float(state.nation.get("research", 35.0))
	var approval: float = float(state.nation.get("approval", 60.0))
	var pop_index: float = float(state.nation.get("population_index", 50.0))
	var divisions: int = int(state.nation.get("divisions", 4))
	var units_in_service: int = state.get_total_units_in_service()

	var m_econ: float = float(multipliers.get("economy", 1.0))
	var m_health: float = float(multipliers.get("health", 1.0))
	var m_science: float = float(multipliers.get("science", 1.0))
	var cabinet_salary: float = float(multipliers.get("total_salary", 28.0))

	# 1. Resource collection (including Domestic Oil & Synthetic Fuel Industry Program)
	var domestic_oil_bonus: float = get_oil_industry_bonus(int(state.oil_industry_level))
	var ore_gain: float = float(resource_output.get("ore", 10.0)) * (0.70 + 0.006 * industry)
	var oil_gain: float = float(resource_output.get("oil", 6.0)) * (0.80 + 0.004 * industry) + domestic_oil_bonus
	var food_gain: float = float(resource_output.get("food", 10.0)) * (0.75 + 0.005 * sanitation)

	# Bloc logistical support bonus (Era 1 blocs + Alternate History blocs + Era 2/3 Cold War poles)
	var support_level: int = int(state.bloc_alignment_support.get("level", 0))
	var support_bloc: String = str(state.bloc_alignment_support.get("target_bloc", ""))
	var bloc_treasury_aid: float = 0.0
	if support_level >= 1 and not support_bloc.is_empty():
		if support_bloc == "allies" or support_bloc == "pole_alpha":
			bloc_treasury_aid = 8.0
			oil_gain += 2.0
		elif support_bloc == "axis":
			ore_gain += 4.0
			bloc_treasury_aid = 4.0
		elif support_bloc == "comintern" or support_bloc == "pole_beta":
			ore_gain += 3.0
			oil_gain += 3.0
		elif support_bloc == "sovereign_league":
			bloc_treasury_aid = 6.0
			ore_gain += 2.0
			oil_gain += 2.0
		elif support_bloc == "pacific_empire":
			ore_gain += 3.0
			bloc_treasury_aid = 5.0

	# Secret Commercial Pacts ("por baixo dos panos") & Conquered Territory Tributes
	var secret_pact_fees: float = 0.0
	if not state.secret_pacts.is_empty():
		for p_id: String in state.secret_pacts.keys():
			var pact: Dictionary = state.secret_pacts[p_id] as Dictionary
			var r_key: String = str(pact.get("resource", "ore"))
			var amt: float = float(pact.get("amount_per_turn", 8.0))
			secret_pact_fees += float(pact.get("cost_per_turn", 4.0))
			if r_key == "oil":
				oil_gain += amt
			elif r_key == "food":
				food_gain += amt
			else:
				ore_gain += amt

	var tribute_treasury: float = 0.0
	var extractive_count: int = 0
	if not state.conquered_tributes.is_empty():
		for t_id: String in state.conquered_tributes.keys():
			var trib: Dictionary = state.conquered_tributes[t_id] as Dictionary
			ore_gain += float(trib.get("ore", 0.0))
			oil_gain += float(trib.get("oil", 0.0))
			food_gain += float(trib.get("food", 0.0))
			tribute_treasury += float(trib.get("treasury", 5.0))
			if str(trib.get("doctrine", "cooperative")) == "extractive":
				extractive_count += 1

	var occupation_unrest_cost: float = 0.0
	var occupation_unrest_count: int = 0
	if extractive_count > 0:
		var free_garrisons: int = state.get_free_divisions()
		if free_garrisons < extractive_count:
			occupation_unrest_count = extractive_count - free_garrisons
			approval = clampf(approval - 4.0 * float(occupation_unrest_count), 0.0, 100.0)
			if mutate_state:
				state.nation["approval"] = approval
			occupation_unrest_cost = 6.0 * float(occupation_unrest_count)

	# Fuel & food consumption across Tanks, Aircraft, and Ships
	var fleet_fuel_use: float = 0.0
	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		var units: int = int(bp.get("units_in_service", 0))
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		fleet_fuel_use += float(units) * float(stats.get("fuel_use", 2.0))

	var active_prod_orders: int = 0
	var production_cost: float = 0.0
	for order_var: Variant in state.production_queue:
		var order: Dictionary = order_var as Dictionary
		if bool(order.get("paused", false)):
			continue
		active_prod_orders += 1
		production_cost += float(order.get("cost_per_turn", 0.0))

	var oil_use: float = fleet_fuel_use + float(divisions) * 0.45 + float(state.get_active_fronts_count()) * 1.5
	var food_use: float = float(divisions) * 0.60 + pop_index * 0.14
	var ore_use: float = industry * 0.10 + float(active_prod_orders) * 4.0

	var new_ore: float = maxf(0.0, float(stockpile.get("ore", 0.0)) + ore_gain - ore_use)
	var new_oil: float = maxf(0.0, float(stockpile.get("oil", 0.0)) + oil_gain - oil_use)
	var new_food: float = maxf(0.0, float(stockpile.get("food", 0.0)) + food_gain - food_use)

	if mutate_state:
		stockpile["ore"] = roundf(new_ore * 10.0) / 10.0
		stockpile["oil"] = roundf(new_oil * 10.0) / 10.0
		stockpile["food"] = roundf(new_food * 10.0) / 10.0
		state.nation["stockpile"] = stockpile

	# 2. Fiscal calculation (calibrated by DifficultyConfig: 1.20x Easy, 1.00x Medium, 0.88x Hard)
	var rev_mult: float = float(DifficultyConfigScript.get_params(state.difficulty_mode).get("revenue_mult", 1.0))
	var base_tax_revenue: float = (22.0 + 1.35 * industry + 0.45 * pop_index) * (0.65 + 0.005 * approval) * m_econ * rev_mult
	var gross_revenue: float = base_tax_revenue + bloc_treasury_aid + tribute_treasury
	var upkeep: float = (
		0.9 * float(divisions)
		+ 1.8 * float(units_in_service)
		+ 0.22 * (health + sanitation)
		+ cabinet_salary
	)

	var spending_rate: float = float(eff_budget.get("spending_rate", 1.0))
	var operational_budget: float = gross_revenue * spending_rate

	var b_health: float = operational_budget * (float(eff_budget.get("health", 25)) / 100.0)
	var b_industry: float = operational_budget * (float(eff_budget.get("industry", 25)) / 100.0)
	var b_science: float = operational_budget * (float(eff_budget.get("science", 25)) / 100.0)

	# 3. Pillars evolution (Era 2 Cold War gives 1.25x R&D boost; Era 3 gives 1.35x + cyber growth)
	var fronts_penalty: float = 0.8 * float(state.get_active_fronts_count())
	var delta_health: float = ((b_health / 15.0) - 2.1) * m_health - fronts_penalty
	var delta_sanitation: float = ((b_health / 17.0) - 1.8) * m_health

	var ore_factor: float = 1.0 if new_ore >= 4.0 else 0.5
	var delta_industry: float = ((b_industry / 20.0) - 1.4) * m_econ * ore_factor
	var era_rd_mult: float = 1.0 if state.era == 1 else (1.25 if state.era == 2 else 1.35)
	var delta_research: float = ((b_science / 18.0) - 1.1) * m_science * (1.0 if state.era == 1 else 1.15)
	var research_points_gain: float = float(floori(maxf(0.0, b_science * 0.95 * m_science * era_rd_mult)))

	var extra_spend_cost: float = (spending_rate - 1.0) * gross_revenue * 0.90
	var net_treasury: float = gross_revenue - upkeep - extra_spend_cost - production_cost - secret_pact_fees - occupation_unrest_cost

	if mutate_state:
		state.nation["health"] = clampf(health + delta_health, 0.0, 100.0)
		state.nation["sanitation"] = clampf(sanitation + delta_sanitation, 0.0, 100.0)
		state.nation["industry"] = clampf(industry + delta_industry, 0.0, 100.0)
		state.nation["research"] = clampf(research + delta_research, 0.0, 100.0)
		state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + research_points_gain
		if state.era >= 3 and b_science >= 22.0:
			state.cyber_defense_level = clampf(state.cyber_defense_level + 1.8, 0.0, 100.0)
		state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + net_treasury) * 10.0) / 10.0

	var supply_ok: bool = new_oil >= 2.0 and new_food >= 4.0
	return {
		"gross_revenue": roundf(gross_revenue * 10.0) / 10.0,
		"upkeep": roundf(upkeep * 10.0) / 10.0,
		"production_cost": roundf(production_cost * 10.0) / 10.0,
		"net_treasury": roundf(net_treasury * 10.0) / 10.0,
		"occupation_unrest": occupation_unrest_count,
		"domestic_oil_bonus": domestic_oil_bonus,
		"delta_health": roundf(delta_health * 10.0) / 10.0,
		"delta_sanitation": roundf(delta_sanitation * 10.0) / 10.0,
		"delta_industry": roundf(delta_industry * 10.0) / 10.0,
		"delta_research": roundf(delta_research * 10.0) / 10.0,
		"research_points_gain": research_points_gain,
		"ore_delta": roundf((ore_gain - ore_use) * 10.0) / 10.0,
		"oil_delta": roundf((oil_gain - oil_use) * 10.0) / 10.0,
		"food_delta": roundf((food_gain - food_use) * 10.0) / 10.0,
		"supply_factor": 1.0 if supply_ok else 0.65
	}
