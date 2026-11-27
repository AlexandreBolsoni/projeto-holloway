extends Control

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const WorldMapScene = preload("res://scenes/map/world_map_25d.tscn")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const NationSelectScript = preload("res://scenes/ui/nation_select.gd")
const CandidacyScreenScript = preload("res://scenes/ui/candidacy_screen.gd")
const TopHudScript = preload("res://scenes/ui/top_hud.gd")
const BottomNavScript = preload("res://scenes/ui/bottom_nav.gd")
const MapTabScript = preload("res://scenes/ui/map_tab.gd")
const CabinetTabScript = preload("res://scenes/ui/cabinet_tab.gd")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const TurnReportModalScript = preload("res://scenes/ui/turn_report_modal.gd")
const EndingEpilogueModalScript = preload("res://scenes/ui/ending_epilogue_modal.gd")
const SettingsModalScript = preload("res://scenes/ui/settings_modal.gd")
const AdvisorOverlayScript = preload("res://scenes/ui/advisor_overlay.gd")
const HelpBottomSheetScript = preload("res://scenes/ui/help_bottom_sheet.gd")

const ICON_ORE: String = "res://assets/icons/ore.svg"
const ICON_OIL: String = "res://assets/icons/oil.svg"
const ICON_FOOD: String = "res://assets/icons/food.svg"
const ICON_SCIENCE: String = "res://assets/icons/science.svg"

var catalog: RefCounted
var state: RefCounted
var settings: RefCounted
var _audio_mgr: RefCounted
var selected_country_id: String = ""
var active_tab: String = "map"
var _time_speed_mode: int = 0
var _week_accum_sec: float = 0.0

var _title_screen: Control
var _nation_select: Control
var _candidacy_screen: Control

# Edge-to-Edge Fullscreen GameShell: MapViewportContainer spans 100% of screen behind translucent HUD/BottomNav
var _game_shell: Control
var _top_hud: PanelContainer
var _stage: Control
var _bottom_nav: PanelContainer
var _viewport_container: SubViewportContainer
var _subviewport: SubViewport
var _world_map: Node2D

var _map_overlay_vbox: VBoxContainer
var _resource_strip_panel: PanelContainer
var _resource_strip_hbox: HBoxContainer
var _map_touch_spacer: Control
var _map_tab: PanelContainer

var _cabinet_tab: Control
var _country_tab: Control
var _workshop_tab: Control
var _crisis_modal: ColorRect
var _turn_report_modal: ColorRect
var _ending_modal: ColorRect
var _shown_bulletin_campaign_id: String = ""
var _shown_victory_campaign_id: String = ""

var _advisor_layer: CanvasLayer
var _advisor_overlay: Control
var _settings_layer: CanvasLayer
var _settings_modal: Control
var _help_layer: CanvasLayer
var _help_sheet: Control


func _ready() -> void:
	theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)

	settings = SettingsManagerScript.new()
	settings.load_settings()

	_audio_mgr = AudioManagerScript.new()
	_audio_mgr.attach(self)
	_audio_mgr.apply_settings(settings)

	catalog = CatalogLoaderScript.new()
	catalog.load_all()

	_build_shell()
	_apply_all_settings()
	resized.connect(_on_viewport_resized)
	_refresh_entry_screens()
	_show_title_screen()


func _build_shell() -> void:
	_game_shell = Control.new()
	_game_shell.name = "GameShell"
	_game_shell.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_game_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_game_shell)

	# Layer 0: 100% Fullscreen Edge-to-Edge Cartographic Map (0,0 to 100%,100% behind TopHud & BottomNav!)
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "MapViewportContainer"
	_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_container.gui_input.connect(_on_map_gui_input)
	_game_shell.add_child(_viewport_container)

	_subviewport = SubViewport.new()
	_subviewport.handle_input_locally = false
	_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport_container.add_child(_subviewport)

	_world_map = WorldMapScene.instantiate() as Node2D
	_world_map.country_selected.connect(_on_country_selected)
	_subviewport.add_child(_world_map)

	# Layer 1A: Translucent Floating TopHud
	_top_hud = TopHudScript.new()
	_top_hud.name = "TopHud"
	_top_hud.warning_banner_pressed.connect(func() -> void: _on_tab_selected("country"))
	_top_hud.time_speed_toggled.connect(_on_time_speed_toggled)
	_top_hud.mute_toggled.connect(_on_mute_toggled)
	_top_hud.settings_requested.connect(_open_settings_modal)
	_top_hud.minimum_size_changed.connect(_layout_game_shell)
	_game_shell.add_child(_top_hud)

	# Layer 1B: Elastic Stage between TopHud and BottomNav (MOUSE_FILTER_IGNORE passes map drags straight through!)
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_shell.add_child(_stage)

	_map_overlay_vbox = VBoxContainer.new()
	_map_overlay_vbox.name = "MapOverlayVBox"
	_map_overlay_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_theme_constant_override("separation", 10)
	_stage.add_child(_map_overlay_vbox)

	var res_margin: MarginContainer = MarginContainer.new()
	res_margin.name = "ResourceStripMargin"
	res_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_margin.add_theme_constant_override("margin_left", 20)
	res_margin.add_theme_constant_override("margin_right", 20)
	res_margin.add_theme_constant_override("margin_top", 10)
	res_margin.add_theme_constant_override("margin_bottom", 0)
	_map_overlay_vbox.add_child(res_margin)

	_resource_strip_panel = PanelContainer.new()
	_resource_strip_panel.name = "ResourceStripPanel"
	_resource_strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_resource_strip_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 14, 16, 10, 0.78))
	res_margin.add_child(_resource_strip_panel)

	_resource_strip_hbox = HBoxContainer.new()
	_resource_strip_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	_resource_strip_hbox.add_theme_constant_override("separation", 20)
	_resource_strip_panel.add_child(_resource_strip_hbox)

	_map_touch_spacer = Control.new()
	_map_touch_spacer.name = "MapTouchSpacer"
	_map_touch_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_child(_map_touch_spacer)

	var map_card_margin: MarginContainer = MarginContainer.new()
	map_card_margin.name = "MapCardMargin"
	map_card_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_card_margin.add_theme_constant_override("margin_left", 18)
	map_card_margin.add_theme_constant_override("margin_right", 18)
	map_card_margin.add_theme_constant_override("margin_bottom", 12)
	_map_overlay_vbox.add_child(map_card_margin)

	_map_tab = MapTabScript.new()
	_map_tab.name = "MapTab"
	_map_tab.support_bloc_requested.connect(_on_support_bloc)
	_map_tab.neutrality_requested.connect(_on_neutrality)
	_map_tab.diplomacy_requested.connect(_on_diplomacy)
	_map_tab.cancel_diplomatic_mission_requested.connect(_on_cancel_diplomatic_mission)
	_map_tab.secret_pact_requested.connect(_on_secret_pact)
	_map_tab.declare_war_requested.connect(_on_declare_war)
	_map_tab.send_allied_reinforcements_requested.connect(_on_send_allied_reinforcements)
	_map_tab.request_allied_defense_requested.connect(_on_request_allied_defense)
	_map_tab.espionage_requested.connect(_on_espionage)
	_map_tab.mobilize_requested.connect(_on_mobilize)
	_map_tab.front_divisions_changed.connect(_on_front_divisions_changed)
	_map_tab.zoom_requested.connect(func(d: float) -> void: _world_map.zoom_camera(d))
	_map_tab.recenter_requested.connect(_on_recenter_map)
	_map_tab.collapse_toggled.connect(func(_c: bool) -> void: _layout_game_shell())
	_map_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("map"))
	map_card_margin.add_child(_map_tab)

	_cabinet_tab = CabinetTabScript.new()
	_cabinet_tab.name = "CabinetTab"
	_cabinet_tab.minister_appointed.connect(_on_minister_appointed)
	_cabinet_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("cabinet"))
	_stage.add_child(_cabinet_tab)

	_country_tab = CountryTabScript.new()
	_country_tab.name = "CountryTab"
	_country_tab.budget_updated.connect(_on_budget_updated)
	_country_tab.market_purchase_requested.connect(_on_market_purchase)
	_country_tab.occupation_doctrine_changed.connect(_on_occupation_doctrine_changed)
	_country_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("country"))
	_stage.add_child(_country_tab)

	_workshop_tab = WorkshopTabScript.new()
	_workshop_tab.name = "WorkshopTab"
	_workshop_tab.part_unlock_requested.connect(_on_part_unlock)
	_workshop_tab.vehicle_blueprint_create_requested.connect(_on_vehicle_blueprint_create)
	_workshop_tab.production_start_requested.connect(_on_production_start)
	_workshop_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("workshop"))
	_stage.add_child(_workshop_tab)

	# Layer 1C: Translucent Floating BottomNav
	_bottom_nav = BottomNavScript.new()
	_bottom_nav.name = "BottomNav"
	_bottom_nav.bind_audio(_audio_mgr)
	_bottom_nav.tab_selected.connect(_on_tab_selected)
	_bottom_nav.next_turn_pressed.connect(_on_next_turn_pressed)
	_bottom_nav.minimum_size_changed.connect(_layout_game_shell)
	_game_shell.add_child(_bottom_nav)

	_nation_select = NationSelectScript.new()
	_nation_select.name = "NationSelect"
	_nation_select.visible = false
	_nation_select.nation_chosen.connect(_on_open_candidacy_prologue)
	_nation_select.quick_start_chosen.connect(_on_start_new_campaign_direct)
	_nation_select.continue_save_requested.connect(_on_continue_save)
	_nation_select.back_to_title_requested.connect(_show_title_screen)
	_nation_select.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("nation_select"))
	add_child(_nation_select)

	_candidacy_screen = CandidacyScreenScript.new()
	_candidacy_screen.name = "CandidacyScreen"
	_candidacy_screen.visible = false
	_candidacy_screen.candidacy_finished.connect(_on_candidacy_finished)
	_candidacy_screen.back_requested.connect(_show_nation_select)
	_candidacy_screen.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("candidacy"))
	add_child(_candidacy_screen)

	_title_screen = TitleScreenScript.new()
	_title_screen.name = "TitleScreen"
	_title_screen.continue_career_requested.connect(_on_continue_save)
	_title_screen.new_career_requested.connect(_on_new_career_requested)
	_title_screen.settings_requested.connect(_open_settings_modal)
	add_child(_title_screen)

	_crisis_modal = CrisisModalScript.new()
	_crisis_modal.name = "CrisisModal"
	_crisis_modal.bind_audio(_audio_mgr)
	_crisis_modal.choice_selected.connect(_on_crisis_choice)
	_crisis_modal.random_event_choice_selected.connect(_on_random_event_choice)
	_crisis_modal.occupation_choice_selected.connect(_on_occupation_doctrine_changed)
	_crisis_modal.bulletin_acknowledged.connect(func() -> void: _refresh_all())
	add_child(_crisis_modal)

	_turn_report_modal = TurnReportModalScript.new()
	_turn_report_modal.name = "TurnReportModal"
	_turn_report_modal.bind_audio(_audio_mgr)
	_turn_report_modal.closed.connect(_on_turn_report_closed)
	add_child(_turn_report_modal)

	_ending_modal = EndingEpilogueModalScript.new()
	_ending_modal.name = "EndingEpilogueModal"
	_ending_modal.bind_audio(_audio_mgr)
	_ending_modal.return_to_title_requested.connect(_show_title_screen)
	_ending_modal.inspect_map_requested.connect(func() -> void: _refresh_all())
	add_child(_ending_modal)

	_advisor_layer = CanvasLayer.new()
	_advisor_layer.name = "AdvisorLayer"
	_advisor_layer.layer = 25
	add_child(_advisor_layer)

	_advisor_overlay = AdvisorOverlayScript.new()
	_advisor_overlay.name = "AdvisorOverlay"
	_advisor_layer.add_child(_advisor_overlay)

	_settings_layer = CanvasLayer.new()
	_settings_layer.name = "SettingsLayer"
	_settings_layer.layer = 32
	add_child(_settings_layer)

	_settings_modal = SettingsModalScript.new()
	_settings_modal.name = "SettingsModal"
	_settings_modal.settings_changed.connect(_apply_all_settings)
	_settings_modal.advisor_tips_reset_requested.connect(_on_advisor_tips_reset)
	_settings_modal.save_deleted.connect(_on_save_deleted)
	_settings_layer.add_child(_settings_modal)

	_help_layer = CanvasLayer.new()
	_help_layer.name = "HelpLayer"
	_help_layer.layer = 35
	add_child(_help_layer)

	_help_sheet = HelpBottomSheetScript.new()
	_help_sheet.name = "GlobalHelpBottomSheet"
	_help_sheet.bind_audio(_audio_mgr)
	_help_layer.add_child(_help_sheet)

	call_deferred("_layout_game_shell")


func _layout_game_shell() -> void:
	if _game_shell == null or _top_hud == null or _stage == null or _bottom_nav == null:
		return
	var shell_sz: Vector2 = size
	if shell_sz.x <= 10.0 or shell_sz.y <= 10.0:
		shell_sz = Vector2(1080.0, 1920.0)

	_game_shell.position = Vector2.ZERO
	_game_shell.size = shell_sz

	# MapViewportContainer spans 100% Edge-to-Edge (0..shell_sz); stretch=true auto-resizes _subviewport
	_viewport_container.position = Vector2.ZERO
	_viewport_container.size = shell_sz
	if _world_map != null:
		_world_map.call("on_viewport_resized", shell_sz)

	var top_h: float = maxf(_top_hud.get_combined_minimum_size().y, _top_hud.custom_minimum_size.y)
	var nav_h: float = maxf(_bottom_nav.get_combined_minimum_size().y, _bottom_nav.custom_minimum_size.y)

	_top_hud.position = Vector2.ZERO
	_top_hud.size = Vector2(shell_sz.x, top_h)

	_bottom_nav.position = Vector2(0.0, shell_sz.y - nav_h)
	_bottom_nav.size = Vector2(shell_sz.x, nav_h)

	var stage_h: float = maxf(240.0, shell_sz.y - top_h - nav_h)
	_stage.position = Vector2(0.0, top_h)
	_stage.size = Vector2(shell_sz.x, stage_h)

	if _map_tab != null:
		_map_tab.apply_responsive_height(stage_h)


func _process(delta: float) -> void:
	if state == null:
		return

	var modal_blocking: bool = (
		not _game_shell.visible
		or (_crisis_modal != null and _crisis_modal.visible)
		or (_turn_report_modal != null and _turn_report_modal.visible)
		or (_ending_modal != null and _ending_modal.visible)
		or (_advisor_overlay != null and _advisor_overlay.visible)
		or (_settings_modal != null and _settings_modal.visible)
		or (_help_sheet != null and _help_sheet.visible)
	)

	var dip_mult: float = 1.0
	if _time_speed_mode == 5:
		dip_mult = 2.6
	elif _time_speed_mode == 10:
		dip_mult = 4.8

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY and not modal_blocking:
		var step_res: Dictionary = DiplomacySystemScript.advance_diplomatic_mission(state, catalog, delta * dip_mult)
		if bool(step_res.get("completed", false)):
			var outcome: Dictionary = step_res.get("outcome", {}) as Dictionary
			if _audio_mgr != null:
				_audio_mgr.play_sfx("turn_advance")
			SaveManagerScript.save_game(state)
			_map_tab.show_feedback(str(outcome.get("message", "")))
			_refresh_all()
		elif bool(step_res.get("phase_changed", false)):
			_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)

	if not modal_blocking and _time_speed_mode > 0:
		var clk_res: Dictionary = WeeklyClockSystemScript.tick(state, catalog, _week_accum_sec, delta, _time_speed_mode, true)
		_week_accum_sec = float(clk_res.get("accum_sec", 0.0))
		var weeks_adv: int = int(clk_res.get("weeks_advanced", 0))
		var q_completed: bool = bool(clk_res.get("quarter_completed", false))
		var evs: Array = clk_res.get("events", []) as Array
		if weeks_adv > 0:
			_top_hud.set_time_state(_time_speed_mode, state.current_week, state.era)
			if not evs.is_empty():
				_map_tab.show_feedback(str(evs[evs.size() - 1]))
				if _audio_mgr != null:
					_audio_mgr.play_sfx("crisis_alert" if str(evs[evs.size() - 1]).find("ATAQUE") != -1 else "turn_advance")
			if q_completed or not evs.is_empty():
				_refresh_all()
				if _present_next_modal_if_needed():
					pass
				elif state.era_transition_ready and state.era < 3:
					var tr_res: Dictionary = EraTransitionSystemScript.transition_to_next_era(state, catalog, true)
					_refresh_all()
					if bool(tr_res.get("ok", false)) and typeof(tr_res.get("transition", null)) == TYPE_DICTIONARY:
						_turn_report_modal.show_era_transition(tr_res["transition"] as Dictionary, state.era)
				elif state.victory_completed and typeof(state.last_turn_report) == TYPE_DICTIONARY:
					_turn_report_modal.show_report(state.last_turn_report as Dictionary, state)


func _on_time_speed_toggled() -> void:
	_time_speed_mode = WeeklyClockSystemScript.cycle_speed(_time_speed_mode)
	_week_accum_sec = 0.0
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	if _top_hud != null and state != null:
		_top_hud.set_time_state(_time_speed_mode, state.current_week, state.era)
	if _world_map != null:
		var anim_sc: float = 1.0 if _time_speed_mode == 0 else WeeklyClockSystemScript.get_map_animation_scale(_time_speed_mode)
		_world_map.call("set_animation_speed_scale", anim_sc)


func _open_advisor_help(screen_id: String) -> void:
	if _advisor_overlay != null:
		var era_id: int = state.era if state != null else 1
		_advisor_overlay.call("set_era_style", era_id)
		_advisor_overlay.call("open_help_for_screen", screen_id, settings, _audio_mgr)


func _on_help_requested(_title_text: String, _items: Array) -> void:
	_open_advisor_help(active_tab)


func _open_settings_modal() -> void:
	if _settings_modal != null:
		_settings_modal.call("open_modal", settings, _audio_mgr)


func _apply_all_settings() -> void:
	if settings == null:
		return
	if _audio_mgr != null:
		_audio_mgr.apply_settings(settings)
	if _top_hud != null:
		_top_hud.set_muted(bool(settings.master_muted))

	if DisplayServer.get_name() == "headless":
		return
	var specs: Dictionary = settings.get_graphics_specs()
	var sc: float = float(specs.get("scale", 1.5))
	var msaa: int = int(specs.get("msaa", 1))
	var root_vp: Viewport = get_viewport()
	if root_vp != null:
		root_vp.scaling_3d_scale = sc
		root_vp.msaa_3d = msaa as Viewport.MSAA
	if _subviewport != null:
		_subviewport.scaling_3d_scale = sc
		_subviewport.msaa_3d = msaa as Viewport.MSAA
	if _workshop_tab != null:
		_workshop_tab.call("apply_graphics_specs", sc, msaa)


func _on_advisor_tips_reset() -> void:
	if _game_shell.visible:
		_advisor_overlay.call("try_show_for_screen", active_tab, settings, _audio_mgr)
	elif _candidacy_screen.visible:
		_advisor_overlay.call("try_show_for_screen", "candidacy", settings, _audio_mgr)


func _on_save_deleted() -> void:
	state = null
	if settings != null:
		settings.call("reset_for_new_career")
	_refresh_entry_screens()
	if _game_shell.visible:
		_settings_modal.call("close_modal")
		_show_title_screen()


func _on_new_career_requested() -> void:
	if settings != null:
		settings.call("reset_for_new_career")
	_show_nation_select()


func _refresh_entry_screens() -> void:
	var summary: Dictionary = SaveManagerScript.peek_save_summary(catalog)
	if _title_screen != null:
		_title_screen.call("refresh_save_state", summary, _audio_mgr)
	if _nation_select != null:
		_nation_select.populate(catalog, bool(summary.get("exists", false)), _audio_mgr)


func _on_mute_toggled() -> void:
	if _audio_mgr == null or settings == null:
		return
	var muted: bool = _audio_mgr.toggle_mute()
	settings.master_muted = muted
	settings.save_settings()
	_top_hud.set_muted(muted)


func _on_viewport_resized() -> void:
	if _top_hud != null:
		_top_hud.apply_safe_area_inset()
	if _bottom_nav != null:
		_bottom_nav.call("apply_safe_area_inset")
	_layout_game_shell()


func _update_responsive_heights() -> void:
	_layout_game_shell()


func _show_title_screen() -> void:
	theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)
	_refresh_entry_screens()
	_title_screen.visible = true
	_nation_select.visible = false
	_candidacy_screen.visible = false
	_game_shell.visible = false
	if _audio_mgr != null:
		_audio_mgr.set_era_music(1)
	if _advisor_overlay != null:
		_advisor_overlay.call("_close_overlay")


func _show_nation_select() -> void:
	theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)
	_refresh_entry_screens()
	_title_screen.visible = false
	_nation_select.visible = true
	_candidacy_screen.visible = false
	_game_shell.visible = false
	if _advisor_overlay != null:
		_advisor_overlay.call("_close_overlay")


func _on_open_candidacy_prologue(country_id: String) -> void:
	if settings != null:
		settings.call("reset_for_new_career")
	var diff_mode: String = str(_nation_select.call("get_selected_difficulty")) if _nation_select != null else "medium"
	var time_mode: String = str(_nation_select.call("get_selected_timeline")) if _nation_select != null else "historical"
	_title_screen.visible = false
	_nation_select.visible = false
	_game_shell.visible = false
	_candidacy_screen.visible = true
	_candidacy_screen.call("start_for_country", country_id, catalog, _audio_mgr, -1, diff_mode, time_mode)
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", 1)
		_advisor_overlay.call("try_show_for_screen", "candidacy", settings, _audio_mgr)


func _on_candidacy_finished(final_state: RefCounted) -> void:
	SaveManagerScript.save_game(final_state)
	enter_campaign(final_state)


func enter_campaign(campaign_state: RefCounted) -> void:
	state = campaign_state
	_time_speed_mode = 0
	_week_accum_sec = 0.0
	selected_country_id = state.player_country_id
	_title_screen.visible = false
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _ending_modal != null:
		_ending_modal.visible = false
	_game_shell.visible = true
	_layout_game_shell()
	if _audio_mgr != null:
		_audio_mgr.set_era_music(state.era)
	_world_map.populate_countries(catalog, state)
	_world_map.focus_country(catalog, selected_country_id, true)
	_on_tab_selected("map")
	_refresh_all()
	_layout_game_shell()
	if state.total_turns_elapsed == 0 and state.timeline_mode == "divergent" and not state.alt_history_bulletins.is_empty() and _shown_bulletin_campaign_id != state.campaign_id:
		_shown_bulletin_campaign_id = state.campaign_id
		_crisis_modal.call("show_alt_history_bulletins", state.alt_history_bulletins, state.era)


func _on_start_new_campaign_direct(country_id: String) -> void:
	if settings != null:
		settings.call("reset_for_new_career")
	var diff_mode: String = str(_nation_select.call("get_selected_difficulty")) if _nation_select != null else "medium"
	var time_mode: String = str(_nation_select.call("get_selected_timeline")) if _nation_select != null else "historical"
	var dyn_seed: int = 193801
	if time_mode == "divergent":
		dyn_seed = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 1001
	var new_state: RefCounted = GameStateScript.create_new(country_id, catalog, dyn_seed, diff_mode, time_mode)
	SaveManagerScript.save_game(new_state)
	enter_campaign(new_state)


func _on_continue_save() -> void:
	var loaded: Dictionary = SaveManagerScript.load_game()
	if bool(loaded.get("ok", false)) and loaded.get("state", null) != null:
		enter_campaign(loaded["state"] as RefCounted)


func _on_map_gui_input(event: InputEvent) -> void:
	if _world_map != null and active_tab == "map":
		var pos: Vector2 = Vector2.ZERO
		if event is InputEventMouse:
			pos = (event as InputEventMouse).position
		elif event is InputEventScreenTouch:
			pos = (event as InputEventScreenTouch).position
		elif event is InputEventScreenDrag:
			pos = (event as InputEventScreenDrag).position
		_world_map.handle_viewport_input(event, pos)


func _on_recenter_map() -> void:
	if state == null:
		return
	selected_country_id = state.player_country_id
	_world_map.focus_country(catalog, state.player_country_id, false)
	_world_map.refresh_state(catalog, state)
	_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)


func _on_country_selected(country_id: String) -> void:
	selected_country_id = country_id
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	_world_map.refresh_state(catalog, state)
	_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)


func _on_tab_selected(tab_id: String) -> void:
	var changed: bool = (active_tab != tab_id)
	active_tab = tab_id
	_bottom_nav.set_active_tab(tab_id)
	# Keep MapViewportContainer alive & visible behind translucent chrome!
	_viewport_container.visible = true
	_map_overlay_vbox.visible = (tab_id == "map")
	_cabinet_tab.visible = (tab_id == "cabinet")
	_country_tab.visible = (tab_id == "country")
	_workshop_tab.visible = (tab_id == "workshop")

	if changed:
		if tab_id == "cabinet":
			UIFxScript.animate_tab_enter(_cabinet_tab)
		elif tab_id == "country":
			UIFxScript.animate_tab_enter(_country_tab)
		elif tab_id == "workshop":
			UIFxScript.animate_tab_enter(_workshop_tab)
		elif tab_id == "map":
			UIFxScript.animate_tab_enter(_map_overlay_vbox)

	_refresh_all()
	_layout_game_shell()

	if _game_shell.visible and _advisor_overlay != null:
		var era_id: int = state.era if state != null else 1
		_advisor_overlay.call("set_era_style", era_id)
		_advisor_overlay.call("try_show_for_screen", tab_id, settings, _audio_mgr)


func _refresh_all() -> void:
	if state == null:
		return
	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
	theme = HollowayThemeScript.build_theme(era_pal["accent"] as Color, state.era)
	if _audio_mgr != null:
		_audio_mgr.set_era_music(state.era)
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", state.era)
	_top_hud.refresh(state, catalog)
	_bottom_nav.set_turn_button_state(state.era_transition_ready, state.get_unresolved_crises().size(), state.era, state.victory_completed)
	_refresh_resource_strip()
	_world_map.refresh_state(catalog, state)
	_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)
	_cabinet_tab.refresh(state, catalog, _audio_mgr)
	_country_tab.refresh(state, catalog, _audio_mgr)
	_workshop_tab.refresh(state, catalog, _audio_mgr)
	_layout_game_shell()


func _refresh_resource_strip() -> void:
	for child: Node in _resource_strip_hbox.get_children():
		_resource_strip_hbox.remove_child(child)
		child.queue_free()

	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
	_resource_strip_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(state.era, 14, 16, 10, 0.80))

	var stock: Dictionary = state.nation.get("stockpile", {}) as Dictionary
	var ore: float = float(stock.get("ore", 0.0))
	var oil: float = float(stock.get("oil", 0.0))
	var food: float = float(stock.get("food", 0.0))
	var rp: float = float(state.nation.get("research_points", 0.0))
	var fronts_cnt: int = state.get_active_fronts_count()

	var warn_col: Color = pal["warn"] as Color
	var ok_col: Color = pal["ok"] as Color
	var dng_col: Color = pal["danger"] as Color
	var acc_col: Color = pal["accent"] as Color
	var sec_col: Color = pal["accent_secondary"] as Color

	_add_strip_item(ICON_ORE, "%.0f" % ore, "MIN", warn_col if ore < 10.0 else acc_col, mono_f)
	_add_strip_item(ICON_OIL, "%.0f" % oil, "PET", warn_col if oil < 10.0 else acc_col.lightened(0.15), mono_f)
	_add_strip_item(ICON_FOOD, "%.0f" % food, "ALI", warn_col if food < 12.0 else ok_col, mono_f)
	_add_strip_item(ICON_SCIENCE, "%.0f" % rp, "P&D", sec_col, mono_f)

	if state.era == 2:
		_add_strip_text_pill("CORRIDA %.0f" % state.arms_race_index, sec_col, mono_f)
	elif state.era == 3:
		_add_strip_text_pill("CIBER %.0f" % state.cyber_defense_level, sec_col, mono_f)
	if fronts_cnt > 0:
		_add_strip_text_pill("⚔ %d" % fronts_cnt, dng_col, mono_f)


func _add_strip_item(icon_path: String, val_str: String, label_str: String, tint: Color, mono_f: Font) -> void:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	_resource_strip_hbox.add_child(hb)

	if ResourceLoader.exists(icon_path):
		var ir: TextureRect = TextureRect.new()
		ir.texture = load(icon_path) as Texture2D
		ir.custom_minimum_size = Vector2(24, 24)
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ir.modulate = tint
		hb.add_child(ir)

	var v: Label = Label.new()
	v.text = val_str
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_font_size_override("font_size", 26)
	v.add_theme_color_override("font_color", Color.WHITE)
	if mono_f != null:
		v.add_theme_font_override("font", mono_f)
	hb.add_child(v)

	var l: Label = Label.new()
	l.text = label_str
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
	hb.add_child(l)


func _add_strip_text_pill(txt: String, col: Color, mono_f: Font) -> void:
	var l: Label = Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", col)
	if mono_f != null:
		l.add_theme_font_override("font", mono_f)
	_resource_strip_hbox.add_child(l)


func _present_next_modal_if_needed() -> bool:
	if state == null:
		return false
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
		return true
	var pending_crises: Array = state.get_unresolved_crises()
	if not pending_crises.is_empty():
		var first_ac: Dictionary = pending_crises[0] as Dictionary
		var crisis_def: Dictionary = catalog.get_crisis(str(first_ac.get("crisis_id", "")))
		_crisis_modal.show_crisis(crisis_def, 1, pending_crises.size(), state.era)
		return true
	if typeof(state.pending_occupation_choice) == TYPE_DICTIONARY:
		_crisis_modal.call("show_occupation_choice", state.pending_occupation_choice as Dictionary, catalog, state.era)
		return true
	if typeof(state.pending_random_event) == TYPE_DICTIONARY:
		_crisis_modal.call("show_random_event", state.pending_random_event as Dictionary, state.era)
		return true
	if state.victory_completed and typeof(state.ending_record) == TYPE_DICTIONARY and _shown_victory_campaign_id != state.campaign_id:
		_shown_victory_campaign_id = state.campaign_id
		_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
		return true
	return false


func _on_next_turn_pressed() -> void:
	if state == null:
		return
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
		return
	if _present_next_modal_if_needed():
		return

	if state.victory_completed:
		if typeof(state.ending_record) == TYPE_DICTIONARY:
			_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
		elif typeof(state.last_turn_report) == TYPE_DICTIONARY:
			_turn_report_modal.show_report(state.last_turn_report as Dictionary, state)
		return

	if state.era_transition_ready and state.era < 3:
		if _audio_mgr != null:
			_audio_mgr.play_sfx("turn_advance")
		var tr_res: Dictionary = EraTransitionSystemScript.transition_to_next_era(state, catalog, true)
		_refresh_all()
		if bool(tr_res.get("ok", false)) and typeof(tr_res.get("transition", null)) == TYPE_DICTIONARY:
			_turn_report_modal.show_era_transition(tr_res["transition"] as Dictionary, state.era)
		return

	if _audio_mgr != null:
		_audio_mgr.play_sfx("turn_advance")
	var res: Dictionary = TurnEngineScript.advance_turn(state, catalog, true)
	if bool(res.get("ok", false)) and not state.game_over and not state.victory_completed and state.get_unresolved_crises().is_empty():
		RandomEventSystemScript.try_trigger_organic_event(state, catalog, false)
	_refresh_all()
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
	elif state.victory_completed and typeof(state.ending_record) == TYPE_DICTIONARY:
		_shown_victory_campaign_id = state.campaign_id
		_ending_modal.call("show_ending", state.ending_record as Dictionary, state.era)
	elif bool(res.get("ok", false)) and typeof(res.get("report", null)) == TYPE_DICTIONARY:
		_turn_report_modal.show_report(res["report"] as Dictionary, state)


func _on_turn_report_closed() -> void:
	if state == null:
		return
	_present_next_modal_if_needed()


func _on_crisis_choice(crisis_id: String, choice_id: String) -> void:
	var res: Dictionary = CrisisDirectorScript.resolve_crisis(state, catalog, crisis_id, choice_id)
	SaveManagerScript.save_game(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_random_event_choice(event_id: String, choice_id: String) -> void:
	var res: Dictionary = RandomEventSystemScript.resolve_random_event(state, catalog, event_id, choice_id)
	SaveManagerScript.save_game(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_market_purchase(seller_id: String, resource_key: String) -> void:
	var res: Dictionary = MarketSystemScript.buy_resource_lot(state, catalog, seller_id, resource_key)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_occupation_doctrine_changed(country_id: String, doctrine: String) -> void:
	var res: Dictionary = DiplomacySystemScript.set_occupation_doctrine(state, catalog, country_id, doctrine)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_support_bloc(target_bloc: String) -> void:
	var res: Dictionary = BlocAIScript.support_or_align_bloc(state, target_bloc, catalog)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_neutrality() -> void:
	var res: Dictionary = BlocAIScript.reaffirm_neutrality(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_diplomacy(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.start_diplomatic_mission(state, catalog, country_id)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_cancel_diplomatic_mission() -> void:
	var res: Dictionary = DiplomacySystemScript.cancel_diplomatic_mission(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_secret_pact(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.propose_secret_pact(state, catalog, country_id)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_declare_war(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.declare_war_on_country(state, catalog, country_id)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_send_allied_reinforcements(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.send_allied_reinforcements(state, catalog, country_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_request_allied_defense(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.request_allied_defense_aid(state, catalog, country_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_espionage(country_id: String) -> void:
	var res: Dictionary = BlocAIScript.run_espionage_operation(state, country_id)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_mobilize() -> void:
	var res: Dictionary = BlocAIScript.mobilize_division(state)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_front_divisions_changed(front_id: String, delta: int) -> void:
	var res: Dictionary = BlocAIScript.adjust_front_divisions(state, front_id, delta)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_minister_appointed(ministry: String, minister_id: String) -> void:
	var res: Dictionary = CabinetSystemScript.appoint_minister(state, catalog, ministry, minister_id)
	_cabinet_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_budget_updated(defense: int, industry: int, health: int, science: int, spending_rate: float) -> void:
	TurnEngineScript.set_budget(state, defense, industry, health, science, spending_rate)
	_refresh_all()


func _on_part_unlock(part_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.unlock_part(state, catalog, part_id)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_vehicle_blueprint_create(vehicle_type: String, bp_name: String, slot_parts: Dictionary) -> void:
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)
	var res: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(
		state,
		catalog,
		vehicle_type,
		bp_name,
		slot_parts,
		int(mults.get("modular_complexity_reduction", 0))
	)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_production_start(blueprint_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.start_production(state, blueprint_id)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
