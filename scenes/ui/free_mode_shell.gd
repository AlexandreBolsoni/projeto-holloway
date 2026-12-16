class_name FreeModeShell
extends Control
## Interface Completa do MODO LIVRE (Sandbox 40 Nações Influentes — Paridade 100% com o Modo História):
## - Paleta azul contemporânea (Era 3), usando os componentes reais do jogo base:
##   * WorkshopTab real com Hangar 3D girável 360° (Tanques, Aviões, Navios), 144 peças e Auto-Produção.
##   * CabinetTab real com 4 pastas (Defesa, Economia, Saúde, Ciência).
##   * Barra Lateral Direita de Forças + ForceInspectorDrawer real com Auto-Recrutamento fiscalmente seguro.
##   * TurnReportModal real exibindo o resumo completo ao avançar cada trimestre.
##   * FreeModeLivingMap3D com 3 tipos de rotas 3D (Mercantil/Passageiros, Diplomática e Guerra) + Tropas.
##   * Eventos Aleatórios Contemporâneos (2026+) + Comandante de Estado ('?') em todas as telas e modais.
## - 100% offline, zero emojis Unicode (apenas IconRegistry + GradientProgressBar), compatível com 2-4 GB RAM.

signal exit_to_title_requested()
signal settings_requested()
signal advisor_help_requested(screen_id: String)
signal tab_changed(tab_id: String)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CartographicCameraScript = preload("res://scenes/map/cartographic_camera_2d.gd")
const FreeModeLivingMap3DScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const HelpBottomSheetScript = preload("res://scenes/ui/help_bottom_sheet.gd")
const CabinetTabScript = preload("res://scenes/ui/cabinet_tab.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")
const TurnReportModalScript = preload("res://scenes/ui/turn_report_modal.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const FreeModeNationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const FreeModeEventSystemScript = preload("res://core/free_mode/free_mode_event_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const FreeModeEndingEngineScript = preload("res://core/free_mode/free_mode_ending_engine.gd")
const FreeModeTwistsSystemScript = preload("res://core/free_mode/free_mode_twists_system.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")

const BASE_TEX_PATH: String = "res://assets/map/world_base.png"
const BORDER_TEX_PATH: String = "res://assets/map/world_borders.png"
const FREE_ID_TEX_PATH: String = "res://assets/map/free_mode_id_map.png"
const FREE_HITGRID_PATH: String = "res://assets/map/free_mode_hitgrid.bin"
const FREE_ANCHORS_PATH: String = "res://assets/map/free_mode_anchors.json"
const FREE_SHADER_PATH: String = "res://scenes/map/free_mode_cartographic.gdshader"

const GRID_W: int = 512
const GRID_H: int = 256
const MAX_MAP_NATIONS: int = 40

const TABS_SPEC: Array = [
	{"id": "map", "label": "MAPA", "icon": "res://assets/icons/nav_map.svg"},
	{"id": "cabinet", "label": "GABINETE", "icon": "res://assets/icons/nav_cabinet.svg"},
	{"id": "country", "label": "PAÍS", "icon": "res://assets/icons/nav_country.svg"},
	{"id": "workshop", "label": "OFICINA", "icon": "res://assets/icons/nav_workshop.svg"}
]

var state: RefCounted
var catalog: RefCounted
var selected_territory_id: String = "bra"
var active_tab: String = "map"
var _audio_mgr: RefCounted

var _hitgrid: PackedByteArray = PackedByteArray()
var _anchors: Dictionary = {}
var _idx_to_id: Dictionary = {}
var _pulse_time: float = 0.0
var _sheet_expanded: bool = false
var _sheet_expand_ratio: float = 0.0
var _sheet_target_ratio: float = 0.0
var _sheet_manual_hold: bool = false
var _sheet_drag_active: bool = false
var _sheet_drag_start_y: float = 0.0
var _sheet_drag_start_ratio: float = 0.0
var _sheet_grabber_hint: Label
var _war_alert_banner: PanelContainer
var _war_alert_vbox: VBoxContainer
var _clock_paused: bool = true
var _active_speed: int = 1
var _week_accum_sec: float = 0.0
var _is_muted: bool = false

# Map SubViewport + Living 3D Routes Layer + Screen-Space Labels Layer
var _map_vpc: SubViewportContainer
var _map_vp: SubViewport
var _ocean_backdrop: ColorRect
var _map_sprite: Sprite2D
var _map_shader_mat: ShaderMaterial
var _camera: Camera2D
var _living_layer: CanvasLayer
var _living_vpc: SubViewportContainer
var _living_vp: SubViewport
var _living_3d: Node3D
var _labels_layer: CanvasLayer
var _labels_root: Control
var _country_pills: Dictionary = {}

# TopHUD (Story-Mode Parity in Blue Theme)
var _top_panel: PanelContainer
var _top_safe_margin: MarginContainer
var _hud_title_lbl: Label
var _hud_turn_lbl: Label
var _pause_btn: Button
var _speed_btn: Button
var _week_lbl: Label
var _week_bar: GradientProgressBar
var _mute_btn: Button
var _kpi_terr_lbl: Label
var _kpi_cash_lbl: Label
var _kpi_legit_lbl: Label
var _kpi_fear_lbl: Label

# Stage between TopHUD and BottomNav
var _stage: Control
var _map_overlay_vbox: VBoxContainer
var _map_touch_spacer: Control
var _resource_strip_hbox: HBoxContainer
var _proposals_btn: Button
var _intrigue_btn: Button
var _force_sidebar_vbox: VBoxContainer
var _force_sidebar_buttons: Dictionary = {}
var _force_sidebar_counts: Dictionary = {}
var _force_sidebar_icons: Dictionary = {}
var _drawer_panel: PanelContainer
var _drawer_scroll: ScrollContainer
var _drawer_content: VBoxContainer
var _feedback_lbl: Label

# Real Story-Mode Parity Tabs: CabinetTab, Country Panel, WorkshopTab (with 3D Hangar!)
var _cabinet_tab: Control
var _country_tab_panel: PanelContainer
var _country_box: VBoxContainer
var _workshop_tab: Control

# BottomNav (Story-Mode Parity in Blue Theme)
var _bottom_nav: PanelContainer
var _bottom_safe_margin: MarginContainer
var _nav_buttons: Dictionary = {}
var _nav_indicators: Dictionary = {}
var _nav_icons: Dictionary = {}
var _nav_labels: Dictionary = {}
var _next_turn_btn: Button

# Overlays (ForceInspectorDrawer, TurnReportModal, FreeEventModal, Proposals, Bastidores, Metric Popover, Commander Help)
var _force_inspector_drawer: ColorRect
var _turn_report_modal: ColorRect
var _free_event_modal: ColorRect
var _free_event_box: VBoxContainer
var _free_ending_modal: ColorRect
var _free_ending_box: VBoxContainer
var _recorded_free_endings_keys: Dictionary = {}
var _proposals_modal: ColorRect
var _proposals_box: VBoxContainer
var _intrigue_modal: ColorRect
var _intrigue_box: VBoxContainer
var _intrigue_a: String = "sen"
var _intrigue_b: String = "esp"
var _metric_popover_backdrop: ColorRect
var _metric_popover_card: PanelContainer
var _metric_popover_icon: TextureRect
var _metric_popover_title: Label
var _metric_popover_stat: Label
var _metric_popover_body: Label
var _metric_popover_tip: Label
var _pause_menu_modal: ColorRect
var _pause_menu_card: PanelContainer
var _pause_menu_subtitle_lbl: Label
var _help_sheet: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	visible = false
	_load_free_map_assets()
	_build_ui()
	resized.connect(_layout_shell)
	call_deferred("_layout_shell")


func _load_free_map_assets() -> void:
	if FileAccess.file_exists(FREE_HITGRID_PATH):
		_hitgrid = FileAccess.get_file_as_bytes(FREE_HITGRID_PATH)
	if FileAccess.file_exists(FREE_ANCHORS_PATH):
		var f: FileAccess = FileAccess.open(FREE_ANCHORS_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				_anchors = ((parsed as Dictionary).get("countries", {}) as Dictionary).duplicate(true)
				for cid_v: Variant in _anchors.keys():
					var cid: String = str(cid_v)
					var idx: int = int((_anchors[cid] as Dictionary).get("index", 0))
					if idx > 0:
						_idx_to_id[idx] = cid


func _build_ui() -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	# -------------------------------------------------------------------------
	# LAYER 0: FULLSCREEN CARTOGRAPHIC MAP + 3D LIVING ROUTES LAYER
	# -------------------------------------------------------------------------
	_map_vpc = SubViewportContainer.new()
	_map_vpc.name = "FreeModeMapViewport"
	_map_vpc.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_map_vpc.stretch = true
	_map_vpc.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_vpc.gui_input.connect(_on_map_gui_input)
	add_child(_map_vpc)

	_map_vp = SubViewport.new()
	_map_vp.handle_input_locally = false
	_map_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_map_vpc.add_child(_map_vp)

	var map_root: Node2D = Node2D.new()
	_map_vp.add_child(map_root)

	_ocean_backdrop = ColorRect.new()
	_ocean_backdrop.name = "FreeOceanBackdrop"
	_ocean_backdrop.position = Vector2(-2048.0, -2048.0)
	_ocean_backdrop.size = Vector2(6144.0, 5120.0)
	_ocean_backdrop.z_index = -5
	_ocean_backdrop.color = HollowayThemeScript.BG_OCEAN
	_ocean_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_root.add_child(_ocean_backdrop)

	_map_sprite = Sprite2D.new()
	_map_sprite.centered = false
	_map_sprite.position = Vector2.ZERO
	_map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var base_tex: Texture2D = ResourceCacheScript.get_texture(BASE_TEX_PATH)
	if base_tex != null:
		_map_sprite.texture = base_tex
		if base_tex.get_width() > 0 and base_tex.get_height() > 0:
			_map_sprite.scale = Vector2(2048.0 / float(base_tex.get_width()), 1024.0 / float(base_tex.get_height()))
	var sh: Shader = ResourceCacheScript.get_shader(FREE_SHADER_PATH)
	if sh != null:
		_map_shader_mat = ShaderMaterial.new()
		_map_shader_mat.shader = sh
		var id_t: Texture2D = ResourceCacheScript.get_texture(FREE_ID_TEX_PATH)
		var brd_t: Texture2D = ResourceCacheScript.get_texture(BORDER_TEX_PATH)
		if id_t != null:
			_map_shader_mat.set_shader_parameter("id_tex", id_t)
		if brd_t != null:
			_map_shader_mat.set_shader_parameter("border_tex", brd_t)
		_map_shader_mat.set_shader_parameter("accent_color", pal["accent"] as Color)
		_map_shader_mat.set_shader_parameter("danger_color", pal["danger"] as Color)
		_map_sprite.material = _map_shader_mat
	map_root.add_child(_map_sprite)

	_camera = CartographicCameraScript.new()
	_camera.map_tapped.connect(_on_map_pixel_tapped)
	_camera.map_drag_started.connect(func() -> void:
		if _sheet_expand_ratio > 0.02 or _sheet_target_ratio > 0.02:
			_sheet_manual_hold = false
			set_sheet_expand_ratio(0.0, false)
	)
	_camera.camera_updated.connect(_on_camera_updated)
	map_root.add_child(_camera)

	# Layer 2 inside SubViewport: 3D Living Map (Trade Ships, Passenger/Cargo Planes, Diplomatic Flights, War Routes & Troops!)
	_living_layer = CanvasLayer.new()
	_living_layer.name = "FreeModeLiving3DLayer"
	_living_layer.layer = 2
	map_root.add_child(_living_layer)

	_living_vpc = SubViewportContainer.new()
	_living_vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_living_vpc.stretch = true
	_living_vpc.stretch_shrink = 2
	_living_vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_living_layer.add_child(_living_vpc)

	_living_vp = SubViewport.new()
	_living_vp.own_world_3d = true
	_living_vp.transparent_bg = true
	_living_vp.handle_input_locally = false
	_living_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_living_vpc.add_child(_living_vp)

	_living_3d = FreeModeLivingMap3DScript.new()
	_living_3d.name = "FreeModeLivingMap3D"
	_living_3d.call("set_anchors", _anchors)
	_living_vp.add_child(_living_3d)

	# Layer 4 inside SubViewport: Crisp Country Name Labels ABOVE 3D units!
	_labels_layer = CanvasLayer.new()
	_labels_layer.name = "FreeModeLabelsLayer"
	_labels_layer.layer = 4
	map_root.add_child(_labels_layer)

	_labels_root = Control.new()
	_labels_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels_layer.add_child(_labels_root)

	# -------------------------------------------------------------------------
	# LAYER 1A: TOP HUD (IDENTICAL STRUCTURE TO STORY MODE IN BLUE THEME)
	# -------------------------------------------------------------------------
	_top_panel = PanelContainer.new()
	_top_panel.name = "FreeModeTopHud"
	_top_panel.custom_minimum_size = Vector2(0, 178)
	_top_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 0, 0, 0, 0.90))
	add_child(_top_panel)

	_top_safe_margin = MarginContainer.new()
	_top_safe_margin.add_theme_constant_override("margin_left", 24)
	_top_safe_margin.add_theme_constant_override("margin_right", 24)
	_top_safe_margin.add_theme_constant_override("margin_top", 14)
	_top_safe_margin.add_theme_constant_override("margin_bottom", 12)
	_top_panel.add_child(_top_safe_margin)

	var hud_v: VBoxContainer = VBoxContainer.new()
	hud_v.add_theme_constant_override("separation", 8)
	_top_safe_margin.add_child(hud_v)

	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	hud_v.add_child(row1)

	_hud_title_lbl = Label.new()
	_hud_title_lbl.name = "FreeModeHudTitle"
	_hud_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hud_title_lbl.add_theme_font_size_override("font_size", 28)
	_hud_title_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		_hud_title_lbl.add_theme_font_override("font", disp_f)
	row1.add_child(_hud_title_lbl)

	_hud_turn_lbl = Label.new()
	_hud_turn_lbl.add_theme_font_size_override("font_size", 24)
	_hud_turn_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if mono_f != null:
		_hud_turn_lbl.add_theme_font_override("font", mono_f)
	row1.add_child(_hud_turn_lbl)

	var top_help_btn: Button = Button.new()
	top_help_btn.name = "FreeModeTopHelpButton"
	top_help_btn.tooltip_text = "Comandante de Estado — Explicação do Modo Livre"
	top_help_btn.custom_minimum_size = Vector2(62, 58)
	top_help_btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_secondary(top_help_btn, 3, pal["accent"] as Color, pal["accent"] as Color, 6, 6, 12)
	IconRegistryScript.apply_button_icon(top_help_btn, "help", pal["accent"] as Color, true, 28)
	top_help_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	top_help_btn.pressed.connect(func() -> void: _request_advisor_or_sheet(active_tab))
	row1.add_child(top_help_btn)

	_mute_btn = Button.new()
	_mute_btn.name = "FreeModeMuteBtn"
	_mute_btn.custom_minimum_size = Vector2(62, 58)
	_mute_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_tertiary(_mute_btn, pal["text_secondary"] as Color, 6, 6, 12)
	IconRegistryScript.apply_button_icon(_mute_btn, "sound_on", pal["text_secondary"] as Color, true, 28)
	_mute_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	_mute_btn.pressed.connect(_on_toggle_mute)
	row1.add_child(_mute_btn)

	var menu_btn: Button = Button.new()
	menu_btn.name = "FreeModeMenuButton"
	menu_btn.text = "MENU"
	menu_btn.tooltip_text = "Abrir menu da partida (Continuar, Conselheiro, Configurações, Salvar e Sair)"
	menu_btn.custom_minimum_size = Vector2(106, 60)
	menu_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(menu_btn, 3, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 8, 6, 12)
	menu_btn.pressed.connect(open_pause_menu)
	row1.add_child(menu_btn)

	# Row 2: Weekly Clock Controls (Play/Pause + 1x/5x/10x + Weekly Progress Bar)
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	hud_v.add_child(row2)

	_pause_btn = Button.new()
	_pause_btn.name = "FreeModePauseBtn"
	_pause_btn.text = "PAUSADO"
	_pause_btn.custom_minimum_size = Vector2(182, 58)
	_pause_btn.add_theme_font_size_override("font_size", 22)
	if disp_f != null:
		_pause_btn.add_theme_font_override("font", disp_f)
	_pause_btn.pressed.connect(_on_pause_toggled)
	row2.add_child(_pause_btn)

	_speed_btn = Button.new()
	_speed_btn.name = "FreeModeSpeedBtn"
	_speed_btn.text = "1x"
	_speed_btn.custom_minimum_size = Vector2(104, 58)
	_speed_btn.add_theme_font_size_override("font_size", 23)
	if mono_f != null:
		_speed_btn.add_theme_font_override("font", mono_f)
	_speed_btn.pressed.connect(_on_speed_toggled)
	row2.add_child(_speed_btn)

	var wk_col: VBoxContainer = VBoxContainer.new()
	wk_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wk_col.alignment = BoxContainer.ALIGNMENT_CENTER
	wk_col.add_theme_constant_override("separation", 4)
	row2.add_child(wk_col)

	_week_lbl = Label.new()
	_week_lbl.text = "SEM 01/12 · PAUSADO"
	_week_lbl.add_theme_font_size_override("font_size", 22)
	_week_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_week_lbl.add_theme_font_override("font", mono_f)
	wk_col.add_child(_week_lbl)

	_week_bar = GradientProgressBarScript.new().setup(1.0, 12.0, "cyan", -1.0, 10.0)
	wk_col.add_child(_week_bar)

	# Row 3: 4 Clean Clickable KPI Cards (Territórios, Caixa, Legitimidade, Temor — toque para explicação!)
	var row3: HBoxContainer = HBoxContainer.new()
	row3.add_theme_constant_override("separation", 8)
	hud_v.add_child(row3)

	_kpi_terr_lbl = _make_kpi_chip(row3, "territories", "globe", "1/40", pal["accent"] as Color, mono_f)
	_kpi_cash_lbl = _make_kpi_chip(row3, "treasury", "treasury", "$ 0M", pal["ok"] as Color, mono_f)
	_kpi_legit_lbl = _make_kpi_chip(row3, "legitimacy", "approval", "72%", pal["accent_secondary"] as Color, mono_f)
	_kpi_fear_lbl = _make_kpi_chip(row3, "fear", "tension", "12", pal["warn"] as Color, mono_f)

	# -------------------------------------------------------------------------
	# LAYER 1B: STAGE (BETWEEN TOP HUD AND BOTTOM NAV)
	# -------------------------------------------------------------------------
	_stage = Control.new()
	_stage.name = "FreeModeStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	# TAB 1: MAP OVERLAY (Resource Strip + Propostas/Bastidores + Right Force Sidebar + Expandable Drawer)
	_map_overlay_vbox = VBoxContainer.new()
	_map_overlay_vbox.name = "FreeModeMapOverlay"
	_map_overlay_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_theme_constant_override("separation", 8)
	_stage.add_child(_map_overlay_vbox)

	var top_strip_margin: MarginContainer = MarginContainer.new()
	top_strip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_strip_margin.add_theme_constant_override("margin_left", 20)
	top_strip_margin.add_theme_constant_override("margin_right", 20)
	top_strip_margin.add_theme_constant_override("margin_top", 8)
	_map_overlay_vbox.add_child(top_strip_margin)

	var strip_col: VBoxContainer = VBoxContainer.new()
	strip_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_col.add_theme_constant_override("separation", 8)
	top_strip_margin.add_child(strip_col)

	var res_panel: PanelContainer = PanelContainer.new()
	res_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	res_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 14, 8, 6, 0.84))
	strip_col.add_child(res_panel)

	_resource_strip_hbox = HBoxContainer.new()
	_resource_strip_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_resource_strip_hbox.add_theme_constant_override("separation", 6)
	res_panel.add_child(_resource_strip_hbox)

	var quick_dip_row: HBoxContainer = HBoxContainer.new()
	quick_dip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quick_dip_row.add_theme_constant_override("separation", 10)
	strip_col.add_child(quick_dip_row)

	_proposals_btn = Button.new()
	_proposals_btn.name = "FreeModeProposalsBtn"
	_proposals_btn.text = "PROPOSTAS (0)"
	_proposals_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_proposals_btn.custom_minimum_size = Vector2(0, 72)
	_proposals_btn.add_theme_font_size_override("font_size", 23)
	if disp_f != null:
		_proposals_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_proposals_btn, 3, pal["ok"] as Color, pal["text_primary"] as Color, 10, 6, 14)
	IconRegistryScript.apply_button_icon(_proposals_btn, "handshake", pal["ok"] as Color)
	_proposals_btn.pressed.connect(_open_proposals_modal)
	quick_dip_row.add_child(_proposals_btn)

	_intrigue_btn = Button.new()
	_intrigue_btn.name = "FreeModeIntrigueBtn"
	_intrigue_btn.text = "BASTIDORES"
	_intrigue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intrigue_btn.custom_minimum_size = Vector2(0, 72)
	_intrigue_btn.add_theme_font_size_override("font_size", 23)
	if disp_f != null:
		_intrigue_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_intrigue_btn, 3, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 10, 6, 14)
	IconRegistryScript.apply_button_icon(_intrigue_btn, "spy", pal["accent_secondary"] as Color)
	_intrigue_btn.pressed.connect(_open_intrigue_modal)
	quick_dip_row.add_child(_intrigue_btn)

	# Banner Tático de Alerta de Invasão (visível sempre que o jogador estiver INVADINDO ou SENDO INVADIDO)
	_war_alert_banner = PanelContainer.new()
	_war_alert_banner.name = "FreeModeActiveWarBanner"
	_war_alert_banner.visible = false
	_war_alert_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_war_alert_banner.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 16, 14, 10, 0.94, pal["danger"] as Color))
	strip_col.add_child(_war_alert_banner)

	_war_alert_vbox = VBoxContainer.new()
	_war_alert_vbox.add_theme_constant_override("separation", 6)
	_war_alert_banner.add_child(_war_alert_vbox)

	_map_touch_spacer = Control.new()
	_map_touch_spacer.name = "FreeMapTouchSpacer"
	_map_touch_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_child(_map_touch_spacer)

	# 4-Button Right-Edge Quick Force Sidebar (Identical to Story Mode: Tanques, Aviões, Navios, Tropas!)
	_force_sidebar_vbox = VBoxContainer.new()
	_force_sidebar_vbox.name = "FreeForceSidebarVBox"
	_force_sidebar_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_force_sidebar_vbox.add_theme_constant_override("separation", 8)
	_map_touch_spacer.add_child(_force_sidebar_vbox)
	_build_force_sidebar_buttons()

	# Expandable Bottom Territory Drawer
	var drawer_margin: MarginContainer = MarginContainer.new()
	drawer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawer_margin.add_theme_constant_override("margin_left", 20)
	drawer_margin.add_theme_constant_override("margin_right", 20)
	drawer_margin.add_theme_constant_override("margin_bottom", 10)
	_map_overlay_vbox.add_child(drawer_margin)

	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "FreeModeTerritoryDrawer"
	_drawer_panel.clip_contents = true
	_drawer_panel.custom_minimum_size = Vector2(0, 350)
	_drawer_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 20, 18, 14, 0.92, pal["accent"] as Color))
	drawer_margin.add_child(_drawer_panel)

	var d_outer: VBoxContainer = VBoxContainer.new()
	d_outer.add_theme_constant_override("separation", 8)
	_drawer_panel.add_child(d_outer)

	var d_hdr: HBoxContainer = HBoxContainer.new()
	d_hdr.add_theme_constant_override("separation", 8)
	d_outer.add_child(d_hdr)

	# Alça de arraste/rolagem progressiva (substitui o antigo botão "EXPANDIR PAINEL")
	var grabber_zone: Control = Control.new()
	grabber_zone.name = "FreeModeSheetGrabber"
	grabber_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grabber_zone.custom_minimum_size = Vector2(0, 56)
	grabber_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	grabber_zone.gui_input.connect(_on_sheet_grabber_input)
	d_hdr.add_child(grabber_zone)

	var grab_vbox: VBoxContainer = VBoxContainer.new()
	grab_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grab_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	grab_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grab_vbox.add_theme_constant_override("separation", 5)
	grabber_zone.add_child(grab_vbox)

	var grab_pill: PanelContainer = PanelContainer.new()
	grab_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grab_pill.custom_minimum_size = Vector2(92, 8)
	grab_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gp_sb: StyleBoxFlat = StyleBoxFlat.new()
	gp_sb.bg_color = Color(0.75, 0.90, 1.0, 0.48)
	gp_sb.set_corner_radius_all(4)
	grab_pill.add_theme_stylebox_override("panel", gp_sb)
	grab_vbox.add_child(grab_pill)

	_sheet_grabber_hint = Label.new()
	_sheet_grabber_hint.name = "FreeModeSheetGrabberHint"
	_sheet_grabber_hint.text = "Role para expandir o painel"
	_sheet_grabber_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sheet_grabber_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet_grabber_hint.add_theme_font_size_override("font_size", 22)
	_sheet_grabber_hint.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	grab_vbox.add_child(_sheet_grabber_hint)

	var z_out_b: Button = Button.new()
	z_out_b.text = "−"
	z_out_b.custom_minimum_size = Vector2(64, 60)
	z_out_b.add_theme_font_size_override("font_size", 28)
	UIFxScript.style_secondary(z_out_b, 3, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 6, 4, 10)
	z_out_b.pressed.connect(func() -> void:
		if _camera != null:
			_camera.call("step_zoom", 1.2)
	)
	d_hdr.add_child(z_out_b)

	var z_in_b: Button = Button.new()
	z_in_b.text = "+"
	z_in_b.custom_minimum_size = Vector2(64, 60)
	z_in_b.add_theme_font_size_override("font_size", 28)
	UIFxScript.style_secondary(z_in_b, 3, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 6, 4, 10)
	z_in_b.pressed.connect(func() -> void:
		if _camera != null:
			_camera.call("step_zoom", -1.2)
	)
	d_hdr.add_child(z_in_b)

	var rec_b: Button = Button.new()
	rec_b.name = "FreeModeRecenterBtn"
	rec_b.tooltip_text = "Centralizar na sua nação"
	rec_b.custom_minimum_size = Vector2(64, 60)
	rec_b.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(rec_b, 3, pal["accent"] as Color, pal["accent"] as Color, 6, 6, 10)
	IconRegistryScript.apply_button_icon(rec_b, "globe", pal["accent"] as Color, true, 28)
	rec_b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	rec_b.pressed.connect(func() -> void:
		if state != null:
			selected_territory_id = state.player_country_id
			_focus_territory(selected_territory_id, false)
			refresh_all()
	)
	d_hdr.add_child(rec_b)

	_feedback_lbl = Label.new()
	_feedback_lbl.name = "FreeModeFeedbackLabel"
	_feedback_lbl.visible = false
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 22)
	_feedback_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	d_outer.add_child(_feedback_lbl)

	_drawer_scroll = ScrollContainer.new()
	_drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_drawer_scroll, 14)
	var vbar: VScrollBar = _drawer_scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.value_changed.connect(_on_drawer_scroll_changed)
	d_outer.add_child(_drawer_scroll)

	_drawer_content = VBoxContainer.new()
	_drawer_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_content.add_theme_constant_override("separation", 10)
	_drawer_scroll.add_child(_drawer_content)

	# TAB 2: REAL STORY-MODE CabinetTab (styled automatically in Era 3 Blue palette!)
	_cabinet_tab = CabinetTabScript.new()
	_cabinet_tab.name = "FreeModeCabinetTab"
	_cabinet_tab.visible = false
	_cabinet_tab.minister_appointed.connect(_on_minister_appointed)
	_cabinet_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _request_advisor_or_sheet("cabinet"))
	_stage.add_child(_cabinet_tab)

	# TAB 3: PAÍS (Full Budget + Live Economic Forecast + Oil Industry + Global Market + Active Treaties)
	_country_tab_panel = _build_tab_panel("FreeModeCountryTab")
	_country_box = _country_tab_panel.get_meta("content_box") as VBoxContainer
	_stage.add_child(_country_tab_panel)

	# TAB 4: REAL STORY-MODE WorkshopTab (Full 3D Hangar, 144 Parts, Ships/Planes/Tanks, Lifecycle & Auto-Production!)
	_workshop_tab = WorkshopTabScript.new()
	_workshop_tab.name = "FreeModeWorkshopTab"
	_workshop_tab.visible = false
	_workshop_tab.part_unlock_requested.connect(_on_part_unlock)
	_workshop_tab.vehicle_blueprint_create_requested.connect(_on_vehicle_blueprint_create)
	_workshop_tab.production_start_requested.connect(_on_production_start)
	_workshop_tab.production_pause_toggled.connect(_on_production_pause_toggled)
	_workshop_tab.production_cancel_requested.connect(_on_production_cancel)
	_workshop_tab.blueprint_archive_toggled.connect(_on_blueprint_archive_toggled)
	_workshop_tab.units_retire_requested.connect(_on_units_retire)
	_workshop_tab.units_export_requested.connect(_on_units_export)
	_workshop_tab.auto_production_changed.connect(_on_auto_production_changed)
	_workshop_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _request_advisor_or_sheet("workshop"))
	_stage.add_child(_workshop_tab)
	if _workshop_tab.has_method("set_hangar_active"):
		_workshop_tab.call("set_hangar_active", false)

	# -------------------------------------------------------------------------
	# LAYER 1C: BOTTOM NAV (IDENTICAL TO STORY MODE IN BLUE THEME)
	# -------------------------------------------------------------------------
	_bottom_nav = PanelContainer.new()
	_bottom_nav.name = "FreeModeBottomNav"
	_bottom_nav.custom_minimum_size = Vector2(0, 148)
	_bottom_nav.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 0, 0, 0, 0.92))
	add_child(_bottom_nav)

	_bottom_safe_margin = MarginContainer.new()
	_bottom_safe_margin.add_theme_constant_override("margin_left", 20)
	_bottom_safe_margin.add_theme_constant_override("margin_right", 20)
	_bottom_safe_margin.add_theme_constant_override("margin_top", 10)
	_bottom_safe_margin.add_theme_constant_override("margin_bottom", 12)
	_bottom_nav.add_child(_bottom_safe_margin)

	var nav_row: HBoxContainer = HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 10)
	_bottom_safe_margin.add_child(nav_row)

	var tabs_hbox: HBoxContainer = HBoxContainer.new()
	tabs_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_hbox.add_theme_constant_override("separation", 6)
	nav_row.add_child(tabs_hbox)

	for t_v: Variant in TABS_SPEC:
		var td: Dictionary = t_v as Dictionary
		var tid: String = str(td["id"])
		var btn: Button = Button.new()
		btn.name = "FreeNavTab_%s" % tid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 118)
		btn.add_theme_font_size_override("font_size", 24)
		UIFxScript.style_tertiary(btn, pal["text_secondary"] as Color, 4, 4, 14)
		btn.pressed.connect(func() -> void: _select_tab(tid))
		tabs_hbox.add_child(btn)
		_nav_buttons[tid] = btn

		var sv: VBoxContainer = VBoxContainer.new()
		sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 5)
		btn.add_child(sv)

		var ind: ColorRect = ColorRect.new()
		ind.custom_minimum_size = Vector2(0, 4)
		ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv.add_child(ind)
		_nav_indicators[tid] = ind

		var ic: TextureRect = TextureRect.new()
		ic.custom_minimum_size = Vector2(34, 34)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic_t: Texture2D = ResourceCacheScript.get_texture(str(td["icon"]))
		if ic_t != null:
			ic.texture = ic_t
		sv.add_child(ic)
		_nav_icons[tid] = ic

		var lb: Label = Label.new()
		lb.text = str(td["label"])
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			lb.add_theme_font_override("font", disp_f)
		sv.add_child(lb)
		_nav_labels[tid] = lb

	_next_turn_btn = Button.new()
	_next_turn_btn.name = "FreeModeNextTurnBtn"
	_next_turn_btn.text = "AVANÇAR\nTURNO"
	_next_turn_btn.custom_minimum_size = Vector2(246, 118)
	_next_turn_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		_next_turn_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_next_turn_btn, 3, pal["accent"] as Color, true, 12, 10, 16)
	_next_turn_btn.pressed.connect(_on_next_turn_pressed)
	nav_row.add_child(_next_turn_btn)

	# -------------------------------------------------------------------------
	# LAYER 2: REAL STORY-MODE MODALS + FREE-MODE MODALS
	# -------------------------------------------------------------------------
	_force_inspector_drawer = ForceInspectorDrawerScript.new()
	_force_inspector_drawer.name = "FreeModeForceInspector"
	_force_inspector_drawer.produce_blueprint_requested.connect(_on_production_start)
	_force_inspector_drawer.pause_order_requested.connect(_on_production_pause_toggled)
	_force_inspector_drawer.cancel_order_requested.connect(_on_production_cancel)
	_force_inspector_drawer.retire_units_requested.connect(_on_units_retire)
	_force_inspector_drawer.export_units_requested.connect(_on_units_export)
	_force_inspector_drawer.mobilize_division_requested.connect(_on_mobilize_division)
	_force_inspector_drawer.auto_recruit_changed.connect(_on_auto_recruit_changed)
	_force_inspector_drawer.open_workshop_requested.connect(func(vtype: String) -> void:
		_select_tab("workshop")
		if _workshop_tab != null and not vtype.is_empty():
			_workshop_tab.call("_select_vehicle", vtype)
	)
	add_child(_force_inspector_drawer)

	_turn_report_modal = TurnReportModalScript.new()
	_turn_report_modal.name = "FreeModeTurnReportModal"
	_turn_report_modal.closed.connect(_present_pending_free_event_if_any)
	add_child(_turn_report_modal)

	_build_free_event_modal(pal, disp_f)
	_build_free_ending_modal(pal, disp_f)
	_build_proposals_modal(pal, disp_f)
	_build_intrigue_modal(pal, disp_f)
	_build_metric_popover(pal, disp_f, mono_f)
	_build_pause_menu_modal(pal, disp_f, mono_f)

	_help_sheet = HelpBottomSheetScript.new()
	_help_sheet.name = "FreeModeCommanderHelp"
	add_child(_help_sheet)


func _build_force_sidebar_buttons() -> void:
	if _force_sidebar_vbox == null:
		return
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var items: Array = [
		{"id": "tank", "icon": "tank", "tip": "Tanques em serviço e produção"},
		{"id": "aircraft", "icon": "aircraft", "tip": "Aviões em serviço e produção"},
		{"id": "ship", "icon": "ship", "tip": "Navios em serviço e produção"},
		{"id": "troops", "icon": "infantry", "tip": "Divisões e auto-recrutamento seguro"}
	]
	for it_v: Variant in items:
		var it: Dictionary = it_v as Dictionary
		var cid: String = str(it["id"])
		var btn: Button = Button.new()
		btn.name = "FreeForceSidebarBtn_%s" % cid
		btn.tooltip_text = str(it["tip"])
		btn.custom_minimum_size = Vector2(90, 76)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.add_theme_font_size_override("font_size", 22)
		var sb: StyleBoxFlat = HollowayThemeScript.make_floating_glass(3, 14, 6, 6, 0.86)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)

		var col: VBoxContainer = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		btn.add_child(col)

		var ic: TextureRect = IconRegistryScript.make_icon_rect(str(it["icon"]), 28, HollowayThemeScript.get_era_palette(3)["accent"] as Color)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(ic)
		_force_sidebar_icons[cid] = ic

		var cnt_lbl: Label = Label.new()
		cnt_lbl.text = "0"
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt_lbl.add_theme_font_size_override("font_size", 22)
		cnt_lbl.add_theme_color_override("font_color", Color.WHITE)
		if mono_f != null:
			cnt_lbl.add_theme_font_override("font", mono_f)
		col.add_child(cnt_lbl)
		_force_sidebar_counts[cid] = cnt_lbl

		var captured_cid: String = cid
		btn.pressed.connect(func() -> void:
			if state != null and _force_inspector_drawer != null:
				state.sync_views()
				_force_inspector_drawer.call("open_for_category", captured_cid, state, catalog, _audio_mgr)
		)
		_force_sidebar_vbox.add_child(btn)
		_force_sidebar_buttons[cid] = btn


func _layout_force_sidebar() -> void:
	if _force_sidebar_vbox == null or _map_touch_spacer == null:
		return
	var sp_sz: Vector2 = _map_touch_spacer.size
	if sp_sz.x < 120.0 or sp_sz.y < 120.0:
		return
	var max_avail_h: float = maxf(240.0, sp_sz.y - 16.0)
	var btn_h: float = clampf(floorf((max_avail_h - 24.0) / 4.0), 62.0, 80.0)
	for cid: String in _force_sidebar_buttons.keys():
		(_force_sidebar_buttons[cid] as Button).custom_minimum_size = Vector2(90.0, btn_h)
	var total_h: float = btn_h * 4.0 + 24.0
	_force_sidebar_vbox.size = Vector2(90.0, total_h)
	_force_sidebar_vbox.position = Vector2(sp_sz.x - 108.0, maxf(8.0, (sp_sz.y - total_h) * 0.5))


func _refresh_force_sidebar() -> void:
	if state == null or _force_sidebar_vbox == null:
		return
	state.sync_views()
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var acc: Color = pal["accent"] as Color
	var ok_c: Color = pal["ok"] as Color
	var gsum: Dictionary = ProductionPlannerScript.compute_global_summary(state)
	var srv: Dictionary = gsum.get("service_by_type", {}) as Dictionary
	var q_t: Dictionary = gsum.get("queued_by_type", {}) as Dictionary
	var vals: Dictionary = {
		"tank": int(srv.get("tank", 0)),
		"aircraft": int(srv.get("aircraft", 0)),
		"ship": int(srv.get("ship", 0)),
		"troops": int(state.nation.get("divisions", 0))
	}
	for cid: String in _force_sidebar_buttons.keys():
		var b: Button = _force_sidebar_buttons[cid] as Button
		var ic: TextureRect = _force_sidebar_icons[cid] as TextureRect
		var lbl: Label = _force_sidebar_counts[cid] as Label
		var active_q: bool = (int(q_t.get(cid, 0)) > 0) if cid != "troops" else bool(state.auto_recruit_config.get("enabled", false))
		var tint: Color = ok_c if active_q else acc
		var sb: StyleBoxFlat = HollowayThemeScript.make_floating_glass(3, 14, 6, 6, 0.86, tint if active_q else Color(0, 0, 0, 0))
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		ic.modulate = tint
		lbl.text = "%d" % int(vals.get(cid, 0))
		lbl.add_theme_color_override("font_color", ok_c if active_q else Color.WHITE)
	if _force_inspector_drawer != null:
		_force_inspector_drawer.call("refresh_if_open", state, catalog)
	_layout_force_sidebar()


func _make_kpi_chip(parent: HBoxContainer, metric_key: String, icon_key: String, init_txt: String, col: Color, mono_f: Font) -> Label:
	var btn: Button = Button.new()
	btn.name = "FreeKpiBtn_%s" % metric_key
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 50)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 24)
	var sb_n: StyleBoxFlat = HollowayThemeScript.make_floating_glass(3, 12, 8, 6, 0.80)
	var sb_h: StyleBoxFlat = HollowayThemeScript.make_floating_glass(3, 12, 8, 6, 0.90, col)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	var cap_key: String = metric_key
	btn.pressed.connect(func() -> void: _open_metric_popover(cap_key))
	parent.add_child(btn)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	btn.add_child(hb)

	var ic: TextureRect = IconRegistryScript.make_icon_rect(icon_key, 24, col)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)

	var lbl: Label = Label.new()
	lbl.text = init_txt
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	if mono_f != null:
		lbl.add_theme_font_override("font", mono_f)
	hb.add_child(lbl)
	return lbl


func _build_tab_panel(node_name: String) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.name = node_name
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.visible = false
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	pc.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 0, 20, 16, 0.96, pal["base"] as Color))

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(sc, 14)
	pc.add_child(sc)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	sc.add_child(vb)

	pc.set_meta("scroll", sc)
	pc.set_meta("content_box", vb)
	return pc


func _build_free_event_modal(pal: Dictionary, disp_f: Font) -> void:
	_free_event_modal = ColorRect.new()
	_free_event_modal.name = "FreeModeEventModal"
	_free_event_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_free_event_modal.color = Color(0.02, 0.03, 0.05, 0.90)
	_free_event_modal.visible = false
	_free_event_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_free_event_modal)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 120)
	m.add_theme_constant_override("margin_bottom", 120)
	_free_event_modal.add_child(m)

	var vc: VBoxContainer = VBoxContainer.new()
	vc.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(vc)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 22, 24, 22, 0.97, pal["accent"] as Color))
	vc.add_child(card)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 480)
	UIFxScript.configure_mobile_scroll(sc, 14)
	card.add_child(sc)

	_free_event_box = VBoxContainer.new()
	_free_event_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_event_box.add_theme_constant_override("separation", 12)
	sc.add_child(_free_event_box)
	if disp_f != null:
		_free_event_box.set_meta("disp_f", disp_f)


func _build_free_ending_modal(pal: Dictionary, disp_f: Font) -> void:
	_free_ending_modal = ColorRect.new()
	_free_ending_modal.name = "FreeModeEndingModal"
	_free_ending_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_free_ending_modal.color = Color(0.02, 0.03, 0.06, 0.92)
	_free_ending_modal.visible = false
	_free_ending_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_free_ending_modal)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 84)
	m.add_theme_constant_override("margin_bottom", 84)
	_free_ending_modal.add_child(m)

	var vc: VBoxContainer = VBoxContainer.new()
	vc.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(vc)

	var card: PanelContainer = PanelContainer.new()
	card.name = "FreeModeEndingCard"
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 22, 24, 22, 0.97, pal["accent"] as Color))
	vc.add_child(card)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 620)
	UIFxScript.configure_mobile_scroll(sc, 14)
	card.add_child(sc)

	_free_ending_box = VBoxContainer.new()
	_free_ending_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_free_ending_box.add_theme_constant_override("separation", 12)
	sc.add_child(_free_ending_box)
	if disp_f != null:
		_free_ending_box.set_meta("disp_f", disp_f)


func _build_proposals_modal(pal: Dictionary, disp_f: Font) -> void:
	_proposals_modal = ColorRect.new()
	_proposals_modal.name = "FreeModeProposalsModal"
	_proposals_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_proposals_modal.color = Color(0.02, 0.03, 0.05, 0.90)
	_proposals_modal.visible = false
	_proposals_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_proposals_modal)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 84)
	m.add_theme_constant_override("margin_bottom", 84)
	_proposals_modal.add_child(m)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 22, 22, 20, 0.97, pal["ok"] as Color))
	m.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var title: Label = Label.new()
	title.text = "PROPOSTAS DIPLOMÁTICAS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", pal["ok"] as Color)
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	hdr.add_child(title)

	var h_btn: Button = Button.new()
	h_btn.custom_minimum_size = Vector2(62, 58)
	h_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(h_btn, 3, pal["accent"] as Color, pal["accent"] as Color, 6, 6, 12)
	IconRegistryScript.apply_button_icon(h_btn, "help", pal["accent"] as Color, true, 28)
	h_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	h_btn.pressed.connect(func() -> void: _open_commander_help("proposals"))
	hdr.add_child(h_btn)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(sc, 14)
	vb.add_child(sc)

	_proposals_box = VBoxContainer.new()
	_proposals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_proposals_box.add_theme_constant_override("separation", 12)
	sc.add_child(_proposals_box)

	var close_b: Button = Button.new()
	close_b.text = "FECHAR PROPOSTAS"
	close_b.custom_minimum_size = Vector2(0, 94)
	close_b.add_theme_font_size_override("font_size", 25)
	UIFxScript.style_secondary(close_b, 3, pal["accent"] as Color, pal["text_primary"] as Color, 16, 10, 14)
	close_b.pressed.connect(func() -> void: _proposals_modal.visible = false)
	vb.add_child(close_b)


func _build_intrigue_modal(pal: Dictionary, disp_f: Font) -> void:
	_intrigue_modal = ColorRect.new()
	_intrigue_modal.name = "FreeModeIntrigueModal"
	_intrigue_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intrigue_modal.color = Color(0.02, 0.03, 0.05, 0.90)
	_intrigue_modal.visible = false
	_intrigue_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intrigue_modal)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 72)
	m.add_theme_constant_override("margin_bottom", 72)
	_intrigue_modal.add_child(m)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 22, 22, 20, 0.97, pal["accent_secondary"] as Color))
	m.add_child(card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var title: Label = Label.new()
	title.text = "BASTIDORES · INFLUENCIAR PAÍSES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	hdr.add_child(title)

	var h_btn: Button = Button.new()
	h_btn.name = "FreeModeIntrigueHelpBtn"
	h_btn.custom_minimum_size = Vector2(62, 58)
	h_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(h_btn, 3, pal["accent"] as Color, pal["accent"] as Color, 6, 6, 12)
	IconRegistryScript.apply_button_icon(h_btn, "help", pal["accent"] as Color, true, 28)
	h_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	h_btn.pressed.connect(func() -> void: _open_commander_help("intrigue"))
	hdr.add_child(h_btn)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(sc, 14)
	vb.add_child(sc)

	_intrigue_box = VBoxContainer.new()
	_intrigue_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intrigue_box.add_theme_constant_override("separation", 12)
	sc.add_child(_intrigue_box)

	var close_b: Button = Button.new()
	close_b.text = "FECHAR BASTIDORES"
	close_b.custom_minimum_size = Vector2(0, 94)
	close_b.add_theme_font_size_override("font_size", 25)
	UIFxScript.style_secondary(close_b, 3, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 16, 10, 14)
	close_b.pressed.connect(func() -> void: _intrigue_modal.visible = false)
	vb.add_child(close_b)


func _build_metric_popover(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	_metric_popover_backdrop = ColorRect.new()
	_metric_popover_backdrop.name = "FreeModeMetricPopover"
	_metric_popover_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_metric_popover_backdrop.color = Color(0.02, 0.04, 0.07, 0.62)
	_metric_popover_backdrop.visible = false
	_metric_popover_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_metric_popover_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		var tap: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
		if tap:
			_metric_popover_backdrop.visible = false
	)
	add_child(_metric_popover_backdrop)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 36)
	m.add_theme_constant_override("margin_right", 36)
	m.add_theme_constant_override("margin_top", 220)
	m.add_theme_constant_override("margin_bottom", 220)
	_metric_popover_backdrop.add_child(m)

	var holder: VBoxContainer = VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(holder)

	_metric_popover_card = PanelContainer.new()
	_metric_popover_card.name = "FreeModeMetricPopoverCard"
	_metric_popover_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_metric_popover_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 20, 22, 20, 0.97, pal["accent"] as Color))
	holder.add_child(_metric_popover_card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_metric_popover_card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)

	_metric_popover_icon = IconRegistryScript.make_icon_rect("globe", 34, pal["accent"] as Color)
	_metric_popover_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_metric_popover_icon)

	_metric_popover_title = Label.new()
	_metric_popover_title.name = "FreeModeMetricPopoverTitle"
	_metric_popover_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metric_popover_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_metric_popover_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_metric_popover_title.add_theme_font_size_override("font_size", 28)
	_metric_popover_title.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		_metric_popover_title.add_theme_font_override("font", disp_f)
	hdr.add_child(_metric_popover_title)

	var stat_box: PanelContainer = PanelContainer.new()
	stat_box.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 12, 14, 10, 0.72))
	vb.add_child(stat_box)

	_metric_popover_stat = Label.new()
	_metric_popover_stat.name = "FreeModeMetricPopoverStat"
	_metric_popover_stat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metric_popover_stat.add_theme_font_size_override("font_size", 24)
	_metric_popover_stat.add_theme_color_override("font_color", Color.WHITE)
	if mono_f != null:
		_metric_popover_stat.add_theme_font_override("font", mono_f)
	stat_box.add_child(_metric_popover_stat)

	_metric_popover_body = Label.new()
	_metric_popover_body.name = "FreeModeMetricPopoverBody"
	_metric_popover_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metric_popover_body.add_theme_font_size_override("font_size", 23)
	_metric_popover_body.add_theme_color_override("font_color", pal["text_primary"] as Color)
	vb.add_child(_metric_popover_body)

	_metric_popover_tip = Label.new()
	_metric_popover_tip.name = "FreeModeMetricPopoverTip"
	_metric_popover_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metric_popover_tip.add_theme_font_size_override("font_size", 22)
	_metric_popover_tip.add_theme_color_override("font_color", pal["ok"] as Color)
	vb.add_child(_metric_popover_tip)

	var ok_b: Button = Button.new()
	ok_b.name = "FreeModeMetricPopoverCloseBtn"
	ok_b.text = "ENTENDI"
	ok_b.custom_minimum_size = Vector2(0, 72)
	ok_b.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		ok_b.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(ok_b, 3, pal["accent"] as Color, true, 12, 8, 12)
	ok_b.pressed.connect(func() -> void: _metric_popover_backdrop.visible = false)
	vb.add_child(ok_b)


func _build_pause_menu_modal(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	_pause_menu_modal = ColorRect.new()
	_pause_menu_modal.name = "FreeModePauseMenuModal"
	_pause_menu_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu_modal.color = Color(0.015, 0.025, 0.045, 0.88)
	_pause_menu_modal.visible = false
	_pause_menu_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pause_menu_modal)

	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 40)
	m.add_theme_constant_override("margin_right", 40)
	m.add_theme_constant_override("margin_top", 80)
	m.add_theme_constant_override("margin_bottom", 80)
	_pause_menu_modal.add_child(m)

	var center_vb: VBoxContainer = VBoxContainer.new()
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(center_vb)

	_pause_menu_card = PanelContainer.new()
	_pause_menu_card.name = "FreeModePauseMenuCard"
	_pause_menu_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_menu_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_menu_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 22, 28, 26, 0.97, pal["accent"] as Color))
	center_vb.add_child(_pause_menu_card)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_pause_menu_card.add_child(vb)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	hdr.add_child(IconRegistryScript.make_icon_rect("pause", 32, pal["accent"] as Color))

	var title_lbl: Label = Label.new()
	title_lbl.name = "FreeModePauseMenuTitle"
	title_lbl.text = "MENU DA PARTIDA · MODO LIVRE"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	hdr.add_child(title_lbl)

	_pause_menu_subtitle_lbl = Label.new()
	_pause_menu_subtitle_lbl.name = "FreeModePauseMenuSubtitle"
	_pause_menu_subtitle_lbl.text = "Partida pausada · Progresso salvo localmente"
	_pause_menu_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_menu_subtitle_lbl.add_theme_font_size_override("font_size", 23)
	_pause_menu_subtitle_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		_pause_menu_subtitle_lbl.add_theme_font_override("font", mono_f)
	vb.add_child(_pause_menu_subtitle_lbl)

	vb.add_child(TacticalDividerScript.new().setup("OPÇÕES DE COMANDO", 3))

	var btn_cont: Button = Button.new()
	btn_cont.name = "FreePauseContinueBtn"
	btn_cont.text = "CONTINUAR PARTIDA"
	btn_cont.custom_minimum_size = Vector2(0, 106)
	btn_cont.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		btn_cont.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(btn_cont, 3, pal["accent"] as Color, true, 20, 14, 14)
	IconRegistryScript.apply_button_icon(btn_cont, "play", Color("#0D1014"))
	btn_cont.pressed.connect(close_pause_menu)
	vb.add_child(btn_cont)

	var btn_adv: Button = Button.new()
	btn_adv.name = "FreePauseAdvisorBtn"
	btn_adv.text = "CONSELHEIRO DE ESTADO-MAIOR"
	btn_adv.custom_minimum_size = Vector2(0, 96)
	btn_adv.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		btn_adv.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(btn_adv, 3, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 18, 12, 14)
	IconRegistryScript.apply_button_icon(btn_adv, "help", pal["accent_secondary"] as Color)
	btn_adv.pressed.connect(func() -> void:
		close_pause_menu()
		_request_advisor_or_sheet(active_tab)
	)
	vb.add_child(btn_adv)

	var btn_set: Button = Button.new()
	btn_set.name = "FreePauseSettingsBtn"
	btn_set.text = "CONFIGURAÇÕES DO SISTEMA"
	btn_set.custom_minimum_size = Vector2(0, 96)
	btn_set.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		btn_set.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(btn_set, 3, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 18, 12, 14)
	IconRegistryScript.apply_button_icon(btn_set, "settings", pal["accent"] as Color)
	btn_set.pressed.connect(func() -> void:
		close_pause_menu()
		settings_requested.emit()
	)
	vb.add_child(btn_set)

	var btn_exit: Button = Button.new()
	btn_exit.name = "FreePauseSaveExitBtn"
	btn_exit.text = "SALVAR E SAIR PARA O MENU INICIAL"
	btn_exit.custom_minimum_size = Vector2(0, 102)
	btn_exit.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		btn_exit.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(btn_exit, 3, pal["ok"] as Color, pal["text_primary"] as Color, 18, 12, 14)
	IconRegistryScript.apply_button_icon(btn_exit, "arrow_left", pal["ok"] as Color)
	btn_exit.pressed.connect(func() -> void:
		close_pause_menu()
		_on_exit_to_title()
	)
	vb.add_child(btn_exit)


func open_pause_menu() -> void:
	if _pause_menu_modal == null:
		return
	_clock_paused = true
	_week_accum_sec = 0.0
	_refresh_clock_ui()
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	if state != null and _pause_menu_subtitle_lbl != null:
		_pause_menu_subtitle_lbl.text = "%s · %s · Turno %d · Autosave local ativo" % [
			state.get_nation_name(state.player_country_id).to_upper(),
			state.get_date_label(),
			state.turn
		]
	_pause_menu_modal.visible = true
	if _pause_menu_card != null:
		UIFxScript.animate_tab_enter(_pause_menu_card)


func close_pause_menu() -> void:
	if _pause_menu_modal != null:
		_pause_menu_modal.visible = false
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")


func enter_free_mode(fm_state: RefCounted, audio_mgr: RefCounted = null, catalog_ref: RefCounted = null) -> void:
	state = fm_state
	_audio_mgr = audio_mgr
	if catalog_ref != null:
		catalog = catalog_ref
	if _pause_menu_modal != null:
		_pause_menu_modal.visible = false
	if state != null and state.has_method("ensure_valid_cabinet"):
		if bool(state.call("ensure_valid_cabinet")):
			FreeModeStateScript.autosave_for_occasion(state, "gabinete_auto_inicializado")
	if catalog != null:
		FreeModeNationalOpsScript.ensure_starter_parts_unlocked(state, catalog)
	state.sync_views()
	if _help_sheet != null and _audio_mgr != null:
		_help_sheet.call("bind_audio", _audio_mgr)
	if _turn_report_modal != null and _audio_mgr != null:
		_turn_report_modal.call("bind_audio", _audio_mgr)
	selected_territory_id = state.player_country_id
	active_tab = "map"
	_clock_paused = true
	_active_speed = 1
	_week_accum_sec = 0.0
	_sheet_expanded = false
	visible = true
	_select_tab("map")
	_build_map_country_pills()
	_layout_shell()
	_update_3d_gating()
	_focus_territory(selected_territory_id, true)
	refresh_all()


func leave_free_mode() -> void:
	visible = false
	_clock_paused = true
	_update_3d_gating()
	if _camera != null and _camera.has_method("reset_input_state"):
		_camera.call("reset_input_state")


func apply_performance_specs(sc: float, msaa: int, hangar_segs: int, mini_shrink: int = 2) -> void:
	if _living_vpc != null:
		_living_vpc.stretch_shrink = clampi(maxi(mini_shrink, 2), 1, 2)
	if _living_vp != null and DisplayServer.get_name() != "headless":
		_living_vp.scaling_3d_scale = sc
		_living_vp.msaa_3d = msaa as Viewport.MSAA
	if _workshop_tab != null and _workshop_tab.has_method("apply_graphics_specs"):
		_workshop_tab.call("apply_graphics_specs", sc, msaa, hangar_segs)


func _update_3d_gating() -> void:
	var map_live: bool = (visible and active_tab == "map")
	var hangar_live: bool = (visible and active_tab == "workshop")
	if _map_vp != null:
		_map_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if map_live else SubViewport.UPDATE_DISABLED
	if _living_vp != null:
		_living_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if map_live else SubViewport.UPDATE_DISABLED
	if _living_3d != null:
		_living_3d.set_process(map_live)
	if _workshop_tab != null and _workshop_tab.has_method("set_hangar_active"):
		_workshop_tab.call("set_hangar_active", hangar_live)


func _layout_shell() -> void:
	if _top_panel == null or _bottom_nav == null or _stage == null or _map_vpc == null:
		return
	var shell_sz: Vector2 = size
	if shell_sz.x <= 10.0 or shell_sz.y <= 10.0:
		shell_sz = Vector2(1080.0, 1920.0)

	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(shell_sz.y)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(shell_sz.y)))
	_top_safe_margin.add_theme_constant_override("margin_top", 12 + top_in)
	_bottom_safe_margin.add_theme_constant_override("margin_bottom", 12 + bot_in)

	_map_vpc.position = Vector2.ZERO
	_map_vpc.size = shell_sz

	var top_h: float = maxf(_top_panel.get_combined_minimum_size().y, _top_panel.custom_minimum_size.y)
	var nav_h: float = maxf(_bottom_nav.get_combined_minimum_size().y, _bottom_nav.custom_minimum_size.y)

	_top_panel.position = Vector2.ZERO
	_top_panel.size = Vector2(shell_sz.x, top_h)

	_bottom_nav.position = Vector2(0.0, shell_sz.y - nav_h)
	_bottom_nav.size = Vector2(shell_sz.x, nav_h)

	var stage_h: float = maxf(240.0, shell_sz.y - top_h - nav_h)
	_stage.position = Vector2(0.0, top_h)
	_stage.size = Vector2(shell_sz.x, stage_h)

	var drawer_ratio: float = lerpf(0.28, 0.64, clampf(_sheet_expand_ratio, 0.0, 1.0))
	var drawer_h: float = clampf(stage_h * drawer_ratio, 300.0, 820.0)
	_drawer_panel.custom_minimum_size = Vector2(0.0, drawer_h)
	if _sheet_grabber_hint != null:
		_sheet_grabber_hint.text = "Arraste para baixo para recolher" if _sheet_expand_ratio >= 0.72 else "Role para expandir o painel"

	if _camera != null:
		_camera.call("set_viewport_size_hint", shell_sz)
		_camera.call("set_ui_pan_margins", top_h + 150.0, nav_h + drawer_h + 20.0)
		_on_camera_updated(_camera.position, maxf(0.1, _camera.zoom.x), shell_sz)
	call_deferred("_layout_force_sidebar")


func set_sheet_expand_ratio(ratio: float, immediate: bool = false) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	_sheet_target_ratio = clamped
	if immediate or DisplayServer.get_name() == "headless":
		_sheet_expand_ratio = clamped
		_sheet_expanded = (_sheet_expand_ratio >= 0.45)
		_layout_shell()


func _on_drawer_scroll_changed(val: float) -> void:
	if _sheet_drag_active:
		return
	var scroll_ratio: float = clampf(val / 210.0, 0.0, 1.0)
	if scroll_ratio > 0.03:
		_sheet_manual_hold = false
		_sheet_target_ratio = maxf(_sheet_target_ratio * 0.35, scroll_ratio)
	elif not _sheet_manual_hold and val <= 4.0:
		_sheet_target_ratio = 0.0
	if DisplayServer.get_name() == "headless":
		_sheet_expand_ratio = _sheet_target_ratio
		_sheet_expanded = (_sheet_expand_ratio >= 0.45)
		_layout_shell()


func _on_sheet_grabber_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			_sheet_drag_active = true
			_sheet_drag_start_y = te.position.y
			_sheet_drag_start_ratio = _sheet_expand_ratio
		else:
			_sheet_drag_active = false
			_sheet_manual_hold = (_sheet_expand_ratio >= 0.35)
	elif event is InputEventScreenDrag and _sheet_drag_active:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		var delta_ratio: float = (_sheet_drag_start_y - de.position.y) / 300.0
		set_sheet_expand_ratio(_sheet_drag_start_ratio + delta_ratio, true)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_sheet_drag_active = true
				_sheet_drag_start_y = mb.position.y
				_sheet_drag_start_ratio = _sheet_expand_ratio
			else:
				_sheet_drag_active = false
				_sheet_manual_hold = (_sheet_expand_ratio >= 0.35)
	elif event is InputEventMouseMotion and _sheet_drag_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_m: float = (_sheet_drag_start_y - mm.position.y) / 300.0
		set_sheet_expand_ratio(_sheet_drag_start_ratio + delta_m, true)


func _on_camera_updated(cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if _living_3d != null:
		_living_3d.call("sync_with_2d_camera", cam_pos, cam_zoom, vp_sz)
	_sync_map_labels(cam_pos, cam_zoom, vp_sz)


func _select_tab(tab_id: String) -> void:
	var changed: bool = (active_tab != tab_id)
	active_tab = tab_id
	if _camera != null and _camera.has_method("reset_input_state"):
		_camera.call("reset_input_state")
	_map_overlay_vbox.visible = (tab_id == "map")
	_cabinet_tab.visible = (tab_id == "cabinet")
	_country_tab_panel.visible = (tab_id == "country")
	_workshop_tab.visible = (tab_id == "workshop")
	_update_3d_gating()
	_sync_nav_styles()
	refresh_all()
	if changed and visible:
		tab_changed.emit(tab_id)


func _sync_nav_styles() -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var acc: Color = pal["accent"] as Color
	var dim: Color = pal["text_secondary"] as Color
	for tid_v: Variant in _nav_buttons.keys():
		var tid: String = str(tid_v)
		var is_act: bool = (tid == active_tab)
		(_nav_indicators[tid] as ColorRect).color = acc if is_act else Color(0, 0, 0, 0)
		(_nav_icons[tid] as TextureRect).modulate = acc if is_act else dim
		(_nav_labels[tid] as Label).add_theme_color_override("font_color", acc if is_act else dim)


func _process(delta: float) -> void:
	if not visible or state == null or DisplayServer.get_name() == "headless":
		return
	if _map_shader_mat != null and active_tab == "map":
		_pulse_time += delta
		_map_shader_mat.set_shader_parameter("pulse_phase", _pulse_time)
		if absf(_sheet_expand_ratio - _sheet_target_ratio) > 0.004:
			_sheet_expand_ratio = lerpf(_sheet_expand_ratio, _sheet_target_ratio, clampf(delta * 10.0, 0.0, 1.0))
			if absf(_sheet_expand_ratio - _sheet_target_ratio) <= 0.006:
				_sheet_expand_ratio = _sheet_target_ratio
			_sheet_expanded = (_sheet_expand_ratio >= 0.45)
			_layout_shell()

	var modal_blocking: bool = (
		(_pause_menu_modal != null and _pause_menu_modal.visible)
		or (_proposals_modal != null and _proposals_modal.visible)
		or (_intrigue_modal != null and _intrigue_modal.visible)
		or (_metric_popover_backdrop != null and _metric_popover_backdrop.visible)
		or (_help_sheet != null and _help_sheet.visible)
		or (_turn_report_modal != null and _turn_report_modal.visible)
		or (_free_event_modal != null and _free_event_modal.visible)
		or (_free_ending_modal != null and _free_ending_modal.visible)
		or (_force_inspector_drawer != null and _force_inspector_drawer.visible)
	)
	if not _clock_paused and not modal_blocking:
		var sec_per_wk: float = 1.6 / float(maxi(1, _active_speed))
		_week_accum_sec += delta
		var advanced: bool = false
		while _week_accum_sec >= sec_per_wk:
			_week_accum_sec -= sec_per_wk
			state.current_week += 1
			advanced = true
			if state.current_week > 12:
				_on_next_turn_pressed()
				return
		if advanced:
			_refresh_clock_ui()


func _on_pause_toggled() -> void:
	_clock_paused = not _clock_paused
	_week_accum_sec = 0.0
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	_refresh_clock_ui()


func _on_speed_toggled() -> void:
	_active_speed = WeeklyClockSystemScript.cycle_active_speed(_active_speed)
	_week_accum_sec = 0.0
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	_refresh_clock_ui()


func _on_toggle_mute() -> void:
	_is_muted = not _is_muted
	if _audio_mgr != null and _audio_mgr.has_method("toggle_mute"):
		_is_muted = bool(_audio_mgr.toggle_mute())
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	IconRegistryScript.apply_button_icon(_mute_btn, "sound_off" if _is_muted else "sound_on", pal["text_secondary"] as Color, true, 28)
	_mute_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER


func _on_map_gui_input(ev: InputEvent) -> void:
	if _camera == null or not visible or active_tab != "map":
		return
	var pos: Vector2 = Vector2.ZERO
	if ev is InputEventMouse:
		pos = (ev as InputEventMouse).position
	elif ev is InputEventScreenTouch:
		pos = (ev as InputEventScreenTouch).position
	elif ev is InputEventScreenDrag:
		pos = (ev as InputEventScreenDrag).position
	_camera.call("handle_input", ev, pos)


func pick_territory_at_pixel(px: Vector2) -> String:
	if _hitgrid.size() != GRID_W * GRID_H:
		return ""
	var gx: int = clampi(int(floorf(px.x * float(GRID_W) / 2048.0)), 0, GRID_W - 1)
	var gy: int = clampi(int(floorf(px.y * float(GRID_H) / 1024.0)), 0, GRID_H - 1)
	var idx: int = int(_hitgrid[gy * GRID_W + gx])
	if idx > 0 and _idx_to_id.has(idx):
		return str(_idx_to_id[idx])
	for r: int in [1, 2]:
		for off: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r)]:
			var nx: int = clampi(gx + off.x, 0, GRID_W - 1)
			var ny: int = clampi(gy + off.y, 0, GRID_H - 1)
			var nidx: int = int(_hitgrid[ny * GRID_W + nx])
			if nidx > 0 and _idx_to_id.has(nidx):
				return str(_idx_to_id[nidx])
	return ""


func _on_map_pixel_tapped(px: Vector2) -> void:
	var tid: String = pick_territory_at_pixel(px)
	if not tid.is_empty() and state != null and state.territories.has(tid):
		selected_territory_id = tid
		if _audio_mgr != null:
			_audio_mgr.play_sfx("click")
		if _camera != null and _camera.has_method("reset_input_state"):
			_camera.call("reset_input_state")
		refresh_all()


func _focus_territory(tid: String, immediate: bool = false) -> void:
	if _camera == null or not _anchors.has(tid):
		return
	var px_d: Dictionary = (_anchors[tid] as Dictionary).get("pixel", {}) as Dictionary
	var init_z: float = float(_camera.call("get_dynamic_min_zoom")) * 1.08 if immediate else -1.0
	_camera.call("focus_pixel", Vector2(float(px_d.get("x", 1024.0)), float(px_d.get("y", 512.0))), init_z, immediate)


func _build_map_country_pills() -> void:
	if _labels_root == null or state == null:
		return
	for ch: Node in _labels_root.get_children():
		_labels_root.remove_child(ch)
		ch.queue_free()
	_country_pills.clear()

	var bold_f: Font = HollowayThemeScript.get_font_bold()
	for tid_v: Variant in state.territories.keys():
		var tid: String = str(tid_v)
		if not _anchors.has(tid):
			continue
		var td: Dictionary = state.territories[tid] as Dictionary
		var pill: PanelContainer = PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.055, 0.082, 0.122, 0.84)
		sb.set_corner_radius_all(8)
		sb.border_width_left = 2
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
		sb.border_color = Color(0.35, 0.72, 0.92, 0.65)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		pill.add_theme_stylebox_override("panel", sb)

		var lbl: Label = Label.new()
		lbl.text = str(td.get("name", tid.to_upper())).to_upper()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_constant_override("outline_size", 0)
		if bold_f != null:
			lbl.add_theme_font_override("font", bold_f)
		pill.add_child(lbl)
		_labels_root.add_child(pill)
		_country_pills[tid] = pill


func _sync_map_labels(cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if _labels_root == null or state == null or _country_pills.is_empty():
		return
	var z: float = maxf(0.1, cam_zoom)
	var eff_vp: Vector2 = vp_sz if (vp_sz.x > 10.0 and vp_sz.y > 10.0) else Vector2(1080.0, 1920.0)
	var used_rects: Array[Rect2] = []
	var order: Array[String] = []
	if state.territories.has(selected_territory_id):
		order.append(selected_territory_id)
	if state.territories.has(state.player_country_id) and not order.has(state.player_country_id):
		order.append(state.player_country_id)
	for tid_v: Variant in _country_pills.keys():
		var tid: String = str(tid_v)
		if not order.has(tid):
			order.append(tid)

	for tid: String in order:
		var pill: PanelContainer = _country_pills.get(tid, null) as PanelContainer
		if pill == null or not is_instance_valid(pill) or not _anchors.has(tid):
			continue
		var px_d: Dictionary = (_anchors[tid] as Dictionary).get("pixel", {}) as Dictionary
		var w_pos: Vector2 = Vector2(float(px_d.get("x", 1024.0)), float(px_d.get("y", 512.0)))
		var sc: Vector2 = (w_pos - cam_pos) * z + eff_vp * 0.5
		var psz: Vector2 = pill.get_combined_minimum_size()
		var rect: Rect2 = Rect2(sc - psz * 0.5, psz)

		var on_screen: bool = (sc.x >= 20.0 and sc.x <= eff_vp.x - 116.0 and sc.y >= 240.0 and sc.y <= eff_vp.y - 360.0)
		var is_priority: bool = (tid == selected_territory_id or tid == state.player_country_id or TerritoryControlSystemScript.has_active_war_for_territory(state, tid))
		var collides: bool = false
		if not is_priority:
			for ur: Rect2 in used_rects:
				if rect.intersects(ur):
					collides = true
					break
		pill.visible = on_screen and (is_priority or not collides)
		if pill.visible:
			pill.position = rect.position
			pill.size = psz
			used_rects.append(rect.grow(6.0))


func refresh_all() -> void:
	if state == null:
		return
	state.sync_views()
	_sync_map_owner_colors()
	if _living_3d != null:
		_living_3d.call("rebuild_from_state", state)
	_refresh_hud()
	_refresh_clock_ui()
	_refresh_resource_strip()
	_refresh_force_sidebar()

	if active_tab == "map":
		_refresh_war_alert_banner()
		_refresh_drawer()
	elif active_tab == "cabinet" and _cabinet_tab != null and catalog != null:
		_cabinet_tab.call("refresh", state, catalog, _audio_mgr)
	elif active_tab == "country":
		_refresh_country_tab()
	elif active_tab == "workshop" and _workshop_tab != null and catalog != null:
		_workshop_tab.call("refresh", state, catalog, _audio_mgr)

	if _camera != null:
		_on_camera_updated(_camera.position, maxf(0.1, _camera.zoom.x), size)


func _sync_map_owner_colors() -> void:
	if _map_shader_mat == null or state == null:
		return
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(MAX_MAP_NATIONS + 1)
	colors[0] = Color(0.18, 0.22, 0.26, 1.0)
	var war_flags: PackedFloat32Array = PackedFloat32Array()
	war_flags.resize(MAX_MAP_NATIONS + 1)
	war_flags.fill(0.0)
	var sel_idx: int = 0
	var p_idx: int = 0

	for tid_v: Variant in state.territories.keys():
		var tid: String = str(tid_v)
		var td: Dictionary = state.territories[tid] as Dictionary
		var idx: int = clampi(int(td.get("map_index", 0)), 1, MAX_MAP_NATIONS)
		var owner_id: String = str(td.get("owner_id", tid))
		var owner_n: Dictionary = state.nations.get(owner_id, {}) as Dictionary
		colors[idx] = Color.html(str(owner_n.get("map_color", "#4A7AC2")))
		if tid == selected_territory_id:
			sel_idx = idx
		if owner_id == state.player_country_id and tid == state.player_country_id:
			p_idx = idx
		if TerritoryControlSystemScript.has_active_war_for_territory(state, tid):
			war_flags[idx] = 1.0

	_map_shader_mat.set_shader_parameter("country_colors", colors)
	_map_shader_mat.set_shader_parameter("country_war", war_flags)
	_map_shader_mat.set_shader_parameter("selected_index", sel_idx)
	_map_shader_mat.set_shader_parameter("player_index", p_idx)


func _refresh_hud() -> void:
	var pn: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	var owned_cnt: int = (state.get_owned_territories(state.player_country_id) as Array).size()
	var total_t: int = state.territories.size()
	_hud_title_lbl.text = "%s · MODO LIVRE" % str(pn.get("name", "")).to_upper()
	_hud_turn_lbl.text = state.get_date_label()
	_kpi_terr_lbl.text = "%d/%d" % [owned_cnt, total_t]
	_kpi_cash_lbl.text = CurrencyFormatterScript.fmt(float(pn.get("treasury", 0.0)))
	_kpi_legit_lbl.text = "%.0f%%" % float(pn.get("legitimacy", 72.0))
	_kpi_fear_lbl.text = "%.0f" % float(pn.get("fear", 12.0))
	_proposals_btn.text = "PROPOSTAS (%d)" % state.pending_ai_proposals.size()


func _refresh_clock_ui() -> void:
	if state == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	if _clock_paused:
		_pause_btn.text = "PAUSADO"
		UIFxScript.style_secondary(_pause_btn, 3, pal["warn"] as Color, pal["warn"] as Color, 8, 4, 12)
		IconRegistryScript.apply_button_icon(_pause_btn, "play", pal["warn"] as Color)
	else:
		_pause_btn.text = "EM CURSO"
		UIFxScript.style_primary(_pause_btn, 3, pal["accent"] as Color, true, 8, 4, 12)
		IconRegistryScript.apply_button_icon(_pause_btn, "pause", Color("#0D1014"))
	_speed_btn.text = "%dx" % _active_speed
	UIFxScript.style_secondary(_speed_btn, 3, pal["accent"] as Color, pal["text_primary"] as Color, 8, 4, 12)
	var glob_tens: float = state.compute_global_tension() if state.has_method("compute_global_tension") else float(state.global_tension)
	_week_lbl.text = "SEM %02d/12 · TENSÃO %.0f/100 · %s" % [state.current_week, glob_tens, "PAUSADO" if _clock_paused else ("%dx" % _active_speed)]
	_week_bar.max_value = 12.0
	_week_bar.value = float(state.current_week)
	if _living_3d != null:
		_living_3d.call("set_speed_scale", 1.0 if _clock_paused else float(_active_speed) * 0.65)


func _refresh_resource_strip() -> void:
	if _resource_strip_hbox == null or state == null:
		return
	for ch: Node in _resource_strip_hbox.get_children():
		_resource_strip_hbox.remove_child(ch)
		ch.queue_free()
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var pn: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	var stk: Dictionary = pn.get("stockpile", {}) as Dictionary
	_add_res_item("ore", "ore", "%.0f" % float(stk.get("ore", 0.0)), "MIN", pal["accent"] as Color, mono_f)
	_add_res_item("oil", "oil", "%.0f" % float(stk.get("oil", 0.0)), "PET", pal["warn"] as Color, mono_f)
	_add_res_item("food", "food", "%.0f" % float(stk.get("food", 0.0)), "ALI", pal["ok"] as Color, mono_f)
	_add_res_item("science", "science", "%.0f" % float(pn.get("research_points", 0.0)), "P&D", pal["accent_secondary"] as Color, mono_f)
	_add_res_item("divisions", "infantry", "%d" % int(pn.get("divisions", 0)), "DIV", Color.WHITE, mono_f)


func _add_res_item(metric_key: String, icon_key: String, val_txt: String, tag_txt: String, col: Color, mono_f: Font) -> void:
	var btn: Button = Button.new()
	btn.name = "FreeResBtn_%s" % metric_key
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 50)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 22)
	var sb_n: StyleBoxFlat = StyleBoxFlat.new()
	sb_n.bg_color = Color(0.08, 0.14, 0.22, 0.42)
	sb_n.set_corner_radius_all(10)
	sb_n.content_margin_left = 4
	sb_n.content_margin_right = 4
	sb_n.content_margin_top = 4
	sb_n.content_margin_bottom = 4
	var sb_h: StyleBoxFlat = sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(col.r, col.g, col.b, 0.22)
	sb_h.set_border_width_all(1)
	sb_h.border_color = col
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	var cap_key: String = metric_key
	btn.pressed.connect(func() -> void: _open_metric_popover(cap_key))
	_resource_strip_hbox.add_child(btn)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 5)
	btn.add_child(hb)

	var ic: TextureRect = IconRegistryScript.make_icon_rect(icon_key, 22, col)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)

	var v: Label = Label.new()
	v.text = val_txt
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_font_size_override("font_size", 23)
	v.add_theme_color_override("font_color", Color.WHITE)
	if mono_f != null:
		v.add_theme_font_override("font", mono_f)
	hb.add_child(v)

	var t: Label = Label.new()
	t.text = tag_txt
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
	hb.add_child(t)


func _open_metric_popover(metric_key: String) -> void:
	if state == null or _metric_popover_backdrop == null:
		return
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var pn: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	var stk: Dictionary = pn.get("stockpile", {}) as Dictionary
	var eco: Dictionary = FreeModeNationalOpsScript.preview_player_economy(state)
	var owned_list: Array[String] = state.get_owned_territories(state.player_country_id)
	var owned_cnt: int = owned_list.size()
	var total_t: int = state.territories.size()
	var ore_yield: float = 0.0
	var oil_yield: float = FreeModeNationalOpsScript.OIL_UPGRADE_BONUS[clampi(int(state.oil_industry_level), 0, 3)]
	var food_yield: float = 0.0
	for otid: String in owned_list:
		var otd: Dictionary = state.territories.get(otid, {}) as Dictionary
		var res_d: Dictionary = otd.get("resources", {}) as Dictionary
		ore_yield += float(res_d.get("ore", 0.0))
		oil_yield += float(res_d.get("oil", 0.0))
		food_yield += float(res_d.get("food", 0.0))

	var icon_id: String = "globe"
	var accent: Color = pal["accent"] as Color
	var title_txt: String = "INDICADOR NACIONAL"
	var stat_txt: String = ""
	var body_txt: String = ""
	var tip_txt: String = ""

	match metric_key:
		"territories":
			icon_id = "globe"
			accent = pal["accent"] as Color
			title_txt = "TERRITÓRIOS SOB CONTROLE"
			stat_txt = "Atual: %d de %d nações (%d%% do globo)" % [owned_cnt, total_t, int(roundf(float(owned_cnt) * 100.0 / float(maxi(1, total_t))))]
			body_txt = "Mostra quantas das 40 nações influentes do mapa estão sob a sua bandeira. Cada território ocupado amplia seu PIB, recursos e projeção estratégica, mas exige guarnições para evitar reconquista."
			tip_txt = "Dica: Toque em qualquer território seu para distribuir guarnições (+1 / MÁX) e use diplomacia ou guerra para expandir."
		"treasury":
			icon_id = "treasury"
			accent = pal["ok"] as Color
			title_txt = "CAIXA NACIONAL"
			var cash_v: float = float(pn.get("treasury", 0.0))
			var net_v: float = float(eco.get("net_treasury", 0.0))
			stat_txt = "Caixa: %s · Saldo: %s%.1fM / turno" % [
				CurrencyFormatterScript.fmt(cash_v),
				"+" if net_v >= 0.0 else "",
				net_v
			]
			body_txt = "Reserva financeira usada para manter forças armadas, investir em refinarias, comprar recursos no Mercado Global, fabricar veículos na Oficina 3D e financiar operações nos Bastidores."
			tip_txt = "Dica: Na aba PAÍS você acompanha receitas e despesas detalhadas e pode ativar o Auto-Recrutamento com trava fiscal segura."
		"legitimacy":
			icon_id = "approval"
			accent = pal["accent_secondary"] as Color
			title_txt = "LEGITIMIDADE GLOBAL"
			var leg_v: float = float(pn.get("legitimacy", 72.0))
			var pb_turns: int = int(pn.get("pact_breaker_turns", 0))
			stat_txt = "Atual: %.0f%% · %s" % [
				leg_v,
				("Marca Quebrador de Pactos (%dT)" % pb_turns) if pb_turns > 0 else "Reputação diplomática limpa"
			]
			body_txt = "Mede o respeito e a confiança das outras 39 nações no seu governo. Alta legitimidade aumenta muito a chance de aceitarem tratados de Comércio, Não-Agressão e Alianças."
			tip_txt = "Dica: Nunca rompa tratados ativos sem necessidade (-30 de Legitimidade). Mediar paz nos Bastidores eleva sua reputação!"
		"fear":
			icon_id = "tension"
			accent = pal["warn"] as Color
			title_txt = "TEMOR GEOPOLÍTICO"
			var fear_v: float = float(pn.get("fear", 12.0))
			stat_txt = "Atual: %.0f / 100 · %s" % [
				fear_v,
				"Risco de coalizão rival!" if fear_v >= 65.0 else "Nível sob controle"
			]
			body_txt = "Representa o receio que seu poder militar e conquistas provocam no cenário mundial. Intimida rivais mais fracos, mas se subir demais pode unir potências contra você."
			tip_txt = "Dica: Equilibre poder militar com acordos comerciais e alianças para evitar cercos diplomáticos."
		"ore":
			icon_id = "ore"
			accent = pal["accent"] as Color
			title_txt = "MINÉRIO (MIN)"
			stat_txt = "Estoque: %.0f un. · Produção base: +%.0f / turno" % [float(stk.get("ore", 0.0)), ore_yield]
			body_txt = "Matéria-prima pesada indispensável para recrutar novas divisões terrestres e fabricar blindados, caças e navios na Oficina Modular 3D."
			tip_txt = "Dica: Firme Tratados Comerciais ou compre lotes rápidos na aba PAÍS → Mercado Global quando precisar acelerar a Oficina."
		"oil":
			icon_id = "oil"
			accent = pal["warn"] as Color
			title_txt = "PETRÓLEO (PET)"
			var ref_lvl: int = int(state.oil_industry_level)
			stat_txt = "Estoque: %.0f un. · Refinaria Nível %d/3 (+%.0f/T)" % [float(stk.get("oil", 0.0)), ref_lvl, oil_yield]
			body_txt = "Combustível estratégico que move suas divisões, frotas navais e esquadrões aéreos em paz e em guerra, além de entrar na fabricação de veículos modernos."
			tip_txt = "Dica: Na aba PAÍS, invista na Indústria Petrolífera Nacional (até Nível 3) para garantir autonomia energética permanente."
		"food":
			icon_id = "food"
			accent = pal["ok"] as Color
			title_txt = "ALIMENTOS (ALI)"
			stat_txt = "Estoque: %.0f un. · Produção base: +%.0f / turno" % [float(stk.get("food", 0.0)), food_yield]
			body_txt = "Sustenta a população nacional e abastece as divisões mobilizadas nas fronteiras. Estoques saudáveis mantêm a estabilidade interna alta durante longas campanhas."
			tip_txt = "Dica: Mantenha superávit agrícola com tratados comerciais ou lotes do Mercado Global antes de expandir muito seu exército."
		"science":
			icon_id = "science"
			accent = pal["accent_secondary"] as Color
			title_txt = "PESQUISA & DESENVOLVIMENTO (P&D)"
			stat_txt = "Acumulado: %.0f pts · Geração: +%.0f / turno" % [float(pn.get("research_points", 0.0)), float(eco.get("research_points_gain", 0.0))]
			body_txt = "Pontos científicos usados na aba OFICINA para desbloquear novas peças de motores, blindagens, radares e armamentos de última geração."
			tip_txt = "Dica: Nomeie um Ministro da Ciência competente na aba GABINETE e eleve o orçamento de Ciência na aba PAÍS."
		"divisions":
			icon_id = "infantry"
			accent = Color.WHITE
			title_txt = "DIVISÕES MILITARES (DIV)"
			var tot_d: int = int(pn.get("divisions", 0))
			var free_d: int = int(state.get_free_divisions())
			var auto_on: bool = bool(state.auto_recruit_config.get("enabled", false))
			stat_txt = "Total: %d DIV · Reserva livre: %d · Auto-Recrutar: %s" % [tot_d, free_d, "ATIVO" if auto_on else "DESLIGADO"]
			body_txt = "Força terrestre total do seu país, dividida entre guarnições protegendo seus territórios e tropas de reserva prontas para defesa ou ofensivas."
			tip_txt = "Dica: Toque no ícone de Tropas na barra direita do mapa para configurar o Auto-Recrutamento fiscalmente seguro!"

	_metric_popover_icon.texture = IconRegistryScript.get_icon(icon_id)
	_metric_popover_icon.modulate = accent
	_metric_popover_title.text = title_txt
	_metric_popover_title.add_theme_color_override("font_color", accent)
	_metric_popover_stat.text = stat_txt
	_metric_popover_body.text = body_txt
	_metric_popover_tip.text = tip_txt
	_metric_popover_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 20, 22, 20, 0.97, accent))
	_metric_popover_backdrop.visible = true


# =============================================================================
# HANDLERS DE PARIDADE COM MODO HISTÓRIA (GABINETE, OFICINA 3D, FORÇAS & AUTOMAÇÃO)
# =============================================================================
func _on_minister_appointed(ministry: String, minister_id: String) -> void:
	if state == null or catalog == null:
		return
	var res: Dictionary = FreeModeNationalOpsScript.appoint_minister(state, catalog, ministry, minister_id)
	state.sync_views()
	if _cabinet_tab != null:
		_cabinet_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_part_unlock(part_id: String) -> void:
	if state == null or catalog == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.unlock_part(state, catalog, part_id)
	state.commit_nation_view()
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_vehicle_blueprint_create(vehicle_type: String, bp_name: String, slot_parts: Dictionary) -> void:
	if state == null or catalog == null:
		return
	state.sync_views()
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
	var res: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		state,
		catalog,
		vehicle_type,
		bp_name,
		slot_parts,
		int(mults.get("modular_complexity_reduction", 0))
	)
	state.commit_nation_view()
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_production_start(blueprint_id: String) -> void:
	if state == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.start_production(state, blueprint_id)
	state.commit_nation_view()
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_production_pause_toggled(order_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = WeaponDesignerScript.toggle_pause_production(state, order_id)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	refresh_all()


func _on_production_cancel(order_id: String) -> void:
	if state == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.cancel_production_order(state, order_id)
	state.commit_nation_view()
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_blueprint_archive_toggled(blueprint_id: String, archived: bool) -> void:
	if state == null:
		return
	var res: Dictionary = WeaponDesignerScript.archive_blueprint(state, blueprint_id, archived)
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	refresh_all()


func _on_units_retire(blueprint_id: String, quantity: int) -> void:
	if state == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.retire_obsolete_units(state, blueprint_id, quantity)
	state.commit_nation_view()
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_units_export(blueprint_id: String, quantity: int) -> void:
	if state == null or catalog == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.export_obsolete_units(state, catalog, blueprint_id, quantity)
	state.commit_nation_view()
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_auto_production_changed(blueprint_id: String, enabled: bool, cadence: String, quantity: int) -> void:
	if state == null:
		return
	var res: Dictionary = ProductionPlannerScript.set_auto_production_rule(state, blueprint_id, enabled, cadence, quantity)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_mobilize_division() -> void:
	if state == null:
		return
	var res: Dictionary = TerritoryControlSystemScript.recruit_division(state, state.player_country_id)
	state.sync_views()
	_show_feedback(str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


func _on_auto_recruit_changed(enabled: bool, target_divisions: int) -> void:
	if state == null:
		return
	var res: Dictionary = ProductionPlannerScript.set_auto_recruit_config(state, enabled, target_divisions, 40.0)
	_show_feedback(str(res.get("message", "")))
	FreeModeStateScript.save_game(state)
	refresh_all()


# =============================================================================
# TAB 1: MAPA (GAVETA DE TERRITÓRIO — GUARNIÇÕES, TRATADOS E GUERRA TRAVADA)
# =============================================================================
func _refresh_drawer() -> void:
	for ch: Node in _drawer_content.get_children():
		_drawer_content.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var pid: String = state.player_country_id
	var td: Dictionary = state.territories.get(selected_territory_id, {}) as Dictionary
	if td.is_empty():
		return

	var owner_id: String = str(td.get("owner_id", selected_territory_id))
	var orig_id: String = str(td.get("original_owner_id", selected_territory_id))
	var is_mine: bool = (owner_id == pid)
	var is_occupied: bool = (owner_id != orig_id)
	var garrison: int = int(td.get("garrison_divisions", 0))

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	_drawer_content.add_child(title_row)

	var t_name: Label = Label.new()
	t_name.text = str(td.get("name", selected_territory_id)).to_upper()
	t_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_name.add_theme_font_size_override("font_size", 30)
	t_name.add_theme_color_override("font_color", pal["accent"] as Color if is_mine else pal["text_primary"] as Color)
	if disp_f != null:
		t_name.add_theme_font_override("font", disp_f)
	title_row.add_child(t_name)

	var badge: Label = Label.new()
	badge.text = "SEU TERRITÓRIO" if is_mine else ("OCUPADO POR %s" % state.get_nation_name(owner_id).to_upper() if is_occupied else "SOBERANO")
	badge.add_theme_font_size_override("font_size", 22)
	badge.add_theme_color_override("font_color", pal["ok"] as Color if is_mine else (pal["warn"] as Color if is_occupied else pal["text_secondary"] as Color))
	title_row.add_child(badge)

	var meta: Label = Label.new()
	meta.text = "Dono: %s · Guarnição: %d div · Reserva Livre: %d · Bônus Arsenal: +%.0f" % [
		state.get_nation_name(owner_id),
		garrison,
		state.get_unassigned_divisions(pid),
		state.get_arsenal_combat_bonus()
	]
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta.add_theme_font_size_override("font_size", 22)
	meta.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_drawer_content.add_child(meta)

	if is_mine:
		var g_row: HBoxContainer = HBoxContainer.new()
		g_row.add_theme_constant_override("separation", 8)
		_drawer_content.add_child(g_row)

		var b_minus: Button = _make_action_btn("−1 GUARN.", pal["text_secondary"] as Color, 22, 82)
		b_minus.name = "FreeGarrisonMinusBtn"
		b_minus.pressed.connect(func() -> void:
			var r: Dictionary = TerritoryControlSystemScript.set_territory_garrison(state, pid, selected_territory_id, -1)
			if bool(r.get("ok", false)):
				_autosave_occasion("guarnicao")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		g_row.add_child(b_minus)

		var b_plus: Button = _make_action_btn("+1 GUARN.", pal["accent"] as Color, 22, 82)
		b_plus.name = "FreeGarrisonPlusBtn"
		b_plus.pressed.connect(func() -> void:
			var r: Dictionary = TerritoryControlSystemScript.set_territory_garrison(state, pid, selected_territory_id, 1)
			if bool(r.get("ok", false)):
				_autosave_occasion("guarnicao")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		g_row.add_child(b_plus)

		var b_max: Button = _make_action_btn("MÁX", pal["ok"] as Color, 22, 82)
		b_max.name = "FreeGarrisonMaxBtn"
		b_max.pressed.connect(func() -> void:
			var r: Dictionary = TerritoryControlSystemScript.assign_max_garrison(state, pid, selected_territory_id)
			if bool(r.get("ok", false)):
				_autosave_occasion("guarnicao")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		g_row.add_child(b_max)

		var rec_row: HBoxContainer = HBoxContainer.new()
		rec_row.add_theme_constant_override("separation", 8)
		_drawer_content.add_child(rec_row)

		var b_rec: Button = _make_action_btn("RECRUTAR +1 DIV · $20M", pal["accent"] as Color, 22, 86)
		b_rec.name = "FreeRecruitBtn"
		IconRegistryScript.apply_button_icon(b_rec, "infantry", pal["accent"] as Color)
		b_rec.pressed.connect(_on_mobilize_division)
		rec_row.add_child(b_rec)

		var ar_on: bool = bool(state.auto_recruit_config.get("enabled", false))
		var ar_tgt: int = int(state.auto_recruit_config.get("target_divisions", 12))
		var b_auto: Button = _make_action_btn(
			"AUTO-RECRUT.: ON (%d)" % ar_tgt if ar_on else "AUTO-RECRUT.: OFF",
			pal["ok"] as Color if ar_on else pal["text_secondary"] as Color,
			22,
			86
		)
		b_auto.name = "FreeAutoRecruitQuickBtn"
		b_auto.pressed.connect(func() -> void: _on_auto_recruit_changed(not ar_on, ar_tgt))
		rec_row.add_child(b_auto)
	else:
		var fav: Dictionary = TreatySystemScript.compute_favorability(state, pid, owner_id)
		var tens: float = float(fav.get("tension", state.get_tension(pid, owner_id)))
		var fav_score: float = float(fav.get("score", 50.0))

		var dip_card: PanelContainer = PanelContainer.new()
		dip_card.name = "FreeBilateralMetersCard"
		dip_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 14, 14, 10, 0.84))
		_drawer_content.add_child(dip_card)

		var dip_vb: VBoxContainer = VBoxContainer.new()
		dip_vb.add_theme_constant_override("separation", 6)
		dip_card.add_child(dip_vb)

		var t_lbl: Label = Label.new()
		t_lbl.name = "FreeBilateralTensionLabel"
		t_lbl.text = "Nível de Tensão (%s ↔ %s): %.0f/100 · %s" % [
			state.get_nation_name(pid),
			state.get_nation_name(owner_id),
			tens,
			str(fav.get("tension_label", "Calma")).to_upper()
		]
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.add_theme_font_size_override("font_size", 22)
		t_lbl.add_theme_color_override("font_color", pal["danger"] as Color if tens >= 65.0 else (pal["warn"] as Color if tens >= 45.0 else pal["accent"] as Color))
		dip_vb.add_child(t_lbl)
		dip_vb.add_child(GradientProgressBarScript.new().setup(tens, 100.0, "coral" if tens >= 65.0 else ("amber" if tens >= 45.0 else "cyan"), -1.0, 12.0))

		var fav_lbl: Label = Label.new()
		fav_lbl.name = "FreeBilateralFavorabilityLabel"
		fav_lbl.text = "Favorabilidade Diplomática: %.0f%% · %s" % [fav_score, str(fav.get("label", "Pragmático")).to_upper()]
		fav_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fav_lbl.add_theme_font_size_override("font_size", 22)
		var fav_col: Color = pal["ok"] as Color if fav_score >= 62.0 else (pal["accent"] as Color if fav_score >= 42.0 else (pal["warn"] as Color if fav_score >= 24.0 else pal["danger"] as Color))
		fav_lbl.add_theme_color_override("font_color", fav_col)
		dip_vb.add_child(fav_lbl)
		dip_vb.add_child(GradientProgressBarScript.new().setup(fav_score, 100.0, str(fav.get("bar_preset", "cyan")), -1.0, 12.0))

		var tr_row: HBoxContainer = HBoxContainer.new()
		tr_row.add_theme_constant_override("separation", 8)
		_drawer_content.add_child(tr_row)
		for t_spec_v: Variant in [
			{"id": TreatySystemScript.TYPE_NON_AGGRESSION, "lbl": "NÃO-AGRESS. 12T"},
			{"id": TreatySystemScript.TYPE_TRADE_RESOURCES, "lbl": "COMÉRCIO 16T"},
			{"id": TreatySystemScript.TYPE_ALLIANCE, "lbl": "ALIANÇA 20T"}
		]:
			var ts: Dictionary = t_spec_v as Dictionary
			var t_id: String = str(ts["id"])
			var tb: Button = _make_action_btn(str(ts["lbl"]), pal["ok"] as Color, 22, 82)
			tb.pressed.connect(func() -> void:
				var r: Dictionary = TreatySystemScript.sign_treaty(state, pid, owner_id, t_id, false)
				if bool(r.get("ok", false)):
					_autosave_occasion("tratado")
					if _living_3d != null:
						_living_3d.call("spawn_diplomatic_flight", pid, owner_id)
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			tr_row.add_child(tb)

		var can_inv: Dictionary = TreatySystemScript.can_invade(state, pid, owner_id)
		if not bool(can_inv.get("allowed", false)):
			var locked_btn: Button = Button.new()
			locked_btn.name = "FreeWarLockedBtn"
			locked_btn.text = "GUERRA BLOQUEADA · TRATADO ATIVO"
			locked_btn.disabled = true
			locked_btn.custom_minimum_size = Vector2(0, 88)
			locked_btn.add_theme_font_size_override("font_size", 22)
			UIFxScript.style_secondary(locked_btn, 3, HollowayThemeScript.BORDER_DIM, HollowayThemeScript.TEXT_DISABLED, 12, 8, 12)
			IconRegistryScript.apply_button_icon(locked_btn, "lock", HollowayThemeScript.TEXT_DISABLED)
			_drawer_content.add_child(locked_btn)

			var break_btn: Button = Button.new()
			break_btn.name = "FreeBreakTreatyBtn"
			break_btn.text = "ROMPER TRATADO (TRAIÇÃO · −30 LEG)"
			break_btn.custom_minimum_size = Vector2(0, 88)
			break_btn.add_theme_font_size_override("font_size", 22)
			UIFxScript.style_secondary(break_btn, 3, pal["danger"] as Color, pal["danger"] as Color, 12, 8, 12)
			IconRegistryScript.apply_button_icon(break_btn, "lock_open", pal["danger"] as Color)
			break_btn.pressed.connect(func() -> void:
				var br: Dictionary = TreatySystemScript.break_treaty(state, pid, owner_id)
				if bool(br.get("ok", false)):
					_autosave_occasion("quebra_pacto")
				_show_feedback(str(br.get("message", "")))
				refresh_all()
			)
			_drawer_content.add_child(break_btn)
		elif not TerritoryControlSystemScript.has_active_war_for_territory(state, selected_territory_id):
			var war_btn: Button = Button.new()
			war_btn.name = "FreeDeclareWarBtn"
			war_btn.text = "CONTRA-INVADIR %s" % str(td.get("name", "")).to_upper() if is_occupied else "INVADIR %s" % str(td.get("name", "")).to_upper()
			war_btn.custom_minimum_size = Vector2(0, 92)
			war_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_primary(war_btn, 3, pal["danger"] as Color, false, 14, 10, 14)
			IconRegistryScript.apply_button_icon(war_btn, "sword", Color.WHITE)
			war_btn.pressed.connect(func() -> void:
				var wr: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, pid, selected_territory_id)
				if bool(wr.get("ok", false)):
					_autosave_occasion("declaracao_guerra")
				_show_feedback(str(wr.get("message", "")))
				refresh_all()
			)
			_drawer_content.add_child(war_btn)

	# Active Wars (Tactical War Front Cards: Advance/Retreat Indicator + Division Reallocation + Negotiated Peace!)
	var active_cnt: int = 0
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		active_cnt += 1
		if active_cnt == 1:
			_drawer_content.add_child(TacticalDividerScript.new().setup("ROTAS DE GUERRA ATIVAS", 3, pal["danger"] as Color))

		var wid: String = str(w.get("id", ""))
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		var target_tid: String = str(w.get("target_territory_id", ""))
		var target_td: Dictionary = state.territories.get(target_tid, {}) as Dictionary
		var prog: float = float(w.get("progress", 0.0))
		var last_d: float = float(w.get("last_delta", 0.0))
		var att_divs: int = int(w.get("attacker_divisions", 1))
		var def_divs: int = int(target_td.get("garrison_divisions", 0))
		var player_involved: bool = (pid == att_id or pid == def_id)

		# Momentum from player's perspective (or attacker's if AI vs AI)
		var eff_delta: float = last_d if (pid != def_id) else -last_d
		var is_advancing: bool = (eff_delta >= 0.0)
		var trend_txt: String = "▲ AVANÇANDO (%+.0f%%)" % eff_delta if is_advancing else "▼ RECUANDO (%.0f%%)" % eff_delta
		var trend_col: Color = pal["ok"] as Color if (player_involved and is_advancing) else (pal["danger"] as Color if player_involved else pal["warn"] as Color)

		var wcard: PanelContainer = PanelContainer.new()
		wcard.name = "FreeWarFrontCard_%s" % wid
		wcard.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 14, 14, 12, 0.90, trend_col))
		_drawer_content.add_child(wcard)

		var wvb: VBoxContainer = VBoxContainer.new()
		wvb.add_theme_constant_override("separation", 8)
		wcard.add_child(wvb)

		var tag_w: String = " · CAPITAL" if bool(w.get("is_homeland_assault", false)) else (" · RECONQUISTA" if bool(w.get("is_reclamation", false)) else "")
		if player_involved:
			var is_player_defending: bool = (pid == def_id)
			var role_badge: PanelContainer = PanelContainer.new()
			role_badge.name = "FreeWarRoleBadge_%s" % wid
			var rb_sb: StyleBoxFlat = StyleBoxFlat.new()
			rb_sb.bg_color = Color(0.86, 0.16, 0.16, 0.28) if is_player_defending else Color(0.92, 0.48, 0.14, 0.24)
			rb_sb.set_border_width_all(1)
			rb_sb.border_color = pal["danger"] as Color if is_player_defending else pal["warn"] as Color
			rb_sb.set_corner_radius_all(10)
			rb_sb.content_margin_left = 10
			rb_sb.content_margin_right = 10
			rb_sb.content_margin_top = 4
			rb_sb.content_margin_bottom = 4
			role_badge.add_theme_stylebox_override("panel", rb_sb)
			var rb_lbl: Label = Label.new()
			rb_lbl.text = "ALERTA: VOCÊ ESTÁ SENDO INVADIDO EM %s!" % str(target_td.get("name", target_tid)).to_upper() if is_player_defending else "INVASÃO ATIVA: VOCÊ ESTÁ ATACANDO %s" % str(target_td.get("name", target_tid)).to_upper()
			rb_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rb_lbl.add_theme_font_size_override("font_size", 22)
			rb_lbl.add_theme_color_override("font_color", pal["danger"] as Color if is_player_defending else pal["warn"] as Color)
			role_badge.add_child(rb_lbl)
			wvb.add_child(role_badge)

		var wl: Label = Label.new()
		wl.text = "%s (%d div) × %s (%d div) · Alvo: %s%s" % [
			state.get_nation_name(att_id),
			att_divs,
			state.get_nation_name(def_id),
			def_divs,
			str(target_td.get("name", target_tid)),
			tag_w
		]
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.add_theme_font_size_override("font_size", 22)
		wl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		wvb.add_child(wl)

		var st_row: HBoxContainer = HBoxContainer.new()
		st_row.add_theme_constant_override("separation", 8)
		wvb.add_child(st_row)

		var prog_lbl: Label = Label.new()
		prog_lbl.text = "Frente: %+.0f%%" % prog
		prog_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prog_lbl.add_theme_font_size_override("font_size", 22)
		prog_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
		st_row.add_child(prog_lbl)

		var trend_lbl: Label = Label.new()
		trend_lbl.name = "FreeWarTrendLabel_%s" % wid
		trend_lbl.text = trend_txt
		trend_lbl.add_theme_font_size_override("font_size", 22)
		trend_lbl.add_theme_color_override("font_color", trend_col)
		st_row.add_child(trend_lbl)

		var norm_bar: float = clampf((prog + 100.0) * 0.5, 0.0, 100.0)
		wvb.add_child(GradientProgressBarScript.new().setup(norm_bar, 100.0, "emerald" if (player_involved and is_advancing) else "coral", -1.0, 12.0))

		if player_involved:
			var tac_row: HBoxContainer = HBoxContainer.new()
			tac_row.add_theme_constant_override("separation", 6)
			wvb.add_child(tac_row)

			var b_w_minus: Button = _make_action_btn("−1 DIV", pal["text_secondary"] as Color, 22, 76)
			b_w_minus.name = "FreeWarDivMinusBtn_%s" % wid
			b_w_minus.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.reallocate_war_divisions(state, pid, wid, -1)
				if bool(r.get("ok", false)):
					_autosave_occasion("realocacao_frente")
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			tac_row.add_child(b_w_minus)

			var b_w_plus: Button = _make_action_btn("+1 DIV", pal["accent"] as Color, 22, 76)
			b_w_plus.name = "FreeWarDivPlusBtn_%s" % wid
			b_w_plus.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.reallocate_war_divisions(state, pid, wid, 1)
				if bool(r.get("ok", false)):
					_autosave_occasion("realocacao_frente")
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			tac_row.add_child(b_w_plus)

			var b_w_max: Button = _make_action_btn("MÁX", pal["ok"] as Color, 22, 76)
			b_w_max.name = "FreeWarDivMaxBtn_%s" % wid
			b_w_max.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.assign_max_war_divisions(state, pid, wid)
				if bool(r.get("ok", false)):
					_autosave_occasion("realocacao_frente")
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			tac_row.add_child(b_w_max)

			var b_w_off: Button = _make_action_btn("OFENSIVA", pal["warn"] as Color, 22, 76)
			b_w_off.name = "FreeWarOffensiveBtn_%s" % wid
			b_w_off.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.launch_war_offensive(state, pid, wid)
				if bool(r.get("ok", false)):
					_autosave_occasion("ofensiva_militar")
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			tac_row.add_child(b_w_off)

			var peace_row: HBoxContainer = HBoxContainer.new()
			peace_row.add_theme_constant_override("separation", 8)
			wvb.add_child(peace_row)

			var b_cease: Button = _make_action_btn("CESSAR-FOGO", pal["ok"] as Color, 22, 78)
			b_cease.name = "FreeWarCeasefireBtn_%s" % wid
			b_cease.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.propose_peace_or_ceasefire(state, pid, wid, false)
				if bool(r.get("ok", false)):
					_autosave_occasion("cessar_fogo")
					if _living_3d != null:
						var opp_c: String = def_id if pid == att_id else att_id
						_living_3d.call("spawn_diplomatic_flight", pid, opp_c)
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			peace_row.add_child(b_cease)

			var b_peace_pay: Button = _make_action_btn("PAZ NEGOCIADA ($25M)", pal["accent"] as Color, 22, 78)
			b_peace_pay.name = "FreeWarNegotiatedPeaceBtn_%s" % wid
			b_peace_pay.pressed.connect(func() -> void:
				var r: Dictionary = TerritoryControlSystemScript.propose_peace_or_ceasefire(state, pid, wid, true)
				if bool(r.get("ok", false)):
					_autosave_occasion("paz_negociada")
					if _living_3d != null:
						var opp_c2: String = def_id if pid == att_id else att_id
						_living_3d.call("spawn_diplomatic_flight", pid, opp_c2)
				_show_feedback(str(r.get("message", "")))
				refresh_all()
			)
			peace_row.add_child(b_peace_pay)

	if not state.recent_events.is_empty():
		_drawer_content.add_child(TacticalDividerScript.new().setup("BOLETIM GEOPOLÍTICO", 3))
		for i: int in range(mini(3, state.recent_events.size())):
			var ev_l: Label = Label.new()
			ev_l.text = str(state.recent_events[i])
			ev_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ev_l.add_theme_font_size_override("font_size", 22)
			ev_l.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			_drawer_content.add_child(ev_l)

	UIFxScript.enable_touch_scroll_passthrough(_drawer_content)


func _refresh_war_alert_banner() -> void:
	if _war_alert_banner == null or _war_alert_vbox == null or state == null:
		return
	for ch: Node in _war_alert_vbox.get_children():
		_war_alert_vbox.remove_child(ch)
		ch.queue_free()

	var pid: String = state.player_country_id
	var player_wars: Array[Dictionary] = []
	var under_attack: bool = false
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		if att_id == pid or def_id == pid:
			player_wars.append(w)
			if def_id == pid:
				under_attack = true

	if player_wars.is_empty():
		_war_alert_banner.visible = false
		return

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var accent_c: Color = pal["danger"] as Color if under_attack else pal["warn"] as Color
	_war_alert_banner.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 16, 14, 10, 0.94, accent_c))
	_war_alert_banner.visible = true

	# Prioriza alertas de defesa (sendo invadido) no topo!
	player_wars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_def: int = 1 if str(a.get("defender_id", "")) == pid else 0
		var b_def: int = 1 if str(b.get("defender_id", "")) == pid else 0
		return a_def > b_def
	)

	var w0: Dictionary = player_wars[0]
	var att0: String = str(w0.get("attacker_id", ""))
	var def0: String = str(w0.get("defender_id", ""))
	var tgt0: String = str(w0.get("target_territory_id", ""))
	var td0: Dictionary = state.territories.get(tgt0, {}) as Dictionary
	var is_def0: bool = (def0 == pid)
	var att_divs: int = int(w0.get("attacker_divisions", 1))
	var def_divs: int = int(td0.get("garrison_divisions", 0))
	var prog: float = float(w0.get("progress", 0.0))
	var last_d: float = float(w0.get("last_delta", 0.0))
	var eff_d: float = -last_d if is_def0 else last_d
	var trend_s: String = "▲ AVANÇANDO" if eff_d >= 0.0 else "▼ RECUANDO"

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	_war_alert_vbox.add_child(top_r)

	var ic: TextureRect = IconRegistryScript.make_icon_rect("shield" if is_def0 else "sword", 26, accent_c)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_r.add_child(ic)

	var title_l: Label = Label.new()
	title_l.name = "FreeWarAlertTitle"
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var extra_cnt: String = " (+%d)" % (player_wars.size() - 1) if player_wars.size() > 1 else ""
	title_l.text = ("ALERTA: VOCÊ ESTÁ SENDO INVADIDO EM %s!%s" if is_def0 else "INVASÃO ATIVA: ATACANDO %s%s") % [
		str(td0.get("name", tgt0)).to_upper(), extra_cnt
	]
	title_l.add_theme_font_size_override("font_size", 22)
	title_l.add_theme_color_override("font_color", accent_c)
	if disp_f != null:
		title_l.add_theme_font_override("font", disp_f)
	top_r.add_child(title_l)

	var focus_btn: Button = Button.new()
	focus_btn.name = "FreeWarAlertCommandBtn"
	focus_btn.text = "DEFENDER" if is_def0 else "COMANDAR"
	focus_btn.custom_minimum_size = Vector2(150, 52)
	focus_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_primary(focus_btn, 3, accent_c, false, 10, 4, 12)
	var cap_tgt: String = tgt0
	focus_btn.pressed.connect(func() -> void:
		selected_territory_id = cap_tgt
		_focus_territory(cap_tgt, false)
		_sheet_manual_hold = true
		set_sheet_expand_ratio(0.85, false)
		refresh_all()
	)
	top_r.add_child(focus_btn)

	var sub_l: Label = Label.new()
	sub_l.text = "%s (%d div) × %s (%d div) · Frente %+.0f%% · %s" % [
		state.get_nation_name(att0), att_divs, state.get_nation_name(def0), def_divs, prog, trend_s
	]
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.add_theme_font_size_override("font_size", 22)
	sub_l.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if mono_f != null:
		sub_l.add_theme_font_override("font", mono_f)
	_war_alert_vbox.add_child(sub_l)

	var norm_p: float = clampf((prog + 100.0) * 0.5, 0.0, 100.0)
	_war_alert_vbox.add_child(GradientProgressBarScript.new().setup(norm_p, 100.0, "emerald" if eff_d >= 0.0 else "coral", -1.0, 10.0))


# =============================================================================
# TAB 3: PAÍS (PARIDADE COMPLETA COM O MODO HISTÓRIA: TELEMETRIA, PILARES,
#        ORÇAMENTO POR SETOR + POSTURA FISCAL, REFINARIAS, MERCADO & TRATADOS)
# =============================================================================
func _adjust_free_budget_sector(sector_key: String, delta_pct: int) -> void:
	if state == null:
		return
	var b: Dictionary = (state.budget as Dictionary).duplicate(true)
	var keys: Array[String] = ["defense", "industry", "health", "science"]
	var cur: int = int(b.get(sector_key, 25))
	var next_val: int = clampi(cur + delta_pct, 5, 70)
	var diff: int = next_val - cur
	if diff == 0:
		return
	b[sector_key] = next_val
	var remaining: int = -diff
	var guard: int = 0
	while remaining != 0 and guard < 40:
		guard += 1
		var step_dir: int = 1 if remaining > 0 else -1
		var progressed: bool = false
		for k: String in keys:
			if k == sector_key or remaining == 0:
				continue
			var v: int = int(b.get(k, 25))
			var cand: int = clampi(v + step_dir, 5, 70)
			if cand != v:
				b[k] = cand
				remaining -= step_dir
				progressed = true
		if not progressed:
			break
	var r: Dictionary = FreeModeNationalOpsScript.set_budget(
		state,
		int(b.get("defense", 25)),
		int(b.get("industry", 25)),
		int(b.get("health", 25)),
		int(b.get("science", 25)),
		float(b.get("spending_rate", 1.0))
	)
	if bool(r.get("ok", false)):
		_autosave_occasion("orcamento")
	_show_feedback(str(r.get("message", "")))
	refresh_all()


func _add_free_pillar_bar(parent: VBoxContainer, label_txt: String, val_f: float, warn_at: float, preset_name: String, pal: Dictionary, mono_f: Font) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	var l1: Label = Label.new()
	l1.text = label_txt
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.add_theme_font_size_override("font_size", 24)
	l1.add_theme_color_override("font_color", pal["text_primary"] as Color)
	row.add_child(l1)

	var l2: Label = Label.new()
	l2.text = "%.0f / 100" % val_f
	l2.add_theme_font_size_override("font_size", 24)
	l2.add_theme_color_override("font_color", pal["danger"] as Color if val_f < warn_at else pal["accent"] as Color)
	if mono_f != null:
		l2.add_theme_font_override("font", mono_f)
	row.add_child(l2)

	parent.add_child(GradientProgressBarScript.new().setup(val_f, 100.0, preset_name, -1.0, 14.0))


func _make_free_stock_col(icon_key: String, val_f: float, tag_txt: String, col: Color, mono_f: Font) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.72)
	sb.set_border_width_all(1)
	sb.border_color = Color(col.r, col.g, col.b, 0.35)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)

	var ic: TextureRect = IconRegistryScript.make_icon_rect(icon_key, 26, col)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(ic)

	var vl: Label = Label.new()
	vl.text = "%.0f" % val_f
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vl.add_theme_font_size_override("font_size", 26)
	vl.add_theme_color_override("font_color", Color("#F5FAFF"))
	if mono_f != null:
		vl.add_theme_font_override("font", mono_f)
	vb.add_child(vl)

	var tl: Label = Label.new()
	tl.text = tag_txt
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.add_theme_font_size_override("font_size", 22)
	tl.add_theme_color_override("font_color", col)
	if mono_f != null:
		tl.add_theme_font_override("font", mono_f)
	vb.add_child(tl)
	return p


func _refresh_country_tab() -> void:
	for ch: Node in _country_box.get_children():
		_country_box.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var prev: Dictionary = FreeModeNationalOpsScript.preview_player_economy(state)

	_add_tab_header(_country_box, "GESTÃO NACIONAL · %s" % str(pn.get("name", "")).to_upper(), "country", pal, disp_f)

	var sub_l: Label = Label.new()
	sub_l.text = "Telemetria econômica, pilares do Estado, orçamento por setor, refinarias e mercado global."
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.add_theme_font_size_override("font_size", 22)
	sub_l.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_country_box.add_child(sub_l)

	# 1. Cartão de Balanço Fiscal Previsto (igual ao Modo História!)
	var gross_rev: float = float(prev.get("gross_revenue", 0.0))
	var upkeep_v: float = float(prev.get("upkeep", 0.0))
	var overext_v: float = float(prev.get("overextension", 0.0))
	var net_v: float = float(prev.get("net_treasury", 0.0))
	var rp_gain: float = float(prev.get("research_points_gain", 0.0))
	var net_col: Color = ok_col if net_v >= 0.0 else dng_col

	var fiscal_card: PanelContainer = PanelContainer.new()
	fiscal_card.name = "FiscalForecastCard"
	fiscal_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, dng_col if net_v < 0.0 else era_accent, 16))
	_country_box.add_child(fiscal_card)

	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	fiscal_card.add_child(fv)

	var fh_row: HBoxContainer = HBoxContainer.new()
	fh_row.add_theme_constant_override("separation", 10)
	fv.add_child(fh_row)

	var f_ic: TextureRect = IconRegistryScript.make_icon_rect("treasury", 30, era_accent)
	f_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh_row.add_child(f_ic)

	var fh_lbl: Label = Label.new()
	fh_lbl.text = "BALANÇO FISCAL PREVISTO"
	fh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh_lbl.add_theme_font_size_override("font_size", 26)
	fh_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		fh_lbl.add_theme_font_override("font", disp_f)
	fh_row.add_child(fh_lbl)

	var net_lbl: Label = Label.new()
	net_lbl.text = "%s$ %.1fM/T" % ["+" if net_v >= 0.0 else "-", absf(net_v)]
	net_lbl.add_theme_font_size_override("font_size", 32)
	net_lbl.add_theme_color_override("font_color", net_col)
	if mono_f != null:
		net_lbl.add_theme_font_override("font", mono_f)
	fh_row.add_child(net_lbl)

	var eq_lbl: Label = Label.new()
	eq_lbl.text = "Receita +$ %.1fM  −  Manutenção $ %.1fM  =  Saldo %s$ %.1fM  ·  +%.0f P&D/T" % [
		gross_rev, upkeep_v, "+" if net_v >= 0.0 else "-", absf(net_v), rp_gain
	]
	eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eq_lbl.add_theme_font_size_override("font_size", 22)
	eq_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		eq_lbl.add_theme_font_override("font", mono_f)
	fv.add_child(eq_lbl)

	if overext_v > 0.0 or int(pn.get("pact_breaker_count", 0)) > 0:
		var note_parts: Array[String] = []
		if overext_v > 0.0:
			note_parts.append("Sobrecarga Territorial: -$ %.1fM/T" % overext_v)
		if int(pn.get("pact_breaker_count", 0)) > 0:
			note_parts.append("Quebras de Pacto: %d" % int(pn.get("pact_breaker_count", 0)))
		var note_l: Label = Label.new()
		note_l.text = " · ".join(PackedStringArray(note_parts))
		note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_l.add_theme_font_size_override("font_size", 22)
		note_l.add_theme_color_override("font_color", warn_col)
		fv.add_child(note_l)

	# 2. Cartão de Pilares Nacionais & Estoques (4 colunas simétricas, igual ao Modo História!)
	var pillars_card: PanelContainer = PanelContainer.new()
	pillars_card.name = "PillarsForecastCard"
	pillars_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, Color(0, 0, 0, 0), 16))
	_country_box.add_child(pillars_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pillars_card.add_child(pv)

	pv.add_child(TacticalDividerScript.new().setup("LEITURA DOS PILARES & ESTOQUES", 3, era_accent))
	_add_free_pillar_bar(pv, "Saúde Pública", float(pn.get("health", 60.0)), 45.0, "emerald", pal, mono_f)
	_add_free_pillar_bar(pv, "Nível Industrial", float(pn.get("industry", 50.0)), 30.0, "gold", pal, mono_f)
	_add_free_pillar_bar(pv, "Pesquisa (P&D)", float(pn.get("research", 50.0)), 25.0, "cyan", pal, mono_f)
	_add_free_pillar_bar(pv, "Aprovação Popular", float(pn.get("approval", 60.0)), 40.0, "emerald", pal, mono_f)

	var stk: Dictionary = pn.get("stockpile", {}) as Dictionary
	var stock_row: HBoxContainer = HBoxContainer.new()
	stock_row.add_theme_constant_override("separation", 10)
	pv.add_child(stock_row)
	stock_row.add_child(_make_free_stock_col("ore", float(stk.get("ore", 0.0)), "MIN", era_accent, mono_f))
	stock_row.add_child(_make_free_stock_col("oil", float(stk.get("oil", 0.0)), "PET", warn_col, mono_f))
	stock_row.add_child(_make_free_stock_col("food", float(stk.get("food", 0.0)), "ALI", ok_col, mono_f))
	stock_row.add_child(_make_free_stock_col("science", float(pn.get("research_points", 0.0)), "P&D", sec_accent, mono_f))

	# 3. Controle Orçamentário Completo por Setor (Barras + Botões -5% / +5% + Presets + Postura Fiscal!)
	var budget_card: PanelContainer = PanelContainer.new()
	budget_card.name = "FreeBudgetAllocationCard"
	budget_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, Color(0, 0, 0, 0), 16))
	_country_box.add_child(budget_card)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	budget_card.add_child(bv)

	bv.add_child(TacticalDividerScript.new().setup("CONTROLE ORÇAMENTÁRIO (SOMA = 100%)", 3, era_accent))
	var b_cur: Dictionary = state.budget
	for s_v: Variant in [
		{"key": "defense", "label": "Defesa & Forças Armadas", "col": dng_col, "preset": "coral"},
		{"key": "industry", "label": "Indústria & Siderurgia", "col": warn_col, "preset": "gold"},
		{"key": "health", "label": "Saúde & Saneamento", "col": ok_col, "preset": "emerald"},
		{"key": "science", "label": "Ciência & P&D Militar", "col": era_accent, "preset": "cyan"}
	]:
		var s: Dictionary = s_v as Dictionary
		var skey: String = str(s["key"])
		var pct: int = int(b_cur.get(skey, 25))
		var scol: Color = s["col"] as Color

		var rail_h: HBoxContainer = HBoxContainer.new()
		rail_h.add_theme_constant_override("separation", 12)
		bv.add_child(rail_h)

		var mcol: VBoxContainer = VBoxContainer.new()
		mcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mcol.alignment = BoxContainer.ALIGNMENT_CENTER
		mcol.add_theme_constant_override("separation", 6)
		rail_h.add_child(mcol)

		var tr_row: HBoxContainer = HBoxContainer.new()
		mcol.add_child(tr_row)
		var sl: Label = Label.new()
		sl.text = str(s["label"])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.add_theme_font_size_override("font_size", 23)
		sl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		tr_row.add_child(sl)

		var pl: Label = Label.new()
		pl.text = "%d%%" % pct
		pl.add_theme_font_size_override("font_size", 26)
		pl.add_theme_color_override("font_color", scol)
		if mono_f != null:
			pl.add_theme_font_override("font", mono_f)
		tr_row.add_child(pl)

		mcol.add_child(GradientProgressBarScript.new().setup(float(pct), 70.0, str(s["preset"]), -1.0, 16.0))

		var st_box: HBoxContainer = HBoxContainer.new()
		st_box.add_theme_constant_override("separation", 6)
		rail_h.add_child(st_box)

		var b_min: Button = Button.new()
		b_min.name = "FreeBudgetMinus_%s" % skey
		b_min.text = "−"
		b_min.custom_minimum_size = Vector2(74, 78)
		b_min.add_theme_font_size_override("font_size", 32)
		UIFxScript.style_secondary(b_min, 3, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color, 4, 4, 12)
		var cap_k1: String = skey
		b_min.pressed.connect(func() -> void: _adjust_free_budget_sector(cap_k1, -5))
		st_box.add_child(b_min)

		var b_pls: Button = Button.new()
		b_pls.name = "FreeBudgetPlus_%s" % skey
		b_pls.text = "+"
		b_pls.custom_minimum_size = Vector2(74, 78)
		b_pls.add_theme_font_size_override("font_size", 32)
		UIFxScript.style_secondary(b_pls, 3, scol, scol, 4, 4, 12)
		var cap_k2: String = skey
		b_pls.pressed.connect(func() -> void: _adjust_free_budget_sector(cap_k2, 5))
		st_box.add_child(b_pls)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	bv.add_child(preset_row)
	for pr_v: Variant in [
		{"lbl": "EQUILIBRADO", "v": [25, 25, 25, 25]},
		{"lbl": "GUERRA", "v": [45, 25, 15, 15]},
		{"lbl": "INDÚSTRIA", "v": [15, 45, 20, 20]},
		{"lbl": "CIÊNCIA", "v": [15, 20, 20, 45]}
	]:
		var pr: Dictionary = pr_v as Dictionary
		var arr: Array = pr["v"] as Array
		var pb: Button = _make_action_btn(str(pr["lbl"]), era_accent, 22, 74)
		pb.pressed.connect(func() -> void:
			var r: Dictionary = FreeModeNationalOpsScript.set_budget(state, int(arr[0]), int(arr[1]), int(arr[2]), int(arr[3]), float(state.budget.get("spending_rate", 1.0)))
			if bool(r.get("ok", false)):
				_autosave_occasion("orcamento")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		preset_row.add_child(pb)

	bv.add_child(TacticalDividerScript.new().setup("POSTURA FISCAL DO ESTADO", 3, pal["text_secondary"] as Color))
	var rate_row: HBoxContainer = HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 8)
	bv.add_child(rate_row)
	var cur_rate: float = float(b_cur.get("spending_rate", 1.0))
	for rt_v: Variant in [
		{"val": 0.85, "lbl": "AUSTERIDADE\n0.85×"},
		{"val": 1.0, "lbl": "PADRÃO\n1.00×"},
		{"val": 1.2, "lbl": "EMERGÊNCIA\n1.20×"}
	]:
		var rt: Dictionary = rt_v as Dictionary
		var r_val: float = float(rt["val"])
		var is_sel: bool = is_equal_approx(cur_rate, r_val)
		var rb: Button = Button.new()
		rb.text = str(rt["lbl"])
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 88)
		rb.add_theme_font_size_override("font_size", 22)
		if disp_f != null:
			rb.add_theme_font_override("font", disp_f)
		if is_sel:
			UIFxScript.style_primary(rb, 3, era_accent, true, 10, 8, 14)
		else:
			UIFxScript.style_secondary(rb, 3, HollowayThemeScript.BORDER_TECH, pal["text_secondary"] as Color, 10, 8, 14)
		rb.pressed.connect(func() -> void:
			var r: Dictionary = FreeModeNationalOpsScript.set_budget(
				state,
				int(state.budget.get("defense", 25)),
				int(state.budget.get("industry", 25)),
				int(state.budget.get("health", 25)),
				int(state.budget.get("science", 25)),
				r_val
			)
			if bool(r.get("ok", false)):
				_autosave_occasion("postura_fiscal")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		rate_row.add_child(rb)

	# 4. Programa Nacional de Indústria Petrolífera & Mercado Global
	var oil_card: PanelContainer = PanelContainer.new()
	oil_card.name = "FreeOilAndMarketCard"
	oil_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, warn_col, 16))
	_country_box.add_child(oil_card)
	var ov: VBoxContainer = VBoxContainer.new()
	ov.add_theme_constant_override("separation", 10)
	oil_card.add_child(ov)

	ov.add_child(TacticalDividerScript.new().setup("INDÚSTRIA PETROLÍFERA & MERCADO GLOBAL", 3, warn_col))
	var oil_lv: int = state.oil_industry_level
	var oil_bonus: float = FreeModeNationalOpsScript.OIL_UPGRADE_BONUS[clampi(oil_lv, 0, 3)]
	var oil_info: Label = Label.new()
	oil_info.text = "Refinarias Nacionais: Nível %d/3 · Produção Permanente: +%.0f PET por turno" % [oil_lv, oil_bonus]
	oil_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	oil_info.add_theme_font_size_override("font_size", 22)
	oil_info.add_theme_color_override("font_color", pal["text_primary"] as Color)
	ov.add_child(oil_info)
	ov.add_child(GradientProgressBarScript.new().setup(float(oil_lv), 3.0, "gold", -1.0, 14.0))

	var oil_cost: float = FreeModeNationalOpsScript.OIL_UPGRADE_COSTS[mini(oil_lv, 2)]
	var oil_btn: Button = _make_action_btn(
		"INDÚSTRIA PETROLÍFERA MÁXIMA (3/3 · +10 PET/T)" if oil_lv >= 3 else "EXPANDIR REFINARIAS (NV %d→%d · $ %.0fM)" % [oil_lv, oil_lv + 1, oil_cost],
		warn_col,
		23,
		88
	)
	oil_btn.disabled = (oil_lv >= 3)
	IconRegistryScript.apply_button_icon(oil_btn, "refinery", warn_col)
	oil_btn.pressed.connect(func() -> void:
		var r: Dictionary = FreeModeNationalOpsScript.invest_oil_industry(state)
		if bool(r.get("ok", false)):
			_autosave_occasion("refinaria")
		_show_feedback(str(r.get("message", "")))
		refresh_all()
	)
	ov.add_child(oil_btn)

	var mkt_row: HBoxContainer = HBoxContainer.new()
	mkt_row.add_theme_constant_override("separation", 8)
	ov.add_child(mkt_row)
	for mk_v: Variant in [
		{"k": "ore", "ic": "ore", "lbl": "+12 MIN · $18M", "c": era_accent},
		{"k": "oil", "ic": "oil", "lbl": "+12 PET · $22M", "c": warn_col},
		{"k": "food", "ic": "food", "lbl": "+12 ALI · $16M", "c": ok_col}
	]:
		var mk: Dictionary = mk_v as Dictionary
		var rk: String = str(mk["k"])
		var mb: Button = _make_action_btn(str(mk["lbl"]), mk["c"] as Color, 22, 86)
		IconRegistryScript.apply_button_icon(mb, str(mk["ic"]), mk["c"] as Color, false, 24)
		mb.pressed.connect(func() -> void:
			var r: Dictionary = FreeModeNationalOpsScript.buy_market_lot(state, rk)
			if bool(r.get("ok", false)):
				_autosave_occasion("mercado_global")
			_show_feedback(str(r.get("message", "")))
			refresh_all()
		)
		mkt_row.add_child(mb)

	# 5. Automação Militar & Trava Fiscal (Modo Livre)
	var ar_card: PanelContainer = PanelContainer.new()
	ar_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, ok_col, 16))
	_country_box.add_child(ar_card)
	var arv: VBoxContainer = VBoxContainer.new()
	arv.add_theme_constant_override("separation", 10)
	ar_card.add_child(arv)

	arv.add_child(TacticalDividerScript.new().setup("AUTOMAÇÃO MILITAR & RESERVA SEGURA", 3, ok_col))
	var ar_on: bool = bool(state.auto_recruit_config.get("enabled", false))
	var ar_tgt: int = int(state.auto_recruit_config.get("target_divisions", 12))
	var ar_res: float = float(state.auto_recruit_config.get("min_treasury_reserve", 40.0))
	var ar_lbl: Label = Label.new()
	ar_lbl.text = "Auto-Recrutamento: %s · Meta: %d divisões · Só recruta com Caixa acima de $ %.0fM e saldo positivo." % [
		"ATIVO" if ar_on else "DESATIVADO", ar_tgt, ar_res
	]
	ar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ar_lbl.add_theme_font_size_override("font_size", 22)
	ar_lbl.add_theme_color_override("font_color", ok_col if ar_on else pal["text_secondary"] as Color)
	arv.add_child(ar_lbl)

	var ar_row: HBoxContainer = HBoxContainer.new()
	ar_row.add_theme_constant_override("separation", 8)
	arv.add_child(ar_row)
	var ar_toggle: Button = _make_action_btn("DESATIVAR AUTO-RECRUT." if ar_on else "ATIVAR AUTO-RECRUT.", ok_col if not ar_on else warn_col, 22, 84)
	ar_toggle.pressed.connect(func() -> void: _on_auto_recruit_changed(not ar_on, ar_tgt))
	ar_row.add_child(ar_toggle)
	var ar_dec: Button = _make_action_btn("META −2", pal["text_secondary"] as Color, 22, 84)
	ar_dec.pressed.connect(func() -> void: _on_auto_recruit_changed(ar_on, maxi(4, ar_tgt - 2)))
	ar_row.add_child(ar_dec)
	var ar_inc: Button = _make_action_btn("META +2", era_accent, 22, 84)
	ar_inc.pressed.connect(func() -> void: _on_auto_recruit_changed(ar_on, mini(40, ar_tgt + 2)))
	ar_row.add_child(ar_inc)

	# 6. Tratados Ativos & Rotas Comerciais
	var tr_card: PanelContainer = PanelContainer.new()
	tr_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, false, 20, sec_accent, 16))
	_country_box.add_child(tr_card)
	var trv: VBoxContainer = VBoxContainer.new()
	trv.add_theme_constant_override("separation", 8)
	tr_card.add_child(trv)

	trv.add_child(TacticalDividerScript.new().setup("TRATADOS ATIVOS & ROTAS COMERCIAIS", 3, sec_accent))
	var tr_found: int = 0
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		if pa != pid and pb != pid:
			continue
		tr_found += 1
		var other: String = pb if pa == pid else pa
		var tl: Label = Label.new()
		tl.text = "%s com %s (%d turnos restantes — rota comercial prioritária ativa)" % [str(tr.get("label", "Tratado")), state.get_nation_name(other), int(tr.get("turns_remaining", 1))]
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_size_override("font_size", 22)
		tl.add_theme_color_override("font_color", ok_col)
		trv.add_child(tl)
	if tr_found == 0:
		var none_l: Label = Label.new()
		none_l.text = "Nenhum tratado ativo no momento. Toque em um país no Mapa para assinar acordos comerciais, pactos de não-agressão ou alianças."
		none_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_l.add_theme_font_size_override("font_size", 22)
		none_l.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		trv.add_child(none_l)

	UIFxScript.enable_touch_scroll_passthrough(_country_box)


func _add_tab_header(parent: VBoxContainer, title_txt: String, help_key: String, pal: Dictionary, disp_f: Font) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = title_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	row.add_child(lbl)

	var hb: Button = Button.new()
	hb.custom_minimum_size = Vector2(62, 58)
	hb.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(hb, 3, pal["accent"] as Color, pal["accent"] as Color, 6, 6, 12)
	IconRegistryScript.apply_button_icon(hb, "help", pal["accent"] as Color, true, 28)
	hb.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.pressed.connect(func() -> void: _request_advisor_or_sheet(help_key))
	row.add_child(hb)


# =============================================================================
# MODAIS: EPÍLOGO DINÂMICO, ARCOS NARRATIVOS/EVENTOS, PROPOSTAS, BASTIDORES & '?'
# =============================================================================
func _present_pending_free_event_if_any() -> void:
	if state == null:
		return
	if typeof(state.pending_ending) == TYPE_DICTIONARY and _free_ending_modal != null:
		_show_free_ending_modal(state.pending_ending as Dictionary)
		return
	if typeof(state.pending_free_event) != TYPE_DICTIONARY or _free_event_modal == null:
		return
	var ev: Dictionary = state.pending_free_event as Dictionary
	var is_twist: bool = bool(ev.get("is_twist", false))
	var is_story: bool = bool(ev.get("is_storylet", false))
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)

	for ch: Node in _free_event_box.get_children():
		_free_event_box.remove_child(ch)
		ch.queue_free()

	var kicker_txt: String = "EVENTO CONTEMPORÂNEO · %s" % str(ev.get("category", "GLOBAL")).to_upper()
	var kicker_col: Color = pal["accent_secondary"] as Color
	if is_twist:
		kicker_txt = "GRANDE REVIRAVOLTA · MODO LIVRE 2026+"
		kicker_col = pal["warn"] as Color
	elif is_story:
		kicker_txt = "CRÔNICA NACIONAL · MODO LIVRE 2026+"
	var ev_icon: String = str(ev.get("icon", "warning" if is_twist else ("document" if is_story else "megaphone")))
	_free_event_box.add_child(IconRegistryScript.make_icon_label_row(
		ev_icon,
		kicker_txt,
		kicker_col,
		kicker_col,
		22,
		24,
		null,
		8,
		true
	))

	var tit_l: Label = Label.new()
	tit_l.name = "FreeEventModalTitle"
	tit_l.text = str(ev.get("title", "Despacho Global"))
	tit_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tit_l.add_theme_font_size_override("font_size", 32)
	tit_l.add_theme_color_override("font_color", pal["warn"] as Color if is_twist else pal["accent"] as Color)
	if disp_f != null:
		tit_l.add_theme_font_override("font", disp_f)
	_free_event_box.add_child(tit_l)

	var desc_l: Label = Label.new()
	desc_l.name = "FreeEventModalBody"
	desc_l.text = str(ev.get("body", ev.get("description", "")))
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_font_size_override("font_size", 24)
	desc_l.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_free_event_box.add_child(desc_l)

	for ch_v: Variant in (ev.get("choices", []) as Array):
		var ch_d: Dictionary = ch_v as Dictionary
		var ch_id: String = str(ch_d.get("id", ""))
		var btn: Button = _make_action_btn(str(ch_d.get("label", "Escolher")), pal["warn"] as Color if is_twist else pal["accent"] as Color, 23, 92)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(func() -> void:
			var r: Dictionary = {}
			if is_twist:
				r = FreeModeTwistsSystemScript.resolve_twist_choice(state, ch_id)
			elif is_story:
				r = FreeModeStoryEngineScript.resolve_storylet_choice(state, ch_id)
			else:
				r = FreeModeEventSystemScript.resolve_event(state, ch_id)
			_free_event_modal.visible = false
			_show_feedback(str(r.get("message", "")))
			_autosave_occasion("evento_global")
			refresh_all()
		)
		_free_event_box.add_child(btn)

	UIFxScript.enable_touch_scroll_passthrough(_free_event_box)
	_free_event_modal.visible = true


func _show_free_ending_modal(ending: Dictionary) -> void:
	if _free_ending_modal == null or _free_ending_box == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var disp_f: Font = HollowayThemeScript.get_font_display(3)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var is_vic: bool = bool(ending.get("is_victory", true))
	var acc_col: Color = (pal["ok"] if is_vic else pal["danger"]) as Color

	# Persiste automaticamente na aba Modo Livre da Sala de Legado (user://profile_legacy.json)!
	var leg_res: Dictionary = {}
	var eid_key: String = "%s|%s" % [state.campaign_id, str(ending.get("id", ""))]
	if not _recorded_free_endings_keys.has(eid_key):
		_recorded_free_endings_keys[eid_key] = true
		leg_res = LegacyProfileManagerScript.record_free_mode_completion(state, ending)
	else:
		leg_res = {"newly_unlocked_ending": false, "counterfactual_suggestion": LegacyProfileManagerScript.pick_free_mode_counterfactual(LegacyProfileManagerScript.load_profile(), str(ending.get("id", "")))}

	for ch: Node in _free_ending_box.get_children():
		_free_ending_box.remove_child(ch)
		ch.queue_free()

	_free_ending_box.add_child(IconRegistryScript.make_icon_label_row(
		str(ending.get("icon", "trophy" if is_vic else "flag_white")),
		"MARCO HISTÓRICO ALCANÇADO · %s" % str(ending.get("ended_at_date", "2026")) if is_vic else "QUEDA HISTÓRICA · %s" % str(ending.get("ended_at_date", "2026")),
		acc_col,
		acc_col,
		22,
		28,
		mono_f,
		10,
		true
	))

	var t_lbl: Label = Label.new()
	t_lbl.name = "FreeEndingTitle"
	t_lbl.text = str(ending.get("title", "EPÍLOGO DO MODO LIVRE"))
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 34)
	t_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		t_lbl.add_theme_font_override("font", disp_f)
	_free_ending_box.add_child(t_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = str(ending.get("subtitle", ""))
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 24)
	sub_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	_free_ending_box.add_child(sub_lbl)

	var badge_txt: String = "NOVO FINAL DESBLOQUEADO NA SALA DE LEGADO!" if bool(leg_res.get("newly_unlocked_ending", false)) else "FINAL REGISTRADO NA SALA DE LEGADO (MODO LIVRE)"
	_free_ending_box.add_child(IconRegistryScript.make_icon_label_row("trophy", badge_txt, pal["accent"] as Color, pal["accent"] as Color, 22, 22, mono_f))

	var body_lbl: Label = Label.new()
	body_lbl.name = "FreeEndingNarrative"
	body_lbl.text = str(ending.get("narrative", ""))
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.add_theme_font_size_override("font_size", 24)
	body_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_free_ending_box.add_child(body_lbl)

	var score_l: Label = Label.new()
	score_l.text = "Territórios: %d/40 · Pico: %.0f%% · Turno %d · Pontuação: %.0f" % [
		int(ending.get("territories_owned", 1)),
		float(ending.get("peak_territory_share", state.peak_territory_share)) * 100.0,
		int(ending.get("total_turns", 1)),
		float(ending.get("final_score", 0.0))
	]
	score_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	score_l.add_theme_font_size_override("font_size", 23)
	score_l.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
	if mono_f != null:
		score_l.add_theme_font_override("font", mono_f)
	_free_ending_box.add_child(score_l)

	var hls: Array = ending.get("highlights", []) as Array
	if not hls.is_empty():
		_free_ending_box.add_child(TacticalDividerScript.new().setup("MARCOS DA SUA HISTÓRIA", 3, acc_col))
		for h_v: Variant in hls:
			_free_ending_box.add_child(IconRegistryScript.make_icon_label_row("star", str(h_v), acc_col, pal["text_secondary"] as Color, 22, 20))

	var cf: Dictionary = leg_res.get("counterfactual_suggestion", {}) as Dictionary
	if not cf.is_empty():
		_free_ending_box.add_child(TacticalDividerScript.new().setup("E SE? PRÓXIMO FINAL NA SALA DE LEGADO", 3, pal["accent"] as Color))
		var cf_l: Label = Label.new()
		cf_l.text = "%s — %s" % [str(cf.get("mystery_title", "")), str(cf.get("counterfactual_hint", ""))]
		cf_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cf_l.add_theme_font_size_override("font_size", 22)
		cf_l.add_theme_color_override("font_color", pal["accent"] as Color)
		_free_ending_box.add_child(cf_l)

	var les_l: Label = Label.new()
	les_l.text = str(ending.get("lesson", ""))
	les_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	les_l.add_theme_font_size_override("font_size", 22)
	les_l.add_theme_color_override("font_color", pal["ok"] as Color if is_vic else pal["warn"] as Color)
	_free_ending_box.add_child(les_l)

	if bool(ending.get("can_continue_sandbox", false)):
		var cont_b: Button = Button.new()
		cont_b.name = "FreeEndingContinueSandboxBtn"
		cont_b.text = "CONTINUAR JOGANDO LIVREMENTE"
		cont_b.custom_minimum_size = Vector2(0, 96)
		cont_b.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			cont_b.add_theme_font_override("font", disp_f)
		UIFxScript.style_primary(cont_b, 3, pal["ok"] as Color, true, 16, 12, 14)
		cont_b.pressed.connect(func() -> void:
			state.pending_ending = null
			_free_ending_modal.visible = false
			FreeModeStateScript.save_game(state)
			_present_pending_free_event_if_any()
		)
		_free_ending_box.add_child(cont_b)

	var menu_b: Button = _make_action_btn("VOLTAR AO MENU PRINCIPAL", pal["accent"] as Color, 23, 82)
	menu_b.pressed.connect(func() -> void:
		state.pending_ending = null
		_free_ending_modal.visible = false
		_on_exit_to_title()
	)
	_free_ending_box.add_child(menu_b)

	UIFxScript.enable_touch_scroll_passthrough(_free_ending_box)
	_free_ending_modal.visible = true


func _open_proposals_modal() -> void:
	if state == null:
		return
	for ch: Node in _proposals_box.get_children():
		_proposals_box.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	if state.pending_ai_proposals.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "Nenhuma proposta pendente neste trimestre. Avance turnos para receber ofertas comerciais, pactos de não-agressão e alianças de outros governos."
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_font_size_override("font_size", 24)
		empty_l.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_proposals_box.add_child(empty_l)
	else:
		for prop_v: Variant in state.pending_ai_proposals:
			var prop: Dictionary = prop_v as Dictionary
			var prop_id: String = str(prop["id"])
			var from_cid: String = str(prop.get("from_id", ""))
			var pcard: PanelContainer = PanelContainer.new()
			pcard.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 16, 18, 14, 0.90, pal["ok"] as Color))
			_proposals_box.add_child(pcard)

			var pv: VBoxContainer = VBoxContainer.new()
			pv.add_theme_constant_override("separation", 8)
			pcard.add_child(pv)

			var pl: Label = Label.new()
			pl.text = str(prop.get("message", ""))
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.add_theme_font_size_override("font_size", 23)
			pl.add_theme_color_override("font_color", pal["text_primary"] as Color)
			pv.add_child(pl)

			var act_r: HBoxContainer = HBoxContainer.new()
			act_r.add_theme_constant_override("separation", 10)
			pv.add_child(act_r)

			var acc_b: Button = _make_action_btn("ACEITAR TRATADO", pal["ok"] as Color, 22, 82)
			acc_b.pressed.connect(func() -> void:
				var r: Dictionary = TreatySystemScript.respond_to_ai_proposal(state, prop_id, true)
				if bool(r.get("ok", false)):
					_autosave_occasion("proposta_aceita")
					if _living_3d != null and not from_cid.is_empty():
						_living_3d.call("spawn_diplomatic_flight", from_cid, state.player_country_id)
				_show_feedback(str(r.get("message", "")))
				_open_proposals_modal()
				refresh_all()
			)
			act_r.add_child(acc_b)

			var rej_b: Button = _make_action_btn("RECUSAR", pal["danger"] as Color, 22, 82)
			rej_b.pressed.connect(func() -> void:
				var r: Dictionary = TreatySystemScript.respond_to_ai_proposal(state, prop_id, false)
				_autosave_occasion("proposta_recusada")
				_show_feedback(str(r.get("message", "")))
				_open_proposals_modal()
				refresh_all()
			)
			act_r.add_child(rej_b)

	UIFxScript.enable_touch_scroll_passthrough(_proposals_box)
	_proposals_modal.visible = true


func _open_intrigue_modal() -> void:
	if state == null:
		return
	var all_ids: Array = state.nations.keys()
	all_ids.sort()
	if not state.nations.has(_intrigue_a) or _intrigue_a == state.player_country_id:
		_intrigue_a = "sen" if state.player_country_id != "sen" else "mar"
	if not state.nations.has(_intrigue_b) or _intrigue_b == state.player_country_id or _intrigue_b == _intrigue_a:
		_intrigue_b = "esp" if state.player_country_id != "esp" else "fra"

	for ch: Node in _intrigue_box.get_children():
		_intrigue_box.remove_child(ch)
		ch.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var intro: Label = Label.new()
	intro.text = "Escolha dois países (Alvo 1 e Alvo 2) para aproximá-los diplomaticamente ou instigar atrito nos bastidores. Toque em '?' acima para ver o guia do Comandante."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 22)
	intro.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_intrigue_box.add_child(intro)

	var pair_row: HBoxContainer = HBoxContainer.new()
	pair_row.add_theme_constant_override("separation", 10)
	_intrigue_box.add_child(pair_row)

	var btn_a: Button = _make_action_btn("ALVO 1: %s" % state.get_nation_name(_intrigue_a).to_upper(), pal["accent"] as Color, 22, 84)
	btn_a.pressed.connect(func() -> void:
		_intrigue_a = _cycle_foreign_nation(all_ids, _intrigue_a, _intrigue_b)
		_open_intrigue_modal()
	)
	pair_row.add_child(btn_a)

	var btn_b: Button = _make_action_btn("ALVO 2: %s" % state.get_nation_name(_intrigue_b).to_upper(), pal["accent_secondary"] as Color, 22, 84)
	btn_b.pressed.connect(func() -> void:
		_intrigue_b = _cycle_foreign_nation(all_ids, _intrigue_b, _intrigue_a)
		_open_intrigue_modal()
	)
	pair_row.add_child(btn_b)

	var fav_ab: Dictionary = TreatySystemScript.compute_favorability(state, _intrigue_a, _intrigue_b)
	var t_ab: float = float(fav_ab.get("tension", state.get_tension(_intrigue_a, _intrigue_b)))
	var f_ab: float = float(fav_ab.get("score", 50.0))
	var tl: Label = Label.new()
	tl.name = "FreeIntrigueFavorabilityLabel"
	tl.text = "Tensão %s ↔ %s: %.0f/100 · Favorabilidade: %.0f%% (%s)" % [
		state.get_nation_name(_intrigue_a),
		state.get_nation_name(_intrigue_b),
		t_ab,
		f_ab,
		str(fav_ab.get("label", "Pragmático"))
	]
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_theme_font_size_override("font_size", 23)
	tl.add_theme_color_override("font_color", pal["danger"] as Color if t_ab >= 70.0 else pal["accent"] as Color)
	_intrigue_box.add_child(tl)
	_intrigue_box.add_child(GradientProgressBarScript.new().setup(t_ab, 100.0, "coral" if t_ab >= 70.0 else "cyan", -1.0, 12.0))
	_intrigue_box.add_child(GradientProgressBarScript.new().setup(f_ab, 100.0, str(fav_ab.get("bar_preset", "cyan")), -1.0, 10.0))

	for op_v: Variant in IntrigueSystemScript.get_operations():
		var op: Dictionary = op_v as Dictionary
		var op_id: String = str(op["id"])
		var oc: PanelContainer = PanelContainer.new()
		oc.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(3, 14, 16, 12, 0.88))
		_intrigue_box.add_child(oc)

		var ov: VBoxContainer = VBoxContainer.new()
		ov.add_theme_constant_override("separation", 6)
		oc.add_child(ov)

		var ol: Label = Label.new()
		ol.text = "%s · $ %.0fM" % [str(op["label"]), float(op["cost_treasury"])]
		ol.add_theme_font_size_override("font_size", 24)
		ol.add_theme_color_override("font_color", pal["text_primary"] as Color)
		ov.add_child(ol)

		var od: Label = Label.new()
		od.text = str(op["description"])
		od.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		od.add_theme_font_size_override("font_size", 22)
		od.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		ov.add_child(od)

		var exec_b: Button = _make_action_btn("EXECUTAR OPERAÇÃO", pal["accent_secondary"] as Color, 22, 80)
		exec_b.pressed.connect(func() -> void:
			var r: Dictionary = IntrigueSystemScript.execute_operation(state, state.player_country_id, _intrigue_a, _intrigue_b, op_id)
			if bool(r.get("ok", false)):
				_autosave_occasion("bastidores")
				if _living_3d != null:
					_living_3d.call("spawn_diplomatic_flight", state.player_country_id, _intrigue_a)
			_show_feedback(str(r.get("message", "")))
			_open_intrigue_modal()
			refresh_all()
		)
		ov.add_child(exec_b)

	UIFxScript.enable_touch_scroll_passthrough(_intrigue_box)
	_intrigue_modal.visible = true


func _request_advisor_or_sheet(context_id: String) -> void:
	if context_id in ["map", "cabinet", "country", "workshop"]:
		if get_signal_connection_list("advisor_help_requested").size() > 0:
			advisor_help_requested.emit("free_" + context_id)
			return
	_open_commander_help(context_id)


func open_commander_glossary(context_id: String = "map") -> void:
	var clean_key: String = context_id.trim_prefix("free_")
	_open_commander_help(clean_key)


func _open_commander_help(context_id: String) -> void:
	if _help_sheet == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(3)
	var acc: Color = pal["accent"] as Color
	var sec: Color = pal["accent_secondary"] as Color
	var ok_c: Color = pal["ok"] as Color
	var warn_c: Color = pal["warn"] as Color
	var dng_c: Color = pal["danger"] as Color

	var items: Array = []
	var header: String = "COMANDANTE DE ESTADO · MODO LIVRE"
	if context_id == "intrigue":
		header = "COMANDANTE DE ESTADO · BASTIDORES"
		items = [
			{
				"icon": "spy",
				"title": "O que é Bastidores (Alvo 1 e Alvo 2)?",
				"color": sec,
				"body": "Aqui você influencia a relação entre DOIS OUTROS países — por exemplo, Alvo 1 = Senegal e Alvo 2 = Espanha. Toque nos botões ALVO 1 e ALVO 2 para escolher qualquer par entre as 40 nações do globo."
			},
			{
				"icon": "handshake",
				"title": "Aproximação & Mediação de Paz",
				"color": ok_c,
				"body": "Reduzem a tensão entre os dois países escolhidos, podem encerrar guerras locais em curso e aumentam sua Legitimidade global perante todas as nações."
			},
			{
				"icon": "warning",
				"title": "Sussurro Diplomático (+16) & Bandeira Falsa (+28)",
				"color": dng_c,
				"body": "Elevam o atrito nos bastidores. Se a tensão entre Alvo 1 e Alvo 2 chegar a 78 ou mais, estoura uma guerra real entre eles! CUIDADO: se sua Bandeira Falsa for desmascarada, os dois países selam paz imediata entre si e declaram guerra conjunta contra você."
			}
		]
	elif context_id == "proposals":
		header = "COMANDANTE DE ESTADO · PROPOSTAS"
		items = [
			{
				"icon": "handshake",
				"title": "Propostas Diplomáticas & Rotas Mercantes",
				"color": ok_c,
				"body": "As outras 39 nações enviam ofertas de Não-Agressão (12T), Comércio/Recursos (16T) e Aliança (20T). Ao assinar contratos, seus navios mercantes e aviões civis passam a priorizar rotas com seus parceiros no Mapa Vivo 3D!"
			},
			{
				"icon": "lock",
				"title": "Tratados Vinculantes & Quebra de Pacto",
				"color": dng_c,
				"body": "Enquanto um tratado estiver ativo, o botão de guerra fica travado com cadeado. Romper um pacto libera o ataque mas derruba -30 de Legitimidade e aplica a marca 'Quebrador de Pactos' (-40% na aceitação global)."
			}
		]
	elif context_id == "cabinet":
		header = "COMANDANTE DE ESTADO · GABINETE"
		items = [
			{
				"icon": "defense",
				"title": "Os 4 Ministérios no Modo Livre",
				"color": acc,
				"body": "Mesmo sistema completo do Modo História: nomeie ministros de Defesa, Economia, Saúde e Ciência. Competência e lealdade multiplicam força militar, receita fiscal, saúde e P&D."
			}
		]
	elif context_id == "country":
		header = "COMANDANTE DE ESTADO · GESTÃO DO PAÍS"
		items = [
			{
				"icon": "treasury",
				"title": "Orçamento, Auto-Recrutamento Seguro & Mercado",
				"color": acc,
				"body": "Acompanhe a previsão do trimestre em tempo real, invista em Refinarias (até +10 PET/T), compre lotes no Mercado Global e ative o Auto-Recrutamento — que só mobiliza divisões quando o Caixa está acima da reserva segura e com saldo líquido positivo!"
			}
		]
	elif context_id == "workshop":
		header = "COMANDANTE DE ESTADO · OFICINA 3D & AUTOMAÇÃO"
		items = [
			{
				"icon": "tank",
				"title": "Hangar 3D, 144 Peças & Auto-Produção",
				"color": sec,
				"body": "Oficina completa idêntica ao Modo História: gire seus Tanques, Aviões e Navios em 360°, pesquise peças com P&D, valide projetos pelos engenheiros, pause/cancele lotes, aposente/exporte unidades e ative Auto-Produção com trava fiscal!"
			}
		]
	else:
		items = [
			{
				"icon": "globe",
				"title": "Mapa Vivo 3D: Rotas Mercantes, Diplomáticas e de Guerra",
				"color": acc,
				"body": "• Rotas Verdes/Âmbar: navios mercantes, navios de passageiros (ex.: Santos ↔ Fortaleza) e aviões civis priorizando países com tratados ativos.\n• Rotas Ciano: voos diplomáticos oficiais ao fechar acordos.\n• Rotas Vermelhas: tanques, caças e escoltas avançando em guerras abertas."
			},
			{
				"icon": "infantry",
				"title": "Barra Lateral de Forças, Guarnições & Invasão Natal",
				"color": warn_c,
				"body": "Use os 4 ícones à direita (Tanques, Aviões, Navios, Tropas) para inspecionar sua frota e ativar o Auto-Recrutamento seguro. Distribua guarnições em cada território (+1 / -1 / MÁX) para proteger sua capital e suas conquistas!"
			},
			{
				"icon": "lock",
				"title": "Tratados (Cadeado), Propostas & Bastidores",
				"color": ok_c,
				"body": "Use PROPOSTAS para responder ofertas de outros governos e BASTIDORES para aproximar ou criar atrito entre dois outros países (ex.: Senegal e Espanha)."
			}
		]
	_help_sheet.call("open", header, items)


func _cycle_foreign_nation(all_ids: Array, current_id: String, forbidden_id: String) -> String:
	var n: int = all_ids.size()
	var start_idx: int = all_ids.find(current_id)
	for step: int in range(1, n + 1):
		var cand: String = str(all_ids[(start_idx + step) % n])
		if cand != state.player_country_id and cand != forbidden_id:
			return cand
	return current_id


func _on_next_turn_pressed() -> void:
	if state == null:
		return
	var res: Dictionary = FreeModeTurnEngineScript.advance_turn(state, true)
	_autosave_occasion("fim_de_turno")
	if _audio_mgr != null:
		_audio_mgr.play_sfx("turn_advance")
	var msg_parts: Array[String] = ["Turno %d (%s) concluído." % [state.turn, state.get_date_label()]]
	var twist_m: String = str(res.get("twist_message", ""))
	if not twist_m.is_empty():
		msg_parts.append(twist_m)
	var end_d: Dictionary = res.get("ending", {}) as Dictionary
	if not end_d.is_empty():
		msg_parts.append("MARCO: %s — %s" % [str(end_d.get("title", "")), str(end_d.get("summary", ""))])
	_show_feedback(" ".join(PackedStringArray(msg_parts)))
	refresh_all()

	# Show full Story-Mode TurnReportModal summary on turn advance (styled in Blue Era 3 theme!)
	if _turn_report_modal != null and typeof(res.get("report", null)) == TYPE_DICTIONARY:
		_clock_paused = true
		_refresh_clock_ui()
		_turn_report_modal.call("show_report", res["report"] as Dictionary, state)
	else:
		_present_pending_free_event_if_any()


func _autosave_occasion(occasion: String) -> void:
	if state != null:
		FreeModeStateScript.autosave_for_occasion(state, occasion)


func _on_exit_to_title() -> void:
	_autosave_occasion("saida_menu")
	leave_free_mode()
	exit_to_title_requested.emit()


func pause_for_background() -> void:
	_clock_paused = true
	_week_accum_sec = 0.0
	_refresh_clock_ui()


func is_clock_paused() -> bool:
	return _clock_paused


func handle_back_request() -> String:
	# Priority 1: Top-most dismissible overlays & drawers inside FreeModeShell
	if _pause_menu_modal != null and _pause_menu_modal.visible:
		_pause_menu_modal.visible = false
		return "modal_closed"
	if _metric_popover_backdrop != null and _metric_popover_backdrop.visible:
		_metric_popover_backdrop.visible = false
		return "modal_closed"
	if _help_sheet != null and _help_sheet.visible:
		if _help_sheet.has_method("close"):
			_help_sheet.call("close")
		else:
			_help_sheet.visible = false
		return "modal_closed"
	if _intrigue_modal != null and _intrigue_modal.visible:
		_intrigue_modal.visible = false
		return "modal_closed"
	if _proposals_modal != null and _proposals_modal.visible:
		_proposals_modal.visible = false
		return "modal_closed"
	if _force_inspector_drawer != null and _force_inspector_drawer.visible:
		if _force_inspector_drawer.has_method("close_drawer"):
			_force_inspector_drawer.call("close_drawer")
		else:
			_force_inspector_drawer.visible = false
		return "modal_closed"
	if _turn_report_modal != null and _turn_report_modal.visible:
		_turn_report_modal.visible = false
		_present_pending_free_event_if_any()
		return "modal_closed"
	if _free_ending_modal != null and _free_ending_modal.visible:
		_free_ending_modal.visible = false
		return "modal_closed"
	if _free_event_modal != null and _free_event_modal.visible:
		# Protect mandatory narrative/twist decisions from accidental dismissal
		return "decision_blocked"

	# Priority 2: Secondary tabs return to Map
	if active_tab != "map":
		_select_tab("map")
		return "tab_map"

	# Priority 3: On Map tab -> ask confirmation before saving & exiting to TitleScreen
	return "confirm_exit_to_menu"


func _show_feedback(msg: String) -> void:
	if _feedback_lbl == null:
		return
	_feedback_lbl.text = msg
	_feedback_lbl.visible = not msg.strip_edges().is_empty()


func _make_action_btn(txt: String, accent_col: Color, font_px: int, min_h: int) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", font_px)
	UIFxScript.style_secondary(b, 3, accent_col, HollowayThemeScript.TEXT_PRIMARY, 10, 6, 12)
	return b
