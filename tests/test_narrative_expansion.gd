class_name TestNarrativeExpansion
extends RefCounted
## Suíte Automatizada da Bíblia de Enredo, História Alternativa, Dificuldade,
## 30 Debates, 42 Eventos/Dilemas, Mercado Global, Doutrinas de Ocupação e 9 Finais.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const AlternateHistoryDirectorScript = preload("res://core/alternate_history_director.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const NationSelectScript = preload("res://scenes/ui/nation_select.gd")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const EndingEpilogueModalScript = preload("res://scenes/ui/ending_epilogue_modal.gd")

const TEST_V4_SAVE: String = "user://saves/test_narrative_v4.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo expandido deve carregar sem erros")
	t.assert_eq(catalog.alt_history_scenarios.size(), 6, "Devem existir exatamente 6 Cenários de Virada de História Alternativa")
	t.assert_eq(catalog.random_events.size(), 42, "Devem existir exatamente 42 eventos (30 orgânicos + 12 dilemas diplomáticos)")

	# 1. Boot Splash Removal Check
	var show_boot_img: bool = bool(ProjectSettings.get_setting("application/boot_splash/show_image", true))
	t.assert_false(show_boot_img, "Logo de boot do Godot deve estar desativada (boot_splash/show_image = false)")

	# 2. AlternateHistoryDirector: All 6 Scenarios + Incompatibility Rules
	var st_wh: RefCounted = GameStateScript.create_new("bra", catalog, 193810, "medium", "divergent", ["alt_washington_hardline"])
	t.assert_eq(str((st_wh.ai_nations["usa"] as Dictionary)["bloc"]), "axis", "Washington Linha-Dura deve migrar EUA para o Eixo")
	t.assert_eq(st_wh.alt_history_bulletins.size(), 1, "Deve registrar Boletim/Telegrama de 1938")

	var st_bm: RefCounted = GameStateScript.create_new("gbr", catalog, 193811, "medium", "divergent", ["alt_berlin_moscow_pact"])
	t.assert_eq(str((st_bm.ai_nations["ussr"] as Dictionary)["bloc"]), "axis", "Pacto Berlim-Moscou deve unir URSS ao bloco de Berlim")

	var st_bc: RefCounted = GameStateScript.create_new("bra", catalog, 193812, "medium", "divergent", ["alt_berlin_democratic_coup"])
	t.assert_eq(str((st_bc.ai_nations["deu"] as Dictionary)["bloc"]), "allies", "Golpe Democrático em Berlim deve alinhar Alemanha aos Aliados")

	var st_sl: RefCounted = GameStateScript.create_new("bra", catalog, 193813, "medium", "divergent", ["alt_sovereign_south"])
	t.assert_eq(st_sl.player_bloc, "sovereign_league", "Liga Soberana do Sul deve colocar Brasil no 4º bloco sovereign_league")
	t.assert_eq(str((st_sl.ai_nations["irn"] as Dictionary)["bloc"]), "sovereign_league", "Irã deve integrar a Liga Soberana do Sul")
	t.assert_eq(str((st_sl.ai_nations["che"] as Dictionary)["bloc"]), "sovereign_league", "Suíça deve integrar a Liga Soberana do Sul")

	var st_pi: RefCounted = GameStateScript.create_new("usa", catalog, 193814, "medium", "divergent", ["alt_pacific_isolation"])
	t.assert_eq(str((st_pi.ai_nations["jpn"] as Dictionary)["bloc"]), "pacific_empire", "Império do Pacífico Isolado deve separar Japão do Eixo europeu")

	var st_af: RefCounted = GameStateScript.create_new("bra", catalog, 193815, "medium", "divergent", ["alt_atlantic_fracture"])
	t.assert_true(float((st_af.ai_nations["gbr"] as Dictionary)["relation_with_player"]) >= 25.0, "Fratura Atlântica deve aproximar Reino Unido do Brasil (+22 Relação)")

	for s_i: int in range(15):
		var rolled: Array[String] = AlternateHistoryDirectorScript.roll_scenarios_for_seed(catalog, 5000 + s_i * 37, 2)
		t.assert_false(rolled.has("alt_washington_hardline") and rolled.has("alt_berlin_democratic_coup"), "Cenários incompatíveis nunca devem ser sorteados juntos")

	# 3. Expanded 30-Debate Candidacy Pool (Scenario-Reactive + National Identity + Coastal Filter)
	var sess_div_bra: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193899, true, ["alt_washington_hardline"], "hard", "divergent")
	var deb_ids_bra: Array = sess_div_bra["selected_debate_ids"] as Array
	t.assert_true(deb_ids_bra.has("deb_alt_usa_axis"), "Eleição divergente com Washington Linha-Dura deve injetar debate 'deb_alt_usa_axis'")
	t.assert_true(deb_ids_bra.has("deb_id_brazil_steel"), "Eleição expandida com Brasil deve incluir debate de identidade 'deb_id_brazil_steel'")

	var sess_che: Dictionary = CandidacySystemScript.start_candidacy("che", catalog, 193877, true, [], "medium", "historical")
	var che_debs: Array = sess_che["selected_debate_ids"] as Array
	t.assert_true(che_debs.has("deb_id_swiss_vault"), "Eleição expandida da Suíça deve incluir debate 'deb_id_swiss_vault'")
	t.assert_false(che_debs.has("deb_coastal_ports"), "País sem mar (Suíça) jamais deve receber debate portuário costeiro")

	# 4. RandomEventSystem (30 Organic Events + 12 Diplomatic Dilemmas)
	var st_ev: RefCounted = GameStateScript.create_new("bra", catalog, 194001)
	st_ev.random_event_cooldown_weeks = 0
	var forced_ev: Dictionary = RandomEventSystemScript.try_trigger_organic_event(st_ev, catalog, true)
	t.assert_false(forced_ev.is_empty(), "RandomEventSystem deve sortear evento orgânico mesmo com nação 100% estável")
	t.assert_true(st_ev.random_event_cooldown_weeks > 0, "Disparo de evento deve ativar janela de recarga para não fazer spam")

	# 4a) Patent Swap unlocks 1 Workshop part
	var parts_before: int = st_ev.unlocked_part_ids.size()
	var pat_res: Dictionary = RandomEventSystemScript.resolve_random_event(st_ev, catalog, "dilem_patent_swap", "buy_patent")
	t.assert_true(bool(pat_res.get("ok", false)), "Dilema de Troca de Patentes deve executar com sucesso")
	t.assert_eq(st_ev.unlocked_part_ids.size(), parts_before + 1, "Comprar patente deve desbloquear imediatamente +1 peça na Oficina")

	# 4b) Allied War Loan deducts $25M now and pays +$36M + Ore/Oil in 4 turns
	var loan_res: Dictionary = RandomEventSystemScript.resolve_random_event(st_ev, catalog, "dilem_allied_war_loan", "extend_war_loan")
	t.assert_true(bool(loan_res.get("ok", false)) and st_ev.pending_loan_repayments.size() == 1, "Empréstimo de guerra deve agendar pagamento futuro em T+4")
	for _lt: int in range(4):
		TurnEngineScript.advance_turn(st_ev, catalog, false)
	t.assert_eq(st_ev.pending_loan_repayments.size(), 0, "Após 4 turnos, empréstimo aliado deve ser liquidado automaticamente")

	# 4c) Separate Peace / Bloc Betrayal
	var st_betray: RefCounted = GameStateScript.create_new("gbr", catalog, 194005)
	BlocAIScript.open_front(st_betray, catalog, "deu")
	t.assert_eq(st_betray.player_bloc, "allies", "Reino Unido começa nos Aliados")
	var bet_res: Dictionary = RandomEventSystemScript.resolve_random_event(st_betray, catalog, "dilem_bloc_betrayal", "betray_bloc")
	t.assert_true(bool(bet_res.get("ok", false)), "Dilema de Paz Separada deve resolver")
	t.assert_eq(st_betray.player_bloc, "non_aligned", "Trair o bloco deve converter o jogador para Não-Alinhado")
	t.assert_eq(st_betray.get_active_fronts_count(), 0, "Paz separada deve encerrar frentes defensivas ativas")

	# 4d) Casus Belli: Torpedoed Merchant Ships opens front
	var st_cb: RefCounted = GameStateScript.create_new("bra", catalog, 194009)
	var cb_res: Dictionary = RandomEventSystemScript.resolve_random_event(st_cb, catalog, "dilem_casus_belli_ships", "declare_retaliation_war")
	t.assert_true(bool(cb_res.get("ok", false)) and st_cb.get_active_fronts_count() >= 1, "Casus Belli de navios torpedeados deve abrir frente militar")

	# 5. Global Resource Market (Ally Discount + Blocked Enemy in War/Embargo)
	var st_mkt: RefCounted = GameStateScript.create_new("gbr", catalog, 194100)
	st_mkt.nation["treasury"] = 200.0
	DiplomacySystemScript.declare_war_on_country(st_mkt, catalog, "irn", 0.99)
	var oil_offers: Array = MarketSystemScript.list_offers(st_mkt, catalog, "oil")
	t.assert_true(oil_offers.size() >= 2, "Mercado Global deve listar exportadores de Petróleo")

	var usa_offer: Dictionary = {}
	var irn_offer: Dictionary = {}
	for off_v: Variant in oil_offers:
		var off: Dictionary = off_v as Dictionary
		if str(off["country_id"]) == "usa":
			usa_offer = off
		elif str(off["country_id"]) == "irn":
			irn_offer = off

	t.assert_near(float(usa_offer.get("price", 0.0)), 14.0, 0.05, "Aliado formal (EUA) deve oferecer lote de Petróleo com desconto ($ 14M)")
	t.assert_true(bool(irn_offer.get("blocked", false)), "País inimigo em guerra (Irã) deve aparecer BLOQUEADO no Mercado Global")

	var blocked_buy: Dictionary = MarketSystemScript.buy_resource_lot(st_mkt, catalog, "irn", "oil")
	t.assert_false(bool(blocked_buy.get("ok", true)), "Compra de país bloqueado em guerra/embargo deve ser recusada")

	var oil_before_buy: float = float((st_mkt.nation["stockpile"] as Dictionary)["oil"])
	var ok_buy: Dictionary = MarketSystemScript.buy_resource_lot(st_mkt, catalog, "usa", "oil")
	t.assert_true(bool(ok_buy.get("ok", false)), "Compra de lote de aliado deve ter sucesso")
	t.assert_near(float((st_mkt.nation["stockpile"] as Dictionary)["oil"]), oil_before_buy + 12.0, 0.05, "Compra no Mercado Global deve somar +12 Petróleo")

	# 6. Occupation Doctrines (Cooperative 30% vs. Extractive 70% + Garrison Check) & Generational Ministers
	var st_occ: RefCounted = GameStateScript.create_new("deu", catalog, 194200)
	DiplomacySystemScript.declare_war_on_country(st_occ, catalog, "bol", 0.99)
	var f0: Dictionary = (st_occ.fronts[0] as Dictionary).duplicate(true)
	f0["progress"] = 95.0
	f0["enemy_strength"] = 20.0
	f0["player_divisions_assigned"] = 6
	st_occ.fronts[0] = f0
	CombatResolverScript.resolve_fronts(st_occ, {"defense": 1.2, "armored_doctrine_bonus": 0.0}, 1.0, SeededRngScript.new(12))
	t.assert_true(st_occ.conquered_tributes.has("bol"), "Vitória de invasão (100%) deve registrar território ocupado")
	t.assert_true(typeof(st_occ.pending_occupation_choice) == TYPE_DICTIONARY, "Vitória de invasão deve solicitar escolha de Doutrina de Ocupação")

	var ext_set: Dictionary = DiplomacySystemScript.set_occupation_doctrine(st_occ, catalog, "bol", "extractive")
	t.assert_true(bool(ext_set.get("ok", false)), "Deve alternar para Extração Militar Forçada (70%)")
	t.assert_near(float((st_occ.conquered_tributes["bol"] as Dictionary)["treasury"]), 12.0, 0.05, "Extração Militar deve render $ 12M/turno")

	# Force 0 free divisions -> triggers occupation unrest in EconomySystem
	st_occ.nation["divisions"] = 0
	var occ_econ: Dictionary = EconomySystemScript.process_turn(st_occ, catalog, CabinetSystemScript.compute_multipliers(st_occ, catalog))
	t.assert_eq(int(occ_econ.get("occupation_unrest", 0)), 1, "Extração Militar sem divisão livre de guarnição deve gerar revolta")

	# Generational Ministers across Era 1 -> Era 2 -> Era 3 + Sovereign League winning Era 1
	var m_era1: Dictionary = catalog.get_minister_for_era("min_def_1", 1)
	var m_era2: Dictionary = catalog.get_minister_for_era("min_def_1", 2)
	var m_era3: Dictionary = catalog.get_minister_for_era("min_def_1", 3)
	t.assert_true(str(m_era1["name"]) != str(m_era2["name"]) and str(m_era2["name"]) != str(m_era3["name"]), "Ministros devem renovar nomes geracionais em 1950 (Era II) e 2025 (Era III)")

	st_sl.nation["divisions"] = 28
	st_sl.nation["industry"] = 95.0
	st_sl.nation["research"] = 90.0
	st_sl.era_transition_ready = true
	var sl_trans: Dictionary = EraTransitionSystemScript.transition_to_next_era(st_sl, catalog, false)
	t.assert_true(bool(sl_trans.get("ok", false)), "Liga Soberana do Sul deve transitar para Era II")
	t.assert_eq(str((sl_trans["transition"] as Dictionary)["winning_bloc"]), "sovereign_league", "Liga Soberana fortalecida deve poder vencer a Era I e fundar Polo da Guerra Fria")

	# 7. Global Difficulty Modes (Easy / Medium / Hard)
	var st_easy: RefCounted = GameStateScript.create_new("bra", catalog, 193801, "easy", "historical")
	var st_med: RefCounted = GameStateScript.create_new("bra", catalog, 193801, "medium", "historical")
	var st_hard: RefCounted = GameStateScript.create_new("bra", catalog, 193801, "hard", "historical")
	t.assert_true(float(st_easy.nation["treasury"]) > float(st_med.nation["treasury"]) and float(st_med.nation["treasury"]) > float(st_hard.nation["treasury"]), "Caixa inicial deve escalar Fácil (+25%) > Médio (100%) > Difícil (-15%)")

	var ec_easy: Dictionary = EconomySystemScript.process_turn(st_easy, catalog, CabinetSystemScript.compute_multipliers(st_easy, catalog))
	var ec_med: Dictionary = EconomySystemScript.process_turn(st_med, catalog, CabinetSystemScript.compute_multipliers(st_med, catalog))
	var ec_hard: Dictionary = EconomySystemScript.process_turn(st_hard, catalog, CabinetSystemScript.compute_multipliers(st_hard, catalog))
	t.assert_true(float(ec_easy["gross_revenue"]) > float(ec_med["gross_revenue"]) and float(ec_med["gross_revenue"]) > float(ec_hard["gross_revenue"]), "Receita bruta deve escalar Fácil (1.20x) > Médio (1.00x) > Difícil (0.88x)")

	st_easy.nation["health"] = 30.0
	st_hard.nation["health"] = 30.0
	CrisisDirectorScript.evaluate_turn(st_easy, catalog)
	CrisisDirectorScript.evaluate_turn(st_hard, catalog)
	t.assert_eq(int((st_easy.active_warnings[0] as Dictionary)["turns_remaining"]), 3, "Modo Fácil deve conceder 3 turnos de aviso prévio em crises severas")
	t.assert_eq(int((st_hard.active_warnings[0] as Dictionary)["turns_remaining"]), 1, "Modo Difícil deve conceder 1 turno de aviso prévio em crises severas")

	# Easy mode never triggers abrupt Game Over even in deep deficit
	st_easy.nation["treasury"] = -250.0
	for _ez: int in range(4):
		var ez_def: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(st_easy, catalog)
		t.assert_false(bool(ez_def.get("defeated", true)), "Modo Fácil deve emitir alertas sem causar derrota abrupta")

	# 8. All 9 Multiple Endings (6 Victories + 3 Defeats) & Schema v3->v4 Migration
	# Victory 1: Hegemony
	var e1: RefCounted = GameStateScript.create_new("usa", catalog, 195001)
	e1.era = 3
	e1.nation["divisions"] = 35
	e1.nation["industry"] = 98.0
	e1.nation["research"] = 96.0
	e1.conquered_tributes = {"deu": {}, "jpn": {}}
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e1, catalog)["id"]), "end_hegemony", "Final 1 deve ser Hegemonia Global Absoluta")

	# Victory 2: Architect of New Order
	var e2: RefCounted = GameStateScript.create_new("gbr", catalog, 195002)
	e2.era = 3
	e2.player_bloc = "pole_alpha"
	e2.nation["approval"] = 78.0
	e2.nation["divisions"] = 14
	for ally_cid: String in ["usa", "bra", "che"]:
		var ai_a: Dictionary = (e2.ai_nations[ally_cid] as Dictionary).duplicate(true)
		ai_a["bloc"] = "pole_alpha"
		ai_a["relation_with_player"] = 65.0
		e2.ai_nations[ally_cid] = ai_a
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e2, catalog)["id"]), "end_new_order", "Final 2 deve ser Arquiteto da Nova Ordem")

	# Victory 3: Tech Vanguard
	var e3: RefCounted = GameStateScript.create_new("che", catalog, 195003)
	e3.era = 3
	e3.nation["research"] = 94.0
	e3.cyber_defense_level = 90.0
	e3.blueprints.append({"id": "bp_drone", "name": "Falcão Orbital", "era_designed": 3, "units_in_service": 4})
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e3, catalog)["id"]), "end_tech_vanguard", "Final 3 deve ser Vanguarda Tecnológica")

	# Victory 4: Armed Peace
	var e4: RefCounted = GameStateScript.create_new("bra", catalog, 195004)
	e4.era = 3
	e4.player_invasions_launched = 0
	e4.nation["health"] = 84.0
	e4.nation["approval"] = 82.0
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e4, catalog)["id"]), "end_armed_peace", "Final 4 deve ser Potência da Paz Armada")

	# Victory 5: Iron Empire
	var e5: RefCounted = GameStateScript.create_new("bol", catalog, 195005)
	e5.era = 3
	e5.nation["divisions"] = 2
	e5.nation["industry"] = 25.0
	e5.nation["research"] = 25.0
	e5.nation["approval"] = 42.0
	e5.global_tension = 85.0
	e5.conquered_tributes = {"che": {}, "irn": {}, "bra": {}}
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e5, catalog)["id"]), "end_iron_empire", "Final 5 deve ser Império de Ferro")

	# Victory 6: Survivor of History
	var e6: RefCounted = GameStateScript.create_new("bol", catalog, 195006)
	e6.era = 3
	e6.player_invasions_launched = 1
	e6.nation["approval"] = 58.0
	t.assert_eq(str(EndingSystemScript.evaluate_victory_ending(e6, catalog)["id"]), "end_survivor", "Final 6 deve ser Sobrevivente da História")

	# Defeat 7: Territorial Capitulation
	var d7: RefCounted = GameStateScript.create_new("bol", catalog, 195007, "medium")
	d7.defensive_fronts_lost_in_era = 2
	var r7: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(d7, catalog)
	t.assert_true(bool(r7.get("defeated", false)) and str(r7.get("ending_id", "")) == "defeat_capitulation", "Final 7 deve ser Capitulação Territorial após perder 2 frentes defensivas")

	# Defeat 8: Coup d'État
	var d8: RefCounted = GameStateScript.create_new("bol", catalog, 195008, "hard")
	d8.nation["approval"] = 10.0
	EndingSystemScript.update_turn_streaks_and_check_defeat(d8, catalog)
	var r8: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(d8, catalog)
	t.assert_true(bool(r8.get("defeated", false)) and str(r8.get("ending_id", "")) == "defeat_coup", "Final 8 deve ser Golpe de Estado após aprovação < 15% sustentada")

	# Defeat 9: Sovereign Bankruptcy
	var d9: RefCounted = GameStateScript.create_new("bol", catalog, 195009, "hard")
	d9.nation["treasury"] = -180.0
	EndingSystemScript.update_turn_streaks_and_check_defeat(d9, catalog)
	var r9: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(d9, catalog)
	t.assert_true(bool(r9.get("defeated", false)) and str(r9.get("ending_id", "")) == "defeat_bankruptcy", "Final 9 deve ser Falência Soberana após Caixa < -$ 150M sustentado")

	# Save v5 Round-Trip + v4 -> v5 Migration
	SaveManagerScript.save_game(e3, TEST_V4_SAVE)
	var loaded_v5: Dictionary = SaveManagerScript.load_game(TEST_V4_SAVE)
	t.assert_true(bool(loaded_v5.get("ok", false)) and int(loaded_v5.get("schema_version", 0)) == SaveManagerScript.CURRENT_SCHEMA_VERSION, "Save schema v5 deve gravar e recarregar o dossiê completo")

	var v4_dict: Dictionary = e3.to_dict()
	v4_dict.erase("phase_index")
	v4_dict.erase("phase_id")
	v4_dict.erase("active_megaproject")
	v4_dict["era"] = 2
	v4_dict["max_turns_in_era"] = 20
	var f_v4: FileAccess = FileAccess.open(TEST_V4_SAVE, FileAccess.WRITE)
	if f_v4 != null:
		f_v4.store_string(JSON.stringify({"schema_version": 4, "saved_at": "2026-11-27T18:00:00", "app_version": "0.7.0", "state": v4_dict}, "\t"))
		f_v4.close()
	var mig_v4: Dictionary = SaveManagerScript.load_game(TEST_V4_SAVE)
	t.assert_true(bool(mig_v4.get("ok", false)) and int(mig_v4.get("migrated_from", 0)) == 4, "Save legado v4 deve migrar sem perda para schema v5")
	t.assert_eq(int((mig_v4["state"] as RefCounted).phase_index), 3, "Save v4 na Era 2 deve mapear para Fase 3 (era_2_coldwar)")
	SaveManagerScript.delete_save(TEST_V4_SAVE)

	# 9. UI Instantiation & >= 22px Typography Check on New/Expanded Screens
	var ns: Control = NationSelectScript.new()
	ns.call("_ready")
	ns.call("populate", catalog, false)
	t.assert_eq(_count_fonts_below_22(ns), 0, "NationSelectView com seletores de Dificuldade e Linha Divergente deve manter todas as fontes >= 22px")
	ns.free()

	var ct: Control = CountryTabScript.new()
	ct.call("_ready")
	ct.call("refresh", st_mkt, catalog)
	t.assert_eq(_count_fonts_below_22(ct), 0, "CountryTab com Mercado Global e Territórios Ocupados deve manter todas as fontes >= 22px")
	ct.free()

	var cm: ColorRect = CrisisModalScript.new()
	cm.call("_ready")
	cm.call("show_random_event", catalog.get_random_event("dilem_patent_swap"), 1)
	t.assert_eq(_count_fonts_below_22(cm), 0, "CrisisModal em modo Evento/Dilema deve manter todas as fontes >= 22px")
	cm.free()

	var em: ColorRect = EndingEpilogueModalScript.new()
	em.call("_ready")
	em.call("show_ending", e1.ending_record as Dictionary, 3)
	t.assert_eq(_count_fonts_below_22(em), 0, "EndingEpilogueModal (9 Finais) deve manter todas as fontes >= 22px")
	em.free()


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
