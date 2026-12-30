class_name CatalogLoader
extends RefCounted

const DEFAULT_COUNTRIES_PATH: String = "res://data/countries.json"
const DEFAULT_MINISTERS_PATH: String = "res://data/ministers.json"
const DEFAULT_TANK_PARTS_PATH: String = "res://data/tank_parts.json"
const DEFAULT_CRISES_PATH: String = "res://data/crises.json"
const DEFAULT_AIRCRAFT_PARTS_PATH: String = "res://data/aircraft_parts.json"
const DEFAULT_SHIP_PARTS_PATH: String = "res://data/ship_parts.json"
const DEFAULT_HELICOPTER_PARTS_PATH: String = "res://data/helicopter_parts.json"
const DEFAULT_ADVANCED_TANK_PARTS_PATH: String = "res://data/advanced_tank_parts.json"
const DEFAULT_ERA_CRISES_PATH: String = "res://data/era_crises.json"
const DEFAULT_CANDIDACY_DEBATES_PATH: String = "res://data/candidacy_debates.json"
const DEFAULT_ALT_HISTORY_PATH: String = "res://data/alt_history_scenarios.json"
const DEFAULT_RANDOM_EVENTS_PATH: String = "res://data/random_events.json"
const DEFAULT_MEGAPROJECTS_PATH: String = "res://data/megaprojects.json"
const DEFAULT_STORYLETS_PATH: String = "res://data/storylets.json"
const DEFAULT_FLASHPOINTS_PATH: String = "res://data/neutrality_flashpoints.json"

var countries: Array = []
var ministers: Array = []
var tank_parts: Array = []
var advanced_tank_parts: Array = []
var aircraft_parts: Array = []
var ship_parts: Array = []
var helicopter_parts: Array = []
var all_parts: Array = []

var crises: Array = []
var era_crises: Array = []
var all_crises: Array = []
var candidacy_debates: Array = []
var alt_history_scenarios: Array = []
var random_events: Array = []
var megaprojects: Array = []
var storylets: Array = []
var neutrality_flashpoints: Array = []

var countries_by_id: Dictionary = {}
var ministers_by_id: Dictionary = {}
var parts_by_id: Dictionary = {}
var crises_by_id: Dictionary = {}
var alt_scenarios_by_id: Dictionary = {}
var random_events_by_id: Dictionary = {}
var megaprojects_by_id: Dictionary = {}
var storylets_by_id: Dictionary = {}
var flashpoints_by_id: Dictionary = {}
var is_loaded: bool = false
var load_errors: Array[String] = []


func load_all(
	countries_path: String = DEFAULT_COUNTRIES_PATH,
	ministers_path: String = DEFAULT_MINISTERS_PATH,
	parts_path: String = DEFAULT_TANK_PARTS_PATH,
	crises_path: String = DEFAULT_CRISES_PATH
) -> bool:
	load_errors.clear()
	countries = _load_json_array(countries_path)
	ministers = _load_json_array(ministers_path)
	tank_parts = _load_json_array(parts_path)
	crises = _load_json_array(crises_path)

	# Extended Era 2/3 & multi-vehicle catalogs
	advanced_tank_parts = _load_json_array(DEFAULT_ADVANCED_TANK_PARTS_PATH)
	aircraft_parts = _load_json_array(DEFAULT_AIRCRAFT_PARTS_PATH)
	ship_parts = _load_json_array(DEFAULT_SHIP_PARTS_PATH)
	helicopter_parts = _load_json_array(DEFAULT_HELICOPTER_PARTS_PATH)
	era_crises = _load_json_array(DEFAULT_ERA_CRISES_PATH)
	if FileAccess.file_exists(DEFAULT_CANDIDACY_DEBATES_PATH):
		candidacy_debates = _load_json_array(DEFAULT_CANDIDACY_DEBATES_PATH)
	if FileAccess.file_exists(DEFAULT_ALT_HISTORY_PATH):
		alt_history_scenarios = _load_json_array(DEFAULT_ALT_HISTORY_PATH)
	if FileAccess.file_exists(DEFAULT_RANDOM_EVENTS_PATH):
		random_events = _load_json_array(DEFAULT_RANDOM_EVENTS_PATH)
	if FileAccess.file_exists(DEFAULT_MEGAPROJECTS_PATH):
		megaprojects = _load_json_array(DEFAULT_MEGAPROJECTS_PATH)
	if FileAccess.file_exists(DEFAULT_STORYLETS_PATH):
		storylets = _load_json_array(DEFAULT_STORYLETS_PATH)
	if FileAccess.file_exists(DEFAULT_FLASHPOINTS_PATH):
		neutrality_flashpoints = _load_json_array(DEFAULT_FLASHPOINTS_PATH)

	all_parts = []
	for p: Variant in tank_parts:
		all_parts.append(p)
	for p: Variant in advanced_tank_parts:
		all_parts.append(p)
	for p: Variant in aircraft_parts:
		all_parts.append(p)
	for p: Variant in ship_parts:
		all_parts.append(p)
	for p: Variant in helicopter_parts:
		all_parts.append(p)

	all_crises = []
	for c: Variant in crises:
		all_crises.append(c)
	for c: Variant in era_crises:
		all_crises.append(c)

	countries_by_id = _index_by_id(countries, "countries")
	ministers_by_id = _index_by_id(ministers, "ministers")
	parts_by_id = _index_by_id(all_parts, "all_parts")
	crises_by_id = _index_by_id(all_crises, "all_crises")
	alt_scenarios_by_id = _index_by_id(alt_history_scenarios, "alt_history_scenarios")
	random_events_by_id = _index_by_id(random_events, "random_events")
	megaprojects_by_id = _index_by_id(megaprojects, "megaprojects")
	storylets_by_id = _index_by_id(storylets, "storylets")
	flashpoints_by_id = _index_by_id(neutrality_flashpoints, "neutrality_flashpoints")

	is_loaded = load_errors.is_empty()
	return is_loaded


func _load_json_array(path: String) -> Array:
	if not FileAccess.file_exists(path):
		load_errors.append("Arquivo de catálogo não encontrado: %s" % path)
		return []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		load_errors.append("Falha ao abrir arquivo de catálogo: %s" % path)
		return []
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_ARRAY:
		load_errors.append("JSON inválido (esperado Array) em: %s" % path)
		return []
	return parsed as Array


func _index_by_id(items: Array, label: String) -> Dictionary:
	var result: Dictionary = {}
	for entry_var: Variant in items:
		if typeof(entry_var) != TYPE_DICTIONARY:
			load_errors.append("Item inválido em %s (esperado Dictionary)." % label)
			continue
		var entry: Dictionary = entry_var as Dictionary
		var item_id: String = str(entry.get("id", ""))
		if item_id.is_empty():
			load_errors.append("Item sem id em %s." % label)
			continue
		if result.has(item_id):
			load_errors.append("ID duplicado '%s' em %s." % [item_id, label])
			continue
		result[item_id] = entry.duplicate(true)
	return result


func get_country(country_id: String) -> Dictionary:
	if countries_by_id.has(country_id):
		return (countries_by_id[country_id] as Dictionary).duplicate(true)
	return {}


func get_minister(minister_id: String) -> Dictionary:
	if ministers_by_id.has(minister_id):
		return (ministers_by_id[minister_id] as Dictionary).duplicate(true)
	return {}


func get_minister_for_era(minister_id: String, era: int) -> Dictionary:
	var m: Dictionary = get_minister(minister_id)
	if m.is_empty():
		return {}
	if era == 2:
		if m.has("era2_name"):
			m["name"] = str(m["era2_name"])
		if m.has("era2_bio"):
			m["bio"] = str(m["era2_bio"])
	elif era >= 3:
		if m.has("era3_name"):
			m["name"] = str(m["era3_name"])
		if m.has("era3_bio"):
			m["bio"] = str(m["era3_bio"])
	return m


func get_alt_scenario(scenario_id: String) -> Dictionary:
	if alt_scenarios_by_id.has(scenario_id):
		return (alt_scenarios_by_id[scenario_id] as Dictionary).duplicate(true)
	return {}


func get_random_event(event_id: String) -> Dictionary:
	if random_events_by_id.has(event_id):
		return (random_events_by_id[event_id] as Dictionary).duplicate(true)
	return {}


func get_megaproject(mp_id: String) -> Dictionary:
	if megaprojects_by_id.has(mp_id):
		return (megaprojects_by_id[mp_id] as Dictionary).duplicate(true)
	return {}


func get_storylet(storylet_id: String) -> Dictionary:
	if storylets_by_id.has(storylet_id):
		return (storylets_by_id[storylet_id] as Dictionary).duplicate(true)
	return {}


func get_flashpoint(flashpoint_id: String) -> Dictionary:
	if flashpoints_by_id.has(flashpoint_id):
		return (flashpoints_by_id[flashpoint_id] as Dictionary).duplicate(true)
	return {}


func get_megaprojects_for_phase(max_phase: int) -> Array:
	var out: Array = []
	for entry_var: Variant in megaprojects:
		var entry: Dictionary = entry_var as Dictionary
		if int(entry.get("min_phase", 1)) <= max_phase:
			out.append(entry.duplicate(true))
	return out


func get_part(part_id: String) -> Dictionary:
	if parts_by_id.has(part_id):
		return (parts_by_id[part_id] as Dictionary).duplicate(true)
	return {}


func get_crisis(crisis_id: String) -> Dictionary:
	if crises_by_id.has(crisis_id):
		return (crises_by_id[crisis_id] as Dictionary).duplicate(true)
	return {}


func get_ministers_by_ministry(ministry: String) -> Array:
	var filtered: Array = []
	for entry_var: Variant in ministers:
		var entry: Dictionary = entry_var as Dictionary
		if str(entry.get("ministry", "")) == ministry:
			filtered.append(entry.duplicate(true))
	return filtered


func get_parts_by_slot(slot: String, vehicle_type: String = "tank") -> Array:
	var source: Array = tank_parts
	if vehicle_type == "aircraft":
		source = aircraft_parts
	elif vehicle_type == "ship":
		source = ship_parts
	elif vehicle_type == "helicopter":
		source = helicopter_parts
	var filtered: Array = []
	for entry_var: Variant in source:
		var entry: Dictionary = entry_var as Dictionary
		if str(entry.get("slot", "")) == slot and str(entry.get("vehicle_type", "")) == vehicle_type:
			filtered.append(entry.duplicate(true))
	return filtered


func get_parts_by_slot_for_era(slot: String, vehicle_type: String, max_era: int) -> Array:
	var filtered: Array = []
	for entry_var: Variant in all_parts:
		var entry: Dictionary = entry_var as Dictionary
		if str(entry.get("vehicle_type", "")) != vehicle_type:
			continue
		if str(entry.get("slot", "")) != slot:
			continue
		if int(entry.get("era_unlocked", 1)) <= max_era:
			filtered.append(entry.duplicate(true))
	return filtered


func get_default_unlocked_part_ids(max_era: int = 1) -> Array[String]:
	var unlocked: Array[String] = []
	for entry_var: Variant in all_parts:
		var entry: Dictionary = entry_var as Dictionary
		if int(entry.get("era_unlocked", 1)) <= max_era and int(entry.get("research_cost", 0)) <= 0:
			unlocked.append(str(entry.get("id", "")))
	return unlocked
