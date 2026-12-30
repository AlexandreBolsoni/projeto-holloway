class_name TestFirepowerAndNuclear
extends RefCounted
## Poder de fogo, inteligência, recrutamento que não some, baixas de guerra e o final nuclear.

const GameStateScript = preload("res://core/game_state.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const FirepowerSystemScript = preload("res://core/firepower_system.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const NuclearEscalationSystemScript = preload("res://core/nuclear_escalation_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const NuclearEndingSequenceScript = preload("res://scenes/ui/nuclear_ending_sequence.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()
	_test_recruited_divisions_stay(t, catalog)
	_test_free_war_uses_air_and_navy(t)
	_test_war_losses(t, catalog)
	_test_intelligence(t, catalog)
	_test_nuclear_clock(t, catalog)
	await _test_ui(t, catalog, tree)


static func _bp(vtype: String, units: int) -> Dictionary:
	return {"id": "bp_" + vtype, "name": vtype, "vehicle_type": vtype, "units_in_service": units, "era_designed": 3, "stats": {"combat_score": 80.0, "failure_risk": 0}}


static func _test_recruited_divisions_stay(t: RefCounted, catalog: RefCounted) -> void:
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	st.nation["treasury"] = 400.0
	st.nation["stockpile"] = {"ore": 200.0, "oil": 200.0, "food": 200.0}
	var before: int = int(st.nation["divisions"])
	for _i: int in range(3):
		BlocAIScript.mobilize_division(st)
	TurnEngineScript.advance_turn(st, catalog, false)
	t.assert_eq(int(st.nation["divisions"]), before + 3, "Divisões recrutadas continuam no turno seguinte")
	RandomEventSystemScript._apply_event_effects(st, catalog, {"divisions": -1})
	TurnEngineScript.advance_turn(st, catalog, false)
	t.assert_eq(int(st.nation["divisions"]), before + 2, "Divisão perdida em evento não volta sozinha")

	# Save antigo com o total acima das formações: a diferença paga é recuperada ao abrir
	var data: Dictionary = st.to_dict()
	(data["nation"] as Dictionary)["divisions"] = before + 5
	var loaded: RefCounted = GameStateScript.from_dict(data)
	t.assert_eq(int(loaded.nation["divisions"]), before + 5, "Save antigo mantém as divisões pagas")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(loaded.nation)["ok"]), "Contas de pessoal seguem fechadas")


static func _war_result(blueprints: Array, intel: float = 20.0) -> Dictionary:
	var fm: RefCounted = FreeModeStateScript.create_new("bra", 202612)
	fm.blueprints.assign(blueprints)
	fm.espionage_level = intel
	MilitaryOobSystemScript.rebalance_equipment_allocations(fm.nations["bra"], fm.blueprints, 3)
	fm.active_wars.append({"id": "w1", "attacker_id": "bra", "defender_id": "arg", "target_territory_id": "arg", "attacker_divisions": 4, "progress": 0.0, "status": "active"})
	var before: int = int(fm.nations["bra"]["force_structure"]["personnel"]["active_operational"])
	TerritoryControlSystemScript.advance_wars_one_week(fm)
	var after: int = int(fm.nations["bra"]["force_structure"]["personnel"]["active_operational"])
	return {"delta": float(fm.active_wars[0]["last_delta"]), "lost": before - after, "state": fm}


static func _test_free_war_uses_air_and_navy(t: RefCounted) -> void:
	var base: Dictionary = _war_result([])
	t.assert_true(float(_war_result([_bp("aircraft", 3)])["delta"]) > float(base["delta"]) + 1.0, "Aviões aumentam o avanço na guerra do Modo Livre")
	t.assert_true(float(_war_result([_bp("helicopter", 3)])["delta"]) > float(base["delta"]) + 1.0, "Helicópteros aumentam o avanço")
	t.assert_true(float(_war_result([_bp("ship", 2)])["delta"]) > float(base["delta"]) + 1.0, "Navios aumentam o avanço contra alvo com litoral")
	t.assert_true(float(_war_result([], 100.0)["delta"]) > float(base["delta"]) + 1.0, "Inteligência alta aumenta o avanço")

	var fm: RefCounted = base["state"] as RefCounted
	var wars: Array = [{"id": "w2", "attacker_id": "bra", "defender_id": "bol", "target_territory_id": "bol", "status": "active"}]
	MilitaryOobSystemScript.assign_air_naval_support(fm.nations["bra"], "bra", wars, fm.nations)
	var forms: Dictionary = fm.nations["bra"]["force_structure"]["formations"] as Dictionary
	t.assert_eq(str(forms["air"][0]["assignment_target"]), "w2", "Ala aérea apoia guerra contra país sem mar")
	t.assert_eq(str(forms["naval"][0]["assignment_type"]), "coastal_patrol", "Esquadra não apoia guerra em país sem mar")


static func _test_war_losses(t: RefCounted, catalog: RefCounted) -> void:
	var r: Dictionary = _war_result([])
	var fm: RefCounted = r["state"] as RefCounted
	t.assert_true(int(r["lost"]) > 0, "Guerra no Modo Livre causa baixas")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(fm.nations["bra"])["ok"]), "Contas do atacante fecham após baixas")
	t.assert_true(bool(MilitaryOobSystemScript.validate_invariants(fm.nations["arg"])["ok"]), "Contas do defensor fecham após baixas")

	var st: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	BlocAIScript.open_front(st, catalog, "deu")
	st.fronts[0]["player_divisions_assigned"] = 3
	TurnEngineScript.advance_turn(st, catalog, false)
	var p: Dictionary = st.nation["force_structure"]["personnel"] as Dictionary
	t.assert_true(int(p["permanent_casualties"]) > 0 and int(p["unavailable_wounded"]) > 0, "Frente na História causa mortos e feridos")


static func _test_intelligence(t: RefCounted, catalog: RefCounted) -> void:
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	st.nation["treasury"] = 100.0
	t.assert_near(float(FirepowerSystemScript.get_player_firepower(st)["intel_factor"]), 1.0, 0.0001, "Nível inicial de inteligência é neutro")
	var fp0: float = float(FirepowerSystemScript.get_player_firepower(st)["total"])
	var staff0: int = IntelligenceSystemScript.get_staff(st)
	var res: Dictionary = IntelligenceSystemScript.invest(st)
	t.assert_true(bool(res["ok"]) and st.nation["treasury"] < 100.0, "Investir em inteligência custa dinheiro")
	t.assert_true(float(FirepowerSystemScript.get_player_firepower(st)["total"]) > fp0, "Investir em inteligência aumenta o poder de fogo")
	t.assert_true(IntelligenceSystemScript.get_staff(st) > staff0, "Investir em inteligência aumenta o pessoal")
	st.nation["treasury"] = 1.0
	t.assert_false(bool(IntelligenceSystemScript.invest(st)["ok"]), "Sem caixa, não investe")

	var ok_range: bool = true
	for cid_v: Variant in st.ai_nations.keys():
		for lvl: float in [0.0, 20.0, 60.0, 100.0]:
			var r: Dictionary = IntelligenceSystemScript.estimate_range(lvl, 118.0, str(cid_v))
			ok_range = ok_range and int(r["low"]) <= 118 and int(r["high"]) >= 118
	t.assert_true(ok_range, "A faixa estimada sempre contém o valor real")
	var wide: Dictionary = IntelligenceSystemScript.estimate_range(0.0, 200.0, "deu")
	var tight: Dictionary = IntelligenceSystemScript.estimate_range(100.0, 200.0, "deu")
	t.assert_true(int(tight["high"]) - int(tight["low"]) < int(wide["high"]) - int(wide["low"]), "Mais inteligência deixa a faixa mais estreita")

	var fm: RefCounted = FreeModeStateScript.create_new("bra", 202612)
	fm.nations["bra"]["treasury"] = 200.0
	fm.sync_views()
	IntelligenceSystemScript.invest(fm)
	t.assert_true(float(fm.nations["bra"]["treasury"]) < 200.0, "No Modo Livre o custo sai do país do jogador")
	t.assert_near(FreeModeStateScript.from_dict(fm.to_dict()).espionage_level, fm.espionage_level, 0.01, "Save do Modo Livre guarda a inteligência")


static func _hot_state(catalog: RefCounted) -> RefCounted:
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	st.apply_phase_setup(3)
	st.global_tension = 100.0
	st.arms_race_index = 100.0
	return st


static func _test_nuclear_clock(t: RefCounted, catalog: RefCounted) -> void:
	var early: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	early.global_tension = 100.0
	early.arms_race_index = 100.0
	for _i: int in range(80):
		NuclearEscalationSystemScript.process_turn(early)
	t.assert_near(early.nuclear_clock, 0.0, 0.01, "Na Segunda Guerra não existe risco nuclear")

	var passive: RefCounted = _hot_state(catalog)
	for _i: int in range(36):
		NuclearEscalationSystemScript.process_turn(passive)
	t.assert_true(passive.nuclear_clock < 100.0 and passive.nuclear_countdown == 0, "Quem não invade atravessa a fase mais tensa sem guerra nuclear")

	var st: RefCounted = _hot_state(catalog)
	st.fronts = [{"id": "f1", "status": "active", "is_player_invasion": true}]
	var turns: int = 0
	while st.nuclear_countdown == 0 and turns < 60:
		NuclearEscalationSystemScript.process_turn(st)
		turns += 1
	t.assert_true(turns < 20, "Invadir com o mundo no limite acelera o relógio (%d turnos)" % turns)
	var saved: RefCounted = GameStateScript.from_dict(st.to_dict())
	t.assert_eq(saved.nuclear_countdown, st.nuclear_countdown, "Save guarda a contagem nuclear")
	var w1: Dictionary = NuclearEscalationSystemScript.process_turn(st)
	var w2: Dictionary = NuclearEscalationSystemScript.process_turn(st)
	t.assert_true(not bool(w1["detonated"]) and not bool(w2["detonated"]), "O ultimato dá 2 turnos para agir")
	t.assert_contains(str(w2["warning"]), "ULTIMATO NUCLEAR", "O ultimato aparece nos avisos")
	t.assert_true(bool(NuclearEscalationSystemScript.process_turn(st)["detonated"]), "Sem recuo, a guerra nuclear acontece")

	saved.global_tension = 70.0
	t.assert_contains(str(NuclearEscalationSystemScript.process_turn(saved)["warning"]), "EVITADA", "Baixar a tensão cancela o ultimato")
	t.assert_eq(saved.nuclear_countdown, 0, "Contagem zerada após o recuo")

	# Só com diplomacia paga dá para sair do ultimato
	var escape: RefCounted = _hot_state(catalog)
	escape.nuclear_clock = 100.0
	escape.nuclear_countdown = 3
	escape.nation["treasury"] = 200.0
	for _i: int in range(5):
		BlocAIScript.diplomatic_outreach(escape, "ussr")
	TurnEngineScript.advance_turn(escape, catalog, false)
	t.assert_true(escape.nuclear_countdown == 0 and not escape.game_over, "Missões diplomáticas tiram o mundo do ultimato (tensão %.0f)" % escape.global_tension)

	# Pelo turno completo, até o registro do final
	var full: RefCounted = _hot_state(catalog)
	full.nuclear_countdown = 1
	TurnEngineScript.advance_turn(full, catalog, false)
	t.assert_true(full.game_over and str((full.ending_record as Dictionary).get("id", "")) == "defeat_nuclear_war", "O turno termina no final nuclear")
	t.assert_eq((full.last_turn_report as Dictionary).get("game_over"), true, "Relatório registra o fim")


static func _test_ui(t: RefCounted, catalog: RefCounted, tree: SceneTree) -> void:
	var seq: Control = NuclearEndingSequenceScript.new() as Control
	tree.root.add_child(seq)
	await tree.process_frame
	var done: Array = [0]
	seq.connect("finished", func() -> void: done[0] += 1)
	seq.call("play", {"country_name": "Brasil", "ended_at_date": "1962", "total_turns": 90}, 2)
	t.assert_eq(int(seq.call("get_target_count")), 40, "Todos os 40 países são atingidos")
	seq.call("skip")
	await tree.process_frame
	var roll: Node = seq.find_child("CreditsRoll", true, false)
	var text: String = ""
	for ch: Node in roll.get_children():
		if ch is Label:
			text += (ch as Label).text + "\n"
	t.assert_contains(text, "Alexandre Hackbardt Bolsoni", "Créditos trazem o autor")
	t.assert_contains(text, "Godot Engine", "Créditos trazem o motor do jogo")
	seq.call("skip")
	await tree.process_frame
	var btn: Button = seq.find_child("CreditsReturnToMenuBtn", true, false) as Button
	t.assert_true(btn.visible, "Ao fim dos créditos aparece o botão do menu")
	btn.pressed.emit()
	t.assert_true(done[0] == 1 and not seq.visible, "O botão encerra a sequência uma única vez")
	seq.queue_free()

	var drawer: Control = ForceInspectorDrawerScript.new() as Control
	tree.root.add_child(drawer)
	await tree.process_frame
	var st: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	drawer.call("open_for_category", "troops", st, catalog)
	t.assert_contains((drawer.find_child("FirepowerTotalLabel", true, false) as Label).text, "Poder de fogo", "Painel mostra o poder de fogo")
	var lvl: float = st.espionage_level
	drawer.call("open_for_category", "intel", st, catalog)
	(drawer.find_child("InvestIntelligenceBtn", true, false) as Button).pressed.emit()
	t.assert_true(st.espionage_level > lvl, "Botão amplia a inteligência")
	drawer.queue_free()
	await tree.process_frame
