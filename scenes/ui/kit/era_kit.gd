class_name EraKit
extends RefCounted
## Peças das telas de dentro do jogo na identidade de cada era:
## reta e em papel na Segunda Guerra, redonda na Guerra Fria, de linha fina na era tecnológica.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var era: int = 1
var base: Color
var surface: Color
var elevated: Color
var ink: Color
var muted: Color
var accent: Color
var ok: Color
var warn: Color
var danger: Color
var line: Color
var track: Color
var font: Font
var bold: Font
var audio: RefCounted


func _init(p_era: int = 1, p_audio: RefCounted = null) -> void:
	era = clampi(p_era, 1, 3)
	audio = p_audio
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	base = pal["base"] as Color
	surface = pal["surface"] as Color
	elevated = pal["elevated"] as Color
	ink = pal["text_primary"] as Color
	muted = pal["text_secondary"] as Color
	accent = pal["accent"] as Color
	ok = (pal["ok"] as Color).lightened(0.2)
	warn = pal["warn"] as Color
	danger = (pal["danger"] as Color).lightened(0.16)
	line = Color(ink, 0.16)
	track = Color(ink, 0.14)
	font = HollowayThemeScript.get_font_display(era)
	bold = HollowayThemeScript.get_font_bold()


# --- Texto ---------------------------------------------------------------------------

## Título na fonte da era.
func head(text: String, units: float, color: Color = Color(0, 0, 0, 0)) -> Label:
	return Kit.label(text, units, color if color.a > 0.0 else ink, font)


## Texto corrido, que quebra linha.
func body(text: String, units: float = 15.0, color: Color = Color(0, 0, 0, 0)) -> Label:
	var l: Label = Kit.label(text, units, color if color.a > 0.0 else ink)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func note(text: String, units: float = 14.0) -> Label:
	return body(text, units, muted)


func gap(units: float) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0.0, float(Kit.px(units)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func rule() -> ColorRect:
	return Kit.rule(line)


func hbox(sep_units: float = 0.0) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", Kit.px(sep_units))
	return h


func vbox(sep_units: float = 0.0) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", Kit.px(sep_units))
	return v


## Título à esquerda e um dado discreto à direita, na mesma linha de base.
func title_row(title: String, side: String = "", units: float = 48.0) -> HBoxContainer:
	var h: HBoxContainer = hbox(10.0)
	var t: Label = head(title, units)
	t.name = "Title"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	h.add_child(t)
	if not side.is_empty():
		var s: Label = Kit.label(side, 15.0, muted)
		s.name = "Side"
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(s)
		h.add_theme_constant_override("separation", Kit.px(8.0))
	return h


## Número em destaque com a legenda embaixo.
func stat(value: String, caption: String, units: float = 34.0, color: Color = Color(0, 0, 0, 0)) -> VBoxContainer:
	var v: VBoxContainer = vbox()
	var n: Label = head(value, units, color)
	n.name = "Value"
	n.clip_text = true
	v.add_child(n)
	var c: Label = Kit.label(caption, 14.0, muted)
	c.name = "Caption"
	c.clip_text = true
	v.add_child(c)
	return v


## Três números lado a lado, como no resumo do mapa e da pausa.
func stats(items: Array, units: float = 22.0) -> HBoxContainer:
	var h: HBoxContainer = hbox(10.0)
	for it: Variant in items:
		var a: Array = it as Array
		h.add_child(stat(str(a[0]), str(a[1]), units, a[2] as Color if a.size() > 2 else ink))
	return h


# --- Barras --------------------------------------------------------------------------

## Barra lisa: valor de 0 a 1 e, se houver, uma marca de limite.
func bar(ratio: float, color: Color = Color(0, 0, 0, 0), height_units: float = 6.0, mark: float = -1.0) -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0.0, maxf(6.0, height_units * Kit.U))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.set_meta("ratio", clampf(ratio, 0.0, 1.0))
	var fill: Color = color if color.a > 0.0 else ink
	var back: StyleBoxFlat = Kit.flat_box(track)
	var front: StyleBoxFlat = Kit.flat_box(fill)
	if era == 2:
		back.set_corner_radius_all(99)
		front.set_corner_radius_all(99)
	var mark_col: Color = ink
	c.draw.connect(func() -> void:
		c.draw_style_box(back, Rect2(Vector2.ZERO, c.size))
		var r: float = float(c.get_meta("ratio"))
		if r > 0.0:
			c.draw_style_box(front, Rect2(0.0, 0.0, maxf(c.size.x * r, c.size.y if front.corner_radius_top_left > 0 else 2.0), c.size.y))
		if mark >= 0.0:
			c.draw_rect(Rect2(c.size.x * mark - 2.0, -c.size.y * 0.7, 4.0, c.size.y * 2.4), mark_col)
	)
	return c


## Nome, barra e número na mesma linha.
func bar_row(title: String, value: float, max_value: float = 100.0, color: Color = Color(0, 0, 0, 0), side: String = "") -> HBoxContainer:
	var h: HBoxContainer = hbox(12.0)
	h.custom_minimum_size = Vector2(0.0, float(Kit.px(36.0)))
	var t: Label = Kit.label(title, 15.0, ink)
	t.custom_minimum_size = Vector2(float(Kit.px(84.0)), 0.0)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	h.add_child(bar(value / maxf(1.0, max_value), color))
	var n: Label = head(side if not side.is_empty() else "%.0f" % value, 20.0)
	n.custom_minimum_size = Vector2(float(Kit.px(32.0)), 0.0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return h


# --- Botões --------------------------------------------------------------------------

func _bind(b: Button, sfx: String = "click") -> void:
	UIFxScript.bind_button(b, audio, sfx)


## Ação principal da tela. Na era 3 é contorno; nas outras é cheia.
func main_btn(node_name: String, text: String, on_press: Callable, units: float = 20.0, height_units: float = 54.0, sfx: String = "confirm") -> Button:
	var fill: Color = Kit.CREAM if era == 1 else accent
	var b: Button = Kit.main_button(node_name, text, fill, base, units, font)
	b.custom_minimum_size = Vector2(0.0, float(Kit.px(height_units)))
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(st) as StyleBoxFlat
		s.set_content_margin(SIDE_LEFT, float(Kit.px(22.0)))
		s.set_content_margin(SIDE_RIGHT, float(Kit.px(22.0)))
		if era == 2:
			s.set_corner_radius_all(Kit.px(height_units * 0.5))
		elif era == 3:
			s.set_corner_radius_all(Kit.px(4.0))
			s.bg_color = Color(accent, 0.16 if st.contains("pressed") else 0.0)
			s.border_color = Color(accent, 0.4 if st == "disabled" else 1.0)
			s.set_border_width_all(3)
	if era == 3:
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(c, accent.lightened(0.35))
		b.add_theme_color_override("font_disabled_color", muted)
	elif era == 1:
		b.add_theme_color_override("font_disabled_color", Color(base, 0.7))
	b.pressed.connect(on_press)
	_bind(b, sfx)
	return b


## Ação principal com o preço à direita.
func price_btn(node_name: String, text: String, price: String, on_press: Callable, height_units: float = 56.0) -> Button:
	var b: Button = main_btn(node_name, text, on_press, 20.0, height_units)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var p: Label = head(price, 19.0, b.get_theme_color("font_color"))
	p.name = "Price"
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_right = -float(Kit.px(22.0))
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(p)
	var fs: int = Kit.px(20.0)
	b.custom_minimum_size.x = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(Kit.px(62.0))
	return b


## Ação secundária: texto sublinhado.
func link(node_name: String, text: String, on_press: Callable, color: Color = Color(0, 0, 0, 0)) -> Button:
	var b: Button = Kit.text_button(node_name, text, color if color.a > 0.0 else ink)
	b.pressed.connect(on_press)
	_bind(b)
	return b


func icon_btn(node_name: String, icon_name: String, tip: String, on_press: Callable, color: Color = Color(0, 0, 0, 0)) -> Button:
	var b: Button = Kit.icon_button(node_name, icon_name, tip, color if color.a > 0.0 else ink)
	b.pressed.connect(on_press)
	_bind(b)
	return b


## Linha tocável: nome e detalhe à esquerda, valor e seta à direita, com um fio embaixo.
func row(node_name: String, title: String, detail: String, value: String, on_press: Callable = Callable(), title_color: Color = Color(0, 0, 0, 0), min_units: float = 50.0) -> Button:
	var b: Button = Kit.tap_area(node_name)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m: MarginContainer = MarginContainer.new()
	m.name = "RowBox"
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_top", Kit.px(9.0))
	m.add_theme_constant_override("margin_bottom", Kit.px(9.0))
	b.add_child(m)
	var h: HBoxContainer = hbox(10.0)
	m.add_child(h)
	var v: VBoxContainer = vbox(1.0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var t: Label = body(title, 15.0, title_color if title_color.a > 0.0 else ink)
	t.name = "RowTitle"
	v.add_child(t)
	if not detail.is_empty():
		var d: Label = note(detail, 13.0)
		d.name = "RowDetail"
		v.add_child(d)
	if not value.is_empty():
		var n: Label = head(value, 18.0)
		n.name = "RowValue"
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(n)
	if on_press.is_valid():
		var ic: TextureRect = Kit.icon("seguir", 16.0, muted)
		ic.name = "RowArrow"
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		b.pressed.connect(on_press)
		_bind(b)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var foot: ColorRect = rule()
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -foot.custom_minimum_size.y
	b.add_child(foot)
	var floor_px: float = float(Kit.px(min_units))
	var fit: Callable = func() -> void: b.custom_minimum_size.y = maxf(floor_px, m.get_combined_minimum_size().y)
	m.minimum_size_changed.connect(fit)
	fit.call()
	return b


## Desliga uma linha e mostra o motivo no lugar do valor.
func disable_row(b: Button) -> Button:
	b.disabled = true
	(b.get_node("RowBox") as Control).modulate.a = 0.45
	return b


## Título de um trecho da tela, com o fio embaixo.
func section(text: String, side: String = "", before: float = 26.0) -> VBoxContainer:
	var v: VBoxContainer = vbox()
	v.add_child(gap(before))
	var h: HBoxContainer = hbox(10.0)
	v.add_child(h)
	var t: Label = body(text, 20.0)
	t.name = "SectionTitle"
	t.add_theme_font_override("font", font)
	h.add_child(t)
	if not side.is_empty():
		var s: Label = Kit.label(side, 13.0, muted)
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(s)
	v.add_child(gap(6.0))
	v.add_child(rule())
	return v


## Efeitos em poucas palavras. items: [[texto, 1 bom | -1 ruim | 0 neutro]].
func tags(items: Array, units: float = 13.0) -> HFlowContainer:
	var f: HFlowContainer = HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", Kit.px(14.0))
	f.add_theme_constant_override("v_separation", Kit.px(2.0))
	for it: Variant in items:
		var a: Array = it as Array
		var tone: int = int(a[1])
		f.add_child(Kit.label(str(a[0]), units, ok if tone > 0 else (danger if tone < 0 else muted), bold))
	return f


## Escolha entre várias: marca à esquerda, nome e detalhe no meio, preço à direita.
func pick_row(node_name: String, title: String, detail: String, value: String, selected: bool, on_pick: Callable, effects: Array = [], locked: bool = false, big: bool = false) -> Button:
	var b: Button = row(node_name, title, detail, value)
	var h: HBoxContainer = b.get_node("RowBox").get_child(0) as HBoxContainer
	h.add_theme_constant_override("separation", Kit.px(12.0))
	var v: VBoxContainer = h.get_child(0) as VBoxContainer
	if big:
		var t: Label = v.get_child(0) as Label
		t.add_theme_font_override("font", font)
		t.add_theme_font_size_override("font_size", Kit.px(22.0))
	elif selected:
		(v.get_child(0) as Label).add_theme_font_override("font", bold)
	if not effects.is_empty():
		v.add_child(tags(effects))
	var mark: Control
	if locked:
		mark = Kit.icon("cadeado", 22.0, muted)
		v.modulate.a = 0.6
	else:
		mark = Control.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.custom_minimum_size = Vector2.ONE * float(Kit.px(22.0))
		mark.draw.connect(func() -> void:
			var k: float = mark.size.x
			var col: Color = accent if selected else muted
			if era == 2:
				if selected:
					mark.draw_circle(Vector2.ONE * k * 0.5, k * 0.5, col, true, -1.0, true)
					mark.draw_circle(Vector2.ONE * k * 0.5, k * 0.2, base, true, -1.0, true)
				else:
					mark.draw_arc(Vector2.ONE * k * 0.5, k * 0.5 - 3.0, 0.0, TAU, 40, col, 5.0, true)
			elif selected:
				mark.draw_rect(Rect2(0.0, 0.0, k, k), col)
				mark.draw_rect(Rect2(k * 0.32, k * 0.32, k * 0.36, k * 0.36), base)
			else:
				mark.draw_rect(Rect2(2.5, 2.5, k - 5.0, k - 5.0), col, false, 5.0)
		)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(on_pick)
		_bind(b)
	mark.name = "PickMark"
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mark)
	h.move_child(mark, 0)
	b.disabled = locked
	b.set_meta("selected", selected)
	return b


## Linha com caixa de marcar.
func check_row(node_name: String, title: String, detail: String, checked: bool, on_toggle: Callable) -> Button:
	var b: Button = row(node_name, title, detail, "")
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func() -> void: on_toggle.call(not checked))
	_bind(b)
	var box: Panel = Panel.new()
	box.name = "CheckBox"
	box.custom_minimum_size = Vector2.ONE * float(Kit.px(26.0))
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: StyleBoxFlat = Kit.flat_box(accent if checked else Color(accent, 0.0), 6.0 if era == 2 else 1.0)
	s.border_color = accent if checked else muted
	s.set_border_width_all(4)
	box.add_theme_stylebox_override("panel", s)
	if checked:
		var ink_c: Color = base
		box.draw.connect(func() -> void:
			var k: float = box.size.x
			box.draw_polyline(PackedVector2Array([Vector2(k * 0.24, k * 0.52), Vector2(k * 0.43, k * 0.71), Vector2(k * 0.77, k * 0.3)]), ink_c, k * 0.11, true)
		)
	(b.get_node("RowBox").get_child(0) as Control).add_child(box)
	return b


## Abas de texto com o traço embaixo da escolhida.
func text_tabs(items: Array, selected: String, on_pick: Callable, name_prefix: String) -> HBoxContainer:
	var h: HBoxContainer = hbox(4.0)
	for it: Variant in items:
		var a: Array = it as Array
		var id: String = str(a[0])
		var on: bool = id == selected
		var b: Button = Kit.tap_area(name_prefix + id)
		b.text = str(a[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, float(Kit.px(46.0)))
		b.add_theme_font_size_override("font_size", Kit.px(14.0))
		if on:
			b.add_theme_font_override("font", bold)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, ink if on else muted)
		var tick: Color = accent
		if on:
			b.draw.connect(func() -> void:
				var w: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
				b.draw_rect(Rect2((b.size.x - w) * 0.5, b.size.y - 6.0, w, 6.0), tick)
			)
		b.pressed.connect(func() -> void: on_pick.call(id))
		_bind(b)
		h.add_child(b)
	return h


## Escolha única em uma faixa só, como a qualidade da imagem.
func segments(items: Array, selected: String, on_pick: Callable, name_prefix: String) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var back: StyleBoxFlat = Kit.flat_box(elevated, 99.0 if era == 2 else 2.0)
	back.set_content_margin_all(8.0)
	p.add_theme_stylebox_override("panel", back)
	var h: HBoxContainer = hbox(1.0)
	p.add_child(h)
	for it: Variant in items:
		var a: Array = it as Array
		var id: String = str(a[0])
		var on: bool = id == selected
		var b: Button = Kit.tap_area(name_prefix + id, str(a[1]))
		b.text = str(a[1])
		b.flat = false
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, float(Kit.px(44.0)))
		b.add_theme_font_size_override("font_size", Kit.px(14.0))
		var pill: StyleBoxFlat = Kit.flat_box(ink if on else Color(ink, 0.0), 99.0 if era == 2 else 1.0)
		for st: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, pill)
		if on:
			b.add_theme_font_override("font", bold)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, base if on else ink)
		b.pressed.connect(func() -> void: on_pick.call(id))
		_bind(b)
		h.add_child(b)
	return p


## Barra dividida em partes com a legenda embaixo. parts: [[nome, valor, texto, cor]].
func split_bar(parts: Array, height_units: float = 24.0) -> VBoxContainer:
	var v: VBoxContainer = vbox(8.0)
	var h: HBoxContainer = hbox(3.0)
	h.custom_minimum_size.y = height_units * Kit.U
	v.add_child(h)
	var leg: HFlowContainer = HFlowContainer.new()
	leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg.add_theme_constant_override("h_separation", Kit.px(11.0))
	v.add_child(leg)
	for it: Variant in parts:
		var a: Array = it as Array
		if float(a[1]) > 0.0:
			var p: Panel = Panel.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p.size_flags_stretch_ratio = float(a[1])
			p.add_theme_stylebox_override("panel", Kit.flat_box(a[3] as Color, 7.0 if era == 2 else 0.0))
			h.add_child(p)
		var g: HBoxContainer = hbox(6.0)
		g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		leg.add_child(g)
		var dot: Panel = Panel.new()
		dot.custom_minimum_size = Vector2.ONE * 9.0 * Kit.U
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", Kit.flat_box(a[3] as Color, 99.0 if era == 2 else 0.0))
		g.add_child(dot)
		g.add_child(Kit.label(str(a[0]), 13.0, muted))
		g.add_child(Kit.label(str(a[2]), 13.0, ink, bold))
	return v


## Nome, controle deslizante e valor em %, para o som.
func slider_row(node_name: String, title: String, value: float, on_change: Callable) -> HBoxContainer:
	var h: HBoxContainer = hbox(14.0)
	h.custom_minimum_size.y = float(Kit.px(52.0))
	var t: Label = body(title)
	t.size_flags_horizontal = Control.SIZE_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.custom_minimum_size.x = float(Kit.px(88.0))
	h.add_child(t)
	var s: HSlider = HSlider.new()
	s.name = node_name
	s.tooltip_text = title
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var back: StyleBoxFlat = Kit.flat_box(elevated.lightened(0.08), 4.0 if era == 2 else 0.0)
	back.content_margin_top = 4.0 * Kit.U
	back.content_margin_bottom = 4.0 * Kit.U
	s.add_theme_stylebox_override("slider", back)
	var full: StyleBoxFlat = back.duplicate() as StyleBoxFlat
	full.bg_color = accent
	s.add_theme_stylebox_override("grabber_area", full)
	s.add_theme_stylebox_override("grabber_area_highlight", full)
	var knob: Texture2D = _knob()
	for ic: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(ic, knob)
	h.add_child(s)
	var v: Label = Kit.label("%d%%" % roundi(value * 100.0), 15.0, ink, bold)
	v.custom_minimum_size.x = float(Kit.px(44.0))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = "%d%%" % roundi(x * 100.0)
		on_change.call(x)
	)
	return h


func _knob() -> Texture2D:
	var n: int = Kit.px(20.0)
	var im: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var r: float = float(n) * 0.5
	for y: int in range(n):
		for x: int in range(n):
			var d: float = Vector2(float(x) + 0.5 - r, float(y) + 0.5 - r).length() if era == 2 else maxf(absf(float(x) + 0.5 - r), absf(float(y) + 0.5 - r))
			im.set_pixel(x, y, Color(accent, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


## Número grande com a legenda do lado.
func big_stat(value: String, caption: String, units: float = 44.0) -> HBoxContainer:
	var h: HBoxContainer = hbox(12.0)
	h.add_child(head(value, units, accent))
	var n: Label = note(caption, 15.0)
	n.size_flags_vertical = Control.SIZE_SHRINK_END
	n.add_theme_constant_override("line_spacing", 0)
	h.add_child(n)
	return h


## Linha só de leitura: nome apagado à esquerda e valor forte à direita.
func fact_row(title: String, value: String, value_name: String = "") -> VBoxContainer:
	var v: VBoxContainer = vbox()
	var h: HBoxContainer = hbox(16.0)
	h.custom_minimum_size.y = float(Kit.px(52.0))
	v.add_child(h)
	var t: Label = Kit.label(title, 15.0, muted)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	var x: Label = body(value, 15.0)
	x.add_theme_font_override("font", bold)
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not value_name.is_empty():
		x.name = value_name
	h.add_child(x)
	v.add_child(rule())
	return v


## Linha com ícone na frente: conquista aberta ou ainda trancada.
func icon_row(node_name: String, icon_name: String, title: String, detail: String, open: bool, color: Color = Color(0, 0, 0, 0)) -> Button:
	var b: Button = row(node_name, title, detail, "", Callable(), ink if open else muted, 62.0)
	var h: HBoxContainer = b.get_node("RowBox").get_child(0) as HBoxContainer
	var ic: TextureRect = Kit.icon(icon_name, 21.0, (color if color.a > 0.0 else accent) if open else muted)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	h.move_child(ic, 0)
	if open:
		(b.find_child("RowTitle", true, false) as Label).add_theme_font_override("font", bold)
	return b


## Decisão: nome grande, uma frase do que acontece e os efeitos em cor.
func choice_row(node_name: String, title: String, detail: String, effects: Array, on_pick: Callable) -> Button:
	var b: Button = row(node_name, title, detail, "", on_pick, Color(0, 0, 0, 0), 74.0)
	var t: Label = b.find_child("RowTitle", true, false) as Label
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", Kit.px(22.0))
	if not effects.is_empty():
		t.get_parent().add_child(tags(effects))
	(t.get_parent() as VBoxContainer).add_theme_constant_override("separation", Kit.px(3.0))
	return b


## O que mudou: nome, antes, depois.
func change_row(title: String, before: String, after: String, good: int = 0) -> VBoxContainer:
	var v: VBoxContainer = vbox()
	var h: HBoxContainer = hbox(10.0)
	h.custom_minimum_size.y = float(Kit.px(54.0))
	v.add_child(h)
	var t: Label = body(title)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	if not before.is_empty():
		var a: Label = head(before, 18.0, muted)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(a)
		var ic: TextureRect = Kit.icon("ir", 16.0, muted)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var z: Label = head(after, 23.0, ok if good > 0 else (danger if good < 0 else ink))
	z.custom_minimum_size.x = float(Kit.px(52.0))
	z.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	z.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(z)
	v.add_child(rule())
	return v


## Recado com ícone na frente: aviso que pede atenção.
func alert_row(text: String, color: Color = Color(0, 0, 0, 0)) -> HBoxContainer:
	var h: HBoxContainer = hbox(14.0)
	var ic: TextureRect = Kit.icon("alerta", 24.0, color if color.a > 0.0 else accent)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	h.add_child(body(text, 15.0))
	return h


# --- Superfícies ---------------------------------------------------------------------

## Fundo cheio das telas.
func page_box(pad_units: float = 0.0) -> StyleBoxFlat:
	var s: StyleBoxFlat = Kit.flat_box(base)
	s.set_content_margin_all(pad_units * Kit.U)
	return s


## Gaveta que sobe do pé da tela: régua na era 1, cantos redondos na era 2, fio fino na era 3.
func sheet_box() -> StyleBoxFlat:
	var s: StyleBoxFlat = Kit.flat_box(base)
	s.content_margin_left = 20.0 * Kit.U
	s.content_margin_right = 20.0 * Kit.U
	s.content_margin_top = (22.0 if era == 1 else 16.0) * Kit.U
	s.content_margin_bottom = 26.0 * Kit.U
	if era == 1:
		s.border_width_top = Kit.px(3.0)
		s.border_color = Kit.CREAM
	elif era == 2:
		s.corner_radius_top_left = Kit.px(32.0)
		s.corner_radius_top_right = Kit.px(32.0)
	else:
		s.border_width_top = 3
		s.border_color = Color(accent, 0.5)
	return s


## Marcas da régua no alto da gaveta da era 1.
func draw_ruler(target: Control) -> void:
	if era != 1:
		return
	var x: float = 0.0
	while x < target.size.x:
		target.draw_rect(Rect2(x, 3.0 * Kit.U, 2.5, 8.0 * Kit.U), Kit.CREAM)
		x += 13.0 * Kit.U


static func clear(box: Node, keep: Array = []) -> void:
	for c: Node in box.get_children():
		if not keep.has(c):
			box.remove_child(c)
			c.queue_free()


static func pretty(text: String) -> String:
	## Deixa em frase normal os textos que o jogo guarda em maiúsculas.
	if text.is_empty() or text != text.to_upper():
		return Kit.CountryGrammarScript.fix(text)
	return text.substr(0, 1) + text.substr(1).to_lower()
