class_name HollowayTheme
extends RefCounted

const UIThemeScript = preload("res://scenes/theme/holloway_ui_theme.gd")

const FONT_REGULAR_PATH: String = "res://assets/fonts/Inter-Regular.otf"
const FONT_BOLD_PATH: String = "res://assets/fonts/Inter-Bold.otf"
const FONT_DISPLAY_ERA12_PATH: String = "res://assets/fonts/BarlowCondensed-Bold.ttf"
const FONT_DISPLAY_ERA3_PATH: String = "res://assets/fonts/Rajdhani-Bold.ttf"
const FONT_MONO_PATH: String = "res://assets/fonts/JetBrainsMono-SemiBold.ttf"
const GRAIN_SUBTLE_PATH: String = "res://assets/ui/grain_subtle.png"

# Calibrated 1080w Mobile Typography & Touch Dimensions (Zero micro-fonts!)
const FONT_HERO: int = 78
const FONT_H1: int = 46
const FONT_H2: int = 36
const FONT_VALUE: int = 40
const FONT_BODY: int = 29
const FONT_CAPTION: int = 24
const BTN_PRIMARY_H: int = 128
const BTN_SECONDARY_H: int = 116

# Base Palette Tokens (Preserved from HollowayTheme, evolved for modern surfaces & gradients)
const BG_OCEAN: Color = UIThemeScript.BASE                     # #101214
const BG_SURFACE: Color = UIThemeScript.SURFACE                # #191C21
const BG_ELEVATED: Color = UIThemeScript.ELEVATED              # #232830
const BG_ELEVATED_HOVER: Color = UIThemeScript.ELEVATED_HOVER
const BG_ELEVATED_PRESSED: Color = UIThemeScript.ELEVATED_PRESSED
const BORDER_TECH: Color = UIThemeScript.BORDER
const BORDER_DIM: Color = UIThemeScript.BORDER_DIM

const TEXT_PRIMARY: Color = UIThemeScript.TEXT_PRIMARY
const TEXT_SECONDARY: Color = UIThemeScript.TEXT_SECONDARY
const TEXT_MUTED: Color = UIThemeScript.TEXT_MUTED
const TEXT_DISABLED: Color = UIThemeScript.TEXT_DISABLED

const ACCENT_PRIMARY: Color = UIThemeScript.ACCENT             # #C9A24D
const ACCENT_LIP: Color = UIThemeScript.ACCENT_LIP
const ACCENT_HOVER: Color = Color("#E4C578")
const ACCENT_SCIENCE: Color = UIThemeScript.SCIENCE            # #4AA8AD

const STATUS_OK: Color = UIThemeScript.OK                      # #6CA37C
const STATUS_WARN: Color = UIThemeScript.WARN                  # #D49446
const STATUS_DANGER: Color = UIThemeScript.DANGER              # #D95B5B
const STATUS_INTEL: Color = UIThemeScript.INTEL                # #7B89F4
const DANGER_FILL: Color = UIThemeScript.DANGER_FILL

# Geopolitical Bloc Colors
const BLOC_ALLIES: Color = Color("#3D7FA1")
const BLOC_AXIS: Color = Color("#B54B3D")
const BLOC_COMINTERN: Color = Color("#A33648")
const BLOC_SOVEREIGN: Color = Color("#2BAE84")
const BLOC_PACIFIC: Color = Color("#D95B43")
const BLOC_NON_ALIGNED: Color = Color("#6B7D5C")
const PLAYER_HALO: Color = UIThemeScript.ACCENT

static var _cached_display_fonts: Dictionary = {}
static var _cached_mono_font: Font = null


static func get_bloc_color(bloc_id: String) -> Color:
	match bloc_id:
		"allies", "pole_alpha":
			return BLOC_ALLIES
		"axis":
			return BLOC_AXIS
		"comintern", "pole_beta":
			return BLOC_COMINTERN
		"sovereign_league":
			return BLOC_SOVEREIGN
		"pacific_empire":
			return BLOC_PACIFIC
		_:
			return BLOC_NON_ALIGNED


static func get_bloc_name(bloc_id: String) -> String:
	match bloc_id:
		"allies":
			return "Bloco Aliado"
		"axis":
			return "Bloco do Eixo"
		"comintern":
			return "Bloco Oriental"
		"sovereign_league":
			return "Liga Soberana do Sul"
		"pacific_empire":
			return "Império do Pacífico"
		"pole_alpha":
			return "Polo Alfa"
		"pole_beta":
			return "Polo Beta"
		_:
			return "Não-Alinhado"


static func get_era_palette(era: int) -> Dictionary:
	match era:
		2:
			return {
				"era_id": 2,
				"era_name": "Era II · Cortina & Átomo",
				"era_short": "CORTINA & ÁTOMO",
				"era_years": "1950–1989",
				"glyph": "▪",
				"corner_radius": 16,
				"base": Color("#0E1214"),
				"surface": Color("#161C20"),
				"elevated": Color("#202930"),
				"accent": Color("#E08238"),
				"accent_lip": Color("#9E561E"),
				"accent_secondary": Color("#4AA8AD"),
				"text_primary": Color("#E8EEF0"),
				"text_secondary": Color("#9BAAB3"),
				"ok": Color("#52AD8F"),
				"warn": Color("#E2A83B"),
				"danger": Color("#D85B52"),
				"light_color": Color("#C2DFE3"),
				"ocean_color": Color("#0E151B"),
				"grid_color": Color("#21343D")
			}
		3:
			return {
				"era_id": 3,
				"era_name": "Era III · Malha & Órbita",
				"era_short": "MALHA & ÓRBITA",
				"era_years": "1990–2040+",
				"glyph": "┼",
				"corner_radius": 16,
				"base": Color("#090C11"),
				"surface": Color("#121824"),
				"elevated": Color("#1B2436"),
				"accent": Color("#3CCEE8"),
				"accent_lip": Color("#1D8AA1"),
				"accent_secondary": Color("#7B89F4"),
				"text_primary": Color("#F0F6FA"),
				"text_secondary": Color("#9AB0CC"),
				"ok": Color("#38C995"),
				"warn": Color("#F0B941"),
				"danger": Color("#E86464"),
				"light_color": Color("#B8F2FF"),
				"ocean_color": Color("#0A101C"),
				"grid_color": Color("#1D2E47")
			}
		_:
			return {
				"era_id": 1,
				"era_name": "Era I · Aço & Pólvora",
				"era_short": "AÇO & PÓLVORA",
				"era_years": "1938–1949",
				"glyph": "◆",
				"corner_radius": 16,
				"base": Color("#101214"),
				"surface": Color("#191C21"),
				"elevated": Color("#232830"),
				"accent": Color("#C9A24D"),
				"accent_lip": Color("#8F6F2D"),
				"accent_secondary": Color("#5B9EA6"),
				"text_primary": Color("#F2EDE2"),
				"text_secondary": Color("#B2ACA0"),
				"ok": Color("#6CA37C"),
				"warn": Color("#D49446"),
				"danger": Color("#D95B5B"),
				"light_color": Color("#FFE6BD"),
				"ocean_color": Color("#111720"),
				"grid_color": Color("#242B33")
			}


static func get_viewport_height_for(node: Node) -> float:
	if node != null:
		var vp: Viewport = node.get_viewport()
		if vp != null:
			var r: Rect2 = vp.get_visible_rect()
			if r.size.y > 100.0:
				return r.size.y
	return 1920.0


static func get_safe_area_top_inset(viewport_height: float) -> float:
	if DisplayServer.get_name() == "headless":
		return 0.0
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	if screen_size.y <= 0:
		return 0.0
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var top_px: float = maxf(0.0, float(safe_rect.position.y))
	if top_px <= 0.0:
		return 0.0
	var scale_y: float = viewport_height / float(screen_size.y)
	return clampf(top_px * scale_y, 0.0, 128.0)


static func get_safe_area_bottom_inset(viewport_height: float) -> float:
	if DisplayServer.get_name() == "headless":
		return 0.0
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	if screen_size.y <= 0:
		return 0.0
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var safe_end_y: float = float(safe_rect.position.y + safe_rect.size.y)
	var bot_px: float = maxf(0.0, float(screen_size.y) - safe_end_y)
	if bot_px <= 0.0:
		return 0.0
	var scale_y: float = viewport_height / float(screen_size.y)
	return clampf(bot_px * scale_y, 0.0, 96.0)


static func get_font_regular() -> Font:
	if ResourceLoader.exists(FONT_REGULAR_PATH):
		return load(FONT_REGULAR_PATH) as Font
	return null


static func get_font_bold() -> Font:
	if ResourceLoader.exists(FONT_BOLD_PATH):
		return load(FONT_BOLD_PATH) as Font
	return get_font_regular()


static func get_font_display(era: int = 1) -> Font:
	var target_era: int = clampi(era, 1, 3)
	if _cached_display_fonts.has(target_era):
		return _cached_display_fonts[target_era] as Font

	var fpath: String = FONT_DISPLAY_ERA3_PATH if target_era == 3 else FONT_DISPLAY_ERA12_PATH
	var base_f: Font = null
	if ResourceLoader.exists(fpath):
		base_f = load(fpath) as Font
	if base_f == null:
		base_f = get_font_bold()
	if base_f == null:
		return null

	var fv: FontVariation = FontVariation.new()
	fv.base_font = base_f
	fv.spacing_glyph = 1
	_cached_display_fonts[target_era] = fv
	return fv


static func get_font_mono() -> Font:
	if _cached_mono_font != null:
		return _cached_mono_font
	if ResourceLoader.exists(FONT_MONO_PATH):
		var mf: Font = load(FONT_MONO_PATH) as Font
		if mf != null:
			_cached_mono_font = mf
			return _cached_mono_font
	var bold_base: Font = get_font_bold()
	if bold_base != null:
		var fv: FontVariation = FontVariation.new()
		fv.base_font = bold_base
		fv.opentype_features = {"tnum": 1}
		_cached_mono_font = fv
	return _cached_mono_font


## Superfície Moderna Arredondada (14–18px, borda translúcida uniforme de 1px + sombra real — ZERO vazamento em L)
static func make_tactical_plate(
	era: int = 1,
	elevated: bool = false,
	pad: int = 22,
	accent_tint: Color = Color(0, 0, 0, 0),
	radius: int = 16,
	alpha: float = 1.0
) -> StyleBoxFlat:
	var target_era: int = clampi(era, 1, 3)
	var pal: Dictionary = get_era_palette(target_era)
	var base_surf: Color = (pal["elevated"] if elevated else pal["surface"]) as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(base_surf.r, base_surf.g, base_surf.b, alpha)
	if accent_tint.a > 0.01:
		sb.border_color = Color(accent_tint.r, accent_tint.g, accent_tint.b, 0.38)
	else:
		sb.border_color = Color(1.0, 1.0, 1.0, 0.09)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


## Vidro Translúcido Escuro para HUD, Gaveta do Mapa, Modais e BottomNav Flutuantes
static func make_floating_glass(
	era: int = 1,
	radius: int = 18,
	pad_h: int = 20,
	pad_v: int = 16,
	alpha: float = 0.90,
	accent_tint: Color = Color(0, 0, 0, 0)
) -> StyleBoxFlat:
	var pal: Dictionary = get_era_palette(clampi(era, 1, 3))
	var surf: Color = pal["surface"] as Color
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(surf.r, surf.g, surf.b, alpha)
	sb.border_color = Color(accent_tint.r, accent_tint.g, accent_tint.b, 0.32) if accent_tint.a > 0.01 else Color(1.0, 1.0, 1.0, 0.11)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.46)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0.0, 5.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


## Botão Primário Contemporâneo (Arredondado 16px + luz interna sutil + sombra projetada real)
static func make_primary_button(
	era: int = 1,
	fill_override: Color = Color(0, 0, 0, 0),
	pressed_state: bool = false,
	pad_h: int = 24,
	pad_v: int = 16,
	radius: int = 16
) -> StyleBoxFlat:
	var pal: Dictionary = get_era_palette(clampi(era, 1, 3))
	var fill_col: Color = fill_override if fill_override.a > 0.01 else (pal["accent"] as Color)
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = fill_col.darkened(0.08) if pressed_state else fill_col
	s.border_color = fill_col.lightened(0.26)
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	s.shadow_size = 4 if pressed_state else 10
	s.shadow_offset = Vector2(0.0, 1.0 if pressed_state else 4.0)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


## Botão Secundário Contemporâneo (Superfície elevada arredondada 14px + borda uniforme sutil, ZERO vazamento L)
static func make_secondary_button(
	era: int = 1,
	tint_color: Color = Color(0, 0, 0, 0),
	hovered: bool = false,
	pad_h: int = 20,
	pad_v: int = 14,
	radius: int = 14
) -> StyleBoxFlat:
	var pal: Dictionary = get_era_palette(clampi(era, 1, 3))
	var bg_col: Color = (pal["elevated"] as Color).lightened(0.07) if hovered else (pal["elevated"] as Color)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	if tint_color.a > 0.01 and tint_color != BORDER_DIM and tint_color != BORDER_TECH:
		sb.border_color = Color(tint_color.r, tint_color.g, tint_color.b, 0.42 if hovered else 0.30)
	else:
		sb.border_color = Color(1.0, 1.0, 1.0, 0.16 if hovered else 0.10)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


## Botão Terciário / Ícone de Cabeçalho Limpo (Sem caixa quadrada pesada!)
static func make_tertiary_button(hovered: bool = false, pad_h: int = 14, pad_v: int = 10, radius: int = 14) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, 0.10 if hovered else 0.04)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


static func make_era_insignia_frame(era: int = 1, tint: Color = ACCENT_PRIMARY, pad: int = 12) -> StyleBoxFlat:
	var _e: int = clampi(era, 1, 3)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(tint.r * 0.16 + 0.08, tint.g * 0.16 + 0.09, tint.b * 0.16 + 0.11, 0.94)
	sb.border_color = Color(tint.r, tint.g, tint.b, 0.38)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func make_era3_selected_reticle(accent: Color, bg_col: Color, pad: int = 16) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col.lightened(0.08)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	sb.shadow_size = 10
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func create_subtle_grain_overlay() -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.name = "SubtleGrainOverlay"
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.stretch_mode = TextureRect.STRETCH_TILE
	if ResourceLoader.exists(GRAIN_SUBTLE_PATH):
		tr.texture = load(GRAIN_SUBTLE_PATH) as Texture2D
	return tr


static func make_panel(
	bg_color: Color = BG_SURFACE,
	border_color: Color = BORDER_DIM,
	radius: int = 16,
	border_width: int = 1,
	pad: int = 20
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(maxi(radius, 12))
	if border_width <= 0:
		sb.set_border_width_all(0)
	else:
		sb.border_color = Color(border_color.r, border_color.g, border_color.b, minf(border_color.a, 0.35))
		sb.set_border_width_all(1)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func make_chip(
	accent_color: Color,
	bg_alpha: float = 0.16
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(accent_color.r, accent_color.g, accent_color.b, bg_alpha)
	sb.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.34)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.anti_aliasing = true
	return sb


static func make_button(
	bg_color: Color = BG_ELEVATED,
	border_color: Color = BORDER_TECH,
	radius: int = 14
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = Color(border_color.r, border_color.g, border_color.b, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(maxi(radius, 12))
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.anti_aliasing = true
	return sb


static func build_theme(accent: Color = ACCENT_PRIMARY, era: int = 1) -> Theme:
	var pal: Dictionary = get_era_palette(era)
	var eff_accent: Color = accent if era == 1 else (pal["accent"] as Color)
	return UIThemeScript.build(
		eff_accent,
		get_font_regular(),
		pal["base"] as Color,
		pal["surface"] as Color,
		pal["elevated"] as Color,
		pal["text_primary"] as Color,
		pal["text_secondary"] as Color
	)
