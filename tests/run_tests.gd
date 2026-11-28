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
		{"name": "9. História Alternativa + 30 Debates + 42 Eventos + Mercado + Dificuldades + 9 Finais", "cls": TestNarrativeExpansionScript}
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

	print("--------------------------------------------------")
	print("TOTAL: %d asserções aprovadas, %d falhas." % [total_passed, total_failed])
	HollowayThemeScript.clear_caches()
	ResourceCacheScript.clear_all()
	quit(0 if total_failed == 0 else 1)
