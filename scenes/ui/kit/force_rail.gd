class_name ForceRail
extends PanelContainer
## Contador de forças na beira direita do mapa: um toque abre os detalhes daquela força.

signal force_pressed(category: String)

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ITEMS: Array = [
	["troops", "forca_tropas", "Tropas"],
	["tank", "forca_tanques", "Tanques"],
	["aircraft", "forca_avioes", "Aviões"],
	["helicopter", "forca_helis", "Helicópteros"],
	["ship", "forca_navios", "Navios"],
	["intel", "forca_intel", "Inteligência"]
]
const WIDTH: float = 60.0

var buttons: Dictionary = {}
var _icons: Dictionary = {}
var _counts: Dictionary = {}
var _marks: Dictionary = {}
var _col: VBoxContainer
var _selected: String = ""
var _kit: RefCounted
var _era: int = 0


func _init(button_prefix: String = "ForceSidebarBtn_") -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_col = VBoxContainer.new()
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_theme_constant_override("separation", 0)
	add_child(_col)
	for it: Array in ITEMS:
		var id: String = str(it[0])
		var b: Button = Kit.tap_area(button_prefix + id, str(it[2]))
		b.custom_minimum_size = Vector2(WIDTH, 58.0) * Kit.U
		b.flat = false
		b.pressed.connect(func() -> void: force_pressed.emit(id))
		UIFxScript.bind_button(b, null, "click", false)
		_col.add_child(b)
		var v: VBoxContainer = VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", -Kit.px(2.0))
		b.add_child(v)
		var ic: TextureRect = Kit.icon(str(it[1]), 25.0, Color.WHITE)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var n: Label = Kit.label("0", 19.0, Color.WHITE)
		n.name = "ForceCount_%s" % id
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var mark: Panel = Panel.new()
		mark.name = "ProducingMark"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.visible = false
		mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		mark.offset_left = -12.0 * Kit.U
		mark.offset_right = -4.0 * Kit.U
		mark.offset_top = 5.0 * Kit.U
		mark.offset_bottom = 13.0 * Kit.U
		b.add_child(mark)
		buttons[id] = b
		_icons[id] = ic
		_counts[id] = n
		_marks[id] = mark
	set_era(1)


func set_era(era: int) -> void:
	if era == _era:
		return
	_era = era
	_kit = EraKitScript.new(era)
	var s: StyleBoxFlat = Kit.flat_box(Color(_kit.base, 0.94))
	s.content_margin_top = 4.0 * Kit.U
	s.content_margin_bottom = 4.0 * Kit.U
	if era == 1:
		s.border_width_left = Kit.px(3.0)
		s.border_color = Color("#EFE6CC")
	elif era == 2:
		s.set_corner_radius_all(Kit.px(28.0))
		s.content_margin_top = 10.0 * Kit.U
		s.content_margin_bottom = 10.0 * Kit.U
	else:
		s.border_width_left = 3
		s.border_color = Color(_kit.accent, 0.5)
	add_theme_stylebox_override("panel", s)
	for id: String in _counts:
		(_counts[id] as Label).add_theme_font_override("font", _kit.font)
		(_marks[id] as Panel).add_theme_stylebox_override("panel", Kit.flat_box(_kit.accent, 99.0 if era == 2 else 0.0))
	_paint()


## values: número por força; producing: quais têm produção ou recrutamento em andamento.
func set_values(values: Dictionary, producing: Dictionary, available: Dictionary = {}) -> void:
	for id: String in buttons:
		(_counts[id] as Label).text = str(int(values.get(id, 0)))
		(_marks[id] as Control).visible = bool(producing.get(id, false))
		(buttons[id] as Button).set_meta("off", not bool(available.get(id, true)))
		(buttons[id] as Button).tooltip_text = "%s: %d%s" % [_name_of(id), int(values.get(id, 0)), ", em produção" if bool(producing.get(id, false)) else ""]
	_paint()


func _name_of(id: String) -> String:
	for it: Array in ITEMS:
		if str(it[0]) == id:
			return str(it[2])
	return ""


func set_selected(category: String) -> void:
	_selected = category
	_paint()


func _paint() -> void:
	for id: String in buttons:
		var b: Button = buttons[id] as Button
		var on: bool = id == _selected
		var col: Color = _kit.base if on else (_kit.muted if bool(b.get_meta("off", false)) else _kit.ink)
		(_icons[id] as TextureRect).modulate = col
		(_counts[id] as Label).add_theme_color_override("font_color", col)
		var back: StyleBox = Kit.flat_box(_kit.accent, 20.0 if _era == 2 else 0.0) if on else StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, back)


## Encolhe os itens quando a área livre do mapa é curta e encosta a barra na direita.
func fit_to(area: Vector2) -> void:
	var shown: int = 0
	for b_v: Variant in buttons.values():
		shown += int((b_v as Button).visible)
	var frame: float = get_theme_stylebox("panel").get_minimum_size().y
	var item: float = clampf((area.y - frame - 12.0) / maxf(1.0, float(shown)), 34.0 * Kit.U, 58.0 * Kit.U)
	for b2: Variant in buttons.values():
		(b2 as Button).custom_minimum_size.y = item
	for ic: Variant in _icons.values():
		(ic as TextureRect).custom_minimum_size = Vector2.ONE * clampf(item * 0.43, 18.0 * Kit.U, 25.0 * Kit.U)
	var total: float = item * float(shown) + frame
	# Presa na beira direita: se a área mudar de largura depois, a barra acompanha.
	var right: float = -(6.0 * Kit.U if _era == 2 else 0.0)
	var top: float = clampf((area.y - total) * 0.35, 4.0, 30.0 * Kit.U)
	anchor_left = 1.0
	anchor_right = 1.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = right
	offset_left = right - maxf(WIDTH * Kit.U, get_combined_minimum_size().x)
	offset_top = top
	offset_bottom = top + total
