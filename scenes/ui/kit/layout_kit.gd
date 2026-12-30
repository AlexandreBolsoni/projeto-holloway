class_name LayoutKit
extends RefCounted
## Peças do layout novo. As medidas usam a unidade do desenho: 390 de largura vira 1080 no jogo.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const CountryGrammarScript = preload("res://core/country_grammar.gd")

const U: float = 1080.0 / 390.0
const CREAM: Color = Color("#F2EAD3")
const ICON_DIR: String = "res://assets/icons/layout/"
const ERA_TITLES: Dictionary = {1: "Segunda Guerra", 2: "Guerra Fria", 3: "Guerra Tecnológica"}
const QUARTERS: Array[String] = ["1º trimestre", "2º trimestre", "3º trimestre", "4º trimestre"]


static func px(design_units: float) -> int:
	return int(roundf(design_units * U))


## Fonte grossa única da abertura e dos menus.
static func font_menu() -> Font:
	return HollowayThemeScript.get_font_display(1)


static func quarter_text(year: int, quarter: int) -> String:
	return "%s de %d" % [QUARTERS[clampi(quarter, 1, 4) - 1], year]


## Nome escrito direto no mapa: sem caixa, só uma sombra suave para ler sobre terra e mar.
static func map_label(text: String, units: float, color: Color) -> Label:
	var l: Label = label(text, units, color, HollowayThemeScript.get_font_clean_bold())
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.02, 0.05, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 7)
	return l


static func label(text: String, size_units: float, color: Color, font: Font = null) -> Label:
	var l: Label = Label.new()
	l.text = CountryGrammarScript.fix(text)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px(size_units))
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


static func icon(icon_name: String, size_units: float, color: Color) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.texture = ResourceCacheScript.get_texture(ICON_DIR + icon_name + ".svg")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2.ONE * float(px(size_units))
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func flat_box(color: Color, radius_units: float = 0.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(px(radius_units))
	return s


## Área de toque sem desenho próprio; o conteúdo visível fica por cima ou dentro.
static func tap_area(node_name: String, accessible_text: String = "") -> Button:
	var b: Button = Button.new()
	b.name = node_name
	b.tooltip_text = accessible_text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", px(15.0))
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UIFxScript.bind_button(b, null, "click", false)
	return b


## Botão principal cheio, com canto quase reto.
static func main_button(node_name: String, text: String, fill: Color, ink: Color, size_units: float = 24.0, font: Font = null) -> Button:
	var b: Button = Button.new()
	b.name = node_name
	b.text = CountryGrammarScript.fix(text)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, float(px(60.0)))
	b.add_theme_font_override("font", font if font != null else font_menu())
	b.add_theme_font_size_override("font_size", px(size_units))
	b.add_theme_stylebox_override("normal", flat_box(fill, 2.0))
	b.add_theme_stylebox_override("hover", flat_box(fill.lightened(0.05), 2.0))
	b.add_theme_stylebox_override("pressed", flat_box(fill.darkened(0.12), 2.0))
	b.add_theme_stylebox_override("hover_pressed", flat_box(fill.darkened(0.12), 2.0))
	b.add_theme_stylebox_override("disabled", flat_box(Color(fill, 0.35), 2.0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.6))
	return b


## Botão de texto sublinhado, para a ação secundária.
static func text_button(node_name: String, text: String, color: Color, size_units: float = 15.0) -> Button:
	var b: Button = tap_area(node_name)
	b.text = CountryGrammarScript.fix(text)
	b.custom_minimum_size = Vector2(0.0, float(px(48.0)))
	b.add_theme_font_size_override("font_size", px(size_units))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, color)
	b.draw.connect(func() -> void:
		var f: Font = b.get_theme_font("font")
		var fs: int = b.get_theme_font_size("font_size")
		var w: float = f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x: float = (b.size.x - w) * 0.5
		if b.alignment == HORIZONTAL_ALIGNMENT_LEFT:
			x = 0.0
		var y: float = b.size.y * 0.5 + float(fs) * 0.56
		b.draw_line(Vector2(x, y), Vector2(x + w, y), color, 2.0)
	)
	return b


## Botão só com ícone, com área de toque de 48.
static func icon_button(node_name: String, icon_name: String, accessible_text: String, color: Color, icon_units: float = 24.0) -> Button:
	var b: Button = tap_area(node_name, accessible_text)
	b.custom_minimum_size = Vector2.ONE * float(px(48.0))
	var ic: TextureRect = icon(icon_name, icon_units, color)
	var half: float = float(px(icon_units)) * 0.5
	ic.set_anchors_preset(Control.PRESET_CENTER)
	ic.offset_left = -half
	ic.offset_top = -half
	ic.offset_right = half
	ic.offset_bottom = half
	b.add_child(ic)
	return b


static func rule(color: Color, thickness_units: float = 1.0) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0.0, maxf(2.0, thickness_units * U))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func place(node: Control, x: float, y: float, w: float, h: float) -> void:
	node.position = Vector2(x, y) * U
	node.size = Vector2(w, h) * U
