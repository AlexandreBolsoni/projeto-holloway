class_name TestV111MenuAndWarUx
extends RefCounted
## Suíte 22 — v1.1.1: Menu Militar Tático (Teatro de Guerra 100% Terrestre, Sem Logo/Datas,
## Linha Dupla Semanal/Legado, Continuar Modo Livre Direto), Autosaves por Ocasião,
## Realocação de Divisões em Frentes Ativas, Indicador Avanço/Recuo, Paz Negociada e Favorabilidade.

const MainScene = preload("res://scenes/main.tscn")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")

const TEST_OCCASION_SAVE_PATH: String = "user://saves/test_v111_occasion_autosave.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	_cleanup_temp_save(TEST_OCCASION_SAVE_PATH)

	# =========================================================================
	# 1. MENU MILITAR v1.1.1: SEM LOGO/DATAS, 2 BOTÕES NO SUBMENU & GUERRA 100% EM TERRA FIRME
	# =========================================================================
	var host: Control = Control.new()
	host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(host)

	var ts: Control = TitleScreenScript.new()
	ts.size = Vector2(1080.0, 1920.0)
	host.add_child(ts)
	await tree.process_frame

	t.assert_eq(TitleScreenScript.APP_VERSION_LABEL, "v1.1.1", "Versão oficial deve ser v1.1.1")
	t.assert_eq(TitleScreenScript.DEVELOPER_CREDITS, "Desenvolvido por Alexandre Hackbardt Bolsoni", "Crédito oficial do desenvolvedor deve ser Alexandre Hackbardt Bolsoni")

	var all_txt: String = _collect_texts(ts)
	t.assert_true(all_txt.find("ALTO COMANDO DE ESTADO") != -1, "Cabeçalho militar deve exibir ALTO COMANDO DE ESTADO")
	t.assert_true(all_txt.find("PROJETO HOLLOWAY") != -1, "Cabeçalho militar deve exibir PROJETO HOLLOWAY em destaque")
	t.assert_true(all_txt.find("1938–2040") == -1 and all_txt.find("1938-2040") == -1, "Cabeçalho da TitleScreen não deve mais conter '1938–2040+'")
	t.assert_eq(_count_icon_textures(ts), 0, "TitleScreen v1.1.1 não deve exibir a imagem da estrela/logo quadrada")

	var vert_col: VBoxContainer = ts.find_child("VerticalCrystalMenuColumn", true, false) as VBoxContainer
	var career_div: Control = ts.find_child("CareerModeDiv", true, false) as Control
	var free_div: Control = ts.find_child("FreeModeDiv", true, false) as Control
	var career_new_btn: Button = ts.find_child("NewCareerButton", true, false) as Button
	var career_cont_btn: Button = ts.find_child("ContinueCareerButton", true, false) as Button
	var fm_row: BoxContainer = ts.find_child("FreeModeCommandRow", true, false) as BoxContainer
	var fm_new_btn: Button = ts.find_child("FreeModeButton", true, false) as Button
	var fm_cont_btn: Button = ts.find_child("ContinueFreeModeButton", true, false) as Button
	var settings_btn: Button = ts.find_child("OpenSettingsButton", true, false) as Button
	t.assert_true(vert_col != null and career_div != null and free_div != null, "TitleScreen deve empilhar os modos em coluna vertical Crystal Glass (VerticalCrystalMenuColumn -> FreeModeDiv acima de CareerModeDiv)")
	t.assert_true(free_div.get_global_rect().end.y <= career_div.get_global_rect().position.y + 1.0, "FreeModeDiv deve ficar empilhado acima de CareerModeDiv, não lado a lado (free.end.y=%.1f <= career.pos.y=%.1f)" % [free_div.get_global_rect().end.y, career_div.get_global_rect().position.y])
	t.assert_true(fm_new_btn.get_global_rect().end.y <= fm_cont_btn.get_global_rect().position.y + 1.0, "Novo Modo Livre deve ficar empilhado acima de Continuar Modo Livre")
	t.assert_true(career_new_btn != null and career_new_btn.get_global_rect().end.y <= career_cont_btn.get_global_rect().position.y + 1.0, "Nova Carreira deve ficar empilhado acima de Continuar Modo Carreira")
	var free_glass_body: Control = ts.find_child("FreeModeDiv_GlassBody", true, false) as Control
	var career_glass_body: Control = ts.find_child("CareerModeDiv_GlassBody", true, false) as Control
	t.assert_true(free_glass_body != null and free_glass_body.material is ShaderMaterial and career_glass_body != null and career_glass_body.material is ShaderMaterial, "Cartões do menu inicial devem usar ShaderMaterial Liquid/Crystal Glass")
	t.assert_true(fm_row != null and fm_new_btn != null and fm_cont_btn != null, "Bloco de Modo Livre deve exibir Novo Modo Livre e Continuar Modo Livre")
	t.assert_true(settings_btn != null and settings_btn.size.x < 700.0, "Botão de Configurações deve ser compacto e centralizado, sem barra horizontal esticada (largura=%.1f)" % (settings_btn.size.x if settings_btn != null else -1.0))

	var ret_row: HBoxContainer = ts.find_child("RetentionModesRow", true, false) as HBoxContainer
	t.assert_true(ret_row != null and ret_row.get_child_count() == 2, "Submenu inferior deve ser dividido estritamente em 2 botões (Desafio Semanal e Sala de Legado)")

	# Estado sem save do Modo Livre -> botão desabilitado; texto permanece claro ("CONTINUAR MODO LIVRE")
	ts.call(
		"refresh_save_state",
		{"exists": true, "country_id": "bra", "country_name": "Brasil", "era": 2, "turn": 14, "date_label": "1964 T2", "cliffhanger_hook": "Tensão orbital crescente."},
		null,
		{"exists": false}
	)
	await tree.process_frame
	t.assert_true(fm_cont_btn.disabled, "ContinueFreeModeButton deve ficar desabilitado quando não há save do Modo Livre")
	t.assert_eq(career_cont_btn.text, "CONTINUAR MODO CARREIRA", "Botão de continuação de carreira deve manter o texto fixo 'CONTINUAR MODO CARREIRA'")
	t.assert_eq(fm_cont_btn.text, "CONTINUAR MODO LIVRE", "Botão de continuação do modo livre deve manter o texto fixo 'CONTINUAR MODO LIVRE'")

	ts.call(
		"refresh_save_state",
		{"exists": true, "country_id": "bra", "country_name": "Brasil", "era": 2, "turn": 14, "date_label": "1964 T2", "cliffhanger_hook": "Tensão orbital crescente."},
		null,
		{"exists": true, "country_id": "jpn", "country_name": "Japão", "turn": 6, "date_label": "2027 T2"}
	)
	await tree.process_frame
	t.assert_false(fm_cont_btn.disabled, "ContinueFreeModeButton deve habilitar quando houver save do Modo Livre")
	t.assert_eq(career_cont_btn.text, "CONTINUAR MODO CARREIRA", "Botão de carreira habilitado deve continuar exibindo 'CONTINUAR MODO CARREIRA'")
	t.assert_eq(fm_cont_btn.text, "CONTINUAR MODO LIVRE", "Botão de modo livre habilitado deve continuar exibindo 'CONTINUAR MODO LIVRE'")

	var career_country_lbl: Label = ts.find_child("CareerSavedInfoBar_CountryLabel", true, false) as Label
	var career_meta_lbl: Label = ts.find_child("CareerSavedInfoBar_MetaLabel", true, false) as Label
	var free_country_lbl: Label = ts.find_child("FreeModeSavedInfoBar_CountryLabel", true, false) as Label
	var free_meta_lbl: Label = ts.find_child("FreeModeSavedInfoBar_MetaLabel", true, false) as Label
	t.assert_true(career_country_lbl != null and career_country_lbl.text.find("Brasil") != -1, "Faixa da div Modo Carreira deve informar o país salvo (Brasil)")
	t.assert_true(career_country_lbl != null and career_country_lbl.size.x >= 320.0 and career_country_lbl.get_line_count() <= 2, "Rótulo de país no dossiê Modo Carreira não deve quebrar letra por letra (largura=%.1f, linhas=%d)" % [career_country_lbl.size.x, career_country_lbl.get_line_count()])
	t.assert_true(career_meta_lbl != null and career_meta_lbl.text.find("ERA II") != -1 and career_meta_lbl.text.find("1964 T2") != -1, "Faixa da div Modo Carreira deve informar a Era e a data salva")
	t.assert_true(free_country_lbl != null and free_country_lbl.text.find("Japão") != -1, "Faixa da div Modo Livre deve informar o país escolhido (Japão)")
	t.assert_true(free_country_lbl != null and free_country_lbl.size.x >= 320.0 and free_country_lbl.get_line_count() <= 2, "Rótulo de país no dossiê Modo Livre não deve quebrar letra por letra (largura=%.1f, linhas=%d)" % [free_country_lbl.size.x, free_country_lbl.get_line_count()])
	t.assert_true(free_meta_lbl != null and free_meta_lbl.text.find("ERA III") != -1 and free_meta_lbl.text.find("2027 T2") != -1, "Faixa da div Modo Livre deve informar a Era III e a data salva")

	var footer: Control = ts.find_child("TitleCreditsFooter", true, false) as Control
	t.assert_true(footer != null and footer.get_global_rect().end.y <= 1920.0, "Rodapé da TitleScreen v1.1.1 deve caber dentro de 1080x1920 mesmo com ambos os saves ativos (end.y=%.1f)" % (footer.get_global_rect().end.y if footer != null else -1.0))
	t.assert_eq(_count_small_fonts(ts, 22), 0, "TitleScreen v1.1.1 deve manter 100% das fontes >= 22 px")

	# Validação matemática rigorosa: 200 passos do Teatro de Guerra -> ZERO mísseis ou explosões na água!
	var total_checked_strikes: int = 0
	var ocean_violations: int = 0
	for _step_i: int in range(200):
		ts.call("step_war_theater", 0.18)
		var active_arr: Array = ts.call("get_active_war_strikes") as Array
		for st_v: Variant in active_arr:
			var sd: Dictionary = st_v as Dictionary
			var from_uv: Vector2 = sd.get("from_uv", Vector2.ZERO) as Vector2
			var to_uv: Vector2 = sd.get("to_uv", Vector2.ZERO) as Vector2
			total_checked_strikes += 1
			if not TitleScreenScript.is_uv_strictly_land(from_uv) or not TitleScreenScript.is_uv_strictly_land(to_uv):
				ocean_violations += 1
	t.assert_true(total_checked_strikes >= 400, "Simulação do Teatro de Guerra deve amostrar centenas de lançamentos e impactos (amostrados=%d)" % total_checked_strikes)
	t.assert_eq(ocean_violations, 0, "100%% das origens e explosões na TitleScreen devem ocorrer estritamente em terra firme (violações oceânicas=%d)" % ocean_violations)

	tree.root.remove_child(host)
	host.queue_free()
	await tree.process_frame

	# =========================================================================
	# 2. AUTOSAVE POR OCASIÃO + RETOMADA DIRETA DO MODO LIVRE PELA TITLESCREEN
	# =========================================================================
	var occ_st: RefCounted = FreeModeStateScript.create_new("fra", 2026111)
	occ_st.turn = 4
	var occ_res: Dictionary = FreeModeStateScript.autosave_for_occasion(occ_st, "tratado_assinado", TEST_OCCASION_SAVE_PATH)
	t.assert_true(bool(occ_res.get("ok", false)), "autosave_for_occasion deve gravar save atômico com sucesso")
	var occ_peek: Dictionary = FreeModeStateScript.peek_save_summary(TEST_OCCASION_SAVE_PATH)
	t.assert_eq(str(occ_peek.get("last_occasion", "")), "tratado_assinado", "peek_save_summary deve preservar o motivo do último autosave")
	_cleanup_temp_save(TEST_OCCASION_SAVE_PATH)

	# Backup real Free Mode save if present during test
	var had_real_fm: bool = FileAccess.file_exists(FreeModeStateScript.DEFAULT_SAVE_PATH)
	var real_fm_bytes: PackedByteArray = PackedByteArray()
	if had_real_fm:
		real_fm_bytes = FileAccess.get_file_as_bytes(FreeModeStateScript.DEFAULT_SAVE_PATH)

	var resume_st: RefCounted = FreeModeStateScript.create_new("jpn", 2026777)
	resume_st.turn = 5
	FreeModeStateScript.autosave_for_occasion(resume_st, "avanco_turno")

	var main: Control = MainScene.instantiate() as Control
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame

	var main_ts: Control = main.get("_title_screen") as Control
	var main_fm_cont: Button = main_ts.find_child("ContinueFreeModeButton", true, false) as Button
	t.assert_true(main_fm_cont != null and not main_fm_cont.disabled, "Na abertura do app com save do Modo Livre, ContinueFreeModeButton deve estar habilitado")
	main_fm_cont.pressed.emit()
	await tree.process_frame
	await tree.process_frame

	var live_fm_shell: Control = main.get("_free_mode_shell") as Control
	t.assert_true(live_fm_shell != null and live_fm_shell.visible, "Clicar em ContinueFreeModeButton na TitleScreen deve abrir diretamente o Modo Livre salvo")
	if live_fm_shell != null and live_fm_shell.get("state") != null:
		var restored_fm: RefCounted = live_fm_shell.get("state") as RefCounted
		t.assert_eq(str(restored_fm.player_country_id), "jpn", "Retomada direta deve restaurar exatamente a nação salva (Japão)")
		t.assert_eq(int(restored_fm.turn), 5, "Retomada direta deve restaurar exatamente o turno salvo (T5)")

	tree.root.remove_child(main)
	main.queue_free()
	await tree.process_frame

	if had_real_fm:
		var rf: FileAccess = FileAccess.open(FreeModeStateScript.DEFAULT_SAVE_PATH, FileAccess.WRITE)
		if rf != null:
			rf.store_buffer(real_fm_bytes)
			rf.close()
	else:
		_cleanup_temp_save(FreeModeStateScript.DEFAULT_SAVE_PATH)

	# =========================================================================
	# 3. FRENTES DE GUERRA ATIVAS: FAVORABILIDADE, TENSÃO, REALOCAÇÃO DE DIVISÕES, AVANÇO/RECUO & PAZ NEGOCIADA
	# =========================================================================
	var war_st: RefCounted = FreeModeStateScript.create_new("bra", 2026999)
	var bra_n: Dictionary = (war_st.nations["bra"] as Dictionary).duplicate(true)
	bra_n["divisions"] = 18
	bra_n["treasury"] = 220.0
	var stk_b: Dictionary = (bra_n.get("stockpile", {}) as Dictionary).duplicate(true)
	stk_b["oil"] = 80.0
	stk_b["food"] = 80.0
	stk_b["ore"] = 80.0
	bra_n["stockpile"] = stk_b
	war_st.nations["bra"] = bra_n

	# Favorabilidade em paz com tratado comercial vs. em guerra
	war_st.set_tension("bra", "arg", 12.0)
	TreatySystemScript.sign_treaty(war_st, "bra", "arg", TreatySystemScript.TYPE_TRADE_RESOURCES, true)
	var fav_peace: Dictionary = TreatySystemScript.compute_favorability(war_st, "bra", "arg")
	t.assert_true(float(fav_peace.get("score", 0.0)) >= 65.0, "Favorabilidade com baixa tensão e tratado comercial deve ser >= 65%% (obtido=%.1f%%)" % float(fav_peace.get("score", 0.0)))

	var base_global_t: float = float(war_st.compute_global_tension())
	var decl: Dictionary = TerritoryControlSystemScript.declare_territorial_war(war_st, "bra", "bol", false, 4)
	t.assert_true(bool(decl.get("ok", false)), "Declaração de guerra territorial Brasil -> Bolívia deve iniciar frente ativa")
	var war_global_t: float = float(war_st.compute_global_tension())
	t.assert_true(war_global_t > base_global_t, "Tensão Global do Modo Livre deve subir quando uma guerra ativa eclode (%.1f -> %.1f)" % [base_global_t, war_global_t])

	var fav_war: Dictionary = TreatySystemScript.compute_favorability(war_st, "bra", "bol")
	t.assert_true(bool(fav_war.get("at_war", false)) and float(fav_war.get("score", 100.0)) <= 20.0, "Favorabilidade com país em guerra aberta deve cair para <= 20%% (obtido=%.1f%%)" % float(fav_war.get("score", 100.0)))

	var w_info: Dictionary = TerritoryControlSystemScript.get_active_war_for_territory(war_st, "bol")
	var wid: String = str(w_info.get("id", ""))
	t.assert_false(wid.is_empty(), "Guerra ativa contra Bolívia deve retornar ID válido")

	# Realocação direta de divisões (+2, -1, MÁX) e Ofensiva Tática
	var add_div: Dictionary = TerritoryControlSystemScript.reallocate_war_divisions(war_st, "bra", wid, 2)
	t.assert_true(bool(add_div.get("ok", false)) and int(add_div.get("assigned_divisions", 0)) == 6, "Realocar +2 DIV deve elevar a frente de 4 para 6 divisões")
	var sub_div: Dictionary = TerritoryControlSystemScript.reallocate_war_divisions(war_st, "bra", wid, -1)
	t.assert_true(bool(sub_div.get("ok", false)) and int(sub_div.get("assigned_divisions", 0)) == 5, "Recuar -1 DIV deve reduzir a frente de 6 para 5 divisões liberando reserva")
	var max_div: Dictionary = TerritoryControlSystemScript.assign_max_war_divisions(war_st, "bra", wid)
	t.assert_true(bool(max_div.get("ok", false)) and int(max_div.get("assigned_divisions", 0)) > 5, "Botão MÁX deve alocar todas as divisões livres na frente ativa")
	var off_res: Dictionary = TerritoryControlSystemScript.launch_war_offensive(war_st, "bra", wid)
	t.assert_true(bool(off_res.get("ok", false)), "Lançar Ofensiva na frente ativa com petróleo e caixa deve ter sucesso")

	# Verificação de UI no FreeModeShell (Medidores de Tensão/Favorabilidade, Cartão de Frente Ativa, Avanço/Recuo e Rota 3D)
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()
	var shell_host: Control = Control.new()
	shell_host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(shell_host)
	var fm_shell: Control = FreeModeShellScript.new()
	fm_shell.size = Vector2(1080.0, 1920.0)
	shell_host.add_child(fm_shell)
	fm_shell.call("enter_free_mode", war_st, null, catalog)
	fm_shell.selected_territory_id = "bol"
	fm_shell.call("refresh_all")
	await tree.process_frame

	var week_lbl: Label = fm_shell._week_lbl
	t.assert_true(week_lbl != null and week_lbl.text.find("TENSÃO") != -1, "TopHUD do Modo Livre deve exibir o nível de Tensão Global (texto='%s')" % (week_lbl.text if week_lbl != null else ""))

	var bilat_t_lbl: Label = fm_shell.find_child("FreeBilateralTensionLabel", true, false) as Label
	var bilat_f_lbl: Label = fm_shell.find_child("FreeBilateralFavorabilityLabel", true, false) as Label
	t.assert_true(bilat_t_lbl != null and bilat_f_lbl != null, "Gaveta de território estrangeiro deve exibir medidores de Tensão Bilateral e Favorabilidade")

	var trend_adv: Label = fm_shell.find_child("FreeWarTrendLabel_" + wid, true, false) as Label
	t.assert_true(trend_adv != null and trend_adv.text.find("AVANÇANDO") != -1, "Frente com delta favorável ao jogador deve exibir '▲ AVANÇANDO' (atual='%s')" % (trend_adv.text if trend_adv != null else ""))

	# Simula contratempo na frente (delta favorável ao defensor -> jogador recuando)
	for wi: int in range(war_st.active_wars.size()):
		var wd: Dictionary = (war_st.active_wars[wi] as Dictionary).duplicate(true)
		if str(wd.get("id", "")) == wid:
			wd["last_delta"] = -14.0
			wd["progress"] = -18.0
			war_st.active_wars[wi] = wd
	fm_shell.call("refresh_all")
	await tree.process_frame
	var trend_ret: Label = fm_shell.find_child("FreeWarTrendLabel_" + wid, true, false) as Label
	t.assert_true(trend_ret != null and trend_ret.text.find("RECUANDO") != -1, "Frente com delta adverso ao jogador deve exibir '▼ RECUANDO' (atual='%s')" % (trend_ret.text if trend_ret != null else ""))

	for req_btn_prefix: String in [
		"FreeWarDivMinusBtn_",
		"FreeWarDivPlusBtn_",
		"FreeWarDivMaxBtn_",
		"FreeWarOffensiveBtn_",
		"FreeWarCeasefireBtn_",
		"FreeWarNegotiatedPeaceBtn_"
	]:
		t.assert_true(fm_shell.find_child(req_btn_prefix + wid, true, false) != null, "Cartão de guerra ativa deve expor botão tático '%s'" % (req_btn_prefix + wid))

	var living_3d: Node3D = fm_shell.find_child("FreeModeLivingMap3D", true, false) as Node3D
	if living_3d != null:
		var r_counts: Dictionary = living_3d.call("get_route_counts") as Dictionary
		t.assert_true(int(r_counts.get("war", 0)) >= 1, "Mapa Vivo 3D deve desenhar a rota estilizada da guerra ativa")

	# Bastidores modal -> Favorabilidade entre A e B visível
	fm_shell.call("_open_intrigue_modal")
	await tree.process_frame
	t.assert_true(fm_shell.find_child("FreeIntrigueFavorabilityLabel", true, false) != null, "Modal de Bastidores deve exibir Favorabilidade entre A e B")
	fm_shell._intrigue_modal.visible = false

	# Encerramento diplomático da guerra via Paz Negociada ($25M)
	var peace_res: Dictionary = TerritoryControlSystemScript.propose_peace_or_ceasefire(war_st, "bra", wid, true)
	t.assert_true(bool(peace_res.get("ok", false)), "Paz Negociada ($25M) deve encerrar diplomaticamente a guerra ativa (msg='%s')" % str(peace_res.get("message", "")))
	t.assert_false(TerritoryControlSystemScript.has_active_war_for_territory(war_st, "bol"), "Após Paz Negociada, não deve mais existir guerra ativa no território")
	t.assert_true(TreatySystemScript.has_active_treaty(war_st, "bra", "bol", TreatySystemScript.TYPE_NON_AGGRESSION), "Paz Negociada deve firmar trégua ativa de Não-Agressão (6 turnos)")

	t.assert_eq(_count_small_fonts(fm_shell, 22), 0, "FreeModeShell v1.1.1 com cartões de guerra e favorabilidade deve manter todas as fontes >= 22 px")

	tree.root.remove_child(shell_host)
	shell_host.queue_free()
	await tree.process_frame

	# =========================================================================
	# 4. MODO HISTÓRIA: BOTÃO "MENU" NO TOPHUD + "SALVAR E SAIR PARA O MENU" EM CONFIGURAÇÕES
	# =========================================================================
	var had_real_story: bool = FileAccess.file_exists(SaveManagerScript.DEFAULT_SAVE_PATH)
	var real_story_bytes: PackedByteArray = PackedByteArray()
	if had_real_story:
		real_story_bytes = FileAccess.get_file_as_bytes(SaveManagerScript.DEFAULT_SAVE_PATH)

	var story_main: Control = MainScene.instantiate() as Control
	tree.root.add_child(story_main)
	await tree.process_frame
	await tree.process_frame

	# Na TitleScreen (fora de campanha), SaveAndExitToMenuButton deve ficar oculto
	story_main.call("_open_settings_modal")
	await tree.process_frame
	var sm_ctrl: Control = story_main.get_node("SettingsLayer/SettingsModal") as Control
	var save_exit_on_title: Button = sm_ctrl.find_child("SaveAndExitToMenuButton", true, false) as Button
	t.assert_true(save_exit_on_title != null and not save_exit_on_title.visible, "Fora de campanha ativa, SaveAndExitToMenuButton deve permanecer oculto em Configurações")
	sm_ctrl.call("close_modal")
	await tree.process_frame

	# Entra em campanha do Modo História (Alemanha, Turno 7)
	var story_st: RefCounted = GameStateScript.create_new("deu", story_main.get("catalog") as RefCounted, 193877)
	story_st.turn = 7
	story_st.year = 1939
	story_st.quarter = 3
	story_main.call("enter_campaign", story_st)
	await tree.process_frame
	await tree.process_frame

	# 4A. Botão MENU direto no TopHud do Modo História -> abre modal de confirmação -> Salvar e Voltar
	var top_hud_ctrl: Control = story_main.get_node("GameShell/TopHud") as Control
	var top_menu_btn: Button = top_hud_ctrl.find_child("TopMenuButton", true, false) as Button
	t.assert_true(top_menu_btn != null and top_menu_btn.visible, "TopHud do Modo História deve exibir botão MENU visível")
	if top_menu_btn != null:
		top_menu_btn.pressed.emit()
		await tree.process_frame
		var conf_modal: Control = story_main.get("_confirm_nav_modal") as Control
		t.assert_true(conf_modal != null and conf_modal.visible, "Clicar em MENU no TopHud do Modo História deve abrir confirmação de salvar e voltar")
		var conf_cancel: Button = story_main.get("_confirm_nav_cancel_btn") as Button
		if conf_cancel != null:
			conf_cancel.pressed.emit()
			await tree.process_frame

	# 4B. Abrir Configurações durante o Modo História -> exibe "SALVAR E SAIR PARA O MENU" + "SALVAR CAMPANHA E SAIR PARA O MENU"
	story_main.call("_open_settings_modal")
	await tree.process_frame
	var save_exit_btn: Button = sm_ctrl.find_child("SaveAndExitToMenuButton", true, false) as Button
	var save_list_btn: Button = sm_ctrl.find_child("SaveCampaignInListButton", true, false) as Button
	var close_set_btn: Button = sm_ctrl.find_child("CloseSettingsButton", true, false) as Button
	t.assert_true(save_exit_btn != null and save_exit_btn.visible, "Durante o Modo História, Configurações deve exibir o botão fixo 'SALVAR E SAIR PARA O MENU'")
	t.assert_true(save_list_btn != null and save_list_btn.visible, "Durante o Modo História, a seção Dados Locais deve exibir 'SALVAR CAMPANHA E SAIR PARA O MENU' acima de Excluir")
	t.assert_true(close_set_btn != null and close_set_btn.text == "CONCLUIR E VOLTAR AO JOGO", "Durante partida ativa, o botão inferior deve dizer 'CONCLUIR E VOLTAR AO JOGO' sem ambiguidade")

	save_exit_btn.pressed.emit()
	await tree.process_frame
	await tree.process_frame

	t.assert_false(sm_ctrl.visible, "Clicar em SALVAR E SAIR PARA O MENU deve fechar o SettingsModal")
	var story_ts: Control = story_main.get("_title_screen") as Control
	t.assert_true(story_ts != null and story_ts.visible, "Clicar em SALVAR E SAIR PARA O MENU deve retornar imediatamente à TitleScreen")
	var saved_peek: Dictionary = SaveManagerScript.peek_save_summary(story_main.get("catalog") as RefCounted)
	t.assert_true(bool(saved_peek.get("exists", false)) and str(saved_peek.get("country_id", "")) == "deu" and int(saved_peek.get("turn", 0)) == 7, "SALVAR E SAIR PARA O MENU deve gravar o estado exato da campanha do Modo História (Alemanha T7)")

	tree.root.remove_child(story_main)
	story_main.queue_free()
	await tree.process_frame

	if had_real_story:
		var sf: FileAccess = FileAccess.open(SaveManagerScript.DEFAULT_SAVE_PATH, FileAccess.WRITE)
		if sf != null:
			sf.store_buffer(real_story_bytes)
			sf.close()
	else:
		_cleanup_temp_save(SaveManagerScript.DEFAULT_SAVE_PATH)

	# =========================================================================
	# 5. OS 4 AJUSTES DE JOGABILIDADE E UX (MENU DE PAUSA NO MODO LIVRE, GABINETE ALEATÓRIO VÁLIDO,
	#    CONSELHEIRO DE ESTADO-MAIOR NO MODO LIVRE & POP-UP CENTRALIZADO DE EXCLUSÃO DE SAVE)
	# =========================================================================
	var had_fm_backup2: bool = FileAccess.file_exists(FreeModeStateScript.DEFAULT_SAVE_PATH)
	var fm_backup2_bytes: PackedByteArray = PackedByteArray()
	if had_fm_backup2:
		fm_backup2_bytes = FileAccess.get_file_as_bytes(FreeModeStateScript.DEFAULT_SAVE_PATH)

	# 5A. Seleção aleatória válida de Gabinete ao pular direto para o Mapa no Modo Livre
	var distinct_cabinets: Dictionary = {}
	for seed_try: int in [2026101, 2026202, 2026303, 2026404, 2026505, 2026606]:
		var auto_st: RefCounted = FreeModeStateScript.create_new("bra", seed_try)
		var sig_parts: Array[String] = []
		for ministry_key: String in ["defense", "economy", "health", "science"]:
			t.assert_true(auto_st.player_cabinet.has(ministry_key), "Gabinete direto ao Mapa deve preencher a pasta '%s'" % ministry_key)
			var m_slot: Dictionary = auto_st.player_cabinet.get(ministry_key, {}) as Dictionary
			var mid_val: String = str(m_slot.get("minister_id", ""))
			var min_def: Dictionary = catalog.get_minister(mid_val)
			t.assert_true(not min_def.is_empty() and str(min_def.get("ministry", "")) == ministry_key, "Ministro '%s' sorteado para '%s' deve existir no catálogo oficial" % [mid_val, ministry_key])
			t.assert_true(m_slot.has("current_loyalty") and float(m_slot.get("current_loyalty", 0.0)) > 0.0, "Slot ministerial '%s' deve inicializar current_loyalty válido" % ministry_key)
			sig_parts.append(mid_val)
		distinct_cabinets["|".join(PackedStringArray(sig_parts))] = true
	t.assert_true(distinct_cabinets.size() >= 2, "Pular direto para o Mapa com sementes distintas deve sortear gabinetes variados e válidos (combinações=%d)" % distinct_cabinets.size())

	# Verifica autocura de gabinete inválido/vazio na transição para o Mapa
	var broken_cab_st: RefCounted = FreeModeStateScript.create_new("esp", 2026888)
	broken_cab_st.player_cabinet = {"defense": {"minister_id": "min_def_01"}}
	broken_cab_st.cabinet = broken_cab_st.player_cabinet
	var healed_ok: bool = bool(broken_cab_st.call("ensure_valid_cabinet"))
	t.assert_true(healed_ok, "ensure_valid_cabinet deve detectar e corrigir gabinete incompleto ou com ID inválido")
	for m_check: String in ["defense", "economy", "health", "science"]:
		var healed_mid: String = str((broken_cab_st.cabinet.get(m_check, {}) as Dictionary).get("minister_id", ""))
		t.assert_false(catalog.get_minister(healed_mid).is_empty(), "Pasta '%s' autocurada deve apontar para ministro real (obtido='%s')" % [m_check, healed_mid])

	# 5B. Conselheiro de Estado-Maior + Menu de Pausa Interno no Modo Livre + Pop-up Centralizado de Exclusão
	var ux_main: Control = MainScene.instantiate() as Control
	tree.root.add_child(ux_main)
	await tree.process_frame
	await tree.process_frame

	var ux_settings: RefCounted = ux_main.get("settings") as RefCounted
	var had_real_settings: bool = FileAccess.file_exists("user://settings.json")
	var real_settings_bytes: PackedByteArray = PackedByteArray()
	if had_real_settings:
		real_settings_bytes = FileAccess.get_file_as_bytes("user://settings.json")

	ux_settings.call("reset_advisor_tips")
	ux_main.call("_on_start_free_mode", "esp", false)
	await tree.process_frame
	await tree.process_frame

	var ux_adv: Control = ux_main.get_node("AdvisorLayer/AdvisorOverlay") as Control
	t.assert_true(ux_adv != null and ux_adv.visible, "Conselheiro de Estado-Maior deve exibir orientação automaticamente ao entrar no Mapa do Modo Livre")
	var adv_speech: Label = ux_adv.find_child("AdvisorSpeechLabel", true, false) as Label
	t.assert_true(adv_speech != null and not adv_speech.text.is_empty(), "Despacho do Conselheiro no Modo Livre deve conter orientação em pt-BR")
	var adv_more_btn: Button = ux_adv.find_child("MoreDetailsButton", true, false) as Button
	if adv_more_btn != null and adv_more_btn.visible:
		adv_more_btn.pressed.emit()
		await tree.process_frame
		t.assert_true(not adv_speech.text.is_empty(), "Botão MAIS DETALHES do Conselheiro deve funcionar no Modo Livre")
	ux_adv.call("_close_overlay")
	await tree.process_frame

	var ux_fm_shell: Control = ux_main.get("_free_mode_shell") as Control
	ux_fm_shell.call("_select_tab", "cabinet")
	await tree.process_frame
	t.assert_true(ux_adv.visible, "Conselheiro de Estado-Maior deve orientar o jogador ao visitar a aba Gabinete do Modo Livre")
	ux_adv.call("_close_overlay")
	await tree.process_frame

	var fm_top_help: Button = ux_fm_shell.find_child("FreeModeTopHelpButton", true, false) as Button
	t.assert_true(fm_top_help != null, "Botão '?' no topo do Modo Livre deve existir")
	fm_top_help.pressed.emit()
	await tree.process_frame
	t.assert_true(ux_adv.visible, "Clicar em '?' no Modo Livre deve abrir o Conselheiro de Estado-Maior sob demanda")
	ux_adv.call("_close_overlay")
	await tree.process_frame

	# Botão MENU no Modo Livre -> Abre Menu Interno de Pausa (NÃO sai direto para a TitleScreen!)
	ux_fm_shell.set("_clock_paused", false)
	var fm_menu_btn: Button = ux_fm_shell.find_child("FreeModeMenuButton", true, false) as Button
	t.assert_true(fm_menu_btn != null, "FreeModeMenuButton ('MENU') deve existir no TopHUD do Modo Livre")
	fm_menu_btn.pressed.emit()
	await tree.process_frame

	var pause_modal: Control = ux_fm_shell.find_child("FreeModePauseMenuModal", true, false) as Control
	var ux_ts: Control = ux_main.get("_title_screen") as Control
	t.assert_true(pause_modal != null and pause_modal.visible, "Clicar em MENU no Modo Livre deve abrir o Menu Interno de Pausa (FreeModePauseMenuModal)")
	t.assert_true(ux_fm_shell.visible and not ux_ts.visible, "Clicar em MENU no Modo Livre NÃO deve encerrar a partida nem enviar direto à TitleScreen")
	t.assert_true(bool(ux_fm_shell.call("is_clock_paused")), "Abrir o Menu da Partida no Modo Livre deve pausar automaticamente o relógio")

	var p_cont_btn: Button = pause_modal.find_child("FreePauseContinueBtn", true, false) as Button
	var p_set_btn: Button = pause_modal.find_child("FreePauseSettingsBtn", true, false) as Button
	var p_exit_btn: Button = pause_modal.find_child("FreePauseSaveExitBtn", true, false) as Button
	t.assert_true(p_cont_btn != null and p_set_btn != null and p_exit_btn != null, "Menu de Pausa do Modo Livre deve oferecer Continuar, Configurações e Salvar e Sair")

	p_cont_btn.pressed.emit()
	await tree.process_frame
	t.assert_false(pause_modal.visible, "Clicar em CONTINUAR PARTIDA deve fechar o menu de pausa mantendo o jogador no Modo Livre")

	fm_menu_btn.pressed.emit()
	await tree.process_frame
	p_set_btn.pressed.emit()
	await tree.process_frame
	var ux_sm: Control = ux_main.get_node("SettingsLayer/SettingsModal") as Control
	t.assert_true(ux_sm.visible, "Clicar em CONFIGURAÇÕES DO SISTEMA no Menu do Modo Livre deve abrir SettingsModal")

	# 5C. Pop-up Centralizado de Confirmação de Exclusão de Save-Game (sem necessidade de rolar a tela!)
	var temp_del_save: String = "user://saves/test_centered_delete_popup.json"
	var dummy_story: RefCounted = GameStateScript.create_new("bra", catalog, 193855)
	SaveManagerScript.save_game(dummy_story, temp_del_save)
	ux_sm.call("open_modal", ux_settings, null, "user://saves/test_centered_del_settings.json", temp_del_save, false)
	await tree.process_frame

	var del_save_btn: Button = ux_sm.find_child("DeleteSaveButton", true, false) as Button
	t.assert_true(del_save_btn != null and not del_save_btn.disabled, "DeleteSaveButton deve estar habilitado quando existe save")
	del_save_btn.pressed.emit()
	await tree.process_frame
	await tree.process_frame

	var del_overlay: Control = ux_sm.find_child("ConfirmDeletePopupOverlay", true, false) as Control
	var del_box: Control = ux_sm.find_child("ConfirmDeleteBox", true, false) as Control
	t.assert_true(del_overlay != null and del_overlay.visible and del_box != null, "Clicar em Excluir Campanha Salva deve abrir pop-up sobreposto ConfirmDeletePopupOverlay imediatamente")
	t.assert_false(_is_inside_scroll_container(del_box), "ConfirmDeleteBox NÃO pode ficar dentro de ScrollContainer (zero necessidade de rolagem)")
	var box_rect: Rect2 = del_box.get_global_rect()
	t.assert_true(box_rect.position.y >= 120.0 and box_rect.end.y <= 1800.0 and absf(box_rect.get_center().y - 960.0) <= 260.0, "Pop-up de exclusão deve aparecer centralizado na tela visível 1080x1920 (center.y=%.1f)" % box_rect.get_center().y)

	var cancel_del_btn: Button = del_box.find_child("CancelDeleteSaveButton", true, false) as Button
	t.assert_true(cancel_del_btn != null, "Pop-up centralizado deve expor botão CANCELAR")
	cancel_del_btn.pressed.emit()
	await tree.process_frame
	t.assert_false(del_overlay.visible, "Clicar em CANCELAR deve fechar o pop-up centralizado")
	t.assert_true(SaveManagerScript.has_save(temp_del_save), "Cancelar exclusão deve manter o arquivo de save intacto")

	del_save_btn.pressed.emit()
	await tree.process_frame
	var confirm_del_btn2: Button = del_box.find_child("ConfirmDeleteSaveButton", true, false) as Button
	confirm_del_btn2.pressed.emit()
	await tree.process_frame
	t.assert_false(del_overlay.visible, "Confirmar exclusão deve fechar o pop-up centralizado")
	t.assert_false(SaveManagerScript.has_save(temp_del_save), "Confirmar exclusão no pop-up deve apagar o save")
	ux_sm.call("close_modal")
	await tree.process_frame
	_cleanup_temp_save(temp_del_save)
	_cleanup_temp_save("user://saves/test_centered_del_settings.json")

	# =========================================================================
	# 6. CONSELHEIRO 2026+ (free_candidacy), EXPANSÃO GRADATIVA, ALERTA DE INVASÃO & ABA PAÍS
	# =========================================================================
	var ux_fm: Control = ux_main.get("_free_mode_shell") as Control
	var ux_adv2: Control = ux_main.get("_advisor_overlay") as Control
	var ux_set2: RefCounted = ux_main.get("settings") as RefCounted
	if ux_adv2 != null:
		ux_adv2.call("open_help_for_screen", "free_candidacy", ux_set2, null)
		await tree.process_frame
		var speech_lbl: Label = ux_adv2.find_child("AdvisorSpeechLabel", true, false) as Label
		var fc_txt: String = str(ux_adv2.get("_full_text"))
		t.assert_true(speech_lbl != null and fc_txt.find("2026") != -1 and fc_txt.find("1938") == -1, "Roteiro free_candidacy do Modo Livre deve falar de 2026 e jamais mencionar 1938")
		ux_adv2.call("_close_overlay")
		await tree.process_frame

	# Testa ausência do botão 'EXPANDIR PAINEL', alça progressiva e expansão gradual da gaveta
	var old_exp_btn: Node = ux_fm.find_child("FreeModeExpandDrawerBtn", true, false)
	var grabber: Control = ux_fm.find_child("FreeModeSheetGrabber", true, false) as Control
	var drawer_p: PanelContainer = ux_fm.find_child("FreeModeTerritoryDrawer", true, false) as PanelContainer
	t.assert_true(old_exp_btn == null, "Botão 'EXPANDIR PAINEL' deve ter sido removido do Modo Livre")
	t.assert_true(grabber != null and drawer_p != null, "Alça progressiva FreeModeSheetGrabber e gaveta devem existir")
	ux_fm.call("set_sheet_expand_ratio", 0.0, true)
	var h_collapsed: float = drawer_p.custom_minimum_size.y
	ux_fm.call("set_sheet_expand_ratio", 0.5, true)
	var h_mid: float = drawer_p.custom_minimum_size.y
	ux_fm.call("set_sheet_expand_ratio", 1.0, true)
	var h_full: float = drawer_p.custom_minimum_size.y
	t.assert_true(h_collapsed < h_mid and h_mid < h_full, "Gaveta do Modo Livre deve expandir progressivamente (%.0f < %.0f < %.0f)" % [h_collapsed, h_mid, h_full])
	ux_fm.call("set_sheet_expand_ratio", 0.0, true)

	# Testa banner destacado de invasão (atacando e sendo invadido)
	ux_fm.call("_select_tab", "map")
	await tree.process_frame
	var war_banner: Control = ux_fm.find_child("FreeModeActiveWarBanner", true, false) as Control
	t.assert_true(war_banner != null and not war_banner.visible, "Banner de invasão deve ficar oculto em tempo de paz")
	var live_st2: RefCounted = ux_fm.get("state") as RefCounted
	if live_st2 != null:
		live_st2.active_wars.append({
			"id": "war_test_def",
			"attacker_id": "usa",
			"defender_id": live_st2.player_country_id,
			"target_territory_id": live_st2.player_country_id,
			"attacker_divisions": 6,
			"progress": -18.0,
			"last_delta": 7.0,
			"status": "active"
		})
		ux_fm.call("refresh_all")
		await tree.process_frame
		var alert_title: Label = ux_fm.find_child("FreeWarAlertTitle", true, false) as Label
		t.assert_true(war_banner.visible and alert_title != null and alert_title.text.find("SENDO INVADIDO") != -1, "Quando atacado, banner vermelho deve exibir claramente 'SENDO INVADIDO'")
		live_st2.active_wars.clear()
		ux_fm.call("refresh_all")
		await tree.process_frame

	# Testa paridade da aba País do Modo Livre (Balanço Fiscal, Pilares e Controles -5%/+5% por setor)
	ux_fm.call("_select_tab", "country")
	await tree.process_frame
	var fm_fiscal: Control = ux_fm.find_child("FiscalForecastCard", true, false) as Control
	var fm_pillars: Control = ux_fm.find_child("PillarsForecastCard", true, false) as Control
	var fm_budget_card: Control = ux_fm.find_child("FreeBudgetAllocationCard", true, false) as Control
	var fm_def_plus: Button = ux_fm.find_child("FreeBudgetPlus_defense", true, false) as Button
	t.assert_true(fm_fiscal != null and fm_pillars != null and fm_budget_card != null and fm_def_plus != null, "Aba País do Modo Livre deve exibir FiscalForecastCard, PillarsForecastCard e controles orçamentários por setor")
	if live_st2 != null and fm_def_plus != null:
		var def_before: int = int(live_st2.budget.get("defense", 25))
		fm_def_plus.pressed.emit()
		await tree.process_frame
		var def_after: int = int(live_st2.budget.get("defense", 25))
		var b_sum: int = int(live_st2.budget.get("defense", 0)) + int(live_st2.budget.get("industry", 0)) + int(live_st2.budget.get("health", 0)) + int(live_st2.budget.get("science", 0))
		t.assert_true(def_after == def_before + 5 and b_sum == 100, "Botão +5%% Defesa na aba País deve atualizar o orçamento mantendo soma=100%% (antes=%d, depois=%d, soma=%d)" % [def_before, def_after, b_sum])
	ux_fm.call("_select_tab", "map")
	await tree.process_frame

	# Agora testa SALVAR E SAIR PARA O MENU INICIAL a partir do Menu de Pausa do Modo Livre
	fm_menu_btn.pressed.emit()
	await tree.process_frame
	p_exit_btn.pressed.emit()
	await tree.process_frame
	await tree.process_frame
	t.assert_true(ux_ts.visible, "Clicar em SALVAR E SAIR PARA O MENU INICIAL no Menu do Modo Livre deve salvar e voltar à TitleScreen")

	tree.root.remove_child(ux_main)
	ux_main.queue_free()
	await tree.process_frame

	if had_fm_backup2:
		var fmb: FileAccess = FileAccess.open(FreeModeStateScript.DEFAULT_SAVE_PATH, FileAccess.WRITE)
		if fmb != null:
			fmb.store_buffer(fm_backup2_bytes)
			fmb.close()
	else:
		_cleanup_temp_save(FreeModeStateScript.DEFAULT_SAVE_PATH)

	if had_real_settings:
		var rsf: FileAccess = FileAccess.open("user://settings.json", FileAccess.WRITE)
		if rsf != null:
			rsf.store_buffer(real_settings_bytes)
			rsf.close()
	else:
		_cleanup_temp_save("user://settings.json")


static func _collect_texts(node: Node) -> String:
	var acc: String = ""
	if node is Label:
		acc += (node as Label).text + "\n"
	elif node is Button:
		acc += (node as Button).text + "\n"
	for ch: Node in node.get_children():
		acc += _collect_texts(ch)
	return acc


static func _count_icon_textures(node: Node) -> int:
	var cnt: int = 0
	if node is TextureRect:
		var tr: TextureRect = node as TextureRect
		if tr.texture != null:
			var rpath: String = tr.texture.resource_path
			if rpath.ends_with("icon.png") or rpath.ends_with("emblem_halo.png"):
				cnt += 1
	for ch: Node in node.get_children():
		cnt += _count_icon_textures(ch)
	return cnt


static func _count_small_fonts(node: Node, min_px: int) -> int:
	var bad: int = 0
	if node is Label:
		var l: Label = node as Label
		if l.has_theme_font_size_override("font_size") and l.get_theme_font_size("font_size") < min_px:
			bad += 1
	elif node is Button:
		var b: Button = node as Button
		if b.has_theme_font_size_override("font_size") and b.get_theme_font_size("font_size") < min_px:
			bad += 1
	for ch: Node in node.get_children():
		bad += _count_small_fonts(ch, min_px)
	return bad


static func _is_inside_scroll_container(node: Node) -> bool:
	var cur: Node = node.get_parent() if node != null else null
	while cur != null:
		if cur is ScrollContainer:
			return true
		cur = cur.get_parent()
	return false


static func _cleanup_temp_save(path: String) -> void:
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
