class_name TitleScreenView
extends Control
## Menu Inicial Vertical Crystal Glass v1.1.1 (Retrato 9:16–20:9):
## - Estética Apple Liquid / Crystal Glass (shader Kawase blur + refração ótica + bordas especulares translúcidas)
##   flutuando sobre o mapa-múndi animado e o Teatro Estratégico Continental 100% em terra firme.
## - Lista estritamente vertical (um bloco acima do outro, nunca lado a lado), elevada na tela retrato:
##   1) Cabeçalho militar translúcido em vidro ("ALTO COMANDO DE ESTADO" + "PROJETO HOLLOWAY" + barra 3 Eras).
##   2) Cartão Crystal Glass MODO LIVRE (Dossiê salvo + NOVO MODO LIVRE + CONTINUAR MODO LIVRE empilhados).
##   3) Espaço de respiro revelando o teatro de guerra vivo ao fundo.
##   4) Cartão Crystal Glass MODO CARREIRA (Dossiê salvo + NOVA CARREIRA + CONTINUAR MODO CARREIRA empilhados).
##   5) Dock Crystal Glass inferior (DESAFIO SEMANAL | SALA DE LEGADO + CONFIGURAÇÕES) + rodapé v1.1.1.

signal continue_career_requested()
signal new_career_requested()
signal free_mode_requested()
signal continue_free_mode_requested()
signal weekly_challenge_requested()
signal legacy_hall_requested()
signal settings_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")

const APP_VERSION_LABEL: String = "v1.1.1"
const DEVELOPER_CREDITS: String = "Desenvolvido por Alexandre Hackbardt Bolsoni"

const VIGNETTE_PATH: String = "res://assets/ui/map_vignette.png"
const MAP_BG_PATH: String = "res://assets/map/world_base.png"
const MAP_BORDERS_PATH: String = "res://assets/map/world_borders.png"
const OCEAN_MASK_PATH: String = "res://assets/map/free_mode_ocean_mask.bin"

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

const ERA_ROMAN_SHORT: Dictionary = {
	1: "ERA I",
	2: "ERA II",
	3: "ERA III"
}

const MASK_W: int = 256
const MASK_H: int = 128
const MAP_CANVAS_SIZE: Vector2 = Vector2(4800.0, 2400.0)
const MAX_ACTIVE_STRIKES: int = 8

static var _ocean_mask_bytes: PackedByteArray = PackedByteArray()
static var _interior_land_uvs: PackedVector2Array = PackedVector2Array()

var _safe_margin: MarginContainer
var _map_tex_a: TextureRect
var _map_borders_a: TextureRect
var _war_theater_canvas: WarTheaterCanvas
var _pan_offset: float = 180.0
var _low_power_mode: bool = false

var _strikes: Array[Dictionary] = []
var _spawn_cooldown: float = 0.35
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _continue_btn: Button
var _new_career_btn: Button
var _free_mode_btn: Button
var _continue_free_mode_btn: Button
var _weekly_btn: Button
var _legacy_btn: Button
var _settings_btn: Button

var _career_info_bar: PanelContainer
var _career_flag_rect: TextureRect
var _career_country_lbl: Label
var _career_era_date_lbl: Label

var _free_info_bar: PanelContainer
var _free_flag_rect: TextureRect
var _free_country_lbl: Label
var _free_era_date_lbl: Label

var _audio_mgr: RefCounted


class WarTheaterCanvas extends Control:
	var owner_view: TitleScreenView

	func _draw() -> void:
		if owner_view != null:
			owner_view._draw_war_theater(self)


static func _ensure_land_mask_loaded() -> void:
	if not _ocean_mask_bytes.is_empty() and not _interior_land_uvs.is_empty():
		return
	if not FileAccess.file_exists(OCEAN_MASK_PATH):
		return
	_ocean_mask_bytes = FileAccess.get_file_as_bytes(OCEAN_MASK_PATH)
	if _ocean_mask_bytes.size() != MASK_W * MASK_H:
		_ocean_mask_bytes = PackedByteArray()
		return

	var pts: PackedVector2Array = PackedVector2Array()
	for gy: int in range(20, 99):
		for gx: int in range(4, MASK_W - 4):
			if _ocean_mask_bytes[gy * MASK_W + gx] == 0:
				continue
			var all_neighbors_land: bool = true
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					if _ocean_mask_bytes[(gy + dy) * MASK_W + (gx + dx)] == 0:
						all_neighbors_land = false
						break
				if not all_neighbors_land:
					break
			if all_neighbors_land:
				pts.append(Vector2((float(gx) + 0.5) / float(MASK_W), (float(gy) + 0.5) / float(MASK_H)))
	_interior_land_uvs = pts


static func is_uv_strictly_land(uv: Vector2) -> bool:
	_ensure_land_mask_loaded()
	if _ocean_mask_bytes.size() != MASK_W * MASK_H:
		return false
	if uv.x < 0.0 or uv.x >= 1.0 or uv.y < 0.0 or uv.y >= 1.0:
		return false
	var gx: int = clampi(int(floorf(uv.x * float(MASK_W))), 0, MASK_W - 1)
	var gy: int = clampi(int(floorf(uv.y * float(MASK_H))), 0, MASK_H - 1)
	return _ocean_mask_bytes[gy * MASK_W + gx] != 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_ensure_land_mask_loaded()
	_rng.seed = 19382026

	var pal1: Dictionary = HollowayThemeScript.get_era_palette(1)
	var pal2: Dictionary = HollowayThemeScript.get_era_palette(2)
	var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var bold_f: Font = HollowayThemeScript.get_font_bold()
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	# 1. Fundo Cartográfico Luminoso + Teatro de Guerra Continental (brilha por trás do Crystal Glass!)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("#070B13")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var map_pan_holder: Control = Control.new()
	map_pan_holder.name = "MapPanHolder"
	map_pan_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_pan_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_pan_holder)

	_map_tex_a = TextureRect.new()
	_map_tex_a.name = "WorldMapBaseRect"
	_map_tex_a.position = Vector2(-1320.0, -210.0)
	_map_tex_a.size = MAP_CANVAS_SIZE
	_map_tex_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex_a.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex_a.modulate = Color(0.88, 0.93, 1.0, 0.84)
	_map_tex_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MAP_BG_PATH):
		_map_tex_a.texture = load(MAP_BG_PATH) as Texture2D
	map_pan_holder.add_child(_map_tex_a)

	_map_borders_a = TextureRect.new()
	_map_borders_a.name = "WorldMapBordersRect"
	_map_borders_a.position = _map_tex_a.position
	_map_borders_a.size = MAP_CANVAS_SIZE
	_map_borders_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_borders_a.stretch_mode = TextureRect.STRETCH_SCALE
	_map_borders_a.modulate = Color(0.95, 0.82, 0.56, 0.56)
	_map_borders_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MAP_BORDERS_PATH):
		_map_borders_a.texture = load(MAP_BORDERS_PATH) as Texture2D
	map_pan_holder.add_child(_map_borders_a)

	_war_theater_canvas = WarTheaterCanvas.new()
	_war_theater_canvas.name = "WarTheaterCanvas"
	_war_theater_canvas.owner_view = self
	_war_theater_canvas.position = _map_tex_a.position
	_war_theater_canvas.size = MAP_CANVAS_SIZE
	_war_theater_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_pan_holder.add_child(_war_theater_canvas)

	var vig: TextureRect = TextureRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.modulate = Color(1.0, 1.0, 1.0, 0.62)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(VIGNETTE_PATH):
		vig.texture = load(VIGNETTE_PATH) as Texture2D
	add_child(vig)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	# 2. Container Vertical Seguro (9:16 até 20:9)
	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 36)
	_safe_margin.add_theme_constant_override("margin_right", 36)
	_safe_margin.add_theme_constant_override("margin_top", 26)
	_safe_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(_safe_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 0)
	_safe_margin.add_child(root_vbox)

	# =========================================================================
	# 3. CABEÇALHO MONUMENTAL EM CRYSTAL GLASS TRANSLÚCIDO
	# =========================================================================
	var hero_shell: Dictionary = _make_crystal_glass_card("TitleHeroPlate", 1, pal1["accent"] as Color, 28, 22, 14)
	var hero_plate: PanelContainer = hero_shell["outer"] as PanelContainer
	var hero_inner: PanelContainer = hero_shell["inner"] as PanelContainer
	root_vbox.add_child(hero_plate)

	var hero_vbox: VBoxContainer = VBoxContainer.new()
	hero_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vbox.add_theme_constant_override("separation", 5)
	hero_inner.add_child(hero_vbox)

	var kicker_lbl: Label = Label.new()
	kicker_lbl.name = "TitleKickerLabel"
	kicker_lbl.text = "◆  ALTO COMANDO DE ESTADO  ◆"
	kicker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker_lbl.add_theme_font_size_override("font_size", 22)
	kicker_lbl.add_theme_color_override("font_color", pal1["accent"] as Color)
	if mono_f != null:
		kicker_lbl.add_theme_font_override("font", mono_f)
	hero_vbox.add_child(kicker_lbl)

	var title_lbl: Label = Label.new()
	title_lbl.name = "TitleMainLabel"
	title_lbl.text = "PROJETO HOLLOWAY"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 76)
	title_lbl.add_theme_color_override("font_color", Color("#FAFBFD"))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.72))
	title_lbl.add_theme_constant_override("outline_size", 5)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.85, 0.68, 0.30, 0.34))
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	hero_vbox.add_child(title_lbl)

	var tagline_lbl: Label = Label.new()
	tagline_lbl.name = "TitleTaglineLabel"
	tagline_lbl.text = "ESTRATÉGIA GEOPOLÍTICA, ECONOMIA NACIONAL & GUERRA MODULAR"
	tagline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline_lbl.add_theme_font_size_override("font_size", 22)
	tagline_lbl.add_theme_color_override("font_color", Color("#DCE6F5"))
	if disp_f != null:
		tagline_lbl.add_theme_font_override("font", disp_f)
	hero_vbox.add_child(tagline_lbl)

	var era_grad_bar: Control = GradientProgressBarScript.new().setup(
		100.0,
		100.0,
		[pal1["accent"] as Color, pal3["accent"] as Color],
		-1.0,
		9.0
	)
	hero_vbox.add_child(era_grad_bar)

	var eras_labels_row: HBoxContainer = HBoxContainer.new()
	eras_labels_row.add_theme_constant_override("separation", 10)
	hero_vbox.add_child(eras_labels_row)
	_add_era_label(eras_labels_row, "I · AÇO & PÓLVORA", pal1["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_LEFT)
	_add_era_label(eras_labels_row, "II · CORTINA & ÁTOMO", pal2["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_CENTER)
	_add_era_label(eras_labels_row, "III · MALHA & ÓRBITA", pal3["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_RIGHT)

	# Espaço superior calibrado: deixa o mapa vivo aparecer sem empurrar o menu para o rodapé!
	var upper_spacer: Control = Control.new()
	upper_spacer.name = "WarTheaterUpperSpacer"
	upper_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper_spacer.size_flags_stretch_ratio = 0.62
	upper_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(upper_spacer)

	# =========================================================================
	# 4. COLUNA CENTRAL VERTICAL CRYSTAL GLASS (LISTA ÚNICA UM EMBAIXO DO OUTRO)
	#    Largura elegante (~840 px centralizados) deixando o mapa brilhar nas bordas!
	# =========================================================================
	var vertical_menu_col: VBoxContainer = VBoxContainer.new()
	vertical_menu_col.name = "VerticalCrystalMenuColumn"
	vertical_menu_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vertical_menu_col.custom_minimum_size = Vector2(840.0, 0.0)
	vertical_menu_col.add_theme_constant_override("separation", 26)
	root_vbox.add_child(vertical_menu_col)

	# -------------------------------------------------------------------------
	# BLOCO 1 (TOPO DA LISTA): MODO LIVRE — Ciano Orbital Crystal Glass
	# -------------------------------------------------------------------------
	var free_shell: Dictionary = _make_crystal_glass_card("FreeModeDiv", 3, pal3["accent"] as Color, 28, 22, 18)
	var free_div: PanelContainer = free_shell["outer"] as PanelContainer
	var free_inner: PanelContainer = free_shell["inner"] as PanelContainer
	vertical_menu_col.add_child(free_div)

	var free_vbox: VBoxContainer = VBoxContainer.new()
	free_vbox.add_theme_constant_override("separation", 12)
	free_inner.add_child(free_vbox)

	free_vbox.add_child(_make_crystal_section_header("FreeModeSectionHeader", "globe", "MODO LIVRE", "40 NAÇÕES · SANDBOX", pal3["accent"] as Color, disp_f, mono_f))

	var free_bar_info: Dictionary = _make_crystal_dossier_bar("FreeModeSavedInfoBar", pal3["accent"] as Color, bold_f, mono_f)
	_free_info_bar = free_bar_info["panel"] as PanelContainer
	_free_flag_rect = free_bar_info["flag"] as TextureRect
	_free_country_lbl = free_bar_info["country_lbl"] as Label
	_free_era_date_lbl = free_bar_info["meta_lbl"] as Label
	free_vbox.add_child(_free_info_bar)

	var free_btns_col: VBoxContainer = VBoxContainer.new()
	free_btns_col.name = "FreeModeCommandRow"
	free_btns_col.add_theme_constant_override("separation", 12)
	free_vbox.add_child(free_btns_col)

	_free_mode_btn = Button.new()
	_free_mode_btn.name = "FreeModeButton"
	_free_mode_btn.text = "NOVO MODO LIVRE"
	_free_mode_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_free_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_mode_btn.custom_minimum_size = Vector2(0, 112)
	_free_mode_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		_free_mode_btn.add_theme_font_override("font", disp_f)
	_style_crystal_button(_free_mode_btn, Color(0.14, 0.50, 0.66, 0.72), pal3["accent"] as Color, Color("#F7FCFF"), 22)
	IconRegistryScript.apply_button_icon(_free_mode_btn, "globe", Color("#DDF7FF"), false, 32)
	_free_mode_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_free_mode_btn.pressed.connect(func() -> void: free_mode_requested.emit())
	free_btns_col.add_child(_free_mode_btn)

	_continue_free_mode_btn = Button.new()
	_continue_free_mode_btn.name = "ContinueFreeModeButton"
	_continue_free_mode_btn.text = "CONTINUAR MODO LIVRE"
	_continue_free_mode_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_free_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_free_mode_btn.custom_minimum_size = Vector2(0, 102)
	_continue_free_mode_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_continue_free_mode_btn.add_theme_font_override("font", disp_f)
	_continue_free_mode_btn.pressed.connect(func() -> void: continue_free_mode_requested.emit())
	free_btns_col.add_child(_continue_free_mode_btn)

	# -------------------------------------------------------------------------
	# BLOCO 2 (ABAIXO COM RESPIRO): MODO CARREIRA — Ouro Crystal Glass
	# -------------------------------------------------------------------------
	var career_shell: Dictionary = _make_crystal_glass_card("CareerModeDiv", 1, pal1["accent"] as Color, 28, 22, 18)
	var career_div: PanelContainer = career_shell["outer"] as PanelContainer
	var career_inner: PanelContainer = career_shell["inner"] as PanelContainer
	vertical_menu_col.add_child(career_div)

	var career_vbox: VBoxContainer = VBoxContainer.new()
	career_vbox.add_theme_constant_override("separation", 12)
	career_inner.add_child(career_vbox)

	career_vbox.add_child(_make_crystal_section_header("CareerSectionHeader", "offensive", "MODO CARREIRA", "3 ERAS · CAMPANHA", pal1["accent"] as Color, disp_f, mono_f))

	var career_bar_info: Dictionary = _make_crystal_dossier_bar("CareerSavedInfoBar", pal1["accent"] as Color, bold_f, mono_f)
	_career_info_bar = career_bar_info["panel"] as PanelContainer
	_career_flag_rect = career_bar_info["flag"] as TextureRect
	_career_country_lbl = career_bar_info["country_lbl"] as Label
	_career_era_date_lbl = career_bar_info["meta_lbl"] as Label
	career_vbox.add_child(_career_info_bar)

	var career_btns_col: VBoxContainer = VBoxContainer.new()
	career_btns_col.name = "CareerCommandRow"
	career_btns_col.add_theme_constant_override("separation", 12)
	career_vbox.add_child(career_btns_col)

	_new_career_btn = Button.new()
	_new_career_btn.name = "NewCareerButton"
	_new_career_btn.text = "NOVA CARREIRA"
	_new_career_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_new_career_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_career_btn.custom_minimum_size = Vector2(0, 126)
	_new_career_btn.add_theme_font_size_override("font_size", 30)
	if disp_f != null:
		_new_career_btn.add_theme_font_override("font", disp_f)
	_new_career_btn.pressed.connect(func() -> void: new_career_requested.emit())
	career_btns_col.add_child(_new_career_btn)

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueCareerButton"
	_continue_btn.text = "CONTINUAR MODO CARREIRA"
	_continue_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_btn.custom_minimum_size = Vector2(0, 104)
	_continue_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_continue_btn.add_theme_font_override("font", disp_f)
	_continue_btn.pressed.connect(func() -> void: continue_career_requested.emit())
	career_btns_col.add_child(_continue_btn)

	# -------------------------------------------------------------------------
	# BLOCO 3: DOCK INFERIOR CRYSTAL GLASS (DESAFIO SEMANAL | SALA DE LEGADO + CONFIGURAÇÕES)
	# -------------------------------------------------------------------------
	var dock_shell: Dictionary = _make_crystal_glass_card("UtilityGlassDock", 3, Color(0.86, 0.92, 1.0, 1.0), 26, 18, 16)
	var dock_outer: PanelContainer = dock_shell["outer"] as PanelContainer
	var dock_inner: PanelContainer = dock_shell["inner"] as PanelContainer
	vertical_menu_col.add_child(dock_outer)

	var dock_vbox: VBoxContainer = VBoxContainer.new()
	dock_vbox.add_theme_constant_override("separation", 12)
	dock_inner.add_child(dock_vbox)

	var modes_row: HBoxContainer = HBoxContainer.new()
	modes_row.name = "RetentionModesRow"
	modes_row.add_theme_constant_override("separation", 12)
	dock_vbox.add_child(modes_row)

	_weekly_btn = Button.new()
	_weekly_btn.name = "WeeklyChallengeButton"
	_weekly_btn.text = "DESAFIO SEMANAL"
	_weekly_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weekly_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weekly_btn.custom_minimum_size = Vector2(0, 92)
	_weekly_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		_weekly_btn.add_theme_font_override("font", disp_f)
	_style_crystal_button(_weekly_btn, Color(0.84, 0.92, 1.0, 0.11), pal1["accent_secondary"] as Color, Color("#F2F7FC"), 20)
	IconRegistryScript.apply_button_icon(_weekly_btn, "clock", pal1["accent_secondary"] as Color, false, 28)
	_weekly_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_weekly_btn.pressed.connect(func() -> void: weekly_challenge_requested.emit())
	modes_row.add_child(_weekly_btn)

	_legacy_btn = Button.new()
	_legacy_btn.name = "LegacyHallButton"
	_legacy_btn.text = "SALA DE LEGADO"
	_legacy_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legacy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legacy_btn.custom_minimum_size = Vector2(0, 92)
	_legacy_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		_legacy_btn.add_theme_font_override("font", disp_f)
	_style_crystal_button(_legacy_btn, Color(0.95, 0.88, 0.72, 0.11), pal1["accent"] as Color, Color("#FAF6EC"), 20)
	IconRegistryScript.apply_button_icon(_legacy_btn, "trophy", pal1["accent"] as Color, false, 28)
	_legacy_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_legacy_btn.pressed.connect(func() -> void: legacy_hall_requested.emit())
	modes_row.add_child(_legacy_btn)

	_settings_btn = Button.new()
	_settings_btn.name = "OpenSettingsButton"
	_settings_btn.text = "CONFIGURAÇÕES"
	_settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settings_btn.custom_minimum_size = Vector2(480, 80)
	_settings_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		_settings_btn.add_theme_font_override("font", disp_f)
	_style_crystal_button(_settings_btn, Color(0.88, 0.93, 1.0, 0.09), Color(0.82, 0.90, 1.0, 0.85), Color("#EEF4FC"), 20)
	IconRegistryScript.apply_button_icon(_settings_btn, "settings", pal1["accent"] as Color, false, 28)
	_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_settings_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	dock_vbox.add_child(_settings_btn)

	# Espaço inferior equilibrado mantendo o bloco vertical flutuando sobre o mapa
	var lower_spacer: Control = Control.new()
	lower_spacer.name = "WarTheaterLowerSpacer"
	lower_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lower_spacer.size_flags_stretch_ratio = 0.28
	lower_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(lower_spacer)

	# 5. Rodapé Enxuto Flutuante (Versão v1.1.1 + Créditos do Desenvolvedor)
	var footer_vbox: VBoxContainer = VBoxContainer.new()
	footer_vbox.name = "TitleCreditsFooter"
	footer_vbox.add_theme_constant_override("separation", 2)
	root_vbox.add_child(footer_vbox)

	var version_lbl: Label = Label.new()
	version_lbl.name = "VersionLabel"
	version_lbl.text = "VERSÃO %s" % APP_VERSION_LABEL
	version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_lbl.add_theme_font_size_override("font_size", 22)
	version_lbl.add_theme_color_override("font_color", pal1["accent"] as Color)
	if mono_f != null:
		version_lbl.add_theme_font_override("font", mono_f)
	footer_vbox.add_child(version_lbl)

	var credits_lbl: Label = Label.new()
	credits_lbl.name = "DeveloperCreditsLabel"
	credits_lbl.text = DEVELOPER_CREDITS
	credits_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_lbl.add_theme_font_size_override("font_size", 22)
	credits_lbl.add_theme_color_override("font_color", Color("#C5D0DF"))
	footer_vbox.add_child(credits_lbl)

	_apply_safe_area()
	resized.connect(_apply_safe_area)

	_sync_pan_positions()
	_preseed_war_theater()


func _make_crystal_glass_card(
	card_name: String,
	era_id: int,
	accent_col: Color,
	radius: int = 28,
	pad_h: int = 22,
	pad_v: int = 18
) -> Dictionary:
	# Camada externa: borda especular translúcida estilo iPhone Crystal Glass + sombra profunda suave
	var outer: PanelContainer = PanelContainer.new()
	outer.name = card_name
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rim_sb: StyleBoxFlat = StyleBoxFlat.new()
	rim_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	rim_sb.border_width_top = 2
	rim_sb.border_width_left = 1
	rim_sb.border_width_right = 1
	rim_sb.border_width_bottom = 1
	var rim_tint: Color = Color(1.0, 1.0, 1.0, 0.36).lerp(Color(accent_col.r, accent_col.g, accent_col.b, 0.54), 0.42)
	rim_sb.border_color = rim_tint
	rim_sb.set_corner_radius_all(radius)
	rim_sb.content_margin_left = 1
	rim_sb.content_margin_right = 1
	rim_sb.content_margin_top = 2
	rim_sb.content_margin_bottom = 1
	rim_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.44)
	rim_sb.shadow_size = 24
	rim_sb.shadow_offset = Vector2(0, 10)
	outer.add_theme_stylebox_override("panel", rim_sb)

	# Camada interna: shader real Liquid Glass ("crystal") com blur Kawase + refração ótica do mapa vivo!
	var inner: PanelContainer = PanelContainer.new()
	inner.name = card_name + "_GlassBody"
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body_sb: StyleBoxFlat = StyleBoxFlat.new()
	body_sb.bg_color = Color(0.11, 0.15, 0.22, 0.88)
	body_sb.set_corner_radius_all(maxi(radius - 1, 8))
	body_sb.content_margin_left = pad_h
	body_sb.content_margin_right = pad_h
	body_sb.content_margin_top = pad_v
	body_sb.content_margin_bottom = pad_v
	inner.add_theme_stylebox_override("panel", body_sb)
	HollowayThemeScript.apply_liquid_glass(inner, era_id, "crystal")
	outer.add_child(inner)

	return {"outer": outer, "inner": inner}


func _style_crystal_button(
	btn: Button,
	fill_col: Color,
	accent_col: Color,
	text_col: Color,
	radius: int = 22,
	is_disabled_ghost: bool = false
) -> void:
	if btn == null:
		return
	var sb_n: StyleBoxFlat = _make_crystal_btn_style(fill_col, accent_col, radius, false, false, is_disabled_ghost)
	var sb_h: StyleBoxFlat = _make_crystal_btn_style(fill_col.lightened(0.08), accent_col.lightened(0.12), radius, true, false, is_disabled_ghost)
	var sb_p: StyleBoxFlat = _make_crystal_btn_style(fill_col.darkened(0.06), accent_col, radius, false, true, is_disabled_ghost)
	var sb_d: StyleBoxFlat = _make_crystal_btn_style(Color(1.0, 1.0, 1.0, 0.045), Color(1.0, 1.0, 1.0, 0.18), radius, false, false, true)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.66, 0.72, 0.80, 0.56))


func _make_crystal_btn_style(
	fill_col: Color,
	accent_col: Color,
	radius: int,
	is_hover: bool,
	is_pressed: bool,
	is_ghost: bool
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = fill_col
	if is_hover and not is_ghost:
		sb.bg_color.a = clampf(fill_col.a + 0.08, 0.08, 0.96)
	sb.set_corner_radius_all(radius)
	sb.border_width_top = 2
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	if is_ghost:
		sb.border_color = Color(1.0, 1.0, 1.0, 0.12)
	else:
		var rim_c: Color = Color(1.0, 1.0, 1.0, 0.42).lerp(Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 0.48)
		sb.border_color = rim_c if not is_hover else rim_c.lightened(0.14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 12 if not is_pressed else 14
	sb.content_margin_bottom = 12 if not is_pressed else 10
	if not is_ghost:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
		sb.shadow_size = 10 if not is_pressed else 4
		sb.shadow_offset = Vector2(0, 4 if not is_pressed else 1)
	return sb


func _make_crystal_section_header(
	hdr_name: String,
	icon_id: String,
	title_txt: String,
	sub_txt: String,
	accent_col: Color,
	disp_f: Font,
	mono_f: Font
) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = hdr_name
	row.add_theme_constant_override("separation", 12)

	var icon_badge: PanelContainer = PanelContainer.new()
	icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bsb: StyleBoxFlat = StyleBoxFlat.new()
	bsb.bg_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.18)
	bsb.border_width_top = 1
	bsb.border_width_bottom = 1
	bsb.border_width_left = 1
	bsb.border_width_right = 1
	bsb.border_color = Color(1.0, 1.0, 1.0, 0.34).lerp(accent_col, 0.55)
	bsb.set_corner_radius_all(12)
	bsb.content_margin_left = 9
	bsb.content_margin_right = 9
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	icon_badge.add_theme_stylebox_override("panel", bsb)
	icon_badge.add_child(IconRegistryScript.make_icon_rect(icon_id, 26, accent_col))
	row.add_child(icon_badge)

	var title_l: Label = Label.new()
	title_l.text = title_txt
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_l.add_theme_font_size_override("font_size", 28)
	title_l.add_theme_color_override("font_color", Color("#F7FAFF"))
	if disp_f != null:
		title_l.add_theme_font_override("font", disp_f)
	row.add_child(title_l)

	var sub_pill: PanelContainer = PanelContainer.new()
	sub_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ssb: StyleBoxFlat = StyleBoxFlat.new()
	ssb.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	ssb.border_width_top = 1
	ssb.border_width_left = 1
	ssb.border_width_right = 1
	ssb.border_width_bottom = 1
	ssb.border_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.36)
	ssb.set_corner_radius_all(12)
	ssb.content_margin_left = 12
	ssb.content_margin_right = 12
	ssb.content_margin_top = 4
	ssb.content_margin_bottom = 4
	sub_pill.add_theme_stylebox_override("panel", ssb)

	var sub_l: Label = Label.new()
	sub_l.text = sub_txt
	sub_l.add_theme_font_size_override("font_size", 22)
	sub_l.add_theme_color_override("font_color", accent_col.lightened(0.14))
	if mono_f != null:
		sub_l.add_theme_font_override("font", mono_f)
	sub_pill.add_child(sub_l)
	row.add_child(sub_pill)
	return row


func _make_crystal_dossier_bar(bar_name: String, accent_col: Color, bold_f: Font, mono_f: Font) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = bar_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, 58)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.09, 0.44)
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_color = Color(1.0, 1.0, 1.0, 0.16).lerp(Color(accent_col.r, accent_col.g, accent_col.b, 0.28), 0.45)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var flag_rect: TextureRect = TextureRect.new()
	flag_rect.custom_minimum_size = Vector2(44, 28)
	flag_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(flag_rect)

	var country_lbl: Label = Label.new()
	country_lbl.name = bar_name + "_CountryLabel"
	country_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	country_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	country_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	country_lbl.clip_text = true
	country_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	country_lbl.add_theme_font_size_override("font_size", 23)
	if bold_f != null:
		country_lbl.add_theme_font_override("font", bold_f)
	row.add_child(country_lbl)

	var meta_lbl: Label = Label.new()
	meta_lbl.name = bar_name + "_MetaLabel"
	meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	meta_lbl.add_theme_font_size_override("font_size", 22)
	if mono_f != null:
		meta_lbl.add_theme_font_override("font", mono_f)
	row.add_child(meta_lbl)

	return {
		"panel": panel,
		"flag": flag_rect,
		"country_lbl": country_lbl,
		"meta_lbl": meta_lbl
	}


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_top", 24 + top_in)
	_safe_margin.add_theme_constant_override("margin_bottom", 18 + bot_in)


func set_low_power_mode(enabled: bool) -> void:
	_low_power_mode = enabled
	set_process(not enabled)


func _sync_pan_positions() -> void:
	if _map_tex_a == null:
		return
	var wave: float = 0.5 - 0.5 * cos(_pan_offset / 1200.0 * TAU)
	var x_pos: float = -1180.0 - wave * 1440.0
	_map_tex_a.position.x = x_pos
	if _map_borders_a != null:
		_map_borders_a.position.x = x_pos
	if _war_theater_canvas != null:
		_war_theater_canvas.position.x = x_pos


func _process(delta: float) -> void:
	if _low_power_mode or not visible or _map_tex_a == null or DisplayServer.get_name() == "headless":
		return
	step_war_theater(delta)


func step_war_theater(delta: float) -> void:
	var dt: float = clampf(delta, 0.001, 0.25)
	_pan_offset = fmod(_pan_offset + dt * 15.0, 1200.0)
	_sync_pan_positions()

	var i: int = _strikes.size() - 1
	while i >= 0:
		var st: Dictionary = _strikes[i]
		var phase: String = str(st.get("phase", "flight"))
		if phase == "flight":
			var prog: float = float(st.get("progress", 0.0)) + dt / maxf(0.5, float(st.get("duration", 2.8)))
			if prog >= 1.0:
				st["phase"] = "impact"
				st["progress"] = 1.0
				st["impact_time"] = 0.0
			else:
				st["progress"] = prog
			_strikes[i] = st
		else:
			var imp_t: float = float(st.get("impact_time", 0.0)) + dt / maxf(0.4, float(st.get("impact_duration", 1.55)))
			if imp_t >= 1.0:
				_strikes.remove_at(i)
			else:
				st["impact_time"] = imp_t
				_strikes[i] = st
		i -= 1

	_spawn_cooldown -= dt
	if _spawn_cooldown <= 0.0 and _strikes.size() < MAX_ACTIVE_STRIKES:
		_spawn_continental_strike()
		_spawn_cooldown = _rng.randf_range(0.50, 1.05)

	if _war_theater_canvas != null:
		_war_theater_canvas.queue_redraw()


func get_active_war_strikes() -> Array:
	return _strikes.duplicate(true)


func _preseed_war_theater() -> void:
	_strikes.clear()
	for _k: int in range(6):
		_spawn_continental_strike()
	for idx: int in range(_strikes.size()):
		var s: Dictionary = _strikes[idx]
		if idx == 0:
			s["phase"] = "impact"
			s["progress"] = 1.0
			s["impact_time"] = 0.26
		elif idx == 1:
			s["phase"] = "impact"
			s["progress"] = 1.0
			s["impact_time"] = 0.58
		else:
			s["progress"] = clampf(0.22 + float(idx) * 0.16, 0.18, 0.88)
		_strikes[idx] = s
	if _war_theater_canvas != null:
		_war_theater_canvas.queue_redraw()


func _pick_visible_biased_land_uv(prefer_visible: bool) -> Vector2:
	_ensure_land_mask_loaded()
	if _interior_land_uvs.is_empty():
		return Vector2(0.52, 0.36)

	var vp_w: float = maxf(size.x, 1080.0)
	var x_off: float = -_map_tex_a.position.x if _map_tex_a != null else 1320.0
	var u_min: float = clampf((x_off + 50.0) / MAP_CANVAS_SIZE.x, 0.05, 0.90)
	var u_max: float = clampf((x_off + vp_w - 50.0) / MAP_CANVAS_SIZE.x, u_min + 0.08, 0.96)

	for _attempt: int in range(36):
		var cand: Vector2 = _interior_land_uvs[_rng.randi_range(0, _interior_land_uvs.size() - 1)]
		if not is_uv_strictly_land(cand):
			continue
		if not prefer_visible:
			return cand
		if cand.x >= u_min and cand.x <= u_max and cand.y >= 0.20 and cand.y <= 0.72:
			return cand

	return _interior_land_uvs[_rng.randi_range(0, _interior_land_uvs.size() - 1)]


func _spawn_continental_strike() -> void:
	_ensure_land_mask_loaded()
	if _interior_land_uvs.size() < 2:
		return

	var focus_screen: bool = (_rng.randf() < 0.86)
	var from_uv: Vector2 = _pick_visible_biased_land_uv(focus_screen)
	var to_uv: Vector2 = from_uv
	for _try_i: int in range(40):
		var cand_to: Vector2 = _pick_visible_biased_land_uv(focus_screen)
		var dist_uv: float = from_uv.distance_to(cand_to)
		if dist_uv >= 0.055 and dist_uv <= 0.28 and is_uv_strictly_land(cand_to):
			to_uv = cand_to
			break
	if to_uv == from_uv or not is_uv_strictly_land(to_uv):
		for _fb: int in range(20):
			var alt: Vector2 = _interior_land_uvs[_rng.randi_range(0, _interior_land_uvs.size() - 1)]
			if alt != from_uv and is_uv_strictly_land(alt):
				to_uv = alt
				break

	if not is_uv_strictly_land(from_uv) or not is_uv_strictly_land(to_uv):
		return

	var is_heavy: bool = (_rng.randf() < 0.45)
	_strikes.append({
		"from_uv": from_uv,
		"to_uv": to_uv,
		"progress": 0.0,
		"duration": _rng.randf_range(2.3, 3.6),
		"phase": "flight",
		"impact_time": 0.0,
		"impact_duration": _rng.randf_range(1.45, 2.05) if is_heavy else _rng.randf_range(1.10, 1.55),
		"heavy": is_heavy
	})


static func _eval_parabola(p0: Vector2, pc: Vector2, p1: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return inv * inv * p0 + 2.0 * inv * t * pc + t * t * p1


func _draw_war_theater(canvas: Control) -> void:
	for st: Dictionary in _strikes:
		var from_uv: Vector2 = st.get("from_uv", Vector2.ZERO) as Vector2
		var to_uv: Vector2 = st.get("to_uv", Vector2.ZERO) as Vector2
		var p0: Vector2 = Vector2(from_uv.x * MAP_CANVAS_SIZE.x, from_uv.y * MAP_CANVAS_SIZE.y)
		var p1: Vector2 = Vector2(to_uv.x * MAP_CANVAS_SIZE.x, to_uv.y * MAP_CANVAS_SIZE.y)
		var span: float = p0.distance_to(p1)
		var arc_h: float = clampf(span * 0.34, 95.0, 310.0)
		var pc: Vector2 = (p0 + p1) * 0.5 + Vector2(0.0, -arc_h)
		var is_heavy: bool = bool(st.get("heavy", false))
		var phase: String = str(st.get("phase", "flight"))

		if phase == "flight":
			var prog: float = clampf(float(st.get("progress", 0.0)), 0.0, 1.0)
			var launch_fade: float = clampf(1.0 - prog * 1.35, 0.22, 1.0)
			canvas.draw_circle(p0, 10.0, Color(1.0, 0.72, 0.28, 0.30 * launch_fade))
			canvas.draw_circle(p0, 4.5, Color(1.0, 0.90, 0.60, 0.88 * launch_fade))

			if prog > 0.20:
				var lock_a: float = clampf((prog - 0.20) / 0.80, 0.0, 1.0)
				var r_lock: float = lerpf(26.0, 13.0, lock_a)
				var lock_col: Color = Color(0.98, 0.34, 0.26, 0.66 * lock_a)
				canvas.draw_arc(p1, r_lock, 0.0, TAU, 28, lock_col, 2.2)
				canvas.draw_line(p1 + Vector2(-r_lock - 6.0, 0.0), p1 + Vector2(-r_lock + 4.0, 0.0), lock_col, 2.2)
				canvas.draw_line(p1 + Vector2(r_lock - 4.0, 0.0), p1 + Vector2(r_lock + 6.0, 0.0), lock_col, 2.2)
				canvas.draw_line(p1 + Vector2(0.0, -r_lock - 6.0), p1 + Vector2(0.0, -r_lock + 4.0), lock_col, 2.2)
				canvas.draw_line(p1 + Vector2(0.0, r_lock - 4.0), p1 + Vector2(0.0, r_lock + 6.0), lock_col, 2.2)

			var proj_steps: int = 8
			for ps: int in range(proj_steps):
				if ps % 2 == 1:
					continue
				var ta: float = lerpf(prog, 1.0, float(ps) / float(proj_steps))
				var tb: float = lerpf(prog, 1.0, float(ps + 1) / float(proj_steps))
				canvas.draw_line(_eval_parabola(p0, pc, p1, ta), _eval_parabola(p0, pc, p1, tb), Color(1.0, 0.62, 0.28, 0.24), 1.8)

			var trail_start: float = maxf(0.0, prog - 0.38)
			var trail_segs: int = 16
			for ts_i: int in range(trail_segs):
				var f0: float = float(ts_i) / float(trail_segs)
				var f1: float = float(ts_i + 1) / float(trail_segs)
				var qa: Vector2 = _eval_parabola(p0, pc, p1, lerpf(trail_start, prog, f0))
				var qb: Vector2 = _eval_parabola(p0, pc, p1, lerpf(trail_start, prog, f1))
				var alpha: float = f1 * f1
				var trail_col: Color = Color(1.0, 0.44, 0.14, 0.84 * alpha) if is_heavy else Color(1.0, 0.72, 0.26, 0.80 * alpha)
				canvas.draw_line(qa, qb, trail_col, lerpf(1.6, 4.8 if is_heavy else 3.4, f1))

			var head: Vector2 = _eval_parabola(p0, pc, p1, prog)
			canvas.draw_circle(head, 11.0 if is_heavy else 7.5, Color(1.0, 0.56, 0.18, 0.34))
			canvas.draw_circle(head, 4.6 if is_heavy else 3.4, Color(1.0, 0.96, 0.84, 0.98))
		else:
			var imp: float = clampf(float(st.get("impact_time", 0.0)), 0.0, 1.0)
			var ease_out: float = 1.0 - pow(1.0 - imp, 2.4)
			var fade: float = 1.0 - imp
			var max_r: float = 78.0 if is_heavy else 50.0

			canvas.draw_arc(p1, lerpf(12.0, max_r * 1.48, ease_out), 0.0, TAU, 36, Color(1.0, 0.78, 0.38, 0.66 * fade), 2.8)
			canvas.draw_arc(p1, lerpf(8.0, max_r * 1.02, ease_out), 0.0, TAU, 32, Color(0.98, 0.40, 0.22, 0.54 * fade), 2.2)
			canvas.draw_circle(p1, lerpf(9.0, max_r * 0.70, ease_out), Color(0.98, 0.38, 0.16, 0.46 * fade * fade))
			canvas.draw_circle(p1, lerpf(5.0, max_r * 0.40, ease_out), Color(1.0, 0.80, 0.34, 0.72 * fade * fade))

			if imp < 0.36:
				var fl_a: float = 1.0 - (imp / 0.36)
				canvas.draw_circle(p1, lerpf(20.0, 6.0, imp / 0.36), Color(1.0, 0.98, 0.90, 0.96 * fl_a))


func _add_era_label(parent: HBoxContainer, txt: String, col: Color, disp_f: Font, align_mode: HorizontalAlignment) -> void:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = align_mode
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", col)
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	parent.add_child(lbl)


func _set_flag_or_icon(rect: TextureRect, country_id: String, fallback_icon: String, tint: Color) -> void:
	var fpath: String = str(FLAG_PATHS.get(country_id, ""))
	if not fpath.is_empty() and ResourceLoader.exists(fpath):
		rect.texture = load(fpath) as Texture2D
		rect.modulate = Color.WHITE
		rect.visible = true
	else:
		rect.texture = IconRegistryScript.get_icon(fallback_icon)
		rect.modulate = tint
		rect.visible = (rect.texture != null)


func refresh_save_state(save_summary: Dictionary, audio_mgr: RefCounted = null, free_mode_summary: Variant = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	UIFxScript.bind_button(_continue_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_new_career_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_free_mode_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_continue_free_mode_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_weekly_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_legacy_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_settings_btn, _audio_mgr, "click", false)

	var pal1: Dictionary = HollowayThemeScript.get_era_palette(1)
	var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)

	# Botão Heroi Dourado Crystal Glass: NOVA CARREIRA
	_style_crystal_button(_new_career_btn, Color(0.84, 0.66, 0.28, 0.88), Color(1.0, 0.92, 0.68, 1.0), Color("#0C1016"), 22)
	IconRegistryScript.apply_button_icon(_new_career_btn, "offensive", Color("#0C1016"), false, 34)
	_new_career_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT

	# 1. BLOCO MODO LIVRE (TOPO DA LISTA): Botões fixos + Dossiê em vidro
	_continue_free_mode_btn.text = "CONTINUAR MODO LIVRE"
	var fm_sum: Dictionary = {}
	if typeof(free_mode_summary) == TYPE_DICTIONARY:
		fm_sum = free_mode_summary as Dictionary
	else:
		fm_sum = FreeModeStateScript.peek_save_summary()

	var has_fm_save: bool = bool(fm_sum.get("exists", false))
	_continue_free_mode_btn.disabled = not has_fm_save
	var fm_acc: Color = pal3["ok"] as Color
	if has_fm_save:
		var fm_cid: String = str(fm_sum.get("country_id", "bra"))
		var fm_country: String = str(fm_sum.get("country_name", fm_cid.to_upper()))
		var fm_date: String = str(fm_sum.get("date_label", "2026 T%d" % int(fm_sum.get("turn", 1))))

		_style_crystal_button(_continue_free_mode_btn, Color(0.18, 0.72, 0.56, 0.22), fm_acc, Color("#F4FCFF"), 22)
		IconRegistryScript.apply_button_icon(_continue_free_mode_btn, "play", fm_acc.lightened(0.14), false, 28)
		_continue_free_mode_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT

		_set_flag_or_icon(_free_flag_rect, fm_cid, "globe", pal3["accent"] as Color)
		_free_country_lbl.text = "País: %s" % fm_country
		_free_country_lbl.add_theme_color_override("font_color", Color("#F5FAFF"))
		_free_era_date_lbl.text = "ERA III · %s" % fm_date
		_free_era_date_lbl.add_theme_color_override("font_color", (pal3["accent"] as Color).lightened(0.10))
		_free_era_date_lbl.visible = true
	else:
		_continue_free_mode_btn.icon = null
		_style_crystal_button(_continue_free_mode_btn, Color(1.0, 1.0, 1.0, 0.05), Color(1.0, 1.0, 1.0, 0.16), Color(0.68, 0.74, 0.82, 0.62), 22, true)
		_free_flag_rect.visible = false
		_free_country_lbl.text = "Sem partida livre salva"
		_free_country_lbl.add_theme_color_override("font_color", Color("#93A1B4"))
		_free_era_date_lbl.text = "40 NAÇÕES"
		_free_era_date_lbl.add_theme_color_override("font_color", Color("#79879A"))
		_free_era_date_lbl.visible = true

	# 2. BLOCO MODO CARREIRA (SEGUNDO DA LISTA): Botões fixos + Dossiê em vidro
	_continue_btn.text = "CONTINUAR MODO CARREIRA"
	var has_save: bool = bool(save_summary.get("exists", false))
	_continue_btn.disabled = not has_save
	if has_save:
		var cid: String = str(save_summary.get("country_id", "bra"))
		var saved_era: int = clampi(int(save_summary.get("era", 1)), 1, 3)
		var era_pal: Dictionary = HollowayThemeScript.get_era_palette(saved_era)
		var era_acc: Color = era_pal["accent"] as Color
		var cname: String = str(save_summary.get("country_name", cid.to_upper()))
		var date_lbl: String = str(save_summary.get("date_label", "1938 T%d" % int(save_summary.get("turn", 1))))
		var era_tag: String = str(ERA_ROMAN_SHORT.get(saved_era, "ERA I"))

		_style_crystal_button(_continue_btn, Color(era_acc.r, era_acc.g, era_acc.b, 0.18), era_acc, Color("#FAF7F0"), 22)
		IconRegistryScript.apply_button_icon(_continue_btn, "play", era_acc.lightened(0.14), false, 28)
		_continue_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT

		_set_flag_or_icon(_career_flag_rect, cid, "shield", era_acc)
		_career_country_lbl.text = "País: %s" % cname
		_career_country_lbl.add_theme_color_override("font_color", Color("#FAF7F0"))
		_career_era_date_lbl.text = "%s · %s" % [era_tag, date_lbl]
		_career_era_date_lbl.add_theme_color_override("font_color", era_acc.lightened(0.10))
		_career_era_date_lbl.visible = true
	else:
		_continue_btn.icon = null
		_style_crystal_button(_continue_btn, Color(1.0, 1.0, 1.0, 0.05), Color(1.0, 1.0, 1.0, 0.16), Color(0.68, 0.74, 0.82, 0.62), 22, true)
		_career_flag_rect.visible = false
		_career_country_lbl.text = "Sem campanha salva"
		_career_country_lbl.add_theme_color_override("font_color", Color("#93A1B4"))
		_career_era_date_lbl.text = "3 ERAS"
		_career_era_date_lbl.add_theme_color_override("font_color", Color("#79879A"))
		_career_era_date_lbl.visible = true
