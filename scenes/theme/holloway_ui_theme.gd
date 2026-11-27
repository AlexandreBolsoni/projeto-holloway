class_name HollowayUITheme
extends RefCounted
## Base contemporânea de tokens visuais do Projeto Holloway (Godot 4.x, GDScript estrito).
## Calibrado para viewport mobile de 1080px de largura (9:16 até 20:9 Edge-to-Edge).

# --- Paleta Base (Era I · Aço & Pólvora — evoluída para superfícies modernas e translúcidas)
const BASE: Color = Color("#101214")
const SURFACE: Color = Color("#191C21")
const ELEVATED: Color = Color("#232830")
const ELEVATED_HOVER: Color = Color("#2C323C")
const ELEVATED_PRESSED: Color = Color("#1B1F26")
const BORDER: Color = Color(1.0, 1.0, 1.0, 0.11)
const BORDER_DIM: Color = Color(1.0, 1.0, 1.0, 0.07)

# --- Texto de alta legibilidade mobile (contraste >= 4.5:1)
const TEXT_PRIMARY: Color = Color("#F2EDE2")
const TEXT_SECONDARY: Color = Color("#B9B4A8")
const TEXT_MUTED: Color = Color("#9B968B")
const TEXT_DISABLED: Color = Color("#63605A")

# --- Acentos e status
const ACCENT: Color = Color("#C9A24D")
const ACCENT_LIP: Color = Color("#8F6F2D")
const SCIENCE: Color = Color("#4AA8AD")
const OK: Color = Color("#6CA37C")
const WARN: Color = Color("#D49446")
const DANGER: Color = Color("#D95B5B")
const INTEL: Color = Color("#7B89F4")
const DANGER_FILL: Color = Color("#9E3838")

# --- Escala Tipográfica Mobile Real (1080px base — ZERO micro-fontes)
const FONT_SMALL: int = 24
const FONT_BODY: int = 29
const FONT_HEADING: int = 46
const FONT_VALUE: int = 40

# --- Geometria Contemporânea Arredondada & Espaçamento
const RADIUS: int = 16
const PAD_H: int = 24
const PAD_V: int = 18
const CARD_PAD: int = 22
const GAP: int = 16


static func _modern_card(
		bg: Color,
		border_col: Color = BORDER_DIM,
		radius: int = RADIUS,
		pad_h: int = CARD_PAD,
		pad_v: int = CARD_PAD,
		shadow_sz: int = 10,
		shadow_y: int = 4) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	s.shadow_size = shadow_sz
	s.shadow_offset = Vector2(0.0, float(shadow_y))
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


static func _primary_btn(fill: Color, pressed_state: bool = false, radius: int = RADIUS) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill.darkened(0.08) if pressed_state else fill
	s.border_color = fill.lightened(0.24)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	s.shadow_size = 4 if pressed_state else 10
	s.shadow_offset = Vector2(0.0, 1.0 if pressed_state else 4.0)
	s.content_margin_left = PAD_H
	s.content_margin_right = PAD_H
	s.content_margin_top = PAD_V
	s.content_margin_bottom = PAD_V
	s.anti_aliasing = true
	return s


static func _focus_box(accent: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	s.set_border_width_all(2)
	s.set_corner_radius_all(RADIUS)
	return s


static func _button_colors(t: Theme, type_name: String, normal: Color, hover: Color, pressed: Color) -> void:
	t.set_color("font_color", type_name, normal)
	t.set_color("font_hover_color", type_name, hover)
	t.set_color("font_pressed_color", type_name, pressed)
	t.set_color("font_hover_pressed_color", type_name, pressed)
	t.set_color("font_focus_color", type_name, normal)
	t.set_color("font_disabled_color", type_name, TEXT_DISABLED)


static func build(
		accent: Color = ACCENT,
		font: Font = null,
		base_col: Color = BASE,
		surf_col: Color = SURFACE,
		elev_col: Color = ELEVATED,
		text_pri: Color = TEXT_PRIMARY,
		text_sec: Color = TEXT_SECONDARY) -> Theme:
	var t: Theme = Theme.new()
	if font != null:
		t.default_font = font
	t.default_font_size = FONT_BODY

	# ---------- Label ----------
	t.set_color("font_color", "Label", text_pri)
	t.set_font_size("font_size", "Label", FONT_BODY)

	_label_variation(t, "Heading", text_pri, FONT_HEADING)
	_label_variation(t, "Value", text_pri, FONT_VALUE)
	_label_variation(t, "Caption", text_sec, FONT_SMALL)
	_label_variation(t, "Primary", text_pri, FONT_BODY)
	_label_variation(t, "StatusOk", OK, FONT_BODY)
	_label_variation(t, "StatusWarn", WARN, FONT_BODY)
	_label_variation(t, "StatusDanger", DANGER, FONT_BODY)
	_label_variation(t, "Science", SCIENCE, FONT_BODY)
	_label_variation(t, "Intel", INTEL, FONT_BODY)
	_label_variation(t, "Accent", accent, FONT_BODY)

	# ---------- Button (padrão: superfície elevada arredondada sem borda pesada) ----------
	t.set_stylebox("normal", "Button", _modern_card(elev_col, BORDER, 14, 20, 14, 6, 3))
	t.set_stylebox("hover", "Button", _modern_card(elev_col.lightened(0.08), Color(accent.r, accent.g, accent.b, 0.42), 14, 20, 14, 8, 3))
	t.set_stylebox("pressed", "Button", _modern_card(surf_col, Color(accent.r, accent.g, accent.b, 0.55), 14, 20, 14, 2, 1))
	t.set_stylebox("hover_pressed", "Button", _modern_card(surf_col, Color(accent.r, accent.g, accent.b, 0.55), 14, 20, 14, 2, 1))
	t.set_stylebox("disabled", "Button", _modern_card(surf_col.darkened(0.10), BORDER_DIM, 14, 20, 14, 0, 0))
	t.set_stylebox("focus", "Button", _focus_box(accent))
	t.set_font_size("font_size", "Button", 28)
	_button_colors(t, "Button", text_pri, text_pri, accent)

	# ---------- PrimaryButton ----------
	t.add_type("PrimaryButton")
	t.set_type_variation("PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", _primary_btn(accent, false))
	t.set_stylebox("hover", "PrimaryButton", _primary_btn(accent.lightened(0.08), false))
	t.set_stylebox("pressed", "PrimaryButton", _primary_btn(accent, true))
	t.set_stylebox("hover_pressed", "PrimaryButton", _primary_btn(accent, true))
	_button_colors(t, "PrimaryButton", base_col, base_col, base_col)

	# ---------- DangerButton ----------
	t.add_type("DangerButton")
	t.set_type_variation("DangerButton", "Button")
	t.set_stylebox("normal", "DangerButton", _primary_btn(DANGER_FILL, false))
	t.set_stylebox("hover", "DangerButton", _primary_btn(DANGER_FILL.lightened(0.10), false))
	t.set_stylebox("pressed", "DangerButton", _primary_btn(DANGER_FILL, true))
	t.set_stylebox("hover_pressed", "DangerButton", _primary_btn(DANGER_FILL, true))
	_button_colors(t, "DangerButton", text_pri, text_pri, text_pri)

	# ---------- PanelContainer ----------
	t.set_stylebox("panel", "PanelContainer", _modern_card(surf_col, BORDER_DIM, RADIUS, CARD_PAD, CARD_PAD))

	t.add_type("CardRaised")
	t.set_type_variation("CardRaised", "PanelContainer")
	t.set_stylebox("panel", "CardRaised", _modern_card(elev_col, BORDER, RADIUS, CARD_PAD, CARD_PAD))

	t.add_type("HudBar")
	t.set_type_variation("HudBar", "PanelContainer")
	t.set_stylebox("panel", "HudBar", _modern_card(Color(surf_col.r, surf_col.g, surf_col.b, 0.90), BORDER_DIM, 0, 20, 14))

	# ---------- ProgressBar ----------
	var bar_bg: StyleBoxFlat = StyleBoxFlat.new()
	bar_bg.bg_color = base_col
	bar_bg.set_corner_radius_all(10)
	var bar_fill: StyleBoxFlat = StyleBoxFlat.new()
	bar_fill.bg_color = accent
	bar_fill.set_corner_radius_all(10)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", text_pri)
	t.set_font_size("font_size", "ProgressBar", FONT_SMALL)

	# ---------- LineEdit ----------
	t.set_stylebox("normal", "LineEdit", _modern_card(base_col, BORDER, 14, 20, 16, 0, 0))
	t.set_stylebox("focus", "LineEdit", _modern_card(base_col, Color(accent.r, accent.g, accent.b, 0.65), 14, 20, 16, 0, 0))
	t.set_color("font_color", "LineEdit", text_pri)
	t.set_color("font_placeholder_color", "LineEdit", text_sec)
	t.set_font_size("font_size", "LineEdit", 28)

	t.set_constant("separation", "VBoxContainer", GAP)
	t.set_constant("separation", "HBoxContainer", GAP)

	return t


static func _label_variation(t: Theme, variation: String, color: Color, size: int) -> void:
	t.add_type(variation)
	t.set_type_variation(variation, "Label")
	t.set_color("font_color", variation, color)
	t.set_font_size("font_size", variation, size)
