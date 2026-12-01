class_name HelpBottomSheet
extends Control

signal sheet_closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _backdrop: ColorRect
var _top_dismiss: Control
var _sheet: PanelContainer
var _sheet_margin: MarginContainer
var _title_lbl: Label
var _scroll: ScrollContainer
var _items_box: VBoxContainer
var _close_btn: Button
var _active_tween: Tween
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	var layout_vbox: VBoxContainer = VBoxContainer.new()
	layout_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_vbox.add_theme_constant_override("separation", 0)
	add_child(layout_vbox)

	_top_dismiss = Control.new()
	_top_dismiss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_top_dismiss.custom_minimum_size = Vector2(0, 180)
	_top_dismiss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_dismiss.gui_input.connect(_on_backdrop_input)
	layout_vbox.add_child(_top_dismiss)

	_sheet = PanelContainer.new()
	_sheet.name = "SheetCard"
	_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 24, 0, 0, 0.90))
	HollowayThemeScript.apply_liquid_glass(_sheet, 1, "modal")
	layout_vbox.add_child(_sheet)

	_sheet_margin = MarginContainer.new()
	_sheet_margin.add_theme_constant_override("margin_left", 26)
	_sheet_margin.add_theme_constant_override("margin_right", 26)
	_sheet_margin.add_theme_constant_override("margin_top", 24)
	_sheet_margin.add_theme_constant_override("margin_bottom", 28)
	_sheet.add_child(_sheet_margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	_sheet_margin.add_child(vbox)

	var disp_f: Font = HollowayThemeScript.get_font_display(1)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 36)
	_title_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_PRIMARY)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	vbox.add_child(_title_lbl)

	_scroll = ScrollContainer.new()
	UIFxScript.configure_mobile_scroll(_scroll, 14)
	_scroll.custom_minimum_size = Vector2(0, 440)
	vbox.add_child(_scroll)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 14)
	_scroll.add_child(_items_box)

	_close_btn = Button.new()
	_close_btn.name = "HelpCloseButton"
	_close_btn.text = "ENTENDI"
	_close_btn.custom_minimum_size = Vector2(0, 126)
	_close_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		_close_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_close_btn, 1, Color(0, 0, 0, 0), true, 24, 18, 16)
	IconRegistryScript.apply_button_icon(_close_btn, "check", Color("#0D1014"))
	_close_btn.pressed.connect(close_sheet)
	UIFxScript.bind_button(_close_btn, null, "click", false)
	vbox.add_child(_close_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr
	UIFxScript.bind_button(_close_btn, _audio_mgr, "click", false)


func open(title_text: String, items: Array) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_sheet_margin.add_theme_constant_override("margin_bottom", 28 + bot_in)

	_title_lbl.text = title_text
	for child: Node in _items_box.get_children():
		_items_box.remove_child(child)
		child.queue_free()

	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	for idx: int in range(items.size()):
		if idx > 0:
			var hair: ColorRect = ColorRect.new()
			hair.custom_minimum_size = Vector2(0, 1)
			hair.color = Color(1.0, 1.0, 1.0, 0.08)
			_items_box.add_child(hair)
		var entry: Dictionary = items[idx] as Dictionary
		var rv: VBoxContainer = VBoxContainer.new()
		rv.add_theme_constant_override("separation", 6)
		_items_box.add_child(rv)

		var e_col: Color = entry.get("color", HollowayThemeScript.TEXT_PRIMARY) as Color
		var e_icon: String = str(entry.get("icon", ""))
		if not e_icon.is_empty():
			rv.add_child(IconRegistryScript.make_icon_label_row(e_icon, str(entry.get("title", "")).to_upper(), e_col, e_col, 30, 26, disp_f, 10, true))
		else:
			var lbl: Label = Label.new()
			lbl.text = str(entry.get("title", "")).to_upper()
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.add_theme_font_size_override("font_size", 30)
			lbl.add_theme_color_override("font_color", e_col)
			if disp_f != null:
				lbl.add_theme_font_override("font", disp_f)
			rv.add_child(lbl)

		var desc: Label = Label.new()
		desc.text = str(entry.get("body", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 27)
		desc.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
		rv.add_child(desc)

	var desired_scroll_h: float = clampf(float(items.size()) * 185.0, 320.0, vp_h * 0.60)
	_scroll.custom_minimum_size = Vector2(0, desired_scroll_h)
	_scroll.scroll_vertical = 0
	UIFxScript.enable_touch_scroll_passthrough(_items_box)

	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_dismiss.mouse_filter = Control.MOUSE_FILTER_STOP
	_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true

	if DisplayServer.get_name() == "headless":
		modulate.a = 1.0
		_backdrop.modulate.a = 1.0
		_sheet.modulate.a = 1.0
		return

	modulate.a = 1.0
	_backdrop.modulate.a = 0.0
	_sheet.modulate.a = 0.0
	_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.16)
	_active_tween.tween_property(_sheet, "modulate:a", 1.0, 0.18)


func close_sheet() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_dismiss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not visible:
		return
	if DisplayServer.get_name() == "headless":
		visible = false
		sheet_closed.emit()
		return

	_active_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_active_tween.tween_property(self, "modulate:a", 0.0, 0.12)
	_active_tween.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0
		sheet_closed.emit()
	)


func _on_backdrop_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		close_sheet()
