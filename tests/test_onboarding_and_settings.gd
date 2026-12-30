class_name TestOnboardingAndSettings
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")
const MainScene = preload("res://scenes/main.tscn")

const TEST_SETTINGS_PATH: String = "user://saves/test_settings_unit.json"
const TEST_SAVE_PATH: String = "user://saves/test_career_unit.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. Verify Era 1 Starting Year = 1938 across New Career and Candidacy Prologue
	var st_1938: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	t.assert_eq(st_1938.year, 1938, "Era 1 deve iniciar no ano pré-guerra de 1938")
	t.assert_eq(st_1938.get_date_label(), "1938 T1", "Rótulo inicial do Turno 1 deve ser 1938 T1")

	var cand_sess: Dictionary = CandidacySystemScript.start_candidacy("deu", catalog, 193801)
	for _step_i: int in range(5):
		var bal_choice: String = CandidacySystemScript.get_choice_id_for_stance(cand_sess, catalog, "balanced")
		CandidacySystemScript.answer_debate(cand_sess, catalog, bal_choice)
	var st_cand: RefCounted = CandidacySystemScript.finalize_into_game_state(cand_sess, catalog, 193801)
	t.assert_eq(st_cand.year, 1938, "Campanha iniciada após Prólogo Eleitoral deve começar em 1938")

	# 2. Verify SaveManager.peek_save_summary & delete_save
	SaveManagerScript.save_game(st_1938, TEST_SAVE_PATH)
	var summary: Dictionary = SaveManagerScript.peek_save_summary(catalog, TEST_SAVE_PATH)
	t.assert_true(bool(summary.get("exists", false)), "peek_save_summary deve detectar save existente")
	t.assert_eq(str(summary.get("country_name", "")), "Brasil", "peek_save_summary deve retornar nome do país salvo")
	t.assert_eq(int(summary.get("year", 0)), 1938, "peek_save_summary deve expor ano 1938")

	# 3. Verify SettingsManager persistence, graphics presets, audio channels & seen_advisor_screens
	var sm: RefCounted = SettingsManagerScript.new()
	sm.graphics_quality = "ultra"
	sm.music_volume = 0.40
	sm.sfx_volume = 0.65
	sm.voice_volume = 0.85
	sm.master_muted = false
	t.assert_true(sm.should_show_advisor("map"), "Conselheiro deve exibir dica na 1ª visita ao Mapa")
	sm.mark_advisor_seen("map", TEST_SETTINGS_PATH)
	t.assert_false(sm.should_show_advisor("map"), "Conselheiro não deve repetir dica já vista no Mapa")

	var sm_loaded: RefCounted = SettingsManagerScript.new()
	var lres: Dictionary = sm_loaded.load_settings(TEST_SETTINGS_PATH)
	t.assert_true(bool(lres.get("ok", false)) and bool(lres.get("existed", false)), "Configurações devem carregar de user://")
	t.assert_eq(sm_loaded.graphics_quality, "ultra", "Qualidade gráfica Ultra preservada no disco")
	var specs: Dictionary = sm_loaded.get_graphics_specs()
	t.assert_near(float(specs.get("scale", 0.0)), 1.5, 0.01, "Preset Ultra deve configurar teto seguro de VRAM 1.50x")
	t.assert_eq(int(specs.get("msaa", 0)), 2, "Preset Ultra deve configurar MSAA 4x (enum 2)")
	t.assert_near(sm_loaded.music_volume, 0.40, 0.01, "Volume de Música preservado")
	t.assert_near(sm_loaded.sfx_volume, 0.65, 0.01, "Volume de SFX preservado")
	t.assert_near(sm_loaded.voice_volume, 0.85, 0.01, "Volume de Voz preservado")
	t.assert_false(sm_loaded.should_show_advisor("map"), "Lista seen_advisor_screens preservada após reload")

	sm_loaded.reset_for_new_career(TEST_SETTINGS_PATH)
	t.assert_true(sm_loaded.should_show_advisor("map"), "reset_for_new_career deve reabilitar dicas do Conselheiro")

	# 4. Full Scene Verification: TitleScreen, AudioBuses, 3-Era Tracks, Unified Advisor '?' Button + 'Quero mais detalhes' on ALL 6 Screens
	var main: Control = MainScene.instantiate() as Control
	tree.root.add_child(main)
	await tree.process_frame

	var music_bus_idx: int = AudioServer.get_bus_index(AudioManagerScript.BUS_MUSIC)
	var sfx_bus_idx: int = AudioServer.get_bus_index(AudioManagerScript.BUS_SFX)
	var voices_bus_idx: int = AudioServer.get_bus_index(AudioManagerScript.BUS_VOICES)
	t.assert_true(music_bus_idx != -1, "AudioBus 'Music' deve estar registrado no AudioServer")
	t.assert_true(sfx_bus_idx != -1, "AudioBus 'SFX' deve estar registrado no AudioServer")
	t.assert_true(voices_bus_idx != -1, "AudioBus 'Voices' deve estar registrado no AudioServer")

	for era_wav: String in ["res://assets/music/era_1.wav", "res://assets/music/era_2.wav", "res://assets/music/era_3.wav"]:
		t.assert_true(ResourceLoader.exists(era_wav), "Faixa ambiental deve existir: %s" % era_wav)

	var main_audio: RefCounted = main.get("_audio_mgr") as RefCounted
	t.assert_eq(int(main_audio.get("current_era")), 1, "Tela Inicial deve carregar a trilha ambiental da Era 1")
	t.assert_true(bool(main_audio.call("set_era_music", 2, 0.0)), "Troca para trilha da Era 2 (Guerra Fria) deve ter sucesso")
	t.assert_eq(int(main_audio.get("current_era")), 2, "AudioManager deve registrar Era 2 ativa")
	t.assert_true(bool(main_audio.call("set_era_music", 3, 0.0)), "Troca para trilha da Era 3 (Guerra Tecnológica) deve ter sucesso")
	t.assert_eq(int(main_audio.get("current_era")), 3, "AudioManager deve registrar Era 3 ativa")
	main_audio.call("set_era_music", 1, 0.0)

	var main_settings: RefCounted = main.get("settings") as RefCounted
	main_settings.music_volume = 0.0
	main_settings.voice_volume = 0.85
	main_settings.master_muted = false
	main_audio.call("apply_settings", main_settings)
	t.assert_true(AudioServer.is_bus_mute(music_bus_idx), "Zerar volume de Música deve silenciar o bus Music")
	t.assert_false(AudioServer.is_bus_mute(voices_bus_idx), "Zerar Música não deve silenciar o bus Voices")
	main_settings.music_volume = 0.65
	main_audio.call("apply_settings", main_settings)
	t.assert_false(AudioServer.is_bus_mute(music_bus_idx), "Restaurar volume de Música deve reativar o bus Music")

	var title_screen: Control = main.get_node("TitleScreen") as Control
	var nation_select: Control = main.get_node("NationSelect") as Control
	var candidacy_screen: Control = main.get_node("CandidacyScreen") as Control
	var game_shell: Control = main.get_node("GameShell") as Control
	var advisor_overlay: Control = main.get_node("AdvisorLayer/AdvisorOverlay") as Control
	var settings_modal: Control = main.get_node("SettingsLayer/SettingsModal") as Control

	var adv_voice_player: AudioStreamPlayer = advisor_overlay.find_child("AdvisorVoicePlayer", true, false) as AudioStreamPlayer
	t.assert_true(adv_voice_player != null, "AdvisorOverlay deve possuir AudioStreamPlayer dedicado para vozes (.ogg)")
	t.assert_eq(str(adv_voice_player.bus), AudioManagerScript.BUS_VOICES, "AdvisorVoicePlayer deve usar o AudioBus 'Voices'")

	t.assert_true(title_screen.visible and not game_shell.visible, "Jogo deve abrir inicialmente na TitleScreen")

	# Mark screens as already seen, then verify Save Deletion in SettingsModal resets seen_advisor_screens!
	main_settings.skip_all_advisor_tips(TEST_SETTINGS_PATH)
	t.assert_false(main_settings.should_show_advisor("map"), "Pré-condição: dicas puladas antes da exclusão do save")

	settings_modal.call("open_modal", main_settings, null, TEST_SETTINGS_PATH, TEST_SAVE_PATH)
	t.assert_true(settings_modal.visible, "SettingsModal deve abrir ao solicitar Configurações")
	var del_btn: Button = settings_modal.find_child("DeleteSaveButton", true, false) as Button
	t.assert_true(del_btn != null and not del_btn.disabled, "Botão Excluir Save deve estar habilitado quando há save")
	del_btn.pressed.emit()
	var confirm_del_btn: Button = settings_modal.find_child("ConfirmDeleteSaveButton", true, false) as Button
	t.assert_true(confirm_del_btn != null, "Botão de confirmação dupla de exclusão deve existir")
	confirm_del_btn.pressed.emit()
	t.assert_false(SaveManagerScript.has_save(TEST_SAVE_PATH), "Confirmação dupla deve excluir o arquivo de save")
	t.assert_true(main_settings.should_show_advisor("map"), "Excluir save deve resetar automaticamente as dicas do Conselheiro")
	settings_modal.call("close_modal")
	t.assert_eq(settings_modal.mouse_filter, Control.MOUSE_FILTER_IGNORE, "SettingsModal fechado não pode bloquear cliques")

	# Skip tips again and verify clicking 'Nova Carreira' on TitleScreen ALSO resets seen_advisor_screens!
	main_settings.skip_all_advisor_tips(TEST_SETTINGS_PATH)
	t.assert_false(main_settings.should_show_advisor("candidacy"), "Pré-condição: dicas puladas antes de clicar em Nova Carreira")
	var new_career_btn: Button = title_screen.find_child("NewCareerButton", true, false) as Button
	new_career_btn.pressed.emit()
	await tree.process_frame
	t.assert_true(nation_select.visible and not title_screen.visible, "Nova Carreira deve abrir NationSelect")
	t.assert_true(main_settings.should_show_advisor("candidacy"), "Clicar em Nova Carreira deve resetar automaticamente seen_advisor_screens")
	_assert_unified_advisor_help_works(t, nation_select, "NationSelectHelpButton", advisor_overlay, "NationSelect")

	# Navigate NationSelect -> CandidacyScreen: verify AdvisorOverlay auto-show + '?' unified button + UI RepercussionBanner
	main.call("_on_open_candidacy_prologue", "bra")
	await tree.process_frame
	t.assert_true(candidacy_screen.visible, "CandidacyScreen deve abrir ao escolher país")
	t.assert_true(advisor_overlay.visible, "AdvisorOverlay deve subir automaticamente na 1ª visita à Eleição")
	t.assert_eq(str(advisor_overlay.call("get_current_line_id")), "adv_candidacy_01", "AdvisorOverlay deve carregar ID adv_candidacy_01 do JSON")
	var speech_lbl: Label = advisor_overlay.find_child("AdvisorSpeechLabel", true, false) as Label
	t.assert_contains(speech_lbl.text, "1938", "Fala do Conselheiro na Eleição deve contextualizar 1938")
	advisor_overlay.call("advance_or_close", true)
	t.assert_eq(str(advisor_overlay.call("get_current_line_id")), "adv_candidacy_02", "2ª fala da Eleição deve usar ID adv_candidacy_02")
	advisor_overlay.call("advance_or_close", true)
	t.assert_false(advisor_overlay.visible, "AdvisorOverlay deve fechar após concluir as falas da Eleição")
	t.assert_eq(advisor_overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "AdvisorOverlay fechado deve ter MOUSE_FILTER_IGNORE")
	_assert_unified_advisor_help_works(t, candidacy_screen, "CandidacyHelpButton", advisor_overlay, "CandidacyScreen")

	var ui_sess: Dictionary = candidacy_screen.get("_session") as Dictionary
	var ui_aus_id: String = CandidacySystemScript.get_choice_id_for_stance(ui_sess, catalog, "austere")
	CandidacySystemScript.answer_debate(ui_sess, catalog, ui_aus_id)
	candidacy_screen.call("_refresh_view", false)
	var rep_banner: Control = candidacy_screen.find_child("RepercussionBanner", true, false) as Control
	t.assert_true(rep_banner != null and rep_banner.visible, "Cartão do Debate 2 deve exibir RepercussionBanner após fala austera")

	# Enter Campaign (Map): verify AdvisorOverlay explains 'Recrutar +1 Divisão · 20$' + unified '?' button on Map
	main.enter_campaign(st_1938)
	await tree.process_frame
	t.assert_true(advisor_overlay.visible, "AdvisorOverlay deve subir na 1ª visita ao Mapa")
	advisor_overlay.call("advance_or_close", true)
	t.assert_eq(str(advisor_overlay.call("get_current_line_id")), "adv_map_02", "Fala de mobilização no Mapa deve usar ID adv_map_02")
	speech_lbl = advisor_overlay.find_child("AdvisorSpeechLabel", true, false) as Label
	t.assert_contains(speech_lbl.text, "$ 20M", "Conselheiro no Mapa deve explicar o custo em milhões de Recrutar +1 Divisão ($ 20M)")
	advisor_overlay.call("advance_or_close", true)
	t.assert_false(advisor_overlay.visible, "AdvisorOverlay no Mapa deve fechar ao concluir")

	var shown_again: bool = bool(advisor_overlay.call("try_show_for_screen", "map", main_settings))
	t.assert_false(shown_again, "Conselheiro não deve subir automaticamente na 2ª visita ao Mapa")

	main.call("_open_pause_menu")
	_assert_unified_advisor_help_works(t, main.get("_pause_menu") as Control, "PauseAdvisorButton", advisor_overlay, "Menu do jogo")

	# Test unified '?' button on CabinetTab, CountryTab, and WorkshopTab + Advisor auto-show
	var tabs_to_check: Array = [
		{"tab": "cabinet", "node_name": "CabinetTab", "btn_name": "CabinetHelpButton"},
		{"tab": "country", "node_name": "CountryTab", "btn_name": "CountryHelpButton"},
		{"tab": "workshop", "node_name": "WorkshopTab", "btn_name": "WorkshopHelpButton"}
	]
	for item_var: Variant in tabs_to_check:
		var item: Dictionary = item_var as Dictionary
		main.call("_on_tab_selected", str(item["tab"]))
		await tree.process_frame
		t.assert_true(advisor_overlay.visible, "AdvisorOverlay deve subir na 1ª visita à aba '%s'" % str(item["tab"]))
		advisor_overlay.call("advance_or_close", true)
		if advisor_overlay.visible:
			advisor_overlay.call("advance_or_close", true)
		var tab_ctrl: Control = main.find_child(str(item["node_name"]), true, false) as Control
		_assert_unified_advisor_help_works(t, tab_ctrl, str(item["btn_name"]), advisor_overlay, str(item["node_name"]))

	# Cleanup temporary unit test files
	for cleanup_p: String in [TEST_SETTINGS_PATH, "user://settings.json"]:
		if FileAccess.file_exists(cleanup_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cleanup_p))

	main.queue_free()
	await tree.process_frame


static func _assert_unified_advisor_help_works(
	t: RefCounted,
	screen_root: Control,
	btn_name: String,
	advisor_overlay: Control,
	screen_label: String
) -> void:
	var btn: Button = screen_root.find_child(btn_name, true, false) as Button
	t.assert_true(btn != null, "[%s] Botão '?' (%s) deve existir" % [screen_label, btn_name])
	if btn == null:
		return
	btn.pressed.emit()
	t.assert_true(advisor_overlay.visible, "[%s] Clicar em '?' deve chamar diretamente o Conselheiro (AdvisorOverlay)" % screen_label)
	t.assert_eq(advisor_overlay.mouse_filter, Control.MOUSE_FILTER_STOP, "[%s] Conselheiro aberto via '?' deve capturar entrada" % screen_label)

	var details_btn: Button = advisor_overlay.find_child("MoreDetailsButton", true, false) as Button
	t.assert_true(details_btn != null and details_btn.visible, "[%s] Botão 'Quero mais detalhes' deve estar visível no Conselheiro" % screen_label)
	var intro_id: String = str(advisor_overlay.call("get_current_line_id"))
	details_btn.pressed.emit()
	t.assert_true(bool(advisor_overlay.call("is_showing_details")), "[%s] Clicar em 'Quero mais detalhes' deve abrir camada aprofundada" % screen_label)
	var detail_id: String = str(advisor_overlay.call("get_current_line_id"))
	t.assert_true(detail_id != intro_id and detail_id.ends_with("_detail"), "[%s] Camada aprofundada deve carregar fala *_detail (%s)" % [screen_label, detail_id])

	advisor_overlay.call("advance_or_close", true)
	t.assert_false(advisor_overlay.visible, "[%s] Fechar Conselheiro após detalhes deve ocultá-lo" % screen_label)
	t.assert_eq(advisor_overlay.mouse_filter, Control.MOUSE_FILTER_IGNORE, "[%s] Conselheiro fechado deve ter MOUSE_FILTER_IGNORE" % screen_label)
