class_name TopHud
extends PanelContainer
## Topo do mapa: menu e data à esquerda, dinheiro à direita, e o aviso antecipado de crise quando existe.

signal warning_banner_pressed()
signal treasury_pressed()
signal menu_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const INK: Color = Color("#F6F3EA")

var _safe_margin: MarginContainer
var _menu_btn: Button
var _year_lbl: Label
var _quarter_lbl: Label
var _treasury_btn: Button
var _treasury_val_lbl: Label
var _rate_lbl: Label
var _warning_strip_btn: Button
var _current_era: int = 1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade: Gradient = Gradient.new()
	fade.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.86), Color(0.02, 0.03, 0.05, 0.0)])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 4
	tex.height = 128
	tex.fill_to = Vector2(0.0, 1.0)
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	add_theme_stylebox_override("panel", sb)

	_safe_margin = MarginContainer.new()
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_theme_constant_override("margin_left", Kit.px(6.0))
	_safe_margin.add_theme_constant_override("margin_right", Kit.px(20.0))
	_safe_margin.add_theme_constant_override("margin_bottom", Kit.px(8.0))
	add_child(_safe_margin)
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", Kit.px(4.0))
	_safe_margin.add_child(col)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", Kit.px(4.0))
	col.add_child(row)
	_menu_btn = Kit.icon_button("TopMenuButton", "menu", "Menu do jogo", INK, 26.0)
	_menu_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	UIFxScript.bind_button(_menu_btn, null, "click", false)
	row.add_child(_menu_btn)

	var date_col: VBoxContainer = VBoxContainer.new()
	date_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	date_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date_col.add_theme_constant_override("separation", -Kit.px(2.0))
	row.add_child(date_col)
	_year_lbl = Kit.label("", 34.0, INK)
	_year_lbl.name = "YearLabel"
	date_col.add_child(_year_lbl)
	_quarter_lbl = Kit.label("", 14.0, INK)
	_quarter_lbl.name = "QuarterLabel"
	date_col.add_child(_quarter_lbl)

	_treasury_btn = Kit.tap_area("TreasuryButton", "Ver o caixa e os recursos")
	_treasury_btn.custom_minimum_size = Vector2(float(Kit.px(180.0)), float(Kit.px(60.0)))
	_treasury_btn.pressed.connect(func() -> void: treasury_pressed.emit())
	UIFxScript.bind_button(_treasury_btn, null, "click", false)
	row.add_child(_treasury_btn)
	var money: VBoxContainer = VBoxContainer.new()
	money.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	money.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money.add_theme_constant_override("separation", -Kit.px(2.0))
	_treasury_btn.add_child(money)
	_treasury_val_lbl = Kit.label("", 34.0, INK)
	_treasury_val_lbl.name = "TreasuryLabel"
	_treasury_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(_treasury_val_lbl)
	_rate_lbl = Kit.label("", 14.0, INK)
	_rate_lbl.name = "TreasuryRateLabel"
	_rate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(_rate_lbl)

	_warning_strip_btn = Kit.tap_area("WarningStripButton", "Ver o aviso")
	_warning_strip_btn.visible = false
	_warning_strip_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_warning_strip_btn.clip_text = true
	_warning_strip_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_warning_strip_btn.custom_minimum_size = Vector2(0.0, float(Kit.px(44.0)))
	_warning_strip_btn.pressed.connect(func() -> void: warning_banner_pressed.emit())
	UIFxScript.bind_button(_warning_strip_btn, null, "click", false)
	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", Kit.px(14.0))
	pad.add_child(_warning_strip_btn)
	col.add_child(pad)

	_apply_era(1)
	apply_safe_area_inset()
	resized.connect(apply_safe_area_inset)


func _apply_era(era: int) -> void:
	_current_era = clampi(era, 1, 3)
	var f: Font = HollowayThemeScript.get_font_display(_current_era)
	_year_lbl.add_theme_font_override("font", f)
	_treasury_val_lbl.add_theme_font_override("font", f)


func apply_safe_area_inset() -> void:
	if _safe_margin == null:
		return
	var inset: float = HollowayThemeScript.get_safe_area_top_inset(HollowayThemeScript.get_viewport_height_for(self))
	_safe_margin.add_theme_constant_override("margin_top", Kit.px(12.0) + int(roundf(inset)))


## Atualização barata, chamada a cada semana do relógio.
func refresh_weekly_in_place(state: RefCounted) -> void:
	if state == null:
		return
	set_values(int(state.year), int(state.quarter), float(state.nation.get("treasury", 0.0)))


func set_values(year: int, quarter: int, treasury: float) -> void:
	_year_lbl.text = str(year)
	_quarter_lbl.text = Kit.QUARTERS[clampi(quarter, 1, 4) - 1]
	_treasury_val_lbl.text = CurrencyFormatterScript.fmt(treasury)
	_treasury_val_lbl.add_theme_color_override("font_color", Color("#FF9A85") if treasury < 0.0 else INK)


func set_rate(net_per_turn: float) -> void:
	_rate_lbl.text = "%s por turno" % CurrencyFormatterScript.fmt(net_per_turn, true)
	_rate_lbl.add_theme_color_override("font_color", Color("#FF9A85") if net_per_turn < 0.0 else INK)


func refresh(state: RefCounted, catalog: RefCounted) -> void:
	_apply_era(int(state.era))
	apply_safe_area_inset()
	refresh_weekly_in_place(state)
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
	set_rate(float(EconomySystemScript.preview_turn(state, catalog, mults, state.budget).get("net_treasury", 0.0)))
	var urgent: Dictionary = {}
	for w_var: Variant in state.active_warnings:
		var w: Dictionary = w_var as Dictionary
		if urgent.is_empty() or int(w.get("turns_remaining", 2)) < int(urgent.get("turns_remaining", 2)):
			urgent = w
	var more: int = state.active_warnings.size() - 1
	set_warning(str(urgent.get("title", "Aviso")) if not urgent.is_empty() else "", int(urgent.get("turns_remaining", 2)), more)


## Aviso antecipado: título e quantos turnos faltam. Texto vazio esconde.
func set_warning(title: String, turns_left: int = 2, more: int = 0) -> void:
	var when: String = "no próximo turno" if turns_left <= 1 else "em %d turnos" % turns_left
	_show_strip("" if title.is_empty() else "%s %s" % [EraKitScript.pretty(title), when], more, turns_left <= 1)


## Algo que já está acontecendo, sem prazo. Texto vazio esconde.
func set_alert(text: String, more: int = 0) -> void:
	_show_strip(text, more, true)


func _show_strip(text: String, more: int, urgent: bool) -> void:
	_warning_strip_btn.visible = not text.is_empty()
	if text.is_empty():
		return
	_warning_strip_btn.text = text + (" (mais %d)" % more if more > 0 else "")
	var kit: RefCounted = EraKitScript.new(_current_era)
	var col: Color = kit.danger if urgent else kit.accent
	for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		_warning_strip_btn.add_theme_color_override(c, col.lightened(0.15))
	_warning_strip_btn.add_theme_font_override("font", kit.bold)
	IconRegistryScript.apply_button_icon(_warning_strip_btn, "warning", col, false, 40)
