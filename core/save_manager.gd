class_name SaveManager
extends RefCounted

const GameStateScript = preload("res://core/game_state.gd")

const CURRENT_SCHEMA_VERSION: int = 4
const APP_VERSION: String = "0.5.0-narrative"
const DEFAULT_SAVE_DIR: String = "user://saves"
const DEFAULT_SAVE_PATH: String = "user://saves/autosave.json"


static func save_game(state: RefCounted, save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var dir_path: String = save_path.get_base_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	var mk_err: int = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return {"ok": false, "message": "Não foi possível criar diretório de save: %s" % dir_path}

	var payload: Dictionary = {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"app_version": APP_VERSION,
		"state": state.to_dict()
	}

	var json_text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "message": "Falha ao gravar arquivo de autosave em: %s" % save_path}

	file.store_string(json_text)
	file.flush()
	file.close()
	return {"ok": true, "path": save_path, "schema_version": CURRENT_SCHEMA_VERSION}


static func load_game(save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {"ok": false, "state": null, "message": "Nenhum save encontrado em: %s" % save_path}

	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "state": null, "message": "Falha ao abrir arquivo de save: %s" % save_path}

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "state": null, "message": "Arquivo de save corrompido (JSON inválido)."}

	var root: Dictionary = parsed as Dictionary
	var version: int = int(root.get("schema_version", 0))
	if version <= 0 or version > CURRENT_SCHEMA_VERSION:
		return {"ok": false, "state": null, "message": "Versão de schema incompatível: %d." % version}

	var migrated_root: Dictionary = _migrate_if_needed(root, version)
	var state_dict_var: Variant = migrated_root.get("state", null)
	if typeof(state_dict_var) != TYPE_DICTIONARY:
		return {"ok": false, "state": null, "message": "Bloco 'state' ausente no arquivo de save."}

	var loaded_state: RefCounted = GameStateScript.from_dict(state_dict_var as Dictionary)
	return {
		"ok": true,
		"state": loaded_state,
		"schema_version": int(migrated_root.get("schema_version", CURRENT_SCHEMA_VERSION)),
		"migrated_from": version,
		"saved_at": str(migrated_root.get("saved_at", ""))
	}


static func has_save(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(save_path)


static func peek_save_summary(catalog: RefCounted = null, save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var loaded: Dictionary = load_game(save_path)
	if not bool(loaded.get("ok", false)) or loaded.get("state", null) == null:
		return {"exists": false}
	var st: RefCounted = loaded["state"] as RefCounted
	var cid: String = st.player_country_id
	var cname: String = cid.to_upper()
	if catalog != null:
		var cdef: Dictionary = catalog.get_country(cid)
		if not cdef.is_empty():
			cname = str(cdef.get("name", cname))
	return {
		"exists": true,
		"country_id": cid,
		"country_name": cname,
		"era": st.era,
		"turn": st.turn,
		"max_turns": st.max_turns_in_era,
		"year": st.year,
		"date_label": st.get_date_label(),
		"difficulty_mode": st.difficulty_mode,
		"timeline_mode": st.timeline_mode
	}


static func delete_save(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(save_path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(save_path)
	return DirAccess.remove_absolute(abs_path) == OK


static func _migrate_if_needed(root: Dictionary, from_version: int) -> Dictionary:
	var result: Dictionary = root.duplicate(true)
	if from_version < 2:
		var state_d: Dictionary = (result.get("state", {}) as Dictionary).duplicate(true)
		var turn_val: int = int(state_d.get("turn", 1))
		if not state_d.has("total_turns_elapsed"):
			state_d["total_turns_elapsed"] = maxi(0, turn_val - 1)
		if not state_d.has("victory_completed"):
			state_d["victory_completed"] = false
		if not state_d.has("cold_war_poles"):
			state_d["cold_war_poles"] = {}
		if not state_d.has("arms_race_index"):
			state_d["arms_race_index"] = 0.0
		if not state_d.has("espionage_level"):
			state_d["espionage_level"] = 20.0
		if not state_d.has("cyber_defense_level"):
			state_d["cyber_defense_level"] = 25.0
		if not state_d.has("era_history"):
			state_d["era_history"] = []
		if not state_d.has("campaign_promises"):
			state_d["campaign_promises"] = []

		var bps: Variant = state_d.get("blueprints", [])
		if typeof(bps) == TYPE_ARRAY:
			var updated_bps: Array = []
			for bp_var: Variant in (bps as Array):
				var bp: Dictionary = (bp_var as Dictionary).duplicate(true)
				if not bp.has("era_designed"):
					bp["era_designed"] = 1
				if not bp.has("vehicle_type"):
					bp["vehicle_type"] = "tank"
				updated_bps.append(bp)
			state_d["blueprints"] = updated_bps

		var ai_n: Variant = state_d.get("ai_nations", {})
		if typeof(ai_n) == TYPE_DICTIONARY:
			var updated_ai: Dictionary = (ai_n as Dictionary).duplicate(true)
			for cid: String in updated_ai.keys():
				var ai_d: Dictionary = (updated_ai[cid] as Dictionary).duplicate(true)
				if not ai_d.has("tech_power"):
					ai_d["tech_power"] = 45.0
				updated_ai[cid] = ai_d
			state_d["ai_nations"] = updated_ai

		result["state"] = state_d
		result["schema_version"] = 2

	if from_version < 3:
		var state_v3: Dictionary = (result.get("state", {}) as Dictionary).duplicate(true)
		var seed_val: int = int(state_v3.get("seed", 193801))
		if not state_v3.has("diplomacy_rng_state"):
			state_v3["diplomacy_rng_state"] = absi(seed_val + 7919) % 2147483647
		if not state_v3.has("active_diplomatic_mission"):
			state_v3["active_diplomatic_mission"] = null
		if not state_v3.has("last_diplomatic_outcome"):
			state_v3["last_diplomatic_outcome"] = null
		if not state_v3.has("secret_pacts"):
			state_v3["secret_pacts"] = {}
		if not state_v3.has("conquered_tributes"):
			state_v3["conquered_tributes"] = {}
		result["state"] = state_v3
		result["schema_version"] = 3

	if from_version < 4:
		var state_v4: Dictionary = (result.get("state", {}) as Dictionary).duplicate(true)
		var seed_v4: int = int(state_v4.get("seed", 193801))
		if not state_v4.has("difficulty_mode"):
			state_v4["difficulty_mode"] = "medium"
		if not state_v4.has("timeline_mode"):
			state_v4["timeline_mode"] = "historical"
		if not state_v4.has("active_alt_scenarios"):
			state_v4["active_alt_scenarios"] = []
		if not state_v4.has("alt_history_bulletins"):
			state_v4["alt_history_bulletins"] = []
		if not state_v4.has("ai_bilateral_relations"):
			state_v4["ai_bilateral_relations"] = {}
		if not state_v4.has("event_rng_state"):
			state_v4["event_rng_state"] = absi(seed_v4 + 42427) % 2147483647
		if not state_v4.has("pending_random_event"):
			state_v4["pending_random_event"] = null
		if not state_v4.has("seen_random_event_ids"):
			state_v4["seen_random_event_ids"] = []
		if not state_v4.has("random_event_cooldown_weeks"):
			state_v4["random_event_cooldown_weeks"] = 4
		if not state_v4.has("pending_loan_repayments"):
			state_v4["pending_loan_repayments"] = []
		if not state_v4.has("pending_occupation_choice"):
			state_v4["pending_occupation_choice"] = null
		if not state_v4.has("market_purchases_this_turn"):
			state_v4["market_purchases_this_turn"] = {}
		if not state_v4.has("player_invasions_launched"):
			state_v4["player_invasions_launched"] = 0
		if not state_v4.has("defensive_fronts_lost_in_era"):
			state_v4["defensive_fronts_lost_in_era"] = 0
		if not state_v4.has("collapse_streaks"):
			state_v4["collapse_streaks"] = {"low_approval": 0, "low_loyalty": 0, "bankruptcy": 0}
		if not state_v4.has("game_over"):
			state_v4["game_over"] = false
		if not state_v4.has("ending_record"):
			state_v4["ending_record"] = null
		result["state"] = state_v4
		result["schema_version"] = 4

	result["schema_version"] = CURRENT_SCHEMA_VERSION
	return result
