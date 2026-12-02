class_name AboutLicensesModal
extends Control
## Modal Institucional de Créditos, Versão, Licenças Open Source e Política de Privacidade Offline:
## - 100% legível offline em pt-BR, sem anúncios, sem coleta de dados, paleta HollowayTheme e IconRegistry.
## - Botão opcional para abrir a Política de Privacidade online no navegador do sistema (OS.shell_open).

signal modal_closed()
signal privacy_url_opened(url: String)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const PRIVACY_POLICY_URL: String = "https://alexandrebolsoni.github.io/projeto-holloway/privacy-policy/"

const OPEN_SOURCE_LICENSES: Array = [
	{
		"name": "Godot Engine",
		"license": "Licença MIT",
		"notice": "Motor de jogo e runtime gráfico. Copyright (c) 2014-present Godot Engine contributors; Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur. Distribuído sob a licença MIT (opensource.org/licenses/MIT)."
	},
	{
		"name": "Phosphor Icons",
		"license": "Licença MIT",
		"notice": "Biblioteca de ícones vetoriais SVG utilizada na interface tática. Copyright (c) 2020 Phosphor Icons. Distribuído sob a licença MIT."
	},
	{
		"name": "Natural Earth",
		"license": "Domínio Público",
		"notice": "Base cartográfica vetorial 1:110m (contornos continentais e fronteiras de referência). Dados liberados em Domínio Público (naturalearthdata.com)."
	},
	{
		"name": "Inter, Barlow Condensed e JetBrains Mono",
		"license": "SIL Open Font License 1.1 (OFL)",
		"notice": "Famílias tipográficas utilizadas em títulos, leitura de relatórios e indicadores numéricos. Distribuídas sob a licença SIL OFL 1.1."
	}
]

const PRIVACY_SUMMARY_ITEMS: Array = [
	"Operação 100% offline: o aplicativo não solicita conexão com a internet, conta, login ou cadastro para jogar.",
	"Zero coleta de dados pessoais: não coletamos nome, e-mail, localização, identificadores de dispositivo ou telemetria.",
	"Zero anúncios e zero rastreadores: não há SDKs de publicidade, redes de anúncios nem analytics de terceiros.",
	"Armazenamento estritamente local: campanhas salvas, configurações e Sala de Legado ficam gravados apenas no seu dispositivo.",
	"Controle total pelo jogador: você pode apagar os dados locais a qualquer momento em Configurações ou desinstalando o aplicativo."
]

var _backdrop: ColorRect
var _margin: MarginContainer
var _card: PanelContainer
var _content_box: VBoxContainer
var _status_lbl: Label
var _audio_mgr: RefCounted
var _era: int = 1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.88)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 40)
	_margin.add_theme_constant_override("margin_bottom", 36)
	add_child(_margin)

	_card = PanelContainer.new()
	_card.name = "AboutLicensesCard"
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 26, 26, 0.96))
	_margin.add_child(_card)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_theme_constant_override("separation", 16)
	_card.add_child(outer_vbox)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	outer_vbox.add_child(header)

	var hdr_icon: TextureRect = IconRegistryScript.make_icon_rect("document", 36, HollowayThemeScript.ACCENT_PRIMARY)
	header.add_child(hdr_icon)

	var title_lbl: Label = Label.new()
	title_lbl.name = "AboutLicensesTitle"
	title_lbl.text = "SOBRE, LICENÇAS & PRIVACIDADE"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_PRIMARY)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	header.add_child(title_lbl)

	var close_btn: Button = Button.new()
	close_btn.name = "CloseAboutLicensesButton"
	close_btn.text = "FECHAR"
	close_btn.custom_minimum_size = Vector2(180, 96)
	close_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_secondary(close_btn, 1, HollowayThemeScript.BORDER_TECH)
	IconRegistryScript.apply_button_icon(close_btn, "close", HollowayThemeScript.TEXT_SECONDARY)
	close_btn.pressed.connect(close_modal)
	header.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.name = "AboutLicensesStatusLabel"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 24)
	_status_lbl.add_theme_color_override("font_color", HollowayThemeScript.STATUS_OK)
	_status_lbl.visible = false
	outer_vbox.add_child(_status_lbl)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "AboutLicensesScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(scroll, 14)
	outer_vbox.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.name = "AboutLicensesContent"
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_content_box)


func apply_safe_area() -> void:
	if _margin == null:
		return
	var top_in: int = 40
	var bot_in: int = 36
	if DisplayServer.get_name() != "headless":
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win_sz: Vector2i = DisplayServer.window_get_size()
		if win_sz.y > 0 and safe.size.y > 0:
			var sc: float = 1080.0 / maxf(1.0, float(win_sz.x))
			top_in = maxi(40, roundi(float(safe.position.y) * sc) + 18)
			var raw_bot: int = maxi(0, win_sz.y - (safe.position.y + safe.size.y))
			bot_in = maxi(36, roundi(float(raw_bot) * sc) + 18)
	_margin.add_theme_constant_override("margin_top", top_in)
	_margin.add_theme_constant_override("margin_bottom", bot_in)


func open_modal(audio_mgr: RefCounted = null, era: int = 1) -> void:
	_audio_mgr = audio_mgr
	_era = clampi(era, 1, 3)
	apply_safe_area()
	_status_lbl.visible = false
	_rebuild_content()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	UIFxScript.animate_tab_enter(_card)


func close_modal() -> void:
	if not visible:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "click")
	modal_closed.emit()


func get_privacy_policy_url() -> String:
	return PRIVACY_POLICY_URL


func open_privacy_policy_online() -> bool:
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "click")
	privacy_url_opened.emit(PRIVACY_POLICY_URL)
	if DisplayServer.get_name() == "headless":
		_show_status("Link pronto: %s" % PRIVACY_POLICY_URL)
		return true
	var err: Error = OS.shell_open(PRIVACY_POLICY_URL)
	if err == OK:
		_show_status("Política de Privacidade aberta no navegador do dispositivo.")
		return true
	_show_status("Não foi possível abrir o navegador. Endereço: %s" % PRIVACY_POLICY_URL)
	return false


func _rebuild_content() -> void:
	for ch: Node in _content_box.get_children():
		_content_box.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(_era)
	var accent: Color = pal["accent"] as Color
	var sec_acc: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var text_pri: Color = pal["text_primary"] as Color
	var text_sec: Color = pal["text_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(_era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(_era, 22, 26, 26, 0.96, accent))

	# 1. IDENTIDADE & CRÉDITOS
	_content_box.add_child(TacticalDividerScript.new().setup("PROJETO HOLLOWAY · CRÉDITOS", _era, accent))

	var info_card: PanelContainer = PanelContainer.new()
	info_card.name = "AppCreditsCard"
	info_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(_era, true, 16, accent, 18))
	_content_box.add_child(info_card)

	var info_vb: VBoxContainer = VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 10)
	info_card.add_child(info_vb)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	info_vb.add_child(title_row)

	var app_name_lbl: Label = Label.new()
	app_name_lbl.name = "AppIdentityLabel"
	app_name_lbl.text = "PROJETO HOLLOWAY"
	app_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app_name_lbl.add_theme_font_size_override("font_size", 32)
	app_name_lbl.add_theme_color_override("font_color", text_pri)
	if disp_f != null:
		app_name_lbl.add_theme_font_override("font", disp_f)
	title_row.add_child(app_name_lbl)

	var ver_lbl: Label = Label.new()
	ver_lbl.name = "AppVersionLabel"
	ver_lbl.text = TitleScreenScript.APP_VERSION_LABEL
	ver_lbl.add_theme_font_size_override("font_size", 26)
	ver_lbl.add_theme_color_override("font_color", accent)
	if mono_f != null:
		ver_lbl.add_theme_font_override("font", mono_f)
	title_row.add_child(ver_lbl)

	var dev_lbl: Label = Label.new()
	dev_lbl.name = "DeveloperCreditsLabel"
	dev_lbl.text = TitleScreenScript.DEVELOPER_CREDITS
	dev_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dev_lbl.add_theme_font_size_override("font_size", 26)
	dev_lbl.add_theme_color_override("font_color", sec_acc)
	info_vb.add_child(dev_lbl)

	var fiction_lbl: Label = Label.new()
	fiction_lbl.name = "OfflineFictionNoticeLabel"
	fiction_lbl.text = "Simulação estratégica de geopolítica, gestão nacional e P&D militar de caráter ficcional e histórico alternativo. Produto 100% offline, sem anúncios e sem coleta de dados pessoais."
	fiction_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fiction_lbl.add_theme_font_size_override("font_size", 23)
	fiction_lbl.add_theme_color_override("font_color", text_sec)
	info_vb.add_child(fiction_lbl)

	# 2. LICENÇAS OPEN SOURCE E ATRIBUIÇÕES
	_content_box.add_child(TacticalDividerScript.new().setup("LICENÇAS OPEN SOURCE & ATRIBUIÇÕES", _era, sec_acc))

	for lic_v: Variant in OPEN_SOURCE_LICENSES:
		var lic: Dictionary = lic_v as Dictionary
		var plate: PanelContainer = PanelContainer.new()
		plate.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(_era, false, 14, HollowayThemeScript.BORDER_TECH, 16))
		_content_box.add_child(plate)

		var lvb: VBoxContainer = VBoxContainer.new()
		lvb.add_theme_constant_override("separation", 6)
		plate.add_child(lvb)

		var lhdr: HBoxContainer = HBoxContainer.new()
		lhdr.add_theme_constant_override("separation", 10)
		lvb.add_child(lhdr)

		var lic_name: Label = Label.new()
		lic_name.text = str(lic.get("name", ""))
		lic_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lic_name.add_theme_font_size_override("font_size", 26)
		lic_name.add_theme_color_override("font_color", text_pri)
		if disp_f != null:
			lic_name.add_theme_font_override("font", disp_f)
		lhdr.add_child(lic_name)

		var lic_tag: Label = Label.new()
		lic_tag.text = str(lic.get("license", ""))
		lic_tag.add_theme_font_size_override("font_size", 22)
		lic_tag.add_theme_color_override("font_color", accent)
		if mono_f != null:
			lic_tag.add_theme_font_override("font", mono_f)
		lhdr.add_child(lic_tag)

		var lic_body: Label = Label.new()
		lic_body.text = str(lic.get("notice", ""))
		lic_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lic_body.add_theme_font_size_override("font_size", 22)
		lic_body.add_theme_color_override("font_color", text_sec)
		lvb.add_child(lic_body)

	# 3. POLÍTICA DE PRIVACIDADE (RESUMO COMPLETO OFFLINE + LINK ONLINE)
	_content_box.add_child(TacticalDividerScript.new().setup("POLÍTICA DE PRIVACIDADE (OFFLINE)", _era, ok_col))

	var priv_card: PanelContainer = PanelContainer.new()
	priv_card.name = "PrivacySummaryCard"
	priv_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(_era, true, 16, ok_col, 18))
	_content_box.add_child(priv_card)

	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 10)
	priv_card.add_child(pvb)

	pvb.add_child(IconRegistryScript.make_icon_label_row(
		"shield",
		"COMPROMISSO DE PRIVACIDADE ZERO-COLETA",
		ok_col,
		ok_col,
		26,
		26
	))

	for bullet_v: Variant in PRIVACY_SUMMARY_ITEMS:
		var row: HBoxContainer = IconRegistryScript.make_icon_label_row(
			"check",
			str(bullet_v),
			ok_col,
			text_pri,
			22,
			23
		)
		pvb.add_child(row)

	var url_hint: Label = Label.new()
	url_hint.name = "PrivacyUrlDisplayLabel"
	url_hint.text = "Versão web: %s" % PRIVACY_POLICY_URL
	url_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	url_hint.add_theme_font_size_override("font_size", 22)
	url_hint.add_theme_color_override("font_color", text_sec)
	if mono_f != null:
		url_hint.add_theme_font_override("font", mono_f)
	pvb.add_child(url_hint)

	var open_priv_btn: Button = Button.new()
	open_priv_btn.name = "OpenPrivacyPolicyButton"
	open_priv_btn.text = "ABRIR POLÍTICA DE PRIVACIDADE ONLINE"
	open_priv_btn.custom_minimum_size = Vector2(0, 108)
	open_priv_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		open_priv_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(open_priv_btn, _era, ok_col, ok_col)
	IconRegistryScript.apply_button_icon(open_priv_btn, "globe", ok_col)
	open_priv_btn.pressed.connect(func() -> void: open_privacy_policy_online())
	UIFxScript.bind_button(open_priv_btn, _audio_mgr, "click")
	pvb.add_child(open_priv_btn)

	UIFxScript.enable_touch_scroll_passthrough(_content_box)


func _show_status(msg: String) -> void:
	_status_lbl.text = msg
	_status_lbl.visible = true
