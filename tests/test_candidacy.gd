class_name TestCandidacy
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const WorldMapScene = preload("res://scenes/map/world_map_25d.tscn")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")

const TEST_SAVE_PATH: String = "user://saves/test_candidacy_save.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo completo (incluindo debates de candidatura) deve carregar sem erros")
	t.assert_eq(catalog.candidacy_debates.size(), 30, "Banco expandido de candidatura deve possuir exatamente 30 debates (15 base + 15 situacionais)")

	# 1. Validate 15 base debates distributed 3-per-pillar + 15 situational debates with 3 stances each
	var base_pillar_counts: Dictionary = {"health": 0, "industry": 0, "defense": 0, "science": 0, "diplomacy": 0}
	var situational_count: int = 0
	var seen_debate_ids: Dictionary = {}
	for d_var: Variant in catalog.candidacy_debates:
		var deb: Dictionary = d_var as Dictionary
		var did: String = str(deb.get("id", ""))
		var pil: String = str(deb.get("pillar", ""))
		t.assert_false(seen_debate_ids.has(did), "ID de debate '%s' deve ser único" % did)
		seen_debate_ids[did] = true
		if bool(deb.get("is_situational", false)):
			situational_count += 1
		elif base_pillar_counts.has(pil):
			base_pillar_counts[pil] = int(base_pillar_counts[pil]) + 1
		var choices: Array = deb.get("choices", []) as Array
		t.assert_eq(choices.size(), 3, "Debate '%s' deve oferecer 3 posturas" % did)

	t.assert_eq(situational_count, 15, "Banco deve possuir exatamente 15 debates situacionais e de identidade")
	for pil_key: String in ["health", "industry", "defense", "science", "diplomacy"]:
		t.assert_eq(int(base_pillar_counts[pil_key]), 3, "Pilar base '%s' deve possuir exatamente 3 debates clássicos" % pil_key)

	# 2. SeededRng Determinism vs. Variation Across Different Seeds
	var sess_seed_a1: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 10101)
	var sess_seed_a2: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 10101)
	var sess_seed_b: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 88427)

	t.assert_eq(sess_seed_a1["selected_debate_ids"], sess_seed_a2["selected_debate_ids"], "Mesma semente deve gerar sequência idêntica de debates")
	var differs: bool = (sess_seed_a1["selected_debate_ids"] != sess_seed_b["selected_debate_ids"]) or (sess_seed_a1["pillar_sequence"] != sess_seed_b["pillar_sequence"])
	t.assert_true(differs, "Duas sementes diferentes devem sortear sequências/perguntas de debates distintas")

	# 3. Dynamic Branching & 1.5x Vote Repercussion Verification
	# 3a) Balanced answer keeps normal weight (1.0x), while Austere cut triggers 1.5x Repercussion on next debate
	var sess_calm: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 4040)
	var bal_id_1: String = CandidacySystemScript.get_choice_id_for_stance(sess_calm, catalog, "balanced")
	CandidacySystemScript.answer_debate(sess_calm, catalog, bal_id_1)
	var deb2_calm: Dictionary = CandidacySystemScript.get_current_debate(sess_calm, catalog)
	t.assert_false(bool(deb2_calm.get("is_repercussion", true)), "Postura equilibrada não deve disparar alerta de repercussão")
	t.assert_near(float(deb2_calm.get("vote_multiplier", 0.0)), 1.0, 0.01, "Debate sem repercussão deve manter peso 1.0x")

	# Find a seed starting on 'health' (or force index 0 to health) to verify Health Cut -> Industry 1.5x Repercussion
	var sess_health_cut: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193801)
	CandidacySystemScript._pull_remaining_pillar_to_index(sess_health_cut, "health", 0)
	var health_cut_choice: String = CandidacySystemScript.get_choice_id_for_stance(sess_health_cut, catalog, "austere")
	CandidacySystemScript.answer_debate(sess_health_cut, catalog, health_cut_choice)
	var deb2_after_cut: Dictionary = CandidacySystemScript.get_current_debate(sess_health_cut, catalog)
	t.assert_true(bool(deb2_after_cut.get("is_repercussion", false)), "Corte na Saúde deve marcar o Debate 2 como 'Repercussão da sua fala anterior'")
	t.assert_eq(str(deb2_after_cut.get("pillar", "")), "industry", "Corte na Saúde deve puxar Indústria/Economia para cobrar coerência fiscal/social")
	t.assert_near(float(deb2_after_cut.get("vote_multiplier", 1.0)), 1.5, 0.01, "Repercussão deve ampliar o peso dos votos em 1.5x")
	var first_adapted_ch: Dictionary = (deb2_after_cut.get("choices", []) as Array)[0] as Dictionary
	t.assert_near(
		float(first_adapted_ch.get("vote_delta", 0.0)),
		roundf(float(first_adapted_ch.get("base_vote_delta", 0.0)) * 1.5 * 10.0) / 10.0,
		0.05,
		"Votos da opção no debate ramificado devem ser escalados por 1.5x"
	)

	# 3b) Heavy Rearmament Promise in Defense -> pulls Diplomacy next with 1.5x Repercussion
	var sess_rearm: Dictionary = CandidacySystemScript.start_candidacy("deu", catalog, 202605)
	CandidacySystemScript._pull_remaining_pillar_to_index(sess_rearm, "defense", 0)
	var rearm_choice: String = CandidacySystemScript.get_choice_id_for_stance(sess_rearm, catalog, "promise")
	CandidacySystemScript.answer_debate(sess_rearm, catalog, rearm_choice)
	var deb2_after_rearm: Dictionary = CandidacySystemScript.get_current_debate(sess_rearm, catalog)
	t.assert_true(bool(deb2_after_rearm.get("is_repercussion", false)), "Promessa de rearme pesado deve disparar repercussão no debate seguinte")
	t.assert_eq(str(deb2_after_rearm.get("pillar", "")), "diplomacy", "Rearme pesado deve antecipar cobrança no debate de Política Externa")
	t.assert_near(float(deb2_after_rearm.get("vote_multiplier", 1.0)), 1.5, 0.01, "Cobrança em Política Externa após rearme deve ter multiplicador 1.5x")

	# 4. Divergent Election Paths: 5 Ambitious Promises vs. 5 Fiscal Austerity Choices
	var sess_populist: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193801)
	var sess_austere: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193801)

	for step: int in range(5):
		var pop_ch: String = CandidacySystemScript.get_choice_id_for_stance(sess_populist, catalog, "promise")
		var aus_ch: String = CandidacySystemScript.get_choice_id_for_stance(sess_austere, catalog, "austere")
		var r_pop: Dictionary = CandidacySystemScript.answer_debate(sess_populist, catalog, pop_ch)
		var r_aus: Dictionary = CandidacySystemScript.answer_debate(sess_austere, catalog, aus_ch)
		t.assert_true(bool(r_pop.get("ok", false)), "Resposta populista no debate %d deve ser aceita" % (step + 1))
		t.assert_true(bool(r_aus.get("ok", false)), "Resposta austera no debate %d deve ser aceita" % (step + 1))

	t.assert_true(bool(sess_populist.get("completed", false)), "Sessão populista deve concluir no Dia 14 após 5 debates")
	t.assert_eq(int(sess_populist.get("day", 0)), 14, "Dia final do prólogo deve ser 14")
	t.assert_true(float(sess_populist["polling_pct"]) > float(sess_austere["polling_pct"]) + 25.0, "Intenção de voto com promessas populares deve superar rota austera")
	t.assert_eq((sess_populist["promises"] as Array).size(), 5, "Rota de promessas deve registrar 5 promessas vinculantes")
	t.assert_eq((sess_austere["promises"] as Array).size(), 0, "Rota austera não deve criar promessas vinculantes")

	var gs_pop: RefCounted = CandidacySystemScript.finalize_into_game_state(sess_populist, catalog, 193801)
	var gs_aus: RefCounted = CandidacySystemScript.finalize_into_game_state(sess_austere, catalog, 193801)

	t.assert_true(float(gs_pop.nation["approval"]) > float(gs_aus.nation["approval"]), "Vitória expressiva nas urnas deve gerar maior Aprovação Inicial no Turno 1")
	t.assert_true(float(gs_aus.nation["treasury"]) > float(gs_pop.nation["treasury"]), "Rota austera (com bônus de coerência fiscal) deve iniciar o Turno 1 com mais Caixa")

	var budget_sum: int = int(gs_pop.budget["defense"]) + int(gs_pop.budget["industry"]) + int(gs_pop.budget["health"]) + int(gs_pop.budget["science"])
	t.assert_eq(budget_sum, 100, "Orçamento inicial calibrado pelo prólogo deve somar exatamente 100%")

	# 5. Promise Fulfillment (+8 Approval, +20$ Treasury) vs. Promise Failure (-10 Approval on Turn 4)
	var sess_single: Dictionary = CandidacySystemScript.start_candidacy("bra", catalog, 193801)
	for _s: int in range(5):
		var cur_deb: Dictionary = CandidacySystemScript.get_current_debate(sess_single, catalog)
		var st_pick: String = "promise" if str(cur_deb.get("pillar", "")) == "health" else "balanced"
		CandidacySystemScript.answer_debate(sess_single, catalog, CandidacySystemScript.get_choice_id_for_stance(sess_single, catalog, st_pick))

	var gs_fulfill: RefCounted = CandidacySystemScript.finalize_into_game_state(sess_single, catalog, 193801)
	gs_fulfill.nation["health"] = 68.0
	gs_fulfill.nation["sanitation"] = 68.0
	var tr_res1: Dictionary = TurnEngineScript.advance_turn(gs_fulfill, catalog, false)
	t.assert_true(bool(tr_res1.get("ok", false)), "Turno 1 com promessa ativa deve avançar")
	var p_events_1: Array = (tr_res1["report"] as Dictionary).get("promise_events", []) as Array
	t.assert_eq(p_events_1.size(), 1, "Promessa sanitária/saúde atingida deve disparar evento de cumprimento")
	t.assert_eq(str((gs_fulfill.campaign_promises[0] as Dictionary)["status"]), "fulfilled", "Status da promessa cumprida deve mudar para fulfilled")

	var gs_break: RefCounted = CandidacySystemScript.finalize_into_game_state(sess_single, catalog, 193801)
	gs_break.nation["health"] = 30.0
	gs_break.nation["sanitation"] = 30.0
	TurnEngineScript.set_budget(gs_break, 40, 40, 10, 10, 0.85)
	var broken_detected: bool = false
	for _turn_i: int in range(4):
		var br_res: Dictionary = TurnEngineScript.advance_turn(gs_break, catalog, false)
		var pev: Array = (br_res["report"] as Dictionary).get("promise_events", []) as Array
		for ev_var: Variant in pev:
			var ev: Dictionary = ev_var as Dictionary
			if str(ev.get("status", "")) == "broken":
				broken_detected = true
	t.assert_true(broken_detected, "Promessa não cumprida até o Turno 4 deve aplicar penalidade de quebra")
	t.assert_eq(str((gs_break.campaign_promises[0] as Dictionary)["status"]), "broken", "Status da promessa quebrada deve mudar para broken")

	# 6. Persistence Round-Trip of Campaign Promises
	var save_res: Dictionary = SaveManagerScript.save_game(gs_pop, TEST_SAVE_PATH)
	t.assert_true(bool(save_res.get("ok", false)), "Save com campaign_promises deve gravar com sucesso")
	var load_res: Dictionary = SaveManagerScript.load_game(TEST_SAVE_PATH)
	t.assert_true(bool(load_res.get("ok", false)), "Save com campaign_promises deve recarregar com sucesso")
	var loaded_gs: RefCounted = load_res["state"] as RefCounted
	t.assert_eq(loaded_gs.campaign_promises.size(), 5, "As 5 promessas de campanha devem persistir intactas no save offline")
	SaveManagerScript.delete_save(TEST_SAVE_PATH)

	# 7. Cartographic Map PNGs (2K VRAM-capped ETC2/ASTC 2048x1024 for 2-4 GB mobile + Color-ID 2048x1024)
	for tex_map_path: String in ["res://assets/map/world_base.png", "res://assets/map/world_borders.png"]:
		t.assert_true(ResourceLoader.exists(tex_map_path), "Textura cartográfica deve existir: %s" % tex_map_path)
		var texm: Texture2D = load(tex_map_path) as Texture2D
		t.assert_true(texm != null and texm.get_width() >= 2048 and texm.get_width() <= 4096 and texm.get_height() >= 1024, "Textura %s deve manter resolução 2:1 otimizada para VRAM mobile (2048x1024..4096x2048)" % tex_map_path)

	var id_tex_test: Texture2D = load("res://assets/map/world_id_map.png") as Texture2D
	t.assert_true(id_tex_test != null and id_tex_test.get_width() == 2048 and id_tex_test.get_height() == 1024, "world_id_map.png deve ser 2048x1024 lossless")

	var map_node: Node2D = WorldMapScene.instantiate() as Node2D
	map_node.call("_load_anchors_and_id_image")
	var anchors_f: FileAccess = FileAccess.open("res://assets/map/map_anchors.json", FileAccess.READ)
	var anchors_parsed: Dictionary = JSON.parse_string(anchors_f.get_as_text()) as Dictionary
	anchors_f.close()
	var countries_anc: Dictionary = anchors_parsed.get("countries", {}) as Dictionary
	for cid: String in ["bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn", "jpn"]:
		var px_d: Dictionary = (countries_anc[cid] as Dictionary).get("pixel", {}) as Dictionary
		var px_vec: Vector2 = Vector2(float(px_d["x"]), float(px_d["y"]))
		var picked: String = str(map_node.call("pick_country_at_pixel", px_vec))
		t.assert_eq(picked, cid, "Color-ID no mapa Natural Earth deve identificar exatamente '%s' no pixel %s" % [cid, str(px_vec)])
	map_node.free()

	# 8. Live CountryTab Forecast & 3D Vehicle Hangar Instantiation
	var ctab: Control = CountryTabScript.new()
	ctab.call("_ready")
	ctab.call("refresh", gs_aus, catalog)
	var fc_default: Dictionary = ctab.call("compute_live_forecast") as Dictionary
	TurnEngineScript.set_budget(gs_aus, 10, 15, 60, 15, 1.0)
	ctab.call("refresh", gs_aus, catalog)
	var fc_health_focus: Dictionary = ctab.call("compute_live_forecast") as Dictionary
	t.assert_true(float(fc_health_focus["delta_health"]) > float(fc_default["delta_health"]), "Previsão ao vivo na aba País deve elevar delta_health ao aumentar verba de Saúde")
	ctab.free()

	var hangar: Node3D = VehicleHangar3DScript.new()
	hangar.call("_ready")
	hangar.call("update_vehicle", "tank", {"chassis": "ch_heavy_cast", "engine": "eng_v12_diesel", "armor": "arm_era_reactive", "armament": "wpn_120mm_smoothbore"}, catalog, 2, true, false)
	hangar.call("update_vehicle", "aircraft", {"airframe": "af_swept_wing_jet", "engine": "aeng_afterburner_jet", "avionics": "aav_doppler_ew", "payload": "apay_ir_missiles"}, catalog, 2, true, false)
	hangar.call("update_vehicle", "ship", {"hull": "sh_stealth_trimaran", "propulsion": "sprop_hybrid_electric", "armor": "sarm_cyber_aegis", "weapons": "swpn_railgun_guided"}, catalog, 3, true, false)
	t.assert_true(hangar.get_node("Turntable/VehicleRoot").get_child_count() > 0, "VehicleHangar3D deve montar sub-malhas 3D modulares para Tanque, Avião e Navio")
	hangar.free()
