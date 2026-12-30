class_name SaveManager
extends RefCounted
## Persistência 100% Offline Blindada (Escrita Atômica + Backup .bak + SHA-256 + Confinamento user://):
## - Grava em autosave.json.tmp, valida o arquivo gravado, rotaciona o save íntegro anterior para .bak
##   e promove .tmp -> autosave.json, impedindo corrupção em quedas de bateria ou OOM no Android.
## - Verifica integridade SHA-256 no carregamento e recupera automaticamente de .bak em caso de falha.

const GameStateScript = preload("res://core/game_state.gd")
const RecapGeneratorScript = preload("res://core/recap_generator.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")

const CURRENT_SCHEMA_VERSION: int = 7
const APP_VERSION: String = "1.0.0-offline-retention"
const DEFAULT_SAVE_DIR: String = "user://saves"
const DEFAULT_SAVE_PATH: String = "user://saves/autosave.json"


static func is_safe_user_path(path: String) -> bool:
	if path.is_empty():
		return false
	if not path.begins_with("user://"):
		return false
	if path.find("..") != -1 or path.find("\\") != -1:
		return false
	for i: int in range(path.length()):
		if path.unicode_at(i) < 32:
			return false
	var rest: String = path.substr(7)
	if rest.is_empty() or rest.find(":") != -1:
		return false
	return true


static func _canonicalize_for_hash(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var src: Dictionary = value as Dictionary
			var out: Dictionary = {}
			for k: Variant in src.keys():
				out[k] = _canonicalize_for_hash(src[k])
			return out
		TYPE_ARRAY:
			var arr: Array = value as Array
			var out_a: Array = []
			for item: Variant in arr:
				out_a.append(_canonicalize_for_hash(item))
			return out_a
		TYPE_FLOAT:
			var f: float = float(value)
			if is_finite(f) and absf(f) < 2147483647.0 and is_equal_approx(f, roundf(f)):
				return int(roundf(f))
			return snappedf(f, 0.0001) if is_finite(f) else 0
		_:
			return value


static func compute_state_sha256(state_dict: Dictionary) -> String:
	var normalized: Dictionary = _canonicalize_for_hash(state_dict) as Dictionary
	var canonical: String = JSON.stringify(normalized, "", true)
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical.to_utf8_buffer())
	return ctx.finish().hex_encode()


static func save_game(state: RefCounted, save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not is_safe_user_path(save_path):
		return {"ok": false, "message": "Caminho de save rejeitado por segurança (apenas user:// permitido)."}

	var dir_path: String = save_path.get_base_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	var mk_err: int = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		return {"ok": false, "message": "Não foi possível criar diretório de save: %s" % dir_path}

	var state_dict: Dictionary = state.to_dict()
	var sha_hex: String = compute_state_sha256(state_dict)
	var payload: Dictionary = {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"app_version": APP_VERSION,
		"integrity_sha256": sha_hex,
		"state": state_dict
	}

	# Compact JSON cuts storage size & parse time on low-RAM Android devices
	var json_text: String = JSON.stringify(payload)
	var tmp_path: String = save_path + ".tmp"
	var bak_path: String = save_path + ".bak"

	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return {"ok": false, "message": "Falha ao gravar arquivo temporário de autosave em: %s" % tmp_path}
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	# Verify temporary file integrity before touching live save
	var verify_file: FileAccess = FileAccess.open(tmp_path, FileAccess.READ)
	if verify_file == null:
		return {"ok": false, "message": "Falha ao verificar arquivo temporário de autosave."}
	var verify_text: String = verify_file.get_as_text()
	verify_file.close()
	if verify_text.length() != json_text.length():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return {"ok": false, "message": "Escrita parcial detectada no autosave temporário; save anterior preservado."}

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(save_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	# Promote existing valid save to .bak, then atomically rename .tmp -> target
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_dst, abs_bak)

	var ren_err: int = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if ren_err != OK:
		# Fallback direct write if filesystem blocked cross-rename
		var direct_f: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
		if direct_f == null:
			return {"ok": false, "message": "Falha ao promover arquivo de autosave em: %s" % save_path}
		direct_f.store_string(json_text)
		direct_f.flush()
		direct_f.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)

	return {
		"ok": true,
		"path": save_path,
		"schema_version": CURRENT_SCHEMA_VERSION,
		"integrity_sha256": sha_hex
	}


static func load_game(save_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not is_safe_user_path(save_path):
		return {"ok": false, "state": null, "message": "Caminho de save bloqueado por segurança."}

	var primary: Dictionary = _load_single_file(save_path)
	if bool(primary.get("ok", false)):
		primary["recovered_from_backup"] = false
		return primary

	var bak_path: String = save_path + ".bak"
	if FileAccess.file_exists(bak_path):
		var backup_res: Dictionary = _load_single_file(bak_path)
		if bool(backup_res.get("ok", false)):
			backup_res["recovered_from_backup"] = true
			backup_res["primary_error"] = str(primary.get("message", ""))
			return backup_res

	return primary


static func _load_single_file(target_path: String) -> Dictionary:
	if not FileAccess.file_exists(target_path):
		return {"ok": false, "state": null, "message": "Nenhum save encontrado em: %s" % target_path}

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "state": null, "message": "Falha ao abrir arquivo de save: %s" % target_path}

	var raw_text: String = file.get_as_text()
	file.close()

	var jp: JSON = JSON.new()
	if jp.parse(raw_text) != OK or typeof(jp.data) != TYPE_DICTIONARY:
		return {"ok": false, "state": null, "message": "Arquivo de save corrompido (JSON inválido)."}

	var root: Dictionary = jp.data as Dictionary
	var version: int = int(root.get("schema_version", 0))
	if version <= 0 or version > CURRENT_SCHEMA_VERSION:
		return {"ok": false, "state": null, "message": "Versão de schema incompatível: %d." % version}

	var raw_state_var: Variant = root.get("state", null)
	if typeof(raw_state_var) != TYPE_DICTIONARY:
		return {"ok": false, "state": null, "message": "Bloco 'state' ausente no arquivo de save."}

	# Verify SHA-256 integrity hash when present (preserves backward compatibility with legacy v1-v4 saves)
	if root.has("integrity_sha256"):
		var expected_sha: String = str(root.get("integrity_sha256", "")).strip_edges().to_lower()
		var actual_sha: String = compute_state_sha256(raw_state_var as Dictionary).to_lower()
		if expected_sha.is_empty() or expected_sha != actual_sha:
			return {"ok": false, "state": null, "message": "Falha de integridade SHA-256 no arquivo de save."}

	var migrated_root: Dictionary = _migrate_if_needed(root, version)
	var state_dict_var: Variant = migrated_root.get("state", null)
	if typeof(state_dict_var) != TYPE_DICTIONARY:
		return {"ok": false, "state": null, "message": "Bloco 'state' ausente após migração."}

	var loaded_state: RefCounted = GameStateScript.from_dict(state_dict_var as Dictionary)
	return {
		"ok": true,
		"state": loaded_state,
		"schema_version": int(migrated_root.get("schema_version", CURRENT_SCHEMA_VERSION)),
		"migrated_from": version,
		"saved_at": str(migrated_root.get("saved_at", ""))
	}


static func has_save(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not is_safe_user_path(save_path):
		return false
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")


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
		"phase_index": st.phase_index,
		"phase_id": st.phase_id,
		"phase_label": st.get_phase_short_label(),
		"is_endgame_infinite": st.is_endgame_infinite,
		"era": st.era,
		"turn": st.turn,
		"max_turns": st.max_turns_in_era,
		"year": st.year,
		"date_label": st.get_date_label(),
		"difficulty_mode": st.difficulty_mode,
		"timeline_mode": st.timeline_mode,
		"mastery_level": int(st.mastery_level),
		"is_weekly_challenge": typeof(st.weekly_challenge_meta) == TYPE_DICTIONARY,
		"cliffhanger_hook": RecapGeneratorScript.build_cliffhanger_hook(st, catalog)
	}


static func delete_save(save_path: String = DEFAULT_SAVE_PATH) -> bool:
	if not is_safe_user_path(save_path):
		return false
	var ok_all: bool = true
	for p: String in [save_path, save_path + ".bak", save_path + ".tmp"]:
		if FileAccess.file_exists(p):
			var abs_p: String = ProjectSettings.globalize_path(p)
			if DirAccess.remove_absolute(abs_p) != OK:
				ok_all = false
	return ok_all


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
		if not state_v4.has("oil_industry_level"):
			state_v4["oil_industry_level"] = 0
		result["state"] = state_v4
		result["schema_version"] = 4

	var cur_st: Dictionary = (result.get("state", {}) as Dictionary).duplicate(true)
	if not cur_st.has("oil_industry_level"):
		cur_st["oil_industry_level"] = 0
	if from_version < 5 or not cur_st.has("phase_index"):
		var leg_era: int = clampi(int(cur_st.get("era", 1)), 1, 3)
		var leg_turn: int = maxi(1, int(cur_st.get("turn", 1)))
		var leg_vic: bool = bool(cur_st.get("victory_completed", false))
		if leg_era == 1:
			cur_st["phase_index"] = 1
			cur_st["phase_id"] = "era_1_ww2"
			cur_st["is_peace_phase"] = false
			cur_st["is_endgame_infinite"] = false
			cur_st["max_turns_in_era"] = maxi(32, leg_turn)
		elif leg_era == 2:
			cur_st["phase_index"] = 3
			cur_st["phase_id"] = "era_2_coldwar"
			cur_st["is_peace_phase"] = false
			cur_st["is_endgame_infinite"] = false
			cur_st["max_turns_in_era"] = maxi(48, leg_turn)
		elif leg_vic:
			cur_st["phase_index"] = 6
			cur_st["phase_id"] = "endgame_infinite"
			cur_st["is_peace_phase"] = false
			cur_st["is_endgame_infinite"] = true
			cur_st["max_turns_in_era"] = 0
			cur_st["victory_completed"] = false
			cur_st["achieved_victory_record"] = cur_st.get("ending_record", null)
		else:
			cur_st["phase_index"] = 5
			cur_st["phase_id"] = "era_3_ww3"
			cur_st["is_peace_phase"] = false
			cur_st["is_endgame_infinite"] = false
			cur_st["max_turns_in_era"] = maxi(40, leg_turn)
		if not cur_st.has("active_megaproject"):
			cur_st["active_megaproject"] = null
		if not cur_st.has("paused_megaprojects"):
			cur_st["paused_megaprojects"] = {}
		if not cur_st.has("completed_megaproject_ids"):
			cur_st["completed_megaproject_ids"] = []
		if not cur_st.has("completed_megaproject_counts"):
			cur_st["completed_megaproject_counts"] = {}
		if not cur_st.has("war_exhaustion_turns"):
			cur_st["war_exhaustion_turns"] = 0
		if not cur_st.has("anti_hegemony_coalition"):
			cur_st["anti_hegemony_coalition"] = {"active": false, "members": [], "calm_turns": 0}
		if not cur_st.has("turns_since_last_election"):
			cur_st["turns_since_last_election"] = 0
		if not cur_st.has("pending_midterm_election"):
			cur_st["pending_midterm_election"] = false
		if not cur_st.has("pending_ai_sabotage_warning"):
			cur_st["pending_ai_sabotage_warning"] = null
		if not cur_st.has("achieved_victory_record"):
			cur_st["achieved_victory_record"] = null
		if not cur_st.has("easy_reconstructions_used"):
			cur_st["easy_reconstructions_used"] = 0
	if from_version < 6:
		if not cur_st.has("memory_tags"):
			cur_st["memory_tags"] = []
		if not cur_st.has("memory_ledger"):
			cur_st["memory_ledger"] = {}
		if not cur_st.has("seen_storylet_ids"):
			cur_st["seen_storylet_ids"] = []
		if not cur_st.has("completed_unique_storylet_ids"):
			cur_st["completed_unique_storylet_ids"] = []
		if not cur_st.has("pending_storylet"):
			cur_st["pending_storylet"] = null
		if not cur_st.has("storylet_cooldown_turns"):
			cur_st["storylet_cooldown_turns"] = 1
		if not cur_st.has("campaign_heat"):
			cur_st["campaign_heat"] = 20.0
		if not cur_st.has("comfortable_streak_turns"):
			cur_st["comfortable_streak_turns"] = 0
		if not cur_st.has("faustian_cooldown_turns"):
			cur_st["faustian_cooldown_turns"] = 0
		if not cur_st.has("alt_bulletin_acknowledged"):
			cur_st["alt_bulletin_acknowledged"] = false
		if not cur_st.has("active_flashpoint"):
			cur_st["active_flashpoint"] = null
		if not cur_st.has("pending_clarification_dispatch"):
			cur_st["pending_clarification_dispatch"] = null
		if not cur_st.has("flashpoint_cooldown_turns"):
			cur_st["flashpoint_cooldown_turns"] = 2
		if not cur_st.has("clarification_cooldown_turns"):
			cur_st["clarification_cooldown_turns"] = 3
		if not cur_st.has("active_inbound_diplomatic_mission"):
			cur_st["active_inbound_diplomatic_mission"] = null
		if not cur_st.has("pending_inbound_dilemma"):
			cur_st["pending_inbound_dilemma"] = null
		if not cur_st.has("inbound_mission_cooldown_weeks"):
			cur_st["inbound_mission_cooldown_weeks"] = 8
		if not cur_st.has("embargoed_by_countries"):
			cur_st["embargoed_by_countries"] = {}
	if from_version < 7:
		var cid_m: String = str(cur_st.get("player_country_id", "bra"))
		var nat_m: Dictionary = (cur_st.get("nation", {}) as Dictionary).duplicate(true)
		var is_c_m: bool = bool(nat_m.get("is_coastal", cid_m != "che" and cid_m != "bol"))
		var era_m: int = int(cur_st.get("era", 1))
		MilitaryOobSystemScript.ensure_nation_oob(nat_m, cid_m, "story_mode", is_c_m, {}, [], true, era_m)
		cur_st["nation"] = nat_m
	result["state"] = cur_st
	result["schema_version"] = CURRENT_SCHEMA_VERSION
	return result
