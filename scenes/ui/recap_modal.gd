class_name RecapModal
extends ColorRect
## Cartão Telegráfico "Anteriormente em..." ao retomar uma campanha salva:
## - Exibe 3 frases dinâmicas reais extraídas do GameState (marco, alerta iminente e gancho de tensão).
## - Retorno imediato ao mapa em 1 toque (zero fricção, 100% offline).

signal continue_pressed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _margin: MarginContainer
var _card: PanelContainer
var _kicker_lbl: Label
var _title_lbl: Label
var _meta_lbl: Label
var _sentences_box: VBoxContainer
var _continue_btn: Button
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.86)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 28)
	_margin.add_theme_constant_override("margin_right", 28)
	_margin.add_theme_constant_override("margin_top", 44)
	_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	_margin.add_child(vcenter)

	_card = PanelContainer.new()
	_card.name = "RecapCard"
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vcenter.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	_card.add_child(vbox)

	var kicker_row: HBoxContainer = HBoxContainer.new()
	kicker_row.add_theme_constant_override("separation", 10)
	vbox.add_child(kicker_row)

	var k_icon: TextureRect = IconRegistryScript.make_icon_rect("scroll", 28, HollowayThemeScript.ACCENT_PRIMARY)
	k_icon.name = "RecapKickerIcon"
	kicker_row.add_child(k_icon)

	_kicker_lbl = Label.new()
	_kicker_lbl.text = "TELEGRAMA DE RETOMADA · BRIEFING RÁPIDO"
	_kicker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kicker_lbl.add_theme_font_size_override("font_size", 23)
	kicker_row.add_child(_kicker_lbl)

	_title_lbl = Label.new()
	_title_lbl.name = "RecapTitleLabel"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 42)
	vbox.add_child(_title_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.name = "RecapMetaLabel"
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_meta_lbl)

	vbox.add_child(TacticalDividerScript.new().setup("RESUMO DO COMANDO", 1))

	_sentences_box = VBoxContainer.new()
	_sentences_box.name = "RecapSentencesBox"
	_sentences_box.add_theme_constant_override("separation", 14)
	vbox.add_child(_sentences_box)

	_continue_btn = Button.new()
	_continue_btn.name = "RecapContinueButton"
	_continue_btn.text = "RETOMAR COMANDO  ▸"
	_continue_btn.custom_minimum_size = Vector2(0, 114)
	_continue_btn.add_theme_font_size_override("font_size", 28)
	_continue_btn.pressed.connect(func() -> void:
		visible = false
		continue_pressed.emit()
	)
	vbox.add_child(_continue_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func show_recap(recap: Dictionary, era: int = 1) -> void:
	if recap.is_empty():
		return

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 40 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 40 + bot_in)

	var eff_era: int = clampi(int(recap.get("era", era)), 1, 3)
	var pal: Dictionary = HollowayThemeScript.get_era_palette(eff_era)
	var disp_f: Font = HollowayThemeScript.get_font_display(eff_era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var acc: Color = pal["accent"] as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(eff_era, 22, 28, 26, 0.92, acc))
	HollowayThemeScript.apply_liquid_glass(_card, eff_era, "modal")

	_kicker_lbl.add_theme_color_override("font_color", acc)
	_title_lbl.text = str(recap.get("title", "ANTERIORMENTE EM SUA NAÇÃO..."))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_meta_lbl.text = str(recap.get("subtitle", "%s" % str(recap.get("country_name", "Nação"))))
	_meta_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
		_continue_btn.add_theme_font_override("font", disp_f)
	if mono_f != null:
		_kicker_lbl.add_theme_font_override("font", mono_f)
		_meta_lbl.add_theme_font_override("font", mono_f)

	for child: Node in _sentences_box.get_children():
		_sentences_box.remove_child(child)
		child.queue_free()

	var sentences: Array = recap.get("sentences", []) as Array
	var icons: Array[String] = ["document", "warning", "bolt"]
	var tints: Array[Color] = [acc, pal["warn"] as Color, pal["accent_secondary"] as Color]

	for i: int in range(sentences.size()):
		var row_card: PanelContainer = PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(eff_era, false, 16, Color(0, 0, 0, 0), 14))
		_sentences_box.add_child(row_card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row_card.add_child(row)

		var ic: TextureRect = IconRegistryScript.make_icon_rect(icons[mini(i, 2)], 28, tints[mini(i, 2)])
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)

		var lbl: Label = Label.new()
		lbl.text = str(sentences[i])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 26)
		lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		row.add_child(lbl)

	UIFxScript.style_primary(_continue_btn, eff_era, acc, true, 22, 16, 16)
	IconRegistryScript.apply_button_icon(_continue_btn, "play", Color("#0D1014"))
	UIFxScript.bind_button(_continue_btn, _audio_mgr, "click")

	visible = true
