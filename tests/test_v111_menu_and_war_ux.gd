class_name TestV111MenuAndWarUx
extends RefCounted
## Suíte 22: menus de entrada, abertura, carregamento e partidas salvas; salvamentos por ocasião,
## realocação de divisões em frentes ativas, indicador de avanço, paz negociada e favorabilidade.

const MainScene = preload("res://scenes/main.tscn")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const OpeningSequenceScript = preload("res://scenes/ui/opening_sequence.gd")
const LoadingScreenScript = preload("res://scenes/ui/loading_screen.gd")
const SavesScreenScript = preload("res://scenes/ui/saves_screen.gd")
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
	# 1. MENUS DE ENTRADA, ABERTURA, CARREGAMENTO E PARTIDAS SALVAS
	# =========================================================================
	var host: Control = Control.new()
	host.size = Vector2(1080.0, 1920.0)
	tree.root.add_child(host)

	var ts: Control = TitleScreenScript.new()
	ts.size = Vector2(1080.0, 1920.0)
	host.add_child(ts)
	await tree.process_frame

	t.assert_eq(TitleScreenScript.APP_VERSION_LABEL, "v1.2.1", "Versão oficial deve ser v1.2.1")
	t.assert_eq(TitleScreenScript.DEVELOPER_CREDITS, "Desenvolvido por Alexandre Hackbardt Bolsoni", "Crédito oficial do desenvolvedor deve ser Alexandre Hackbardt Bolsoni")

	# Três menus: principal, Modo História e Modo Livre, cada um em sua página.
	var story_tap: Button = ts.find_child("OpenStoryMenuButton", true, false) as Button
	var free_tap: Button = ts.find_child("OpenFreeMenuButton", true, false) as Button
	var settings_btn: Button = ts.find_child("OpenSettingsButton", true, false) as Button
	t.assert_true(story_tap != null and free_tap != null and settings_btn != null, "Menu principal deve oferecer Modo História, Modo Livre e Configurações")
	t.assert_true(story_tap.get_global_rect().end.y <= free_tap.get_global_rect().position.y + 1.0, "As áreas de toque dos dois modos não podem se sobrepor")
	t.assert_true(free_tap.get_global_rect().end.y <= settings_btn.get_global_rect().position.y + 1.0, "A área do Modo Livre não pode cobrir Configurações")
	t.assert_eq(str(ts.get("page")), "main", "O jogo deve abrir no menu principal")
	story_tap.pressed.emit()
	t.assert_eq(str(ts.get("page")), "story", "Tocar em Modo História deve abrir o menu dele")
	t.assert_true(bool(ts.call("handle_back")) and str(ts.get("page")) == "main", "Voltar no menu do modo deve retornar ao principal")
	t.assert_false(bool(ts.call("handle_back")), "No menu principal, Voltar segue para a confirmação de saída")
	free_tap.pressed.emit()
	t.assert_eq(str(ts.get("page")), "free", "Tocar em Modo Livre deve abrir o menu dele")

	var career_cont_btn: Button = ts.find_child("ContinueCareerButton", true, false) as Button
	var fm_cont_btn: Button = ts.find_child("ContinueFreeModeButton", true, false) as Button
	var fired: Array[String] = []
	ts.connect("new_career_requested", func() -> void: fired.append("new_story"))
	ts.connect("continue_career_requested", func() -> void: fired.append("continue_story"))
	ts.connect("free_mode_requested", func() -> void: fired.append("new_free"))
	ts.connect("continue_free_mode_requested", func() -> void: fired.append("continue_free"))

	# Sem partida salva, o botão grande começa uma nova; com partida, continua.
	ts.call("refresh_save_state", {"exists": false}, null, {"exists": false})
	career_cont_btn.pressed.emit()
	fm_cont_btn.pressed.emit()
	t.assert_eq(career_cont_btn.text + "/" + fm_cont_btn.text, "Começar/Começar", "Sem partida salva, os dois modos oferecem Começar")
	ts.call(
		"refresh_save_state",
		{"exists": true, "country_id": "bra", "country_name": "Brasil", "era": 2, "turn": 14, "date_label": "1964 T2"},
		null,
		{"exists": true, "country_id": "jpn", "country_name": "Japão", "turn": 6, "date_label": "2027 T2", "territories_owned": 1}
	)
	career_cont_btn.pressed.emit()
	fm_cont_btn.pressed.emit()
	t.assert_eq(career_cont_btn.text + "/" + fm_cont_btn.text, "Continuar/Continuar", "Com partida salva, os dois modos oferecem Continuar")
	t.assert_eq(",".join(PackedStringArray(fired)), "new_story,new_free,continue_story,continue_free", "O botão grande deve começar ou continuar conforme a partida salva")
	t.assert_eq((ts.find_child("CareerCountryLabel", true, false) as Label).text, "Brasil", "O menu do Modo História mostra o país da partida")
	t.assert_eq((ts.find_child("CareerMetaLabel", true, false) as Label).text, "Guerra Fria, 2º trimestre de 1964", "O menu do Modo História mostra a era e a data")
	t.assert_eq((ts.find_child("FreeCountryLabel", true, false) as Label).text, "Japão", "O menu do Modo Livre mostra o país da partida")

	# O fundo acompanha o país, e cada um dos nove tem a sua cena.
	for story_cid: String in ["bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn", "jpn"]:
		ts.call("refresh_save_state", {"exists": true, "country_id": story_cid, "country_name": "União Soviética", "era": 1, "date_label": "1938 T1"}, null, {"exists": false})
		t.assert_eq(str(ts.call("_story_scene_path")), "res://assets/menu/map/historia_%s.webp" % story_cid, "O fundo do Modo História deve ser o país da partida (%s)" % story_cid)

	# Tudo cabe em telas curtas e compridas, e só a página aberta ocupa memória.
	for test_h: float in [1920.0, 2160.0, 2400.0]:
		ts.size = Vector2(1080.0, test_h)
		await tree.process_frame
		await tree.process_frame
		for page_id: String in ["main", "story", "free"]:
			ts.call("show_page", page_id)
			await tree.process_frame
			await tree.process_frame
			for b_v: Node in ts.find_children("*", "Button", true, false):
				var bt: Button = b_v as Button
				if bt.is_visible_in_tree():
					var r: Rect2 = bt.get_global_rect()
					t.assert_true(r.position.x >= -1.0 and r.position.y >= -1.0 and r.end.x <= 1081.0 and r.end.y <= test_h + 1.0, "%s deve caber em 1080x%d (%s)" % [bt.name, int(test_h), str(r)])
					t.assert_true(minf(r.size.x, r.size.y) >= 120.0, "%s deve ter área de toque de pelo menos 120 px (%s)" % [bt.name, str(r.size)])
		ts.call("show_page", "story")
		await tree.process_frame
		var long_name: Label = ts.find_child("CareerCountryLabel", true, false) as Label
		var used: float = long_name.get_theme_font("font").get_string_size(long_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, long_name.get_theme_font_size("font_size")).x
		t.assert_true(used <= long_name.size.x + 1.0, "União Soviética deve caber em uma linha (%.0f de %.0f)" % [used, long_name.size.x])
	ts.call("show_page", "story")
	t.assert_true(str((ts.get("_main_story_bg") as TextureRect).get("image_path")).is_empty(), "Ao sair do menu principal, as cenas dele devem sair da memória")
	t.assert_eq(_count_small_fonts(ts, 22), 0, "Menus de entrada devem manter todas as fontes >= 22 px")

	# Abertura: passa pelas nove cenas, termina na cena final e avisa quando acaba.
	var opening: Control = OpeningSequenceScript.new()
	host.add_child(opening)
	opening.set_process(false)
	await tree.process_frame
	var ended: Array[int] = []
	opening.connect("finished", func() -> void: ended.append(1))
	for _i: int in range(200):
		opening.call("advance", 0.05)
		if _i % 10 == 0:
			await tree.process_frame
	t.assert_false(bool(opening.call("is_in_final")), "Aos 10 segundos a abertura ainda mostra os veículos")
	for _j: int in range(80):
		opening.call("advance", 0.05)
		if _j % 10 == 0:
			await tree.process_frame
	t.assert_true(bool(opening.call("is_in_final")) and ended.is_empty(), "A abertura deve parar na cena final e esperar o toque")
	opening.call("finish")
	opening.call("finish")
	t.assert_eq(ended.size(), 1, "A abertura deve terminar uma vez só")

	# Primeira coisa na tela: enquanto o jogo é lido, o toque leva à cena final e espera ali.
	var first: Control = OpeningSequenceScript.new()
	first.set("game_ready", false)
	host.add_child(first)
	first.set_process(false)
	var entered: Array = []
	first.connect("finished", func() -> void: entered.append(1))
	var tap: InputEventMouseButton = InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	first.call("_gui_input", tap)
	first.call("_gui_input", tap)
	var enter_lbl: Control = first.find_child("FinalEnter", true, false) as Control
	t.assert_true(bool(first.call("is_in_final")) and entered.is_empty() and not enter_lbl.visible, "Com o jogo ainda sendo lido, o toque só pula para a cena final")
	first.set("game_ready", true)
	t.assert_true(enter_lbl.visible, "Com o jogo pronto, a cena final convida a entrar")
	first.call("_gui_input", tap)
	t.assert_eq(entered.size(), 1, "Com o jogo pronto, o toque entra")
	first.free()

	# Carregamento: a barra nunca volta.
	var loading: Control = LoadingScreenScript.new()
	host.add_child(loading)
	await tree.process_frame
	loading.call("open_full", "Brasil, 1938", "Preparando o mapa")
	loading.call("set_progress", 0.8)
	loading.call("set_progress", 0.3)
	t.assert_eq(float(loading.get("_target")), 0.8, "A barra de carregamento não pode andar para trás")
	loading.call("open_small", "Mudando a imagem", "Leva alguns segundos", 2)
	t.assert_true(loading.visible and (loading.find_child("SmallLoading", true, false) as Control).visible, "O aviso pequeno deve abrir por cima da tela")
	loading.call("close")
	t.assert_false(loading.visible, "O carregamento deve fechar")

	# Partidas salvas: apagar pede confirmação e só apaga o modo escolhido.
	var saves: Control = SavesScreenScript.new()
	host.add_child(saves)
	await tree.process_frame
	var erased: Array[String] = []
	saves.connect("delete_story_requested", func() -> void: erased.append("story"))
	saves.connect("delete_free_requested", func() -> void: erased.append("free"))
	saves.call("open_screen", {"exists": true, "country_name": "Brasil", "date_label": "1962 T3", "turn": 98}, {"exists": true, "country_name": "Japão", "date_label": "2026 T4", "turn": 12})
	(saves.find_child("DeleteFreeSaveButton", true, false) as Button).pressed.emit()
	t.assert_true(erased.is_empty() and (saves.find_child("DeleteSaveConfirm", true, false) as Control).visible, "Apagar deve pedir confirmação antes")
	(saves.find_child("KeepSaveButton", true, false) as Button).pressed.emit()
	t.assert_true(erased.is_empty(), "Manter a partida não pode apagar nada")
	(saves.find_child("DeleteFreeSaveButton", true, false) as Button).pressed.emit()
	(saves.find_child("DeleteSaveForeverButton", true, false) as Button).pressed.emit()
	t.assert_eq(",".join(PackedStringArray(erased)), "free", "Confirmar deve apagar só a partida escolhida")
	t.assert_eq(_count_small_fonts(saves, 22), 0, "Partidas salvas deve manter todas as fontes >= 22 px")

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

	fm_shell.selected_territory_id = "bra"
	fm_shell.call("refresh_all")
	t.assert_true(_collect_texts(fm_shell._sheet).find("Brasil contra Bolívia") != -1, "Em guerra, a gaveta do seu país deve abrir com a frente em curso")
	fm_shell.selected_territory_id = "bol"
	fm_shell.call("refresh_all")

	var bilat_t_lbl: Label = fm_shell.find_child("FreeBilateralTensionLabel", true, false) as Label
	var bilat_f_lbl: Label = fm_shell.find_child("FreeBilateralFavorabilityLabel", true, false) as Label
	t.assert_true(bilat_t_lbl != null and bilat_f_lbl != null, "Gaveta de território estrangeiro deve exibir medidores de Tensão Bilateral e Favorabilidade")

	var trend_adv: Label = fm_shell.find_child("FreeWarTrendLabel_" + wid, true, false) as Label
	t.assert_true(trend_adv != null and trend_adv.text == "Avançando", "Frente com delta favorável ao jogador deve exibir 'Avançando' (atual='%s')" % (trend_adv.text if trend_adv != null else ""))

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
	t.assert_true(trend_ret != null and trend_ret.text == "Recuando", "Frente com delta adverso ao jogador deve exibir 'Recuando' (atual='%s')" % (trend_ret.text if trend_ret != null else ""))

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
	fm_shell._intrigue_modal.call("close")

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
	t.assert_true(save_exit_on_title == null or not save_exit_on_title.visible, "Fora de campanha ativa, SaveAndExitToMenuButton deve permanecer oculto em Configurações")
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
		var pm: Control = story_main.get("_pause_menu") as Control
		t.assert_true(pm != null and pm.visible, "Botão do menu abre o menu do jogo")
		pm.call("close_menu", true)
		await tree.process_frame

	# 4B. Abrir Configurações durante o Modo História -> exibe "SALVAR E SAIR PARA O MENU" + "SALVAR CAMPANHA E SAIR PARA O MENU"
	story_main.call("_open_settings_modal")
	await tree.process_frame
	var save_exit_btn: Button = sm_ctrl.find_child("SaveAndExitToMenuButton", true, false) as Button
	var save_list_btn: Button = sm_ctrl.find_child("DeleteSaveButton", true, false) as Button
	var close_set_btn: Button = sm_ctrl.find_child("CloseSettingsButton", true, false) as Button
	t.assert_true(save_exit_btn != null and save_exit_btn.visible, "Durante o Modo História, Configurações deve exibir o botão fixo 'SALVAR E SAIR PARA O MENU'")
	t.assert_true(save_list_btn != null and save_list_btn.visible, "Ajustes oferece apagar a partida")
	t.assert_true(close_set_btn != null and close_set_btn.text == "Voltar ao jogo", "Durante a partida, o botão diz Voltar ao jogo")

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

	# O Conselheiro agora se chama pelo menu da partida.
	ux_fm_shell.call("open_pause_menu")
	var fm_advisor_btn: Button = ux_fm_shell.find_child("PauseAdvisorButton", true, false) as Button
	t.assert_true(fm_advisor_btn != null, "O menu do Modo Livre deve oferecer o Conselheiro")
	fm_advisor_btn.pressed.emit()
	await tree.process_frame
	t.assert_true(ux_adv.visible, "Pedir o Conselheiro no Modo Livre deve abrir o Conselheiro de Estado-Maior sob demanda")
	ux_adv.call("_close_overlay")
	await tree.process_frame

	# Botão MENU no Modo Livre -> Abre Menu Interno de Pausa (NÃO sai direto para a TitleScreen!)
	ux_fm_shell.set("_clock_paused", false)
	var fm_menu_btn: Button = ux_fm_shell.find_child("TopMenuButton", true, false) as Button
	t.assert_true(fm_menu_btn != null, "As três linhas do menu devem existir no topo do Modo Livre")
	fm_menu_btn.pressed.emit()
	await tree.process_frame

	var pause_modal: Control = ux_fm_shell.find_child("FreeModePauseMenuModal", true, false) as Control
	var ux_ts: Control = ux_main.get("_title_screen") as Control
	t.assert_true(pause_modal != null and pause_modal.visible, "Clicar em MENU no Modo Livre deve abrir o Menu Interno de Pausa (FreeModePauseMenuModal)")
	t.assert_true(ux_fm_shell.visible and not ux_ts.visible, "Clicar em MENU no Modo Livre NÃO deve encerrar a partida nem enviar direto à TitleScreen")
	t.assert_true(bool(ux_fm_shell.call("is_clock_paused")), "Abrir o Menu da Partida no Modo Livre deve pausar automaticamente o relógio")

	var p_cont_btn: Button = pause_modal.find_child("PauseContinueButton", true, false) as Button
	var p_set_btn: Button = pause_modal.find_child("PauseSettingsButton", true, false) as Button
	var p_exit_btn: Button = pause_modal.find_child("PauseSaveExitButton", true, false) as Button
	t.assert_true(p_cont_btn != null and p_set_btn != null and p_exit_btn != null, "Menu de Pausa do Modo Livre deve oferecer Continuar, Configurações e Salvar e Sair")

	p_cont_btn.pressed.emit()
	await tree.process_frame
	t.assert_false(pause_modal.visible, "Clicar em CONTINUAR PARTIDA deve fechar o menu de pausa mantendo o jogador no Modo Livre")

	fm_menu_btn.pressed.emit()
	await tree.process_frame
	p_set_btn = pause_modal.find_child("PauseSettingsButton", true, false) as Button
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
	t.assert_true(box_rect.position.y >= 120.0 and box_rect.end.y <= 1921.0, "Confirmação de exclusão deve aparecer inteira na tela 1080x1920 (center.y=%.1f)" % box_rect.get_center().y)

	var cancel_del_btn: Button = del_box.find_child("CancelDeleteSaveButton", true, false) as Button
	t.assert_true(cancel_del_btn != null, "Pop-up centralizado deve expor botão CANCELAR")
	cancel_del_btn.pressed.emit()
	await tree.process_frame
	t.assert_false(del_overlay.visible, "Clicar em CANCELAR deve fechar o pop-up centralizado")
	t.assert_true(SaveManagerScript.has_save(temp_del_save), "Cancelar exclusão deve manter o arquivo de save intacto")

	del_save_btn.pressed.emit()
	await tree.process_frame
	var confirm_del_btn2: Button = ux_sm.find_child("ConfirmDeleteSaveButton", true, false) as Button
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

	# A gaveta é a mesma do Modo História: fechada mostra o resumo, aberta mostra as opções.
	ux_fm.call("_select_tab", "map")
	await tree.process_frame
	var drawer_p: PanelContainer = ux_fm.find_child("FreeModeTerritoryDrawer", true, false) as PanelContainer
	t.assert_true(drawer_p != null and ux_fm.find_child("SheetDragHandleZone", true, false) != null, "Gaveta e alça de arrastar devem existir")
	drawer_p.call("set_sheet_expanded", false)
	var h_closed: float = drawer_p.custom_minimum_size.y
	drawer_p.call("set_sheet_expanded", true)
	var h_open: float = drawer_p.custom_minimum_size.y
	t.assert_true(h_open > h_closed + 120.0, "A gaveta do Modo Livre deve crescer ao abrir (%.0f para %.0f)" % [h_closed, h_open])
	drawer_p.call("set_sheet_expanded", false)

	# Testa banner destacado de invasão (atacando e sendo invadido)
	ux_fm.call("_select_tab", "map")
	await tree.process_frame
	var war_strip: Button = ux_fm.find_child("WarningStripButton", true, false) as Button
	t.assert_true(war_strip != null and not war_strip.visible, "Aviso de invasão deve ficar oculto em tempo de paz")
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
		t.assert_true(_collect_texts(drawer_p).find("Você está sendo invadido") != -1, "Quando atacado, a gaveta deve dizer 'Você está sendo invadido'")
		ux_fm.set("selected_territory_id", "jpn")
		ux_fm.call("refresh_all")
		t.assert_true(war_strip.visible and war_strip.text.find("está invadindo você") != -1, "Olhando para outro país, o aviso de invasão aparece no topo")
		ux_fm.set("selected_territory_id", live_st2.player_country_id)
		live_st2.active_wars.clear()
		ux_fm.call("refresh_all")
		await tree.process_frame

	# Testa paridade da aba País do Modo Livre (Balanço Fiscal, Pilares e Controles -5%/+5% por setor)
	ux_fm.call("_select_tab", "country")
	await tree.process_frame
	var fm_fiscal: Control = ux_fm.find_child("FiscalForecastCard", true, false) as Control
	var fm_pillars: Control = ux_fm.find_child("PillarsForecastCard", true, false) as Control
	var fm_budget: Control = ux_fm.find_child("BudgetBar", true, false) as Control
	t.assert_true(fm_fiscal != null and fm_pillars != null and fm_budget != null, "Aba País do Modo Livre deve exibir caixa, pilares e a barra de orçamento")
	if live_st2 != null and fm_budget != null:
		var def_before: int = int(live_st2.budget.get("defense", 25))
		fm_budget.emit_signal("changed", {"defense": def_before + 5, "industry": 20, "health": 25, "science": 100 - 45 - def_before - 5})
		await tree.process_frame
		var b_sum: int = int(live_st2.budget.get("defense", 0)) + int(live_st2.budget.get("industry", 0)) + int(live_st2.budget.get("health", 0)) + int(live_st2.budget.get("science", 0))
		t.assert_true(int(live_st2.budget.get("defense", 25)) == def_before + 5 and b_sum == 100, "Arrastar a barra deve mudar o orçamento mantendo a soma em 100%% (soma=%d)" % b_sum)
	ux_fm.call("_select_tab", "map")
	await tree.process_frame

	# Agora testa SALVAR E SAIR PARA O MENU INICIAL a partir do Menu de Pausa do Modo Livre
	fm_menu_btn.pressed.emit()
	await tree.process_frame
	p_exit_btn = pause_modal.find_child("PauseSaveExitButton", true, false) as Button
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
