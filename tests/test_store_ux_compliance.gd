class_name TestStoreUxCompliance
extends RefCounted
## Suíte 20 — Conformidade de Lojas (UX Mobile, Botão Voltar Android, Ciclo de Vida,
## Licenças Open Source, Privacidade Offline e Higiene de Produção).

const MainScene = preload("res://scenes/main.tscn")
const AboutLicensesModalScript = preload("res://scenes/ui/about_licenses_modal.gd")
const SettingsModalScript = preload("res://scenes/ui/settings_modal.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const LoadingScreenScript = preload("res://scenes/ui/loading_screen.gd")


static func run(t: RefCounted, tree: SceneTree) -> void:
	# -------------------------------------------------------------------------
	# 1. DOCUMENTAÇÃO DE CONFORMIDADE PRESENTE
	# -------------------------------------------------------------------------
	t.assert_true(
		FileAccess.file_exists("res://docs/STORE_COMPLIANCE_BIBLE.md"),
		"docs/STORE_COMPLIANCE_BIBLE.md deve existir no repositório"
	)

	_test_brand(t, tree)

	# -------------------------------------------------------------------------
	# 2. ABOUT & LICENSES MODAL (CREDITOS, LICENCAS OPEN SOURCE, PRIVACIDADE, TIPOGRAFIA >= 22px, ZERO SCROLLBARS/EMOJIS)
	# -------------------------------------------------------------------------
	var about_modal: Control = AboutLicensesModalScript.new()
	tree.root.add_child(about_modal)
	await tree.process_frame

	var opened_urls: Array[String] = []
	about_modal.privacy_url_opened.connect(func(u: String) -> void: opened_urls.append(u))
	var closed_flag: Array[bool] = [false]
	about_modal.modal_closed.connect(func() -> void: closed_flag[0] = true)

	about_modal.call("open_modal", null, 1)
	await tree.process_frame

	t.assert_true(about_modal.visible, "AboutLicensesModal deve abrir visível sem erros")
	var priv_url: String = str(about_modal.call("get_privacy_policy_url"))
	t.assert_true(priv_url.begins_with("https://"), "PRIVACY_POLICY_URL deve ser um endereço HTTPS válido")

	var audit: Dictionary = {
		"small_fonts": [],
		"visible_scrollbars": [],
		"emojis": [],
		"all_text": []
	}
	for about_page: String in ["", "privacy", "licenses", "credits"]:
		about_modal.call("open_page", about_page)
		_audit_control_tree(about_modal, audit)

	t.assert_eq((audit["small_fonts"] as Array).size(), 0, "AboutLicensesModal não pode ter font_size < 22px (%s)" % [str(audit["small_fonts"])])
	t.assert_eq((audit["visible_scrollbars"] as Array).size(), 0, "AboutLicensesModal não pode exibir scrollbars nativas (%s)" % [str(audit["visible_scrollbars"])])
	t.assert_eq((audit["emojis"] as Array).size(), 0, "AboutLicensesModal deve ter 0 emojis Unicode (%s)" % [str(audit["emojis"])])

	var joined_text: String = "\n".join(PackedStringArray(audit["all_text"] as Array))
	for required_token: String in [
		"PROJETO HOLLOWAY",
		"1.2.1",
		"Alexandre Hackbardt Bolsoni",
		"Godot Engine",
		"MIT",
		"Phosphor Icons",
		"Natural Earth",
		"Domínio Público",
		"Inter",
		"Barlow Condensed",
		"JetBrains Mono",
		"SIL",
		"Política de Privacidade",
		"100% offline"
	]:
		t.assert_true(joined_text.findn(required_token) != -1, "AboutLicensesModal deve conter atribuição obrigatória: '%s'" % required_token)

	var url_ok: bool = bool(about_modal.call("open_privacy_policy_online"))
	t.assert_true(url_ok, "open_privacy_policy_online deve funcionar com segurança em modo headless")
	t.assert_eq(opened_urls.size(), 1, "Botão de Política de Privacidade deve emitir privacy_url_opened")

	about_modal.call("close_modal")
	t.assert_false(about_modal.visible, "close_modal deve ocultar AboutLicensesModal")
	t.assert_true(closed_flag[0], "close_modal deve emitir sinal modal_closed")

	tree.root.remove_child(about_modal)
	about_modal.queue_free()
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 3. SETTINGS MODAL -> BOTÃO SOBRE, LICENÇAS & PRIVACIDADE
	# -------------------------------------------------------------------------
	var settings_modal: Control = SettingsModalScript.new()
	tree.root.add_child(settings_modal)
	var sm: RefCounted = SettingsManagerScript.new()
	sm.graphics_quality = "medium"
	var about_req: Array[bool] = [false]
	settings_modal.about_licenses_requested.connect(func() -> void: about_req[0] = true)
	settings_modal.call("open_modal", sm, null)
	await tree.process_frame

	var about_btn: Button = settings_modal.find_child("OpenAboutLicensesButton", true, false) as Button
	t.assert_true(about_btn != null, "SettingsModal deve expor o botão OpenAboutLicensesButton")
	if about_btn != null:
		t.assert_true(about_btn.get_theme_font_size("font_size") >= 22, "Botão Sobre/Licenças deve ter font_size >= 22px")
		about_btn.pressed.emit()
		t.assert_true(about_req[0], "Clicar em OpenAboutLicensesButton deve emitir about_licenses_requested")

	tree.root.remove_child(settings_modal)
	settings_modal.queue_free()
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 4. MAIN: ROTEADOR DO BOTÃO VOLTAR ANDROID + CICLO DE VIDA (PAUSE / FOCUS / RESUME / AUDIO / AUTOSAVE)
	# -------------------------------------------------------------------------
	var main: Control = MainScene.instantiate() as Control
	tree.root.add_child(main)
	await tree.process_frame
	await tree.process_frame

	t.assert_false(tree.is_quit_on_go_back(), "SceneTree deve estar com quit_on_go_back = false para evitar fechamento abrupto no Android")

	# 4A. Title Screen -> Back abre confirmação de saída (nunca fecha sem confirmar)
	var r_title: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_title, "confirm_quit", "Botão Voltar na Tela Inicial deve abrir modal de confirmação de saída")
	var confirm_modal: Control = main.get("_confirm_nav_modal") as Control
	t.assert_true(confirm_modal != null, "ConfirmNavModal deve existir em Main")
	t.assert_true(confirm_modal != null and confirm_modal.visible, "ConfirmNavModal deve estar visível ao pedir saída")

	var r_close_confirm: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_close_confirm, "confirm_closed", "Segundo toque em Voltar deve fechar o modal de confirmação")
	t.assert_false(confirm_modal != null and confirm_modal.visible, "ConfirmNavModal deve fechar após segundo toque em Voltar")

	# 4B. Telas de Seleção -> Back volta ao Menu Inicial
	main.call("_show_nation_select")
	await tree.process_frame
	var r_ns: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_ns, "nav_back", "Back em NationSelect deve retornar ao Menu Inicial")
	t.assert_true((main.get("_title_screen") as Control).visible, "TitleScreen deve reaparecer após Back em NationSelect")

	main.call("_show_free_mode_select")
	await tree.process_frame
	var r_fms: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_fms, "nav_back", "Back em FreeModeNationSelect deve retornar ao Menu Inicial")
	t.assert_true((main.get("_title_screen") as Control).visible, "TitleScreen deve reaparecer após Back em FreeModeNationSelect")

	# 4C. Pilha global de modais (AboutLicensesModal sobre SettingsModal)
	main.call("_open_settings_modal")
	main.call("_open_about_licenses_modal")
	await tree.process_frame
	var main_about: Control = main.get("_about_licenses_modal") as Control
	var main_settings: Control = main.get("_settings_modal") as Control
	t.assert_true(main_about.visible and main_settings.visible, "AboutLicensesModal deve abrir acima de SettingsModal")

	var r_m1: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_m1, "modal_closed", "Back #1 deve fechar AboutLicensesModal primeiro")
	t.assert_false(main_about.visible, "AboutLicensesModal deve estar fechado")
	t.assert_true(main_settings.visible, "SettingsModal deve permanecer aberto sob AboutLicensesModal")

	var r_m2: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_m2, "modal_closed", "Back #2 deve fechar SettingsModal")
	t.assert_false(main_settings.visible, "SettingsModal deve estar fechado")

	# 4D. Modo História: AdvisorOverlay -> Abas -> Mapa -> Proteção de CrisisModal -> Confirmação de Saída ao Menu
	var st: RefCounted = GameStateScript.create_new("bra", main.get("catalog") as RefCounted, 202604)
	main.call("enter_campaign", st)
	await tree.process_frame

	var adv_overlay: Control = main.get("_advisor_overlay") as Control
	if adv_overlay != null and adv_overlay.visible:
		var r_adv_map: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
		t.assert_eq(r_adv_map, "modal_closed", "Back deve fechar AdvisorOverlay antes de navegar")
		t.assert_false(adv_overlay.visible, "AdvisorOverlay deve fechar no Back")

	main.call("_on_tab_selected", "workshop")
	t.assert_eq(str(main.get("active_tab")), "workshop", "Aba ativa deve mudar para workshop")
	if adv_overlay != null and adv_overlay.visible:
		var r_adv_ws: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
		t.assert_eq(r_adv_ws, "modal_closed", "Back na aba workshop fecha primeiro o AdvisorOverlay")
		t.assert_false(adv_overlay.visible, "AdvisorOverlay da aba workshop deve estar fechado")

	var r_tab: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_tab, "tab_map", "Back em aba secundária deve retornar para aba map")
	t.assert_eq(str(main.get("active_tab")), "map", "Aba ativa deve voltar para map")

	# Proteção de CrisisModal obrigatória vs boletim informativo
	var crisis_modal: Control = main.get("_crisis_modal") as Control
	crisis_modal.set("_modal_mode", "crisis")
	crisis_modal.visible = true
	var r_cr_block: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_cr_block, "decision_blocked", "Back com crise obrigatória aberta não pode descartar a decisão")
	t.assert_true(crisis_modal.visible, "CrisisModal obrigatória deve permanecer aberta")

	crisis_modal.set("_modal_mode", "bulletin")
	var r_cr_bul: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_cr_bul, "modal_closed", "Back em boletim informativo deve fechar o modal")
	t.assert_false(crisis_modal.visible, "Boletim informativo deve fechar no Back")

	# 4E. Ciclo de Vida Background/Pause/Resume: pausa relógio, silencia áudio sem alterar preferência, salva e mantém relógio pausado ao voltar
	var audio_mgr: RefCounted = main.get("_audio_mgr") as RefCounted
	audio_mgr.set("is_muted", false)
	audio_mgr.call("_sync_volumes")
	main.set("_clock_paused", false)

	var master_idx: int = AudioServer.get_bus_index(AudioManagerScript.BUS_MASTER)
	t.assert_false(AudioServer.is_bus_mute(master_idx), "Bus Master deve estar ativo antes de minimizar")

	var r_bg: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_PAUSED))
	t.assert_eq(r_bg, "background_paused", "NOTIFICATION_APPLICATION_PAUSED deve acionar pausa de background")
	t.assert_true(bool(main.get("_clock_paused")), "Relógio do Modo História deve pausar automaticamente em background")
	t.assert_true(bool(audio_mgr.call("is_background_paused")), "AudioManager deve marcar background_paused = true")
	t.assert_false(bool(audio_mgr.get("is_muted")), "Pausa de background não pode sobrescrever is_muted do usuário")
	t.assert_true(AudioServer.is_bus_mute(master_idx), "Bus Master deve ficar mudo enquanto app está em background")
	t.assert_true(SaveManagerScript.has_save(), "Autosave deve estar gravado ao entrar em background")

	var r_res: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_RESUMED))
	t.assert_eq(r_res, "background_resumed", "NOTIFICATION_APPLICATION_RESUMED deve restaurar estado de áudio")
	t.assert_false(bool(audio_mgr.call("is_background_paused")), "AudioManager deve limpar background_paused ao retomar")
	t.assert_false(AudioServer.is_bus_mute(master_idx), "Bus Master deve voltar ativo pois o usuário não estava no mudo")
	t.assert_true(bool(main.get("_clock_paused")), "Relógio semanal deve permanecer PAUSADO ao retomar para evitar ataques surpresa")

	# Verificar que se o usuário JÁ estava mudo, continuar mudo ao voltar do background
	audio_mgr.set("is_muted", true)
	audio_mgr.call("_sync_volumes")
	main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.assert_true(bool(audio_mgr.get("is_muted")), "Preferência de mudo do usuário deve ser preservada após focus out/in")
	t.assert_true(AudioServer.is_bus_mute(master_idx), "Bus Master deve permanecer mudo quando usuário configurou mudo")
	audio_mgr.set("is_muted", false)
	audio_mgr.call("_sync_volumes")

	# Back no Mapa do Modo História -> confirmação de volta ao Menu + confirmar volta ao TitleScreen
	var r_map_back: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_map_back, "pause_menu", "Back no mapa abre o menu do jogo")
	t.assert_true((main.get("_pause_menu") as Control).visible, "Menu do jogo deve abrir")
	(main.get("_pause_menu") as Control).emit_signal("save_and_exit_requested")
	await tree.process_frame
	t.assert_true((main.get("_title_screen") as Control).visible, "Confirmar retorno ao Menu deve abrir TitleScreen")

	# 4F. Modo Livre: Back stack + pausa de relógio em background
	var fm_shell: Control = main.call("_ensure_free_mode_shell") as Control
	var fm_state: RefCounted = FreeModeStateScript.create_new("bra", 202605)
	var fm_bridge: RefCounted = main.call("_build_free_mode_catalog_bridge", "bra") as RefCounted
	(main.get("_title_screen") as Control).visible = false
	fm_shell.call("enter_free_mode", fm_state, audio_mgr, fm_bridge)
	await tree.process_frame

	fm_shell.set("_clock_paused", false)
	main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.assert_true(bool(fm_shell.call("is_clock_paused")), "Relógio do Modo Livre deve pausar automaticamente em background/focus out")
	main.call("handle_lifecycle_notification", Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.assert_true(bool(fm_shell.call("is_clock_paused")), "Relógio do Modo Livre deve continuar pausado ao retomar")

	fm_shell.call("_select_tab", "cabinet")
	if adv_overlay != null and adv_overlay.visible:
		var r_adv_fm_cab: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
		t.assert_eq(r_adv_fm_cab, "modal_closed", "Back na aba cabinet do Modo Livre deve fechar primeiro o AdvisorOverlay")
		t.assert_false(adv_overlay.visible, "AdvisorOverlay da aba cabinet do Modo Livre deve fechar no Back")

	(fm_shell.get("_proposals_modal") as Control).visible = true
	var r_fm_mod: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_fm_mod, "modal_closed", "Back no Modo Livre deve fechar modal de Propostas aberto")
	t.assert_false((fm_shell.get("_proposals_modal") as Control).visible, "ProposalsModal deve estar fechado")

	var r_fm_tab: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_fm_tab, "tab_map", "Back em aba secundária do Modo Livre deve voltar à aba map")
	t.assert_eq(str(fm_shell.get("active_tab")), "map", "Aba ativa do Modo Livre deve ser map")
	if adv_overlay != null and adv_overlay.visible:
		var r_adv_fm_map: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
		t.assert_eq(r_adv_fm_map, "modal_closed", "Back na aba map do Modo Livre fecha primeiro o AdvisorOverlay")
		t.assert_false(adv_overlay.visible, "AdvisorOverlay da aba map do Modo Livre deve estar fechado")

	var r_fm_map: String = str(main.call("handle_lifecycle_notification", Node.NOTIFICATION_WM_GO_BACK_REQUEST))
	t.assert_eq(r_fm_map, "pause_menu", "Back na aba map do Modo Livre deve abrir o menu da partida, como no Modo História")
	(fm_shell.find_child("PauseSaveExitButton", true, false) as Button).pressed.emit()
	await tree.process_frame
	t.assert_true((main.get("_title_screen") as Control).visible, "Salvar e sair do Modo Livre deve voltar ao Menu Inicial")

	tree.root.remove_child(main)
	main.queue_free()
	await tree.process_frame

	# -------------------------------------------------------------------------
	# 5. AUDITORIA AUTOMATIZADA DE HIGIENE DE PRODUÇÃO (SCENES/ E DATA/)
	# -------------------------------------------------------------------------
	var hygiene_issues: Array[String] = []
	_scan_dir_hygiene("res://scenes", ".gd", hygiene_issues)
	_scan_dir_hygiene("res://data", ".json", hygiene_issues)
	t.assert_eq(
		hygiene_issues.size(),
		0,
		"Higiene de Produção deve ter 0 issues em scenes/ e data/ (encontrados: %s)" % [str(hygiene_issues.slice(0, 8))]
	)


static func _audit_control_tree(node: Node, audit: Dictionary) -> void:
	if node is ScrollContainer:
		var sc: ScrollContainer = node as ScrollContainer
		var h_ok: bool = (sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED or sc.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER)
		var v_ok: bool = (sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER or sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED)
		if not h_ok or not v_ok:
			(audit["visible_scrollbars"] as Array).append(sc.name)

	if node is Label:
		var l: Label = node as Label
		if l.has_theme_font_size_override("font_size") and l.get_theme_font_size("font_size") < 22:
			(audit["small_fonts"] as Array).append("%s:%d" % [l.name, l.get_theme_font_size("font_size")])
		if not l.text.is_empty():
			(audit["all_text"] as Array).append(l.text)
			if _contains_unicode_emoji(l.text):
				(audit["emojis"] as Array).append(l.name)
	elif node is Button:
		var b: Button = node as Button
		if b.has_theme_font_size_override("font_size") and b.get_theme_font_size("font_size") < 22:
			(audit["small_fonts"] as Array).append("%s:%d" % [b.name, b.get_theme_font_size("font_size")])
		if not b.text.is_empty():
			(audit["all_text"] as Array).append(b.text)
			if _contains_unicode_emoji(b.text):
				(audit["emojis"] as Array).append(b.name)
	elif node is RichTextLabel:
		var r: RichTextLabel = node as RichTextLabel
		if not r.text.is_empty():
			(audit["all_text"] as Array).append(r.text)
			if _contains_unicode_emoji(r.text):
				(audit["emojis"] as Array).append(r.name)

	for ch: Node in node.get_children():
		_audit_control_tree(ch, audit)


static func _contains_unicode_emoji(text: String) -> bool:
	for i: int in range(text.length()):
		var cp: int = text.unicode_at(i)
		if (cp >= 0x1F300 and cp <= 0x1FAFF) or (cp >= 0x2600 and cp <= 0x26FF) or (cp >= 0x2700 and cp <= 0x27BF):
			return true
	return false


static func _scan_dir_hygiene(dir_path: String, ext: String, issues: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if not fname.begins_with("."):
			var full_p: String = dir_path.path_join(fname)
			if d.current_is_dir():
				_scan_dir_hygiene(full_p, ext, issues)
			elif fname.ends_with(ext):
				_check_file_hygiene(full_p, ext, issues)
		fname = d.get_next()
	d.list_dir_end()


static func _check_file_hygiene(file_path: String, ext: String, issues: Array[String]) -> void:
	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()

	if _contains_unicode_emoji(raw):
		issues.append("EMOJI:%s" % file_path)

	var forbidden_phrases: Array[String] = [
		"lorem ipsum",
		"em breve",
		"google play",
		"app store",
		"play store",
		"versão beta",
		"versao beta"
	]

	var re_str: RegEx = RegEx.new()
	re_str.compile("\"((?:[^\"\\\\]|\\\\.)*)\"")

	var re_debug: RegEx = RegEx.new()
	re_debug.compile("\\bdebug\\b")

	var re_beta: RegEx = RegEx.new()
	re_beta.compile("\\bbeta\\b")

	var re_raw_placeholder: RegEx = RegEx.new()
	re_raw_placeholder.compile("\\{[a-zA-Z_][a-zA-Z0-9_]*\\}")

	var allow_template_file: bool = (
		file_path.ends_with("free_mode_debates.json")
		or file_path.ends_with("free_mode_storylets.json")
		or file_path.ends_with("free_mode_twists.json")
		or file_path.ends_with("neutrality_flashpoints.json")
		or file_path.ends_with("storylets.json")
		or file_path.ends_with("main.gd")
	)

	var lines: PackedStringArray = raw.split("\n")
	for li: int in range(lines.size()):
		var ln: String = lines[li]
		if ext == ".gd" and ln.strip_edges().begins_with("#"):
			continue
		var matches: Array[RegExMatch] = re_str.search_all(ln)
		for m: RegExMatch in matches:
			var lit: String = m.get_string(1)
			var low: String = lit.to_lower()
			for phrase: String in forbidden_phrases:
				if low.find(phrase) != -1:
					issues.append("FORBIDDEN(%s):%s:%d" % [phrase, file_path, li + 1])
			if re_debug.search(low) != null:
				issues.append("DEBUG:%s:%d" % [file_path, li + 1])
			if re_beta.search(low) != null and low.find("polo beta") == -1 and low.find("pole_beta") == -1:
				issues.append("BETA:%s:%d" % [file_path, li + 1])
			if not allow_template_file and re_raw_placeholder.search(lit) != null:
				issues.append("RAW_PLACEHOLDER:%s:%d:%s" % [file_path, li + 1, lit])


## Ícone, logos e selo: tudo que as telas pedem existe, e o ícone tem as camadas do Android.
static func _test_brand(t: RefCounted, tree: SceneTree) -> void:
	for item: Array in [["icon", 512], ["icon_192", 192], ["icon_foreground", 432], ["icon_background", 432], ["icon_monochrome", 432], ["icon_splash", 432]]:
		var tex: Texture2D = load("res://assets/%s.png" % str(item[0])) as Texture2D
		t.assert_true(tex != null and tex.get_width() == int(item[1]) and tex.get_height() == int(item[1]), "Ícone %s deve ser quadrado de %d px" % [str(item[0]), int(item[1])])
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	if not presets.is_empty():
		for layer: String in ["foreground", "background", "monochrome"]:
			t.assert_true(presets.contains("adaptive_%s_432x432=\"res://assets/icon_%s.png\"" % [layer, layer]), "O APK deve levar a camada %s do ícone" % layer)
	for asset: String in ["logo_letter_1", "logo_flat", "logo_flat_wide"]:
		var pic: TextureRect = BrandMarkScript.picture(asset, 100.0)
		t.assert_true(pic.texture != null, "Logo %s deve existir" % asset)
		pic.free()
	var loading: Control = LoadingScreenScript.new()
	tree.root.add_child(loading)
	for look: int in [1, 2, 3, BrandMarkScript.FREE_MODE_LOOK]:
		var mark: TextureRect = BrandMarkScript.seal(look, 50.0)
		t.assert_true(mark.texture != null, "Selo %d deve existir" % look)
		mark.free()
		loading.call("open_full", "Brasil", "Abrindo", 0, look)
		var logo: TextureRect = loading.find_child("LoadingLogo", true, false) as TextureRect
		t.assert_true(logo.texture != null and logo.texture.resource_path.ends_with("logo_stacked_%d.webp" % look), "O carregamento deve mostrar a logo da era %d" % look)
	loading.call("close")
	t.assert_true((loading.find_child("LoadingLogo", true, false) as TextureRect).texture == null, "Fechar o carregamento deve soltar a logo da memória")
	loading.queue_free()
