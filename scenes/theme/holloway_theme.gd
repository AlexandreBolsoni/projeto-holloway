class_name HollowayTheme
extends RefCounted

const UIThemeScript = preload("res://scenes/theme/holloway_ui_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const LiquidGlassShader = preload("res://scenes/ui/shaders/liquid_glass.gdshader")
const LiquidGlassLiteShader = preload("res://scenes/ui/shaders/liquid_glass_lite.gdshader")

const FONT_REGULAR_PATH: String = "res://assets/fonts/Inter-Regular.otf"
const FONT_BOLD_PATH: String = "res://assets/fonts/Inter-Bold.otf"
const FONT_DISPLAY_ERA12_PATH: String = "res://assets/fonts/BarlowCondensed-Bold.ttf"
const FONT_DISPLAY_ERA3_PATH: String = "res://assets/fonts/Rajdhani-Bold.ttf"
const FONT_MONO_PATH: String = "res://assets/fonts/JetBrainsMono-SemiBold.ttf"
const GRAIN_SUBTLE_PATH: String = "res://assets/ui/grain_subtle.png"

# Calibrated 1080w Mobile Typography & Touch Dimensions (Fontes Ampliadas — Zero micro-fontes!)
const FONT_HERO: int = 82
const FONT_H1: int = 50
const FONT_H2: int = 38
const FONT_VALUE: int = 44
const FONT_BODY: int = 31
const FONT_CAPTION: int = 26
const BTN_PRIMARY_H: int = 132
const BTN_SECONDARY_H: int = 120

# Base Palette Tokens (Liquid Glass Sem Bordas)
const BG_OCEAN: Color = UIThemeScript.BASE
const BG_SURFACE: Color = UIThemeScript.SURFACE
const BG_ELEVATED: Color = UIThemeScript.ELEVATED
const BG_ELEVATED_HOVER: Color = UIThemeScript.ELEVATED_HOVER
const BG_ELEVATED_PRESSED: Color = UIThemeScript.ELEVATED_PRESSED
const BORDER_TECH: Color = UIThemeScript.BORDER
const BORDER_DIM: Color = UIThemeScript.BORDER_DIM

const TEXT_PRIMARY: Color = UIThemeScript.TEXT_PRIMARY
const TEXT_SECONDARY: Color = UIThemeScript.TEXT_SECONDARY
const TEXT_MUTED: Color = UIThemeScript.TEXT_MUTED
const TEXT_DISABLED: Color = UIThemeScript.TEXT_DISABLED

const ACCENT_PRIMARY: Color = UIThemeScript.ACCENT
const ACCENT_LIP: Color = UIThemeScript.ACCENT_LIP
const ACCENT_HOVER: Color = Color("#E4C578")
const ACCENT_SCIENCE: Color = UIThemeScript.SCIENCE

const STATUS_OK: Color = UIThemeScript.OK
const STATUS_WARN: Color = UIThemeScript.WARN
const STATUS_DANGER: Color = UIThemeScript.DANGER
const STATUS_INTEL: Color = UIThemeScript.INTEL
const DANGER_FILL: Color = UIThemeScript.DANGER_FILL

# Geopolitical Bloc Colors (Paleta distinta e unificada: Eixo ≠ Oriental/Comintern, zero confusão!)
const BLOC_ALLIES: Color = Color("#3B82C4")
const BLOC_AXIS: Color = Color("#C84B31")
const BLOC_COMINTERN: Color = Color("#8E3B8E")
const BLOC_SOVEREIGN: Color = Color("#2BAE84")
const BLOC_PACIFIC: Color = Color("#D9822B")
const BLOC_NON_ALIGNED: Color = Color("#5E736A")
const PLAYER_HALO: Color = UIThemeScript.ACCENT

static var _cached_display_fonts: Dictionary = {}
static var _cached_mono_font: Font = null
static var _cached_clean_bold_font: Font = null
static var _cached_glass_materials: Dictionary = {}
static var _active_glass_quality: int = 1
static var _active_glass_blur_radius: float = 1.6
static var _active_glass_zero_copy: bool = false
static var _grain_enabled: bool = true


static func set_liquid_glass_quality(quality_level: int, blur_radius: float = 1.6, zero_copy: bool = false) -> void:
	_active_glass_quality = clampi(quality_level, 0, 2)
	_active_glass_blur_radius = clampf(blur_radius, 0.0, 4.0)
	_active_glass_zero_copy = zero_copy
	var target_shader: Shader = LiquidGlassLiteShader if _active_glass_zero_copy else LiquidGlassShader
	for mat_var: Variant in _cached_glass_materials.values():
		if mat_var is ShaderMaterial:
			var sm: ShaderMaterial = mat_var as ShaderMaterial
			if sm.shader != target_shader:
				sm.shader = target_shader
			sm.set_shader_parameter("quality_level", _active_glass_quality)
			sm.set_shader_parameter("blur_radius", _active_glass_blur_radius)


static func is_liquid_glass_zero_copy() -> bool:
	return _active_glass_zero_copy


static func set_grain_enabled(enabled: bool, tree: SceneTree = null) -> void:
	_grain_enabled = enabled
	if tree != null:
		for n: Node in tree.get_nodes_in_group("holloway_grain_overlay"):
			if n is CanvasItem:
				(n as CanvasItem).visible = enabled


static func clear_caches() -> void:
	_cached_display_fonts.clear()
	_cached_mono_font = null
	_cached_clean_bold_font = null
	_cached_glass_materials.clear()


static func get_font_clean_bold() -> Font:
	if _cached_clean_bold_font == null:
		_cached_clean_bold_font = ResourceCacheScript.get_font(FONT_BOLD_PATH)
	return _cached_clean_bold_font


static func get_liquid_glass_material(era: int = 1, variant: String = "chrome") -> ShaderMaterial:
	var target_era: int = clampi(era, 1, 3)
	var key: String = "%d_%s" % [target_era, variant]
	if _cached_glass_materials.has(key):
		return _cached_glass_materials[key] as ShaderMaterial

	var pal: Dictionary = get_era_palette(target_era)
	var surf: Color = pal["surface"] as Color
	var acc: Color = pal["accent"] as Color
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = LiquidGlassLiteShader if _active_glass_zero_copy else LiquidGlassShader
	sm.set_shader_parameter("quality_level", _active_glass_quality)
	sm.set_shader_parameter("blur_radius", _active_glass_blur_radius)

	if variant == "crystal":
		sm.set_shader_parameter("tint_color", Color(surf.r * 0.90 + 0.05, surf.g * 0.95 + 0.06, surf.b * 1.08 + 0.09, 0.56))
		sm.set_shader_parameter("sheen_color", Color(acc.r * 0.28 + 0.72, acc.g * 0.28 + 0.72, acc.b * 0.28 + 0.72, 0.26))
		sm.set_shader_parameter("refraction_strength", 0.0075)
		sm.set_shader_parameter("frost_mix", 0.56)
	elif variant == "pill":
		sm.set_shader_parameter("tint_color", Color(surf.r, surf.g, surf.b, 0.68))
		sm.set_shader_parameter("sheen_color", Color(acc.r * 0.4 + 0.6, acc.g * 0.4 + 0.6, acc.b * 0.4 + 0.6, 0.18))
		sm.set_shader_parameter("refraction_strength", 0.0060)
		sm.set_shader_parameter("frost_mix", 0.66)
	elif variant == "modal":
		sm.set_shader_parameter("tint_color", Color(surf.r, surf.g, surf.b, 0.86))
		sm.set_shader_parameter("sheen_color", Color(acc.r * 0.35 + 0.65, acc.g * 0.35 + 0.65, acc.b * 0.35 + 0.65, 0.15))
		sm.set_shader_parameter("refraction_strength", 0.0040)
		sm.set_shader_parameter("frost_mix", 0.82)
	elif variant == "backdrop":
		var base_c: Color = pal["base"] as Color
		sm.set_shader_parameter("tint_color", Color(base_c.r, base_c.g, base_c.b, 0.78))
		sm.set_shader_parameter("sheen_color", Color(acc.r * 0.25 + 0.75, acc.g * 0.25 + 0.75, acc.b * 0.25 + 0.75, 0.08))
		sm.set_shader_parameter("refraction_strength", 0.0025)
		sm.set_shader_parameter("frost_mix", 0.76)
	else:
		# "chrome": TopHud, BottomNav, MapTab floating drawer
		sm.set_shader_parameter("tint_color", Color(surf.r, surf.g, surf.b, 0.76))
		sm.set_shader_parameter("sheen_color", Color(acc.r * 0.35 + 0.65, acc.g * 0.35 + 0.65, acc.b * 0.35 + 0.65, 0.16))
		sm.set_shader_parameter("refraction_strength", 0.0050)
		sm.set_shader_parameter("frost_mix", 0.72)

	_cached_glass_materials[key] = sm
	return sm


static func apply_liquid_glass(target: CanvasItem, era: int = 1, variant: String = "chrome") -> void:
	if target == null:
		return
	target.material = get_liquid_glass_material(era, variant)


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
				"corner_radius": 18,
				"base": Color("#0E1214"),
				"surface": Color("#161D22"),
				"elevated": Color("#212B33"),
				"accent": Color("#E08238"),
				"accent_lip": Color("#9E561E"),
				"accent_secondary": Color("#4AA8AD"),
				"text_primary": Color("#EEF3F5"),
				"text_secondary": Color("#A8B7C0"),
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
				"corner_radius": 18,
				"base": Color("#090C11"),
				"surface": Color("#131A27"),
				"elevated": Color("#1D283C"),
				"accent": Color("#3CCEE8"),
				"accent_lip": Color("#1D8AA1"),
				"accent_secondary": Color("#7B89F4"),
				"text_primary": Color("#F3F8FC"),
				"text_secondary": Color("#A5BBD6"),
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
				"corner_radius": 18,
				"base": Color("#101214"),
				"surface": Color("#191D23"),
				"elevated": Color("#242A34"),
				"accent": Color("#C9A24D"),
				"accent_lip": Color("#8F6F2D"),
				"accent_secondary": Color("#5B9EA6"),
				"text_primary": Color("#F5F1E8"),
				"text_secondary": Color("#BDB7AB"),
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
	return ResourceCacheScript.get_font(FONT_REGULAR_PATH)


static func get_font_bold() -> Font:
	var bf: Font = ResourceCacheScript.get_font(FONT_BOLD_PATH)
	return bf if bf != null else get_font_regular()


static func get_font_display(era: int = 1) -> Font:
	var target_era: int = clampi(era, 1, 3)
	if _cached_display_fonts.has(target_era):
		return _cached_display_fonts[target_era] as Font

	var fpath: String = FONT_DISPLAY_ERA3_PATH if target_era == 3 else FONT_DISPLAY_ERA12_PATH
	var base_f: Font = ResourceCacheScript.get_font(fpath)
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
	var mf: Font = ResourceCacheScript.get_font(FONT_MONO_PATH)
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


## Superfície Liquid Glass Sem Bordas (elevação limpa + tint sutil + sombra macia — ZERO borda rígida)
static func make_tactical_plate(
	era: int = 1,
	elevated: bool = false,
	pad: int = 24,
	accent_tint: Color = Color(0, 0, 0, 0),
	radius: int = 18,
	alpha: float = 0.86
) -> StyleBoxFlat:
	var target_era: int = clampi(era, 1, 3)
	var pal: Dictionary = get_era_palette(target_era)
	var base_surf: Color = (pal["elevated"] if elevated else pal["surface"]) as Color
	if accent_tint.a > 0.01:
		base_surf = base_surf.lerp(accent_tint, 0.14)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(base_surf.r, base_surf.g, base_surf.b, alpha)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(maxi(radius, 14))
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


## Vidro Translúcido Liquid Glass para HUD, Gaveta do Mapa, Modais e BottomNav Flutuantes (ZERO borda rígida)
static func make_floating_glass(
	era: int = 1,
	radius: int = 20,
	pad_h: int = 22,
	pad_v: int = 18,
	alpha: float = 0.84,
	accent_tint: Color = Color(0, 0, 0, 0)
) -> StyleBoxFlat:
	var pal: Dictionary = get_era_palette(clampi(era, 1, 3))
	var surf: Color = pal["surface"] as Color
	if accent_tint.a > 0.01:
		surf = surf.lerp(accent_tint, 0.11)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(surf.r, surf.g, surf.b, alpha)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0.0, 5.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


## Botão Primário Contemporâneo Sem Bordas (Arredondado 16px + preenchimento vibrante + sombra real)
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
	s.set_border_width_all(0)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	s.shadow_size = 4 if pressed_state else 10
	s.shadow_offset = Vector2(0.0, 1.0 if pressed_state else 4.0)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


## Botão Secundário Liquid Glass Sem Bordas (Tint sutil na superfície elevada em vez de moldura rígida)
static func make_secondary_button(
	era: int = 1,
	tint_color: Color = Color(0, 0, 0, 0),
	hovered: bool = false,
	pad_h: int = 22,
	pad_v: int = 14,
	radius: int = 16
) -> StyleBoxFlat:
	var pal: Dictionary = get_era_palette(clampi(era, 1, 3))
	var bg_col: Color = (pal["elevated"] as Color).lightened(0.07) if hovered else (pal["elevated"] as Color)
	if tint_color.a > 0.01 and tint_color != BORDER_DIM and tint_color != BORDER_TECH:
		bg_col = bg_col.lerp(tint_color, 0.22 if hovered else 0.14)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(bg_col.r, bg_col.g, bg_col.b, 0.90)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


## Botão Terciário / Ícone de Cabeçalho Limpo (Totalmente sem borda)
static func make_tertiary_button(hovered: bool = false, pad_h: int = 14, pad_v: int = 10, radius: int = 14) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 1.0, 1.0, 0.12 if hovered else 0.05)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


static func make_era_insignia_frame(_era: int = 1, tint: Color = ACCENT_PRIMARY, pad: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(tint.r * 0.22 + 0.08, tint.g * 0.22 + 0.09, tint.b * 0.22 + 0.11, 0.92)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func make_era3_selected_reticle(accent: Color, bg_col: Color, pad: int = 18) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col.lerp(accent, 0.24)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.26)
	sb.shadow_size = 12
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func create_subtle_grain_overlay() -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.name = "SubtleGrainOverlay"
	tr.add_to_group("holloway_grain_overlay")
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.visible = _grain_enabled
	var tex: Texture2D = ResourceCacheScript.get_texture(GRAIN_SUBTLE_PATH)
	if tex != null:
		tr.texture = tex
	return tr


static func make_panel(
	bg_color: Color = BG_SURFACE,
	_border_color: Color = BORDER_DIM,
	radius: int = 16,
	_border_width: int = 0,
	pad: int = 22
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(maxi(radius, 14))
	sb.set_border_width_all(0)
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
	bg_alpha: float = 0.22
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(accent_color.r, accent_color.g, accent_color.b, bg_alpha)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	sb.anti_aliasing = true
	return sb


static func make_button(
	bg_color: Color = BG_ELEVATED,
	_border_color: Color = BORDER_TECH,
	radius: int = 16
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(maxi(radius, 14))
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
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
