class_name TestPersistence
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")

const TEST_SAVE_PATH: String = "user://saves/test_autosave.json"
const TEST_V1_SAVE_PATH: String = "user://saves/test_legacy_v1.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. Full current-schema (v2) save & reload round-trip
	var state: RefCounted = GameStateScript.create_new("bra", catalog, 99123)
	TurnEngineScript.set_budget(state, 30, 25, 25, 20, 1.0)
	CabinetSystemScript.appoint_minister(state, catalog, "science", "min_sci_2")
	BlocAIScript.support_or_align_bloc(state, "allies", catalog)

	var bp_res: Dictionary = WeaponDesignerScript.create_blueprint(
		state, catalog, "Tupã Mk.I", "ch_light_riveted", "eng_gas_inline", "arm_thin_plate", "wpn_37mm_rapid"
	)
	t.assert_true(bool(bp_res.get("ok", false)), "Criação de tanque customizado 'Tupã Mk.I' deve ter sucesso")
	var bp_id: String = str((bp_res.get("blueprint", {}) as Dictionary).get("id", ""))
	WeaponDesignerScript.start_production(state, bp_id)

	TurnEngineScript.advance_turn(state, catalog, false)
	TurnEngineScript.advance_turn(state, catalog, false)
	TurnEngineScript.advance_turn(state, catalog, true, TEST_SAVE_PATH)

	t.assert_true(SaveManagerScript.has_save(TEST_SAVE_PATH), "Arquivo de autosave offline deve existir em user://saves/")

	var original_snapshot: Dictionary = state.to_dict()

	var load_res: Dictionary = SaveManagerScript.load_game(TEST_SAVE_PATH)
	t.assert_true(bool(load_res.get("ok", false)), "Recarregamento do save deve ter sucesso")
	t.assert_eq(int(load_res.get("schema_version", 0)), SaveManagerScript.CURRENT_SCHEMA_VERSION, "schema_version deve corresponder a SaveManager.CURRENT_SCHEMA_VERSION")

	var reloaded: RefCounted = load_res.get("state", null) as RefCounted
	t.assert_true(reloaded != null, "Estado recarregado não pode ser nulo")
	t.assert_deep_eq(reloaded.to_dict(), original_snapshot, "Estado recarregado deve ter igualdade exata com o estado salvo")
	t.assert_eq(reloaded.blueprints.size(), 1, "Tanque projetado pelo jogador deve ser preservado no save")
	t.assert_eq(str((reloaded.blueprints[0] as Dictionary).get("name", "")), "Tupã Mk.I", "Nome do tanque customizado preservado")
	t.assert_eq(reloaded.get_total_tanks_in_service(), 1, "Unidade de tanque produzida deve permanecer em serviço após reload")

	SaveManagerScript.delete_save(TEST_SAVE_PATH)

	# 2. Backward-compatibility migration test: legacy schema_version: 1 -> 2
	var legacy_state_dict: Dictionary = state.to_dict()
	legacy_state_dict.erase("total_turns_elapsed")
	legacy_state_dict.erase("cold_war_poles")
	legacy_state_dict.erase("arms_race_index")
	legacy_state_dict.erase("espionage_level")
	legacy_state_dict.erase("cyber_defense_level")
	legacy_state_dict.erase("era_history")
	legacy_state_dict.erase("victory_completed")
	if not (legacy_state_dict["blueprints"] as Array).is_empty():
		((legacy_state_dict["blueprints"] as Array)[0] as Dictionary).erase("era_designed")

	var legacy_payload: Dictionary = {
		"schema_version": 1,
		"saved_at": "2026-11-24T20:00:00",
		"app_version": "0.1.0-phase1",
		"state": legacy_state_dict
	}

	var dir_abs: String = ProjectSettings.globalize_path(TEST_V1_SAVE_PATH.get_base_dir())
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var f: FileAccess = FileAccess.open(TEST_V1_SAVE_PATH, FileAccess.WRITE)
	t.assert_true(f != null, "Deve gravar fixture de save legado v1")
	if f != null:
		f.store_string(JSON.stringify(legacy_payload, "\t"))
		f.close()

	var migrated_res: Dictionary = SaveManagerScript.load_game(TEST_V1_SAVE_PATH)
	t.assert_true(bool(migrated_res.get("ok", false)), "Save legado v1 deve carregar e migrar sem erro")
	t.assert_eq(int(migrated_res.get("schema_version", 0)), SaveManagerScript.CURRENT_SCHEMA_VERSION, "Save v1 deve ser migrado para schema_version 2")
	t.assert_eq(int(migrated_res.get("migrated_from", 0)), 1, "Metadado migrated_from deve indicar versão 1")
	var migrated_state: RefCounted = migrated_res.get("state", null) as RefCounted
	t.assert_true(migrated_state != null, "Estado migrado de v1 não pode ser nulo")
	t.assert_eq(int((migrated_state.blueprints[0] as Dictionary).get("era_designed", 0)), 1, "Blueprint legado deve receber era_designed = 1 na migração")
	t.assert_near(migrated_state.cyber_defense_level, 25.0, 0.01, "Campo cyber_defense_level inicializado com padrão seguro")

	SaveManagerScript.delete_save(TEST_V1_SAVE_PATH)
