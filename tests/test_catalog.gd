class_name TestCatalog
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	var ok: bool = catalog.load_all()
	t.assert_true(ok, "Catálogo deve carregar sem erros")
	t.assert_eq(catalog.load_errors.size(), 0, "load_errors deve estar vazio")

	# 9 asymmetric countries including Brazil & Japan, coastal and landlocked
	t.assert_eq(catalog.countries.size(), 9, "Catálogo deve conter exatamente 9 países (incluindo Japão)")
	t.assert_false(catalog.get_country("bra").is_empty(), "Brasil ('bra') deve existir no catálogo")
	t.assert_false(catalog.get_country("jpn").is_empty(), "Japão ('jpn') deve existir no catálogo")

	var coastal_count: int = 0
	var landlocked_count: int = 0
	for c_var: Variant in catalog.countries:
		var c: Dictionary = c_var as Dictionary
		t.assert_false(str(c.get("name", "")).is_empty(), "Nome do país não pode ser vazio")
		t.assert_false(str(c.get("archetype", "")).is_empty(), "Arquétipo do país não pode ser vazio")
		if bool(c.get("is_coastal", true)):
			coastal_count += 1
		else:
			landlocked_count += 1
		var stats: Dictionary = c.get("starting_stats", {}) as Dictionary
		t.assert_true(float(stats.get("industry", -1.0)) >= 0.0, "Indústria inicial válida")
		t.assert_true(int(stats.get("divisions", 0)) >= 1, "Divisões iniciais >= 1")
		var res: Dictionary = c.get("resource_output", {}) as Dictionary
		t.assert_true(float(res.get("ore", -1.0)) >= 0.0 and float(res.get("oil", -1.0)) >= 0.0 and float(res.get("food", -1.0)) >= 0.0, "Produção de recursos não negativa")

	t.assert_true(coastal_count >= 4, "Deve haver países costeiros")
	t.assert_true(landlocked_count >= 2, "Deve haver países sem saída para o mar")

	# 16 ministers (4 per ministry)
	t.assert_eq(catalog.ministers.size(), 16, "Catálogo deve conter exatamente 16 ministros")
	for m_id: String in ["defense", "economy", "health", "science"]:
		var group: Array = catalog.get_ministers_by_ministry(m_id)
		t.assert_eq(group.size(), 4, "Pasta '%s' deve ter 4 candidatos" % m_id)
		for entry_var: Variant in group:
			var m: Dictionary = entry_var as Dictionary
			t.assert_true(int(m.get("competence", 0)) >= 1 and int(m.get("competence", 0)) <= 100, "Competência entre 1 e 100")
			t.assert_true(int(m.get("popular_engagement", 0)) >= 1 and int(m.get("popular_engagement", 0)) <= 100, "Engajamento entre 1 e 100")
			t.assert_true(int(m.get("loyalty", 0)) >= 1 and int(m.get("loyalty", 0)) <= 100, "Lealdade entre 1 e 100")
			t.assert_false(str(m.get("doctrine", "")).is_empty(), "Doutrina definida")

	# 204 modular vehicle parts across 3 Eras (48 Tanks, 48 Aircraft, 60 Helicopters, 48 Ships — 4 per slot per Era, 8 for helicopter fuselages)
	t.assert_eq(catalog.tank_parts.size(), 16, "Catálogo deve conter exatamente 16 peças base de tanques (Era 1)")
	t.assert_eq(catalog.advanced_tank_parts.size(), 32, "Catálogo deve conter exatamente 32 peças avançadas de tanques (Eras 2-3)")
	t.assert_eq(catalog.aircraft_parts.size(), 48, "Catálogo deve conter exatamente 48 peças de aviões (Eras 1-3)")
	t.assert_eq(catalog.ship_parts.size(), 48, "Catálogo deve conter exatamente 48 peças de navios (Eras 1-3)")
	t.assert_eq(catalog.helicopter_parts.size(), 60, "Catálogo deve conter exatamente 60 peças de helicópteros (Eras 1-3)")
	t.assert_eq(catalog.all_parts.size(), 204, "Catálogo deve conter exatamente 204 peças modulares no total")
	for slot: String in ["chassis", "engine", "armor", "armament"]:
		var parts: Array = catalog.get_parts_by_slot(slot, "tank")
		t.assert_eq(parts.size(), 4, "Slot base de tanque '%s' deve ter 4 peças na Era 1" % slot)
		var all_e3_tank: Array = catalog.get_parts_by_slot_for_era(slot, "tank", 3)
		t.assert_eq(all_e3_tank.size(), 12, "Slot de tanque '%s' deve ter 12 peças acumuladas até a Era 3" % slot)
	for slot_a: String in ["airframe", "engine", "avionics", "payload"]:
		t.assert_eq(catalog.get_parts_by_slot_for_era(slot_a, "aircraft", 3).size(), 12, "Slot de avião '%s' deve ter 12 peças até a Era 3" % slot_a)
	t.assert_eq(catalog.get_parts_by_slot_for_era("fuselage", "helicopter", 3).size(), 24, "Oficina de helicópteros deve ter 24 fuselagens até a Era 3")
	for slot_h: String in ["rotor", "engine", "mission"]:
		t.assert_eq(catalog.get_parts_by_slot_for_era(slot_h, "helicopter", 3).size(), 12, "Slot de helicóptero '%s' deve ter 12 peças até a Era 3" % slot_h)
	for slot_s: String in ["hull", "propulsion", "armor", "weapons"]:
		t.assert_eq(catalog.get_parts_by_slot_for_era(slot_s, "ship", 3).size(), 12, "Slot de navio '%s' deve ter 12 peças até a Era 3" % slot_s)

	# 12 crises, severe crises require 2-turn advance warning
	t.assert_eq(catalog.crises.size(), 12, "Catálogo deve conter exatamente 12 crises/eventos")
	for cr_var: Variant in catalog.crises:
		var cr: Dictionary = cr_var as Dictionary
		var choices: Array = cr.get("choices", []) as Array
		t.assert_true(choices.size() >= 2, "Crise '%s' deve oferecer >= 2 escolhas" % str(cr.get("id", "")))
		if str(cr.get("severity", "")) == "severe":
			t.assert_eq(int(cr.get("warning_lead_turns", 0)), 2, "Crise severa '%s' deve emitir alerta com 2 turnos de antecedência" % str(cr.get("id", "")))

	# 12 national megaprojects across the 6 phases (8-14 turns)
	t.assert_eq(catalog.megaprojects.size(), 12, "Catálogo deve conter exatamente 12 Megaprojetos Nacionais")
	for mp_var: Variant in catalog.megaprojects:
		var mp: Dictionary = mp_var as Dictionary
		var dur: int = int(mp.get("duration_turns", 0))
		t.assert_true(dur >= 8 and dur <= 14, "Megaprojeto '%s' deve durar entre 8 e 14 turnos" % str(mp.get("id", "")))
