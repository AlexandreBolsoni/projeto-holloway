class_name TestFreeModeCore
extends RefCounted

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")
const FreeModeAIBrainScript = preload("res://core/free_mode/free_mode_ai_brain.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const FreeModeNationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const FreeModeEventSystemScript = preload("res://core/free_mode/free_mode_event_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const FreeModeEndingEngineScript = preload("res://core/free_mode/free_mode_ending_engine.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const FreeModeNationSelectScript = preload("res://scenes/ui/free_mode_nation_select.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")

const TEST_FREE_SAVE_PATH: String = "user://saves/test_free_mode_autosave.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	_cleanup_test_files()

	# =========================================================================
	# 1. 40 NAÇÕES INFLUENTES EM PAZ INICIAL (TENSÕES 5-25) + SAVE INDEPENDENTE
	# =========================================================================
	var st: RefCounted = FreeModeStateScript.create_new("bra", 202601)
	t.assert_eq(st.nations.size(), 40, "Modo Livre deve carregar exatamente 40 nações influentes")
	t.assert_eq(st.territories.size(), 40, "Modo Livre deve inicializar exatamente 40 territórios dinâmicos")
	t.assert_true(st.active_wars.is_empty(), "Modo Livre deve iniciar sem guerras ativas (paz inicial)")

	for req_id: String in ["bra", "usa", "chn", "rus", "fra", "deu", "gbr", "jpn", "sen", "esp", "egy", "sau", "irn", "isr", "irq", "pse", "kor", "prk", "ven", "bol", "ago", "kaz", "pak", "aus", "che"]:
		t.assert_true(st.nations.has(req_id), "Catálogo do Modo Livre deve incluir nação influente '%s'" % req_id)
		t.assert_eq(str((st.territories[req_id] as Dictionary).get("owner_id", "")), req_id, "Território '%s' deve iniciar sob posse natal" % req_id)

	var out_of_range_tensions: int = 0
	for k_v: Variant in st.bilateral_tension.keys():
		var tv: float = float(st.bilateral_tension[k_v])
		if tv < 5.0 or tv > 25.0:
			out_of_range_tensions += 1
	t.assert_eq(out_of_range_tensions, 0, "Todas as tensões bilaterais iniciais devem estar entre 5 e 25 (encontradas %d fora da faixa)" % out_of_range_tensions)
	t.assert_eq(st.bilateral_tension.size(), 40 * 39 / 2, "Matriz bilateral_tension deve cobrir todos os 780 pares entre as 40 nações")

	# Independent atomic save/load (zero touch on Story Mode autosave.json)
	var save_res: Dictionary = FreeModeStateScript.save_game(st, TEST_FREE_SAVE_PATH)
	t.assert_true(bool(save_res.get("ok", false)), "Save independente do Modo Livre deve gravar com sucesso")
	t.assert_true(TEST_FREE_SAVE_PATH != SaveManagerScript.DEFAULT_SAVE_PATH, "Save do Modo Livre deve ser estritamente separado do autosave do Modo História")
	var peek: Dictionary = FreeModeStateScript.peek_save_summary(TEST_FREE_SAVE_PATH)
	t.assert_true(bool(peek.get("exists", false)), "peek_save_summary deve detectar save independente do Modo Livre")
	t.assert_eq(str(peek.get("country_id", "")), "bra", "Resumo do save deve refletir país do jogador")
	var load_res: Dictionary = FreeModeStateScript.load_game(TEST_FREE_SAVE_PATH)
	t.assert_true(bool(load_res.get("ok", false)) and load_res.get("state", null) != null, "Load independente do Modo Livre deve restaurar FreeModeState")
	var loaded_st: RefCounted = load_res["state"] as RefCounted
	t.assert_eq(loaded_st.nations.size(), 40, "FreeModeState restaurado deve preservar todas as 40 nações")

	# =========================================================================
	# 2. UTILITY AI AUTÔNOMA (20 TURNOS SEM INTERVENÇÃO DO JOGADOR)
	# =========================================================================
	var sim_st: RefCounted = FreeModeStateScript.create_new("bra", 202699)
	var initial_ind_sum: float = 0.0
	for cid_v: Variant in sim_st.nations.keys():
		initial_ind_sum += float((sim_st.nations[cid_v] as Dictionary).get("industry", 0.0))
	var initial_sen_esp: float = sim_st.get_tension("sen", "esp")
	var total_wars_seen: int = 0
	var ai_proposals_received: int = 0

	for _step: int in range(20):
		var adv: Dictionary = FreeModeTurnEngineScript.advance_turn(sim_st, false)
		t.assert_true(bool(adv.get("ok", false)), "Avanço de turno do Modo Livre deve executar sem falhas")
		total_wars_seen += (adv.get("war_reports", []) as Array).size()
		ai_proposals_received = maxi(ai_proposals_received, sim_st.pending_ai_proposals.size())

	var final_ind_sum: float = 0.0
	for cid_v: Variant in sim_st.nations.keys():
		final_ind_sum += float((sim_st.nations[cid_v] as Dictionary).get("industry", 0.0))
	var tension_shifts: int = 0
	for k_v: Variant in sim_st.bilateral_tension.keys():
		var tv: float = float(sim_st.bilateral_tension[k_v])
		if tv > 26.0 or tv < 4.5:
			tension_shifts += 1

	t.assert_true(final_ind_sum > initial_ind_sum + 20.0, "Em 20 turnos sem intervenção, as 35 nações IA devem evoluir economia/indústria autonomamente")
	t.assert_true(sim_st.treaties.size() >= 2, "Em 20 turnos, a IA autônoma deve propor e assinar tratados (encontrados %d)" % sim_st.treaties.size())
	t.assert_true(ai_proposals_received >= 1, "Jogador deve receber propostas diplomáticas orgânicas da IA (recebidas %d)" % ai_proposals_received)
	t.assert_true(tension_shifts >= 5 or absf(sim_st.get_tension("sen", "esp") - initial_sen_esp) > 0.1, "Tensões bilaterais devem evoluir organicamente ao longo dos turnos")
	t.assert_true(sim_st.ai_decision_counts.size() >= 3, "Telemetria da Utility AI deve registrar decisões diversas entre os 7 tipos")

	# =========================================================================
	# 3. POSSE DINÂMICA (owner_id), CONTRA-INVASÃO E INVASÃO DO TERRITÓRIO NATAL
	# =========================================================================
	var war_st: RefCounted = FreeModeStateScript.create_new("bra", 202642)
	var bra_n: Dictionary = (war_st.nations["bra"] as Dictionary).duplicate(true)
	bra_n["divisions"] = 24
	bra_n["treasury"] = 400.0
	war_st.nations["bra"] = bra_n
	var sen_td: Dictionary = (war_st.territories["sen"] as Dictionary).duplicate(true)
	sen_td["garrison_divisions"] = 1
	war_st.territories["sen"] = sen_td

	# Player declares war on Senegal and conquers it -> owner_id becomes "bra"
	var decl_sen: Dictionary = TerritoryControlSystemScript.declare_territorial_war(war_st, "bra", "sen", false, 14)
	t.assert_true(bool(decl_sen.get("ok", false)), "Brasil deve conseguir declarar guerra territorial sobre Senegal sem tratado bloqueante")
	var rng_w: RefCounted = SeededRngScript.new(777)
	for _wt: int in range(6):
		TerritoryControlSystemScript.resolve_all_wars_turn(war_st, rng_w)
		if str((war_st.territories["sen"] as Dictionary).get("owner_id", "")) == "bra":
			break
	t.assert_eq(str((war_st.territories["sen"] as Dictionary).get("owner_id", "")), "bra", "Após vitória militar, owner_id de Senegal deve mudar para 'bra'")
	t.assert_eq(str((war_st.territories["sen"] as Dictionary).get("original_owner_id", "")), "sen", "original_owner_id de Senegal deve continuar preservado como 'sen'")

	# Counter-invasion: Spain or Morocco targets occupied Senegal (is_reclamation == true)!
	var esp_n: Dictionary = (war_st.nations["esp"] as Dictionary).duplicate(true)
	esp_n["divisions"] = 18
	war_st.nations["esp"] = esp_n
	var sen_after: Dictionary = (war_st.territories["sen"] as Dictionary).duplicate(true)
	sen_after["garrison_divisions"] = 0
	war_st.territories["sen"] = sen_after
	war_st.set_tension("esp", "bra", 80.0)
	var counter_res: Dictionary = TerritoryControlSystemScript.declare_territorial_war(war_st, "esp", "sen", false, 10)
	t.assert_true(bool(counter_res.get("ok", false)), "Terceira potência (Espanha) deve poder lançar contra-invasão sobre território conquistado pelo jogador (Senegal)")
	var counter_war: Dictionary = counter_res.get("war", {}) as Dictionary
	t.assert_true(bool(counter_war.get("is_reclamation", false)), "Guerra sobre território já ocupado deve marcar is_reclamation = true")

	# Direct Homeland Invasion: Player empties homeland garrison in "bra" -> hostile AI invades "bra"!
	var home_st: RefCounted = FreeModeStateScript.create_new("bra", 202655)
	var bra_td: Dictionary = (home_st.territories["bra"] as Dictionary).duplicate(true)
	bra_td["garrison_divisions"] = 0
	home_st.territories["bra"] = bra_td
	var arg_n: Dictionary = (home_st.nations["arg"] as Dictionary).duplicate(true)
	arg_n["divisions"] = 18
	arg_n["archetype"] = "opportunist"
	home_st.nations["arg"] = arg_n
	home_st.set_tension("arg", "bra", 84.0)
	var ai_home_res: Dictionary = FreeModeAIBrainScript.process_all_ai_turn(home_st, SeededRngScript.new(551))
	var homeland_attacked: bool = false
	for w_v: Variant in home_st.active_wars:
		var wd: Dictionary = w_v as Dictionary
		if str(wd.get("target_territory_id", "")) == "bra" and bool(wd.get("is_homeland_assault", false)):
			homeland_attacked = true
			break
	t.assert_true(homeland_attacked, "Com território natal desguarnecido e tensão alta, IA hostil deve lançar invasão direta ao território natal do jogador (wars=%d)" % int(ai_home_res.get("wars_started", 0)))

	# =========================================================================
	# 4. TRATADOS VINCULANTES (BLOQUEIO DE INVASÃO) + ROMPIMENTO (TRAIÇÃO)
	# =========================================================================
	var tr_st: RefCounted = FreeModeStateScript.create_new("bra", 202677)
	var sign_res: Dictionary = TreatySystemScript.sign_treaty(tr_st, "bra", "arg", TreatySystemScript.TYPE_TRADE_RESOURCES, true)
	t.assert_true(bool(sign_res.get("ok", false)), "Brasil e Argentina devem conseguir firmar Tratado Comercial & Recursos")
	t.assert_true(TreatySystemScript.has_active_treaty(tr_st, "bra", "arg", TreatySystemScript.TYPE_TRADE_RESOURCES), "Tratado ativo deve estar registrado entre Brasil e Argentina")

	# Invasion strictly BLOCKED while treaty holds
	var can_inv_before: Dictionary = TreatySystemScript.can_invade(tr_st, "bra", "arg")
	t.assert_false(bool(can_inv_before.get("allowed", true)), "TreatySystem.can_invade deve retornar allowed=false enquanto houver tratado ativo")
	var blocked_war: Dictionary = TerritoryControlSystemScript.declare_territorial_war(tr_st, "bra", "arg")
	t.assert_false(bool(blocked_war.get("ok", true)), "declare_territorial_war deve bloquear ataque contra parceiro de tratado")
	t.assert_true(bool(blocked_war.get("blocked_by_treaty", false)), "Resposta de bloqueio deve sinalizar blocked_by_treaty = true")

	# Treaty delivers resources & treasury on turn benefits
	var bra_tr_before: float = float((tr_st.nations["bra"] as Dictionary).get("treasury", 0.0))
	TreatySystemScript.process_turn_benefits(tr_st)
	var bra_tr_after: float = float((tr_st.nations["bra"] as Dictionary).get("treasury", 0.0))
	t.assert_true(bra_tr_after > bra_tr_before, "Tratado Comercial & Recursos deve entregar benefícios financeiros/recursos por turno")

	# Measure global treaty acceptance with third nation (Chile/France) BEFORE breaking treaty
	var acc_before_betrayal: float = TreatySystemScript.compute_acceptance_chance(tr_st, "bra", "fra", TreatySystemScript.TYPE_NON_AGGRESSION)
	var leg_before: float = float((tr_st.nations["bra"] as Dictionary).get("legitimacy", 70.0))

	# Break treaty (Traição) -> unlocks invasion, -30 Legitimacy, Pact Breaker mark, -40% acceptance!
	var brk_res: Dictionary = TreatySystemScript.break_treaty(tr_st, "bra", "arg")
	t.assert_true(bool(brk_res.get("ok", false)), "break_treaty deve romper o tratado formalmente")
	var can_inv_after: Dictionary = TreatySystemScript.can_invade(tr_st, "bra", "arg")
	t.assert_true(bool(can_inv_after.get("allowed", false)), "Após romper tratado, invasão deve ficar liberada")
	var leg_after: float = float((tr_st.nations["bra"] as Dictionary).get("legitimacy", 70.0))
	t.assert_true(leg_after <= leg_before - 29.5, "Romper tratado deve derrubar Legitimidade em -30 (antes=%.1f, depois=%.1f)" % [leg_before, leg_after])
	t.assert_eq(int((tr_st.nations["bra"] as Dictionary).get("pact_breaker_count", 0)), 1, "Traição deve aplicar marca 'Quebrador de Pactos' (pact_breaker_count=1)")
	var acc_after_betrayal: float = TreatySystemScript.compute_acceptance_chance(tr_st, "bra", "fra", TreatySystemScript.TYPE_NON_AGGRESSION)
	t.assert_true(acc_after_betrayal <= acc_before_betrayal - 0.30, "Marca de Quebrador de Pactos deve derrubar aceitação global de tratados (antes=%.2f, depois=%.2f)" % [acc_before_betrayal, acc_after_betrayal])

	# =========================================================================
	# 5. ENGENHARIA DE INTRIGA: SENEGAL <-> ESPANHA (INSTIGAÇÃO + EXPOSIÇÃO)
	# =========================================================================
	var int_st: RefCounted = FreeModeStateScript.create_new("bra", 202688)
	var bra_rich: Dictionary = (int_st.nations["bra"] as Dictionary).duplicate(true)
	bra_rich["treasury"] = 300.0
	int_st.nations["bra"] = bra_rich
	var t0_se: float = int_st.get_tension("sen", "esp")

	var w1: Dictionary = IntrigueSystemScript.execute_operation(int_st, "bra", "sen", "esp", "diplomatic_whisper", "force_clean")
	t.assert_true(bool(w1.get("ok", false)), "Sussurro Diplomático entre Senegal e Espanha deve executar com sucesso")
	t.assert_true(int_st.get_tension("sen", "esp") >= t0_se + 15.0, "Sussurro Diplomático deve elevar tensão Senegal <-> Espanha em +16")

	var ff1: Dictionary = IntrigueSystemScript.execute_operation(int_st, "bra", "sen", "esp", "false_flag", "force_clean")
	t.assert_true(bool(ff1.get("ok", false)), "1ª Bandeira Falsa (limpa) Senegal <-> Espanha deve executar com sucesso")
	var ff2: Dictionary = IntrigueSystemScript.execute_operation(int_st, "bra", "sen", "esp", "false_flag", "force_clean")
	t.assert_true(bool(ff2.get("ok", false)), "2ª Bandeira Falsa (limpa) Senegal <-> Espanha deve executar com sucesso")
	t.assert_true(int_st.get_tension("sen", "esp") >= 78.0, "Tensão Senegal <-> Espanha deve ultrapassar 78 após operações de bastidores (atual=%.1f)" % int_st.get_tension("sen", "esp"))
	t.assert_true(bool(ff2.get("war_ignited", false)) or TerritoryControlSystemScript.has_active_war_for_territory(int_st, "esp") or TerritoryControlSystemScript.has_active_war_for_territory(int_st, "sen"), "Tensão >= 78 deve estourar guerra local entre Senegal e Espanha")

	# Exposed False Flag -> A & B make IMMEDIATE PEACE and declare JOINT RETALIATION WAR on player!
	var exp_st: RefCounted = FreeModeStateScript.create_new("bra", 202689)
	var bra_e: Dictionary = (exp_st.nations["bra"] as Dictionary).duplicate(true)
	bra_e["treasury"] = 200.0
	exp_st.nations["bra"] = bra_e
	exp_st.set_tension("sen", "esp", 70.0)
	var ff_exp: Dictionary = IntrigueSystemScript.execute_operation(exp_st, "bra", "sen", "esp", "false_flag", "force_exposed")
	t.assert_true(bool(ff_exp.get("exposed", false)), "Operação forçada como descoberta deve retornar exposed=true")
	t.assert_true(bool(ff_exp.get("joint_reaction", false)), "Bandeira Falsa descoberta deve disparar reação conjunta de Senegal e Espanha")
	t.assert_true(exp_st.get_tension("sen", "esp") <= 20.0, "Ao desmascarar o manipulador, Senegal e Espanha devem selar paz imediata entre si (tensão=%.1f)" % exp_st.get_tension("sen", "esp"))
	t.assert_true(exp_st.get_tension("sen", "bra") >= 85.0 and exp_st.get_tension("esp", "bra") >= 85.0, "Senegal e Espanha devem voltar hostilidade máxima contra o jogador manipulador")

	# =========================================================================
	# 6. MAPA NATURAL EARTH 36 NAÇÕES (128 KB HITGRID) + AUDITORIA DE UI 9:16
	# =========================================================================
	t.assert_true(FileAccess.file_exists("res://assets/map/free_mode_id_map.png"), "Mapa free_mode_id_map.png deve existir")
	t.assert_true(FileAccess.file_exists("res://assets/map/free_mode_hitgrid.bin"), "Grade free_mode_hitgrid.bin deve existir")
	var hg_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/map/free_mode_hitgrid.bin")
	t.assert_eq(hg_bytes.size(), 512 * 256, "free_mode_hitgrid.bin deve ocupar exatamente 128 KB (512x256 bytes)")

	var host: Control = Control.new()
	host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(host)

	# TitleScreen has MODO LIVRE button and fits 9:16 cleanly
	var ts: Control = TitleScreenScript.new()
	ts.size = Vector2(1080.0, 1920.0)
	host.add_child(ts)
	ts.call("refresh_save_state", {"exists": true, "country_id": "bra", "country_name": "Brasil", "era": 1, "turn": 3, "max_turns": 32, "date_label": "1938 T3", "cliffhanger_hook": "Frente aberta."}, null)
	await tree.process_frame
	var fm_btn: Button = ts.find_child("FreeModeButton", true, false) as Button
	t.assert_true(fm_btn != null, "TitleScreen deve expor o botão MODO LIVRE (FreeModeButton)")
	t.assert_eq(_count_small_fonts(ts, 22), 0, "TitleScreen com botão MODO LIVRE deve manter todas as fontes >= 22 px")

	# FreeModeNationSelect (36 nations, SCROLL_MODE_SHOW_NEVER, fonts >= 22 px)
	var fm_sel: Control = FreeModeNationSelectScript.new()
	fm_sel.size = Vector2(1080.0, 1920.0)
	host.add_child(fm_sel)
	fm_sel.call("open_selector", null)
	await tree.process_frame
	t.assert_eq(_count_small_fonts(fm_sel, 22), 0, "FreeModeNationSelect deve manter todas as fontes >= 22 px")
	t.assert_eq(_count_visible_scrollbars(fm_sel), 0, "FreeModeNationSelect não deve exibir barra de rolagem lateral")

	# FreeModeShell (map picking, exact 2048x1024 map scale, Story-Mode parity tabs, Propostas without "IA", Bastidores & '?')
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()
	var fm_shell: Control = FreeModeShellScript.new()
	fm_shell.size = Vector2(1080.0, 1920.0)
	host.add_child(fm_shell)
	fm_shell.call("enter_free_mode", tr_st, null, catalog)
	await tree.process_frame

	# Guard against the size_limit=2048 0.5x shrink bug (Egypt->Canada & black bar!)
	var msprite: Sprite2D = fm_shell._map_sprite
	t.assert_true(msprite != null and msprite.texture != null, "FreeModeShell deve carregar sprite cartográfico")
	if msprite != null and msprite.texture != null:
		var drawn_w: float = float(msprite.texture.get_width()) * msprite.scale.x
		var drawn_h: float = float(msprite.texture.get_height()) * msprite.scale.y
		t.assert_true(absf(drawn_w - 2048.0) < 1.0 and absf(drawn_h - 1024.0) < 1.0, "Mapa do Modo Livre deve renderizar exatamente em 2048x1024 (obtido %.0fx%.0f)" % [drawn_w, drawn_h])
	t.assert_true(fm_shell.find_child("FreeOceanBackdrop", true, false) != null, "FreeModeShell deve incluir OceanBackdrop atrás do mapa (zero borda preta)")

	# Verify pixel picking using anchors from free_mode_anchors.json (including Egypt, Saudi Arabia, Iraq, Palestine/Gaza, North Korea!)
	var anc_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/free_mode_anchors.json"))
	t.assert_true(typeof(anc_raw) == TYPE_DICTIONARY, "free_mode_anchors.json deve ser um Dictionary válido")
	var anc_d: Dictionary = ((anc_raw as Dictionary).get("countries", {}) as Dictionary)
	for pick_cid: String in ["bra", "sen", "esp", "egy", "sau", "irq", "pse", "prk", "kor", "chn", "jpn"]:
		var px_info: Dictionary = (anc_d.get(pick_cid, {}) as Dictionary).get("pixel", {}) as Dictionary
		var picked: String = str(fm_shell.call("pick_territory_at_pixel", Vector2(float(px_info.get("x", 0.0)), float(px_info.get("y", 0.0)))))
		t.assert_eq(picked, pick_cid, "Hitgrid 128 KB do Modo Livre deve identificar '%s' com precisão" % pick_cid)

	# Verify Story-Mode parity UI labels & buttons
	var saved_props: Array = tr_st.pending_ai_proposals.duplicate(true)
	tr_st.pending_ai_proposals = [{"id": "prop_test", "proposer_id": "arg", "proposer_name": "Argentina", "type": "trade_resources", "label": "Acordo", "duration_turns": 16, "reason": ""}]
	fm_shell.call("refresh_all")
	var prop_btn: Button = fm_shell.find_child("FreeModeProposalsBtn", true, false) as Button
	t.assert_true(prop_btn != null and prop_btn.text == "Ver propostas", "Com propostas esperando, a gaveta deve oferecer 'Ver propostas'")
	if prop_btn != null:
		prop_btn.pressed.emit()
	t.assert_true(fm_shell._proposals_modal.visible and fm_shell.find_child("AcceptProposal_prop_test", true, false) != null and fm_shell.find_child("RefuseProposal_prop_test", true, false) != null, "A tela de propostas deve mostrar quem propõe e deixar aceitar ou recusar")
	t.assert_true(_all_texts(fm_shell._proposals_modal).find("Argentina") != -1, "A proposta deve dizer de qual país veio")
	fm_shell.call("handle_back_request")
	t.assert_false(fm_shell._proposals_modal.visible, "Voltar fecha as propostas")
	tr_st.pending_ai_proposals = saved_props
	fm_shell.call("refresh_all")
	var intr_btn: Button = fm_shell.find_child("FreeModeIntrigueBtn", true, false) as Button
	t.assert_true(intr_btn != null and intr_btn.text == "Bastidores", "A gaveta deve levar aos Bastidores")
	t.assert_true(fm_shell.find_child("PauseToggleButton", true, false) != null and fm_shell.find_child("TimeSpeedButton", true, false) != null, "Modo Livre deve ter o botão do tempo com a bolha de velocidade")
	for tab_k: String in ["map", "cabinet", "country", "workshop"]:
		t.assert_true(fm_shell.find_child("FreeNavTab_%s" % tab_k, true, false) != null, "BottomNav do Modo Livre deve conter aba '%s'" % tab_k)

	# Verify FreeModeNationalOps (Cabinet, Budget, Oil Industry, Market & Workshop production!)
	FreeModeNationalOpsScript.ensure_starter_parts_unlocked(tr_st, catalog)
	var oil_r: Dictionary = FreeModeNationalOpsScript.invest_oil_industry(tr_st)
	t.assert_true(bool(oil_r.get("ok", false)) and tr_st.oil_industry_level == 1, "Indústria Petrolífera Nacional deve evoluir no Modo Livre")
	var mkt_r: Dictionary = FreeModeNationalOpsScript.buy_market_lot(tr_st, "oil")
	t.assert_true(bool(mkt_r.get("ok", false)), "Mercado Global deve entregar lote de petróleo no Modo Livre")
	var tk_parts: Dictionary = {}
	for sk: String in ["chassis", "engine", "armor", "armament"]:
		for p_v: Variant in catalog.all_parts:
			var pd: Dictionary = p_v as Dictionary
			if str(pd.get("vehicle_type", "")) == "tank" and str(pd.get("slot", "")) == sk and float(pd.get("research_cost", 1.0)) <= 0.0:
				tk_parts[sk] = str(pd["id"])
				break
	var bp_r: Dictionary = FreeModeNationalOpsScript.create_and_produce_blueprint(tr_st, catalog, "tank", "Blindado Teste", tk_parts)
	t.assert_true(bool(bp_r.get("ok", false)) and tr_st.production_queue.size() == 1, "Oficina Modular deve aprovar projeto válido e iniciar produção no Modo Livre (msg=%s)" % str(bp_r.get("message", "")))

	# Verify Story-Mode Parity Components inside FreeModeShell (3D Hangar WorkshopTab, CabinetTab, ForceSidebar, ForceInspector, TurnReportModal & Living 3D Routes!)
	t.assert_true(fm_shell.find_child("VehicleHangar3D", true, false) != null, "Oficina do Modo Livre deve conter o Hangar 3D real (Tanques/Aviões/Navios 360°)")
	t.assert_true(fm_shell.find_child("FreeModeCabinetTab", true, false) != null, "Modo Livre deve usar CabinetTab real do jogo base")
	t.assert_true(fm_shell.find_child("FreeModeForceInspector", true, false) != null, "Modo Livre deve integrar ForceInspectorDrawer completo")
	t.assert_true(fm_shell.find_child("FreeModeTurnReportModal", true, false) != null, "Modo Livre deve exibir TurnReportModal ao avançar turno")
	for f_btn_k: String in ["tank", "aircraft", "helicopter", "ship", "troops", "intel"]:
		t.assert_true(fm_shell.find_child("FreeForceSidebarBtn_%s" % f_btn_k, true, false) != null, "Barra lateral direita do Modo Livre deve ter botão '%s'" % f_btn_k)

	# Verify 3D Living Map (Trade/Civil routes, Diplomatic flight, War routes, Ocean routing & Patrol troops)
	var living_3d: Node3D = fm_shell.find_child("FreeModeLivingMap3D", true, false) as Node3D
	t.assert_true(living_3d != null, "FreeModeShell deve montar camada FreeModeLivingMap3D")
	if living_3d != null:
		living_3d.call("spawn_diplomatic_flight", "bra", "esp")
		var rc: Dictionary = living_3d.call("get_route_counts") as Dictionary
		t.assert_true(int(rc.get("trade_and_civil", 0)) >= 4, "Mapa Vivo 3D deve gerar rotas mercantes e de passageiros (encontradas %d)" % int(rc.get("trade_and_civil", 0)))
		t.assert_true(int(rc.get("diplomatic", 0)) >= 1, "Mapa Vivo 3D deve animar voo diplomático ao fechar acordo")
		t.assert_true(int(rc.get("troops", 0)) >= 1, "Mapa Vivo 3D deve exibir tropas/guarnições nos territórios defendidos")
		var bra_jpn_sea: Array = living_3d.call("build_ocean_route_3d", "bra", "jpn") as Array
		var ocean_mask_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://assets/map/free_mode_ocean_mask.bin")
		t.assert_eq(ocean_mask_bytes.size(), 256 * 128, "Máscara Terra/Mar free_mode_ocean_mask.bin deve possuir 32.768 bytes (256x128)")
		t.assert_true(bool(living_3d.call("does_route_wrap_pacific", bra_jpn_sea)), "Rota marítima Brasil -> Japão deve contornar o Sul/Pacífico com wrap-around ±180° sem cortar a Indonésia")
		for sea_pair_v: Variant in [["bra", "jpn"], ["bra", "bra_ne"], ["bra", "esp"], ["chn", "jpn"], ["usa", "jpn"], ["egy", "sau"], ["aus", "jpn"]]:
			var sp_arr: Array = sea_pair_v as Array
			var r_pts: Array = living_3d.call("build_ocean_route_3d", str(sp_arr[0]), str(sp_arr[1])) as Array
			t.assert_true(r_pts.size() >= 2 and bool(living_3d.call("is_route_strictly_ocean", r_pts)), "Rota marítima %s -> %s deve navegar 100%% em água (zero células de terra!)" % [str(sp_arr[0]), str(sp_arr[1])])

	# Todo número do jogo tem um lugar com nome: caixa, legitimidade, temor, recursos, pesquisa e territórios.
	fm_shell.call("_select_tab", "country")
	var country_txt: String = _all_texts(fm_shell._country_tab_panel)
	for word: String in ["por turno", "de legitimidade", "Temor", "Aprovação", "Indústria", "Pesquisa", "Saúde", "territórios", "Orçamento"]:
		t.assert_true(country_txt.find(word) != -1, "A tela do País deve mostrar '%s'" % word)
	for sub: Array in [["treasury", ["em caixa", "pontos de pesquisa"]], ["resources", ["Petróleo", "Minério", "Alimentos", "Refinarias"]], ["treaties", ["Tratados"]], ["news", ["No mundo"]]]:
		fm_shell._country_tab_panel.call("open_page", str(sub[0]))
		var sub_txt: String = _all_texts(fm_shell._country_tab_panel)
		for w2: String in sub[1]:
			t.assert_true(sub_txt.find(w2) != -1, "A página '%s' do País deve mostrar '%s'" % [sub[0], w2])
		t.assert_eq(str(fm_shell.call("handle_back_request")), "nav_back", "Voltar na página '%s' leva ao começo do País" % sub[0])
	fm_shell.call("open_commander_glossary", "free_country")
	var help_txt: String = _all_texts(fm_shell._help_sheet)
	t.assert_true(fm_shell._help_sheet.visible and help_txt.find("Legitimidade") != -1 and help_txt.find("Temor") != -1, "A ajuda do País deve explicar legitimidade e temor")
	fm_shell.call("handle_back_request")

	# As propostas têm limite e prazo: nunca se acumulam na mesa do jogador.
	var pr_st: RefCounted = FreeModeStateScript.create_new("bra", 202688)
	var most_props: int = 0
	for _pt: int in range(10):
		FreeModeTurnEngineScript.advance_turn(pr_st, false)
		pr_st.pending_free_event = null
		most_props = maxi(most_props, pr_st.pending_ai_proposals.size())
		for pr_v: Variant in pr_st.pending_ai_proposals:
			t.assert_true(pr_st.turn - int((pr_v as Dictionary)["created_turn"]) <= TreatySystemScript.PROPOSAL_LIFETIME_TURNS, "Proposta sem resposta deve sair da mesa no prazo")
	t.assert_true(most_props >= 1 and most_props <= TreatySystemScript.MAX_PENDING_PROPOSALS, "Propostas esperando resposta devem ficar entre 1 e %d (obtido %d)" % [TreatySystemScript.MAX_PENDING_PROPOSALS, most_props])

	# A previsão de recursos mostrada é a mesma conta que o turno aplica.
	var flow_st: RefCounted = FreeModeStateScript.create_new("bra", 202699)
	flow_st.nations["bra"]["stockpile"] = {"ore": 100.0, "oil": 100.0, "food": 100.0}
	var flow: Dictionary = FreeModeNationalOpsScript.compute_resource_change(flow_st, "bra")
	FreeModeTurnEngineScript.advance_turn(flow_st, false)
	var after_stock: Dictionary = (flow_st.nations["bra"] as Dictionary).get("stockpile", {}) as Dictionary
	t.assert_true(absf(float(after_stock["food"]) - 100.0 - float(flow["food"])) < 0.2, "A mudança de alimentos prevista (%.1f) deve bater com o turno (%.1f)" % [float(flow["food"]), float(after_stock["food"]) - 100.0])

	# LIVE TAB-SWITCHING & MODAL STRESS TEST (Prevents ANY crash in Gabinete, País, Oficina 3D, ForceInspector & TurnReport!)
	fm_shell.call("_select_tab", "cabinet")
	await tree.process_frame
	t.assert_true(fm_shell._cabinet_tab.visible, "Aba GABINETE no Modo Livre deve abrir sem travamentos ou erros")
	fm_shell.call("_select_tab", "country")
	await tree.process_frame
	t.assert_true(fm_shell._country_tab_panel.visible, "Aba PAÍS no Modo Livre deve abrir sem travamentos ou erros")
	fm_shell.call("_select_tab", "workshop")
	await tree.process_frame
	t.assert_true(fm_shell._workshop_tab.visible, "Aba OFICINA 3D no Modo Livre deve abrir sem crash ou travamento")
	fm_shell.call("_select_tab", "map")
	await tree.process_frame
	for fcat: String in ["tank", "aircraft", "ship", "troops"]:
		fm_shell._force_inspector_drawer.call("open_for_category", fcat, tr_st, catalog, null)
		await tree.process_frame
		t.assert_true(fm_shell._force_inspector_drawer.visible, "ForceInspectorDrawer deve abrir categoria '%s' sem erros" % fcat)
		fm_shell._force_inspector_drawer.call("close_drawer")

	# Verify Fiscal-Safe Auto-Recruit (recruits when rich, blocks when low treasury!)
	var ar_st: RefCounted = FreeModeStateScript.create_new("bra", 202633)
	ProductionPlannerScript.set_auto_recruit_config(ar_st, true, 16, 40.0)
	var pn_rich: Dictionary = (ar_st.nations["bra"] as Dictionary).duplicate(true)
	pn_rich["treasury"] = 250.0
	ar_st.nations["bra"] = pn_rich
	var div_before_rich: int = int((ar_st.nations["bra"] as Dictionary).get("divisions", 0))
	var ar_ok: Array = FreeModeNationalOpsScript.process_auto_recruit_safe(ar_st)
	t.assert_true(not ar_ok.is_empty() and int((ar_st.nations["bra"] as Dictionary).get("divisions", 0)) == div_before_rich + 1, "Auto-recrutamento deve recrutar +1 divisão quando caixa e saldo estão seguros")

	var pn_poor: Dictionary = (ar_st.nations["bra"] as Dictionary).duplicate(true)
	pn_poor["treasury"] = 35.0
	ar_st.nations["bra"] = pn_poor
	var div_before_poor: int = int((ar_st.nations["bra"] as Dictionary).get("divisions", 0))
	var ar_blocked: Array = FreeModeNationalOpsScript.process_auto_recruit_safe(ar_st)
	t.assert_true(ar_blocked.is_empty() and int((ar_st.nations["bra"] as Dictionary).get("divisions", 0)) == div_before_poor, "Auto-recrutamento NUNCA pode recrutar se derrubar o caixa abaixo da reserva monetária segura")

	# Verify Contemporary Free Mode Random Events (2026+, zero WW2 anachronisms) + Turn Report
	var ev_cat: Array = FreeModeEventSystemScript.load_events_catalog()
	t.assert_true(ev_cat.size() >= 10, "Modo Livre deve possuir catálogo dedicado de eventos contemporâneos (%d encontrados)" % ev_cat.size())
	var trig_ev: Dictionary = FreeModeEventSystemScript.try_trigger_event(ar_st, SeededRngScript.new(123), true)
	t.assert_true(not trig_ev.is_empty(), "FreeModeEventSystem deve sortear evento contemporâneo")
	var first_ch_id: String = str(((trig_ev.get("choices", []) as Array)[0] as Dictionary).get("id", ""))
	var res_ev: Dictionary = FreeModeEventSystemScript.resolve_event(ar_st, first_ch_id)
	t.assert_true(bool(res_ev.get("ok", false)) and ar_st.pending_free_event == null, "Escolha de evento contemporâneo deve resolver e limpar pending_free_event")
	var adv_rep: Dictionary = FreeModeTurnEngineScript.advance_turn(ar_st, false)
	t.assert_true(typeof(adv_rep.get("report", null)) == TYPE_DICTIONARY, "advance_turn do Modo Livre deve retornar report completo para o TurnReportModal")

	# Verify locked war button on treaty-protected target
	TreatySystemScript.sign_treaty(tr_st, "bra", "esp", TreatySystemScript.TYPE_NON_AGGRESSION, true)
	fm_shell.selected_territory_id = "esp"
	fm_shell.call("refresh_all")
	await tree.process_frame
	var locked_war_btn: Button = fm_shell.find_child("FreeWarLockedBtn", true, false) as Button
	t.assert_true(locked_war_btn != null and locked_war_btn.disabled, "Botão de Guerra deve aparecer travado (disabled) quando houver tratado ativo")
	var break_btn: Button = fm_shell.find_child("FreeBreakTreatyBtn", true, false) as Button
	t.assert_true(break_btn != null, "Quando houver tratado ativo, gaveta deve expor botão explícito ROMPER TRATADO")

	# =========================================================================
	# 9. PLANO v13: ZERO PLACEHOLDERS "{...}" EM DEBATES 2026, 24 STORYLETS & 8 FINAIS + APK FILTER
	# =========================================================================
	var ep_cfg: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	t.assert_true(ep_cfg.find("*.bin") != -1 and ep_cfg.find("*.json") != -1, "export_presets.cfg deve incluir *.json e *.bin para empacotar máscaras/hitgrids no APK")

	var fm_debs_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/free_mode_debates.json"))
	t.assert_true(typeof(fm_debs_raw) == TYPE_DICTIONARY, "data/free_mode_debates.json deve existir e ser JSON válido")
	var fm_debs_arr: Array = (fm_debs_raw as Dictionary).get("debates", []) as Array
	t.assert_eq(fm_debs_arr.size(), 10, "Modo Livre 2026 deve possuir 10 debates contemporâneos (2 por pilar)")
	var raw_deb_leaks: int = 0
	for test_cid: String in ["bra", "sau", "jpn", "sen", "bol", "ukr"]:
		var d_st: RefCounted = FreeModeStateScript.create_new(test_cid, 202644)
		var d_ctx: Dictionary = FreeModeStoryEngineScript.build_context_variables(d_st)
		var d_toks: Dictionary = d_ctx["tokens"] as Dictionary
		for deb_v: Variant in fm_debs_arr:
			var dd: Dictionary = deb_v as Dictionary
			for field_k: String in ["title", "prompt", "tutorial_hint"]:
				var res_s: String = FreeModeStoryEngineScript.resolve_text(str(dd.get(field_k, "")), d_toks)
				if FreeModeStoryEngineScript.has_raw_placeholder(res_s):
					raw_deb_leaks += 1
			for ch_v: Variant in (dd.get("choices", []) as Array):
				var ch_d: Dictionary = ch_v as Dictionary
				for ck: String in ["label", "description"]:
					if FreeModeStoryEngineScript.has_raw_placeholder(FreeModeStoryEngineScript.resolve_text(str(ch_d.get(ck, "")), d_toks)):
						raw_deb_leaks += 1
	t.assert_eq(raw_deb_leaks, 0, "ZERO variáveis cruas '{...}' permitidas nos 10 debates contemporâneos 2026")

	var story_cat: Array = FreeModeStoryEngineScript.load_storylets_catalog()
	t.assert_eq(story_cat.size(), 24, "data/free_mode_storylets.json deve conter 24 arcos regionais/situacionais 2026+")
	var raw_story_leaks: int = 0
	for test_cid2: String in ["bra", "usa", "deu", "egy", "sau", "jpn", "bol", "sen"]:
		var s_st: RefCounted = FreeModeStateScript.create_new(test_cid2, 202655)
		for st_v: Variant in story_cat:
			var mat: Dictionary = FreeModeStoryEngineScript.materialize_storylet_for_state(st_v as Dictionary, s_st)
			if FreeModeStoryEngineScript.has_raw_placeholder(str(mat.get("title", ""))) or FreeModeStoryEngineScript.has_raw_placeholder(str(mat.get("body", ""))):
				raw_story_leaks += 1
			for ch_v2: Variant in (mat.get("choices", []) as Array):
				var ch_d2: Dictionary = ch_v2 as Dictionary
				if FreeModeStoryEngineScript.has_raw_placeholder(str(ch_d2.get("label", ""))) or FreeModeStoryEngineScript.has_raw_placeholder(str(ch_d2.get("story_tag", ""))):
					raw_story_leaks += 1
	t.assert_eq(raw_story_leaks, 0, "ZERO variáveis cruas '{...}' permitidas em qualquer dos 24 storylets (mesmo sem tratados, ocupações ou projetos 3D)")

	# Trigger & resolve a live storylet -> registers story_tag!
	var live_st: RefCounted = FreeModeStateScript.create_new("bra", 202677)
	live_st.turn = 5
	var trig_st: Dictionary = FreeModeStoryEngineScript.try_trigger_storylet(live_st, SeededRngScript.new(77), true)
	t.assert_true(not trig_st.is_empty() and bool(trig_st.get("is_storylet", false)), "FreeModeStoryEngine deve sortear e materializar arco narrativo 2026+")
	var st_ch0: String = str(((trig_st.get("choices", []) as Array)[0] as Dictionary).get("id", ""))
	var st_res: Dictionary = FreeModeStoryEngineScript.resolve_storylet_choice(live_st, st_ch0)
	t.assert_true(bool(st_res.get("ok", false)) and not live_st.story_tags.is_empty(), "Resolver arco narrativo deve gravar story_tag para o epílogo final")

	# Verify ALL 8 Dynamic Parametric Endings + zero raw "{...}" + sandbox continuation modal!
	var raw_end_leaks: int = 0
	for eid: String in FreeModeEndingEngineScript.ENDING_IDS:
		var er: Dictionary = FreeModeEndingEngineScript.build_ending_record(live_st, eid)
		for fk: String in ["title", "subtitle", "narrative", "lesson"]:
			var fv: String = str(er.get(fk, ""))
			if fv.is_empty() or FreeModeStoryEngineScript.has_raw_placeholder(fv):
				raw_end_leaks += 1
		for hl_v: Variant in (er.get("highlights", []) as Array):
			if FreeModeStoryEngineScript.has_raw_placeholder(str(hl_v)):
				raw_end_leaks += 1
	t.assert_eq(FreeModeEndingEngineScript.ENDING_IDS.size(), 8, "FreeModeEndingEngine deve definir exatamente 8 finais dinâmicos")
	t.assert_eq(raw_end_leaks, 0, "ZERO variáveis cruas '{...}' permitidas em qualquer dos 8 finais dinâmicos")

	# Verify FreeModeEndingModal renders with 'Continuar jogando' and clears pending_ending cleanly
	var sample_end: Dictionary = FreeModeEndingEngineScript.build_ending_record(tr_st, "fm_ending_decade_2036")
	t.assert_true(bool(sample_end.get("can_continue_sandbox", false)), "Marcos de vitória/legado devem permitir continuar jogando livremente")
	tr_st.pending_ending = sample_end
	fm_shell.call("_present_pending_free_event_if_any")
	await tree.process_frame
	var end_modal: Control = fm_shell.find_child("FreeModeEndingModal", true, false) as Control
	var cont_sandbox_btn: Button = fm_shell.find_child("FreeEndingContinueSandboxBtn", true, false) as Button
	t.assert_true(end_modal != null and end_modal.visible and cont_sandbox_btn != null, "FreeModeShell deve exibir FreeModeEndingModal com o botão de continuar jogando")
	if cont_sandbox_btn != null:
		cont_sandbox_btn.pressed.emit()
		await tree.process_frame
		t.assert_true(not end_modal.visible and tr_st.pending_ending == null, "O botão de continuar deve fechar epílogo e prosseguir no sandbox")

	t.assert_eq(_count_small_fonts(fm_shell, 22), 0, "FreeModeShell deve manter todas as fontes >= 22 px")
	t.assert_eq(_count_visible_scrollbars(fm_shell), 0, "FreeModeShell não deve exibir barra de rolagem lateral")

	host.queue_free()
	await tree.process_frame
	_cleanup_test_files()


static func _all_texts(node: Node) -> String:
	var acc: String = ""
	if node is Label:
		acc += (node as Label).text + "\n"
	elif node is Button:
		acc += (node as Button).text + "\n"
	for ch: Node in node.get_children():
		acc += _all_texts(ch)
	return acc


static func _count_small_fonts(node: Node, min_px: int) -> int:
	var bad: int = 0
	if node is Control:
		var ctrl: Control = node as Control
		if ctrl.visible and (ctrl is Label or ctrl is Button):
			var fs: int = ctrl.get_theme_font_size("font_size")
			if fs > 0 and fs < min_px:
				bad += 1
	for ch: Node in node.get_children():
		bad += _count_small_fonts(ch, min_px)
	return bad


static func _count_visible_scrollbars(node: Node) -> int:
	var bad: int = 0
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		if sc.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_SHOW_NEVER:
			bad += 1
	for ch: Node in node.get_children():
		bad += _count_visible_scrollbars(ch)
	return bad


static func _cleanup_test_files() -> void:
	for p: String in [TEST_FREE_SAVE_PATH, TEST_FREE_SAVE_PATH + ".bak", TEST_FREE_SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
