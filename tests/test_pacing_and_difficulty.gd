class_name TestPacingAndDifficulty
extends RefCounted
## Suíte 14 (v0.8.0) — Linha do Tempo em 6 Fases + Endgame Infinito (2035+),
## 12 Megaprojetos Nacionais (Pausa/Retomada & Exportação), Eleições Periódicas,
## 3 Modos de Dificuldade, 5 Freios Anti-Snowball e 3 Derrotas Justas com Alertas Prévios.

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const TopHudScript = preload("res://scenes/ui/top_hud.gd")
const BottomNavScript = preload("res://scenes/ui/bottom_nav.gd")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")
const CandidacyScreenScript = preload("res://scenes/ui/candidacy_screen.gd")
const EndingEpilogueModalScript = preload("res://scenes/ui/ending_epilogue_modal.gd")

const TEST_EXPORT_PATH: String = "user://saves/test_empire_summary_v08.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "v0.8: Catálogo completo com megaprojects.json deve carregar")

	# 1. Six-Phase Table & Continuous Progression into Phase 6 (Endgame Infinite 2035+)
	_test_six_phases_and_endgame_infinite(t, catalog)

	# 2. National Megaprojects (8-14 turns, Zeigarnik Pause/Switch, Stall, Repeatable Orbital & Export)
	_test_megaprojects_and_export(t, catalog)

	# 3. Periodic Mid-Term Elections (Every 16 Turns in Peace/Endgame)
	_test_periodic_midterm_elections(t, catalog)

	# 4. Five Mathematical Anti-Snowball Brakes & Difficulty Calibration (Easy / Medium / Hard)
	_test_anti_snowball_brakes_and_difficulty(t, catalog)

	# 5. Three Fair Defeat Conditions with Preventive Warnings & Easy Assisted Reconstruction
	_test_fair_defeats_and_easy_reconstruction(t, catalog)

	# 6. v0.8 UI Integration & >= 22px Font Legibility Verification
	await _test_v08_ui_integration(t, tree, catalog)


static func _test_six_phases_and_endgame_infinite(t: RefCounted, catalog: RefCounted) -> void:
	var expected_turns: Dictionary = {1: 32, 2: 28, 3: 48, 4: 44, 5: 40, 6: 0}
	var expected_ids: Dictionary = {
		1: "era_1_ww2",
		2: "peace_1_rebuild",
		3: "era_2_coldwar",
		4: "peace_2_global",
		5: "era_3_ww3",
		6: "endgame_infinite"
	}
	for p_idx: int in range(1, 7):
		var meta: Dictionary = GameStateScript.PHASE_TABLE.get(p_idx, {}) as Dictionary
		t.assert_eq(str(meta.get("id", "")), str(expected_ids[p_idx]), "v0.8: Fase %d id correto" % p_idx)
		t.assert_eq(int(meta.get("max_turns", -1)), int(expected_turns[p_idx]), "v0.8: Fase %d max_turns exato" % p_idx)

	var st: RefCounted = GameStateScript.create_new("bra", catalog, 202608, "easy", "historical")
	for ph: int in range(1, 6):
		t.assert_eq(st.phase_index, ph, "v0.8: Campanha entra na Fase %d" % ph)
		var turns_to_run: int = st.max_turns_in_era
		_advance_cleanly(st, catalog, turns_to_run)
		if ph < 5:
			t.assert_true(st.era_transition_ready, "v0.8: Fim da Fase %d marca era_transition_ready" % ph)
			var tr_res: Dictionary = EraTransitionSystemScript.transition_to_next_phase(st, catalog, false)
			t.assert_true(bool(tr_res.get("ok", false)), "v0.8: Transição da Fase %d para %d com sucesso" % [ph, ph + 1])

	t.assert_eq(st.total_turns_elapsed, 192, "v0.8: Soma das 5 fases finitas totaliza 192 turnos (1938–2035)")
	t.assert_true(st.victory_completed and typeof(st.ending_record) == TYPE_DICTIONARY, "v0.8: Fim da Fase 5 (2035) avalia o epílogo de vitória")

	# Enter Phase 6: New Global Order (2035+ Infinite)
	var inf_res: Dictionary = EraTransitionSystemScript.enter_endgame_infinite(st, catalog, false)
	t.assert_true(bool(inf_res.get("ok", false)), "v0.8: Entrada no Endgame Infinito (2035+) bem-sucedida")
	t.assert_eq(st.phase_index, 6, "v0.8: phase_index == 6")
	t.assert_eq(st.phase_id, "endgame_infinite", "v0.8: phase_id == endgame_infinite")
	t.assert_true(st.is_endgame_infinite and st.max_turns_in_era == 0, "v0.8: Modo infinito tem max_turns_in_era == 0")
	t.assert_false(st.victory_completed, "v0.8: victory_completed liberado para continuar jogando indefinidamente")
	t.assert_true(typeof(st.achieved_victory_record) == TYPE_DICTIONARY, "v0.8: Epílogo histórico conquistado fica preservado em achieved_victory_record")

	# Advance 18 extra infinite turns past 2035!
	_advance_cleanly(st, catalog, 18)
	t.assert_eq(st.total_turns_elapsed, 210, "v0.8: Modo infinito avança além de 2035 (210 turnos acumulados) sem travar")
	t.assert_true(st.year >= 2039, "v0.8: Calendário pós-2035 avança continuamente (ano %d)" % st.year)
	t.assert_false(st.era_transition_ready, "v0.8: Modo infinito nunca trava em era_transition_ready")


static func _test_megaprojects_and_export(t: RefCounted, catalog: RefCounted) -> void:
	t.assert_eq(catalog.megaprojects.size(), 12, "v0.8: 12 Megaprojetos carregados")
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 202609, "medium")
	st.nation["treasury"] = 300.0
	(st.nation["stockpile"] as Dictionary)["ore"] = 120.0

	# Start Plano Nacional de Reconstrução & Siderurgia (9 turns)
	var s1: Dictionary = MegaprojectSystemScript.start_megaproject(st, catalog, "mp_steel_reconstruction")
	t.assert_true(bool(s1.get("ok", false)), "v0.8: Iniciar Plano Nacional de Siderurgia na Fase 1")
	for _i: int in range(3):
		var adv_mp: Dictionary = MegaprojectSystemScript.advance_turn(st, catalog)
		t.assert_false(bool(adv_mp.get("completed", true)), "v0.8: Após <= 3T ainda em obra")
	t.assert_eq(int((st.active_megaproject as Dictionary).get("turns_invested", 0)), 3, "v0.8: 3/9 turnos investidos")

	# Switch to Rede Integrada de Saneamento -> preserves 3 turns of Siderurgia in paused_megaprojects!
	var s2: Dictionary = MegaprojectSystemScript.start_megaproject(st, catalog, "mp_public_sanitation_net")
	t.assert_true(bool(s2.get("ok", false)), "v0.8: Alternar para Rede Integrada de Saneamento")
	t.assert_eq(int(st.paused_megaprojects.get("mp_steel_reconstruction", 0)), 3, "v0.8: Progresso 3/9 da Siderurgia preservado ao alternar")

	# Resume Siderurgia without paying entry fee again!
	var tr_before_resume: float = float(st.nation["treasury"])
	var s_res: Dictionary = MegaprojectSystemScript.start_megaproject(st, catalog, "mp_steel_reconstruction")
	t.assert_true(bool(s_res.get("ok", false)) and bool(s_res.get("resumed", false)), "v0.8: Retomar Siderurgia preserva progresso")
	t.assert_near(float(st.nation["treasury"]), tr_before_resume, 0.01, "v0.8: Retomar obra pausada não cobra taxa de entrada novamente")

	# Test Stall without reset when lacking Ore
	(st.nation["stockpile"] as Dictionary)["ore"] = 0.0
	var stalled_res: Dictionary = MegaprojectSystemScript.advance_turn(st, catalog)
	t.assert_true(bool(stalled_res.get("stalled", false)), "v0.8: Falta de Minério atrasa obra sem zerar progresso")
	t.assert_eq(int((st.active_megaproject as Dictionary).get("turns_invested", 0)), 3, "v0.8: Turnos investidos permanecem em 3/9 durante atraso")

	# Restore Ore and finish remaining 6 turns (total 9/9)
	(st.nation["stockpile"] as Dictionary)["ore"] = 120.0
	var done_res: Dictionary = {}
	for _k: int in range(6):
		done_res = MegaprojectSystemScript.advance_turn(st, catalog)
	t.assert_true(bool(done_res.get("completed", false)), "v0.8: Siderurgia concluída exatamente em 9/9 turnos")
	t.assert_true(MegaprojectSystemScript.is_completed_once(st, "mp_steel_reconstruction"), "v0.8: Siderurgia marcada como concluída")
	var perm: Dictionary = MegaprojectSystemScript.compute_permanent_bonuses(st, catalog)
	t.assert_true(float(perm.get("ore_per_turn", 0.0)) >= 3.0,
		"v0.8: Bônus permanente da Siderurgia (+3,0 Minério/T) ativo")

	# Repeatable Orbital Prosperity Ring in Phase 6 + Empire Export
	st.apply_phase_setup(6)
	st.completed_megaproject_counts["mp_orbital_prosperity_ring"] = 1
	var avail_p6: Array = MegaprojectSystemScript.get_available_projects(st, catalog)
	var orb_can_repeat: bool = false
	for mp_v: Variant in avail_p6:
		var mpd: Dictionary = mp_v as Dictionary
		if str(mpd.get("id", "")) == "mp_orbital_prosperity_ring" and bool(mpd.get("available_to_start", false)):
			orb_can_repeat = true
	t.assert_true(orb_can_repeat, "v0.8: Anel Orbital da Prosperidade é repetível no Endgame Infinito (Fase 6)")

	var exp_res: Dictionary = MegaprojectSystemScript.export_empire_summary_to_file(st, catalog, TEST_EXPORT_PATH)
	t.assert_true(bool(exp_res.get("ok", false)), "v0.8: export_empire_summary_to_file grava JSON local com sucesso")
	t.assert_contains(str(exp_res.get("formatted_text", "")), "DOSSIÊ HISTÓRICO DO IMPÉRIO", "v0.8: Texto formatado do império gerado em pt-BR")
	SaveManagerScript.delete_save(TEST_EXPORT_PATH)


static func _test_periodic_midterm_elections(t: RefCounted, catalog: RefCounted) -> void:
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 202610, "medium")
	st.apply_phase_setup(2) # Peace I (Reconstruction)
	st.turns_since_last_election = 15
	TurnEngineScript.advance_turn(st, catalog, false)
	t.assert_true(st.pending_midterm_election, "v0.8: Após 16 turnos em período de paz, convoca Eleição Periódica automaticamente")

	var sess: Dictionary = CandidacySystemScript.start_midterm_election(st, catalog)
	t.assert_eq(str(sess.get("mode", "")), "midterm", "v0.8: Sessão eleitoral periódica usa modo midterm")
	t.assert_eq(int(sess.get("total_debates", 0)), 3, "v0.8: Eleição periódica possui 3 debates focados")

	for _d: int in range(3):
		var cid: String = CandidacySystemScript.get_choice_id_for_stance(sess, catalog, "promise")
		CandidacySystemScript.answer_debate(sess, catalog, cid)
	t.assert_true(bool(sess.get("completed", false)), "v0.8: 3 debates concluem a apuração periódica")

	var phase_before: int = st.phase_index
	var apply_res: Dictionary = CandidacySystemScript.apply_midterm_election_to_state(st, sess)
	t.assert_true(bool(apply_res.get("ok", false)), "v0.8: Resultado eleitoral aplicado ao estado vivo")
	t.assert_false(st.pending_midterm_election, "v0.8: Flag pending_midterm_election limpa após apuração")
	t.assert_eq(st.turns_since_last_election, 0, "v0.8: Contador turns_since_last_election zerado")
	t.assert_eq(st.phase_index, phase_before, "v0.8: Eleição periódica preserva a fase e campanha em andamento")
	t.assert_true(st.campaign_promises.size() >= 1, "v0.8: Novas metas de mandato registradas com prazo relativo a total_turns_elapsed")


static func _test_anti_snowball_brakes_and_difficulty(t: RefCounted, catalog: RefCounted) -> void:
	# Brake 1: Recalibrated Difficulty Revenue & Tight Turn-1 Surplus on Medium
	var p_easy: Dictionary = DifficultyConfigScript.get_params("easy")
	var p_med: Dictionary = DifficultyConfigScript.get_params("medium")
	var p_hard: Dictionary = DifficultyConfigScript.get_params("hard")
	t.assert_near(float(p_easy["revenue_mult"]), 1.05, 0.01, "v0.8: Fácil revenue_mult == 1.05")
	t.assert_near(float(p_med["revenue_mult"]), 0.82, 0.01, "v0.8: Médio revenue_mult == 0.82")
	t.assert_near(float(p_hard["revenue_mult"]), 0.70, 0.01, "v0.8: Difícil revenue_mult == 0.70")

	var st_med: RefCounted = GameStateScript.create_new("bra", catalog, 202611, "medium")
	var prev_med: Dictionary = EconomySystemScript.preview_turn(st_med, catalog, CabinetSystemScript.compute_multipliers(st_med, catalog))
	t.assert_true(float(prev_med["net_treasury"]) < 22.0,
		"v0.8: Freio 1 elimina superávit gratuito gigante no Turno 1 Médio (saldo %.1fM < $22M)" % float(prev_med["net_treasury"]))

	# Brake 2: Empire Overextension (Escalating Administrative Upkeep)
	st_med.conquered_tributes = {
		"bol": {"doctrine": "cooperative", "treasury": 5.0, "ore": 2.0, "oil": 1.0, "food": 1.0},
		"che": {"doctrine": "cooperative", "treasury": 5.0, "ore": 2.0, "oil": 1.0, "food": 1.0},
		"irn": {"doctrine": "extractive", "treasury": 12.0, "ore": 3.0, "oil": 4.0, "food": 1.0},
		"gbr": {"doctrine": "extractive", "treasury": 12.0, "ore": 3.0, "oil": 2.0, "food": 2.0}
	}
	var prev_over: Dictionary = EconomySystemScript.preview_turn(st_med, catalog, CabinetSystemScript.compute_multipliers(st_med, catalog))
	t.assert_true(float(prev_over.get("overextension_cost", 0.0)) >= 40.0,
		"v0.8: Freio 2 cobra Custo de Império superlinear em 4 territórios anexados (%.1fM)" % float(prev_over.get("overextension_cost", 0.0)))

	# Brake 3: War Fatigue (Warning at Turns 7-8, Approval Erosion at Turn 9+)
	var st_wf: RefCounted = GameStateScript.create_new("deu", catalog, 202612, "medium")
	BlocAIScript.open_front(st_wf, catalog, "gbr")
	st_wf.war_exhaustion_turns = 6
	var wf_7: Dictionary = EconomySystemScript.apply_war_fatigue_step(st_wf)
	t.assert_eq(st_wf.war_exhaustion_turns, 7, "v0.8: Contador de guerra sobe para 7T")
	t.assert_near(float(wf_7.get("approval_delta", -1.0)), 0.0, 0.01, "v0.8: No Turno 7 de guerra emite apenas alerta preventivo sem punir Aprovação")
	t.assert_false(str(wf_7.get("message", "")).is_empty(), "v0.8: Alerta de Fadiga de Guerra emitido no Turno 7")
	EconomySystemScript.apply_war_fatigue_step(st_wf) # 8T
	var app_before_9: float = float(st_wf.nation["approval"])
	var wf_9: Dictionary = EconomySystemScript.apply_war_fatigue_step(st_wf) # 9T -> erodes approval!
	t.assert_true(float(wf_9.get("approval_delta", 0.0)) <= -1.5 and float(st_wf.nation["approval"]) < app_before_9,
		"v0.8: Freio 3 (Fadiga de Guerra) reduz Aprovação após >8 turnos contínuos em guerra")

	# Brake 4: Anti-Hegemonic Coalition (>= 3 Conquests -> Coordinated Market Embargo + +25% Defense)
	var st_coal: RefCounted = GameStateScript.create_new("deu", catalog, 202613, "medium")
	st_coal.total_turns_elapsed = 16
	st_coal.conquered_tributes = {"bol": {}, "che": {}, "irn": {}}
	var coal_ev: Array[String] = BlocAIScript.evaluate_anti_hegemony_coalition(st_coal, catalog)
	t.assert_true(bool((st_coal.anti_hegemony_coalition as Dictionary).get("active", false)) and not coal_ev.is_empty(),
		"v0.8: Freio 4 forma Coalizão Anti-Hegemônica ao anexar >= 3 nações")
	var coal_members: Array = (st_coal.anti_hegemony_coalition as Dictionary).get("members", []) as Array
	t.assert_true(coal_members.size() >= 2, "v0.8: Coalizão reúne múltiplas potências rivais")
	var sample_member: String = str(coal_members[0])
	var mkt_offers: Array = MarketSystemScript.list_offers(st_coal, catalog, "ore")
	var found_blocked_coal: bool = false
	for off_v: Variant in mkt_offers:
		var off: Dictionary = off_v as Dictionary
		if str(off.get("country_id", "")) == sample_member and bool(off.get("blocked", false)):
			found_blocked_coal = true
	t.assert_true(found_blocked_coal, "v0.8: Membros da Coalizão Anti-Hegemônica embargam o jogador no Mercado Global")

	# Brake 5: AI Weapon Tier Evolution, Unguarded Front Counter-Offensive & Hard 1T-Warned Sabotage
	var st_ai: RefCounted = GameStateScript.create_new("bra", catalog, 202614, "medium")
	st_ai.apply_phase_setup(2)
	st_ai.era_transition_ready = true
	EraTransitionSystemScript.transition_to_next_phase(st_ai, catalog, false) # -> Phase 3 (Cold War)
	var usa_tier_e2: int = int((st_ai.ai_nations["usa"] as Dictionary).get("weapon_tier", 1))
	t.assert_true(usa_tier_e2 >= 2, "v0.8: Freio 5 evolui weapon_tier da IA na Guerra Fria (>= 2)")

	var st_unguard: RefCounted = GameStateScript.create_new("bra", catalog, 202615, "medium")
	BlocAIScript.open_front(st_unguard, catalog, "deu")
	(st_unguard.fronts[0] as Dictionary)["player_divisions_assigned"] = 0
	var rep_unguard: Array = CombatResolverScript.resolve_fronts(st_unguard, {"defense": 1.0, "armored_doctrine_bonus": 0.0}, 1.0, SeededRngScript.new(55))
	t.assert_contains(str((rep_unguard[0] as Dictionary).get("summary", "")), "CONTRA-OFENSIVA DA IA",
		"v0.8: Frente com 0 divisões sofre contraofensiva tática inimiga (+22% força rival)")

	var st_hard_sab: RefCounted = GameStateScript.create_new("bra", catalog, 202616, "hard")
	st_hard_sab.global_tension = 85.0
	(st_hard_sab.ai_nations["deu"] as Dictionary)["relation_with_player"] = -70.0
	# Force sabotage warning then execution on subsequent step
	st_hard_sab.pending_ai_sabotage_warning = {"attacker_id": "deu", "attacker_name": "Alemanha"}
	var ind_before_sab: float = float(st_hard_sab.nation["industry"])
	BlocAIScript.process_turn(st_hard_sab, catalog, SeededRngScript.new(77))
	t.assert_true(st_hard_sab.pending_ai_sabotage_warning == null and float(st_hard_sab.nation["industry"]) < ind_before_sab,
		"v0.8: No Difícil, sabotagem inimiga avisada com 1T executa se não bloqueada")

	# Verify Missile Defense & Cyber Dome Megaproject blocks AI sabotage completely!
	st_hard_sab.completed_megaproject_counts["mp_missile_defense_dome"] = 1
	st_hard_sab.pending_ai_sabotage_warning = {"attacker_id": "deu", "attacker_name": "Alemanha"}
	var ind_before_fw: float = float(st_hard_sab.nation["industry"])
	BlocAIScript.process_turn(st_hard_sab, catalog, SeededRngScript.new(88))
	t.assert_near(float(st_hard_sab.nation["industry"]), ind_before_fw, 0.01, "v0.8: Escudo Antimísseis & Domo Cibernético bloqueia 100% da sabotagem da IA")


static func _test_fair_defeats_and_easy_reconstruction(t: RefCounted, catalog: RefCounted) -> void:
	# Preventive early warning before reaching fatal threshold (Approval 19% -> warns without incrementing streak yet!)
	var st_warn: RefCounted = GameStateScript.create_new("bra", catalog, 202617, "medium")
	st_warn.nation["approval"] = 19.0
	var r_warn: Dictionary = EndingSystemScript.update_turn_streaks_and_check_defeat(st_warn, catalog)
	t.assert_false(bool(r_warn.get("defeated", true)), "v0.8: Aprovação 19% não causa derrota imediata")
	t.assert_true((r_warn.get("warnings", []) as Array).size() >= 1, "v0.8: Aprovação < 22% emite alerta preventivo antes da faixa fatal (< 15%)")

	# Easy Mode Emergency Reconstruction rescues nation after 3 collapse turns instead of Game Over
	var st_ez: RefCounted = GameStateScript.create_new("bol", catalog, 202618, "easy")
	st_ez.nation["treasury"] = -180.0
	st_ez.nation["approval"] = 10.0
	var r_ez: Dictionary = {}
	for _ez_t: int in range(3):
		r_ez = EndingSystemScript.update_turn_streaks_and_check_defeat(st_ez, catalog)
	t.assert_false(bool(r_ez.get("defeated", true)), "v0.8: Modo Fácil nunca aplica Game Over abrupto")
	t.assert_eq(st_ez.easy_reconstructions_used, 1, "v0.8: Modo Fácil aciona Plano Emergencial de Reconstrução Assistida")
	t.assert_true(float(st_ez.nation["treasury"]) >= -35.0 and float(st_ez.nation["approval"]) >= 34.0,
		"v0.8: Reconstrução Assistida restaura solvência e estabilidade mínima no Fácil")


static func _test_v08_ui_integration(t: RefCounted, tree: SceneTree, catalog: RefCounted) -> void:
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 202619, "medium")
	st.nation["treasury"] = 250.0
	MegaprojectSystemScript.start_megaproject(st, catalog, "mp_steel_reconstruction")
	st.apply_phase_setup(6) # Test infinite phase rendering too!
	st.achieved_victory_record = EndingSystemScript.evaluate_victory_ending(st, catalog)

	var hud: PanelContainer = TopHudScript.new()
	tree.root.add_child(hud)
	hud.refresh(st, catalog)
	await tree.process_frame
	t.assert_eq((hud.find_child("YearLabel", true, false) as Label).text, str(st.year), "v0.8: topo do mapa mostra o ano, sem contagem de turnos")
	t.assert_eq(_count_fonts_below_22(hud), 0, "v0.8: TopHud mantém todas as fontes >= 22px")
	hud.queue_free()

	var nav: PanelContainer = BottomNavScript.new()
	tree.root.add_child(nav)
	nav.call("set_turn_button_state", true, 0, 1, false, 1, false)
	t.assert_contains((nav.get("_next_turn_btn") as Button).text, "Começar a paz", "v0.8: BottomNav exibe 'INICIAR PAZ I' ao concluir Fase 1")
	nav.call("set_turn_button_state", false, 0, 1, false, 2, true)
	t.assert_contains((nav.get("_next_turn_btn") as Button).text, "urnas", "v0.8: BottomNav exibe 'ABRIR URNAS' quando há eleição periódica pendente")
	nav.queue_free()

	var ctab: Control = CountryTabScript.new()
	tree.root.add_child(ctab)
	ctab.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ctab.size = Vector2(1080.0, 1920.0)
	ctab.refresh(st, catalog)
	await tree.process_frame
	ctab.open_page("megaprojects")
	t.assert_true(ctab.find_child("MegaprojectsCard", true, false) != null, "v0.8: CountryTab renderiza cartão de Megaprojetos Nacionais")
	t.assert_true(ctab.find_child("ActiveMegaprojectPanel", true, false) != null, "v0.8: CountryTab exibe barra de obra ativa")
	t.assert_true(ctab.find_child("CountryExportEmpireBtn", true, false) != null, "v0.8: CountryTab exibe botão de exportar império na Fase 6")
	t.assert_eq(_count_fonts_below_22(ctab), 0, "v0.8: CountryTab com Megaprojetos mantém todas as fontes >= 22px")
	ctab.queue_free()

	var cscreen: Control = CandidacyScreenScript.new()
	tree.root.add_child(cscreen)
	cscreen.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	cscreen.size = Vector2(1080.0, 1920.0)
	cscreen.call("start_midterm_for_state", st, catalog)
	await tree.process_frame
	t.assert_eq(_count_fonts_below_22(cscreen), 0, "v0.8: CandidacyScreen em modo Pleito Periódico mantém fontes >= 22px")
	cscreen.queue_free()

	var emodal: Control = EndingEpilogueModalScript.new()
	tree.root.add_child(emodal)
	emodal.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	emodal.size = Vector2(1080.0, 1920.0)
	emodal.call("show_ending", st.achieved_victory_record as Dictionary, 3)
	await tree.process_frame
	var inf_btn: Button = emodal.find_child("ContinueEndgameInfiniteBtn", true, false) as Button
	var exp_btn: Button = emodal.find_child("ExportEmpireSummaryBtn", true, false) as Button
	t.assert_true(inf_btn != null and inf_btn.visible, "v0.8: Epílogo de vitória exibe botão CONTINUAR NA NOVA ORDEM (2035+ INFINITO)")
	t.assert_true(exp_btn != null and exp_btn.visible, "v0.8: Epílogo exibe botão EXPORTAR RESUMO DO IMPÉRIO")
	t.assert_eq(_count_fonts_below_22(emodal), 0, "v0.8: EndingEpilogueModal expandido mantém todas as fontes >= 22px")
	emodal.queue_free()
	await tree.process_frame


static func _advance_cleanly(state: RefCounted, catalog: RefCounted, turns: int) -> void:
	for _i: int in range(turns):
		if float(state.nation.get("treasury", 0.0)) < 30.0:
			state.nation["treasury"] = 75.0
		if float(state.nation.get("approval", 50.0)) < 40.0:
			state.nation["approval"] = 60.0
		for ac_var: Variant in state.get_unresolved_crises():
			var ac: Dictionary = ac_var as Dictionary
			var cid: String = str(ac.get("crisis_id", ""))
			var cr_def: Dictionary = catalog.get_crisis(cid)
			var choices: Array = cr_def.get("choices", []) as Array
			if not choices.is_empty():
				CrisisDirectorScript.resolve_crisis(state, catalog, cid, str((choices[0] as Dictionary).get("id", "")))
		if state.pending_midterm_election:
			var sess: Dictionary = CandidacySystemScript.start_midterm_election(state, catalog)
			for _d: int in range(3):
				var ch_id: String = CandidacySystemScript.get_choice_id_for_stance(sess, catalog, "balanced")
				CandidacySystemScript.answer_debate(sess, catalog, ch_id)
			CandidacySystemScript.apply_midterm_election_to_state(state, sess)
		TurnEngineScript.advance_turn(state, catalog, false)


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
