class_name TopHud
extends PanelContainer
## Faixa Superior Translúcida Flutuante sobre o Mapa Edge-to-Edge:
## - Vidro escuro suave (alpha 0.88) + Safe Area Top + escala financeira em Milhões/Bilhões ($M / $B).
## - Controle de Velocidade de Tempo em Semanas no canto superior direito (⏸ / 1x / 5x / 10x + SEM 01/12).

signal warning_banner_pressed()
signal time_speed_toggled()
signal mute_toggled()
signal settings_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_TENSION: String = "res://assets/icons/tension.svg"
const ICON_TREASURY: String = "res://assets/icons/treasury.svg"
const ICON_APPROVAL: String = "res://assets/icons/approval.svg"
const ICON_STATUS: String = "res://assets/icons/loyalty.svg"
const ICON_SOUND_ON: String = "res://assets/icons/sound_on.svg"
const ICON_SOUND_OFF: String = "res://assets/icons/sound_off.svg"
const ICON_SETTINGS: String = "res://assets/icons/settings.svg"
const FLAG_PATHS: Dictionary = {
	"bra": "res://assets/flags/bra.svg",
	"deu": "res://assets/flags/deu.svg",
	"ussr": "res://assets/flags/ussr.svg",
	"usa": "res://assets/flags/usa.svg",
	"gbr": "res://assets/flags/gbr.svg",
	"che": "res://assets/flags/che.svg",
	"bol": "res://assets/flags/bol.svg",
	"irn": "res://assets/flags/irn.svg",
	"jpn": "res://assets/flags/jpn.svg"
}

var _safe_margin: MarginContainer
var _flag_rect: TextureRect
var _title_lbl: Label
var _turn_lbl: Label
var _time_speed_btn: Button
var _week_lbl: Label
var _week_bar: GradientProgressBar
var _mute_btn: Button
var _settings_btn: Button

var _tension_val_lbl: Label
var _treasury_val_lbl: Label
var _approval_val_lbl: Label
var _alert_val_lbl: Label
var _tension_icon: TextureRect
var _treasury_icon: TextureRect
var _approval_icon: TextureRect
var _alert_icon: TextureRect

var _warning_strip_btn: Button
var _is_muted: bool = false
var _current_era: int = 1
var _speed_mode: int = 0
var _current_week: int = 1


func _ready() -> void:
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	custom_minimum_size = Vector2(0, 158)
	_apply_bar_chrome(1)

	_safe_margin = MarginContainer.new()
	_safe_margin.add_theme_constant_override("margin_left", 18)
	_safe_margin.add_theme_constant_override("margin_right", 18)
	_safe_margin.add_theme_constant_override("margin_top", 14)
	_safe_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(_safe_margin)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	_safe_margin.add_child(outer_vbox)

	var main_hbox: HBoxContainer = HBoxContainer.new()
	main_hbox.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(main_hbox)

	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 8)
	main_hbox.add_child(left_vbox)

	# Row 1: Flag + Country/Era Title + Tabular Turn Readout
	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	left_vbox.add_child(row1)

	_flag_rect = TextureRect.new()
	_flag_rect.custom_minimum_size = Vector2(44, 28)
	_flag_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row1.add_child(_flag_rect)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_title_lbl.add_theme_font_size_override("font_size", 28)
	_title_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_PRIMARY)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	row1.add_child(_title_lbl)

	_turn_lbl = Label.new()
	_turn_lbl.add_theme_font_size_override("font_size", 24)
	_turn_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if mono_f != null:
		_turn_lbl.add_theme_font_override("font", mono_f)
	row1.add_child(_turn_lbl)

	# Row 2: 4 Telemetry Segments divided by subtle 1px vertical ticks
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	left_vbox.add_child(row2)

	var t_seg: Dictionary = _make_hud_segment(ICON_TENSION, "TENSÃO", mono_f)
	_tension_val_lbl = t_seg["val"] as Label
	_tension_icon = t_seg["icon"] as TextureRect
	row2.add_child(t_seg["box"] as Control)
	row2.add_child(_make_v_tick())

	var c_seg: Dictionary = _make_hud_segment(ICON_TREASURY, "CAIXA", mono_f)
	_treasury_val_lbl = c_seg["val"] as Label
	_treasury_icon = c_seg["icon"] as TextureRect
	row2.add_child(c_seg["box"] as Control)
	row2.add_child(_make_v_tick())

	var a_seg: Dictionary = _make_hud_segment(ICON_APPROVAL, "APROV.", mono_f)
	_approval_val_lbl = a_seg["val"] as Label
	_approval_icon = a_seg["icon"] as TextureRect
	row2.add_child(a_seg["box"] as Control)
	row2.add_child(_make_v_tick())

	var s_seg: Dictionary = _make_hud_segment(ICON_STATUS, "ESTADO", mono_f)
	_alert_val_lbl = s_seg["val"] as Label
	_alert_icon = s_seg["icon"] as TextureRect
	row2.add_child(s_seg["box"] as Control)

	# Top-Right Weekly Time Speed Control Cluster (⏸ / 1x / 5x / 10x + SEM 01/12 + Continuous Bar)
	var time_vbox: VBoxContainer = VBoxContainer.new()
	time_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	time_vbox.add_theme_constant_override("separation", 4)
	main_hbox.add_child(time_vbox)

	_time_speed_btn = Button.new()
	_time_speed_btn.name = "TimeSpeedButton"
	_time_speed_btn.text = "⏸ PAUSA"
	_time_speed_btn.custom_minimum_size = Vector2(154, 64)
	_time_speed_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		_time_speed_btn.add_theme_font_override("font", disp_f)
	_time_speed_btn.pressed.connect(func() -> void: time_speed_toggled.emit())
	UIFxScript.bind_button(_time_speed_btn, null, "click", false)
	time_vbox.add_child(_time_speed_btn)

	_week_lbl = Label.new()
	_week_lbl.name = "WeekReadoutLabel"
	_week_lbl.text = "SEM 01/12"
	_week_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_week_lbl.add_theme_font_size_override("font_size", 22)
	_week_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
	if mono_f != null:
		_week_lbl.add_theme_font_override("font", mono_f)
	time_vbox.add_child(_week_lbl)

	_week_bar = GradientProgressBarScript.new().setup(1.0, 12.0, "gold", -1.0, 10.0)
	time_vbox.add_child(_week_bar)

	# Clean borderless icon utility actions (zero heavy square boxes!)
	_mute_btn = Button.new()
	_mute_btn.name = "MuteButton"
	_mute_btn.custom_minimum_size = Vector2(68, 84)
	UIFxScript.style_tertiary(_mute_btn, HollowayThemeScript.TEXT_SECONDARY, 8, 8, 14)
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	UIFxScript.bind_button(_mute_btn, null, "click", false)
	main_hbox.add_child(_mute_btn)
	set_muted(false)

	_settings_btn = Button.new()
	_settings_btn.name = "TopSettingsButton"
	_settings_btn.text = "⚙"
	_settings_btn.custom_minimum_size = Vector2(68, 84)
	_settings_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_tertiary(_settings_btn, HollowayThemeScript.TEXT_SECONDARY, 8, 8, 14)
	var stex: Texture2D = _load_tex(ICON_SETTINGS)
	if stex != null:
		_settings_btn.text = ""
		_settings_btn.icon = stex
		_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_settings_btn.expand_icon = true
		_settings_btn.add_theme_color_override("icon_normal_color", HollowayThemeScript.TEXT_SECONDARY)
	_settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	UIFxScript.bind_button(_settings_btn, null, "click", false)
	main_hbox.add_child(_settings_btn)

	_warning_strip_btn = Button.new()
	_warning_strip_btn.visible = false
	_warning_strip_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_warning_strip_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning_strip_btn.custom_minimum_size = Vector2(0, 92)
	_warning_strip_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		_warning_strip_btn.add_theme_font_override("font", disp_f)
	_warning_strip_btn.pressed.connect(func() -> void: warning_banner_pressed.emit())
	UIFxScript.bind_button(_warning_strip_btn)
	outer_vbox.add_child(_warning_strip_btn)

	set_time_state(0, 1, 1)
	apply_safe_area_inset()
	resized.connect(apply_safe_area_inset)


func set_time_state(speed_mode: int, week_num: int, era: int = -1) -> void:
	_speed_mode = speed_mode
	_current_week = clampi(week_num, 1, 12)
	if era >= 1:
		_current_era = era
	if _time_speed_btn == null or _week_lbl == null or _week_bar == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(_current_era)
	var acc: Color = pal["accent"] as Color
	_time_speed_btn.text = WeeklyClockSystemScript.get_speed_label(_speed_mode)
	if _speed_mode > 0:
		UIFxScript.style_primary(_time_speed_btn, _current_era, acc, false, 14, 10, 14)
		_week_lbl.add_theme_color_override("font_color", acc)
		_week_bar.set_gradient_style("emerald" if _speed_mode == 1 else ("gold" if _speed_mode == 5 else "cyan"))
	else:
		UIFxScript.style_secondary(_time_speed_btn, _current_era, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 14, 10, 14)
		_week_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_week_bar.set_gradient_style("indigo")
	_week_lbl.text = "SEM %02d/12" % _current_week
	_week_bar.value = float(_current_week)


func _apply_bar_chrome(era: int) -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var surf: Color = pal["surface"] as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(surf.r, surf.g, surf.b, 0.88)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
	sb.border_width_bottom = 1
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0.0, 4.0)
	add_theme_stylebox_override("panel", sb)


func _make_v_tick() -> ColorRect:
	var tick: ColorRect = ColorRect.new()
	tick.custom_minimum_size = Vector2(1, 34)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.color = Color(1.0, 1.0, 1.0, 0.12)
	return tick


func _make_hud_segment(icon_path: String, short_lbl: String, mono_f: Font) -> Dictionary:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)

	var ir: TextureRect = TextureRect.new()
	ir.custom_minimum_size = Vector2(22, 22)
	ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex: Texture2D = _load_tex(icon_path)
	if tex != null:
		ir.texture = tex
	hb.add_child(ir)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	hb.add_child(vb)

	var v_lbl: Label = Label.new()
	v_lbl.add_theme_font_size_override("font_size", 26)
	if mono_f != null:
		v_lbl.add_theme_font_override("font", mono_f)
	vb.add_child(v_lbl)

	var c_lbl: Label = Label.new()
	c_lbl.text = short_lbl
	c_lbl.add_theme_font_size_override("font_size", 22)
	c_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_MUTED)
	vb.add_child(c_lbl)

	return {"box": hb, "val": v_lbl, "icon": ir}


func set_muted(muted: bool) -> void:
	_is_muted = muted
	if _mute_btn == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(_current_era)
	var tex: Texture2D = _load_tex(ICON_SOUND_OFF if muted else ICON_SOUND_ON)
	if tex != null:
		_mute_btn.text = ""
		_mute_btn.icon = tex
		_mute_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mute_btn.expand_icon = true
		var col: Color = HollowayThemeScript.TEXT_DISABLED if muted else (pal["accent"] as Color)
		_mute_btn.add_theme_color_override("icon_normal_color", col)
	else:
		_mute_btn.text = "MUDO" if muted else "SOM"
		_mute_btn.add_theme_font_size_override("font_size", 23)


func apply_safe_area_inset() -> void:
	if _safe_margin == null:
		return
	var vp_height: float = HollowayThemeScript.get_viewport_height_for(self)
	var inset_top: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_height)))
	_safe_margin.add_theme_constant_override("margin_top", 14 + inset_top)


func refresh(state: RefCounted, catalog: RefCounted) -> void:
	apply_safe_area_inset()
	_current_era = state.era
	_apply_bar_chrome(state.era)

	var cid: String = state.player_country_id
	var country: Dictionary = catalog.get_country(cid)
	var pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
	var era_accent: Color = pal["accent"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(state.era)

	var ftex: Texture2D = _load_tex(str(FLAG_PATHS.get(cid, "")))
	if ftex != null:
		_flag_rect.texture = ftex

	_title_lbl.text = "%s · %s" % [str(country.get("name", "")).to_upper(), str(pal["era_short"])]
	_title_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)

	_turn_lbl.text = "T%02d/%d · %s" % [state.turn, state.max_turns_in_era, state.get_date_label()]
	set_time_state(_speed_mode, state.current_week, state.era)
	set_muted(_is_muted)

	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var txt_pri: Color = pal["text_primary"] as Color

	var t_col: Color = ok_col
	if state.global_tension >= 75.0:
		t_col = dng_col
	elif state.global_tension >= 55.0:
		t_col = warn_col
	_tension_val_lbl.text = "%.0f" % state.global_tension
	_tension_val_lbl.add_theme_color_override("font_color", t_col)
	_tension_icon.modulate = t_col

	var treasury: float = float(state.nation.get("treasury", 0.0))
	var tr_col: Color = dng_col if treasury < 0.0 else era_accent
	_treasury_val_lbl.text = CurrencyFormatterScript.fmt(treasury)
	_treasury_val_lbl.add_theme_color_override("font_color", tr_col)
	_treasury_icon.modulate = tr_col

	var approval: float = float(state.nation.get("approval", 50.0))
	var ap_col: Color = dng_col if approval < 40.0 else txt_pri
	_approval_val_lbl.text = "%.0f%%" % approval
	_approval_val_lbl.add_theme_color_override("font_color", ap_col)
	_approval_icon.modulate = ok_col if approval >= 50.0 else ap_col

	var warn_count: int = state.active_warnings.size()
	var crisis_count: int = state.get_unresolved_crises().size()
	if crisis_count > 0:
		_alert_val_lbl.text = "%d CRISE" % crisis_count
		_alert_val_lbl.add_theme_color_override("font_color", dng_col)
		_alert_icon.modulate = dng_col
	elif warn_count > 0:
		_alert_val_lbl.text = "%d ALERTA" % warn_count
		_alert_val_lbl.add_theme_color_override("font_color", warn_col)
		_alert_icon.modulate = warn_col
	else:
		_alert_val_lbl.text = "OK"
		_alert_val_lbl.add_theme_color_override("font_color", ok_col)
		_alert_icon.modulate = ok_col

	if warn_count > 0:
		var urgent: Dictionary = state.active_warnings[0] as Dictionary
		var min_turns: int = int(urgent.get("turns_remaining", 2))
		for w_var: Variant in state.active_warnings:
			var w: Dictionary = w_var as Dictionary
			var tr: int = int(w.get("turns_remaining", 2))
			if tr < min_turns:
				min_turns = tr
				urgent = w
		var pip: String = "1T IMINENTE" if min_turns <= 1 else "%d TURNOS" % min_turns
		var extra: String = " (+%d)" % (warn_count - 1) if warn_count > 1 else ""
		var col: Color = dng_col if min_turns <= 1 else warn_col
		_warning_strip_btn.text = "⚠ ALERTA [%s] · %s%s  ▸ VER PAÍS" % [pip, str(urgent.get("title", "Alerta Prévio")).to_upper(), extra]
		UIFxScript.style_secondary(_warning_strip_btn, state.era, col, txt_pri, 16, 12, 12)
		_warning_strip_btn.visible = true
	else:
		_warning_strip_btn.visible = false


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
