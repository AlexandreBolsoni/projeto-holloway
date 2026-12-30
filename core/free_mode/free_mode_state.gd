class_name FreeModeState
extends RefCounted
## Estado Completo e Persistência Independente do MODO LIVRE (Sandbox Geopolítico Contemporâneo):
## - 36 nações autônomas em paz inicial (tensões 5–25), totalmente isolado do Modo História.
## - Save atômico exclusivo em user://saves/free_mode_autosave.json (.tmp + .bak + SHA-256).

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")

const NATIONS_DATA_PATH: String = "res://data/free_mode_nations.json"
const MINISTERS_DATA_PATH: String = "res://data/ministers.json"
const DEFAULT_SAVE_PATH: String = "user://saves/free_mode_autosave.json"
const CURRENT_SCHEMA_VERSION: int = 2
const MINISTRIES_ORDER: Array[String] = ["defense", "economy", "health", "science"]

static var _cached_ministers_by_id: Dictionary = {}

var schema_version: int = CURRENT_SCHEMA_VERSION
var campaign_id: String = ""
var era: int = 3
var turn: int = 1
var year: int = 2026
var quarter: int = 1
var current_week: int = 1
var rng_state: int = 202601
var difficulty_mode: String = "medium"
var global_tension: float = 15.0

var player_country_id: String = "bra"
var nation: Dictionary = {}             # Espelho sincronizado de nations[player_country_id] para WorkshopTab/CabinetTab/ForceInspector
var player_cabinet: Dictionary = {}
var cabinet: Dictionary = {}            # Alias de player_cabinet para CabinetSystem/CabinetTab/WorkshopTab
var budget: Dictionary = {
	"defense": 25,
	"industry": 25,
	"health": 25,
	"science": 25,
	"spending_rate": 1.0
}
var oil_industry_level: int = 0
var unlocked_part_ids: Array = []       # Usado por WeaponDesigner & WorkshopTab
var unlocked_parts: Array = []          # Alias legado de unlocked_part_ids
var blueprints: Array = []
var production_queue: Array = []
var auto_production_rules: Array = []
var auto_recruit_config: Dictionary = {
	"enabled": false,
	"target_divisions": 12,
	"min_treasury_reserve": 40.0
}
var arsenal: Dictionary = {"tank": 2, "aircraft": 1, "helicopter": 0, "ship": 1}
var fronts: Array = []                  # Frentes do jogador sincronizadas de active_wars
var ai_nations: Dictionary = {}         # Espelho para CabinetSystem.analyze_global_context
var ai_wars: Array = []                 # Espelho para CabinetSystem.analyze_global_context
var countries_ai: Dictionary = {}       # Compatibilidade para exportação de unidades obsoletas
var player_bloc: String = "neutral"
var bloc_alignment_support: Dictionary = {}
var conquered_tributes: Array = []
var cyber_defense_level: float = 68.0
var is_peace_phase: bool = false
var mastery_level: int = 0
var secret_pacts: Array = []
var war_exhaustion_turns: int = 0
var weekly_challenge_meta: Variant = null
var completed_megaproject_counts: Dictionary = {}
var active_megaproject: Variant = null
var next_blueprint_seq: int = 1
var next_order_seq: int = 1
var pending_free_event: Variant = null
var recent_free_event_ids: Array = []
var story_tags: Array = []                # Memória narrativa dos arcos 2026+ para os 8 Epílogos
var seen_storylet_ids: Array = []         # IDs de storylets já apresentados nesta campanha
var triggered_ending_ids: Array = []      # Marcos/finais já celebrados (evita repetição no sandbox infinito)
var pending_ending: Variant = null        # Epílogo aguardando exibição no modal do FreeModeShell
var homeland_recaptured: bool = false     # Verdadeiro quando o jogador reconquista sua própria capital!
var last_turn_report: Variant = null
var active_diplomatic_flights: Array = [] # Rotas diplomáticas 3D em voo no mapa vivo

var nations: Dictionary = {}            # cid -> Dictionary
var territories: Dictionary = {}        # tid -> Dictionary (owner_id, original_owner_id, garrison_divisions, unrest, ...)
var bilateral_tension: Dictionary = {}  # "a|b" (sorted) -> float (0..100)
var treaties: Array = []                # Array[Dictionary]
var military_access_authorizations: Array = [] # GEO-2: Corredores de passagem militar operacionais
var pending_ai_proposals: Array = []    # Array[Dictionary]
var active_wars: Array = []             # Array[Dictionary]
var pending_war_reports: Array = []     # Desfechos ocorridos durante as semanas, exibidos no relatório do trimestre
var intrigue_cooldowns: Dictionary = {}
var recent_events: Array = []           # Latest headlines (capped at 40)
var ai_decision_counts: Dictionary = {} # Telemetry for tests/HUD
var triggered_twists: Array = []        # IDs of the 10 Free Mode twists already triggered

var next_treaty_seq: int = 1
var next_access_seq: int = 1
var next_proposal_seq: int = 1
var next_war_seq: int = 1

var instigated_wars_count: int = 0
var exposed_false_flags_count: int = 0
var arms_sales_wars_fed: int = 0
var peak_territory_share: float = 0.0
var overstretch_index: float = 0.0
var overstretch_warning_turns: int = 0
var coalition_warning_turns: int = 0
var active_coalition_ids: Array = []
var critical_approval_turns: int = 0
var critical_bankruptcy_turns: int = 0
var espionage_level: float = 20.0
var game_over: bool = false
var victory_completed: bool = false
var ending_record: Variant = null
var last_autosave_reason: String = "início"


static func load_nations_catalog() -> Array:
	if not FileAccess.file_exists(NATIONS_DATA_PATH):
		return []
	var f: FileAccess = FileAccess.open(NATIONS_DATA_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var raw_list: Array = (parsed as Dictionary).get("nations", []) as Array
	var out: Array = []
	for item_v: Variant in raw_list:
		if typeof(item_v) == TYPE_DICTIONARY:
			out.append((item_v as Dictionary).duplicate(true))
	return out


static func get_nation_template(nation_id: String, catalog_nations: Array = []) -> Dictionary:
	var list: Array = catalog_nations if not catalog_nations.is_empty() else load_nations_catalog()
	for n_v: Variant in list:
		var n: Dictionary = n_v as Dictionary
		if str(n.get("id", "")) == nation_id:
			return n.duplicate(true)
	return {}


static func pair_key(country_a: String, country_b: String) -> String:
	return "%s|%s" % [country_a, country_b] if country_a <= country_b else "%s|%s" % [country_b, country_a]


static func load_ministers_by_id() -> Dictionary:
	if not _cached_ministers_by_id.is_empty():
		return _cached_ministers_by_id
	if not FileAccess.file_exists(MINISTERS_DATA_PATH):
		return {}
	var f: FileAccess = FileAccess.open(MINISTERS_DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_ARRAY:
		return {}
	var by_id: Dictionary = {}
	for item_v: Variant in (parsed as Array):
		if typeof(item_v) == TYPE_DICTIONARY:
			var md: Dictionary = (item_v as Dictionary).duplicate(true)
			var mid: String = str(md.get("id", ""))
			if not mid.is_empty():
				by_id[mid] = md
	_cached_ministers_by_id = by_id
	return _cached_ministers_by_id


static func generate_random_valid_cabinet(rng: RefCounted, existing_cabinet: Dictionary = {}) -> Dictionary:
	var ministers_map: Dictionary = load_ministers_by_id()
	var result: Dictionary = {}
	var local_rng: RefCounted = rng if rng != null else SeededRngScript.new(202601)

	for ministry: String in MINISTRIES_ORDER:
		if existing_cabinet.has(ministry) and typeof(existing_cabinet[ministry]) == TYPE_DICTIONARY:
			var cur_slot: Dictionary = (existing_cabinet[ministry] as Dictionary).duplicate(true)
			var cur_mid: String = str(cur_slot.get("minister_id", ""))
			if ministers_map.has(cur_mid) and str((ministers_map[cur_mid] as Dictionary).get("ministry", "")) == ministry:
				var m_cur: Dictionary = ministers_map[cur_mid] as Dictionary
				var base_loy: float = float(cur_slot.get("current_loyalty", cur_slot.get("loyalty", m_cur.get("loyalty", 72.0))))
				cur_slot["current_loyalty"] = base_loy
				cur_slot["loyalty"] = base_loy
				cur_slot["engagement"] = float(cur_slot.get("engagement", m_cur.get("popular_engagement", 60.0)))
				cur_slot["cooldown_turns"] = int(cur_slot.get("cooldown_turns", 0))
				result[ministry] = cur_slot
				continue

		var pool: Array[Dictionary] = []
		var ids_sorted: Array = ministers_map.keys()
		ids_sorted.sort()
		for k_v: Variant in ids_sorted:
			var md: Dictionary = ministers_map[k_v] as Dictionary
			if str(md.get("ministry", "")) != ministry:
				continue
			var eras_arr: Array = md.get("era_availability", [1, 2, 3]) as Array
			var supports_era3: bool = eras_arr.is_empty()
			for ev: Variant in eras_arr:
				if int(ev) == 3:
					supports_era3 = true
					break
			if supports_era3:
				pool.append(md)

		if not pool.is_empty():
			var pick_idx: int = int(local_rng.call("next_range_int", 0, pool.size() - 1))
			var chosen: Dictionary = pool[pick_idx]
			var loy_val: float = float(chosen.get("loyalty", 72.0))
			result[ministry] = {
				"minister_id": str(chosen.get("id", "")),
				"current_loyalty": loy_val,
				"loyalty": loy_val,
				"engagement": float(chosen.get("popular_engagement", 60.0)),
				"cooldown_turns": 0
			}
	return result


func ensure_valid_cabinet() -> bool:
	var ministers_map: Dictionary = load_ministers_by_id()
	var needs_fix: bool = false
	for ministry: String in MINISTRIES_ORDER:
		if not player_cabinet.has(ministry) or typeof(player_cabinet[ministry]) != TYPE_DICTIONARY:
			needs_fix = true
			break
		var slot: Dictionary = player_cabinet[ministry] as Dictionary
		var mid: String = str(slot.get("minister_id", ""))
		if not ministers_map.has(mid) or str((ministers_map[mid] as Dictionary).get("ministry", "")) != ministry or not slot.has("current_loyalty"):
			needs_fix = true
			break
	if not needs_fix:
		cabinet = player_cabinet
		return false

	var rng_fix: RefCounted = SeededRngScript.new(maxi(1, absi(rng_state) + turn * 97))
	player_cabinet = generate_random_valid_cabinet(rng_fix, player_cabinet)
	cabinet = player_cabinet
	rng_state = rng_fix.state
	return true


static func create_new(
	p_country_id: String = "bra",
	p_seed: int = 202601,
	p_difficulty: String = "medium",
	p_cabinet: Dictionary = {}
) -> RefCounted:
	var script_res: Script = load("res://core/free_mode/free_mode_state.gd") as Script
	var st: RefCounted = script_res.new()
	var list: Array = load_nations_catalog()
	var rng: RefCounted = SeededRngScript.new(p_seed)

	st.rng_state = p_seed
	st.difficulty_mode = p_difficulty
	st.turn = 1
	st.year = 2026
	st.quarter = 1
	st.campaign_id = "free_%s_%d" % [p_country_id, p_seed]

	var valid_ids: Array[String] = []
	for n_v: Variant in list:
		var n_def: Dictionary = n_v as Dictionary
		var cid: String = str(n_def.get("id", ""))
		if cid.is_empty():
			continue
		valid_ids.append(cid)
		var ss: Dictionary = (n_def.get("starting_stats", {}) as Dictionary).duplicate(true)
		var stock: Dictionary = (ss.get("stockpile", {"ore": 20.0, "oil": 20.0, "food": 24.0}) as Dictionary).duplicate(true)
		var ro: Dictionary = (n_def.get("resource_output", {"ore": 10.0, "oil": 10.0, "food": 12.0}) as Dictionary).duplicate(true)
		var start_divs: int = maxi(3, int(ss.get("divisions", 6)))

		st.nations[cid] = {
			"id": cid,
			"iso_a3": str(n_def.get("iso_a3", cid.to_upper())),
			"map_index": int(n_def.get("map_index", valid_ids.size())),
			"name": str(n_def.get("name", cid.to_upper())),
			"region": str(n_def.get("region", "americas")),
			"region_label": str(n_def.get("region_label", "Global")),
			"archetype": str(n_def.get("archetype", "pragmatist")),
			"is_coastal": bool(n_def.get("is_coastal", true)),
			"map_color": str(n_def.get("map_color", "#4A7AC2")),
			"neighbors": (n_def.get("neighbors", []) as Array).duplicate(true),
			"description": str(n_def.get("description", "")),
			"treasury": float(ss.get("treasury", 120.0)),
			"industry": float(ss.get("industry", 55.0)),
			"health": float(ss.get("health", 62.0)),
			"sanitation": float(ss.get("sanitation", 60.0)),
			"research": float(ss.get("research", 52.0)),
			"research_points": 25.0,
			"approval": float(ss.get("approval", 62.0)),
			"divisions": start_divs,
			"stockpile": stock,
			"resource_output": ro,
			"legitimacy": 72.0,
			"fear": 12.0,
			"pact_breaker_count": 0,
			"is_eliminated": false
		}

		# Allocate ~60% of starting divisions directly to homeland garrison so borders start defended
		var init_garrison: int = maxi(2, int(floori(float(start_divs) * 0.6)))
		st.territories[cid] = {
			"id": cid,
			"name": str(n_def.get("name", cid.to_upper())),
			"map_index": int(n_def.get("map_index", valid_ids.size())),
			"original_owner_id": cid,
			"owner_id": cid,
			"garrison_divisions": init_garrison,
			"unrest": 0.0,
			"is_capital": true,
			"strategic_value": roundf((float(ss.get("industry", 50.0)) * 0.6 + float(ro.get("oil", 8.0)) + float(ro.get("ore", 8.0))) * 10.0) / 10.0
		}

	st.player_country_id = p_country_id if st.nations.has(p_country_id) else (valid_ids[0] if not valid_ids.is_empty() else "bra")
	st.player_cabinet = generate_random_valid_cabinet(rng, p_cabinet)
	st.cabinet = st.player_cabinet
	st.era = 3
	st.current_week = 1
	st.oil_industry_level = 0
	st.unlocked_part_ids = [
		"ch_light_riveted", "ch_medium_welded", "eng_gas_inline", "eng_diesel_v8",
		"arm_thin_plate", "arm_sloped_steel", "wpn_37mm_rapid", "wpn_75mm_medium",
		"af_wooden_monocoque", "af_aluminum_fighter", "aeng_piston_prop", "aeng_turbocharged",
		"aav_optical_sight", "aav_radio_nav", "apay_autocannon_20mm", "apay_bombload_500kg",
		"sh_corvette_hull", "sh_cruiser_hull", "sprop_steam_boiler", "sprop_diesel_marine",
		"sarm_deck_steel", "sarm_belt_medium", "swpn_dual_120mm", "swpn_torpedo_tubes"
	]
	HelicopterProgramScript.grant_starter_parts(st.unlocked_part_ids)
	st.unlocked_parts = st.unlocked_part_ids
	var pn_init: Dictionary = st.nations.get(st.player_country_id, {}) as Dictionary
	var is_coastal_p: bool = bool(pn_init.get("is_coastal", true))
	st.blueprints = [
		{
			"id": "bp_1",
			"name": "Blindado Padrão Nacional",
			"vehicle_type": "tank",
			"era_designed": 3,
			"parts": {"chassis": "ch_medium_welded", "engine": "eng_diesel_v8", "armor": "arm_sloped_steel", "armament": "wpn_75mm_medium"},
			"chassis_id": "ch_medium_welded",
			"engine_id": "eng_diesel_v8",
			"armor_id": "arm_sloped_steel",
			"armament_id": "wpn_75mm_medium",
			"created_turn": 1,
			"stats": {"parts_cost": 46, "production_turns": 2, "firepower": 54, "defense": 48, "hp": 90, "mobility": 22, "fuel_use": 2, "combat_score": 52.0},
			"units_in_service": 2,
			"archived": false
		},
		{
			"id": "bp_2",
			"name": "Caça Interceptador Nacional",
			"vehicle_type": "aircraft",
			"era_designed": 3,
			"parts": {"airframe": "af_aluminum_fighter", "engine": "aeng_turbocharged", "avionics": "aav_radio_nav", "payload": "apay_autocannon_20mm"},
			"created_turn": 1,
			"stats": {"parts_cost": 50, "production_turns": 2, "firepower": 52, "defense": 40, "hp": 72, "mobility": 30, "fuel_use": 2, "combat_score": 54.0},
			"units_in_service": 1,
			"archived": false
		}
	]
	if is_coastal_p:
		st.blueprints.append({
			"id": "bp_3",
			"name": "Fragata de Escolta Nacional",
			"vehicle_type": "ship",
			"era_designed": 3,
			"parts": {"hull": "sh_corvette_hull", "propulsion": "sprop_diesel_marine", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"},
			"created_turn": 1,
			"stats": {"parts_cost": 48, "production_turns": 2, "firepower": 50, "defense": 44, "hp": 90, "mobility": 20, "fuel_use": 2, "combat_score": 50.0},
			"units_in_service": 1,
			"archived": false
		})
	st.next_blueprint_seq = st.blueprints.size() + 1
	st.production_queue = []
	st.auto_production_rules = []
	st.auto_recruit_config = {"enabled": false, "target_divisions": 12, "min_treasury_reserve": 40.0}
	st.arsenal = {"tank": 2, "aircraft": 1, "helicopter": 0, "ship": 1 if is_coastal_p else 0}
	for cid_oob: String in valid_ids:
		var nd_o: Dictionary = st.nations[cid_oob] as Dictionary
		MilitaryOobSystemScript.ensure_nation_oob(
			nd_o, cid_oob, "free_mode", bool(nd_o.get("is_coastal", true)),
			st.territories, st.active_wars, false, 3
		)
		st.nations[cid_oob] = nd_o
	if st.nations.has(st.player_country_id):
		var pn_o: Dictionary = st.nations[st.player_country_id] as Dictionary
		MilitaryOobSystemScript.rebalance_equipment_allocations(pn_o, st.blueprints, 3, st.territories, st.active_wars, st.bilateral_tension, st.player_country_id)
		st.nations[st.player_country_id] = pn_o
	st.sync_views()

	# Initialize peaceful contemporary bilateral tensions (strictly 5.0..25.0!)
	var explicit_map: Dictionary = {}
	for n_v2: Variant in list:
		var nd2: Dictionary = n_v2 as Dictionary
		var id_a: String = str(nd2.get("id", ""))
		var it_d: Dictionary = nd2.get("initial_tensions", {}) as Dictionary
		for id_b_v: Variant in it_d.keys():
			var id_b: String = str(id_b_v)
			if st.nations.has(id_a) and st.nations.has(id_b) and id_a != id_b:
				var pk: String = pair_key(id_a, id_b)
				explicit_map[pk] = clampf(float(it_d[id_b]), 5.0, 25.0)

	for i: int in range(valid_ids.size()):
		for j: int in range(i + 1, valid_ids.size()):
			var ka: String = valid_ids[i]
			var kb: String = valid_ids[j]
			var pk2: String = pair_key(ka, kb)
			if explicit_map.has(pk2):
				st.bilateral_tension[pk2] = float(explicit_map[pk2])
			else:
				var base_t: float = 8.0 + roundf(rng.next_float() * 10.0)
				st.bilateral_tension[pk2] = clampf(base_t, 5.0, 25.0)

	st.rng_state = rng.state
	st.peak_territory_share = 1.0 / maxf(1.0, float(st.territories.size()))
	return st


func get_date_label() -> String:
	return "%d T%d" % [year, quarter]


func sync_views() -> void:
	cabinet = player_cabinet
	unlocked_parts = unlocked_part_ids
	if nations.has(player_country_id):
		nation = nations[player_country_id] as Dictionary
	# Sync arsenal counts from blueprints in service
	var tk_c: int = 0
	var ac_c: int = 0
	var he_c: int = 0
	var sh_c: int = 0
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var u: int = int(bp.get("units_in_service", 0))
		var vt: String = str(bp.get("vehicle_type", "tank"))
		if vt == "tank":
			tk_c += u
		elif vt == "aircraft":
			ac_c += u
		elif vt == "helicopter":
			he_c += u
		elif vt == "ship":
			sh_c += u
	arsenal = {"tank": tk_c, "aircraft": ac_c, "helicopter": he_c, "ship": sh_c}

	# Sync fronts, ai_wars & ai_nations views for Story-Mode widgets (CabinetTab, WorkshopTab, ForceInspector, EconomySystem)
	fronts.clear()
	ai_wars.clear()
	var peak_t: float = 15.0
	var war_partners: Dictionary = {}
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att: String = str(w.get("attacker_id", ""))
		var def_i: String = str(w.get("defender_id", ""))
		if att == player_country_id or def_i == player_country_id:
			var opp: String = def_i if att == player_country_id else att
			war_partners[opp] = true
			fronts.append({
				"id": str(w.get("id", "")),
				"opponent_country_id": opp,
				"target_territory_id": str(w.get("target_territory_id", "")),
				"name": get_nation_name(str(w.get("target_territory_id", ""))),
				"progress": float(w.get("progress", 0.0)),
				"player_divisions_assigned": int(w.get("attacker_divisions", 0)) if att == player_country_id else get_total_garrison_assigned(player_country_id),
				"status": "active"
			})
			peak_t = maxf(peak_t, 72.0)
		else:
			ai_wars.append({
				"attacker_id": att,
				"defender_id": def_i,
				"status": "active"
			})

	countries_ai.clear()
	ai_nations.clear()
	for cid_v: Variant in nations.keys():
		var cid: String = str(cid_v)
		if cid == player_country_id:
			continue
		var t_p: float = get_tension(player_country_id, cid)
		peak_t = maxf(peak_t, t_p)
		var ai_entry: Dictionary = {
			"id": cid,
			"bloc": "neutral",
			"relation_to_player": clampf(roundf((50.0 - t_p) * 1.4), -100.0, 100.0),
			"at_war_with_player": bool(war_partners.get(cid, false)),
			"alignment": "neutral",
			"military_power": float((nations[cid] as Dictionary).get("divisions", 5)) * 12.0
		}
		countries_ai[cid] = ai_entry
		ai_nations[cid] = ai_entry
	global_tension = clampf(peak_t, 5.0, 100.0)


func commit_nation_view() -> void:
	if nations.has(player_country_id) and not nation.is_empty():
		nations[player_country_id] = nation
	player_cabinet = cabinet
	unlocked_part_ids = unlocked_parts
	sync_views()


func get_era_deprecation_factor(_era_designed: int = 3) -> float:
	# No Modo Livre contemporâneo todos os modelos da Oficina operam a 100% sem obsolescência histórica
	return 1.0


func get_free_divisions() -> int:
	return get_unassigned_divisions(player_country_id)


func get_total_assigned_divisions() -> int:
	return get_total_garrison_assigned(player_country_id) + get_divisions_in_active_wars(player_country_id)


func get_total_units_in_service(vehicle_type: String = "") -> int:
	var total: int = 0
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if vehicle_type.is_empty() or str(bp.get("vehicle_type", "tank")) == vehicle_type:
			total += int(bp.get("units_in_service", 0))
	return total


func get_active_fronts_count() -> int:
	var c: int = 0
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and (str(w.get("attacker_id", "")) == player_country_id or str(w.get("defender_id", "")) == player_country_id):
			c += 1
	return c


func get_arsenal_combat_bonus() -> float:
	var bp_bonus: float = 0.0
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var u: int = int(bp.get("units_in_service", 0))
		if u <= 0:
			continue
		var st_d: Dictionary = bp.get("stats", {}) as Dictionary
		var cs: float = maxf(30.0, float(st_d.get("combat_score", 45.0)))
		bp_bonus += float(u) * (cs * 0.055)
	if bp_bonus > 0.0:
		return clampf(bp_bonus, 0.0, 120.0)
	var tk: float = float(arsenal.get("tank", 0))
	var ac: float = float(arsenal.get("aircraft", 0))
	var he: float = float(arsenal.get("helicopter", 0))
	var sh: float = float(arsenal.get("ship", 0))
	return clampf(tk * 2.2 + ac * 2.8 + he * 2.6 + sh * 2.4, 0.0, 90.0)


func get_tension(country_a: String, country_b: String) -> float:
	if country_a == country_b or country_a.is_empty() or country_b.is_empty():
		return 0.0
	return float(bilateral_tension.get(pair_key(country_a, country_b), 12.0))


func set_tension(country_a: String, country_b: String, value: float) -> float:
	if country_a == country_b or country_a.is_empty() or country_b.is_empty():
		return 0.0
	var clamped: float = clampf(roundf(value * 10.0) / 10.0, 0.0, 100.0)
	bilateral_tension[pair_key(country_a, country_b)] = clamped
	return clamped


func shift_tension(country_a: String, country_b: String, delta: float) -> float:
	return set_tension(country_a, country_b, get_tension(country_a, country_b) + delta)


func get_nation_name(country_id: String) -> String:
	if nations.has(country_id):
		return str((nations[country_id] as Dictionary).get("name", country_id.to_upper()))
	return country_id.to_upper()


func get_owned_territories(country_id: String) -> Array[String]:
	var out: Array[String] = []
	for tid_v: Variant in territories.keys():
		var tid: String = str(tid_v)
		var td: Dictionary = territories[tid] as Dictionary
		if str(td.get("owner_id", "")) == country_id:
			out.append(tid)
	out.sort()
	return out


func get_total_garrison_assigned(country_id: String) -> int:
	var total: int = 0
	for tid_v: Variant in territories.keys():
		var td: Dictionary = territories[tid_v] as Dictionary
		if str(td.get("owner_id", "")) == country_id:
			total += int(td.get("garrison_divisions", 0))
	return total


func get_divisions_in_active_wars(country_id: String) -> int:
	var total: int = 0
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) == country_id:
			total += int(w.get("attacker_divisions", 0))
	return total


func get_unassigned_divisions(country_id: String = "") -> int:
	var eff_id: String = player_country_id if country_id.is_empty() else country_id
	if not nations.has(eff_id):
		return 0
	var total_divs: int = int((nations[eff_id] as Dictionary).get("divisions", 0))
	return maxi(0, total_divs - get_total_garrison_assigned(eff_id) - get_divisions_in_active_wars(eff_id))


func push_event(msg: String) -> void:
	if msg.strip_edges().is_empty():
		return
	recent_events.insert(0, "[%s] %s" % [get_date_label(), msg])
	if recent_events.size() > 40:
		recent_events.resize(40)


func compute_global_tension() -> float:
	var active_w: int = 0
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active":
			active_w += 1
	var sum_t: float = 0.0
	var cnt_t: int = 0
	for tv: Variant in bilateral_tension.values():
		sum_t += float(tv)
		cnt_t += 1
	var avg_t: float = (sum_t / float(cnt_t)) if cnt_t > 0 else 15.0
	global_tension = clampf(roundf((avg_t + float(active_w) * 7.5) * 10.0) / 10.0, 5.0, 100.0)
	return global_tension


func to_dict() -> Dictionary:
	compute_global_tension()
	return {
		"schema_version": schema_version,
		"campaign_id": campaign_id,
		"turn": turn,
		"year": year,
		"quarter": quarter,
		"current_week": current_week,
		"rng_state": rng_state,
		"difficulty_mode": difficulty_mode,
		"player_country_id": player_country_id,
		"player_cabinet": player_cabinet.duplicate(true),
		"budget": budget.duplicate(true),
		"oil_industry_level": oil_industry_level,
		"unlocked_part_ids": unlocked_part_ids.duplicate(true),
		"unlocked_parts": unlocked_part_ids.duplicate(true),
		"blueprints": blueprints.duplicate(true),
		"production_queue": production_queue.duplicate(true),
		"auto_production_rules": auto_production_rules.duplicate(true),
		"auto_recruit_config": auto_recruit_config.duplicate(true),
		"arsenal": arsenal.duplicate(true),
		"next_blueprint_seq": next_blueprint_seq,
		"next_order_seq": next_order_seq,
		"recent_free_event_ids": recent_free_event_ids.duplicate(true),
		"story_tags": story_tags.duplicate(true),
		"seen_storylet_ids": seen_storylet_ids.duplicate(true),
		"triggered_ending_ids": triggered_ending_ids.duplicate(true),
		"homeland_recaptured": homeland_recaptured,
		"pending_free_event": pending_free_event.duplicate(true) if typeof(pending_free_event) == TYPE_DICTIONARY else null,
		"pending_ending": pending_ending.duplicate(true) if typeof(pending_ending) == TYPE_DICTIONARY else null,
		"nations": nations.duplicate(true),
		"territories": territories.duplicate(true),
		"bilateral_tension": bilateral_tension.duplicate(true),
		"treaties": treaties.duplicate(true),
		"military_access_authorizations": military_access_authorizations.duplicate(true),
		"pending_ai_proposals": pending_ai_proposals.duplicate(true),
		"active_wars": active_wars.duplicate(true),
		"pending_war_reports": pending_war_reports.duplicate(true),
		"intrigue_cooldowns": intrigue_cooldowns.duplicate(true),
		"recent_events": recent_events.duplicate(true),
		"ai_decision_counts": ai_decision_counts.duplicate(true),
		"triggered_twists": triggered_twists.duplicate(true),
		"next_treaty_seq": next_treaty_seq,
		"next_access_seq": next_access_seq,
		"next_proposal_seq": next_proposal_seq,
		"next_war_seq": next_war_seq,
		"instigated_wars_count": instigated_wars_count,
		"exposed_false_flags_count": exposed_false_flags_count,
		"arms_sales_wars_fed": arms_sales_wars_fed,
		"peak_territory_share": peak_territory_share,
		"overstretch_index": overstretch_index,
		"overstretch_warning_turns": overstretch_warning_turns,
		"coalition_warning_turns": coalition_warning_turns,
		"active_coalition_ids": active_coalition_ids.duplicate(true),
		"critical_approval_turns": critical_approval_turns,
		"critical_bankruptcy_turns": critical_bankruptcy_turns,
		"espionage_level": espionage_level,
		"game_over": game_over,
		"victory_completed": victory_completed,
		"ending_record": ending_record.duplicate(true) if typeof(ending_record) == TYPE_DICTIONARY else null,
		"last_autosave_reason": last_autosave_reason,
		"global_tension": global_tension
	}


static func migrate_if_needed(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var from_v: int = int(out.get("schema_version", 1))
	if from_v < 2:
		var n_map: Dictionary = (out.get("nations", {}) as Dictionary).duplicate(true)
		var t_map: Dictionary = (out.get("territories", {}) as Dictionary)
		var w_arr: Array = (out.get("active_wars", []) as Array)
		for cid_v: Variant in n_map.keys():
			var cid_s: String = str(cid_v)
			var nd_m: Dictionary = (n_map[cid_s] as Dictionary).duplicate(true)
			var is_c_s: bool = bool(nd_m.get("is_coastal", cid_s != "bol" and cid_s != "che" and cid_s != "eth" and cid_s != "kaz"))
			MilitaryOobSystemScript.ensure_nation_oob(nd_m, cid_s, "free_mode", is_c_s, t_map, w_arr, true, 3)
			n_map[cid_s] = nd_m
		out["nations"] = n_map
		out["schema_version"] = CURRENT_SCHEMA_VERSION
	return out


static func from_dict(raw_data: Dictionary) -> RefCounted:
	var data: Dictionary = migrate_if_needed(raw_data)
	var script_res: Script = load("res://core/free_mode/free_mode_state.gd") as Script
	var st: RefCounted = script_res.new()
	st.schema_version = CURRENT_SCHEMA_VERSION
	st.campaign_id = str(data.get("campaign_id", "free_restored"))
	st.turn = maxi(1, int(data.get("turn", 1)))
	st.year = int(data.get("year", 2026))
	st.quarter = clampi(int(data.get("quarter", 1)), 1, 4)
	st.current_week = clampi(int(data.get("current_week", 1)), 1, 12)
	st.rng_state = int(data.get("rng_state", 202601))
	st.difficulty_mode = str(data.get("difficulty_mode", "medium"))
	st.player_country_id = str(data.get("player_country_id", "bra"))
	st.player_cabinet = (data.get("player_cabinet", {}) as Dictionary).duplicate(true)
	st.budget = (data.get("budget", {"defense": 25, "industry": 25, "health": 25, "science": 25, "spending_rate": 1.0}) as Dictionary).duplicate(true)
	st.oil_industry_level = clampi(int(data.get("oil_industry_level", 0)), 0, 3)
	var raw_parts: Array = (data.get("unlocked_part_ids", data.get("unlocked_parts", [])) as Array).duplicate(true)
	HelicopterProgramScript.grant_starter_parts(raw_parts)
	st.unlocked_part_ids = raw_parts
	st.unlocked_parts = st.unlocked_part_ids
	st.blueprints = (data.get("blueprints", []) as Array).duplicate(true)
	st.production_queue = (data.get("production_queue", []) as Array).duplicate(true)
	st.auto_production_rules = (data.get("auto_production_rules", []) as Array).duplicate(true)
	st.auto_recruit_config = (data.get("auto_recruit_config", {"enabled": false, "target_divisions": 12, "min_treasury_reserve": 40.0}) as Dictionary).duplicate(true)
	st.arsenal = (data.get("arsenal", {"tank": 2, "aircraft": 1, "ship": 1}) as Dictionary).duplicate(true)
	st.next_blueprint_seq = maxi(1, int(data.get("next_blueprint_seq", 1)))
	st.next_order_seq = maxi(1, int(data.get("next_order_seq", 1)))
	st.recent_free_event_ids = (data.get("recent_free_event_ids", []) as Array).duplicate(true)
	st.story_tags = (data.get("story_tags", []) as Array).duplicate(true)
	st.seen_storylet_ids = (data.get("seen_storylet_ids", []) as Array).duplicate(true)
	st.triggered_ending_ids = (data.get("triggered_ending_ids", []) as Array).duplicate(true)
	st.homeland_recaptured = bool(data.get("homeland_recaptured", false))
	var pfe: Variant = data.get("pending_free_event", null)
	st.pending_free_event = (pfe as Dictionary).duplicate(true) if typeof(pfe) == TYPE_DICTIONARY else null
	var pend_e: Variant = data.get("pending_ending", null)
	st.pending_ending = (pend_e as Dictionary).duplicate(true) if typeof(pend_e) == TYPE_DICTIONARY else null
	st.era = 3
	st.cabinet = st.player_cabinet
	st.nations = (data.get("nations", {}) as Dictionary).duplicate(true)
	st.territories = (data.get("territories", {}) as Dictionary).duplicate(true)
	st.sync_views()
	st.bilateral_tension = (data.get("bilateral_tension", {}) as Dictionary).duplicate(true)
	st.treaties = (data.get("treaties", []) as Array).duplicate(true)
	st.military_access_authorizations = (data.get("military_access_authorizations", []) as Array).duplicate(true)
	st.pending_ai_proposals = (data.get("pending_ai_proposals", []) as Array).duplicate(true)
	st.active_wars = (data.get("active_wars", []) as Array).duplicate(true)
	st.pending_war_reports = (data.get("pending_war_reports", []) as Array).duplicate(true)
	st.intrigue_cooldowns = (data.get("intrigue_cooldowns", {}) as Dictionary).duplicate(true)
	st.recent_events = (data.get("recent_events", []) as Array).duplicate(true)
	st.ai_decision_counts = (data.get("ai_decision_counts", {}) as Dictionary).duplicate(true)
	st.triggered_twists = (data.get("triggered_twists", []) as Array).duplicate(true)
	st.next_treaty_seq = maxi(1, int(data.get("next_treaty_seq", 1)))
	st.next_access_seq = maxi(1, int(data.get("next_access_seq", 1)))
	st.next_proposal_seq = maxi(1, int(data.get("next_proposal_seq", 1)))
	st.next_war_seq = maxi(1, int(data.get("next_war_seq", 1)))
	st.instigated_wars_count = maxi(0, int(data.get("instigated_wars_count", 0)))
	st.exposed_false_flags_count = maxi(0, int(data.get("exposed_false_flags_count", 0)))
	st.arms_sales_wars_fed = maxi(0, int(data.get("arms_sales_wars_fed", 0)))
	st.peak_territory_share = clampf(float(data.get("peak_territory_share", 0.0)), 0.0, 1.0)
	st.overstretch_index = clampf(float(data.get("overstretch_index", 0.0)), 0.0, 100.0)
	st.overstretch_warning_turns = maxi(0, int(data.get("overstretch_warning_turns", 0)))
	st.coalition_warning_turns = maxi(0, int(data.get("coalition_warning_turns", 0)))
	st.active_coalition_ids = (data.get("active_coalition_ids", []) as Array).duplicate(true)
	st.critical_approval_turns = maxi(0, int(data.get("critical_approval_turns", 0)))
	st.critical_bankruptcy_turns = maxi(0, int(data.get("critical_bankruptcy_turns", 0)))
	st.espionage_level = clampf(float(data.get("espionage_level", 20.0)), 0.0, 100.0)
	st.game_over = bool(data.get("game_over", false))
	st.victory_completed = bool(data.get("victory_completed", false))
	var er: Variant = data.get("ending_record", null)
	st.ending_record = (er as Dictionary).duplicate(true) if typeof(er) == TYPE_DICTIONARY else null
	st.last_autosave_reason = str(data.get("last_autosave_reason", "turno"))
	st.global_tension = clampf(float(data.get("global_tension", st.compute_global_tension())), 5.0, 100.0)
	return st


static func autosave_for_occasion(state: RefCounted, occasion: String, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	if not occasion.strip_edges().is_empty():
		state.last_autosave_reason = occasion.strip_edges()
	return save_game(state, path)


static func save_game(state: RefCounted, path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado do Modo Livre inválido."}
	if not SaveManagerScript.is_safe_user_path(path):
		return {"ok": false, "message": "Caminho de save do Modo Livre bloqueado por segurança."}

	var dir_path: String = path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))

	var state_dict: Dictionary = state.to_dict()
	var sha_hex: String = SaveManagerScript.compute_state_sha256(state_dict)
	var envelope: Dictionary = {
		"mode": "free_mode",
		"schema_version": CURRENT_SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"integrity_sha256": sha_hex,
		"state": state_dict
	}
	var payload: String = JSON.stringify(envelope)
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"

	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Falha ao gravar save temporário do Modo Livre."}
	f.store_string(payload)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_dst, abs_bak)

	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		var df: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if df == null:
			return {"ok": false, "message": "Falha ao concluir gravação do Modo Livre."}
		df.store_string(payload)
		df.flush()
		df.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)

	return {"ok": true, "path": path, "integrity_sha256": sha_hex}


static func load_game(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not SaveManagerScript.is_safe_user_path(path):
		return {"ok": false, "state": null, "message": "Caminho inválido."}

	var res: Dictionary = _try_read_save(path)
	if bool(res.get("ok", false)):
		return res
	var bak_res: Dictionary = _try_read_save(path + ".bak")
	if bool(bak_res.get("ok", false)):
		bak_res["recovered_from_backup"] = true
		return bak_res
	return {"ok": false, "state": null, "message": "Nenhum save do Modo Livre encontrado."}


static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return SaveManagerScript.is_safe_user_path(path) and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"))


static func delete_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not SaveManagerScript.is_safe_user_path(path):
		return false
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	return true


static func peek_save_summary(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var loaded: Dictionary = load_game(path)
	if not bool(loaded.get("ok", false)) or loaded.get("state", null) == null:
		return {"exists": false}
	var st: RefCounted = loaded["state"] as RefCounted
	var owned_cnt: int = (st.call("get_owned_territories", st.player_country_id) as Array).size()
	var pn: Dictionary = st.nations.get(st.player_country_id, {}) as Dictionary
	var active_w: int = 0
	for w_v: Variant in st.active_wars:
		if str((w_v as Dictionary).get("status", "")) == "active":
			active_w += 1
	return {
		"exists": true,
		"country_id": st.player_country_id,
		"country_name": st.get_nation_name(st.player_country_id),
		"turn": st.turn,
		"date_label": st.get_date_label(),
		"territories_owned": owned_cnt,
		"total_territories": st.territories.size(),
		"treasury": float(pn.get("treasury", 0.0)),
		"active_wars_count": active_w,
		"last_occasion": st.last_autosave_reason
	}


static func _try_read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "state": null}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "state": null}
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "state": null}
	var env: Dictionary = parsed as Dictionary
	if typeof(env.get("state", null)) != TYPE_DICTIONARY:
		return {"ok": false, "state": null}
	var state_d: Dictionary = env["state"] as Dictionary
	var expected_sha: String = str(env.get("integrity_sha256", ""))
	if not expected_sha.is_empty():
		var actual_sha: String = SaveManagerScript.compute_state_sha256(state_d)
		if actual_sha != expected_sha:
			return {"ok": false, "state": null, "message": "Falha de integridade SHA-256 no save do Modo Livre."}
	return {"ok": true, "state": from_dict(state_d), "recovered_from_backup": false}
