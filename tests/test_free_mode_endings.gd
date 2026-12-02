class_name TestFreeModeEndings
extends RefCounted

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const ImperialOverstretchSystemScript = preload("res://core/free_mode/imperial_overstretch_system.gd")
const FreeModeTwistsSystemScript = preload("res://core/free_mode/free_mode_twists_system.gd")
const FreeModeEndingsScript = preload("res://core/free_mode/free_mode_endings.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const LegacyHallModalScript = preload("res://scenes/ui/legacy_hall_modal.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const TEST_LEGACY_PATH: String = "user://test_free_mode_legacy_profile.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	LegacyProfileManagerScript.delete_profile(TEST_LEGACY_PATH)

	# =========================================================================
	# 1. SOBRECARGA IMPERIAL + ALERTA 2T + REBELIÕES EM DOMINÓ + COALIZÃO GLOBAL
	# =========================================================================
	var ov_st: RefCounted = FreeModeStateScript.create_new("bra", 202690)
	var ov_rng: RefCounted = SeededRngScript.new(202690)
	var occ_targets: Array[String] = ["arg", "col", "bol", "ven", "mex", "esp"]
	for tid: String in occ_targets:
		var td: Dictionary = (ov_st.territories[tid] as Dictionary).duplicate(true)
		td["owner_id"] = "bra"
		td["garrison_divisions"] = 1
		td["unrest"] = 70.0
		ov_st.territories[tid] = td
	var bra_n: Dictionary = (ov_st.nations["bra"] as Dictionary).duplicate(true)
	bra_n["legitimacy"] = 42.0
	bra_n["fear"] = 62.0
	ov_st.nations["bra"] = bra_n

	# Turn 1: 2-turn early warning (NO immediate coalition or rebellion yet!)
	var r1: Dictionary = ImperialOverstretchSystemScript.process_overstretch_turn(ov_st, ov_rng)
	t.assert_true(float(r1.get("overstretch_index", 0.0)) >= 55.0, "Sobrecarga Imperial deve ultrapassar 55/100 ao ocupar 6 territórios com baixa legitimidade")
	t.assert_eq(ov_st.overstretch_warning_turns, 2, "Sobrecarga Imperial deve emitir aviso com 2 turnos de antecedência")
	t.assert_eq(ov_st.coalition_warning_turns, 2, "Coalizão Global deve emitir aviso com 2 turnos de antecedência")
	t.assert_true(ov_st.active_coalition_ids.is_empty(), "Coalizão Global não pode atacar antes de esgotar o aviso prévio de 2 turnos")

	# Turn 2: 1-turn imminent warning
	ImperialOverstretchSystemScript.process_overstretch_turn(ov_st, ov_rng)
	t.assert_eq(ov_st.overstretch_warning_turns, 1, "Sobrecarga Imperial deve contar regressivamente para 1 turno antes da punição")
	t.assert_eq(ov_st.coalition_warning_turns, 1, "Coalizão Global deve contar regressivamente para 1 turno antes da ofensiva")

	# Turn 3: Coordinated Coalition forms & domino rebellions liberate under-garrisoned provinces!
	var r3: Dictionary = ImperialOverstretchSystemScript.process_overstretch_turn(ov_st, ov_rng)
	t.assert_true(bool(r3.get("coalition_formed", false)) and ov_st.active_coalition_ids.size() >= 2, "Coalizão Global de Contenção deve se formar após o aviso de 2 turnos")
	t.assert_true((r3.get("rebellions", []) as Array).size() >= 1, "Rebeliões coordenadas devem libertar territórios ocupados mal guarnecidos em efeito dominó")
	t.assert_true(ov_st.get_owned_territories("bra").size() < 7, "Efeito dominó deve reduzir o número de territórios sob posse do jogador")

	# =========================================================================
	# 2. 10 GRANDES REVIRAVOLTAS (data/free_mode_twists.json) — DISPARO & ZERO "{...}"
	# =========================================================================
	var twists_cat: Array = FreeModeTwistsSystemScript.load_twists_catalog()
	t.assert_eq(twists_cat.size(), 10, "data/free_mode_twists.json deve conter exatamente 10 Grandes Reviravoltas")

	var raw_twist_leaks: int = 0
	var matched_rules: int = 0
	for tw_v: Variant in twists_cat:
		var tw: Dictionary = tw_v as Dictionary
		var tw_id: String = str(tw.get("id", ""))
		var rule: String = str(tw.get("trigger_rule", ""))
		var tw_st: RefCounted = _make_state_for_twist_rule(rule)
		if FreeModeTwistsSystemScript.check_trigger_rule(tw_st, rule):
			matched_rules += 1
		var mat: Dictionary = FreeModeTwistsSystemScript.try_trigger_twist(tw_st, SeededRngScript.new(91), tw_id)
		t.assert_true(not mat.is_empty() and bool(mat.get("is_twist", false)), "Reviravolta '%s' deve materializar corretamente" % tw_id)
		if FreeModeStoryEngineScript.has_raw_placeholder(str(mat.get("title", ""))) or FreeModeStoryEngineScript.has_raw_placeholder(str(mat.get("body", ""))):
			raw_twist_leaks += 1
		var chs: Array = mat.get("choices", []) as Array
		for ch_v: Variant in chs:
			var ch_d: Dictionary = ch_v as Dictionary
			if FreeModeStoryEngineScript.has_raw_placeholder(str(ch_d.get("label", ""))) or FreeModeStoryEngineScript.has_raw_placeholder(str(ch_d.get("story_tag", ""))):
				raw_twist_leaks += 1
		if not chs.is_empty():
			var res_tw: Dictionary = FreeModeTwistsSystemScript.resolve_twist_choice(tw_st, str((chs[0] as Dictionary).get("id", "")))
			t.assert_true(bool(res_tw.get("ok", false)) and tw_st.pending_free_event == null, "Escolha da reviravolta '%s' deve resolver sem falhas" % tw_id)

	t.assert_eq(matched_rules, 10, "Todas as 10 condições de disparo orgânico das Reviravoltas devem ser satisfeitas nos estados correspondentes")
	t.assert_eq(raw_twist_leaks, 0, "ZERO variáveis cruas '{...}' permitidas nas 10 Grandes Reviravoltas")

	# =========================================================================
	# 3. VERIFICAÇÃO MATEMÁTICA DE TODOS OS 8 FINAIS (4 VITÓRIAS + 4 QUEDAS)
	# =========================================================================
	t.assert_eq(FreeModeEndingsScript.get_catalog().size(), 8, "Catálogo oficial do Modo Livre deve possuir exatamente 8 finais (4 vitórias + 4 quedas)")

	# 3.1 Vitória 1: Soberano Absoluto do Globo (>= 90% controle/aliança)
	var st_v1: RefCounted = FreeModeStateScript.create_new("bra", 202601)
	_grant_territories(st_v1, "bra", 36)
	var e_v1: Dictionary = FreeModeEndingsScript.evaluate_endings(st_v1)
	t.assert_eq(str(e_v1.get("id", "")), "fm_victory_sovereign_globe", "Final 1: >= 90% do mapa deve disparar 'Soberano Absoluto do Globo'")
	t.assert_true(bool(e_v1.get("is_victory", false)), "Soberano Absoluto do Globo deve ser vitória")

	# 3.2 Vitória 2: O Mestre das Sombras (>= 60% mapa + >= 5 guerras instigadas + Legit >= 60)
	var st_v2: RefCounted = FreeModeStateScript.create_new("fra", 202602)
	_grant_territories(st_v2, "fra", 25)
	st_v2.instigated_wars_count = 5
	var fn2: Dictionary = (st_v2.nations["fra"] as Dictionary).duplicate(true)
	fn2["legitimacy"] = 68.0
	st_v2.nations["fra"] = fn2
	var e_v2: Dictionary = FreeModeEndingsScript.evaluate_endings(st_v2)
	t.assert_eq(str(e_v2.get("id", "")), "fm_victory_shadow_master", "Final 2: >= 60% + 5 guerras instigadas + Legit >= 60 deve disparar 'O Mestre das Sombras'")

	# 3.3 Vitória 3: Federação Global Pacífica (>= 80% alianças + Legit >= 80)
	var st_v3: RefCounted = FreeModeStateScript.create_new("che", 202603)
	var fn3: Dictionary = (st_v3.nations["che"] as Dictionary).duplicate(true)
	fn3["legitimacy"] = 86.0
	st_v3.nations["che"] = fn3
	var allied_added: int = 0
	for cid_v: Variant in st_v3.nations.keys():
		var cid: String = str(cid_v)
		if cid != "che" and allied_added < 32:
			TreatySystemScript.sign_treaty(st_v3, "che", cid, TreatySystemScript.TYPE_ALLIANCE, true)
			allied_added += 1
	var e_v3: Dictionary = FreeModeEndingsScript.evaluate_endings(st_v3)
	t.assert_eq(str(e_v3.get("id", "")), "fm_victory_peaceful_federation", "Final 3: >= 80% em alianças + Legit >= 80 deve disparar 'Federação Global Pacífica'")

	# 3.4 Vitória 4: Arquitetos do Caos Lucrativo ($ 2.500M+ + >= 6 guerras alimentadas)
	var st_v4: RefCounted = FreeModeStateScript.create_new("usa", 202604)
	var fn4: Dictionary = (st_v4.nations["usa"] as Dictionary).duplicate(true)
	fn4["treasury"] = 2650.0
	st_v4.nations["usa"] = fn4
	st_v4.arms_sales_wars_fed = 6
	var e_v4: Dictionary = FreeModeEndingsScript.evaluate_endings(st_v4)
	t.assert_eq(str(e_v4.get("id", "")), "fm_victory_chaos_architects", "Final 4: $ 2,5B+ e 6 guerras alimentadas deve disparar 'Arquitetos do Caos Lucrativo'")

	# 3.5 Queda 5: O Império que Caiu (peak >= 45% -> capitulação com 0 territórios!)
	var st_d1: RefCounted = FreeModeStateScript.create_new("deu", 202605)
	st_d1.peak_territory_share = 0.52
	var td_deu: Dictionary = (st_d1.territories["deu"] as Dictionary).duplicate(true)
	td_deu["owner_id"] = "fra"
	st_d1.territories["deu"] = td_deu
	var e_d1: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d1)
	t.assert_eq(str(e_d1.get("id", "")), "fm_defeat_fallen_empire", "Final 5: Pico >= 45% seguido de perda total deve disparar 'O Império que Caiu'")
	t.assert_true(not bool(e_d1.get("is_victory", true)) and st_d1.game_over, "'O Império que Caiu' deve encerrar como queda histórica")

	# 3.6 Queda 6: Desmascarado pelo Mundo (>= 3 bandeiras falsas expostas + queda sob Coalizão)
	var st_d2: RefCounted = FreeModeStateScript.create_new("sen", 202606)
	st_d2.exposed_false_flags_count = 3
	st_d2.active_coalition_ids = ["esp", "fra", "mar"]
	var sn2: Dictionary = (st_d2.nations["sen"] as Dictionary).duplicate(true)
	sn2["legitimacy"] = 10.0
	st_d2.nations["sen"] = sn2
	var e_d2: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d2)
	t.assert_eq(str(e_d2.get("id", "")), "fm_defeat_unmasked", "Final 6: >= 3 bandeiras falsas expostas + cerco da coalizão deve disparar 'Desmascarado pelo Mundo'")

	# 3.7 Queda 7: Fragmentação Interna (Regra #1: aviso no Turno 1, derrota só no 2o turno consecutivo <= 8%!)
	var st_d3: RefCounted = FreeModeStateScript.create_new("ita", 202607)
	var in3: Dictionary = (st_d3.nations["ita"] as Dictionary).duplicate(true)
	in3["approval"] = 6.0
	st_d3.nations["ita"] = in3
	var e_d3_t1: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d3)
	t.assert_true(e_d3_t1.is_empty() and not st_d3.game_over and st_d3.critical_approval_turns == 1, "Regra de justiça: 1o turno com aprovação <= 8% emite aviso e NÃO encerra imediatamente")
	var e_d3_t2: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d3)
	t.assert_eq(str(e_d3_t2.get("id", "")), "fm_defeat_internal_fragmentation", "Final 7: 2 turnos consecutivos com aprovação <= 8% deve disparar 'Fragmentação Interna'")

	# 3.8 Queda 8: Colapso da Máquina de Guerra (Regra #1: aviso no Turno 1, derrota só no 2o turno consecutivo <= -220M!)
	var st_d4: RefCounted = FreeModeStateScript.create_new("jpn", 202608)
	var jn4: Dictionary = (st_d4.nations["jpn"] as Dictionary).duplicate(true)
	jn4["treasury"] = -260.0
	st_d4.nations["jpn"] = jn4
	var e_d4_t1: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d4)
	t.assert_true(e_d4_t1.is_empty() and not st_d4.game_over and st_d4.critical_bankruptcy_turns == 1, "Regra de justiça: 1o turno com caixa <= -$220M emite aviso e NÃO encerra imediatamente")
	var e_d4_t2: Dictionary = FreeModeEndingsScript.evaluate_endings(st_d4)
	t.assert_eq(str(e_d4_t2.get("id", "")), "fm_defeat_bankruptcy", "Final 8: 2 turnos consecutivos com caixa <= -$220M deve disparar 'Colapso da Máquina de Guerra'")

	# Verify ZERO raw "{...}" across all 8 generated endings!
	var raw_end_leaks: int = 0
	for rec_v: Variant in [e_v1, e_v2, e_v3, e_v4, e_d1, e_d2, e_d3_t2, e_d4_t2]:
		var rd: Dictionary = rec_v as Dictionary
		for fk: String in ["title", "subtitle", "narrative", "lesson"]:
			if FreeModeStoryEngineScript.has_raw_placeholder(str(rd.get(fk, ""))):
				raw_end_leaks += 1
	t.assert_eq(raw_end_leaks, 0, "ZERO variáveis cruas '{...}' permitidas em qualquer dos 8 finais canônicos")

	# =========================================================================
	# 4. PERSISTÊNCIA NA SALA DE LEGADO + ABA 'MODO LIVRE' NO LEGACY HALL MODAL
	# =========================================================================
	var leg_r1: Dictionary = LegacyProfileManagerScript.record_free_mode_completion(st_d1, e_d1, TEST_LEGACY_PATH)
	t.assert_true(bool(leg_r1.get("ok", false)) and bool(leg_r1.get("newly_unlocked_ending", false)), "Sala de Legado deve gravar e marcar 'O Império que Caiu' como recém-desbloqueado")
	var leg_r2: Dictionary = LegacyProfileManagerScript.record_free_mode_completion(st_v2, e_v2, TEST_LEGACY_PATH)
	t.assert_true(bool(leg_r2.get("ok", false)) and bool(leg_r2.get("newly_unlocked_ending", false)), "Sala de Legado deve acumular múltiplos finais exclusivos do Modo Livre")

	var reloaded_prof: Dictionary = LegacyProfileManagerScript.load_profile(TEST_LEGACY_PATH)
	var fm_unl: Dictionary = reloaded_prof.get("free_mode_unlocked_endings", {}) as Dictionary
	t.assert_eq(fm_unl.size(), 2, "Perfil de legado recarregado deve preservar exatamente os 2 finais do Modo Livre")
	t.assert_true(fm_unl.has("fm_defeat_fallen_empire") and fm_unl.has("fm_victory_shadow_master"), "Finais persistidos devem incluir 'O Império que Caiu' e 'O Mestre das Sombras'")
	t.assert_eq((reloaded_prof.get("free_mode_chronicles", []) as Array).size(), 2, "Crônicas do Modo Livre devem persistir no perfil de legado")

	# UI Smoke Test: LegacyHallModal -> Aba MODO LIVRE (8 Finais)
	var host: Control = Control.new()
	host.size = Vector2(1080, 1920)
	tree.root.add_child(host)
	var modal: ColorRect = LegacyHallModalScript.new()
	host.add_child(modal)
	await tree.process_frame
	modal.call("open_modal", reloaded_prof, null)
	await tree.process_frame
	var fm_tab_btn: Button = modal.find_child("LegacyTab_free_mode", true, false) as Button
	t.assert_true(fm_tab_btn != null, "LegacyHallModal deve conter aba dedicada 'MODO LIVRE (8 FINAIS)'")
	if fm_tab_btn != null:
		fm_tab_btn.pressed.emit()
		await tree.process_frame
		for eid: String in FreeModeEndingsScript.get_ending_ids():
			t.assert_true(modal.find_child("LegacyFreeEndingCard_%s" % eid, true, false) != null, "Aba Modo Livre da Sala de Legado deve renderizar o card '%s'" % eid)
	t.assert_eq(_count_small_fonts(modal, 22), 0, "LegacyHallModal aba Modo Livre deve manter fontes >= 22 px")
	t.assert_eq(_count_visible_scrollbars(modal), 0, "LegacyHallModal não deve exibir scrollbar lateral")

	host.queue_free()
	await tree.process_frame
	LegacyProfileManagerScript.delete_profile(TEST_LEGACY_PATH)


static func _grant_territories(state: RefCounted, owner_id: String, target_count: int) -> void:
	var cur: int = state.get_owned_territories(owner_id).size()
	for tid_v: Variant in state.territories.keys():
		if cur >= target_count:
			break
		var tid: String = str(tid_v)
		var td: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
		if str(td.get("owner_id", "")) != owner_id:
			td["owner_id"] = owner_id
			td["garrison_divisions"] = 2
			state.territories[tid] = td
			cur += 1


static func _make_state_for_twist_rule(rule: String) -> RefCounted:
	var st: RefCounted = FreeModeStateScript.create_new("bra", 202699)
	match rule:
		"intrigue_exposed_or_instigated":
			st.instigated_wars_count = 1
		"rivals_high_tension":
			st.set_tension("bra", "usa", 75.0)
			st.set_tension("bra", "chn", 78.0)
		"occupied_ge_3":
			_grant_territories(st, "bra", 4)
		"turn_ge_10_tension":
			st.turn = 10
		"turn_ge_6_market":
			st.turn = 6
		"strong_ally_turn_8":
			st.turn = 8
			TreatySystemScript.sign_treaty(st, "bra", "esp", TreatySystemScript.TYPE_ALLIANCE, true)
		"apogee_overstretch":
			_grant_territories(st, "bra", 6)
			st.overstretch_index = 60.0
		"arms_sales_active":
			st.arms_sales_wars_fed = 2
		"occupied_high_unrest":
			_grant_territories(st, "bra", 2)
			for tid: String in st.get_owned_territories("bra"):
				if tid != "bra":
					var td: Dictionary = (st.territories[tid] as Dictionary).duplicate(true)
					td["unrest"] = 65.0
					st.territories[tid] = td
					break
		"share_ge_85":
			_grant_territories(st, "bra", 35)
	return st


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
