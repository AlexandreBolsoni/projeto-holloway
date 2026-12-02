class_name TestRetentionAndEndings
extends RefCounted
## Suíte 17 (v1.0.0 — Ecossistema de Retenção Offline Sem Propagandas):
## 1. RecapGenerator ("Anteriormente em...") + Cliffhanger Hook no SaveManager + RecapModal (>= 22 px).
## 2. LegacyProfileManager (profile_legacy.json): 9 Finais, Silhuetas/Dicas "E se?", Museu de Veículos & Derrota Produtiva (Dossiês T1).
## 3. Escada de Maestria Oculta ("Quarta Estrela" 1–10): oculta antes da 1ª vitória, revelada após vencer + efeitos reais na simulação.
## 4. Desafio Semanal 100% Offline: determinismo por data (YYYY-WW), turno curto (12–16T), Share Code com checksum e modais (>= 22 px).
## 5. Auditoria de Boot Autoral (sem logo Godot) e manifesto Android 100% offline (v1.0.0).

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const RecapGeneratorScript = preload("res://core/recap_generator.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const WeeklyChallengeSystemScript = preload("res://core/weekly_challenge_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const RecapModalScript = preload("res://scenes/ui/recap_modal.gd")
const LegacyHallModalScript = preload("res://scenes/ui/legacy_hall_modal.gd")
const WeeklyChallengeModalScript = preload("res://scenes/ui/weekly_challenge_modal.gd")
const EndingEpilogueModalScript = preload("res://scenes/ui/ending_epilogue_modal.gd")
const NationSelectScript = preload("res://scenes/ui/nation_select.gd")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const CabinetFormationScreenScript = preload("res://scenes/ui/cabinet_formation_screen.gd")
const MapTabScript = preload("res://scenes/ui/map_tab.gd")
const CartographicCameraScript = preload("res://scenes/map/cartographic_camera_2d.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")

const TEST_LEGACY_PATH: String = "user://test_profile_legacy_v10.json"
const TEST_SAVE_PATH: String = "user://test_autosave_recap_v10.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	_cleanup_test_files()

	# =========================================================================
	# 1. RECAP GENERATOR ("ANTERIORMENTE EM...") + CLIFFHANGER HOOK
	# =========================================================================
	var gs: RefCounted = GameStateScript.create_new("bra", catalog, 193801, "medium", "historical")
	gs.secret_pacts["che"] = {"country_id": "che", "resource": "ore", "amount_per_turn": 8.0, "cost_per_turn": 4.0}
	gs.global_tension = 78.0
	gs.turn = 4
	gs.total_turns_elapsed = 3

	var recap: Dictionary = RecapGeneratorScript.build_recap(gs, catalog)
	var sents: Array = recap.get("sentences", []) as Array
	t.assert_eq(sents.size(), 3, "RecapGenerator deve gerar exatamente 3 frases telegráficas")
	for idx: int in range(sents.size()):
		t.assert_true(str(sents[idx]).length() >= 18, "Frase %d do Recap deve ter conteúdo substantivo" % (idx + 1))
	t.assert_contains(str(recap.get("title", "")), "BRASIL", "Cabeçalho do Recap deve citar o país do jogador")
	t.assert_contains(str(sents[0]), "Suíça", "1ª frase do Recap deve destacar acordo secreto firmado com a Suíça")

	var hook: String = RecapGeneratorScript.build_cliffhanger_hook(gs, catalog)
	t.assert_true(hook.length() >= 16, "Cliffhanger hook deve ser gerado dinamicamente ao salvar")

	var sv_res: Dictionary = SaveManagerScript.save_game(gs, TEST_SAVE_PATH)
	t.assert_true(bool(sv_res.get("ok", false)), "Autosave temporário do teste v1.0 deve salvar com sucesso")
	var peek: Dictionary = SaveManagerScript.peek_save_summary(catalog, TEST_SAVE_PATH)
	t.assert_true(bool(peek.get("exists", false)), "peek_save_summary deve ler o save temporário")
	t.assert_true(str(peek.get("cliffhanger_hook", "")).length() >= 16, "peek_save_summary deve expor cliffhanger_hook para o Menu Inicial")

	# =========================================================================
	# 2. LEGACY PROFILE MANAGER: 9 FINAIS, SILHUETAS "E SE?", MUSEU & DERROTA PRODUTIVA
	# =========================================================================
	t.assert_eq(LegacyProfileManagerScript.ALL_ENDINGS_CATALOG.size(), 9, "Catálogo permanente deve registrar exatamente 9 finais (6 vitórias + 3 derrotas)")
	t.assert_eq(LegacyProfileManagerScript.DECLASSIFIED_DOSSIERS.size(), 9, "Catálogo de Dossiês Desclassificados deve possuir 9 dossiês")

	var fresh_prof: Dictionary = LegacyProfileManagerScript.load_profile(TEST_LEGACY_PATH)
	t.assert_eq(int(fresh_prof.get("total_victories", -1)), 0, "Perfil limpo deve começar com 0 vitórias")
	t.assert_eq(int(fresh_prof.get("highest_mastery_unlocked", -1)), 0, "Perfil limpo deve começar com Maestria 0 (oculta)")

	# 2A. Productive Defeat (Hades-style): Losing STILL records ending, unlocks Dossier & preserves Vehicle Museum!
	var def_state: RefCounted = GameStateScript.create_new("bra", catalog, 193802, "medium", "historical")
	def_state.blueprints.append({
		"id": "bp_legend_1",
		"name": "Blindado Tamoyo Mk-I",
		"vehicle_type": "tank",
		"era_designed": 1,
		"units_in_service": 4,
		"stats": {"combat_score": 78.0, "fuel_use": 2.0, "failure_risk": 0}
	})
	var def_rec: Dictionary = EndingSystemScript.build_ending_record(def_state, catalog, "defeat_bankruptcy")
	var leg_def: Dictionary = LegacyProfileManagerScript.record_campaign_completion(def_state, catalog, def_rec, TEST_LEGACY_PATH)
	t.assert_true(bool(leg_def.get("ok", false)), "Registro de derrota no perfil permanente deve ter sucesso")
	t.assert_true(bool(leg_def.get("newly_unlocked_ending", false)), "Derrota inédita deve ser marcada como novo final descoberto")
	var unlocked_dos_def: Dictionary = leg_def.get("newly_unlocked_dossier", {}) as Dictionary
	t.assert_eq(str(unlocked_dos_def.get("id", "")), "dos_fiscal_contingency", "Derrota por Falência deve desbloquear Dossiê 'Protocolo de Liquidez de Emergência'")
	var prof_def_ret: Dictionary = leg_def.get("profile", {}) as Dictionary
	t.assert_eq(int(prof_def_ret.get("highest_mastery_unlocked", -1)), 0, "Derrota NÃO deve desbloquear a Quarta Estrela de Maestria")

	var prof_after_def: Dictionary = LegacyProfileManagerScript.load_profile(TEST_LEGACY_PATH)
	t.assert_eq(int(prof_after_def.get("total_campaigns_finished", 0)), 1, "Perfil recarregado do disco deve persistir 1 campanha concluída (derrota)")
	t.assert_true((prof_after_def.get("declassified_dossiers", []) as Array).has("dos_fiscal_contingency"), "Dossiê desbloqueado na derrota deve persistir em profile_legacy.json")
	t.assert_true((prof_after_def.get("vehicle_museum", []) as Array).size() >= 1, "Museu de Veículos deve preservar o tanque mesmo após derrota")

	# Counterfactual "E se?" suggestion must point to a LOCKED ending
	var cf_sug: Dictionary = leg_def.get("counterfactual_suggestion", {}) as Dictionary
	t.assert_true(not cf_sug.is_empty(), "Epílogo deve sugerir um caminho contrafactual ('E se?') bloqueado")
	t.assert_true(str(cf_sug.get("counterfactual_hint", "")).begins_with("E se"), "Dica contrafactual deve começar com 'E se'")
	t.assert_true(str(cf_sug.get("id", "")) != "defeat_bankruptcy", "Sugestão contrafactual nunca deve apontar para um final já desbloqueado")

	# Apply Declassified Dossier directive to a new career Turn 1 via CandidacySystem
	var base_st: RefCounted = GameStateScript.create_new("bra", catalog, 193803, "medium", "historical")
	var cand_sess: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193803, true, [], "medium", "historical", 0, "dos_fiscal_contingency")
	var dir_st: RefCounted = CandidacySystemScript.finalize_into_game_state(cand_sess, catalog, 193803)
	t.assert_eq(dir_st.active_legacy_dossier_id, "dos_fiscal_contingency", "CandidacySystem deve propagar active_legacy_dossier_id para o GameState")
	t.assert_true(float(dir_st.nation.get("treasury", 0.0)) > float(base_st.nation.get("treasury", 0.0)) + 8.0, "Diretiva 'Protocolo de Liquidez' deve adicionar +$ 10M no Turno 1")

	# 2B. First Victory unlocks Mastery 1/10! Winning at Mastery 1 unlocks Mastery 2/10!
	var vic_state: RefCounted = GameStateScript.create_new("usa", catalog, 193804, "medium", "historical", [], 0)
	var vic_rec: Dictionary = EndingSystemScript.build_ending_record(vic_state, catalog, "end_hegemony")
	var leg_v1: Dictionary = LegacyProfileManagerScript.record_campaign_completion(vic_state, catalog, vic_rec, TEST_LEGACY_PATH)
	t.assert_eq(int((leg_v1.get("profile", {}) as Dictionary).get("highest_mastery_unlocked", 0)), 1, "1ª vitória deve desbloquear automaticamente Maestria 1/10")
	t.assert_eq(int(leg_v1.get("newly_unlocked_mastery", 0)), 1, "1ª vitória deve anunciar Maestria 1 recém-desbloqueada")

	var vic_m1_state: RefCounted = GameStateScript.create_new("usa", catalog, 193805, "hard", "historical", [], 1)
	var vic_m1_rec: Dictionary = EndingSystemScript.build_ending_record(vic_m1_state, catalog, "end_new_order")
	var leg_v2: Dictionary = LegacyProfileManagerScript.record_campaign_completion(vic_m1_state, catalog, vic_m1_rec, TEST_LEGACY_PATH)
	t.assert_eq(int((leg_v2.get("profile", {}) as Dictionary).get("highest_mastery_unlocked", 0)), 2, "Vitória na Maestria 1 deve avançar a Escada de Maestria para 2/10")

	# Unlock all remaining endings & confirm 9/9 persistence across reload
	for end_meta_v: Variant in LegacyProfileManagerScript.ALL_ENDINGS_CATALOG:
		var em: Dictionary = end_meta_v as Dictionary
		var eid: String = str(em["id"])
		var rec_all: Dictionary = EndingSystemScript.build_ending_record(vic_state, catalog, eid)
		LegacyProfileManagerScript.record_campaign_completion(vic_state, catalog, rec_all, TEST_LEGACY_PATH)
	var prof_full: Dictionary = LegacyProfileManagerScript.load_profile(TEST_LEGACY_PATH)
	t.assert_eq((prof_full.get("unlocked_endings", {}) as Dictionary).size(), 9, "Todos os 9 finais devem persistir simultaneamente em profile_legacy.json")

	# =========================================================================
	# 3. MASTERY LADDER 1-10 REAL SIMULATION EFFECTS + HIDDEN UI IN NATION SELECT
	# =========================================================================
	var m0_st: RefCounted = GameStateScript.create_new("deu", catalog, 193810, "medium", "historical", [], 0)
	var m10_st: RefCounted = GameStateScript.create_new("deu", catalog, 193810, "medium", "historical", [], 10)
	t.assert_true(m10_st.global_tension > m0_st.global_tension + 7.0, "Maestria >= 4 deve aplicar bônus de +8 Tensão inicial")

	# Economy M10 vs M0 (lower revenue + higher military upkeep + higher overextension)
	m0_st.conquered_tributes["bol"] = {"ore": 4.0, "oil": 2.0, "food": 2.0, "treasury": 5.0, "doctrine": "cooperative"}
	m10_st.conquered_tributes["bol"] = {"ore": 4.0, "oil": 2.0, "food": 2.0, "treasury": 5.0, "doctrine": "cooperative"}
	var mult0: Dictionary = CabinetSystemScript.compute_multipliers(m0_st, catalog)
	var mult10: Dictionary = CabinetSystemScript.compute_multipliers(m10_st, catalog)
	var eco0: Dictionary = EconomySystemScript.preview_turn(m0_st, catalog, mult0)
	var eco10: Dictionary = EconomySystemScript.preview_turn(m10_st, catalog, mult10)
	t.assert_true(float(eco10["overextension_cost"]) > float(eco0["overextension_cost"]), "Maestria >= 1 deve elevar custo de Superextensão")
	t.assert_true(float(eco10["upkeep"]) > float(eco0["upkeep"]), "Maestria >= 3 deve elevar manutenção militar")
	t.assert_true(float(eco10["gross_revenue"]) < float(eco0["gross_revenue"]), "Maestria 10 deve reduzir receita fiscal em -10%")

	# Market M8 price inflation (+20%)
	var mkt0: Array = MarketSystemScript.list_offers(m0_st, catalog, "oil")
	var mkt10: Array = MarketSystemScript.list_offers(m10_st, catalog, "oil")
	t.assert_true(not mkt0.is_empty() and not mkt10.is_empty(), "Mercado Global deve retornar ofertas para M0 e M10")
	t.assert_true(float((mkt10[0] as Dictionary)["price"]) > float((mkt0[0] as Dictionary)["price"]), "Maestria >= 8 deve aplicar +20% nas cotações do Mercado Global")

	# War Fatigue M7 early trigger (war_turns = 5 warns on M7+, quiet on M0)
	m0_st.fronts.append({"id": "f0", "opponent_country_id": "usa", "name": "Teste", "progress": 0.0, "enemy_strength": 60.0, "player_divisions_assigned": 2, "status": "active"})
	m10_st.fronts.append({"id": "f10", "opponent_country_id": "usa", "name": "Teste", "progress": 0.0, "enemy_strength": 60.0, "player_divisions_assigned": 2, "status": "active"})
	m0_st.war_exhaustion_turns = 4
	m10_st.war_exhaustion_turns = 4
	var wf0: Dictionary = EconomySystemScript.apply_war_fatigue_step(m0_st)
	var wf10: Dictionary = EconomySystemScript.apply_war_fatigue_step(m10_st)
	t.assert_true(str(wf0.get("warning", "")).is_empty(), "Em M0, 5 turnos de guerra ainda não devem emitir alerta de Fadiga")
	t.assert_true(not str(wf10.get("warning", "")).is_empty(), "Em M7+, 5 turnos de guerra já devem emitir alerta antecipado de Fadiga")

	# Combat M10 enemy strength +15%
	var cr0: Array = CombatResolverScript.resolve_fronts(m0_st, mult0, 1.0, SeededRngScript.new(77))
	var cr10: Array = CombatResolverScript.resolve_fronts(m10_st, mult10, 1.0, SeededRngScript.new(77))
	t.assert_true(float((cr10[0] as Dictionary)["enemy_strength"]) > float((cr0[0] as Dictionary)["enemy_strength"]), "Maestria 10 deve elevar força inimiga em combate (+15%)")

	# GameState serialization round-trip preserves mastery_level, active_legacy_dossier_id & weekly_challenge_meta
	var rt_dict: Dictionary = m10_st.to_dict()
	var rt_state: RefCounted = GameStateScript.from_dict(rt_dict)
	t.assert_eq(rt_state.mastery_level, 10, "GameState.from_dict deve preservar mastery_level=10")

	# =========================================================================
	# 4. WEEKLY CHALLENGE 100% OFFLINE: DETERMINISM, SHORT RUN & SHARE CODE
	# =========================================================================
	var wk_a1: Dictionary = WeeklyChallengeSystemScript.generate_challenge(catalog, "2026-W48")
	var wk_a2: Dictionary = WeeklyChallengeSystemScript.generate_challenge(catalog, "2026-W48")
	var wk_b: Dictionary = WeeklyChallengeSystemScript.generate_challenge(catalog, "2026-W49")
	t.assert_eq(int(wk_a1["seed"]), int(wk_a2["seed"]), "Mesma semana (2026-W48) deve gerar seed idêntica deterministicamente")
	t.assert_eq(str(wk_a1["template_id"]), str(wk_a2["template_id"]), "Mesma semana deve escolher exatamente o mesmo cenário")
	t.assert_eq(str(wk_a1["country_id"]), str(wk_a2["country_id"]), "Mesma semana deve escolher exatamente o mesmo país")
	t.assert_true(int(wk_a1["seed"]) != int(wk_b["seed"]), "Semanas distintas (W48 vs W49) devem gerar seeds diferentes")
	t.assert_true(int(wk_a1["turn_limit"]) >= 12 and int(wk_a1["turn_limit"]) <= 16, "Desafio Semanal deve durar entre 12 e 16 turnos")

	var wk_state: RefCounted = WeeklyChallengeSystemScript.create_challenge_game_state(catalog, "2026-W48")
	t.assert_true(typeof(wk_state.weekly_challenge_meta) == TYPE_DICTIONARY, "Estado semanal deve carregar weekly_challenge_meta")
	# Simulate jumping to final turn and advancing via TurnEngine -> Weekly Victory + verified Share Code!
	wk_state.turn = wk_state.max_turns_in_era
	wk_state.nation["treasury"] = 200.0
	wk_state.nation["approval"] = 75.0
	var wk_res: Dictionary = TurnEngineScript.advance_turn(wk_state, catalog, false)
	t.assert_true(bool(wk_res.get("ok", false)), "Último turno do Desafio Semanal deve resolver sem erros")
	t.assert_true(wk_state.victory_completed, "Ao atingir turn_limit, Desafio Semanal deve concluir com vitória")
	var wk_end: Dictionary = wk_state.ending_record as Dictionary
	var sh_code: String = str(wk_end.get("weekly_share_code", ""))
	t.assert_true(sh_code.begins_with("HLW1-"), "Final do Desafio Semanal deve emitir Código de Legado HLW1-...")

	var val_ok: Dictionary = WeeklyChallengeSystemScript.validate_share_code(sh_code)
	t.assert_true(bool(val_ok.get("valid", false)), "Código de Legado semanal íntegro deve passar na validação de checksum")
	var tampered: String = sh_code.substr(0, sh_code.length() - 1) + ("0" if not sh_code.ends_with("0") else "F")
	var val_bad: Dictionary = WeeklyChallengeSystemScript.validate_share_code(tampered)
	t.assert_false(bool(val_bad.get("valid", true)), "Código de Legado adulterado deve ser rejeitado pelo checksum")

	# =========================================================================
	# 5. UI AUDIT: HIDDEN MASTERY VISIBILITY, MODALS >= 22px & 9:16 TITLE FIT
	# =========================================================================
	var host: Control = Control.new()
	host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(host)

	# 5A. NationSelectView: Mastery HIDDEN when 0 victories, VISIBLE when >= 1 victory
	var ns: Control = NationSelectScript.new()
	ns.size = Vector2(1080.0, 1920.0)
	host.add_child(ns)
	await tree.process_frame
	ns.call("populate", catalog, false, null, {"highest_mastery_unlocked": 0, "declassified_dossiers": []})
	var m_box: Control = ns.find_child("MasterySelectorBox", true, false) as Control
	t.assert_true(m_box != null and not m_box.visible, "Quarta Estrela (Maestria) DEVE ficar invisível antes da 1ª vitória")
	ns.call("populate", catalog, false, null, prof_full)
	t.assert_true(m_box != null and m_box.visible, "Quarta Estrela (Maestria) DEVE aparecer após desbloquear 1ª vitória")

	# 5B. RecapModal, LegacyHallModal, WeeklyChallengeModal & EndingEpilogueModal font audit (>= 22 px)
	var recap_m: ColorRect = RecapModalScript.new()
	recap_m.size = Vector2(1080.0, 1920.0)
	host.add_child(recap_m)
	var legacy_m: ColorRect = LegacyHallModalScript.new()
	legacy_m.size = Vector2(1080.0, 1920.0)
	host.add_child(legacy_m)
	var weekly_m: ColorRect = WeeklyChallengeModalScript.new()
	weekly_m.size = Vector2(1080.0, 1920.0)
	host.add_child(weekly_m)
	var epil_m: ColorRect = EndingEpilogueModalScript.new()
	epil_m.size = Vector2(1080.0, 1920.0)
	host.add_child(epil_m)
	var title_v: Control = TitleScreenScript.new()
	title_v.size = Vector2(1080.0, 1920.0)
	host.add_child(title_v)
	await tree.process_frame

	recap_m.call("show_recap", recap, 1)
	legacy_m.call("open_modal", prof_after_def, null)
	weekly_m.call("open_modal", wk_a1, {"2026-W48": {"best_score": 412.5, "share_code": sh_code}}, null)
	epil_m.call("show_ending", wk_end, 1, leg_def)
	title_v.call("refresh_save_state", peek, null)
	await tree.process_frame

	t.assert_eq(_count_small_fonts(recap_m, 22), 0, "RecapModal não pode ter fontes abaixo de 22 px")
	t.assert_eq(_count_small_fonts(legacy_m, 22), 0, "LegacyHallModal não pode ter fontes abaixo de 22 px")
	t.assert_eq(_count_small_fonts(weekly_m, 22), 0, "WeeklyChallengeModal não pode ter fontes abaixo de 22 px")
	t.assert_eq(_count_small_fonts(epil_m, 22), 0, "EndingEpilogueModal v1.0 não pode ter fontes abaixo de 22 px")
	t.assert_eq(_count_small_fonts(title_v, 22), 0, "TitleScreen v1.0 não pode ter fontes abaixo de 22 px")
	t.assert_eq(_count_small_fonts(ns, 22), 0, "NationSelect v1.0 não pode ter fontes abaixo de 22 px")

	# TitleScreen 9:16 vertical fit check (footer must stay within 1920 px viewport!)
	var footer: Control = title_v.find_child("TitleCreditsFooter", true, false) as Control
	t.assert_true(footer != null and footer.get_global_rect().end.y <= 1922.0, "Rodapé da TitleScreen v1.0 deve caber perfeitamente em 9:16 (1080x1920), end.y=%.1f" % (footer.get_global_rect().end.y if footer != null else -1.0))

	# =========================================================================
	# 5C. v1.0.1 DEVICE REGRESSION CHECKS (SCROLL, HOVER, MAPTAB 50% & 2GB RAM)
	# =========================================================================
	# (A) CabinetFormationScreen: scrollbar hidden + touch passthrough on all cards
	var cab_form: Control = CabinetFormationScreenScript.new()
	cab_form.size = Vector2(1080.0, 1920.0)
	host.add_child(cab_form)
	cab_form.call("start_for_state", gs, catalog, null)
	await tree.process_frame
	var cab_scroll: ScrollContainer = cab_form.find_child("*Scroll*", true, false) as ScrollContainer
	if cab_scroll == null:
		for ch_c: Node in cab_form.find_children("*", "ScrollContainer", true, false):
			cab_scroll = ch_c as ScrollContainer
			break
	t.assert_true(cab_scroll != null and cab_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "Formação do Gabinete deve ocultar a barra lateral (SCROLL_MODE_SHOW_NEVER) permitindo rolagem direta na tela")
	var ctx_p: Control = cab_form.find_child("GlobalContextPanel", true, false) as Control
	t.assert_true(ctx_p != null and ctx_p.mouse_filter == Control.MOUSE_FILTER_PASS, "Cartões da Formação do Gabinete devem usar MOUSE_FILTER_PASS para rolar ao arrastar a tela")

	# (B) MapTab: zero horizontal overflow (< 1032px) + hidden scrollbar + 50% expandable sheet
	var mt: PanelContainer = MapTabScript.new()
	mt.size = Vector2(1032.0, 420.0)
	host.add_child(mt)
	mt.call("apply_responsive_height", 1420.0)
	mt.call("refresh", gs, catalog, "bra", null)
	await tree.process_frame
	t.assert_true(mt.get_combined_minimum_size().x <= 1032.0, "MapTab do país do jogador não pode estourar 1032px nem arrastar para a direita (min_x=%.1f)" % mt.get_combined_minimum_size().x)
	var compact_h: float = mt.custom_minimum_size.y
	mt.call("set_sheet_expanded", true)
	t.assert_true(bool(mt.call("is_sheet_expanded")) and mt.custom_minimum_size.y > compact_h + 120.0, "Gaveta MapTab expandida deve ocupar ~50%% da tela (compact=%.0f, expanded=%.0f)" % [compact_h, mt.custom_minimum_size.y])
	mt.call("set_sheet_expanded", false)
	t.assert_false(bool(mt.call("is_sheet_expanded")), "Gaveta MapTab deve retornar ao modo compacto corretamente")

	# (C) CartographicCamera2D: mouse hover (button_mask=0) & orphan screen drag NEVER pan map
	var cam: Camera2D = CartographicCameraScript.new()
	host.add_child(cam)
	cam.call("set_viewport_size_hint", Vector2(1080.0, 1920.0))
	var pos_before: Vector2 = cam.position
	var hover_ev: InputEventMouseMotion = InputEventMouseMotion.new()
	hover_ev.relative = Vector2(180.0, -90.0)
	hover_ev.button_mask = 0
	cam.call("handle_input", hover_ev, Vector2(540.0, 960.0))
	var orphan_drag: InputEventScreenDrag = InputEventScreenDrag.new()
	orphan_drag.index = 0
	orphan_drag.position = Vector2(400.0, 700.0)
	orphan_drag.relative = Vector2(120.0, 80.0)
	cam.call("handle_input", orphan_drag, Vector2(400.0, 700.0))
	t.assert_true(cam.position.distance_to(pos_before) < 0.01, "Hover de mouse (sem clique) ou drag órfão nunca podem arrastar o mapa")

	# (D) PerformanceManager: Android Emulator detection + progressive anti-freeze hitch downgrade (> 1s freeze!)
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("Android Emulator OpenGL ES Translator", 4, 2048), "ultra_light", "Emulador Android 2 GB deve detectar automaticamente Ultra-Leve")
	var pm_hitch: RefCounted = PerformanceManagerScript.new()
	pm_hitch.configure_from_setting("balanced")
	pm_hitch.record_frame_delta(1.25) # Travamento severo > 1s (conta como 2 engasgos)
	var step1: Dictionary = pm_hitch.record_frame_delta(0.25) # +1 engasgo -> total 3 -> reduz para eco!
	t.assert_eq(str(step1.get("tier", "")), "eco", "Governador anti-travamento deve reduzir progressivamente de balanced para eco após freezes")
	var step2: Dictionary = pm_hitch.record_transition_duration_ms(520.0)
	if step2.is_empty():
		step2 = pm_hitch.record_transition_duration_ms(260.0)
	t.assert_eq(str(step2.get("tier", "")), "ultra_light", "Transições lentas sucessivas devem degradar progressivamente até ultra_light")

	host.queue_free()
	await tree.process_frame

	# =========================================================================
	# 6. BOOT SPLASH AUTORAL & MANIFESTO ANDROID v1.0.1 100% OFFLINE
	# =========================================================================
	var proj_txt: String = FileAccess.get_file_as_string("res://project.godot")
	t.assert_contains(proj_txt, "boot_splash/show_image=false", "project.godot deve ocultar a splash padrão da logo Godot")
	var exp_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	t.assert_contains(exp_txt, "version/name=\"1.1.0\"", "export_presets.cfg deve estar configurado para versão 1.1.0")
	t.assert_contains(exp_txt, "permissions/internet=false", "APK deve manter permissions/internet=false (100% offline)")

	_cleanup_test_files()


static func _count_small_fonts(node: Node, min_px: int) -> int:
	var bad: int = 0
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.visible and (ctrl is Label or ctrl is Button):
			var fs: int = ctrl.get_theme_font_size("font_size")
			if fs > 0 and fs < min_px:
				bad += 1
	for ch: Node in node.get_children():
		bad += _count_small_fonts(ch, min_px)
	return bad


static func _cleanup_test_files() -> void:
	for p: String in [TEST_LEGACY_PATH, TEST_LEGACY_PATH + ".bak", TEST_LEGACY_PATH + ".tmp", TEST_SAVE_PATH, TEST_SAVE_PATH + ".bak", TEST_SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
