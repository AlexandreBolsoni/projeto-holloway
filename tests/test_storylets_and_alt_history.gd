class_name TestStoryletsAndAltHistory
extends RefCounted
## Suíte 15 (v0.9): História Alternativa 1938 (Jornal Pré-Debate), StoryletEngine (49 cartas),
## 12 Cicatrizes Intergeracionais (Era I -> II -> III com interpolação de ministro/data),
## DramaticDirector (Twist por Conforto + Pacto Faustiano) & Schema v6.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")
const DramaticDirectorScript = preload("res://core/dramatic_director.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")

const CandidacyScreenScript = preload("res://scenes/ui/candidacy_screen.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")

const TEST_V6_SAVE: String = "user://saves/test_storylets_v6.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo v0.9 deve carregar sem erros")
	t.assert_eq(catalog.storylets.size(), 52, "storylets.json deve conter exatamente 52 cartas narrativas (encontradas: %d)" % catalog.storylets.size())
	t.assert_eq(catalog.alt_history_scenarios.size(), 6, "alt_history_scenarios.json deve conter exatamente 6 cenários de virada")

	# 1. Verify all 6 Alt History Scenarios carry newspaper_name, dateline & initial_memory_tags
	for sc_v: Variant in catalog.alt_history_scenarios:
		var sc: Dictionary = sc_v as Dictionary
		t.assert_false(str(sc.get("newspaper_name", "")).is_empty(), "Cenário %s deve ter newspaper_name" % str(sc.get("id", "")))
		t.assert_false(str(sc.get("dateline", "")).is_empty(), "Cenário %s deve ter dateline" % str(sc.get("id", "")))
		t.assert_true((sc.get("initial_memory_tags", []) as Array).size() >= 1, "Cenário %s deve gravar ao menos 1 memory_tag inicial" % str(sc.get("id", "")))

	# 2. Pre-Election 1938 Newspaper Headline BEFORE Debate 1 on CandidacyScreen (Divergent Mode)
	var sess_div: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193888, true, ["alt_washington_hardline"], "medium", "divergent")
	t.assert_eq((sess_div.get("alt_bulletins", []) as Array).size(), 1, "Sessão divergente deve preparar Boletim/Manchete de 1938 antes do Debate 1")
	t.assert_false(bool(sess_div.get("bulletin_acknowledged", true)), "Manchete pré-eleição deve começar pendente de leitura")

	var cand_ui: Control = CandidacyScreenScript.new()
	cand_ui.call("_ready")
	cand_ui.call("start_for_country", "bra", catalog, null, 193888, "medium", "divergent")
	t.assert_true(cand_ui.find_child("NewspaperHeadlineLabel", true, false) != null, "Modo alternativo mostra a manchete antes do primeiro debate")
	t.assert_eq(_count_fonts_below_22(cand_ui), 0, "CandidacyScreen com Jornal de 1938 deve manter 100% das fontes >= 22px")
	var proceed_btn: Button = cand_ui.find_child("ProceedToDebatesBtn", true, false) as Button
	t.assert_true(proceed_btn != null, "Jornal de 1938 deve ter botão 'ProceedToDebatesBtn'")
	if proceed_btn != null:
		proceed_btn.pressed.emit()
	t.assert_true(cand_ui.find_child("PollBar", true, false) != null and cand_ui.find_child("ProceedToDebatesBtn", true, false) == null, "Seguir da manchete abre o primeiro debate")
	cand_ui.free()

	# Atlantic Fracture affinity + Prologue memory_tag_add propagation into GameState
	var sess_af: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193891, true, ["alt_atlantic_fracture"], "medium", "divergent")
	CandidacySystemScript.acknowledge_bulletin(sess_af)
	sess_af["prologue_memory_tags"] = [{"tag": "censored_free_press", "ministry": "defense", "treaty_name": "Estatuto de Censura Preventiva de 1938"}]
	var gs_af: RefCounted = CandidacySystemScript.finalize_into_game_state(sess_af, catalog, 193891)
	t.assert_true(gs_af.alt_bulletin_acknowledged, "Estado finalizado deve preservar alt_bulletin_acknowledged = true")
	t.assert_true(StoryletEngineScript.has_memory_tag(gs_af, "censored_free_press"), "Decisão de prólogo deve gravar cicatriz 'censored_free_press' no GameState")
	t.assert_true(StoryletEngineScript.has_memory_tag(gs_af, "world_atlantic_fracture_1938"), "Virada 1938 deve gravar initial_memory_tag no GameState")

	# 3. StoryletEngine Preconditions & Stable-Nation Triggering
	var st_ok: RefCounted = GameStateScript.create_new("bra", catalog, 194101)
	st_ok.storylet_cooldown_turns = 0
	var elig_stable: Array = StoryletEngineScript.get_eligible_storylets(st_ok, catalog, [], true)
	t.assert_true(elig_stable.size() >= 8, "Nação 100%% estável na Era I deve ter >= 8 storylets elegíveis (obtidos: %d)" % elig_stable.size())

	# 4. Intergenerational Scars (10+ distinct Era I scars surviving Era I -> Era II -> Era III + Token Interpolation)
	var st_scar: RefCounted = GameStateScript.create_new("deu", catalog, 194055)
	st_scar.nation["treasury"] = 250.0
	# Natural Era 1 secret pact stamps 'secret_pact_1940' with active Economy Minister name!
	var econ_slot: Dictionary = st_scar.cabinet["economy"] as Dictionary
	var era1_econ_min: Dictionary = catalog.get_minister_for_era(str(econ_slot["minister_id"]), 1)
	var era1_econ_name: String = str(era1_econ_min["name"])
	var sp_res: Dictionary = DiplomacySystemScript.propose_secret_pact(st_scar, catalog, "irn")
	t.assert_true(bool(sp_res.get("ok", false)), "Acordo secreto na Era I deve ter sucesso")
	t.assert_true(StoryletEngineScript.has_memory_tag(st_scar, "secret_pact_1940"), "Acordo secreto na Era I deve registrar tag 'secret_pact_1940'")

	# Stamp 11 additional distinct scars to test >= 12 scars persisted cleanly in memory_tags & memory_ledger
	var all_12_scars: Array[String] = [
		"secret_pact_1940",
		"hired_rogue_scientists",
		"crushed_workers_strike",
		"betrayed_ally_ww2",
		"censored_free_press",
		"purged_general_staff",
		"looted_occupied_vaults",
		"granted_corporate_monopoly",
		"nuclear_black_budget",
		"sheltered_war_refugees",
		"faustian_foreign_syndicate",
		"faustian_military_junta"
	]
	for sc_tag: String in all_12_scars:
		if not StoryletEngineScript.has_memory_tag(st_scar, sc_tag):
			StoryletEngineScript.record_memory_tag(st_scar, catalog, {
				"tag": sc_tag,
				"ministry": "science" if sc_tag == "hired_rogue_scientists" else "defense",
				"treaty_name": "Protocolo Histórico %s" % sc_tag
			})
	t.assert_true(st_scar.memory_tags.size() >= 12, "Estado deve suportar 12+ cicatrizes intergeracionais simultâneas")

	# Advance into Era 2 (Phase 3 - Cold War) and verify scar callback interpolation!
	st_scar.apply_phase_setup(3)
	var scar_era2_candidates: Array = StoryletEngineScript.get_eligible_storylets(st_scar, catalog, ["intergenerational_scar"], true)
	t.assert_true(scar_era2_candidates.size() >= 6, "Na Era II (Guerra Fria), múltiplas cicatrizes da Era I devem estar elegíveis para ecoar (encontradas: %d)" % scar_era2_candidates.size())

	var pact_leak_inst: Dictionary = StoryletEngineScript.instantiate_storylet(st_scar, catalog, catalog.get_storylet("stl_scar_secret_pact_era2"))
	var pact_desc: String = str(pact_leak_inst.get("description", ""))
	t.assert_contains(pact_desc, era1_econ_name, "Storylet de cicatriz na Era II deve citar exatamente o nome do Ministro da Era I ('%s')" % era1_econ_name)
	t.assert_contains(pact_desc, "1938 T1", "Storylet de cicatriz na Era II deve citar a data original gravada no ledger ('1938 T1')")
	t.assert_true(pact_desc.find("{minister_name}") == -1 and pact_desc.find("{treaty_name}") == -1, "Nenhum placeholder não interpolado pode sobrar na descrição do storylet")

	# Advance into Era 3 (Phase 5 - Tech War) and verify Era III scar callbacks still trigger!
	st_scar.apply_phase_setup(5)
	var scar_era3_candidates: Array = StoryletEngineScript.get_eligible_storylets(st_scar, catalog, ["intergenerational_scar"], true)
	t.assert_true(scar_era3_candidates.size() >= 5, "Na Era III (2025+), cicatrizes da Era I/II devem continuar ecoando (encontradas: %d)" % scar_era3_candidates.size())

	# 5. DramaticDirector: Comfort Twist (>= 5 comfortable turns) & Faustian Rescue Pact (low approval / deep debt)
	var st_comf: RefCounted = GameStateScript.create_new("usa", catalog, 194200)
	st_comf.nation["approval"] = 85.0
	st_comf.nation["health"] = 85.0
	st_comf.nation["sanitation"] = 85.0
	st_comf.nation["treasury"] = 300.0
	st_comf.storylet_cooldown_turns = 0
	var twist_fired: bool = false
	for _c_turn: int in range(6):
		st_comf.pending_storylet = null
		st_comf.storylet_cooldown_turns = 0
		var pac_c: Dictionary = DramaticDirectorScript.evaluate_turn_pacing(st_comf, catalog, 25.0, false)
		if str(pac_c.get("zone", "")) == "comfort_twist":
			twist_fired = true
			t.assert_eq(str((pac_c.get("storylet", {}) as Dictionary).get("family", "")), "dramatic_twist", "Zona comfort_twist deve injetar storylet da família 'dramatic_twist'")
			break
	t.assert_true(twist_fired, "Após 5+ turnos confortáveis (tudo verde), DramaticDirector deve injetar um 'dramatic_twist'")

	var st_faust: RefCounted = GameStateScript.create_new("bol", catalog, 194205)
	st_faust.nation["approval"] = 19.0
	st_faust.nation["treasury"] = -95.0
	st_faust.faustian_cooldown_turns = 0
	st_faust.storylet_cooldown_turns = 0
	var pac_f: Dictionary = DramaticDirectorScript.evaluate_turn_pacing(st_faust, catalog, -20.0, false)
	t.assert_eq(str(pac_f.get("zone", "")), "faustian_emergency", "Aprovação < 25% ou Caixa < -$80M deve acionar zona 'faustian_emergency'")
	t.assert_true(bool(pac_f.get("triggered", false)), "DramaticDirector deve oferecer Pacto Faustiano salvador em emergência")
	var faust_st: Dictionary = pac_f.get("storylet", {}) as Dictionary
	t.assert_eq(str(faust_st.get("family", "")), "faustian_pact", "Storylet emergencial deve ser da família 'faustian_pact'")

	var faust_ch0: Dictionary = (faust_st.get("choices", []) as Array)[0] as Dictionary
	var tr_pre_faust: float = float(st_faust.nation["treasury"])
	var app_pre_faust: float = float(st_faust.nation["approval"])
	var res_faust: Dictionary = StoryletEngineScript.resolve_storylet(st_faust, catalog, str(faust_st["id"]), str(faust_ch0["id"]))
	t.assert_true(bool(res_faust.get("ok", false)), "Aceitar Pacto Faustiano deve resolver com sucesso")
	t.assert_true(float(st_faust.nation["treasury"]) > tr_pre_faust or float(st_faust.nation["approval"]) > app_pre_faust, "Pacto Faustiano deve socorrer imediatamente o Tesouro ou a Aprovação")
	t.assert_true((res_faust.get("added_tags", []) as Array).size() >= 1, "Aceitar Pacto Faustiano deve gravar cicatriz permanente em memory_tags para cobrança futura")

	# 6. Schema v6 Persistence Round-Trip + v5 -> v6 Migration
	SaveManagerScript.save_game(st_scar, TEST_V6_SAVE)
	var load_v6: Dictionary = SaveManagerScript.load_game(TEST_V6_SAVE)
	t.assert_true(bool(load_v6.get("ok", false)) and int(load_v6.get("schema_version", 0)) == SaveManagerScript.CURRENT_SCHEMA_VERSION, "Save schema atual deve salvar e carregar com integridade SHA-256")
	var rel_v6: RefCounted = load_v6["state"] as RefCounted
	t.assert_eq(rel_v6.memory_tags.size(), st_scar.memory_tags.size(), "memory_tags devem sobreviver intactas no save v6")
	t.assert_true(rel_v6.memory_ledger.has("secret_pact_1940"), "memory_ledger deve preservar metadados completos no save v6")

	var v5_dict: Dictionary = st_scar.to_dict()
	v5_dict.erase("memory_tags")
	v5_dict.erase("memory_ledger")
	v5_dict.erase("campaign_heat")
	v5_dict.erase("active_flashpoint")
	var f_v5: FileAccess = FileAccess.open(TEST_V6_SAVE, FileAccess.WRITE)
	if f_v5 != null:
		f_v5.store_string(JSON.stringify({"schema_version": 5, "saved_at": "2026-11-28T18:00:00", "app_version": "0.8.0-six-phases", "state": v5_dict}, "\t"))
		f_v5.close()
	var mig_v5: Dictionary = SaveManagerScript.load_game(TEST_V6_SAVE)
	t.assert_true(bool(mig_v5.get("ok", false)) and int(mig_v5.get("migrated_from", 0)) == 5 and int(mig_v5.get("schema_version", 0)) == SaveManagerScript.CURRENT_SCHEMA_VERSION, "Save legado v5 deve migrar automaticamente para schema atual")
	SaveManagerScript.delete_save(TEST_V6_SAVE)

	# 7. UI Validation: CrisisModal.show_storylet + CountryTab HistoricalMemoryCard (>= 22px fonts)
	var cm: Control = CrisisModalScript.new()
	cm.call("_ready")
	cm.call("show_storylet", pact_leak_inst, 2)
	t.assert_true(cm.visible, "CrisisModal deve abrir em modo storylet")
	t.assert_eq(_count_fonts_below_22(cm), 0, "CrisisModal em modo storylet/cicatriz deve manter 100% das fontes >= 22px")
	cm.free()

	var ct: Control = CountryTabScript.new()
	ct.call("_ready")
	ct.call("refresh", st_scar, catalog)
	ct.call("open_page", "memory")
	var mem_card: Node = ct.find_child("HistoricalMemoryCard", true, false)
	t.assert_true(mem_card != null, "CountryTab deve exibir 'HistoricalMemoryCard' quando o país possui cicatrizes/memórias gravadas")
	t.assert_eq(_count_fonts_below_22(ct), 0, "CountryTab com Arquivo de Memória Histórica deve manter 100% das fontes >= 22px")
	ct.free()


static func _count_fonts_below_22(root: Node) -> int:
	var violations: int = 0
	if root is Label:
		var lbl: Label = root as Label
		if lbl.has_theme_font_size_override("font_size") and lbl.get_theme_font_size("font_size") < 22:
			violations += 1
	elif root is Button:
		var btn: Button = root as Button
		if not btn.text.is_empty() and btn.has_theme_font_size_override("font_size") and btn.get_theme_font_size("font_size") < 22:
			violations += 1
	for ch: Node in root.get_children():
		violations += _count_fonts_below_22(ch)
	return violations
