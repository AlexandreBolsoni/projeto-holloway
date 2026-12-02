class_name TitleScreenView
extends Control
## Menu Inicial Cinemático Edge-to-Edge:
## - Fundo cartográfico ocupando 100% da tela com vinheta radial suave.
## - Emblema da estrela centralizado (280×280 px) com halo suave, título PROJETO HOLLOWAY (78 px),
##   subtítulo limpo (30 px) e barra moderna das 3 Eras em degradê contínuo.
## - Botões amplos (128 px) ancorados na zona inferior do polegar acima da Safe Area inferior.

signal continue_career_requested()
signal new_career_requested()
signal free_mode_requested()
signal weekly_challenge_requested()
signal legacy_hall_requested()
signal settings_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const APP_VERSION_LABEL: String = "v1.1.0"
const DEVELOPER_CREDITS: String = "Desenvolvido por Alexandre Hackbart Bolsoni"

const EMBLEM_PATH: String = "res://assets/icon.png"
const HALO_PATH: String = "res://assets/ui/emblem_halo.png"
const VIGNETTE_PATH: String = "res://assets/ui/map_vignette.png"
const MAP_BG_PATH: String = "res://assets/map/world_base.png"
const MAP_BORDERS_PATH: String = "res://assets/map/world_borders.png"
const ICON_SETTINGS: String = "res://assets/icons/settings.svg"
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

var _safe_margin: MarginContainer
var _map_tex_a: TextureRect
var _map_borders_a: TextureRect
var _pan_offset: float = 0.0
var _low_power_mode: bool = false

var _continue_btn: Button
var _new_career_btn: Button
var _free_mode_btn: Button
var _weekly_btn: Button
var _legacy_btn: Button
var _settings_btn: Button
var _save_badge_panel: PanelContainer
var _save_flag_rect: TextureRect
var _save_info_lbl: Label
var _save_hook_lbl: Label
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

	var pal1: Dictionary = HollowayThemeScript.get_era_palette(1)
	var pal2: Dictionary = HollowayThemeScript.get_era_palette(2)
	var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var bold_f: Font = HollowayThemeScript.get_font_bold()
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	# 1. Edge-to-Edge Cartographic Background + Soft Vignette
	var bg: ColorRect = ColorRect.new()
	bg.color = pal1["base"] as Color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var map_pan_holder: Control = Control.new()
	map_pan_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_pan_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_pan_holder)

	_map_tex_a = TextureRect.new()
	_map_tex_a.position = Vector2(-360.0, -40.0)
	_map_tex_a.size = Vector2(4200.0, 2560.0)
	_map_tex_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex_a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map_tex_a.modulate = Color(0.72, 0.76, 0.82, 0.58)
	_map_tex_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MAP_BG_PATH):
		_map_tex_a.texture = load(MAP_BG_PATH) as Texture2D
	map_pan_holder.add_child(_map_tex_a)

	_map_borders_a = TextureRect.new()
	_map_borders_a.position = _map_tex_a.position
	_map_borders_a.size = _map_tex_a.size
	_map_borders_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_borders_a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map_borders_a.modulate = Color(0.90, 0.80, 0.56, 0.36)
	_map_borders_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(MAP_BORDERS_PATH):
		_map_borders_a.texture = load(MAP_BORDERS_PATH) as Texture2D
	map_pan_holder.add_child(_map_borders_a)

	var vig: TextureRect = TextureRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(VIGNETTE_PATH):
		vig.texture = load(VIGNETTE_PATH) as Texture2D
	add_child(vig)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	# 2. Bilateral Safe Area Container (100% height, zero dead empty void!)
	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 36)
	_safe_margin.add_theme_constant_override("margin_right", 36)
	_safe_margin.add_theme_constant_override("margin_top", 44)
	_safe_margin.add_theme_constant_override("margin_bottom", 36)
	add_child(_safe_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 20)
	_safe_margin.add_child(root_vbox)

	var top_spacer: Control = Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.size_flags_stretch_ratio = 0.45
	root_vbox.add_child(top_spacer)

	# 3. Centered Star Emblem Showcase (280×280 px + Soft Radial Glow, NO square box!)
	var hero_vbox: VBoxContainer = VBoxContainer.new()
	hero_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(hero_vbox)

	var emblem_center: CenterContainer = CenterContainer.new()
	hero_vbox.add_child(emblem_center)

	var emblem_stage: Control = Control.new()
	emblem_stage.custom_minimum_size = Vector2(310, 310)
	emblem_center.add_child(emblem_stage)

	var halo_rect: TextureRect = TextureRect.new()
	halo_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo_rect.modulate = pal1["accent"] as Color
	if ResourceLoader.exists(HALO_PATH):
		halo_rect.texture = load(HALO_PATH) as Texture2D
	emblem_stage.add_child(halo_rect)

	var emblem_rect: TextureRect = TextureRect.new()
	emblem_rect.custom_minimum_size = Vector2(280, 280)
	emblem_rect.anchor_left = 0.5
	emblem_rect.anchor_top = 0.5
	emblem_rect.anchor_right = 0.5
	emblem_rect.anchor_bottom = 0.5
	emblem_rect.offset_left = -140.0
	emblem_rect.offset_top = -140.0
	emblem_rect.offset_right = 140.0
	emblem_rect.offset_bottom = 140.0
	emblem_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(EMBLEM_PATH):
		emblem_rect.texture = load(EMBLEM_PATH) as Texture2D
	emblem_stage.add_child(emblem_rect)

	var kicker_lbl: Label = Label.new()
	kicker_lbl.text = "ALTO COMANDO DE ESTADO · 1938–2040+"
	kicker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker_lbl.add_theme_font_size_override("font_size", 24)
	kicker_lbl.add_theme_color_override("font_color", pal1["accent"] as Color)
	if mono_f != null:
		kicker_lbl.add_theme_font_override("font", mono_f)
	hero_vbox.add_child(kicker_lbl)

	var title_lbl: Label = Label.new()
	title_lbl.text = "PROJETO HOLLOWAY"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 78)
	title_lbl.add_theme_color_override("font_color", pal1["text_primary"] as Color)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	hero_vbox.add_child(title_lbl)

	var tagline_lbl: Label = Label.new()
	tagline_lbl.text = "Estratégia geopolítica, gestão nacional e P&D militar modular ao longo das décadas."
	tagline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline_lbl.add_theme_font_size_override("font_size", 30)
	tagline_lbl.add_theme_color_override("font_color", pal1["text_secondary"] as Color)
	hero_vbox.add_child(tagline_lbl)

	# Continuous Modern 3-Era Gradient Bar + Labels
	var eras_card: PanelContainer = PanelContainer.new()
	eras_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 16, 20, 14, 0.76))
	hero_vbox.add_child(eras_card)

	var eras_vbox: VBoxContainer = VBoxContainer.new()
	eras_vbox.add_theme_constant_override("separation", 10)
	eras_card.add_child(eras_vbox)

	var era_grad_bar: Control = GradientProgressBarScript.new().setup(
		100.0,
		100.0,
		[pal1["accent"] as Color, pal3["accent"] as Color],
		-1.0,
		14.0
	)
	eras_vbox.add_child(era_grad_bar)

	var eras_labels_row: HBoxContainer = HBoxContainer.new()
	eras_labels_row.add_theme_constant_override("separation", 12)
	eras_vbox.add_child(eras_labels_row)
	_add_era_label(eras_labels_row, "I · AÇO & PÓLVORA", pal1["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_LEFT)
	_add_era_label(eras_labels_row, "II · CORTINA & ÁTOMO", pal2["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_CENTER)
	_add_era_label(eras_labels_row, "III · MALHA & ÓRBITA", pal3["accent"] as Color, disp_f, HORIZONTAL_ALIGNMENT_RIGHT)

	var mid_spacer: Control = Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.size_flags_stretch_ratio = 0.55
	root_vbox.add_child(mid_spacer)

	# 4. Saved Campaign Floating Glass Preview (when save exists)
	_save_badge_panel = PanelContainer.new()
	_save_badge_panel.visible = false
	_save_badge_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 18, 22, 18, 0.90, pal1["accent"] as Color))
	root_vbox.add_child(_save_badge_panel)

	var save_row: HBoxContainer = HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 16)
	_save_badge_panel.add_child(save_row)

	_save_flag_rect = TextureRect.new()
	_save_flag_rect.custom_minimum_size = Vector2(64, 44)
	_save_flag_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_save_flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_save_flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	save_row.add_child(_save_flag_rect)

	var save_txt_col: VBoxContainer = VBoxContainer.new()
	save_txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_txt_col.add_theme_constant_override("separation", 4)
	save_row.add_child(save_txt_col)

	_save_info_lbl = Label.new()
	_save_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_info_lbl.add_theme_font_size_override("font_size", 26)
	_save_info_lbl.add_theme_color_override("font_color", pal1["text_primary"] as Color)
	if bold_f != null:
		_save_info_lbl.add_theme_font_override("font", bold_f)
	save_txt_col.add_child(_save_info_lbl)

	_save_hook_lbl = Label.new()
	_save_hook_lbl.name = "SaveHookLabel"
	_save_hook_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_hook_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_hook_lbl.visible = false
	_save_hook_lbl.add_theme_font_size_override("font_size", 22)
	_save_hook_lbl.add_theme_color_override("font_color", pal1["accent"] as Color)
	save_txt_col.add_child(_save_hook_lbl)

	# 5. Thumb-Zone Action Buttons Stack (compact, 9:16-safe, rounded 16px, crisp legibility)
	var btn_box: VBoxContainer = VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 12)
	root_vbox.add_child(btn_box)

	_new_career_btn = Button.new()
	_new_career_btn.name = "NewCareerButton"
	_new_career_btn.text = "NOVA CARREIRA · 1938"
	_new_career_btn.custom_minimum_size = Vector2(0, 122)
	_new_career_btn.add_theme_font_size_override("font_size", 31)
	if disp_f != null:
		_new_career_btn.add_theme_font_override("font", disp_f)
	_new_career_btn.pressed.connect(func() -> void: new_career_requested.emit())
	btn_box.add_child(_new_career_btn)

	_continue_btn = Button.new()
	_continue_btn.name = "ContinueCareerButton"
	_continue_btn.text = "CONTINUAR CARREIRA"
	_continue_btn.custom_minimum_size = Vector2(0, 110)
	_continue_btn.add_theme_font_size_override("font_size", 29)
	if disp_f != null:
		_continue_btn.add_theme_font_override("font", disp_f)
	_continue_btn.pressed.connect(func() -> void: continue_career_requested.emit())
	btn_box.add_child(_continue_btn)

	var modes_row: HBoxContainer = HBoxContainer.new()
	modes_row.name = "RetentionModesRow"
	modes_row.add_theme_constant_override("separation", 10)
	btn_box.add_child(modes_row)

	_free_mode_btn = Button.new()
	_free_mode_btn.name = "FreeModeButton"
	_free_mode_btn.text = "MODO LIVRE"
	_free_mode_btn.clip_text = true
	_free_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_mode_btn.custom_minimum_size = Vector2(0, 102)
	_free_mode_btn.add_theme_font_size_override("font_size", 22)
	if disp_f != null:
		_free_mode_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_free_mode_btn, 1, pal3["accent"] as Color, pal1["text_primary"] as Color, 10, 12, 16)
	IconRegistryScript.apply_button_icon(_free_mode_btn, "globe", pal3["accent"] as Color)
	_free_mode_btn.pressed.connect(func() -> void: free_mode_requested.emit())
	modes_row.add_child(_free_mode_btn)

	_weekly_btn = Button.new()
	_weekly_btn.name = "WeeklyChallengeButton"
	_weekly_btn.text = "SEMANAL"
	_weekly_btn.clip_text = true
	_weekly_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weekly_btn.custom_minimum_size = Vector2(0, 102)
	_weekly_btn.add_theme_font_size_override("font_size", 22)
	if disp_f != null:
		_weekly_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_weekly_btn, 1, pal1["accent_secondary"] as Color, pal1["text_primary"] as Color, 10, 12, 16)
	IconRegistryScript.apply_button_icon(_weekly_btn, "clock", pal1["accent_secondary"] as Color)
	_weekly_btn.pressed.connect(func() -> void: weekly_challenge_requested.emit())
	modes_row.add_child(_weekly_btn)

	_legacy_btn = Button.new()
	_legacy_btn.name = "LegacyHallButton"
	_legacy_btn.text = "LEGADO"
	_legacy_btn.clip_text = true
	_legacy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legacy_btn.custom_minimum_size = Vector2(0, 102)
	_legacy_btn.add_theme_font_size_override("font_size", 22)
	if disp_f != null:
		_legacy_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_legacy_btn, 1, pal1["accent"] as Color, pal1["text_primary"] as Color, 10, 12, 16)
	IconRegistryScript.apply_button_icon(_legacy_btn, "trophy", pal1["accent"] as Color)
	_legacy_btn.pressed.connect(func() -> void: legacy_hall_requested.emit())
	modes_row.add_child(_legacy_btn)

	_settings_btn = Button.new()
	_settings_btn.name = "OpenSettingsButton"
	_settings_btn.text = "CONFIGURAÇÕES DO SISTEMA"
	_settings_btn.custom_minimum_size = Vector2(0, 102)
	_settings_btn.add_theme_font_size_override("font_size", 27)
	if disp_f != null:
		_settings_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_settings_btn, 1, HollowayThemeScript.BORDER_TECH, pal1["text_primary"] as Color, 20, 14, 16)
	IconRegistryScript.apply_button_icon(_settings_btn, "settings", pal1["accent"] as Color)
	_settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	btn_box.add_child(_settings_btn)

	var footer_vbox: VBoxContainer = VBoxContainer.new()
	footer_vbox.name = "TitleCreditsFooter"
	footer_vbox.add_theme_constant_override("separation", 4)
	root_vbox.add_child(footer_vbox)

	var version_lbl: Label = Label.new()
	version_lbl.name = "VersionLabel"
	version_lbl.text = "VERSÃO %s" % APP_VERSION_LABEL
	version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_lbl.add_theme_font_size_override("font_size", 23)
	version_lbl.add_theme_color_override("font_color", pal1["accent"] as Color)
	if mono_f != null:
		version_lbl.add_theme_font_override("font", mono_f)
	footer_vbox.add_child(version_lbl)

	var credits_lbl: Label = Label.new()
	credits_lbl.name = "DeveloperCreditsLabel"
	credits_lbl.text = DEVELOPER_CREDITS
	credits_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits_lbl.add_theme_font_size_override("font_size", 24)
	credits_lbl.add_theme_color_override("font_color", pal1["text_secondary"] as Color)
	footer_vbox.add_child(credits_lbl)

	_apply_safe_area()
	resized.connect(_apply_safe_area)


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_top", 36 + top_in)
	_safe_margin.add_theme_constant_override("margin_bottom", 28 + bot_in)


func set_low_power_mode(enabled: bool) -> void:
	_low_power_mode = enabled
	set_process(not enabled)


func _process(delta: float) -> void:
	if _low_power_mode or not visible or _map_tex_a == null or DisplayServer.get_name() == "headless":
		return
	_pan_offset = fmod(_pan_offset + delta * 14.0, 960.0)
	var x_pos: float = -260.0 - sin(_pan_offset / 960.0 * PI) * 440.0
	_map_tex_a.position.x = x_pos
	_map_borders_a.position.x = x_pos


func _add_era_label(parent: HBoxContainer, txt: String, col: Color, disp_f: Font, align_mode: HorizontalAlignment) -> void:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = align_mode
	lbl.add_theme_font_size_override("font_size", 23)
	lbl.add_theme_color_override("font_color", col)
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	parent.add_child(lbl)


func refresh_save_state(save_summary: Dictionary, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	UIFxScript.bind_button(_continue_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_new_career_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_free_mode_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_weekly_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_legacy_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_settings_btn, _audio_mgr, "click", false)

	var has_save: bool = bool(save_summary.get("exists", false))
	_continue_btn.disabled = not has_save
	_save_badge_panel.visible = has_save

	UIFxScript.style_primary(_new_career_btn, 1, Color(0, 0, 0, 0), true, 24, 18, 16)
	IconRegistryScript.apply_button_icon(_new_career_btn, "star", Color("#0D1014"))

	if has_save:
		var cid: String = str(save_summary.get("country_id", "bra"))
		var saved_era: int = clampi(int(save_summary.get("era", 1)), 1, 3)
		var era_pal: Dictionary = HollowayThemeScript.get_era_palette(saved_era)
		var fpath: String = str(FLAG_PATHS.get(cid, ""))
		if not fpath.is_empty() and ResourceLoader.exists(fpath):
			_save_flag_rect.texture = load(fpath) as Texture2D
			_save_flag_rect.visible = true
		else:
			_save_flag_rect.visible = false

		var max_t: int = int(save_summary.get("max_turns", 32))
		var turn_span: String = "%d/∞" % int(save_summary.get("turn", 1)) if max_t <= 0 else "%d/%d" % [int(save_summary.get("turn", 1)), max_t]
		var phase_lbl: String = str(save_summary.get("phase_label", str(era_pal["era_name"])))
		_save_info_lbl.text = "%s · %s · Turno %s (%s)" % [
			str(save_summary.get("country_name", cid.to_upper())).to_upper(),
			phase_lbl,
			turn_span,
			str(save_summary.get("date_label", "1938 T1"))
		]
		var hook_txt: String = str(save_summary.get("cliffhanger_hook", "")).strip_edges()
		if _save_hook_lbl != null:
			_save_hook_lbl.text = hook_txt
			_save_hook_lbl.visible = not hook_txt.is_empty()
		_continue_btn.text = "CONTINUAR CARREIRA SALVA"
		UIFxScript.style_secondary(_continue_btn, 1, era_pal["accent"] as Color, HollowayThemeScript.TEXT_PRIMARY, 24, 18, 16)
		IconRegistryScript.apply_button_icon(_continue_btn, "play", era_pal["accent"] as Color)
	else:
		if _save_hook_lbl != null:
			_save_hook_lbl.visible = false
		_continue_btn.text = "CONTINUAR CARREIRA (SEM SAVE)"
		_continue_btn.icon = null
		UIFxScript.style_secondary(_continue_btn, 1, HollowayThemeScript.BORDER_DIM, HollowayThemeScript.TEXT_DISABLED, 24, 18, 16)
