extends SceneTree

const TestAssertScript = preload("res://tests/test_assert.gd")
const TestCatalogScript = preload("res://tests/test_catalog.gd")
const TestSimulationScript = preload("res://tests/test_simulation.gd")
const TestWeaponDesignerScript = preload("res://tests/test_weapon_designer.gd")
const TestPersistenceScript = preload("res://tests/test_persistence.gd")
const TestThreeErasScript = preload("res://tests/test_three_eras.gd")
const TestCandidacyScript = preload("res://tests/test_candidacy.gd")
const TestMapAndModelsScript = preload("res://tests/test_map_and_models.gd")
const TestDiplomacyRealpolitikAndUnitsScript = preload("res://tests/test_diplomacy_realpolitik_and_units.gd")
const TestLayoutResponsiveScript = preload("res://tests/test_layout_responsive.gd")
const TestOnboardingAndSettingsScript = preload("res://tests/test_onboarding_and_settings.gd")
const TestNarrativeExpansionScript = preload("res://tests/test_narrative_expansion.gd")
const TestOptimizationSecurityAndUXScript = preload("res://tests/test_optimization_security_and_ux.gd")
const TestV07FeaturesScript = preload("res://tests/test_v07_features.gd")
const TestPacingAndDifficultyScript = preload("res://tests/test_pacing_and_difficulty.gd")
const TestStoryletsAndAltHistoryScript = preload("res://tests/test_storylets_and_alt_history.gd")
const TestNeutralityAndMarketScript = preload("res://tests/test_neutrality_and_market.gd")
const TestRetentionAndEndingsScript = preload("res://tests/test_retention_and_endings.gd")
const TestFreeModeCoreScript = preload("res://tests/test_free_mode_core.gd")
const TestFreeModeEndingsScript = preload("res://tests/test_free_mode_endings.gd")
const TestStoreUxComplianceScript = preload("res://tests/test_store_ux_compliance.gd")
const TestStoreContentPolicyScript = preload("res://tests/test_store_content_policy.gd")
const TestV111MenuAndWarUxScript = preload("res://tests/test_v111_menu_and_war_ux.gd")
const TestGraphicsEvolutionV12Script = preload("res://tests/test_graphics_evolution_v12.gd")
const TestGraphicsPacoteBV13Script = preload("res://tests/test_graphics_pacote_b_v13.gd")
const TestGeopoliticsAndFrontlinesV14Script = preload("res://tests/test_geopolitics_and_frontlines_v14.gd")
const TestDeepResearchV15Script = preload("res://tests/test_deep_research_v15.gd")
const TestOobAndCombatV172Script = preload("res://tests/test_oob_and_combat_v172.gd")
const TestTopologyRoutesAnd3DV172Script = preload("res://tests/test_topology_routes_and_3d_v172.gd")
const TestLowpolyModelsScript = preload("res://tests/test_lowpoly_models.gd")
const TestLiveInvasionScript = preload("res://tests/test_live_invasion.gd")
const TestCountryBasesScript = preload("res://tests/test_country_bases.gd")
const TestHelicopterProgramScript = preload("res://tests/test_helicopter_program.gd")
const TestSurfaceAndLightScript = preload("res://tests/test_surface_and_light.gd")
const TestFirepowerAndNuclearScript = preload("res://tests/test_firepower_and_nuclear.gd")
const TestBaseArtScript = preload("res://tests/test_base_art.gd")
const TestSoundAndLanguageScript = preload("res://tests/test_sound_and_language.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== PROJETO HOLLOWAY · SUÍTE DE TESTES HEADLESS ===")
	var sync_suites: Array = [
		{"name": "1. Integridade do Catálogo", "cls": TestCatalogScript},
		{"name": "2. Simulação de 20 Turnos + Crises + Frentes", "cls": TestSimulationScript},
		{"name": "3. Validador da Oficina de Armamentos", "cls": TestWeaponDesignerScript},
		{"name": "4. Persistência Offline + Migração v1->v2", "cls": TestPersistenceScript},
		{"name": "5. 3 Eras (60 Turnos) + Divergência + Aviões/Navios", "cls": TestThreeErasScript},
		{"name": "6. Prólogo de Candidatura + Mapa Color-ID + Hangar 3D", "cls": TestCandidacyScript},
		{"name": "7. Mapa 4K + Validação Oceânica de Rotas Navais + Modelos 3D", "cls": TestMapAndModelsScript},
		{"name": "8. Missão Diplomática (Ida/Volta) + Realpolitik + Sprites Militares", "cls": TestDiplomacyRealpolitikAndUnitsScript},
		{"name": "9. História Alternativa + 30 Debates + 42 Eventos + Mercado + Dificuldades + 9 Finais", "cls": TestNarrativeExpansionScript},
		{"name": "Som e textos em português", "cls": TestSoundAndLanguageScript}
	]

	var total_passed: int = 0
	var total_failed: int = 0

	for s_var: Variant in sync_suites:
		var s: Dictionary = s_var as Dictionary
		var t: RefCounted = TestAssertScript.new()
		var suite_cls: Script = s["cls"] as Script
		suite_cls.call("run", t)
		total_passed += t.passed
		total_failed += t.failed
		var status_str: String = "PASS" if t.failed == 0 else "FAIL"
		print("[%s] %s (%d ok, %d falhas)" % [status_str, str(s["name"]), t.passed, t.failed])
		for err: String in t.failures:
			print("  -> " + err)

	# 7. Responsive Portrait Layout Suite (9:16 & 9:20 zero-overlap + touch pass-through)
	var t_layout: RefCounted = TestAssertScript.new()
	await TestLayoutResponsiveScript.run(t_layout, self)
	total_passed += t_layout.passed
	total_failed += t_layout.failed
	var layout_status: String = "PASS" if t_layout.failed == 0 else "FAIL"
	print("[%s] 10. Layout Vertical Responsivo (9:16 e 9:20) (%d ok, %d falhas)" % [layout_status, t_layout.passed, t_layout.failed])
	for err: String in t_layout.failures:
		print("  -> " + err)

	# 11. Title Screen, Settings, Unified '?' Advisor + 'Quero mais detalhes' (1938)
	var t_onb: RefCounted = TestAssertScript.new()
	await TestOnboardingAndSettingsScript.run(t_onb, self)
	total_passed += t_onb.passed
	total_failed += t_onb.failed
	var onb_status: String = "PASS" if t_onb.failed == 0 else "FAIL"
	print("[%s] 11. Tela Inicial + Configurações + Conselheiro Unificado ('?' + Mais Detalhes) (%d ok, %d falhas)" % [onb_status, t_onb.passed, t_onb.failed])
	for err: String in t_onb.failures:
		print("  -> " + err)

	# 12. Liquid Glass, Mobile Low-RAM Optimization, Offline Security, Oil Industry & Offensive Controls
	var t_opt: RefCounted = TestAssertScript.new()
	await TestOptimizationSecurityAndUXScript.run(t_opt, self)
	total_passed += t_opt.passed
	total_failed += t_opt.failed
	var opt_status: String = "PASS" if t_opt.failed == 0 else "FAIL"
	print("[%s] 12. Liquid Glass + Otimização Baixa RAM + Segurança Offline + Indústria Petrolífera + Ofensiva (%d ok, %d falhas)" % [opt_status, t_opt.passed, t_opt.failed])
	for err: String in t_opt.failures:
		print("  -> " + err)

	# 13. v0.7 Features: Unified Bloc Colors, Cabinet Formation, 144-Part Workshop & Automation
	var t_v07: RefCounted = TestAssertScript.new()
	await TestV07FeaturesScript.run(t_v07, self)
	total_passed += t_v07.passed
	total_failed += t_v07.failed
	var v07_status: String = "PASS" if t_v07.failed == 0 else "FAIL"
	print("[%s] 13. v0.7: Cores Unificadas, Formação de Gabinete, Oficina 144 Peças & Automação (%d ok, %d falhas)" % [v07_status, t_v07.passed, t_v07.failed])
	for err: String in t_v07.failures:
		print("  -> " + err)

	# 14. v0.8 Pacing, 6 Phases + Infinite 2035+, 12 Megaprojects, Periodic Elections & Anti-Snowball Difficulty
	var t_v08: RefCounted = TestAssertScript.new()
	await TestPacingAndDifficultyScript.run(t_v08, self)
	total_passed += t_v08.passed
	total_failed += t_v08.failed
	var v08_status: String = "PASS" if t_v08.failed == 0 else "FAIL"
	print("[%s] 14. v0.8: 6 Fases + Infinito 2035+, 12 Megaprojetos, Eleições & 5 Freios Anti-Snowball (%d ok, %d falhas)" % [v08_status, t_v08.passed, t_v08.failed])
	for err: String in t_v08.failures:
		print("  -> " + err)

	# 15. v0.9 Storylets, Intergenerational Scars, Dramatic Director & 1938 Newspaper
	var t_v09a: RefCounted = TestAssertScript.new()
	TestStoryletsAndAltHistoryScript.run(t_v09a)
	total_passed += t_v09a.passed
	total_failed += t_v09a.failed
	var v09a_status: String = "PASS" if t_v09a.failed == 0 else "FAIL"
	print("[%s] 15. v0.9: Storylets, 12 Cicatrizes Intergeracionais, Diretor Dramático & Jornal 1938 (%d ok, %d falhas)" % [v09a_status, t_v09a.passed, t_v09a.failed])
	for err: String in t_v09a.failures:
		print("  -> " + err)

	# 16. v0.9 Living Diplomacy: 6 Animated Flashpoints, AI Inbound Flights, Friendly Fire & Market Embargo
	var t_v09b: RefCounted = TestAssertScript.new()
	TestNeutralityAndMarketScript.run(t_v09b)
	total_passed += t_v09b.passed
	total_failed += t_v09b.failed
	var v09b_status: String = "PASS" if t_v09b.failed == 0 else "FAIL"
	print("[%s] 16. v0.9: Diplomacia Viva, 6 Flashpoints 3D, Voos Inbound IA, Fogo Amigo & Embargo (%d ok, %d falhas)" % [v09b_status, t_v09b.passed, t_v09b.failed])
	for err: String in t_v09b.failures:
		print("  -> " + err)

	# 17. v1.0.0 Offline Retention Ecosystem: Recap, 9 Endings/Counterfactual, Productive Defeat, Hidden Mastery 1-10 & Weekly Challenge
	var t_v10: RefCounted = TestAssertScript.new()
	await TestRetentionAndEndingsScript.run(t_v10, self)
	total_passed += t_v10.passed
	total_failed += t_v10.failed
	var v10_status: String = "PASS" if t_v10.failed == 0 else "FAIL"
	print("[%s] 17. v1.0.0: Retenção Offline, Recap, 9 Finais/E Se?, Derrota Produtiva, Maestria 1-10 & Desafio Semanal (%d ok, %d falhas)" % [v10_status, t_v10.passed, t_v10.failed])
	for err: String in t_v10.failures:
		print("  -> " + err)

	# 18. v1.1.0 MODO LIVRE (Sandbox 40 Nações, Utility AI, Posse Dinâmica, Tratados Vinculantes & Intriga A<->B)
	var t_v11: RefCounted = TestAssertScript.new()
	await TestFreeModeCoreScript.run(t_v11, self)
	total_passed += t_v11.passed
	total_failed += t_v11.failed
	var v11_status: String = "PASS" if t_v11.failed == 0 else "FAIL"
	print("[%s] 18. v1.1.0: MODO LIVRE (40 Nações, Utility AI, Posse Dinâmica, Tratados Vinculantes & Intriga) (%d ok, %d falhas)" % [v11_status, t_v11.passed, t_v11.failed])
	for err: String in t_v11.failures:
		print("  -> " + err)

	# 19. v1.1.0 Fase ML-2: Sobrecarga Imperial, Coalizão Global, 10 Reviravoltas & 8 Finais na Sala de Legado
	var t_v11b: RefCounted = TestAssertScript.new()
	await TestFreeModeEndingsScript.run(t_v11b, self)
	total_passed += t_v11b.passed
	total_failed += t_v11b.failed
	var v11b_status: String = "PASS" if t_v11b.failed == 0 else "FAIL"
	print("[%s] 19. v1.1.0: MODO LIVRE — Sobrecarga Imperial, Coalizão, 10 Reviravoltas & 8 Finais na Sala de Legado (%d ok, %d falhas)" % [v11b_status, t_v11b.passed, t_v11b.failed])
	for err: String in t_v11b.failures:
		print("  -> " + err)

	# 20. Conformidade de Lojas: Botão Voltar Android, Ciclo de Vida Background, About/Licenças/Privacidade & Higiene
	var t_store: RefCounted = TestAssertScript.new()
	await TestStoreUxComplianceScript.run(t_store, self)
	total_passed += t_store.passed
	total_failed += t_store.failed
	var store_status: String = "PASS" if t_store.failed == 0 else "FAIL"
	print("[%s] 20. Conformidade de Lojas: Voltar Android, Background/Pause/Audio, Sobre/Licenças/Privacidade & Higiene (%d ok, %d falhas)" % [store_status, t_store.passed, t_store.failed])
	for err: String in t_store.failures:
		print("  -> " + err)

	# 21. Conformidade de Conteúdo (Apple 1.1.1 / 1.1.2 / 1.1.7 + Google Play Sensitive Events / Hate Speech)
	var t_policy: RefCounted = TestAssertScript.new()
	TestStoreContentPolicyScript.run(t_policy)
	total_passed += t_policy.passed
	total_failed += t_policy.failed
	var policy_status: String = "PASS" if t_policy.failed == 0 else "FAIL"
	print("[%s] 21. Conformidade de Conteúdo: Auditoria Apple 1.1 / Google Play em Todos os JSONs, Países, Veículos & Bandeiras (%d ok, %d falhas)" % [policy_status, t_policy.passed, t_policy.failed])
	for err: String in t_policy.failures:
		print("  -> " + err)

	# 22. v1.1.1 Menu Militar (Guerra 100% Terrestre + Continuar Modo Livre), Autosaves, Realocação de Divisões, Paz & Favorabilidade
	var t_v111: RefCounted = TestAssertScript.new()
	await TestV111MenuAndWarUxScript.run(t_v111, self)
	total_passed += t_v111.passed
	total_failed += t_v111.failed
	var v111_status: String = "PASS" if t_v111.failed == 0 else "FAIL"
	print("[%s] 22. v1.1.1: Menu Militar Terrestre, Continuar Modo Livre, Autosaves, Frentes Ativas, Paz & Favorabilidade (%d ok, %d falhas)" % [v111_status, t_v111.passed, t_v111.failed])
	for err: String in t_v111.failures:
		print("  -> " + err)

	# 23. v1.2 Evolução Gráfica (Pacote A: OS-0 + OS-1 + OS-2 + OS-3 — Invariantes DEM, Color-ID, Tiers e Hangar H0..H5)
	var t_gfx12: RefCounted = TestAssertScript.new()
	await TestGraphicsEvolutionV12Script.run(t_gfx12, self)
	total_passed += t_gfx12.passed
	total_failed += t_gfx12.failed
	var gfx12_status: String = "PASS" if t_gfx12.failed == 0 else "FAIL"
	print("[%s] 23. v1.2 Evolução Gráfica (Pacote A): DEM/Color-ID, Shaders OS-1/OS-2, Tiers & Hangar H0..H5 (%d ok, %d falhas)" % [gfx12_status, t_gfx12.passed, t_gfx12.failed])
	for err: String in t_gfx12.failures:
		print("  -> " + err)

	# 24. v1.3 Evolução Gráfica (Pacote B: 18 Requisitos Escaláveis High/Ultra — PBR, Alpha, MultiMesh, GPUParticles, Volumétrico, Planar B1 & OS-4/OS-5)
	var t_gfx13: RefCounted = TestAssertScript.new()
	await TestGraphicsPacoteBV13Script.run(t_gfx13, self)
	total_passed += t_gfx13.passed
	total_failed += t_gfx13.failed
	var gfx13_status: String = "PASS" if t_gfx13.failed == 0 else "FAIL"
	print("[%s] 24. v1.3 Evolução Gráfica (Pacote B): PBR Multi-Mapa, MultiMesh, GPUParticles, Volumétrico, Planar B1 & OS-4/OS-5 (%d ok, %d falhas)" % [gfx13_status, t_gfx13.passed, t_gfx13.failed])
	for err: String in t_gfx13.failures:
		print("  -> " + err)

	# 25. v1.4 IA, Geopolítica, Corredores Militares & Fronteiras Dinâmicas Bidirecionais (GEO-1..GEO-5 — 15 Cenários Seção 14)
	var t_geo14: RefCounted = TestAssertScript.new()
	await TestGeopoliticsAndFrontlinesV14Script.run(t_geo14, self)
	total_passed += t_geo14.passed
	total_failed += t_geo14.failed
	var geo14_status: String = "PASS" if t_geo14.failed == 0 else "FAIL"
	print("[%s] 25. v1.4 IA, Geopolítica, Corredores Militares & Fronteiras Dinâmicas Bidirecionais (%d ok, %d falhas)" % [geo14_status, t_geo14.passed, t_geo14.failed])
	for err: String in t_geo14.failures:
		print("  -> " + err)

	# 26. v1.5 Evolução Gráfica Deep Research (G1–G6: ORM 512, ReflectionProbe, Solda GPU, Color Grading, Paridade 3D LOD & Auto-Escala Dinâmica)
	var t_dr15: RefCounted = TestAssertScript.new()
	await TestDeepResearchV15Script.run(t_dr15, self)
	total_passed += t_dr15.passed
	total_failed += t_dr15.failed
	var dr15_status: String = "PASS" if t_dr15.failed == 0 else "FAIL"
	print("[%s] 26. v1.5 Evolução Gráfica Deep Research (ORM 512, Probe, Solda, Cor, LOD 3D & Auto-Escala) (%d ok, %d falhas)" % [dr15_status, t_dr15.passed, t_dr15.failed])
	for err: String in t_dr15.failures:
		print("  -> " + err)

	# 27. v1.7.2 F1: Núcleo OOB Canônico, Conservação Estável B_mil, Combate (8 Casos), Alocação Exclusiva, Paridade IA & Migração v7/v2
	var t_oob172: RefCounted = TestAssertScript.new()
	TestOobAndCombatV172Script.run(t_oob172)
	total_passed += t_oob172.passed
	total_failed += t_oob172.failed
	var oob172_status: String = "PASS" if t_oob172.failed == 0 else "FAIL"
	print("[%s] 27. v1.7.2 F1: OOB Canônico, Efetivos Estáveis B_mil, Combate 5.4, Alocação Exclusiva & IA (%d ok, %d falhas)" % [oob172_status, t_oob172.passed, t_oob172.failed])
	for err: String in t_oob172.failures:
		print("  -> " + err)

	# 28. v1.7.2 F2–F5: Topologia 512x256, SAT-OBB, Rotas, 7 Modelos 3D LOD, Zoom-Reveal, UI OOB & Mapas Vivos
	var t_topo172: RefCounted = TestAssertScript.new()
	await TestTopologyRoutesAnd3DV172Script.run(t_topo172, self)
	total_passed += t_topo172.passed
	total_failed += t_topo172.failed
	var topo172_status: String = "PASS" if t_topo172.failed == 0 else "FAIL"
	print("[%s] 28. v1.7.2 F2-F5: Topologia 512x256, SAT-OBB, 7 Modelos 3D LOD, Zoom-Reveal, UI OOB & Mapas Vivos (%d ok, %d falhas)" % [topo172_status, t_topo172.passed, t_topo172.failed])
	for err: String in t_topo172.failures:
		print("  -> " + err)

	# 29. v2.0 Modelos low-poly do Blender: cobertura de peças, encaixes, governador e resolução do Modo Livre
	var t_lowpoly: RefCounted = TestAssertScript.new()
	await TestLowpolyModelsScript.run(t_lowpoly, self)
	total_passed += t_lowpoly.passed
	total_failed += t_lowpoly.failed
	var lowpoly_status: String = "PASS" if t_lowpoly.failed == 0 else "FAIL"
	print("[%s] 29. v2.0 Modelos Low-Poly: Peças, Encaixes, Governador & Resolução do Modo Livre (%d ok, %d falhas)" % [lowpoly_status, t_lowpoly.passed, t_lowpoly.failed])
	for err: String in t_lowpoly.failures:
		print("  -> " + err)

	# 30. v2.0 Oficina de Helicópteros
	var t_heli: RefCounted = TestAssertScript.new()
	await TestHelicopterProgramScript.run(t_heli, self)
	total_passed += t_heli.passed
	total_failed += t_heli.failed
	print("[%s] 30. v2.0 Helicópteros: Abertura em 1946, Regras de Rotor, Produção, OOB, Saves & Aba (%d ok, %d falhas)" % ["PASS" if t_heli.failed == 0 else "FAIL", t_heli.passed, t_heli.failed])
	for err: String in t_heli.failures:
		print("  -> " + err)

	# 31. v2.0 Invasão em tempo real
	var t_live: RefCounted = TestAssertScript.new()
	await TestLiveInvasionScript.run(t_live, self)
	total_passed += t_live.passed
	total_failed += t_live.failed
	print("[%s] 31. v2.0 Invasão em Tempo Real: Combate Semanal, Equivalência com o Turno, Saves & Frente Contínua (%d ok, %d falhas)" % ["PASS" if t_live.failed == 0 else "FAIL", t_live.passed, t_live.failed])
	for err: String in t_live.failures:
		print("  -> " + err)

	# 32. v2.0 Bases por porte do país
	var t_bases: RefCounted = TestAssertScript.new()
	await TestCountryBasesScript.run(t_bases, self)
	total_passed += t_bases.passed
	total_failed += t_bases.failed
	print("[%s] 32. v2.0 Bases por Porte do País: Fronteiras Pixel a Pixel, 10 Tipos, Economia & Orçamento (%d ok, %d falhas)" % ["PASS" if t_bases.failed == 0 else "FAIL", t_bases.passed, t_bases.failed])
	for err: String in t_bases.failures:
		print("  -> " + err)

	# 33. Poder de fogo, inteligência, baixas e final nuclear
	var t_fire: RefCounted = TestAssertScript.new()
	await TestFirepowerAndNuclearScript.run(t_fire, self)
	total_passed += t_fire.passed
	total_failed += t_fire.failed
	print("[%s] 33. Poder de Fogo, Inteligência, Baixas, Recrutamento & Final Nuclear com Créditos (%d ok, %d falhas)" % ["PASS" if t_fire.failed == 0 else "FAIL", t_fire.passed, t_fire.failed])
	for err: String in t_fire.failures:
		print("  -> " + err)

	# 34. Materiais, HDRI, sombras e nuvens
	var t_light: RefCounted = TestAssertScript.new()
	await TestSurfaceAndLightScript.run(t_light, self)
	total_passed += t_light.passed
	total_failed += t_light.failed
	print("[%s] 34. Materiais e Luz: Normais, Rugosidade, HDRI por Era, Sombra de Contato & Nuvens (%d ok, %d falhas)" % ["PASS" if t_light.failed == 0 else "FAIL", t_light.passed, t_light.failed])
	for err: String in t_light.failures:
		print("  -> " + err)

	# 39. Bases desenhadas no mapa
	var t_art: RefCounted = TestAssertScript.new()
	await TestBaseArtScript.run(t_art, self)
	total_passed += t_art.passed
	total_failed += t_art.failed
	print("[%s] 39. Bases Desenhadas no Mapa: Encaixe, Ícones, Zoom & Patrulhas (%d ok, %d falhas)" % ["PASS" if t_art.failed == 0 else "FAIL", t_art.passed, t_art.failed])
	for err: String in t_art.failures:
		print("  -> ", err)

	print("--------------------------------------------------")
	print("TOTAL: %d asserções aprovadas, %d falhas." % [total_passed, total_failed])
	HollowayThemeScript.clear_caches()
	ResourceCacheScript.clear_all()
	quit(0 if total_failed == 0 else 1)
