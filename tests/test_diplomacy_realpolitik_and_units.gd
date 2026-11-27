class_name TestDiplomacyRealpolitikAndUnits
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")

const TEST_REALPOLITIK_SAVE: String = "user://saves/test_realpolitik_v3.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo deve carregar para testes de Diplomacia, Realpolitik e Sprites")

	# 1. Validate Detailed Top-Down Military Sprites in res://assets/units/ & Non-Teleporting Fleet Updates
	var required_unit_sprites: Array[String] = [
		"res://assets/units/warship_top.png",
		"res://assets/units/wake_foam.png",
		"res://assets/units/aircraft_era1.png",
		"res://assets/units/aircraft_era2.png",
		"res://assets/units/aircraft_era3.png",
		"res://assets/units/aircraft_diplomat.png",
		"res://assets/units/tank_top.png",
		"res://assets/units/summit_meeting.png"
	]
	for sp_path: String in required_unit_sprites:
		t.assert_true(ResourceLoader.exists(sp_path), "Sprite militar top-down deve existir: %s" % sp_path)
		var tex: Texture2D = load(sp_path) as Texture2D
		t.assert_true(tex != null and tex.get_width() >= 256 and tex.get_height() >= 256, "Sprite %s deve carregar em alta nitidez (>=256x256)" % sp_path)

	var anchors_file: FileAccess = FileAccess.open("res://assets/map/map_anchors.json", FileAccess.READ)
	var anchors: Dictionary = (JSON.parse_string(anchors_file.get_as_text()) as Dictionary).get("countries", {}) as Dictionary
	anchors_file.close()

	var st_map: RefCounted = GameStateScript.create_new("bra", catalog, 193805)
	var minis: Node3D = UnitMiniatures3DScript.new()
	minis.call("_ready")
	minis.call("rebuild_miniatures", st_map, catalog, anchors)
	minis.call("_process", 1.2)
	var first_ship: Node3D = minis.get_node("ShipsRoot").get_child(0) as Node3D
	var pos_before_refresh: Vector3 = first_ship.position
	# Calling rebuild_miniatures again on UI refresh must NOT reset/teleport patrolling ships!
	minis.call("rebuild_miniatures", st_map, catalog, anchors)
	t.assert_near(first_ship.position.distance_to(pos_before_refresh), 0.0, 0.001, "Atualizar UI não pode teleportar/reiniciar posição dos navios no mapa")

	# 2. Complete DiplomaticMission Cycle (2-4 Rounds: Outbound -> Meeting -> Return -> Briefing -> Completed, Zero Teleport)
	var st_dip: RefCounted = GameStateScript.create_new("bra", catalog, 193811)
	var start_res: Dictionary = DiplomacySystemScript.start_diplomatic_mission(st_dip, catalog, "deu")
	t.assert_true(bool(start_res.get("ok", false)), "Missão Diplomática com Alemanha deve iniciar com sucesso")
	t.assert_true(typeof(st_dip.active_diplomatic_mission) == TYPE_DICTIONARY, "active_diplomatic_mission deve estar ativo no estado")

	var m_init: Dictionary = st_dip.active_diplomatic_mission as Dictionary
	var tot_rounds: int = int(m_init.get("total_rounds", 0))
	t.assert_true(tot_rounds >= 2 and tot_rounds <= 4, "Missão Diplomática deve sortear entre 2 e 4 rodadas (obtido: %d)" % tot_rounds)
	t.assert_eq(str(m_init.get("phase", "")), "flying_outbound", "Fase inicial da missão deve ser flying_outbound")

	# Parallel summit must be blocked while plane is in mission
	var blocked_res: Dictionary = DiplomacySystemScript.start_diplomatic_mission(st_dip, catalog, "usa")
	t.assert_false(bool(blocked_res.get("ok", true)), "Deve bloquear segunda missão diplomática simultânea")
	t.assert_true(bool(blocked_res.get("blocked_by_active", false)), "Retorno deve sinalizar bloqueio por missão em curso")

	# Verify Round 1 exact phase progression & continuous 3D aircraft coordinates (no teleport back to start!)
	minis.call("rebuild_miniatures", st_dip, catalog, anchors)
	var dip_plane: Node3D = minis.get_node("DiplomacyRoot").get_child(2) as Node3D
	var dip_badge: Sprite3D = minis.get_node("DiplomacyRoot").get_child(3) as Sprite3D
	var bra_px: Dictionary = (anchors["bra"] as Dictionary)["pixel"] as Dictionary
	var deu_px: Dictionary = (anchors["deu"] as Dictionary)["pixel"] as Dictionary
	var home_xz: Vector2 = Vector2((float(bra_px["x"]) - 1024.0) * 0.01, (float(bra_px["y"]) - 512.0) * 0.01)
	var dest_xz: Vector2 = Vector2((float(deu_px["x"]) - 1024.0) * 0.01, (float(deu_px["y"]) - 512.0) * 0.01)

	# Outbound finished (2.05s) -> enters meeting_at_target at Germany's coordinates with Summit Badge visible
	DiplomacySystemScript.advance_diplomatic_mission(st_dip, catalog, 2.05)
	t.assert_eq(str((st_dip.active_diplomatic_mission as Dictionary)["phase"]), "meeting_at_target", "Após voo de ida deve entrar em meeting_at_target")
	minis.call("_process", 0.05)
	t.assert_true(dip_badge.visible, "Ícone pulsante de reunião diplomática deve aparecer em meeting_at_target")
	var plane_at_meeting: Vector2 = Vector2(dip_plane.position.x, dip_plane.position.z)
	t.assert_true(plane_at_meeting.distance_to(dest_xz) < 0.05, "Durante reunião, avião deve permanecer no país-alvo")

	# Meeting finished (+1.46s) -> enters flying_return right at Germany (proving zero teleport to Brazil, which is ~5.75 units away!)
	DiplomacySystemScript.advance_diplomatic_mission(st_dip, catalog, 1.46)
	t.assert_eq(str((st_dip.active_diplomatic_mission as Dictionary)["phase"]), "flying_return", "Após reunião deve iniciar flying_return")
	minis.call("_process", 0.01)
	var plane_return_start: Vector2 = Vector2(dip_plane.position.x, dip_plane.position.z)
	t.assert_true(plane_return_start.distance_to(dest_xz) < 0.15 and plane_return_start.distance_to(home_xz) > 5.0, "Início do voo de volta deve partir do país-alvo (sem teleportar para a origem)")
	t.assert_false(dip_badge.visible, "Ícone de reunião deve ocultar ao decolar de volta")

	# Near end of return flight (+1.90s) -> approaches home capital
	DiplomacySystemScript.advance_diplomatic_mission(st_dip, catalog, 1.90)
	minis.call("_process", 0.01)
	var plane_return_end: Vector2 = Vector2(dip_plane.position.x, dip_plane.position.z)
	t.assert_true(plane_return_end.distance_to(home_xz) < 0.35, "Fim do voo de volta deve aproximar-se da capital do jogador")

	# Finish all remaining rounds until completion
	var final_step: Dictionary = {}
	var safety_steps: int = 0
	while typeof(st_dip.active_diplomatic_mission) == TYPE_DICTIONARY and safety_steps < 40:
		final_step = DiplomacySystemScript.advance_diplomatic_mission(st_dip, catalog, 1.0)
		safety_steps += 1

	t.assert_true(bool(final_step.get("completed", false)), "Missão Diplomática deve concluir após cumprir todas as rodadas")
	t.assert_true(st_dip.active_diplomatic_mission == null, "Slot diplomático deve ficar livre ao concluir a última rodada")
	t.assert_true(typeof(st_dip.last_diplomatic_outcome) == TYPE_DICTIONARY, "Resultado oficial da cúpula deve ser registrado")

	# Confirm new mission with a different state can now start immediately
	var next_mission: Dictionary = DiplomacySystemScript.start_diplomatic_mission(st_dip, catalog, "usa")
	t.assert_true(bool(next_mission.get("ok", false)), "Conclusão da missão deve liberar nova negociação com outro país")
	minis.free()

	# 3. Realpolitik A: Invading a Neutral Country (Reputation Cost + Rival Bloc Intervention Check)
	var st_inv_no_int: RefCounted = GameStateScript.create_new("deu", catalog, 193822)
	var app_before_inv: float = float(st_inv_no_int.nation["approval"])
	var ten_before_inv: float = st_inv_no_int.global_tension
	# Forced roll 0.99 -> Rival stands down (condemns without intervening)
	var inv_stand_down: Dictionary = DiplomacySystemScript.declare_war_on_country(st_inv_no_int, catalog, "bol", 0.99)
	t.assert_true(bool(inv_stand_down.get("ok", false)), "Deve permitir declarar guerra/invadir país neutro (Bolívia)")
	t.assert_true(bool(inv_stand_down.get("is_neutral_target", false)), "Bolívia deve ser identificada como alvo neutro")
	t.assert_false(bool(inv_stand_down.get("rival_intervened", true)), "Com rolagem alta, blocos rivais devem recuar sem intervenção direta")
	t.assert_near(float(st_inv_no_int.nation["approval"]), app_before_inv - 6.0, 0.05, "Invadir neutro deve aplicar custo reputacional de -6% Aprovação")
	t.assert_near(st_inv_no_int.global_tension, ten_before_inv + 10.0, 0.05, "Invadir neutro deve elevar Tensão Global em +10")

	# Forced roll 0.05 -> Rival bloc intervenes militarily in defense of invaded neutral (Iran)
	var st_inv_intervene: RefCounted = GameStateScript.create_new("deu", catalog, 193823)
	var inv_intervened: Dictionary = DiplomacySystemScript.declare_war_on_country(st_inv_intervene, catalog, "irn", 0.05)
	t.assert_true(bool(inv_intervened.get("rival_intervened", false)), "Com rolagem favorável à reação, bloco rival deve intervir em defesa do neutro rico em petróleo")
	t.assert_false(str(inv_intervened.get("intervening_country_id", "")).is_empty(), "Potência garantidora rival deve ser identificada")
	t.assert_eq(st_inv_intervene.get_active_fronts_count(), 2, "Intervenção rival deve abrir segunda frente contra o agressor")

	# 4. Realpolitik B: Secret Commercial Pact ("por baixo dos panos") + Discounted Supply + Espionage Scandal
	var st_secret: RefCounted = GameStateScript.create_new("deu", catalog, 193844)
	var oil_initial: float = float((st_secret.nation["stockpile"] as Dictionary)["oil"])
	var pact_res: Dictionary = DiplomacySystemScript.propose_secret_pact(st_secret, catalog, "irn")
	t.assert_true(bool(pact_res.get("ok", false)), "Deve firmar Acordo Comercial Secreto com o neutro Irã")
	t.assert_true(st_secret.secret_pacts.has("irn"), "Acordo secreto com Irã deve constar em state.secret_pacts")
	t.assert_eq(str((st_secret.ai_nations["irn"] as Dictionary)["bloc"]), "non_aligned", "Irã deve permanecer publicamente Não-Alinhado")
	t.assert_near(float((st_secret.nation["stockpile"] as Dictionary)["oil"]), oil_initial + 6.0, 0.05, "Acordo secreto deve entregar remessa clandestina inicial de +6 Petróleo")

	# Compare per-turn Oil gain with vs. without secret pact
	var st_no_pact: RefCounted = GameStateScript.create_new("deu", catalog, 193844)
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(st_secret, catalog)
	var econ_with_pact: Dictionary = EconomySystemScript.process_turn(st_secret, catalog, mults)
	var econ_without_pact: Dictionary = EconomySystemScript.process_turn(st_no_pact, catalog, mults)
	t.assert_near(float(econ_with_pact["oil_delta"]) - float(econ_without_pact["oil_delta"]), 8.0, 0.1, "Acordo secreto deve somar +8 Petróleo/turno com desconto")

	# Persistence v3 round-trip with active secret pact
	SaveManagerScript.save_game(st_secret, TEST_REALPOLITIK_SAVE)
	var loaded_v3: Dictionary = SaveManagerScript.load_game(TEST_REALPOLITIK_SAVE)
	t.assert_true(bool(loaded_v3.get("ok", false)) and int(loaded_v3.get("schema_version", 0)) == SaveManagerScript.CURRENT_SCHEMA_VERSION, "Save schema atual deve persistir acordos secretos")
	SaveManagerScript.delete_save(TEST_REALPOLITIK_SAVE)

	# Espionage exposure check -> triggers Diplomatic Scandal & cancels pact
	var usa_rel_before: float = float((st_secret.ai_nations["usa"] as Dictionary)["relation_with_player"])
	var scandals: Array = DiplomacySystemScript.evaluate_secret_pacts_turn(st_secret, catalog, 0.01)
	t.assert_eq(scandals.size(), 1, "Descoberta por espionagem deve disparar Escândalo Diplomático")
	t.assert_false(st_secret.secret_pacts.has("irn"), "Acordo descoberto pela espionagem deve ser encerrado")
	var usa_rel_after: float = float((st_secret.ai_nations["usa"] as Dictionary)["relation_with_player"])
	t.assert_near(usa_rel_after, usa_rel_before - 18.0, 0.05, "Escândalo de acordo secreto deve reduzir relação com blocos opositores em -18")

	# 5. Macro Financial Scale (mil / Milhões / Bilhões)
	t.assert_eq(CurrencyFormatterScript.fmt(0.5), "$ 500 mil", "Frações abaixo de 1M devem exibir escala em milhares ($ 500 mil)")
	t.assert_eq(CurrencyFormatterScript.fmt(200.0), "$ 200M", "200 unidades devem exibir $ 200M")
	t.assert_eq(CurrencyFormatterScript.fmt_rate(4.5, false), "$ 4,5M/T", "Salários/taxas devem exibir milhões por turno ($ 4,5M/T)")
	t.assert_eq(CurrencyFormatterScript.fmt(1250.0), "$ 1,25B", "Acima de 1000M deve exibir escala em bilhões ($ 1,25B)")

	# 6. Ideological War Lore on Invading Neutral: Axis (Germany/Japan) UP (+14) vs. Democracies (USA/UK) DOWN (-22)
	var st_lore: RefCounted = GameStateScript.create_new("bra", catalog, 193855)
	var jpn_rel_before: float = float((st_lore.ai_nations["jpn"] as Dictionary)["relation_with_player"])
	var usa_lore_before: float = float((st_lore.ai_nations["usa"] as Dictionary)["relation_with_player"])
	var lore_inv: Dictionary = DiplomacySystemScript.declare_war_on_country(st_lore, catalog, "bol", 0.99)
	t.assert_true(bool(lore_inv.get("ok", false)), "Brasil deve conseguir invadir neutro Bolívia para teste de lore")
	var jpn_rel_after: float = float((st_lore.ai_nations["jpn"] as Dictionary)["relation_with_player"])
	var usa_lore_after: float = float((st_lore.ai_nations["usa"] as Dictionary)["relation_with_player"])
	t.assert_near(jpn_rel_after, jpn_rel_before + 14.0, 0.05, "Potência autoritária/expansionista (Japão/Eixo) deve AUMENTAR relação (+14) ao atacar neutro")
	t.assert_near(usa_lore_after, usa_lore_before - 22.0, 0.05, "Democracia aliada (Estados Unidos) deve REDUZIR relação (-22) ao atacar neutro fora da guerra")

	# 7. Autonomous AI-vs-AI Wars (USA x Japan, Germany x UK, etc.) + Allied Reinforcements Returning Materials + Mutual Defense
	var st_world: RefCounted = GameStateScript.create_new("usa", catalog, 193909)
	st_world.global_tension = 52.0
	var rng_w: RefCounted = preload("res://core/seeded_rng.gd").new(777)
	BlocAIScript.process_ai_wars_step(st_world, catalog, rng_w, 1.0)
	BlocAIScript.process_ai_wars_step(st_world, catalog, rng_w, 1.0)
	var active_ai_wars: Array = BlocAIScript.get_active_ai_wars(st_world)
	t.assert_true(active_ai_wars.size() >= 1, "Nações de blocos rivais (ex.: Alemanha x Reino Unido, Japão x aliados) devem entrar em guerra entre si autonomamente")

	# USA sends 1 division to allied UK -> returns Ore, Oil, Food, +$ 15M & +8 P&D and boosts UK war progress!
	var ore_pre: float = float((st_world.nation["stockpile"] as Dictionary)["ore"])
	var tr_pre: float = float(st_world.nation["treasury"])
	var reinf_res: Dictionary = DiplomacySystemScript.send_allied_reinforcements(st_world, catalog, "gbr")
	t.assert_true(bool(reinf_res.get("ok", false)), "Enviar reforços a país aliado (Reino Unido) deve ter sucesso")
	t.assert_true(float((st_world.nation["stockpile"] as Dictionary)["ore"]) > ore_pre, "Enviar reforços ao aliado deve retornar materiais estratégicos")
	t.assert_near(float(st_world.nation["treasury"]), tr_pre + 15.0, 0.05, "Retorno logístico aliado deve somar +$ 15M no Caixa")

	# Mutual Defense when player is attacked: allies contribute defense power & active relief
	var def_sup: Dictionary = DiplomacySystemScript.compute_allied_defense_support(st_world)
	t.assert_true(float(def_sup.get("defense_power_bonus", 0.0)) >= 12.0, "Aliados formais devem somar bônus automático de defesa mútua nas frentes defensivas")
	BlocAIScript.open_front(st_world, catalog, "jpn")
	var aid_res: Dictionary = DiplomacySystemScript.request_allied_defense_aid(st_world, catalog, "gbr")
	t.assert_true(bool(aid_res.get("ok", false)), "Aliado deve enviar socorro defensivo e suprimentos quando o jogador está sob ataque")

	# 8. Continuous Weekly Clock (⏸ -> 1x -> 5x -> 10x -> ⏸) + Mid-Turn Surprise Attack & 12-Week Quarter Rollover
	t.assert_eq(WeeklyClockSystemScript.cycle_speed(0), 1, "Ciclo de tempo: ⏸ -> 1x")
	t.assert_eq(WeeklyClockSystemScript.cycle_speed(1), 5, "Ciclo de tempo: 1x -> 5x")
	t.assert_eq(WeeklyClockSystemScript.cycle_speed(5), 10, "Ciclo de tempo: 5x -> 10x")
	t.assert_eq(WeeklyClockSystemScript.cycle_speed(10), 0, "Ciclo de tempo: 10x -> ⏸")

	var st_clk: RefCounted = GameStateScript.create_new("gbr", catalog, 193912)
	st_clk.global_tension = 68.0
	for _wk_i: int in range(5):
		WeeklyClockSystemScript.advance_one_week(st_clk, catalog, false, 0.01)
	t.assert_eq(st_clk.current_week, 6, "5 avanços semanais a partir da Semana 1 devem chegar à Semana 6/12")
	t.assert_true(st_clk.get_active_fronts_count() >= 1, "Passagem em tempo real na Semana 6 com alta tensão deve permitir ataque inimigo no meio do turno")
	for _wk_j: int in range(7):
		WeeklyClockSystemScript.advance_one_week(st_clk, catalog, false)
	t.assert_eq(st_clk.turn, 2, "Completar as 12 semanas deve fechar o trimestre e avançar para o Turno 2")
	t.assert_eq(st_clk.current_week, 1, "Novo trimestre deve reiniciar na Semana 01/12")
