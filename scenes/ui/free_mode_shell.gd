class_name FreeModeShell
extends Control
## Tela do Modo Livre: 40 países e nenhuma data para acabar.
## Usa as mesmas peças do Modo História (topo, barra de baixo, contador de forças, gaveta, Gabinete, Oficina)
## na paleta de 2025, por cima do mapa vivo com rotas, tropas e frentes em 3D.
## Aqui só há ligação entre a partida e as telas; as regras ficam em core/free_mode.


signal exit_to_title_requested()
signal settings_requested()
signal advisor_help_requested(screen_id: String)
signal tab_changed(tab_id: String)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const MapTerrainTexturesScript = preload("res://scenes/map/map_terrain_textures.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const FrontProgressAnimatorScript = preload("res://scenes/map/front_progress_animator.gd")
const BattlefrontGeometryScript = preload("res://scenes/map/battlefront_geometry.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CartographicCameraScript = preload("res://scenes/map/cartographic_camera_2d.gd")
const FreeModeLivingMap3DScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const BaseArtLayerScript = preload("res://scenes/map/base_art_layer.gd")
const HelpBottomSheetScript = preload("res://scenes/ui/help_bottom_sheet.gd")
const CabinetTabScript = preload("res://scenes/ui/cabinet_tab.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")
const FirepowerSystemScript = preload("res://core/firepower_system.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")
const TurnReportModalScript = preload("res://scenes/ui/turn_report_modal.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const IntrigueSystemScript = preload("res://core/free_mode/intrigue_system.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const WarEligibilityServiceScript = preload("res://core/war_eligibility_service.gd")
const FreeModeTurnEngineScript = preload("res://core/free_mode/free_mode_turn_engine.gd")
const FreeModeNationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const FreeModeEventSystemScript = preload("res://core/free_mode/free_mode_event_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")
const FreeModeEndingEngineScript = preload("res://core/free_mode/free_mode_ending_engine.gd")
const FreeModeTwistsSystemScript = preload("res://core/free_mode/free_mode_twists_system.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const MapAtmosphereParticlesScript = preload("res://scenes/map/map_atmosphere_particles.gd")

const REGION_FIELD_PATH: String = "res://assets/map/free_mode_region_field.png"
const FREE_HITGRID_PATH: String = "res://assets/map/free_mode_hitgrid.bin"
const FREE_ANCHORS_PATH: String = "res://assets/map/free_mode_anchors.json"
const FREE_SHADER_PATH: String = "res://scenes/map/free_mode_cartographic.gdshader"

const GRID_W: int = 512
const GRID_H: int = 256
const MAX_MAP_NATIONS: int = 40
const DEV_SANDBOX_SAVE_PATH: String = "user://saves/free_mode_dev_sandbox.json"
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")
const ForceRailScript = preload("res://scenes/ui/kit/force_rail.gd")
const TopHudScript = preload("res://scenes/ui/top_hud.gd")
const BottomNavScript = preload("res://scenes/ui/bottom_nav.gd")
const PauseMenuScript = preload("res://scenes/ui/pause_menu.gd")
const FreeSheetScript = preload("res://scenes/ui/free/free_sheet.gd")
const FreeCountryPageScript = preload("res://scenes/ui/free/free_country_page.gd")
const FreeProposalsScript = preload("res://scenes/ui/free/free_proposals.gd")
const FreeIntrigueScript = preload("res://scenes/ui/free/free_intrigue.gd")
const FreeEventScript = preload("res://scenes/ui/free/free_event.gd")
const FreeEndingScript = preload("res://scenes/ui/free/free_ending.gd")
const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

var state: RefCounted
var catalog: RefCounted
var selected_territory_id: String = "bra"
var active_tab: String = "map"
## Diz se há algo da tela principal por cima (dica, ajustes, carregamento); o tempo espera.
var covered_check: Callable = Callable()
var _audio_mgr: RefCounted

var _hitgrid: PackedByteArray = PackedByteArray()
var _war_hulls: Dictionary = {}
var _anchors: Dictionary = {}
var _idx_to_id: Dictionary = {}
var _pulse_time: float = 0.0
var _map_fx_quality: int = 0 # nível leve até o perfil do aparelho ser aplicado
var _clock_paused: bool = true
var _front_anim: RefCounted = FrontProgressAnimatorScript.new()
var _front_meta: Array[Vector4] = []      # x=atacante, y=alvo, z=progresso exibido, w=ativo
var _front_slot_ids: Array[String] = []
var _active_speed: int = 1
var _week_accum_sec: float = 0.0

# Mapa, camada 3D viva e nomes dos países
var _map_vpc: SubViewportContainer
var _map_vp: SubViewport
var _ocean_backdrop: ColorRect
var _map_sprite: Sprite2D
var _base_art: Node2D
var _map_shader_mat: ShaderMaterial
var _atmo_particles: Node2D
var _camera: Camera2D
var _living_layer: CanvasLayer
var _living_vpc: SubViewportContainer
var _living_vp: SubViewport
var _living_3d: Node3D
var _labels_layer: CanvasLayer
var _labels_root: Control
var _country_pills: Dictionary = {}

# Peças da tela
var _top_hud: Control
var _stage: Control
var _map_overlay_vbox: VBoxContainer
var _map_touch_spacer: Control
var _force_rail: Control
var _sheet: Control
var _bottom_nav: Control
var _cabinet_tab: Control
var _country_tab_panel: Control
var _workshop_tab: Control
var _force_inspector_drawer: Control
var _turn_report_modal: Control
var _free_event_modal: Control
var _free_ending_modal: Control
var _recorded_free_endings_keys: Dictionary = {}
var _proposals_modal: Control
var _intrigue_modal: Control
var _pause_menu: Control
var _dev_sandbox_active: bool = false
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
	var base_tex: Texture2D = ResourceCacheScript.get_texture(MapTerrainTexturesScript.BASE_PATH)
	if base_tex != null:
		_map_sprite.texture = base_tex
		if base_tex.get_width() > 0 and base_tex.get_height() > 0:
			_map_sprite.scale = Vector2(2048.0 / float(base_tex.get_width()), 1024.0 / float(base_tex.get_height()))
	var sh: Shader = ResourceCacheScript.get_shader(FREE_SHADER_PATH)
	if sh != null:
		_map_shader_mat = ShaderMaterial.new()
		_map_shader_mat.shader = sh
		var region_t: Texture2D = ResourceCacheScript.get_texture(REGION_FIELD_PATH)
		if region_t != null:
			_map_shader_mat.set_shader_parameter("region_tex", region_t)
		_map_shader_mat.set_shader_parameter("near_noise_tex", load("res://assets/map/near_noise.png"))
		_map_shader_mat.set_shader_parameter("accent_color", pal["accent"] as Color)
		_map_shader_mat.set_shader_parameter("danger_color", pal["danger"] as Color)
		_map_sprite.material = _map_shader_mat
		_apply_map_fx_quality(_map_fx_quality)
	map_root.add_child(_map_sprite)

	_base_art = BaseArtLayerScript.new()
	_base_art.name = "BaseArtLayer"
	map_root.add_child(_base_art)

	_atmo_particles = MapAtmosphereParticlesScript.new() as Node2D
	_atmo_particles.name = "FreeModeAtmosphereParticles"
	map_root.add_child(_atmo_particles)

	_camera = CartographicCameraScript.new()
	_camera.map_tapped.connect(_on_map_pixel_tapped)
	_camera.map_drag_started.connect(func() -> void:
		_sheet.call("set_sheet_expanded", false)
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
	_living_vpc.material = BattlefrontGeometryScript.make_overlay_material()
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

	_top_hud = TopHudScript.new()
	_top_hud.name = "FreeModeTopHud"
	_top_hud.warning_banner_pressed.connect(func() -> void: _open_territory(state.player_country_id))
	_top_hud.treasury_pressed.connect(func() -> void:
		_select_tab("country")
		_country_tab_panel.call("open_page", "treasury")
	)
	_top_hud.menu_requested.connect(open_pause_menu)
	_top_hud.minimum_size_changed.connect(_layout_shell)
	add_child(_top_hud)
	_top_hud.call("_apply_era", 3)

	_stage = Control.new()
	_stage.name = "FreeModeStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_map_overlay_vbox = VBoxContainer.new()
	_map_overlay_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_theme_constant_override("separation", 0)
	_stage.add_child(_map_overlay_vbox)

	_map_touch_spacer = Control.new()
	_map_touch_spacer.name = "FreeMapTouchSpacer"
	_map_touch_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_child(_map_touch_spacer)
	_force_rail = ForceRailScript.new("FreeForceSidebarBtn_")
	_force_rail.name = "FreeForceRail"
	_force_rail.force_pressed.connect(func(category: String) -> void:
		_force_inspector_drawer.call("open_for_category", category, state, catalog, _audio_mgr)
	)
	_map_touch_spacer.add_child(_force_rail)

	_sheet = FreeSheetScript.new()
	_sheet.name = "FreeModeTerritoryDrawer"
	_sheet.order_requested.connect(_on_order)
	_sheet.recenter_requested.connect(func() -> void: _open_territory(state.player_country_id))
	_sheet.collapse_toggled.connect(func(_c: bool) -> void: _layout_shell())
	_map_overlay_vbox.add_child(_sheet)

	_cabinet_tab = CabinetTabScript.new()
	_cabinet_tab.name = "FreeModeCabinetTab"
	_cabinet_tab.visible = false
	_cabinet_tab.minister_appointed.connect(_on_minister_appointed)
	_cabinet_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _request_advisor_or_sheet("cabinet"))
	_stage.add_child(_cabinet_tab)

	_country_tab_panel = FreeCountryPageScript.new()
	_country_tab_panel.name = "FreeModeCountryTab"
	_country_tab_panel.visible = false
	_country_tab_panel.order_requested.connect(_on_order)
	_country_tab_panel.help_requested.connect(func() -> void: _request_advisor_or_sheet("country"))
	_stage.add_child(_country_tab_panel)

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

	_bottom_nav = BottomNavScript.new()
	_bottom_nav.name = "FreeModeBottomNav"
	_bottom_nav.tab_prefix = "FreeNavTab_"
	_bottom_nav.tab_selected.connect(_select_tab)
	_bottom_nav.next_turn_pressed.connect(_on_next_turn_pressed)
	_bottom_nav.pause_toggled.connect(_on_pause_toggled)
	_bottom_nav.time_speed_toggled.connect(_on_speed_toggled)
	add_child(_bottom_nav)

	_force_inspector_drawer = ForceInspectorDrawerScript.new()
	_force_inspector_drawer.name = "FreeModeForceInspector"
	_force_inspector_drawer.visibility_changed.connect(func() -> void: _bottom_nav.call("set_held", _force_inspector_drawer.visible))
	_force_inspector_drawer.produce_blueprint_requested.connect(_on_production_start)
	_force_inspector_drawer.pause_order_requested.connect(_on_production_pause_toggled)
	_force_inspector_drawer.cancel_order_requested.connect(_on_production_cancel)
	_force_inspector_drawer.retire_units_requested.connect(_on_units_retire)
	_force_inspector_drawer.export_units_requested.connect(_on_units_export)
	_force_inspector_drawer.mobilize_division_requested.connect(_on_mobilize_division)
	_force_inspector_drawer.intelligence_invested.connect(func(msg: String) -> void:
		_autosave_occasion("inteligencia")
		_show_feedback(msg)
		refresh_all()
	)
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

	_proposals_modal = FreeProposalsScript.new()
	_proposals_modal.name = "FreeModeProposalsModal"
	_proposals_modal.answered.connect(_on_proposal_answered)
	add_child(_proposals_modal)
	_intrigue_modal = FreeIntrigueScript.new()
	_intrigue_modal.name = "FreeModeIntrigueModal"
	_intrigue_modal.operation_requested.connect(_on_intrigue_operation)
	add_child(_intrigue_modal)
	_free_event_modal = FreeEventScript.new()
	_free_event_modal.name = "FreeModeEventModal"
	_free_event_modal.choice_made.connect(_on_event_choice)
	add_child(_free_event_modal)
	_free_ending_modal = FreeEndingScript.new()
	_free_ending_modal.name = "FreeModeEndingModal"
	_free_ending_modal.continue_endgame_infinite_requested.connect(func() -> void:
		state.pending_ending = null
		FreeModeStateScript.save_game(state, _get_active_save_path())
		_present_pending_free_event_if_any()
	)
	_free_ending_modal.return_to_title_requested.connect(func() -> void:
		state.pending_ending = null
		_on_exit_to_title()
	)
	add_child(_free_ending_modal)

	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "FreeModePauseMenuModal"
	_pause_menu.resumed.connect(resume_clock)
	_pause_menu.next_turn_requested.connect(_on_next_turn_pressed)
	_pause_menu.advisor_requested.connect(func() -> void: _request_advisor_or_sheet(active_tab))
	_pause_menu.how_to_play_requested.connect(func() -> void: open_commander_glossary(active_tab))
	_pause_menu.settings_requested.connect(func() -> void: settings_requested.emit())
	_pause_menu.save_and_exit_requested.connect(_on_exit_to_title)
	add_child(_pause_menu)

	_help_sheet = HelpBottomSheetScript.new()
	_help_sheet.name = "FreeModeCommanderHelp"
	add_child(_help_sheet)


func _layout_force_sidebar() -> void:
	if _force_rail == null or _map_touch_spacer.size.y < 120.0:
		return
	_force_rail.visible = not bool(_sheet.call("is_sheet_expanded"))
	_force_rail.call("fit_to", _map_touch_spacer.size)


func _refresh_force_sidebar() -> void:
	var gsum: Dictionary = ProductionPlannerScript.compute_global_summary(state)
	var values: Dictionary = (gsum.get("service_by_type", {}) as Dictionary).duplicate()
	values["troops"] = int((state.nations.get(state.player_country_id, {}) as Dictionary).get("divisions", 0))
	values["intel"] = roundi(IntelligenceSystemScript.get_level(state))
	var producing: Dictionary = {"troops": bool(state.auto_recruit_config.get("enabled", false))}
	var queued: Dictionary = gsum.get("queued_by_type", {}) as Dictionary
	for vtype: String in ["tank", "aircraft", "helicopter", "ship"]:
		producing[vtype] = int(queued.get(vtype, 0)) > 0
	_force_rail.call("set_era", 3)
	_force_rail.call("set_values", values, producing, {"helicopter": HelicopterProgramScript.is_available(state)})
	_force_inspector_drawer.call("refresh_if_open", state, catalog)
	_layout_force_sidebar()


func _unhandled_key_input(event: InputEvent) -> void:
	# Atalho F9 no Editor Godot para ativar o Modo Dev Isolado rapidamente durante testes
	if not visible or not OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_F9:
			enable_dev_sandbox_mode()
			get_viewport().set_input_as_handled()


func _get_active_save_path() -> String:
	return DEV_SANDBOX_SAVE_PATH if _dev_sandbox_active else FreeModeStateScript.DEFAULT_SAVE_PATH


func is_dev_sandbox_active() -> bool:
	return _dev_sandbox_active


func enable_dev_sandbox_mode() -> Dictionary:
	if not OS.has_feature("editor"):
		return {"ok": false, "message": "Modo Dev disponível exclusivamente no Editor Godot."}
	if state == null:
		return {"ok": false, "message": "Nenhuma partida do Modo Livre ativa."}
	# 1. Proteção absoluta: garante que o save real foi gravado ANTES de isolar no slot Dev!
	if not _dev_sandbox_active:
		FreeModeStateScript.autosave_for_occasion(state, "backup_pre_dev", FreeModeStateScript.DEFAULT_SAVE_PATH)
	_dev_sandbox_active = true

	# 2. Libera todas as 204 peças (Eras 1, 2 e 3) sem custo de P&D e zera gargalos de pesquisa/caixa no slot isolado
	var unlocked_cnt: int = 0
	if catalog != null:
		var parts_list: Array = []
		if catalog.get("all_parts") is Array:
			parts_list = catalog.get("all_parts") as Array
		elif catalog.get("parts_by_id") is Dictionary:
			parts_list = (catalog.get("parts_by_id") as Dictionary).values()
		for p_v: Variant in parts_list:
			var pid_s: String = str((p_v as Dictionary).get("id", "")) if p_v is Dictionary else str(p_v)
			if pid_s.is_empty():
				continue
			if not state.unlocked_part_ids.has(pid_s):
				state.unlocked_part_ids.append(pid_s)
			if not state.unlocked_parts.has(pid_s):
				state.unlocked_parts.append(pid_s)
			unlocked_cnt += 1
	var p_id: String = state.player_country_id
	if state.nations.has(p_id):
		var pn: Dictionary = (state.nations[p_id] as Dictionary).duplicate(true)
		pn["research"] = 100.0
		pn["research_points"] = maxf(float(pn.get("research_points", 0.0)), 9999.0)
		pn["industry"] = 100.0
		pn["treasury"] = maxf(float(pn.get("treasury", 0.0)), 9999.0)
		var stk: Dictionary = (pn.get("stockpile", {}) as Dictionary).duplicate(true)
		stk["ore"] = maxf(float(stk.get("ore", 0.0)), 500.0)
		stk["oil"] = maxf(float(stk.get("oil", 0.0)), 500.0)
		stk["food"] = maxf(float(stk.get("food", 0.0)), 500.0)
		pn["stockpile"] = stk
		state.nations[p_id] = pn
	state.sync_views()
	FreeModeStateScript.autosave_for_occasion(state, "dev_sandbox", DEV_SANDBOX_SAVE_PATH)
	var msg: String = "Modo de teste ligado: %d peças liberadas. Sua partida de verdade continua guardada à parte." % unlocked_cnt
	_show_feedback(msg)
	if _workshop_tab != null and _workshop_tab.has_method("show_feedback"):
		_workshop_tab.call("show_feedback", msg)
	refresh_all()
	return {"ok": true, "unlocked_count": unlocked_cnt, "save_path": DEV_SANDBOX_SAVE_PATH, "message": msg}


func restore_real_free_mode_save() -> Dictionary:
	var loaded: Dictionary = FreeModeStateScript.load_game(FreeModeStateScript.DEFAULT_SAVE_PATH)
	if not bool(loaded.get("ok", false)) or loaded.get("state", null) == null:
		return {"ok": false, "message": "Nenhum save real do Modo Livre encontrado para restaurar."}
	_dev_sandbox_active = false
	state = loaded["state"] as RefCounted
	state.sync_views()
	_show_feedback("Sua partida de verdade voltou.")
	refresh_all()
	return {"ok": true, "message": "Save real restaurado."}


func open_pause_menu() -> void:
	if state == null:
		return
	pause_for_background()
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	var n: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	_pause_menu.call("open_menu", 3, "%s, %s, semana %d de 12" % [
		str(n.get("name", "")), Kit.quarter_text(int(state.year), int(state.quarter)), int(state.current_week)
	], [
		[CurrencyFormatterScript.fmt(float(n.get("treasury", 0.0))), "em caixa"],
		["%.0f%%" % float(n.get("legitimacy", 72.0)), "de legitimidade"],
		["%d de %d" % [state.get_owned_territories(state.player_country_id).size(), state.territories.size()], "territórios"]
	], true, _audio_mgr)
	if OS.has_feature("editor") and DisplayServer.get_name() != "headless":
		_add_dev_links()


## Só no editor: libera todas as peças numa cópia da partida, sem tocar na verdadeira.
func _add_dev_links() -> void:
	var kit: RefCounted = EraKitScript.new(3, _audio_mgr)
	var b: Button
	if _dev_sandbox_active:
		b = kit.link("FreePauseDevRestoreRealBtn", "Teste: voltar à partida de verdade", func() -> void:
			_pause_menu.call("close_menu", false)
			restore_real_free_mode_save()
		)
	else:
		b = kit.link("FreePauseDevUnlockAllBtn", "Teste: liberar todas as peças", func() -> void:
			_pause_menu.call("close_menu", false)
			enable_dev_sandbox_mode()
		)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	(_pause_menu.get("_box") as Control).add_child(b)


func close_pause_menu() -> void:
	_pause_menu.call("close_menu", false)


func resume_clock() -> void:
	_clock_paused = false
	_week_accum_sec = 0.0
	_refresh_clock_ui()


func enter_free_mode(fm_state: RefCounted, audio_mgr: RefCounted = null, catalog_ref: RefCounted = null) -> void:
	_dev_sandbox_active = false
	state = fm_state
	_audio_mgr = audio_mgr
	if catalog_ref != null:
		catalog = catalog_ref
	_pause_menu.visible = false
	for m: Control in [_free_event_modal, _free_ending_modal, _proposals_modal, _intrigue_modal]:
		m.call("hide_page")
	if state.has_method("ensure_valid_cabinet"):
		if bool(state.call("ensure_valid_cabinet")):
			FreeModeStateScript.autosave_for_occasion(state, "gabinete_auto_inicializado", _get_active_save_path())
	if catalog != null:
		FreeModeNationalOpsScript.ensure_starter_parts_unlocked(state, catalog)
	state.sync_views()
	if _audio_mgr != null:
		for a: Control in [_help_sheet, _turn_report_modal, _bottom_nav, _free_event_modal, _free_ending_modal]:
			a.call("bind_audio", _audio_mgr)
	selected_territory_id = state.player_country_id
	active_tab = "map"
	_clock_paused = true
	_active_speed = 1
	_week_accum_sec = 0.0
	_sheet.call("set_sheet_expanded", false)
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


func apply_performance_specs(
	sc: float,
	msaa: int,
	hangar_segs: int,
	mini_shrink: int = 2,
	map_fx_quality: int = 1,
	hangar_key_shadow: bool = false,
	hangar_ssao: bool = false,
	hangar_glow: bool = false,
	hangar_water_pbr: bool = true
) -> void:
	_apply_map_fx_quality(map_fx_quality)
	if _living_vpc != null:
		_living_vpc.stretch_shrink = clampi(mini_shrink, 1, 2)
	if _living_vp != null and DisplayServer.get_name() != "headless":
		_living_vp.scaling_3d_scale = sc
		_living_vp.msaa_3d = msaa as Viewport.MSAA
	if _workshop_tab != null and _workshop_tab.has_method("apply_graphics_specs"):
		_workshop_tab.call("apply_graphics_specs", sc, msaa, hangar_segs, hangar_key_shadow, hangar_ssao, hangar_glow, hangar_water_pbr)


func _apply_map_fx_quality(fx_quality: int) -> void:
	_map_fx_quality = clampi(fx_quality, 0, 2)
	if _map_shader_mat != null:
		MapTerrainTexturesScript.apply(_map_shader_mat, _map_fx_quality)


func apply_pacote_b_specs(specs: Dictionary) -> void:
	var fx_q: int = int(specs.get("map_fx_quality", _map_fx_quality))
	_apply_map_fx_quality(fx_q)
	if _map_shader_mat != null:
		_map_shader_mat.set_shader_parameter("micro_noise_strength", 1.0 if bool(specs.get("map_micro_noise", false)) else 0.0)
		_map_shader_mat.set_shader_parameter("caustics_strength", 1.0 if bool(specs.get("map_caustics", false)) else 0.0)
		var scatter_on: bool = bool(specs.get("map_atmosphere_scatter", false))
		var scatter_val: float = (1.0 if fx_q >= 2 else 0.45) if scatter_on else 0.0
		_map_shader_mat.set_shader_parameter("scatter_strength", scatter_val)
		_map_shader_mat.set_shader_parameter("color_grade_strength", float(specs.get("map_color_grade_strength", 0.0)))
	if _atmo_particles != null and _atmo_particles.has_method("set_particles_cap"):
		_atmo_particles.call("set_particles_cap", int(specs.get("map_particles_cap", 0)))
	if _living_3d != null and _living_3d.has_method("set_3d_detail_high"):
		_living_3d.call("set_3d_detail_high", bool(specs.get("map_3d_detail_high", true)))
	if _living_3d != null and _living_3d.has_method("set_performance_tier"):
		_living_3d.call("set_performance_tier", str(specs.get("tier", "balanced")))
	if _living_vp != null and DisplayServer.get_name() != "headless":
		_living_vp.mesh_lod_threshold = float(specs.get("mesh_lod_threshold", 1.5))
	if _workshop_tab != null and _workshop_tab.has_method("apply_pacote_b_specs"):
		_workshop_tab.call("apply_pacote_b_specs", specs)


func set_dynamic_3d_scale(scale_val: float) -> void:
	if _living_vp != null and DisplayServer.get_name() != "headless":
		_living_vp.scaling_3d_scale = scale_val
	if _workshop_tab != null and _workshop_tab.has_method("set_dynamic_3d_scale"):
		_workshop_tab.call("set_dynamic_3d_scale", scale_val)


func _update_3d_gating() -> void:
	var map_live: bool = (visible and active_tab == "map")
	var hangar_live: bool = (visible and active_tab == "workshop")
	if _map_vp != null:
		_map_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if map_live else SubViewport.UPDATE_DISABLED
	if _living_vp != null:
		_living_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if map_live else SubViewport.UPDATE_DISABLED
	if _living_3d != null:
		_living_3d.set_process(map_live)
	if _atmo_particles != null and _atmo_particles.has_method("set_rendering_active"):
		_atmo_particles.call("set_rendering_active", map_live)
	if _workshop_tab != null and _workshop_tab.has_method("set_hangar_active"):
		_workshop_tab.call("set_hangar_active", hangar_live)


func _layout_shell() -> void:
	if _top_hud == null or _bottom_nav == null or _stage == null or _map_vpc == null:
		return
	var shell_sz: Vector2 = size
	if shell_sz.x <= 10.0 or shell_sz.y <= 10.0:
		shell_sz = Vector2(1080.0, 1920.0)
	_map_vpc.position = Vector2.ZERO
	_map_vpc.size = shell_sz
	_top_hud.call("apply_safe_area_inset")
	_bottom_nav.call("apply_safe_area_inset")

	# Fora do mapa cada tela tem o próprio título; o topo com data e dinheiro é só do mapa.
	var on_map: bool = active_tab == "map"
	_top_hud.visible = on_map
	var top_h: float = _top_hud.get_combined_minimum_size().y if on_map else HollowayThemeScript.get_safe_area_top_inset(shell_sz.y)
	var nav_h: float = _bottom_nav.get_combined_minimum_size().y
	_top_hud.position = Vector2.ZERO
	_top_hud.size = Vector2(shell_sz.x, top_h)
	_bottom_nav.position = Vector2(0.0, shell_sz.y - nav_h)
	_bottom_nav.size = Vector2(shell_sz.x, nav_h)
	_force_inspector_drawer.offset_bottom = -nav_h
	var stage_h: float = maxf(240.0, shell_sz.y - top_h - nav_h)
	_stage.position = Vector2(0.0, top_h)
	_stage.size = Vector2(shell_sz.x, stage_h)
	_sheet.call("apply_responsive_height", stage_h)
	if _camera != null:
		_camera.call("set_viewport_size_hint", shell_sz)
		_camera.call("set_ui_pan_margins", top_h, nav_h + _sheet.custom_minimum_size.y)
		_on_camera_updated(_camera.position, maxf(0.1, _camera.zoom.x), shell_sz)
	call_deferred("_layout_force_sidebar")


func _on_camera_updated(cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if _living_3d != null:
		_living_3d.call("sync_with_2d_camera", cam_pos, cam_zoom, vp_sz)
	if _base_art != null:
		_base_art.call("sync_zoom", cam_zoom)
	if _labels_root != null:
		_labels_root.modulate.a = BaseArtLayerScript.get_label_alpha(cam_zoom)
		_labels_root.visible = _labels_root.modulate.a > 0.01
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
	_bottom_nav.call("set_active_tab", tab_id)
	_layout_shell()
	_update_3d_gating()
	refresh_all()
	if changed and visible:
		tab_changed.emit(tab_id)


func _open_territory(tid: String) -> void:
	selected_territory_id = tid
	_focus_territory(tid)
	refresh_all()


## Alguma tela por cima do mapa: o tempo espera por ela.
func _is_covered() -> bool:
	for m: Control in [_pause_menu, _proposals_modal, _intrigue_modal, _help_sheet, _turn_report_modal, _free_event_modal, _free_ending_modal, _force_inspector_drawer]:
		if m.visible:
			return true
	return covered_check.is_valid() and bool(covered_check.call())


func _process(delta: float) -> void:
	if not visible or state == null or DisplayServer.get_name() == "headless":
		return
	if _map_shader_mat != null and active_tab == "map":
		_pulse_time += delta
		_map_shader_mat.set_shader_parameter("pulse_phase", _pulse_time)
	if not _clock_paused and not _is_covered():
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
			_advance_wars_live()
		if advanced:
			_refresh_clock_ui()
	if active_tab == "map" and _front_anim.call("advance", delta):
		_apply_shown_fronts()


## Uma semana de combate com o relógio em curso: a ocupação avança no mapa sem esperar o fim do turno.
func _advance_wars_live() -> void:
	var outcomes: Array = TerritoryControlSystemScript.advance_wars_one_week(state)
	if outcomes.is_empty():
		_sync_front_targets()
		if _map_shader_mat != null:
			BattlefrontGeometryScript.apply_rates(_map_shader_mat, BattlefrontGeometryScript.collect_free_mode_wars(state, _anchors, _war_hulls))
		if _living_3d != null:
			_living_3d.call("sync_wars", state)
		_sheet.call("sync_wars")
		return
	for o_v: Variant in outcomes:
		var o: Dictionary = o_v as Dictionary
		var place: String = state.get_nation_name(str(o.get("territory_id", "")))
		if str(o.get("outcome", "")) == "captured":
			_show_feedback("%s conquistou %s." % [state.get_nation_name(str(o.get("new_owner", ""))), place])
		else:
			_show_feedback("%s resistiu à invasão." % place)
	if _audio_mgr != null:
		_audio_mgr.play_sfx("crisis_alert")
	refresh_all()


func _sync_front_targets() -> void:
	var targets: Dictionary = {}
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active":
			targets[str(w.get("id", ""))] = clampf(float(w.get("progress", 0.0)) / 100.0, -1.0, 1.0)
	_front_anim.call("sync_targets", targets, DisplayServer.get_name() == "headless")


func _apply_shown_fronts() -> void:
	for i: int in range(mini(_front_slot_ids.size(), _front_meta.size())):
		_front_meta[i].z = float(_front_anim.call("get_shown", _front_slot_ids[i], _front_meta[i].z))
	if _map_shader_mat != null:
		_map_shader_mat.set_shader_parameter("active_war_meta", _front_meta)
	if _living_3d != null:
		_living_3d.call("set_front_progress", _front_anim.call("get_all_shown"))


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
	EraKitScript.clear(_labels_root)
	_country_pills.clear()
	var kit: RefCounted = EraKitScript.new(3)
	for tid_v: Variant in state.territories.keys():
		var tid: String = str(tid_v)
		if not _anchors.has(tid):
			continue
		var home: bool = tid == state.player_country_id
		var lbl: Label = Kit.map_label(str((state.territories[tid] as Dictionary).get("name", tid)), 14.0 if home else 12.0, kit.accent if home else Color.WHITE)
		lbl.name = "MapName_%s" % tid
		_labels_root.add_child(lbl)
		_country_pills[tid] = lbl


func _sync_map_labels(cam_pos: Vector2, cam_zoom: float, vp_sz: Vector2) -> void:
	if _labels_root == null or state == null or _country_pills.is_empty():
		return
	var z: float = maxf(0.1, cam_zoom)
	var eff_vp: Vector2 = vp_sz if (vp_sz.x > 10.0 and vp_sz.y > 10.0) else Vector2(1080.0, 1920.0)
	var used_rects: Array[Rect2] = []
	var top_y: float = _stage.position.y + 24.0
	var bottom_y: float = _stage.position.y + _stage.size.y - _sheet.custom_minimum_size.y - 24.0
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
		var pill: Label = _country_pills.get(tid, null) as Label
		if pill == null or not is_instance_valid(pill) or not _anchors.has(tid):
			continue
		var px_d: Dictionary = (_anchors[tid] as Dictionary).get("pixel", {}) as Dictionary
		var w_pos: Vector2 = Vector2(float(px_d.get("x", 1024.0)), float(px_d.get("y", 512.0)))
		var sc: Vector2 = (w_pos - cam_pos) * z + eff_vp * 0.5
		var psz: Vector2 = pill.get_combined_minimum_size()
		var rect: Rect2 = Rect2(sc - psz * 0.5, psz)

		var on_screen: bool = (sc.x >= 20.0 and sc.x <= eff_vp.x - 116.0 and sc.y >= top_y and sc.y <= bottom_y)
		var is_priority: bool = (tid == selected_territory_id or tid == state.player_country_id or TerritoryControlSystemScript.has_active_war_for_territory(state, tid))
		var collides: bool = false
		if not is_priority:
			for ur: Rect2 in used_rects:
				if rect.intersects(ur):
					collides = true
					break
		on_screen = on_screen and rect.position.x >= 10.0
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
		_base_art.call("set_sites", _living_3d.get("base_marks"), FreeModeLivingMap3DScript.FREE_MODE_ERA)
	_refresh_hud()
	_refresh_clock_ui()
	_refresh_force_sidebar()

	match active_tab:
		"map":
			_sheet.call("refresh_free", state, selected_territory_id, _audio_mgr)
		"cabinet":
			if catalog != null:
				_cabinet_tab.call("refresh", state, catalog, _audio_mgr)
		"country":
			_country_tab_panel.call("refresh", state, _audio_mgr)
		"workshop":
			if catalog != null:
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
	_sync_free_mode_frontline_uniforms()


func _sync_free_mode_frontline_uniforms() -> void:
	if _map_shader_mat == null or state == null:
		return
	if _war_hulls.is_empty():
		_war_hulls = BattlefrontGeometryScript.build_hulls(_hitgrid, MAX_MAP_NATIONS)
	_sync_front_targets()
	var wars: Array = BattlefrontGeometryScript.collect_free_mode_wars(state, _anchors, _war_hulls)
	_front_slot_ids.clear()
	for w_v: Variant in wars.slice(0, BattlefrontGeometryScript.MAX_WARS):
		var w: Dictionary = w_v as Dictionary
		w["prog"] = float(_front_anim.call("get_shown", str(w["id"]), float(w["prog"])))
		_front_slot_ids.append(str(w["id"]))
	_front_meta = BattlefrontGeometryScript.apply_uniforms(_map_shader_mat, wars)


func get_active_frontline_uniforms() -> Dictionary:
	if _map_shader_mat == null:
		return {"active_war_count": 0}
	return {
		"active_war_count": int(_map_shader_mat.get_shader_parameter("active_war_count")),
		"active_war_meta": _map_shader_mat.get_shader_parameter("active_war_meta"),
		"active_war_dir": _map_shader_mat.get_shader_parameter("active_war_dir"),
		"active_war_att_span": _map_shader_mat.get_shader_parameter("active_war_att_span")
	}


func _refresh_hud() -> void:
	var pn: Dictionary = state.nations.get(state.player_country_id, {}) as Dictionary
	_top_hud.call("set_values", int(state.year), int(state.quarter), float(pn.get("treasury", 0.0)))
	_top_hud.call("set_rate", float(FreeModeNationalOpsScript.preview_player_economy(state).get("net_treasury", 0.0)))
	var invaded: Array[String] = []
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and str(w.get("defender_id", "")) == state.player_country_id:
			invaded.append("%s está invadindo você" % state.get_nation_name(str(w.get("attacker_id", ""))))
	# Olhando para o próprio país a gaveta já mostra a invasão.
	if selected_territory_id == state.player_country_id or invaded.is_empty():
		_top_hud.call("set_alert", "")
	else:
		_top_hud.call("set_alert", invaded[0], invaded.size() - 1)


func _refresh_clock_ui() -> void:
	if state == null:
		return
	_bottom_nav.call("set_time_state", _clock_paused, _active_speed, int(state.current_week), 3)
	if _living_3d != null:
		_living_3d.call("set_speed_scale", 1.0 if _clock_paused else float(_active_speed) * 0.65)


func _on_minister_appointed(ministry: String, minister_id: String) -> void:
	if state == null or catalog == null:
		return
	var res: Dictionary = FreeModeNationalOpsScript.appoint_minister(state, catalog, ministry, minister_id)
	state.sync_views()
	if _cabinet_tab != null:
		_sound_result(res)
		_cabinet_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_part_unlock(part_id: String) -> void:
	if state == null or catalog == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.unlock_part(state, catalog, part_id)
	state.commit_nation_view()
	if _workshop_tab != null:
		_sound_result(res)
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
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
		_sound_result(res)
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_production_start(blueprint_id: String) -> void:
	if state == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.start_production(state, blueprint_id)
	state.commit_nation_view()
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_production_pause_toggled(order_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = WeaponDesignerScript.toggle_pause_production(state, order_id)
	_sound_result(res)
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
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_blueprint_archive_toggled(blueprint_id: String, archived: bool) -> void:
	if state == null:
		return
	var res: Dictionary = WeaponDesignerScript.archive_blueprint(state, blueprint_id, archived)
	if _workshop_tab != null:
		_sound_result(res)
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	refresh_all()


func _on_units_retire(blueprint_id: String, quantity: int) -> void:
	if state == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.retire_obsolete_units(state, blueprint_id, quantity)
	state.commit_nation_view()
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_units_export(blueprint_id: String, quantity: int) -> void:
	if state == null or catalog == null:
		return
	state.sync_views()
	var res: Dictionary = WeaponDesignerScript.export_obsolete_units(state, catalog, blueprint_id, quantity)
	state.commit_nation_view()
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_auto_production_changed(blueprint_id: String, enabled: bool, cadence: String, quantity: int) -> void:
	if state == null:
		return
	var res: Dictionary = ProductionPlannerScript.set_auto_production_rule(state, blueprint_id, enabled, cadence, quantity)
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	if _workshop_tab != null:
		_workshop_tab.call("show_feedback", str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_mobilize_division() -> void:
	if state == null:
		return
	var res: Dictionary = TerritoryControlSystemScript.recruit_division(state, state.player_country_id)
	state.sync_views()
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


func _on_auto_recruit_changed(enabled: bool, target_divisions: int) -> void:
	if state == null:
		return
	var res: Dictionary = ProductionPlannerScript.set_auto_recruit_config(state, enabled, target_divisions, 40.0)
	_sound_result(res)
	_show_feedback(str(res.get("message", "")))
	FreeModeStateScript.save_game(state, _get_active_save_path())
	refresh_all()


# --- Ordens vindas da gaveta e do País ---------------------------------------------------

func _on_order(kind: String, args: Array) -> void:
	if state == null:
		return
	var pid: String = state.player_country_id
	var r: Dictionary = {}
	match kind:
		"open_proposals":
			_open_proposals_modal()
			return
		"open_intrigue":
			_open_intrigue_modal()
			return
		"recruit":
			r = TerritoryControlSystemScript.recruit_division(state, pid)
		"auto_recruit":
			r = ProductionPlannerScript.set_auto_recruit_config(state, bool(args[0]), int(args[1]), 40.0)
		"garrison":
			r = TerritoryControlSystemScript.assign_max_garrison(state, pid, selected_territory_id) if int(args[0]) == 0 else TerritoryControlSystemScript.set_territory_garrison(state, pid, selected_territory_id, int(args[0]))
		"treaty":
			r = TreatySystemScript.sign_treaty(state, pid, str(args[0]), str(args[1]), false)
			if bool(r.get("accepted", r.get("ok", false))):
				_fly_diplomats(pid, str(args[0]))
		"break_treaty":
			r = TreatySystemScript.break_treaty(state, pid, str(args[0]))
		"access":
			r = MilitaryAccessSystemScript.request_military_access(state, str(args[0]), pid, str(args[1]), str(args[2]), float(args[3]))
		"declare_war":
			r = TerritoryControlSystemScript.declare_territorial_war(state, pid, str(args[0]))
			if bool(r.get("ok", false)) and _audio_mgr != null:
				_audio_mgr.play_sfx("crisis_alert")
		"war_divisions":
			r = TerritoryControlSystemScript.assign_max_war_divisions(state, pid, str(args[0])) if int(args[1]) == 0 else TerritoryControlSystemScript.reallocate_war_divisions(state, pid, str(args[0]), int(args[1]))
		"war_offensive":
			r = TerritoryControlSystemScript.launch_war_offensive(state, pid, str(args[0]))
		"peace":
			r = TerritoryControlSystemScript.propose_peace_or_ceasefire(state, pid, str(args[0]), bool(args[1]))
		"budget":
			r = FreeModeNationalOpsScript.set_budget(state, int(args[0]), int(args[1]), int(args[2]), int(args[3]), float(args[4]))
		"oil_industry":
			r = FreeModeNationalOpsScript.invest_oil_industry(state)
		"market":
			r = FreeModeNationalOpsScript.buy_market_lot(state, str(args[0]))
	_autosave_occasion(kind)
	refresh_all()
	if kind != "budget" or not bool(r.get("ok", false)):
		_sound_result(r)
		_show_feedback(str(r.get("message", "")))


func _fly_diplomats(a: String, b: String) -> void:
	if _living_3d != null and _living_3d.has_method("spawn_diplomatic_flight"):
		_living_3d.call("spawn_diplomatic_flight", a, b)


func _open_proposals_modal() -> void:
	_proposals_modal.call("show_list", state, _audio_mgr)


func _on_proposal_answered(proposal_id: String, accept: bool) -> void:
	var who: String = ""
	for p_v: Variant in state.pending_ai_proposals:
		if str((p_v as Dictionary).get("id", "")) == proposal_id:
			who = str((p_v as Dictionary).get("proposer_id", ""))
	var r: Dictionary = TreatySystemScript.respond_to_ai_proposal(state, proposal_id, accept)
	if accept and bool(r.get("ok", false)) and not who.is_empty():
		_fly_diplomats(state.player_country_id, who)
	_autosave_occasion("proposta")
	refresh_all()
	_sound_result(r)
	_show_feedback(str(r.get("message", "")))
	if state.pending_ai_proposals.is_empty():
		_proposals_modal.call("close")
	else:
		_open_proposals_modal()


func _open_intrigue_modal() -> void:
	_intrigue_modal.call("show_for", state, _audio_mgr)


func _on_intrigue_operation(a: String, b: String, op_id: String) -> void:
	var r: Dictionary = IntrigueSystemScript.execute_operation(state, state.player_country_id, a, b, op_id)
	if bool(r.get("ok", false)):
		_fly_diplomats(a, b)
	_autosave_occasion("bastidores")
	refresh_all()
	_intrigue_modal.call("show_message", str(r.get("message", "")))


# --- Acontecimentos e finais -------------------------------------------------------------

func _present_pending_free_event_if_any() -> void:
	if state == null:
		return
	if typeof(state.pending_ending) == TYPE_DICTIONARY:
		_show_free_ending_modal(state.pending_ending as Dictionary)
	elif typeof(state.pending_free_event) == TYPE_DICTIONARY:
		pause_for_background()
		_free_event_modal.call("show_free_event", state.pending_free_event as Dictionary)


func _on_event_choice(choice_id: String) -> void:
	var ev: Dictionary = state.pending_free_event as Dictionary
	var r: Dictionary = {}
	if bool(ev.get("is_twist", false)):
		r = FreeModeTwistsSystemScript.resolve_twist_choice(state, choice_id)
	elif bool(ev.get("is_storylet", false)):
		r = FreeModeStoryEngineScript.resolve_storylet_choice(state, choice_id)
	else:
		r = FreeModeEventSystemScript.resolve_event(state, choice_id)
	_autosave_occasion("evento_global")
	refresh_all()
	_sound_result(r)
	_show_feedback(str(r.get("message", "")))


func _show_free_ending_modal(ending: Dictionary) -> void:
	pause_for_background()
	# O final fica guardado na Sala de Legado assim que aparece.
	var legacy: Dictionary = {}
	var key: String = "%s|%s" % [state.campaign_id, str(ending.get("id", ""))]
	if not _dev_sandbox_active and not _recorded_free_endings_keys.has(key):
		_recorded_free_endings_keys[key] = true
		legacy = LegacyProfileManagerScript.record_free_mode_completion(state, ending)
	else:
		legacy = {"newly_unlocked_ending": false, "counterfactual_suggestion": LegacyProfileManagerScript.pick_free_mode_counterfactual(LegacyProfileManagerScript.load_profile(), str(ending.get("id", "")))}
	_free_ending_modal.call("show_free_ending", ending, legacy, state.territories.size())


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
	_help_sheet.call("open", str(HELP_TITLES.get(context_id, "Modo Livre")), HELP.get(context_id, HELP["map"]) as Array)


func _on_next_turn_pressed() -> void:
	if state == null:
		return
	var res: Dictionary = FreeModeTurnEngineScript.advance_turn(state, true, _get_active_save_path())
	_autosave_occasion("fim_de_turno")
	if _audio_mgr != null:
		_audio_mgr.play_sfx("turn_advance")
	refresh_all()

	if _turn_report_modal != null and typeof(res.get("report", null)) == TYPE_DICTIONARY:
		_clock_paused = true
		_refresh_clock_ui()
		_turn_report_modal.call("show_report", res["report"] as Dictionary, state)
	else:
		_present_pending_free_event_if_any()


func _autosave_occasion(occasion: String) -> void:
	if state != null:
		FreeModeStateScript.autosave_for_occasion(state, occasion, _get_active_save_path())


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
	if _pause_menu.visible:
		_pause_menu.call("close_menu", true)
		return "modal_closed"
	if _help_sheet.visible:
		_help_sheet.call("close")
		return "modal_closed"
	for m: Control in [_intrigue_modal, _proposals_modal]:
		if m.visible:
			m.call("handle_back")
			return "modal_closed"
	if _force_inspector_drawer.visible:
		_force_inspector_drawer.call("close_drawer")
		return "modal_closed"
	if _turn_report_modal.visible:
		_turn_report_modal.visible = false
		_present_pending_free_event_if_any()
		return "modal_closed"
	if _free_ending_modal.visible:
		_free_ending_modal.call("hide_page")
		return "modal_closed"
	if _free_event_modal.visible:
		# A decisão é obrigatória: voltar não pode descartar o acontecimento.
		return "decision_blocked"
	for t: Control in [_cabinet_tab, _country_tab_panel, _workshop_tab]:
		if t.visible and t.has_method("handle_back") and bool(t.call("handle_back")):
			return "nav_back"
	if active_tab != "map":
		_select_tab("map")
		return "tab_map"
	open_pause_menu()
	return "pause_menu"


## O recado aparece na tela que a pessoa está vendo.
func _show_feedback(msg: String) -> void:
	if msg.strip_edges().is_empty():
		return
	if active_tab == "country":
		_country_tab_panel.call("show_feedback", msg)
	elif active_tab == "map":
		_sheet.call("show_feedback", FreeTextScript.tidy(msg))


const HELP_TITLES: Dictionary = {"map": "Modo Livre", "country": "Seu país", "cabinet": "Gabinete", "workshop": "Oficina"}
const HELP: Dictionary = {
	"map": [
		{"title": "Sem data para acabar", "body": "São 40 países e nenhum prazo. Você chega a marcos pelo caminho e pode seguir jogando depois deles."},
		{"title": "O mapa", "body": "Navios e aviões mostram o comércio com quem tem tratado com você. Toque em um país para ver a relação, propor tratados ou invadir."},
		{"title": "Tropas", "body": "Cada território precisa de divisões para se defender. Território ocupado sem tropa se revolta ou é retomado."},
		{"title": "Tratados", "body": "Com um tratado em vigor ninguém pode atacar. Romper custa 30 de legitimidade, assusta os outros países e torna novos acordos mais difíceis."},
		{"title": "Passagem", "body": "Sem fronteira nem caminho pelo mar, você precisa da passagem de um país vizinho para chegar ao alvo."},
		{"title": "Bastidores", "body": "Aproxime ou afaste dois outros países. A partir de 78 de tensão pode começar uma guerra entre eles. Se descobrirem você, os dois podem se unir contra o seu país."}
	],
	"country": [
		{"title": "Caixa", "body": "Toque no valor para ver de onde vem e para onde vai o dinheiro."},
		{"title": "Legitimidade", "body": "É o quanto o mundo aceita o seu governo. Sobe com paz e mediações, cai com guerras, tratados rompidos e segredos descobertos."},
		{"title": "Temor", "body": "Guerras e conquistas deixam os outros com medo. Com 65 ou mais, eles podem se unir contra você."},
		{"title": "Orçamento", "body": "Defesa fortalece as tropas, indústria traz dinheiro, saúde segura a aprovação e ciência rende pontos de pesquisa."},
		{"title": "Recursos", "body": "Petróleo move ofensivas e fábricas, minério vira divisões e veículos, alimentos mantêm o povo calmo. O que faltar se compra no mercado."}
	],
	"cabinet": [
		{"title": "Quatro ministros", "body": "Defesa, Economia, Saúde e Ciência. A competência de cada um aumenta o resultado da sua pasta, e a lealdade evita crises."}
	],
	"workshop": [
		{"title": "Montar veículos", "body": "Escolha as peças, veja o parecer dos engenheiros e mande para a fábrica. O parecer diz o que está errado e como resolver."},
		{"title": "Peças novas", "body": "Custam pontos de pesquisa, que vêm da ciência no orçamento."},
		{"title": "Produção sozinha", "body": "A fábrica pode repetir um projeto enquanto houver dinheiro em caixa."}
	]
}


## Ação recusada tem som próprio, no lugar do clique.
func _sound_result(res: Dictionary) -> void:
	if _audio_mgr != null and not bool(res.get("ok", true)):
		_audio_mgr.call("play_sfx", "denied")
