class_name FreeModeNationSelect
extends Control
## Seletor das 40 Nações Influentes Contemporâneas do MODO LIVRE (docs/LORE_BIBLE.md):
## - Filtro por continente/região, rolagem direta sem barra lateral (SCROLL_MODE_SHOW_NEVER)
## - Opção de Continuar Modo Livre (save independente free_mode_autosave.json) ou Novo Modo Livre.

signal start_free_mode_requested(country_id: String, with_prologue: bool)
signal continue_free_mode_requested()
signal back_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const REGION_FILTERS: Array = [
	{"id": "all", "label": "TODAS (40)"},
	{"id": "americas", "label": "AMÉRICAS"},
	{"id": "europe", "label": "EUROPA"},
	{"id": "africa", "label": "ÁFRICA"},
	{"id": "eurasia", "label": "EURÁSIA"},
	{"id": "asia_oceania", "label": "ÁSIA/OC."}
]

const ARCHETYPE_LABELS: Dictionary = {
	"peacemaker": "Pacificador · Mediador",
	"opportunist": "Oportunista · Instigador",
	"regional_protector": "Protetor Regional",
	"pragmatist": "Pragmático · Comerciante"
}

var _safe_margin: MarginContainer
var _continue_btn: Button
var _region_buttons: Dictionary = {}
var _scroll: ScrollContainer
var _cards_box: VBoxContainer
var _nations_catalog: Array = []
var _active_region: String = "all"
var _expanded_id: String = "bra"
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)

	var bg: ColorRect = ColorRect.new()
	bg.color = pal["base"] as Color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 24)
	_safe_margin.add_theme_constant_override("margin_right", 24)
	_safe_margin.add_theme_constant_override("margin_top", 28)
	_safe_margin.add_theme_constant_override("margin_bottom", 22)
	add_child(_safe_margin)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 12)
	_safe_margin.add_child(root_v)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	var back_btn: Button = Button.new()
	back_btn.name = "FreeModeBackButton"
	back_btn.text = "←"
	back_btn.custom_minimum_size = Vector2(96, 96)
	back_btn.add_theme_font_size_override("font_size", 36)
	UIFxScript.style_tertiary(back_btn, pal["text_primary"] as Color, 12, 10, 14)
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	hdr.add_child(back_btn)

	var tcol: VBoxContainer = VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 2)
	hdr.add_child(tcol)

	var title: Label = Label.new()
	title.text = "MODO LIVRE · 40 NAÇÕES (2026)"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	tcol.add_child(title)

	var sub: Label = Label.new()
	sub.text = "Sandbox global em paz inicial com 39 IAs autônomas, tratados vinculantes e intriga."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 23)
	sub.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	tcol.add_child(sub)

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueFreeModeButton"
	_continue_btn.text = "CONTINUAR MODO LIVRE SALVO"
	_continue_btn.visible = false
	_continue_btn.custom_minimum_size = Vector2(0, 108)
	_continue_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_continue_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_continue_btn, 3, pal["ok"] as Color, true, 18, 12, 16)
	IconRegistryScript.apply_button_icon(_continue_btn, "play", Color("#0D1014"))
	_continue_btn.pressed.connect(func() -> void: continue_free_mode_requested.emit())
	root_v.add_child(_continue_btn)

	# Region Filter Grid (2 rows x 3 columns = zero horizontal overflow!)
	var filter_grid: GridContainer = GridContainer.new()
	filter_grid.columns = 3
	filter_grid.add_theme_constant_override("h_separation", 8)
	filter_grid.add_theme_constant_override("v_separation", 8)
	root_v.add_child(filter_grid)

	for rf_v: Variant in REGION_FILTERS:
		var rf: Dictionary = rf_v as Dictionary
		var rid: String = str(rf["id"])
		var rb: Button = Button.new()
		rb.name = "RegionFilter_%s" % rid
		rb.text = str(rf["label"])
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 74)
		rb.add_theme_font_size_override("font_size", 22)
		if disp_f != null:
			rb.add_theme_font_override("font", disp_f)
		rb.pressed.connect(func() -> void:
			_active_region = rid
			_refresh_filters_and_cards()
		)
		filter_grid.add_child(rb)
		_region_buttons[rid] = rb

	root_v.add_child(TacticalDividerScript.new().setup("ESCOLHA QUALQUER NAÇÃO DO GLOBO", 3))

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_scroll, 14)
	root_v.add_child(_scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 12)
	_scroll.add_child(_cards_box)

	_apply_safe_area()
	resized.connect(_apply_safe_area)


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_top", 24 + top_in)
	_safe_margin.add_theme_constant_override("margin_bottom", 20 + bot_in)


func open_selector(audio_mgr: RefCounted = null) -> void:
	_audio_mgr = audio_mgr
	if _nations_catalog.is_empty():
		_nations_catalog = FreeModeStateScript.load_nations_catalog()

	var save_info: Dictionary = FreeModeStateScript.peek_save_summary()
	if bool(save_info.get("exists", false)):
		_continue_btn.visible = true
		_continue_btn.text = "CONTINUAR MODO LIVRE · %s (%s · %d/%d terr.)" % [
			str(save_info.get("country_name", "")).to_upper(),
			str(save_info.get("date_label", "2026 T1")),
			int(save_info.get("territories_owned", 1)),
			int(save_info.get("total_territories", 40))
		]
	else:
		_continue_btn.visible = false

	_refresh_filters_and_cards()
	visible = true


func _refresh_filters_and_cards() -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	for rid: String in _region_buttons.keys():
		var rb: Button = _region_buttons[rid] as Button
		if rid == _active_region:
			UIFxScript.style_primary(rb, 3, pal["accent"] as Color, true, 10, 8, 12)
		else:
			UIFxScript.style_secondary(rb, 3, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 10, 8, 12)
		UIFxScript.bind_button(rb, _audio_mgr, "click", false)

	for ch: Node in _cards_box.get_children():
		_cards_box.remove_child(ch)
		ch.queue_free()

	for n_v: Variant in _nations_catalog:
		var n: Dictionary = n_v as Dictionary
		if _active_region != "all" and str(n.get("region", "")) != _active_region:
			continue
		_cards_box.add_child(_build_nation_card(n, pal, disp_f, mono_f))

	UIFxScript.enable_touch_scroll_passthrough(_cards_box)


func _build_nation_card(n: Dictionary, pal: Dictionary, disp_f: Font, mono_f: Font) -> PanelContainer:
	var cid: String = str(n.get("id", ""))
	var is_exp: bool = (cid == _expanded_id)
	var col: Color = Color.html(str(n.get("map_color", "#4A7AC2")))
	var ss: Dictionary = n.get("starting_stats", {}) as Dictionary
	var ro: Dictionary = n.get("resource_output", {}) as Dictionary

	var card: PanelContainer = PanelContainer.new()
	card.name = "FreeNationCard_%s" % cid
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, is_exp, 18, col if is_exp else Color(0, 0, 0, 0), 14))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var top_btn: Button = Button.new()
	top_btn.name = "FreeExpand_%s" % cid
	top_btn.text = "%s  ·  %s  (%s)" % [
		str(n.get("name", cid)).to_upper(),
		str(n.get("region_label", "")),
		str(ARCHETYPE_LABELS.get(str(n.get("archetype", "")), "Pragmático"))
	]
	top_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_btn.clip_text = true
	top_btn.custom_minimum_size = Vector2(0, 82)
	top_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		top_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_tertiary(top_btn, pal["accent"] as Color if is_exp else pal["text_primary"] as Color, 10, 8, 12)
	IconRegistryScript.apply_button_icon(top_btn, "globe", col)
	top_btn.pressed.connect(func() -> void:
		_expanded_id = cid
		_refresh_filters_and_cards()
	)
	UIFxScript.bind_button(top_btn, _audio_mgr, "click")
	vb.add_child(top_btn)

	if not is_exp:
		return card

	var desc: Label = Label.new()
	desc.text = str(n.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 24)
	desc.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	vb.add_child(desc)

	var stats_lbl: Label = Label.new()
	stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_lbl.text = "Caixa %s · Indústria %.0f · P&D %.0f · %d Divisões · MIN +%.0f · PET +%.0f" % [
		CurrencyFormatterScript.fmt(float(ss.get("treasury", 100.0))),
		float(ss.get("industry", 50.0)),
		float(ss.get("research", 50.0)),
		int(ss.get("divisions", 6)),
		float(ro.get("ore", 10.0)),
		float(ro.get("oil", 8.0))
	]
	stats_lbl.add_theme_font_size_override("font_size", 22)
	stats_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		stats_lbl.add_theme_font_override("font", mono_f)
	vb.add_child(stats_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var start_pro_btn: Button = Button.new()
	start_pro_btn.name = "StartFreePrologue_%s" % cid
	start_pro_btn.text = "ELEIÇÃO + GABINETE  ▸"
	start_pro_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_pro_btn.custom_minimum_size = Vector2(0, 102)
	start_pro_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		start_pro_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(start_pro_btn, 3, pal["accent"] as Color, true, 14, 12, 14)
	start_pro_btn.pressed.connect(func() -> void: start_free_mode_requested.emit(cid, true))
	UIFxScript.bind_button(start_pro_btn, _audio_mgr, "click")
	row.add_child(start_pro_btn)

	var quick_btn: Button = Button.new()
	quick_btn.name = "StartFreeDirect_%s" % cid
	quick_btn.text = "MAPA DIRETO"
	quick_btn.custom_minimum_size = Vector2(220, 102)
	quick_btn.add_theme_font_size_override("font_size", 23)
	if disp_f != null:
		quick_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(quick_btn, 3, col, pal["text_primary"] as Color, 12, 12, 14)
	quick_btn.pressed.connect(func() -> void: start_free_mode_requested.emit(cid, false))
	UIFxScript.bind_button(quick_btn, _audio_mgr, "click")
	row.add_child(quick_btn)

	return card
