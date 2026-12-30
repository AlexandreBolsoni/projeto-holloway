class_name StrategicRoutePlanner
extends RefCounted
## Planejador Determinístico de Distribuição de Instalações & Rotas Aéreas/Navais (v1.7.2 F3):
## - Separa Capacidade Física (SAT-OBB) x Necessidade Estratégica x Capacidade Econômica.
## - Rotas aéreas: LAND_BORDER_PATROL, INTERIOR_COASTAL_PATROL (100% em terra soberana!),
##   INTER_ISLAND_TRANSIT (trânsito internacional sobre mar aberto sem cruzar estrangeiros),
##   INTERIOR_SAFE_CORRIDOR e TACTICAL_AIR_READINESS_SYMBOL para microestados.
## - Rotas navais: cadeia portuária de 5 elos + NAVIGABLE_WATER (EDT_ocean >= 2.0, folga real 0.05172 u).

const GeographicTopologyServiceScript = preload("res://core/geographic_topology_service.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")

const AIR_MISSION_LAND_BORDER: String = "LAND_BORDER_PATROL"
const AIR_MISSION_INTERIOR_COASTAL: String = "INTERIOR_COASTAL_PATROL"
const AIR_MISSION_INTER_ISLAND: String = "INTER_ISLAND_TRANSIT"
const AIR_MISSION_INTERIOR_CORRIDOR: String = "INTERIOR_SAFE_CORRIDOR"
const AIR_MISSION_COMPACT_CAP: String = "COMPACT_CAP_CIRCUIT"
const AIR_MISSION_TACTICAL_SYMBOL: String = "TACTICAL_AIR_READINESS_SYMBOL"


## Política Determinística de Quantidade de Instalações (Seção 8.4 v1.7.2):
## N_final_k = min(C_phys_k, N_strat_k, C_econ_k). O porte do país define a presença mínima e o tamanho
## das bases; a força militar e a indústria somam bases, então uma potência tem mais do que um país
## de mesmo tamanho com exército menor.
const TERRITORIAL_PRESENCE: Dictionary = {
	"micro": {"depot": 2, "airbase": 1, "naval": 1, "support": 1},
	"small": {"depot": 3, "airbase": 1, "naval": 1, "support": 1},
	"medium": {"depot": 3, "airbase": 2, "naval": 1, "support": 1},
	"large": {"depot": 4, "airbase": 2, "naval": 2, "support": 2}
}


static func get_size_tier(area_cells: int) -> String:
	if area_cells < 70:
		return "micro"
	if area_cells < 300:
		return "small"
	return "medium" if area_cells < 1000 else "large"


static func compute_facility_targets(
	nation: Dictionary,
	country_topo: Dictionary,
	sea_zones_count: int = 1
) -> Dictionary:
	var is_coastal: bool = bool(nation.get("is_coastal", true))
	var ind: float = float(nation.get("industry", 50.0))
	var tr: float = float(nation.get("treasury", 100.0))
	var area_cells: int = int(country_topo.get("area_cells", 0))
	var presence: Dictionary = TERRITORIAL_PRESENCE[get_size_tier(area_cells)] as Dictionary
	var k_sig: int = maxi(1, int(country_topo.get("significant_components", 1)))

	var fs: Dictionary = nation.get("force_structure", {}) as Dictionary
	var n_inf: int = int(fs.get("infantry_divisions", int(nation.get("divisions", 4))))
	var n_arm: int = int(fs.get("armored_divisions", 0))
	var n_air: int = int(fs.get("air_wings", 0))
	var n_nav: int = int(fs.get("naval_squadrons", 0)) if is_coastal else 0

	var ai_pool: Dictionary = fs.get("ai_equipment_pool", {}) as Dictionary
	var a_tank: int = int((ai_pool.get("tank", {}) as Dictionary).get("operational", 0))
	var a_air: int = int((ai_pool.get("aircraft", {}) as Dictionary).get("operational", 0))
	var a_ship: int = int((ai_pool.get("ship", {}) as Dictionary).get("operational", 0))

	# 1. Capacidade Física (candidatos efetivamente aprovados no SAT-OBB!)
	var c_phys_depot: int = (country_topo.get("depot_sites", []) as Array).size()
	var c_phys_air: int = (country_topo.get("airbase_sites", []) as Array).size()
	var c_phys_nav: int = 0 if not is_coastal else (country_topo.get("naval_sites", []) as Array).size()
	var c_phys_support: int = (country_topo.get("support_sites", []) as Array).size()

	# 2. Necessidade Estratégica
	var n_strat_depot: int = 0
	if n_inf + n_arm > 0:
		var by_force: int = int(presence["depot"]) + maxi(0, int(floorf((float(n_inf) + 1.5 * float(n_arm) + 0.25 * float(a_tank) - 5.0) / 3.0)))
		var by_geo: int = mini(k_sig, 2) + int(floorf(sqrt(float(maxi(1, area_cells))) / 28.0))
		n_strat_depot = clampi(maxi(by_force, by_geo), 1, 8)

	var n_strat_air: int = 0
	if n_air > 0 or a_air > 0:
		n_strat_air = clampi(int(presence["airbase"]) + maxi(0, maxi(n_air, int(ceilf(float(a_air) / 3.0))) - 1), 1, 5)

	var n_strat_nav: int = 0
	# Todo país com litoral mantém ao menos um porto, mesmo sem esquadra formada
	if is_coastal and n_inf + n_arm + n_air + n_nav + a_ship > 0:
		var by_sea: int = mini(maxi(1, sea_zones_count), 2 if n_nav >= 2 else 1)
		n_strat_nav = clampi(maxi(by_sea, int(presence["naval"]) + maxi(0, maxi(n_nav, int(ceilf(float(a_ship) / 2.0))) - 1)), 1, 5)

	var n_strat_support: int = 0
	if n_inf + n_arm + n_air > 0:
		n_strat_support = clampi(int(presence["support"]) + int(floorf(float(n_air + n_arm) / 2.0)), 1, 6)

	# 3. Capacidade Econômica
	var c_econ_depot: int = clampi(2 + int(floorf(ind / 16.0)), 2, 8)
	var c_econ_air: int = clampi(int(floorf((ind + 10.0) / 20.0)), 1, 5)
	var c_econ_nav: int = 0 if not is_coastal else clampi(int(floorf((ind + 10.0) / 22.0)), 1, 5)
	var c_econ_support: int = clampi(int(floorf((ind + 5.0) / 18.0)), 1, 6)
	var b_econ_total: int = clampi(3 + int(floorf(ind / 7.0)) + int(floorf(maxf(0.0, tr - 40.0) / 60.0))
		+ int(floorf(float(n_inf + n_arm + n_air + n_nav) / 5.0)), 3, 24)

	var f_depot: int = mini(c_phys_depot, mini(n_strat_depot, c_econ_depot))
	var f_air: int = mini(c_phys_air, mini(n_strat_air, c_econ_air))
	var f_nav: int = mini(c_phys_nav, mini(n_strat_nav, c_econ_nav))
	var f_support: int = mini(c_phys_support, mini(n_strat_support, c_econ_support))

	# Garante teto econômico combinado sem zerar a base principal quando existe força ativa
	while f_depot + f_air + f_nav + f_support > b_econ_total:
		if f_support > 0 and f_support >= mini(f_depot, 2):
			f_support -= 1
		elif f_depot >= f_air and f_depot >= f_nav and f_depot > 1:
			f_depot -= 1
		elif f_air >= f_nav and f_air > 1:
			f_air -= 1
		elif f_nav > 1:
			f_nav -= 1
		else:
			break

	var use_compact_symbol: bool = (c_phys_depot == 0 and c_phys_air == 0 and (n_inf + n_arm + n_air > 0))
	return {
		"depot": f_depot,
		"airbase": f_air,
		"naval": f_nav,
		"support": f_support,
		"use_compact_symbol": use_compact_symbol,
		"physical_caps": {"depot": c_phys_depot, "airbase": c_phys_air, "naval": c_phys_nav, "support": c_phys_support},
		"strategic_needs": {"depot": n_strat_depot, "airbase": n_strat_air, "naval": n_strat_nav, "support": n_strat_support},
		"economic_caps": {"depot": c_econ_depot, "airbase": c_econ_air, "naval": c_econ_nav, "support": c_econ_support, "total": b_econ_total}
	}


## `excluded_kinds` deixa de fora instalações que ainda não existem na época (ex.: heliporto em 1938).
static func get_country_plan(mode: String, country_id: String, nation: Dictionary = {}, sea_zones_count: int = 1, excluded_kinds: Array = []) -> Dictionary:
	var cache: Dictionary = GeographicTopologyServiceScript.get_prebaked_topology_cache()
	var mode_dict: Dictionary = cache.get(mode, {}) as Dictionary
	var c_topo: Dictionary = mode_dict.get(country_id.to_lower(), {}) as Dictionary
	if c_topo.is_empty():
		return {}
	var targets: Dictionary = compute_facility_targets(nation, c_topo, sea_zones_count) if not nation.is_empty() else {
		"depot": mini(1, (c_topo.get("depot_sites", []) as Array).size()),
		"airbase": mini(1, (c_topo.get("airbase_sites", []) as Array).size()),
		"naval": mini(1, (c_topo.get("naval_sites", []) as Array).size()),
		"support": 0,
		"use_compact_symbol": (c_topo.get("depot_sites", []) as Array).is_empty()
	}
	var depots: Array = (c_topo.get("depot_sites", []) as Array).slice(0, int(targets["depot"]))
	var airbases: Array = (c_topo.get("airbase_sites", []) as Array).slice(0, int(targets["airbase"]))
	var navals: Array = (c_topo.get("naval_sites", []) as Array).slice(0, int(targets["naval"]))
	var supports: Array = (c_topo.get("support_sites", []) as Array).filter(
		func(site: Variant) -> bool: return not excluded_kinds.has(str((site as Dictionary).get("kind", "")))
	).slice(0, int(targets["support"]))
	return {
		"country_id": country_id,
		"size_tier": get_size_tier(int(c_topo.get("area_cells", 0))),
		"area_cells": int(c_topo.get("area_cells", 0)),
		"polylabel_px": c_topo.get("polylabel_px", [1024.0, 512.0]),
		"targets": targets,
		"depots": depots,
		"airbases": airbases,
		"navals": navals,
		"supports": supports,
		"air_patrol_mission": str(c_topo.get("air_patrol_mission", AIR_MISSION_TACTICAL_SYMBOL)),
		"air_patrol_waypoints_px": c_topo.get("air_patrol_waypoints_px", []),
		"naval_patrol_waypoints_px": c_topo.get("naval_patrol_waypoints_px", []),
		"use_compact_symbol": bool(targets["use_compact_symbol"])
	}
