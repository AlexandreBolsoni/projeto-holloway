class_name ConfirmSheet
extends ColorRect
## Confirmação: cartão que sobe do pé da tela com a pergunta, o que acontece e as duas respostas.

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var card: PanelContainer
var title_lbl: Label
var body_lbl: Label
var accept_btn: Button
var cancel_btn: Button
var _names: Dictionary


## names: card, title, body, accept, cancel.
func _init(names: Dictionary = {}) -> void:
	_names = names


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.0, 0.0, 0.66)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open(era: int, audio: RefCounted, title: String, text: String, accept: String, cancel: String, on_accept: Callable, danger: bool = false) -> void:
	EraKitScript.clear(self)
	var kit: RefCounted = EraKitScript.new(era, audio)
	card = PanelContainer.new()
	card.name = str(_names.get("card", "ConfirmCard"))
	var box: StyleBoxFlat = kit.sheet_box()
	box.content_margin_top = 28.0 * Kit.U
	box.content_margin_bottom = 28.0 * Kit.U + HollowayThemeScript.get_safe_area_bottom_inset(HollowayThemeScript.get_viewport_height_for(self))
	card.add_theme_stylebox_override("panel", box)
	card.anchor_left = 0.0
	card.anchor_right = 1.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.draw.connect(func() -> void: kit.draw_ruler(card))
	add_child(card)
	var v: VBoxContainer = kit.vbox(12.0)
	card.add_child(v)
	title_lbl = kit.head(title, 30.0)
	title_lbl.name = str(_names.get("title", "ConfirmTitle"))
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(title_lbl)
	body_lbl = kit.body(text)
	body_lbl.name = str(_names.get("body", "ConfirmBody"))
	v.add_child(body_lbl)
	v.add_child(kit.gap(6.0))
	accept_btn = kit.main_btn(str(_names.get("accept", "ConfirmAccept")), accept, func() -> void: on_accept.call())
	if danger:
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var s: StyleBoxFlat = accept_btn.get_theme_stylebox(st).duplicate() as StyleBoxFlat
			if era == 3:
				s.border_color = kit.danger
			else:
				s.bg_color = kit.danger
			accept_btn.add_theme_stylebox_override(st, s)
		if era == 3:
			accept_btn.add_theme_color_override("font_color", kit.danger)
	v.add_child(accept_btn)
	cancel_btn = kit.link(str(_names.get("cancel", "ConfirmCancel")), cancel, close)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(cancel_btn)
	visible = true


func close() -> void:
	visible = false
