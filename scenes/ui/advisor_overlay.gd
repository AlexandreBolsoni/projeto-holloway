class_name AdvisorOverlay
extends Control
## Conselheiro de Estado-Maior — Despacho Flutuante Translúcido com Safe Area Inferior:
## - Cartão arredondado 20px, retrato 156×176 px, texto falado legível (28 px) e botões de 120 px.

signal advisor_finished(screen_id: String)
signal tutorial_skipped()
signal glossary_requested(screen_id: String)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const PORTRAIT_PATH: String = "res://assets/portraits/advisor_chief.svg"
const ADVISOR_LINES_JSON_PATH: String = "res://data/advisor_lines.json"
const VOICES_DIR_PREFIX: String = "res://assets/voices/"

const FALLBACK_INTRO: Dictionary = {
	"nation_select": [
		{"id": "adv_nation_select_01", "text": "Comandante, escolha com cuidado sua nação em 1938. Cada potência possui geografia e recursos assimétricos."}
	],
	"candidacy": [
		{"id": "adv_candidacy_01", "text": "Bem-vindo a 1938, Comandante. Vivemos o período crítico de tensões e acordos pré-guerra — e estes 14 dias de campanha definirão a força política do nosso mandato."},
		{"id": "adv_candidacy_02", "text": "Nos 5 debates dinâmicos a seguir, posturas fortes geram repercussão imediata na pergunta seguinte com peso de 1.5x nas urnas."}
	],
	"map": [
		{"id": "adv_map_01", "text": "Este é o Mapa Estratégico Global de 1938. Toque em qualquer nação para enviar Missões Diplomáticas, firmar Acordos Secretos ou declarar guerra."},
		{"id": "adv_map_02", "text": "Atenção ao botão 'Recrutar +1 Divisão · $ 20M': ele forma imediatamente +1 divisão terrestre na reserva para defender suas fronteiras ou lutar nas frentes ativas."}
	],
	"cabinet": [
		{"id": "adv_cabinet_01", "text": "No Gabinete de Estado, seus 4 Ministros multiplicam a eficiência de Defesa, Indústria, Saúde e P&D."}
	],
	"country": [
		{"id": "adv_country_01", "text": "Na Gestão Nacional você distribui o Orçamento (soma 100%) acompanhando em tempo real o Saldo Previsto."}
	],
	"workshop": [
		{"id": "adv_workshop_01", "text": "Bem-vindo à Oficina Modular! Gire o protótipo no Hangar 3D com o dedo e combine peças respeitando Peso × Motor e Recuo × Chassi."}
	],
	"free_mode_select": [
		{"id": "adv_free_select_01", "text": "Bem-vindo ao Modo Livre (2026+), Comandante! Escolha qualquer um dos 40 países disponíveis. Você pode fazer a Eleição + Gabinete ou ir direto ao Mapa com 4 ministros escolhidos automaticamente."}
	],
	"free_candidacy": [
		{"id": "adv_free_candidacy_01", "text": "Bem-vindo às eleições de 2026, Comandante! Você vai responder 5 debates atuais que definem o apoio popular e os recursos iniciais do seu mandato no Modo Livre."},
		{"id": "adv_free_candidacy_02", "text": "Promessas rendem mais votos imediatos, enquanto respostas técnicas reforçam o Caixa e a Pesquisa (P&D) logo na posse."}
	],
	"free_map": [
		{"id": "adv_free_map_01", "text": "Você está no comando no Mapa Mundial de 2026, Comandante! Toque em qualquer país para negociar acordos ou iniciar uma invasão. Para o tempo avançar, toque em 'PAUSADO' no topo ou em 'AVANÇAR TURNO'."},
		{"id": "adv_free_map_02", "text": "Deslize o painel inferior para cima para ler mais informações — ele se expande sozinho enquanto você rola. Se houver invasão, o alerta vermelho no topo leva direto à linha de frente."}
	],
	"free_cabinet": [
		{"id": "adv_free_cabinet_01", "text": "Aqui no Gabinete você gerencia seus 4 Ministros: Defesa, Economia, Saúde e Ciência. Troque qualquer titular por $ 15M quando mudar sua estratégia."}
	],
	"free_country": [
		{"id": "adv_free_country_01", "text": "Na aba País você distribui o Orçamento (100%), acompanha o saldo previsto, compra suprimentos no Mercado Global, expande Refinarias e controla o Auto-Recrutamento."}
	],
	"free_workshop": [
		{"id": "adv_free_workshop_01", "text": "Bem-vindo à Oficina 3D! Projete e fabrique Tanques, Caças e Navios modernos usando Pesquisa (P&D) para reforçar o poder das suas divisões no Mapa."}
	]
}

const FALLBACK_DETAILS: Dictionary = {
	"nation_select": [
		{"id": "adv_nation_select_detail", "text": "Nações costeiras operam frotas navais; países sem saída para o mar focam em indústria, aviação e diplomacia."}
	],
	"candidacy": [
		{"id": "adv_candidacy_detail", "text": "Vencer acima de 50% eleva a Aprovação inicial; cumprir promessas até o Turno 4 rende +8% Aprovação e +$ 20M."}
	],
	"map": [
		{"id": "adv_map_detail", "text": "MIN = Minério, PET = Petróleo, ALI = Alimentos, P&D = Pesquisa. Sem Petróleo suas tropas perdem 35% de força."}
	],
	"cabinet": [
		{"id": "adv_cabinet_detail", "text": "Manter a verba de uma pasta abaixo de 15% na aba País reduz a Lealdade do ministro a cada turno."}
	],
	"country": [
		{"id": "adv_country_detail", "text": "Se faltar Petróleo, compre no Mercado Global ou expanda sua Indústria Petrolífera Nacional (até +10 PET/turno)."}
	],
	"workshop": [
		{"id": "adv_workshop_detail", "text": "Siga o parecer dos engenheiros (Peso × Motor e Recuo × Chassi) e atualize suas armas ao avançar de Era."}
	],
	"free_mode_select": [
		{"id": "adv_free_select_detail", "text": "Ir Direto ao Mapa sorteia automaticamente 4 ministros válidos para Defesa, Economia, Saúde e Ciência para você já começar com todos os bônus ativos."}
	],
	"free_candidacy": [
		{"id": "adv_free_candidacy_detail", "text": "Vencer acima de 50% garante fôlego extra na aprovação inicial; evite acumular promessas demais ao mesmo tempo."}
	],
	"free_map": [
		{"id": "adv_free_map_detail", "text": "Use 'PROPOSTAS' para responder acordos, 'BASTIDORES' para influenciar rivais e 'MENU' para pausar ou salvar. Rotas vermelhas indicam guerras ativas com reforço de divisões, Ofensiva e Paz Negociada."}
	],
	"free_cabinet": [
		{"id": "adv_free_cabinet_detail", "text": "Prefira alta Competência na área que deseja acelerar e mantenha pelo menos 15% de verba na aba País para preservar a Lealdade dos ministros."}
	],
	"free_country": [
		{"id": "adv_free_country_detail", "text": "O Auto-Recrutamento só forma novas divisões com Caixa acima de $ 40M e saldo positivo, mantendo suas finanças protegidas."}
	],
	"free_workshop": [
		{"id": "adv_free_workshop_detail", "text": "Unidades fabricadas aparecem na barra lateral direita do Mapa e aumentam diretamente a força terrestre, aérea e naval nas suas batalhas."}
	]
}

var _backdrop: ColorRect
var _bottom_margin: MarginContainer
var _card: PanelContainer
var _portrait_frame: PanelContainer
var _name_lbl: Label
var _step_lbl: Label
var _speech_lbl: Label
var _skip_btn: Button
var _glossary_btn: Button
var _details_btn: Button
var _next_btn: Button
var _voice_player: AudioStreamPlayer

var _settings: RefCounted
var _audio_mgr: RefCounted
var _settings_path: String = "user://settings.json"
var _era_style: int = 1

var _intro_by_screen: Dictionary = {}
var _detail_by_screen: Dictionary = {}
var _current_screen_id: String = ""
var _current_line_id: String = ""
var _lines: Array = []
var _line_index: int = 0
var _full_text: String = ""
var _revealed_chars: float = 0.0
var _is_typing: bool = false
var _playing_recorded_voice: bool = false
var _opened_via_help: bool = false
var _showing_details: bool = false


func _ready() -> void:
	AudioManagerScript.ensure_audio_buses()
	_load_advisor_lines()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "AdvisorVoicePlayer"
	_voice_player.bus = AudioManagerScript.BUS_VOICES
	add_child(_voice_player)

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.62)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	var layout_vbox: VBoxContainer = VBoxContainer.new()
	layout_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout_vbox)

	var top_spacer: Control = Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_vbox.add_child(top_spacer)

	_bottom_margin = MarginContainer.new()
	_bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_margin.add_theme_constant_override("margin_left", 22)
	_bottom_margin.add_theme_constant_override("margin_right", 22)
	_bottom_margin.add_theme_constant_override("margin_bottom", 26)
	layout_vbox.add_child(_bottom_margin)

	_card = PanelContainer.new()
	_card.name = "AdvisorCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_bottom_margin.add_child(_card)

	var card_vbox: VBoxContainer = VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 16)
	_card.add_child(card_vbox)

	var body_hbox: HBoxContainer = HBoxContainer.new()
	body_hbox.add_theme_constant_override("separation", 18)
	card_vbox.add_child(body_hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body_hbox.add_child(_portrait_frame)

	var portrait_rect: TextureRect = TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(148, 168)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(PORTRAIT_PATH):
		portrait_rect.texture = load(PORTRAIT_PATH) as Texture2D
	_portrait_frame.add_child(portrait_rect)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 8)
	body_hbox.add_child(text_col)

	var role_row: HBoxContainer = HBoxContainer.new()
	text_col.add_child(role_row)

	_name_lbl = Label.new()
	_name_lbl.text = "CHEFE DE ESTADO-MAIOR"
	_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_lbl.add_theme_font_size_override("font_size", 28)
	role_row.add_child(_name_lbl)

	_step_lbl = Label.new()
	_step_lbl.add_theme_font_size_override("font_size", 23)
	role_row.add_child(_step_lbl)

	_speech_lbl = Label.new()
	_speech_lbl.name = "AdvisorSpeechLabel"
	_speech_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech_lbl.custom_minimum_size = Vector2(0, 148)
	_speech_lbl.add_theme_font_size_override("font_size", 28)
	text_col.add_child(_speech_lbl)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	card_vbox.add_child(hair)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(btn_row)

	_skip_btn = Button.new()
	_skip_btn.name = "SkipTutorialButton"
	_skip_btn.text = "PULAR"
	_skip_btn.custom_minimum_size = Vector2(150, 120)
	_skip_btn.add_theme_font_size_override("font_size", 26)
	_skip_btn.pressed.connect(_on_skip_pressed)
	UIFxScript.bind_button(_skip_btn, null, "click", false)
	btn_row.add_child(_skip_btn)

	_glossary_btn = Button.new()
	_glossary_btn.name = "OpenGlossaryButton"
	_glossary_btn.text = "GUIA & SIGLAS"
	_glossary_btn.custom_minimum_size = Vector2(220, 120)
	_glossary_btn.add_theme_font_size_override("font_size", 25)
	_glossary_btn.pressed.connect(func() -> void:
		var sid_cur: String = _current_screen_id
		_close_overlay()
		glossary_requested.emit(sid_cur)
	)
	UIFxScript.bind_button(_glossary_btn, null, "click", false)
	btn_row.add_child(_glossary_btn)

	_details_btn = Button.new()
	_details_btn.name = "MoreDetailsButton"
	_details_btn.text = "MAIS DETALHES"
	_details_btn.custom_minimum_size = Vector2(244, 120)
	_details_btn.add_theme_font_size_override("font_size", 25)
	_details_btn.pressed.connect(request_more_details)
	UIFxScript.bind_button(_details_btn, null, "click", false)
	btn_row.add_child(_details_btn)

	_next_btn = Button.new()
	_next_btn.name = "AdvisorNextButton"
	_next_btn.text = "ENTENDI"
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.custom_minimum_size = Vector2(0, 120)
	_next_btn.add_theme_font_size_override("font_size", 28)
	_next_btn.pressed.connect(func() -> void: advance_or_close(false))
	UIFxScript.bind_button(_next_btn, null, "click", false)
	btn_row.add_child(_next_btn)

	set_era_style(1)
	resized.connect(_apply_safe_area)


func _apply_safe_area() -> void:
	if _bottom_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_bottom_margin.add_theme_constant_override("margin_bottom", 24 + bot_in)


func set_era_style(era: int) -> void:
	_era_style = clampi(era, 1, 3)
	if _card == null:
		return
	_apply_safe_area()
	var pal: Dictionary = HollowayThemeScript.get_era_palette(_era_style)
	var accent: Color = pal["accent"] as Color
	var sec_acc: Color = pal["accent_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(_era_style)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(_era_style, 22, 24, 22, 0.90, accent))
	HollowayThemeScript.apply_liquid_glass(_card, _era_style, "modal")
	_portrait_frame.add_theme_stylebox_override("panel", HollowayThemeScript.make_era_insignia_frame(_era_style, accent, 8))
	_name_lbl.add_theme_color_override("font_color", accent)
	if disp_f != null:
		_name_lbl.add_theme_font_override("font", disp_f)
		_skip_btn.add_theme_font_override("font", disp_f)
		_glossary_btn.add_theme_font_override("font", disp_f)
		_details_btn.add_theme_font_override("font", disp_f)
		_next_btn.add_theme_font_override("font", disp_f)
	_step_lbl.add_theme_color_override("font_color", sec_acc)
	if mono_f != null:
		_step_lbl.add_theme_font_override("font", mono_f)
	_speech_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)

	UIFxScript.style_tertiary(_skip_btn, pal["text_secondary"] as Color, 12, 10, 14)
	UIFxScript.style_secondary(_glossary_btn, _era_style, accent, accent, 14, 12, 14)
	UIFxScript.style_secondary(_details_btn, _era_style, sec_acc, sec_acc, 14, 12, 14)
	UIFxScript.style_primary(_next_btn, _era_style, accent, true, 18, 14, 16)


func _load_advisor_lines() -> void:
	_intro_by_screen = FALLBACK_INTRO.duplicate(true)
	_detail_by_screen = FALLBACK_DETAILS.duplicate(true)
	if not FileAccess.file_exists(ADVISOR_LINES_JSON_PATH):
		return
	var f: FileAccess = FileAccess.open(ADVISOR_LINES_JSON_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_ARRAY:
		return

	var loaded_intro: Dictionary = {}
	var loaded_detail: Dictionary = {}
	for entry_var: Variant in (parsed as Array):
		if typeof(entry_var) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_var as Dictionary
		var sid: String = str(entry.get("screen_id", ""))
		var lid: String = str(entry.get("id", ""))
		var txt: String = str(entry.get("text", ""))
		var tier: String = str(entry.get("tier", "intro"))
		if sid.is_empty() or lid.is_empty() or txt.is_empty():
			continue
		var item_d: Dictionary = {"id": lid, "text": txt, "order": int(entry.get("order", 1))}
		if tier == "detail":
			if not loaded_detail.has(sid):
				loaded_detail[sid] = []
			(loaded_detail[sid] as Array).append(item_d)
		else:
			if not loaded_intro.has(sid):
				loaded_intro[sid] = []
			(loaded_intro[sid] as Array).append(item_d)

	if not loaded_intro.is_empty():
		_intro_by_screen = loaded_intro
	if not loaded_detail.is_empty():
		_detail_by_screen = loaded_detail


func _process(delta: float) -> void:
	if not visible or not _is_typing:
		return
	var prev_count: int = int(_revealed_chars)
	_revealed_chars += delta * 58.0
	var cur_count: int = int(_revealed_chars)
	if cur_count >= _full_text.length():
		_speech_lbl.visible_characters = -1
		_is_typing = false
		_update_button_label()
	else:
		_speech_lbl.visible_characters = cur_count
		if cur_count > prev_count and not _playing_recorded_voice and _audio_mgr != null:
			_audio_mgr.call("play_voice_blip")


func try_show_for_screen(
	screen_id: String,
	settings: RefCounted,
	audio_mgr: RefCounted = null,
	settings_path: String = "user://settings.json"
) -> bool:
	_settings = settings
	_audio_mgr = audio_mgr
	_settings_path = settings_path
	_bind_buttons_audio()

	if settings == null or not bool(settings.call("should_show_advisor", screen_id)):
		return false
	if not _intro_by_screen.has(screen_id):
		return false

	_opened_via_help = false
	_showing_details = false
	_present_screen_lines(screen_id, (_intro_by_screen[screen_id] as Array).duplicate(true))
	return true


func open_help_for_screen(
	screen_id: String,
	settings: RefCounted = null,
	audio_mgr: RefCounted = null,
	settings_path: String = "user://settings.json"
) -> bool:
	if settings != null:
		_settings = settings
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_settings_path = settings_path
	_bind_buttons_audio()

	var target_sid: String = screen_id if _intro_by_screen.has(screen_id) else "map"
	_opened_via_help = true
	_showing_details = false
	_present_screen_lines(target_sid, (_intro_by_screen[target_sid] as Array).duplicate(true))
	return true


func request_more_details() -> bool:
	if not visible or _showing_details:
		return false
	if not _detail_by_screen.has(_current_screen_id):
		return false
	var detail_arr: Array = (_detail_by_screen[_current_screen_id] as Array).duplicate(true)
	if detail_arr.is_empty():
		return false

	_showing_details = true
	_lines = detail_arr
	_line_index = 0
	_show_current_line()
	return true


func _present_screen_lines(screen_id: String, lines_list: Array) -> void:
	_current_screen_id = screen_id
	_lines = lines_list
	_line_index = 0
	_skip_btn.visible = not _opened_via_help
	_apply_safe_area()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	_show_current_line()

	if DisplayServer.get_name() != "headless":
		_card.modulate.a = 0.0
		var tw: Tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_card, "modulate:a", 1.0, 0.16)


func _bind_buttons_audio() -> void:
	UIFxScript.bind_button(_next_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_skip_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_glossary_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_details_btn, _audio_mgr, "click", false)


func _show_current_line() -> void:
	var item_var: Variant = _lines[_line_index]
	if typeof(item_var) == TYPE_DICTIONARY:
		var item: Dictionary = item_var as Dictionary
		_current_line_id = str(item.get("id", ""))
		_full_text = str(item.get("text", ""))
	else:
		_current_line_id = "%s_%02d" % [_current_screen_id, _line_index + 1]
		_full_text = str(item_var)

	_speech_lbl.text = _full_text
	if _showing_details:
		_step_lbl.text = "DETALHES %d/%d" % [_line_index + 1, _lines.size()]
	else:
		_step_lbl.text = "ORIENTAÇÃO %d/%d" % [_line_index + 1, _lines.size()]

	var has_details: bool = _detail_by_screen.has(_current_screen_id) and not (_detail_by_screen[_current_screen_id] as Array).is_empty()
	_details_btn.visible = has_details and not _showing_details

	_play_voice_for_line(_current_line_id)

	if DisplayServer.get_name() == "headless":
		_speech_lbl.visible_characters = -1
		_is_typing = false
	else:
		_revealed_chars = 0.0
		_speech_lbl.visible_characters = 0
		_is_typing = true
	_update_button_label()


func _play_voice_for_line(line_id: String) -> void:
	_playing_recorded_voice = false
	if _voice_player == null:
		return
	_voice_player.stop()
	if line_id.is_empty():
		return

	var stream: AudioStream = try_load_voice_stream(line_id)
	if stream == null:
		return

	_voice_player.stream = stream
	_playing_recorded_voice = true
	var voices_idx: int = AudioServer.get_bus_index(AudioManagerScript.BUS_VOICES)
	var bus_muted: bool = AudioServer.is_bus_mute(0) or (voices_idx != -1 and AudioServer.is_bus_mute(voices_idx))
	if not bus_muted and DisplayServer.get_name() != "headless":
		_voice_player.play()


static func try_load_voice_stream(line_id: String) -> AudioStream:
	var ogg_res_path: String = VOICES_DIR_PREFIX + line_id + ".ogg"
	if ResourceLoader.exists(ogg_res_path):
		return load(ogg_res_path) as AudioStream
	var abs_path: String = ProjectSettings.globalize_path(ogg_res_path)
	if FileAccess.file_exists(ogg_res_path) or FileAccess.file_exists(abs_path):
		var target_file: String = abs_path if FileAccess.file_exists(abs_path) else ogg_res_path
		return AudioStreamOggVorbis.load_from_file(target_file)
	return null


func get_current_line_id() -> String:
	return _current_line_id


func is_showing_details() -> bool:
	return _showing_details


func _update_button_label() -> void:
	if _line_index + 1 < _lines.size():
		_next_btn.text = "PRÓXIMA"
		IconRegistryScript.apply_button_icon(_next_btn, "chevron_right", Color("#0D1014"))
	elif _opened_via_help:
		_next_btn.text = "FECHAR"
		IconRegistryScript.apply_button_icon(_next_btn, "check", Color("#0D1014"))
	else:
		_next_btn.text = "ENTENDI"
		IconRegistryScript.apply_button_icon(_next_btn, "check", Color("#0D1014"))


func advance_or_close(force_step: bool = false) -> void:
	if not visible:
		return
	if _is_typing and not force_step:
		_speech_lbl.visible_characters = -1
		_is_typing = false
		_update_button_label()
		return

	if _line_index + 1 < _lines.size():
		_line_index += 1
		_show_current_line()
		return

	var finished_id: String = _current_screen_id
	if _settings != null and not finished_id.is_empty() and not _opened_via_help:
		_settings.call("mark_advisor_seen", finished_id, _settings_path)
	_close_overlay()
	advisor_finished.emit(finished_id)


func _on_skip_pressed() -> void:
	if _settings != null:
		_settings.call("skip_all_advisor_tips", _settings_path)
	_close_overlay()
	tutorial_skipped.emit()


func dismiss_via_back() -> void:
	if _settings != null and not _current_screen_id.is_empty() and not _opened_via_help:
		_settings.call("mark_advisor_seen", _current_screen_id, _settings_path)
	_close_overlay()


func _close_overlay() -> void:
	_is_typing = false
	_playing_recorded_voice = false
	_showing_details = false
	if _voice_player != null:
		_voice_player.stop()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
