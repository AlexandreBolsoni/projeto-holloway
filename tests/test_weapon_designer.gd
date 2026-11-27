class_name TestWeaponDesigner
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# Scenario 1: Valid balanced design (all 4 rules pass cleanly)
	var valid: Dictionary = WeaponDesignerScript.evaluate_tank_design(
		"ch_light_riveted", "eng_gas_inline", "arm_thin_plate", "wpn_37mm_rapid",
		45.0, 40.0, catalog
	)
	t.assert_true(bool(valid.get("can_build", false)), "Cenário 1 (Válido): can_build deve ser true")
	t.assert_eq((valid.get("blocking_codes", []) as Array).size(), 0, "Cenário 1: sem bloqueios")
	var valid_stats: Dictionary = valid.get("stats", {}) as Dictionary
	t.assert_eq(int(valid_stats.get("production_turns", 0)), 2, "Cenário 1: produção normal em 2 turnos")
	t.assert_eq(int(valid_stats.get("failure_risk", -1)), 0, "Cenário 1: risco de falha deve ser 0%")
	var valid_text: String = " ".join(PackedStringArray(valid.get("opinions", []) as Array))
	t.assert_contains(valid_text, "PARECER APROVADO", "Cenário 1: parecer deve aprovar o projeto em pt-BR")

	# Scenario 2: Excess weight (peso_total > empuxo_motor -> BLOCKED)
	var overweight: Dictionary = WeaponDesignerScript.evaluate_tank_design(
		"ch_heavy_cast", "eng_gas_inline", "arm_sloped_steel", "wpn_75mm_field",
		80.0, 80.0, catalog
	)
	t.assert_false(bool(overweight.get("can_build", true)), "Cenário 2 (Excesso de peso): projeto deve ser bloqueado")
	t.assert_true((overweight.get("blocking_codes", []) as Array).has("WEIGHT_EXCEEDS_THRUST"), "Cenário 2: código WEIGHT_EXCEEDS_THRUST presente")
	var ow_text: String = " ".join(PackedStringArray(overweight.get("opinions", []) as Array))
	t.assert_contains(ow_text, "empuxo", "Cenário 2: parecer deve explicar gargalo peso vs. motor")
	t.assert_contains(ow_text, "blindagem", "Cenário 2: parecer deve sugerir alternativa concreta (motor/blindagem)")

	# Scenario 3: Excess recoil (recuo_arma > limite_chassi -> BLOCKED)
	var overrecoil: Dictionary = WeaponDesignerScript.evaluate_tank_design(
		"ch_light_riveted", "eng_radial_air", "arm_thin_plate", "wpn_88mm_hv",
		80.0, 80.0, catalog
	)
	t.assert_false(bool(overrecoil.get("can_build", true)), "Cenário 3 (Excesso de recuo): projeto deve ser bloqueado")
	t.assert_true((overrecoil.get("blocking_codes", []) as Array).has("RECOIL_EXCEEDS_CHASSIS"), "Cenário 3: código RECOIL_EXCEEDS_CHASSIS presente")
	var or_text: String = " ".join(PackedStringArray(overrecoil.get("opinions", []) as Array))
	t.assert_contains(or_text, "recuo", "Cenário 3: parecer deve explicar gargalo recuo vs. chassi")
	t.assert_contains(or_text, "chassi", "Cenário 3: parecer deve sugerir chassi mais pesado ou canhão menor")

	# Scenario 4: Cost > industry (doubled production time) AND Complexity > research (failure risk %)
	var complex_costly: Dictionary = WeaponDesignerScript.evaluate_tank_design(
		"ch_medium_welded", "eng_radial_air", "arm_rolled_homogeneous", "wpn_75mm_field",
		40.0, 30.0, catalog
	)
	t.assert_true(bool(complex_costly.get("can_build", false)), "Cenário 4 (Custo + Complexidade): protótipo deve ser permitido")
	var cc_warnings: Array = complex_costly.get("warning_codes", []) as Array
	t.assert_true(cc_warnings.has("COST_EXCEEDS_INDUSTRY"), "Cenário 4: alerta COST_EXCEEDS_INDUSTRY presente")
	t.assert_true(cc_warnings.has("COMPLEXITY_FAILURE_RISK"), "Cenário 4: alerta COMPLEXITY_FAILURE_RISK presente")
	var cc_stats: Dictionary = complex_costly.get("stats", {}) as Dictionary
	t.assert_eq(int(cc_stats.get("production_turns", 0)), 4, "Cenário 4: tempo de produção deve dobrar para 4 turnos")
	t.assert_eq(int(cc_stats.get("failure_risk", 0)), 14, "Cenário 4: risco_falha deve ser 44 - 30 = 14%")
	var cc_text: String = " ".join(PackedStringArray(complex_costly.get("opinions", []) as Array))
	t.assert_contains(cc_text, "dobro do tempo", "Cenário 4: parecer deve avisar sobre o dobro do tempo de produção")
	t.assert_contains(cc_text, "14%", "Cenário 4: parecer deve informar a % exata de risco de falha mecânica")
