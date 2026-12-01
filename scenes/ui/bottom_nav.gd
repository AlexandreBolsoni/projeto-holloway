class_name BottomNav
extends PanelContainer
## Barra de Comando Liquid Glass Sem Bordas Flutuante com Safe Area Inferior:
## - 4 abas amplas simétricas (25px + ícone 36px) + Botão Primário "AVANÇAR TURNO" (122px) à direita.

signal tab_selected(tab_id: String)
signal next_turn_pressed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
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
	custom_minimum_size = Vector2(0, 152)
	_apply_bar_chrome(1)

	_safe_margin = MarginContainer.new()
	_safe_margin.add_theme_constant_override("margin_left", 24)
	_safe_margin.add_theme_constant_override("margin_right", 24)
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
		btn.custom_minimum_size = Vector2(0, 122)
		btn.add_theme_font_size_override("font_size", 25)
		UIFxScript.style_tertiary(btn, HollowayThemeScript.TEXT_SECONDARY, 6, 6, 16)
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
		ic.custom_minimum_size = Vector2(36, 36)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic_tex: Texture2D = ResourceCacheScript.get_texture(str(t["icon"]))
		if ic_tex != null:
			ic.texture = ic_tex
		slot_vbox.add_child(ic)
		_icons[tid] = ic

		var lbl: Label = Label.new()
		lbl.text = str(t["label"])
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 25)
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
	_next_turn_btn.text = "AVANÇAR\nTURNO"
	_next_turn_btn.custom_minimum_size = Vector2(272, 122)
	_next_turn_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		_next_turn_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_next_turn_btn, 1, Color(0, 0, 0, 0), true, 18, 12, 16)
	IconRegistryScript.apply_button_icon(_next_turn_btn, "fast_forward", Color("#0D1014"))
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
	custom_minimum_size = Vector2(0, 152 + bot_inset)


func _apply_bar_chrome(era: int) -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var surf: Color = pal["surface"] as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(surf.r, surf.g, surf.b, 0.86)
	sb.set_border_width_all(0)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0.0, -4.0)
	add_theme_stylebox_override("panel", sb)
	HollowayThemeScript.apply_liquid_glass(self, era, "chrome")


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
		tab_sb.bg_color = Color(accent.r, accent.g, accent.b, 0.16) if is_act else Color(0, 0, 0, 0)
		tab_sb.set_border_width_all(0)
		tab_sb.set_corner_radius_all(16)
		btn.add_theme_stylebox_override("normal", tab_sb)
		btn.add_theme_stylebox_override("hover", tab_sb)
		btn.add_theme_stylebox_override("pressed", tab_sb)


func set_turn_button_state(
	era_ready: bool,
	unresolved_crises: int,
	current_era: int = 1,
	victory_completed: bool = false,
	phase_index: int = 1,
	pending_election: bool = false
) -> void:
	_current_era = clampi(current_era, 1, 3)
	_apply_bar_chrome(_current_era)
	apply_safe_area_inset()
	set_active_tab(_active_tab)

	var pal: Dictionary = HollowayThemeScript.get_era_palette(_current_era)
	var disp_f: Font = HollowayThemeScript.get_font_display(_current_era)
	if disp_f != null:
		_next_turn_btn.add_theme_font_override("font", disp_f)

	if victory_completed:
		_next_turn_btn.text = "VER EPÍLOGO\n2035+"
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent_secondary"] as Color, true, 16, 12, 16)
		IconRegistryScript.apply_button_icon(_next_turn_btn, "trophy", Color("#0D1014"))
	elif era_ready:
		var next_lbl: String = "AVANÇAR\nFASE"
		var next_icon: String = "rocket"
		match phase_index:
			1:
				next_lbl = "INICIAR PAZ I\nRECONSTRUÇÃO"
				next_icon = "dove"
			2:
				next_lbl = "SALTAR PARA\nGUERRA FRIA"
				next_icon = "rocket"
			3:
				next_lbl = "INICIAR PAZ II\nCHIPS & IA"
				next_icon = "dove"
			4:
				next_lbl = "SALTAR PARA\n3ª GUERRA"
				next_icon = "rocket"
		_next_turn_btn.text = next_lbl
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent_secondary"] as Color, true, 16, 12, 16)
		IconRegistryScript.apply_button_icon(_next_turn_btn, next_icon, Color("#0D1014"))
	elif pending_election:
		_next_turn_btn.text = "ABRIR URNAS\nELEIÇÃO"
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent_secondary"] as Color, true, 16, 12, 16)
		IconRegistryScript.apply_button_icon(_next_turn_btn, "megaphone", Color("#0D1014"))
	elif unresolved_crises > 0:
		_next_turn_btn.text = "RESOLVER\n%d CRISE(S)" % unresolved_crises
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["danger"] as Color, false, 16, 12, 16)
		IconRegistryScript.apply_button_icon(_next_turn_btn, "warning", Color.WHITE)
	else:
		_next_turn_btn.text = "AVANÇAR\nTURNO"
		UIFxScript.style_primary(_next_turn_btn, _current_era, pal["accent"] as Color, true, 18, 12, 16)
		IconRegistryScript.apply_button_icon(_next_turn_btn, "fast_forward", Color("#0D1014"))
