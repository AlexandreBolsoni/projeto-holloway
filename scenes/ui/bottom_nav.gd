class_name BottomNav
extends PanelContainer
## Barra de Comando Flutuante Translúcida com Safe Area Inferior:
## - 4 abas amplas (24px + ícone 32px) à esquerda + Botão Primário "AVANÇAR TURNO ▶" (120px) à direita.

signal tab_selected(tab_id: String)
signal next_turn_pressed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const TABS: Array = [
	{"id": "map", "label": "MAPA", "icon": "res://assets/icons/nav_map.svg"},
	{"id": "cabinet", "label": "GABINETE", "icon": "res://assets/icons/nav_cabinet.svg"},
	{"id": "country", "label": "PAÍS", "icon": "res://assets/icons/nav_country.svg"},
	{"id": "workshop", "label": "OFICINA", "icon": "res://assets/icons/nav_workshop.svg"}
]

var _safe_margin: MarginContainer
var _buttons: Dictionary = {}
var _indicators: Dictionary = {}
var _icons: Dictionary = {}
var _labels: Dictionary = {}
var _next_turn_btn: Button
var _active_tab: String = "map"
var _current_era: int = 1
var _audio_mgr: RefCounted


func _ready() -> void:
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	custom_minimum_size = Vector2(0, 148)
	_apply_bar_chrome(1)

	_safe_margin = MarginContainer.new()
	_safe_margin.add_theme_constant_override("margin_left", 16)
	_safe_margin.add_theme_constant_override("margin_right", 18)
	_safe_margin.add_theme_constant_override("margin_top", 12)
	_safe_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(_safe_margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_safe_margin.add_child(row)

	var tabs_hbox: HBoxContainer = HBoxContainer.new()
	tabs_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_hbox.add_theme_constant_override("separation", 6)
	row.add_child(tabs_hbox)

	for t_var: Variant in TABS:
		var t: Dictionary = t_var as Dictionary
		var tid: String = str(t["id"])

		var btn: Button = Button.new()
		btn.name = "NavTab_%s" % tid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 118)
		btn.add_theme_font_size_override("font_size", 24)
		UIFxScript.style_tertiary(btn, HollowayThemeScript.TEXT_SECONDARY, 6, 6, 14)
		btn.pressed.connect(func() -> void: _select(tid))
		UIFxScript.bind_button(btn)
		tabs_hbox.add_child(btn)
		_buttons[tid] = btn

		var slot_vbox: VBoxContainer = VBoxContainer.new()
		slot_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		slot_vbox.add_theme_constant_override("separation", 6)
		btn.add_child(slot_vbox)

		var top_ind: ColorRect = ColorRect.new()
		top_ind.custom_minimum_size = Vector2(0, 4)
		top_ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vbox.add_child(top_ind)
		_indicators[tid] = top_ind

		var spacer_top: Control = Control.new()
		spacer_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vbox.add_child(spacer_top)

		var ic: TextureRect = TextureRect.new()
		ic.custom_minimum_size = Vector2(32, 32)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic_path: String = str(t["icon"])
		if ResourceLoader.exists(ic_path):
			ic.texture = load(ic_path) as Texture2D
		slot_vbox.add_child(ic)
		_icons[tid] = ic

		var lbl: Label = Label.new()
		lbl.text = str(t["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			lbl.add_theme_font_override("font", disp_f)
		slot_vbox.add_child(lbl)
		_labels[tid] = lbl

		var spacer_bot: Control = Control.new()
		spacer_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vbox.add_child(spacer_bot)

	_next_turn_btn = Button.new()
	_next_turn_btn.name = "NextTurnSealButton"
	_next_turn_btn.text = "AVANÇAR\nTURNO ▶"
	_next_turn_btn.custom_minimum_size = Vector2(268, 120)
	_next_turn_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_next_turn_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_next_turn_btn, 1, Color(0, 0, 0, 0), true, 18, 12, 16)
	_next_turn_btn.pressed.connect(func() -> void: next_turn_pressed.emit())
	UIFxScript.bind_button(_next_turn_btn)
	row.add_child(_next_turn_btn)

	apply_safe_area_inset()
	resized.connect(apply_safe_area_inset)
	set_active_tab("map")


func apply_safe_area_inset() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var bot_inset: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_bottom", 14 + bot_inset)
	custom_minimum_size = Vector2(0, 148 + bot_inset)


func _apply_bar_chrome(era: int) -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var surf: Color = pal["surface"] as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(surf.r, surf.g, surf.b, 0.91)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.11)
	sb.border_width_top = 1
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0.0, -4.0)
	add_theme_stylebox_override("panel", sb)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func _select(tab_id: String) -> void:
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "click")
	set_active_tab(tab_id)
	tab_selected.emit(tab_id)


func set_active_tab(tab_id: String) -> void:
	_active_tab = tab_id
	var pal: Dictionary = HollowayThemeScript.get_era_palette(_current_era)
	var accent: Color = pal["accent"] as Color
	var txt_pri: Color = pal["text_primary"] as Color
	var txt_sec: Color = pal["text_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(_current_era)

	for tid: String in _buttons.keys():
		var is_act: bool = (tid == _active_tab)
		var ind: ColorRect = _indicators[tid] as ColorRect
		var ic: TextureRect = _icons[tid] as TextureRect
		var lbl: Label = _labels[tid] as Label
		var btn: Button = _buttons[tid] as Button

		ind.color = accent if is_act else Color(1.0, 1.0, 1.0, 0.0)
		ic.modulate = accent if is_act else txt_sec
		lbl.add_theme_color_override("font_color", txt_pri if is_act else txt_sec)
		if disp_f != null:
			lbl.add_theme_font_override("font", disp_f)

		var tab_sb: StyleBoxFlat = StyleBoxFlat.new()
		tab_sb.bg_color = Color(accent.r, accent.g, accent.b, 0.13) if is_act else Color(0, 0, 0, 0)
		tab_sb.set_corner_radius_all(14)
		btn.add_theme_stylebox_override("normal", tab_sb)
		btn.add_theme_stylebox_override("hover", tab_sb)
		btn.add_theme_stylebox_override("pressed", tab_sb)


func set_turn_button_state(era_ready: bool, unresolved_crises: int, current_era: int = 1, victory_completed: bool = false) -> void:
	_current_era = clampi(current_era, 1, 3)
	_apply_bar_chrome(_current_era)
	apply_safe_area_inset()
	set_active_tab(_active_tab)

	var pal: Dictionary = HollowayThemeScript.get_era_palette(_current_era)
	var disp_f: Font = HollowayThemeScript.get_font_display(_current_era)
	if disp_f != null:
		_next_turn_btn.add_theme_font_override("font", disp_f)

	if victory_completed:
		_next_turn_btn.text = "★ VER LEGADO\nDAS 3 ERAS"
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent_secondary"] as Color, true, 16, 12, 16)
	elif era_ready:
		var next_tag: String = "ERA II ▸" if _current_era == 1 else "ERA III ▸"
		_next_turn_btn.text = "★ SALTAR PARA\n%s" % next_tag
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent_secondary"] as Color, true, 16, 12, 16)
	elif unresolved_crises > 0:
		_next_turn_btn.text = "⚠ RESOLVER\n%d CRISE(S)" % unresolved_crises
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["danger"] as Color, false, 16, 12, 16)
	else:
		_next_turn_btn.text = "AVANÇAR\nTURNO ▶"
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent"] as Color, true, 18, 12, 16)
