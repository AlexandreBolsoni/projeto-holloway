class_name TestSimulation
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const CombatResolverScript = preload("res://core/combat_resolver.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. Full Phase 1 (32-turn WWII) simulation without crashes (Brazil)
	var state: RefCounted = GameStateScript.create_new("bra", catalog, 193901)
	var initial_tension: float = state.global_tension
	t.assert_eq(state.max_turns_in_era, 32, "Fase 1 (2ª Guerra Mundial) deve ter 32 turnos")
	for step: int in range(state.max_turns_in_era):
		# Auto-resolve any active crisis deterministically with first choice
		for ac_var: Variant in state.get_unresolved_crises():
			var ac: Dictionary = ac_var as Dictionary
			var cid: String = str(ac.get("crisis_id", ""))
			var cr_def: Dictionary = catalog.get_crisis(cid)
			var choices: Array = cr_def.get("choices", []) as Array
			if not choices.is_empty():
				var first_choice: Dictionary = choices[0] as Dictionary
				CrisisDirectorScript.resolve_crisis(state, catalog, cid, str(first_choice.get("id", "")))

		var res: Dictionary = TurnEngineScript.advance_turn(state, catalog, false)
		t.assert_true(bool(res.get("ok", false)), "Turno %d deve executar sem erro" % (step + 1))

		# Bounds checks
		t.assert_true(state.global_tension >= 0.0 and state.global_tension <= 100.0, "Tensão Global dentro de [0, 100]")
		for pillar: String in ["approval", "industry", "health", "sanitation", "research"]:
			var p_val: float = float(state.nation.get(pillar, -1.0))
			t.assert_true(p_val >= 0.0 and p_val <= 100.0, "Pilar '%s' dentro de [0, 100]" % pillar)
		var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
		t.assert_true(float(stock.get("ore", -1.0)) >= 0.0 and float(stock.get("oil", -1.0)) >= 0.0 and float(stock.get("food", -1.0)) >= 0.0, "Estoques >= 0")

	t.assert_true(state.era_transition_ready, "Após 32 turnos da Fase 1, era_transition_ready deve ser true")
	t.assert_true(typeof(state.era_legacy) == TYPE_DICTIONARY, "era_legacy deve ser consolidado ao fim da Era 1")
	t.assert_true(state.global_tension > initial_tension, "Tensão Global deve evoluir ao longo da Era 1")

	# 2. 2-turn advance warning verification when health/sanitation fall
	var warn_state: RefCounted = GameStateScript.create_new("bra", catalog, 202601)
	warn_state.nation["health"] = 35.0
	warn_state.nation["sanitation"] = 35.0
	TurnEngineScript.set_budget(warn_state, 45, 30, 5, 20, 1.0)

	# Turn 1: should emit warning with turns_remaining == 2 and NOT yet fire crisis
	TurnEngineScript.advance_turn(warn_state, catalog, false)
	var has_health_warn_2: bool = false
	for w_var: Variant in warn_state.active_warnings:
		var w: Dictionary = w_var as Dictionary
		if str(w.get("crisis_id", "")) == "cri_epidemic_outbreak" and int(w.get("turns_remaining", 0)) == 2:
			has_health_warn_2 = true
	t.assert_true(has_health_warn_2, "Negligência em saúde deve emitir alerta com 2 turnos de antecedência")
	t.assert_eq(warn_state.get_unresolved_crises().size(), 0, "Nenhuma crise severa deve punir no primeiro turno do alerta")

	# Turn 2: warning decays to turns_remaining == 1
	TurnEngineScript.advance_turn(warn_state, catalog, false)
	var has_health_warn_1: bool = false
	for w_var: Variant in warn_state.active_warnings:
		var w: Dictionary = w_var as Dictionary
		if str(w.get("crisis_id", "")) == "cri_epidemic_outbreak" and int(w.get("turns_remaining", 0)) == 1:
			has_health_warn_1 = true
	t.assert_true(has_health_warn_1, "No segundo turno, alerta deve cair para 1 turno restante")

	# Turn 3: severe crisis finally triggers
	TurnEngineScript.advance_turn(warn_state, catalog, false)
	t.assert_true(warn_state.get_unresolved_crises().size() >= 1, "Após 2 turnos de alerta sem correção, crise severa deve estourar")

	# 3. Bloc Alignment/Support for non-aligned Brazil + automatic division allocation on front opening
	var align_state: RefCounted = GameStateScript.create_new("bra", catalog, 4444)
	var sup_res: Dictionary = BlocAIScript.support_or_align_bloc(align_state, "allies")
	t.assert_true(bool(sup_res.get("ok", false)), "Brasil não-alinhado deve poder declarar apoio aos Aliados")
	t.assert_eq(int(align_state.bloc_alignment_support.get("level", 0)), 1, "Nível de apoio deve ser 1 após primeira ação")
	var align_res: Dictionary = BlocAIScript.support_or_align_bloc(align_state, "allies")
	t.assert_true(bool(align_res.get("ok", false)), "Segunda ação deve formalizar alinhamento ao bloco")
	t.assert_eq(align_state.player_bloc, "allies", "player_bloc deve atualizar para 'allies'")

	var opened: Dictionary = BlocAIScript.open_front(align_state, catalog, "deu")
	t.assert_true(int(opened.get("player_divisions_assigned", 0)) >= 1, "Nova frente deve alocar automaticamente divisões iniciais (>= 1)")

	# 4. Well-designed custom tank gives clear combat advantage on front report
	var no_tank_state: RefCounted = GameStateScript.create_new("deu", catalog, 7777)
	BlocAIScript.open_front(no_tank_state, catalog, "ussr")
	var rep_without: Array = CombatResolverScript.resolve_fronts(no_tank_state, {"defense": 1.0, "armored_doctrine_bonus": 0.0}, 1.0, SeededRngScript.new(7777))

	var with_tank_state: RefCounted = GameStateScript.create_new("deu", catalog, 7777)
	BlocAIScript.open_front(with_tank_state, catalog, "ussr")
	var bp_res: Dictionary = WeaponDesignerScript.create_blueprint(
		with_tank_state, catalog, "Panzer Holloway", "ch_medium_welded", "eng_radial_air", "arm_rolled_homogeneous", "wpn_75mm_field"
	)
	t.assert_true(bool(bp_res.get("ok", false)), "Tanque médio alemão deve ser aprovado")
	(with_tank_state.blueprints[0] as Dictionary)["units_in_service"] = 2
	var rep_with: Array = CombatResolverScript.resolve_fronts(with_tank_state, {"defense": 1.0, "armored_doctrine_bonus": 0.0}, 1.0, SeededRngScript.new(7777))

	var r_no: Dictionary = rep_without[0] as Dictionary
	var r_yes: Dictionary = rep_with[0] as Dictionary
	t.assert_true(float(r_yes.get("delta_progress", -99.0)) > float(r_no.get("delta_progress", 99.0)), "Tanque próprio bem projetado deve gerar avanço superior na frente")
	t.assert_true(int(r_yes.get("tank_advantage_pct", 0)) > 0, "Relatório de frente deve quantificar superioridade dos blindados próprios")
