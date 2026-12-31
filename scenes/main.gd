extends Control

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const TurnEngineScript = preload("res://core/turn_engine.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const RandomEventSystemScript = preload("res://core/random_event_system.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")
const NeutralityFlashpointsScript = preload("res://core/neutrality_flashpoints.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const CrisisDirectorScript = preload("res://core/crisis_director.gd")
const EraTransitionSystemScript = preload("res://core/era_transition_system.gd")
const RecapGeneratorScript = preload("res://core/recap_generator.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const WeeklyChallengeSystemScript = preload("res://core/weekly_challenge_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const WorldMapScene = preload("res://scenes/map/world_map_25d.tscn")
const TitleScreenScript = preload("res://scenes/ui/title_screen.gd")
const OpeningSequenceScript = preload("res://scenes/ui/opening_sequence.gd")
const LoadingScreenScript = preload("res://scenes/ui/loading_screen.gd")
const ForceRailScript = preload("res://scenes/ui/kit/force_rail.gd")
const PauseMenuScript = preload("res://scenes/ui/pause_menu.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const LayoutKitScript = preload("res://scenes/ui/kit/layout_kit.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const ConfirmSheetScript = preload("res://scenes/ui/kit/confirm_sheet.gd")
const SavesScreenScript = preload("res://scenes/ui/saves_screen.gd")
const NationSelectScript = preload("res://scenes/ui/nation_select.gd")
const CandidacyScreenScript = preload("res://scenes/ui/candidacy_screen.gd")
const CabinetFormationScreenScript = preload("res://scenes/ui/cabinet_formation_screen.gd")
const TopHudScript = preload("res://scenes/ui/top_hud.gd")
const BottomNavScript = preload("res://scenes/ui/bottom_nav.gd")
const MapTabScript = preload("res://scenes/ui/map_tab.gd")
const CabinetTabScript = preload("res://scenes/ui/cabinet_tab.gd")
const CountryTabScript = preload("res://scenes/ui/country_tab.gd")
const WorkshopTabScript = preload("res://scenes/ui/workshop_tab.gd")
const CrisisModalScript = preload("res://scenes/ui/crisis_modal.gd")
const TurnReportModalScript = preload("res://scenes/ui/turn_report_modal.gd")
const NuclearEndingSequenceScript = preload("res://scenes/ui/nuclear_ending_sequence.gd")
const NuclearEscalationSystemScript = preload("res://core/nuclear_escalation_system.gd")
const EndingEpilogueModalScript = preload("res://scenes/ui/ending_epilogue_modal.gd")
const RecapModalScript = preload("res://scenes/ui/recap_modal.gd")
const LegacyHallModalScript = preload("res://scenes/ui/legacy_hall_modal.gd")
const WeeklyChallengeModalScript = preload("res://scenes/ui/weekly_challenge_modal.gd")
const SettingsModalScript = preload("res://scenes/ui/settings_modal.gd")
const AboutLicensesModalScript = preload("res://scenes/ui/about_licenses_modal.gd")
const AdvisorOverlayScript = preload("res://scenes/ui/advisor_overlay.gd")
const HelpBottomSheetScript = preload("res://scenes/ui/help_bottom_sheet.gd")
const ForceInspectorDrawerScript = preload("res://scenes/ui/force_inspector_drawer.gd")
const FreeModeNationSelectScript = preload("res://scenes/ui/free_mode_nation_select.gd")
const FreeModeShellScript = preload("res://scenes/ui/free_mode_shell.gd")

const ICON_ORE: String = "res://assets/icons/ore.svg"
const ICON_OIL: String = "res://assets/icons/oil.svg"
const ICON_FOOD: String = "res://assets/icons/food.svg"
const ICON_SCIENCE: String = "res://assets/icons/science.svg"

var catalog: RefCounted
var state: RefCounted
var settings: RefCounted
var _perf_mgr: RefCounted
var _audio_mgr: RefCounted
var selected_country_id: String = ""
var active_tab: String = "map"

# Separated Pause and Speed controls: Pause toggles freely while preserving 1x / 5x / 10x!
var _clock_paused: bool = true
var _active_speed_mode: int = 1
var _week_accum_sec: float = 0.0
var _dirty_tabs: Dictionary = {"map": true, "cabinet": true, "country": true, "workshop": true}
var _world_map_dirty: bool = true
var _last_applied_theme_era: int = -1
var _perf_zero_copy_glass: bool = false
var _perf_low_proc_idle: bool = false
var _perf_skip_shader_warmup: bool = false
var _map_wake_timer_sec: float = 1.6
var _shader_warmup_done: bool = false

var _title_screen: Control
var _saves_screen: Control
var _opening: Control
var _opening_layer: CanvasLayer
var _loading_screen: Control
var _loading_busy: bool = false
var _applied_graphics_quality: String = ""
var _nation_select: Control
var _candidacy_screen: Control
var _cabinet_formation_screen: Control
var _free_mode_select: Control
var _free_mode_shell: Control
var _pending_free_mode_country_id: String = ""
var _free_mode_catalog_bridge: RefCounted
var _last_perf_specs: Dictionary = {}

# Edge-to-Edge Fullscreen GameShell: MapViewportContainer -> BackBufferCopy -> Liquid Glass HUD/Tabs/BottomNav
var _game_shell: Control
var _top_hud: PanelContainer
var _stage: Control
var _bottom_nav: PanelContainer
var _viewport_container: SubViewportContainer
var _subviewport: SubViewport
var _world_map: Node2D

var _map_overlay_vbox: VBoxContainer
var _oil_alert_btn: Button
var _map_touch_spacer: Control
var _force_rail: PanelContainer
var _pause_menu: Control
var _force_inspector_drawer: Control
var _map_tab: PanelContainer

var _cabinet_tab: Control
var _country_tab: Control
var _workshop_tab: Control
var _crisis_modal: Control
var _turn_report_modal: Control
var _ending_modal: Control
var _nuclear_sequence: Control
var _recap_modal: Control
var _legacy_hall_modal: Control
var _weekly_challenge_modal: Control
var _shown_bulletin_campaign_id: String = ""
var _shown_victory_campaign_id: String = ""
var _recorded_legacy_campaign_id: String = ""
var _last_legacy_result: Dictionary = {}
var _shown_diplomatic_outcome_id: String = ""
var _focused_flashpoint_id: String = ""

var _advisor_layer: CanvasLayer
var _advisor_overlay: Control
var _settings_layer: CanvasLayer
var _settings_modal: Control
var _help_layer: CanvasLayer
var _help_sheet: Control
var _about_layer: CanvasLayer
var _about_licenses_modal: Control
var _confirm_layer: CanvasLayer
var _confirm_nav_modal: ColorRect
var _confirm_nav_mode: String = ""


## Atrás da abertura, as telas são montadas aos poucos para a animação não travar.
signal shell_ready()
var is_shell_ready: bool = false
var _spread_build: bool = false


func _ready() -> void:
	_spread_build = has_meta("behind_boot")
	set_process(not _spread_build)
	if get_tree() != null:
		get_tree().set_quit_on_go_back(false)
		get_tree().set_auto_accept_quit(false)
	theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)
	_last_applied_theme_era = 1

	settings = SettingsManagerScript.new()
	settings.load_settings()

	_perf_mgr = PerformanceManagerScript.new()

	_audio_mgr = AudioManagerScript.new()
	_audio_mgr.attach(self)
	UIFxScript.default_audio = _audio_mgr
	# A abertura tem o som dela; a música do menu entra quando ela acaba.
	_audio_mgr.hold_music(DisplayServer.get_name() != "headless")
	_audio_mgr.apply_settings(settings)

	catalog = CatalogLoaderScript.new()
	catalog.load_all()

	await _build_shell()
	if _spread_build:
		await get_tree().process_frame
	_apply_all_settings()
	resized.connect(_on_viewport_resized)
	_refresh_entry_screens()
	_show_title_screen()
	if DisplayServer.get_name() != "headless":
		if not _spread_build:
			_play_opening()
		call_deferred("_warmup_shaders_once")
	is_shell_ready = true
	set_process(true)
	shell_ready.emit()


func _notification(what: int) -> void:
	if _spread_build and not is_shell_ready:
		return
	handle_lifecycle_notification(what)


func handle_lifecycle_notification(what: int) -> String:
	# Android & Mobile Lifecycle Compliance:
	# - Back Button routes through strict Z-order modal/tab stack and never exits abruptly without saving.
	# - Background / Focus-Out pauses weekly clocks (Story + Free Mode), mutes audio non-destructively, and autosaves.
	# - Resume / Focus-In restores audio respecting user's mute/volume settings while keeping clocks safely paused.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		return handle_back_request()

	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clock_paused = true
		_week_accum_sec = 0.0
		_sync_clock_ui_and_map()
		if _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.has_method("pause_for_background"):
			_free_mode_shell.call("pause_for_background")
		if _audio_mgr != null and _audio_mgr.has_method("set_background_paused"):
			_audio_mgr.call("set_background_paused", true)
		_save_all_active_state()
		return "background_paused"

	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _audio_mgr != null and _audio_mgr.has_method("set_background_paused"):
			_audio_mgr.call("set_background_paused", false)
		return "background_resumed"

	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_all_active_state()
		if DisplayServer.get_name() != "headless" and get_tree() != null:
			get_tree().quit()
		return "close_saved"

	return ""


func _save_all_active_state() -> void:
	if state != null:
		SaveManagerScript.save_game(state)
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.state != null:
		FreeModeStateScript.save_game(_free_mode_shell.state)
	if settings != null:
		settings.save_settings()


func handle_back_request() -> String:
	# 0. Abertura e carregamento
	if _opening != null and is_instance_valid(_opening):
		_opening.call("finish")
		return "opening_skipped"
	if _loading_busy:
		return "loading"
	# 1. Confirmation Modal itself
	if _confirm_nav_modal != null and _confirm_nav_modal.visible:
		_close_confirm_nav_modal()
		return "confirm_closed"

	# 2. Top Global Layers (About/Licenses -> Help -> Settings -> Advisor)
	if _about_licenses_modal != null and _about_licenses_modal.visible:
		if not bool(_about_licenses_modal.call("handle_back")):
			_about_licenses_modal.call("close_modal")
		return "modal_closed"
	if _help_sheet != null and _help_sheet.visible:
		if _help_sheet.has_method("close"):
			_help_sheet.call("close")
		else:
			_help_sheet.visible = false
		return "modal_closed"
	if _settings_modal != null and _settings_modal.visible:
		if _settings_modal.has_method("close_confirm_delete_popup") and bool(_settings_modal.call("close_confirm_delete_popup")):
			return "modal_closed"
		_settings_modal.call("close_modal")
		return "modal_closed"
	if _advisor_overlay != null and _advisor_overlay.visible:
		if _advisor_overlay.has_method("dismiss_via_back"):
			_advisor_overlay.call("dismiss_via_back")
		elif _advisor_overlay.has_method("_close_overlay"):
			_advisor_overlay.call("_close_overlay")
		else:
			_advisor_overlay.visible = false
		return "modal_closed"

	# 3. Free Mode Shell (Active Sandbox Session)
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible:
		return str(_free_mode_shell.call("handle_back_request"))

	# 4. Story Mode Game Shell
	if _game_shell != null and _game_shell.visible:
		if _pause_menu != null and _pause_menu.visible:
			_pause_menu.call("close_menu", true)
			return "modal_closed"
		if _force_inspector_drawer != null and _force_inspector_drawer.visible:
			_force_inspector_drawer.call("close_drawer")
			return "modal_closed"
		if _turn_report_modal != null and _turn_report_modal.visible:
			_turn_report_modal.visible = false
			_on_turn_report_closed()
			return "modal_closed"
		if _recap_modal != null and _recap_modal.visible:
			_recap_modal.visible = false
			_wake_map_viewport(1.2)
			return "modal_closed"
		if _nuclear_sequence != null and _nuclear_sequence.visible:
			_nuclear_sequence.call("finish")
			return "modal_closed"
		if _ending_modal != null and _ending_modal.visible:
			_ending_modal.visible = false
			_refresh_all()
			return "modal_closed"
		if _crisis_modal != null and _crisis_modal.visible:
			var c_mode: String = str(_crisis_modal.get("_modal_mode"))
			if c_mode == "bulletin" or c_mode == "diplomatic_outcome":
				_crisis_modal.visible = false
				_refresh_all()
				return "modal_closed"
			# Mandatory decision modal: consume Back safely without discarding active crisis/dilemma
			return "decision_blocked"

		if (active_tab == "country" and bool(_country_tab.call("handle_back"))) or (active_tab == "cabinet" and bool(_cabinet_tab.call("handle_back"))) or (active_tab == "workshop" and bool(_workshop_tab.call("handle_back"))):
			return "nav_back"
		if active_tab != "map":
			_on_tab_selected("map")
			return "tab_map"

		_open_pause_menu()
		return "pause_menu"

	# 5. Menu-level Modals (Legacy Hall, Weekly Challenge)
	if _legacy_hall_modal != null and _legacy_hall_modal.visible:
		_legacy_hall_modal.visible = false
		return "modal_closed"
	if _weekly_challenge_modal != null and _weekly_challenge_modal.visible:
		_weekly_challenge_modal.visible = false
		return "modal_closed"

	if _saves_screen != null and _saves_screen.visible:
		_saves_screen.call("handle_back")
		return "nav_back"

	# 6. Intermediate Flow Screens (Cabinet Formation -> Candidacy -> Nation Select -> Title)
	if _cabinet_formation_screen != null and _cabinet_formation_screen.visible:
		_show_title_screen()
		return "nav_back"
	if _candidacy_screen != null and _candidacy_screen.visible:
		if not _pending_free_mode_country_id.is_empty():
			_show_free_mode_select()
		else:
			_show_nation_select()
		return "nav_back"
	if _nation_select != null and _nation_select.visible:
		if bool(_nation_select.call("handle_back")):
			return "nav_back"
		_show_title_screen()
		return "nav_back"
	if _free_mode_select != null and _free_mode_select.visible:
		_show_title_screen()
		return "nav_back"

	# 7. Menu de um modo -> menu principal -> confirmação de saída
	if _title_screen != null and _title_screen.visible and bool(_title_screen.call("handle_back")):
		return "nav_back"
	_open_confirm_nav_modal("quit_app")
	return "confirm_quit"


func _build_shell() -> void:
	_game_shell = Control.new()
	_game_shell.name = "GameShell"
	_game_shell.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_game_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_game_shell)

	# Layer 0: 100% Fullscreen Edge-to-Edge Cartographic Map
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "MapViewportContainer"
	_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_viewport_container.stretch = true
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_container.gui_input.connect(_on_map_gui_input)
	_game_shell.add_child(_viewport_container)

	_subviewport = SubViewport.new()
	_subviewport.handle_input_locally = false
	_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport_container.add_child(_subviewport)

	_world_map = WorldMapScene.instantiate() as Node2D
	_world_map.country_selected.connect(_on_country_selected)
	_world_map.map_drag_started.connect(_on_map_drag_started)
	_subviewport.add_child(_world_map)
	if _spread_build:
		# Escondido atrás da abertura não se desenha nada em 3D: no Android isso parava a animação.
		_world_map.call("set_rendering_active", false)

	# Layer 1A: Liquid Glass Floating TopHud
	_top_hud = TopHudScript.new()
	_top_hud.name = "TopHud"
	_top_hud.warning_banner_pressed.connect(func() -> void: _on_tab_selected("country"))
	_top_hud.treasury_pressed.connect(func() -> void:
		_on_tab_selected("country")
		_country_tab.call("open_page", "treasury")
	)
	_top_hud.menu_requested.connect(_open_pause_menu)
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
	_map_overlay_vbox.add_theme_constant_override("separation", 0)
	_stage.add_child(_map_overlay_vbox)

	# Atalho de petróleo: só aparece quando o estoque está acabando.
	var oil_row: MarginContainer = MarginContainer.new()
	oil_row.name = "OilAlertRow"
	oil_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oil_row.add_theme_constant_override("margin_left", LayoutKitScript.px(20.0))
	_map_overlay_vbox.add_child(oil_row)
	_oil_alert_btn = LayoutKitScript.text_button("OilAlertShortcutButton", "", Color.WHITE)
	_oil_alert_btn.visible = false
	_oil_alert_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_oil_alert_btn.pressed.connect(_on_oil_shortcut_pressed)
	UIFxScript.bind_button(_oil_alert_btn, _audio_mgr, "click", false)
	oil_row.add_child(_oil_alert_btn)

	_map_touch_spacer = Control.new()
	_map_touch_spacer.name = "MapTouchSpacer"
	_map_touch_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_touch_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay_vbox.add_child(_map_touch_spacer)

	_force_rail = ForceRailScript.new()
	_force_rail.name = "ForceRail"
	_force_rail.force_pressed.connect(_open_force_inspector)
	_map_touch_spacer.add_child(_force_rail)

	var map_card_margin: MarginContainer = MarginContainer.new()
	map_card_margin.name = "MapCardMargin"
	map_card_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_map_tab.auto_recruit_changed.connect(_on_auto_recruit_changed)
	_map_tab.front_divisions_changed.connect(_on_front_divisions_changed)
	_map_tab.front_max_requested.connect(_on_front_max_requested)
	_map_tab.front_offensive_requested.connect(_on_front_offensive_requested)
	_map_tab.recenter_requested.connect(_on_recenter_map)
	_map_tab.collapse_toggled.connect(func(_c: bool) -> void: _layout_game_shell())
	map_card_margin.add_child(_map_tab)

	if _spread_build:
		await get_tree().process_frame
	_cabinet_tab = CabinetTabScript.new()
	_cabinet_tab.name = "CabinetTab"
	_cabinet_tab.minister_appointed.connect(_on_minister_appointed)
	_cabinet_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("cabinet"))
	_stage.add_child(_cabinet_tab)

	if _spread_build:
		await get_tree().process_frame
	_country_tab = CountryTabScript.new()
	_country_tab.name = "CountryTab"
	_country_tab.budget_updated.connect(_on_budget_updated)
	_country_tab.market_purchase_requested.connect(_on_market_purchase)
	_country_tab.oil_industry_upgrade_requested.connect(_on_oil_industry_upgrade)
	_country_tab.occupation_doctrine_changed.connect(_on_occupation_doctrine_changed)
	_country_tab.megaproject_start_requested.connect(_on_megaproject_start)
	_country_tab.megaproject_pause_toggled.connect(_on_megaproject_pause_toggled)
	_country_tab.export_empire_requested.connect(_on_export_empire_summary)
	_country_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("country"))
	_stage.add_child(_country_tab)

	if _spread_build:
		await get_tree().process_frame
	_workshop_tab = WorkshopTabScript.new()
	_workshop_tab.name = "WorkshopTab"
	_workshop_tab.part_unlock_requested.connect(_on_part_unlock)
	_workshop_tab.vehicle_blueprint_create_requested.connect(_on_vehicle_blueprint_create)
	_workshop_tab.production_start_requested.connect(_on_production_start)
	_workshop_tab.production_pause_toggled.connect(_on_production_pause_toggled)
	_workshop_tab.production_cancel_requested.connect(_on_production_cancel)
	_workshop_tab.blueprint_archive_toggled.connect(_on_blueprint_archive_toggled)
	_workshop_tab.units_retire_requested.connect(_on_units_retire)
	_workshop_tab.units_export_requested.connect(_on_units_export)
	_workshop_tab.auto_production_changed.connect(_on_auto_production_changed)
	_workshop_tab.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("workshop"))
	_stage.add_child(_workshop_tab)
	if _spread_build:
		_workshop_tab.call("set_hangar_active", false)

	# Layer 1C: Liquid Glass Floating BottomNav
	if _spread_build:
		await get_tree().process_frame
	_bottom_nav = BottomNavScript.new()
	_bottom_nav.name = "BottomNav"
	_bottom_nav.bind_audio(_audio_mgr)
	_bottom_nav.tab_selected.connect(_on_tab_selected)
	_bottom_nav.next_turn_pressed.connect(_on_next_turn_pressed)
	_bottom_nav.pause_toggled.connect(_on_pause_toggled)
	_bottom_nav.time_speed_toggled.connect(_on_time_speed_toggled)
	_bottom_nav.minimum_size_changed.connect(_layout_game_shell)
	_game_shell.add_child(_bottom_nav)

	if _spread_build:
		await get_tree().process_frame
	_nation_select = NationSelectScript.new()
	_nation_select.name = "NationSelect"
	_nation_select.visible = false
	_nation_select.nation_chosen.connect(_on_open_candidacy_prologue)
	_nation_select.quick_start_chosen.connect(func(cid: String) -> void: _load_then(_on_start_new_campaign_direct.bind(cid), _country_year(cid, "1938"), "Preparando o mapa"))
	_nation_select.back_to_title_requested.connect(_show_title_screen)
	_nation_select.help_requested.connect(func(_t: String, _i: Array) -> void: _open_advisor_help("nation_select"))
	add_child(_nation_select)

	if _spread_build:
		await get_tree().process_frame
	_candidacy_screen = CandidacyScreenScript.new()
	_candidacy_screen.name = "CandidacyScreen"
	_candidacy_screen.visible = false
	_candidacy_screen.candidacy_finished.connect(_on_candidacy_finished)
	_candidacy_screen.midterm_election_completed.connect(_on_midterm_election_completed)
	_candidacy_screen.back_requested.connect(_on_candidacy_back_requested)
	_candidacy_screen.help_requested.connect(func(_t: String, _i: Array) -> void:
		_open_advisor_help("free_candidacy" if not _pending_free_mode_country_id.is_empty() else "candidacy")
	)
	add_child(_candidacy_screen)

	if _spread_build:
		await get_tree().process_frame
	_cabinet_formation_screen = CabinetFormationScreenScript.new()
	_cabinet_formation_screen.name = "CabinetFormationScreen"
	_cabinet_formation_screen.visible = false
	_cabinet_formation_screen.cabinet_confirmed.connect(_on_cabinet_formation_confirmed)
	add_child(_cabinet_formation_screen)

	if _spread_build:
		await get_tree().process_frame
	_free_mode_select = FreeModeNationSelectScript.new()
	_free_mode_select.name = "FreeModeNationSelect"
	_free_mode_select.visible = false
	_free_mode_select.start_free_mode_requested.connect(func(cid: String, with_prologue: bool) -> void:
		if with_prologue: _on_start_free_mode(cid, true)
		else: _load_then(_on_start_free_mode.bind(cid, false), _country_year(cid, "2026"), "Preparando o mapa", BrandMarkScript.FREE_MODE_LOOK)
	)
	_free_mode_select.back_requested.connect(_show_title_screen)
	add_child(_free_mode_select)
	# _free_mode_shell é instanciado sob demanda (lazy) via _ensure_free_mode_shell() para economizar >50% de VRAM!

	if _spread_build:
		await get_tree().process_frame
	_title_screen = TitleScreenScript.new()
	_title_screen.name = "TitleScreen"
	_title_screen.continue_career_requested.connect(func() -> void:
		var saved: Dictionary = SaveManagerScript.peek_save_summary(catalog)
		_load_then(_on_continue_save, SavesScreenScript.save_title(saved), "Abrindo a partida", clampi(int(saved.get("era", 1)), 1, 3))
	)
	_title_screen.new_career_requested.connect(_on_new_career_requested)
	_title_screen.free_mode_requested.connect(_show_free_mode_select)
	_title_screen.continue_free_mode_requested.connect(func() -> void: _load_then(_on_continue_free_mode, SavesScreenScript.save_title(FreeModeStateScript.peek_save_summary()), "Abrindo a partida", BrandMarkScript.FREE_MODE_LOOK))
	_title_screen.saves_requested.connect(_open_saves_screen)
	_title_screen.weekly_challenge_requested.connect(_open_weekly_challenge_modal)
	_title_screen.legacy_hall_requested.connect(_open_legacy_hall_modal)
	_title_screen.settings_requested.connect(_open_settings_modal)
	add_child(_title_screen)

	if _spread_build:
		await get_tree().process_frame
	_saves_screen = SavesScreenScript.new()
	_saves_screen.name = "SavesScreen"
	_saves_screen.continue_story_requested.connect(func() -> void: _title_screen.continue_career_requested.emit())
	_saves_screen.continue_free_requested.connect(func() -> void: _title_screen.continue_free_mode_requested.emit())
	_saves_screen.delete_story_requested.connect(func() -> void:
		SaveManagerScript.delete_save()
		_on_save_deleted()
	)
	_saves_screen.delete_free_requested.connect(func() -> void:
		FreeModeStateScript.delete_save()
		_refresh_entry_screens()
	)
	add_child(_saves_screen)

	if _spread_build:
		await get_tree().process_frame
	_crisis_modal = CrisisModalScript.new()
	_crisis_modal.name = "CrisisModal"
	_crisis_modal.bind_audio(_audio_mgr)
	_crisis_modal.choice_selected.connect(_on_crisis_choice)
	_crisis_modal.random_event_choice_selected.connect(_on_random_event_choice)
	_crisis_modal.storylet_choice_selected.connect(_on_storylet_choice)
	_crisis_modal.flashpoint_choice_selected.connect(_on_flashpoint_choice)
	_crisis_modal.clarification_choice_selected.connect(_on_clarification_choice)
	_crisis_modal.inbound_dilemma_choice_selected.connect(_on_inbound_dilemma_choice)
	_crisis_modal.occupation_choice_selected.connect(_on_occupation_doctrine_changed)
	_crisis_modal.diplomatic_secret_pact_requested.connect(_on_secret_pact)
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
	_ending_modal.continue_endgame_infinite_requested.connect(_on_continue_endgame_infinite)
	_ending_modal.export_empire_summary_requested.connect(_on_export_empire_summary)
	add_child(_ending_modal)
	_nuclear_sequence = NuclearEndingSequenceScript.new()
	_nuclear_sequence.name = "NuclearEndingSequence"
	_nuclear_sequence.finished.connect(_show_title_screen)
	add_child(_nuclear_sequence)

	_recap_modal = RecapModalScript.new()
	_recap_modal.name = "RecapModal"
	_recap_modal.bind_audio(_audio_mgr)
	_recap_modal.continue_pressed.connect(func() -> void: _wake_map_viewport(1.2))
	add_child(_recap_modal)

	_legacy_hall_modal = LegacyHallModalScript.new()
	_legacy_hall_modal.name = "LegacyHallModal"
	_legacy_hall_modal.bind_audio(_audio_mgr)
	add_child(_legacy_hall_modal)

	_weekly_challenge_modal = WeeklyChallengeModalScript.new()
	_weekly_challenge_modal.name = "WeeklyChallengeModal"
	_weekly_challenge_modal.bind_audio(_audio_mgr)
	_weekly_challenge_modal.start_weekly_requested.connect(func() -> void: _load_then(_on_start_weekly_challenge, "Desafio da semana", "Preparando o mapa"))
	add_child(_weekly_challenge_modal)

	_advisor_layer = CanvasLayer.new()
	_advisor_layer.name = "AdvisorLayer"
	_advisor_layer.layer = 25
	add_child(_advisor_layer)

	_advisor_overlay = AdvisorOverlayScript.new()
	_advisor_overlay.name = "AdvisorOverlay"
	_advisor_overlay.glossary_requested.connect(_open_complete_glossary)
	_advisor_layer.add_child(_advisor_overlay)

	_settings_layer = CanvasLayer.new()
	_settings_layer.name = "SettingsLayer"
	_settings_layer.layer = 32
	add_child(_settings_layer)

	_settings_modal = SettingsModalScript.new()
	_settings_modal.name = "SettingsModal"
	_settings_modal.settings_changed.connect(_on_settings_changed)
	_settings_modal.advisor_tips_reset_requested.connect(_on_advisor_tips_reset)
	_settings_modal.save_deleted.connect(_on_save_deleted)
	_settings_modal.about_licenses_requested.connect(_open_about_licenses_modal)
	_settings_modal.save_and_exit_to_menu_requested.connect(_on_save_and_exit_to_menu_from_settings)
	_settings_layer.add_child(_settings_modal)

	_help_layer = CanvasLayer.new()
	_help_layer.name = "HelpLayer"
	_help_layer.layer = 35
	add_child(_help_layer)

	_help_sheet = HelpBottomSheetScript.new()
	_help_sheet.name = "GlobalHelpBottomSheet"
	_help_sheet.bind_audio(_audio_mgr)
	_help_layer.add_child(_help_sheet)

	_about_layer = CanvasLayer.new()
	_about_layer.name = "AboutLicensesLayer"
	_about_layer.layer = 38
	add_child(_about_layer)

	_about_licenses_modal = AboutLicensesModalScript.new()
	_about_licenses_modal.name = "AboutLicensesModal"
	_about_layer.add_child(_about_licenses_modal)

	_confirm_layer = CanvasLayer.new()
	_confirm_layer.name = "ConfirmNavLayer"
	_confirm_layer.layer = 42
	add_child(_confirm_layer)
	_build_confirm_nav_modal()

	_force_inspector_drawer = ForceInspectorDrawerScript.new()
	_force_inspector_drawer.name = "ForceInspectorDrawer"
	_force_inspector_drawer.visibility_changed.connect(func() -> void: _bottom_nav.set_held(_force_inspector_drawer.visible))
	_force_inspector_drawer.produce_blueprint_requested.connect(_on_production_start)
	_force_inspector_drawer.pause_order_requested.connect(_on_production_pause_toggled)
	_force_inspector_drawer.cancel_order_requested.connect(_on_production_cancel)
	_force_inspector_drawer.retire_units_requested.connect(_on_units_retire)
	_force_inspector_drawer.export_units_requested.connect(_on_units_export)
	_force_inspector_drawer.mobilize_division_requested.connect(_on_mobilize)
	_force_inspector_drawer.intelligence_invested.connect(func(msg: String) -> void:
		_map_tab.show_feedback(msg)
		_refresh_all()
	)
	_force_inspector_drawer.auto_recruit_changed.connect(_on_auto_recruit_changed)
	_force_inspector_drawer.open_workshop_requested.connect(_on_open_workshop_for_vehicle)
	add_child(_force_inspector_drawer)

	_pause_menu = PauseMenuScript.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.resumed.connect(func() -> void: _set_clock_paused(false))
	_pause_menu.next_turn_requested.connect(_on_next_turn_pressed)
	_pause_menu.advisor_requested.connect(func() -> void: _open_advisor_help(active_tab))
	_pause_menu.how_to_play_requested.connect(func() -> void: _open_complete_glossary(active_tab))
	_pause_menu.settings_requested.connect(_open_settings_modal)
	_pause_menu.save_and_exit_requested.connect(_on_save_and_exit_to_menu_from_settings)
	add_child(_pause_menu)

	var loading_layer: CanvasLayer = CanvasLayer.new()
	loading_layer.name = "LoadingLayer"
	loading_layer.layer = 60
	add_child(loading_layer)
	_loading_screen = LoadingScreenScript.new()
	_loading_screen.name = "LoadingScreen"
	loading_layer.add_child(_loading_screen)

	call_deferred("_layout_game_shell")


## A abertura começou antes do jogo; aqui ela passa a ser desta tela.
func adopt_opening(layer: CanvasLayer, opening: Control) -> void:
	layer.reparent(self)
	layer.layer = 55
	_opening_layer = layer
	_opening = opening
	_opening.connect("finished", _close_opening)


func _play_opening() -> void:
	_opening_layer = CanvasLayer.new()
	_opening_layer.name = "OpeningLayer"
	_opening_layer.layer = 55
	add_child(_opening_layer)
	_opening = OpeningSequenceScript.new()
	_opening.name = "OpeningSequence"
	_opening.finished.connect(_close_opening)
	_opening_layer.add_child(_opening)


func _close_opening() -> void:
	if _opening_layer == null:
		return
	var layer: CanvasLayer = _opening_layer
	_opening_layer = null
	if DisplayServer.get_name() != "headless":
		_opening.call("fade_sound", 0.35)
		var tw: Tween = create_tween()
		tw.tween_property(_opening, "modulate:a", 0.0, 0.35)
		await tw.finished
	_opening = null
	layer.queue_free()
	_audio_mgr.hold_music(false)


## Mostra a tela cheia de carregamento enquanto a partida é montada.
## Sem tela (testes), monta direto.
func _load_then(work: Callable, title: String, status: String, look: int = 1) -> void:
	if DisplayServer.get_name() == "headless" or _loading_screen == null:
		work.call()
		return
	if _loading_busy:
		return
	_loading_busy = true
	_loading_screen.call("open_full", title, status, -1, look)
	_loading_screen.call("set_progress", 0.35)
	for _i: int in range(14):
		await get_tree().process_frame
	work.call()
	_loading_screen.call("set_progress", 0.8, "Desenhando o mapa")
	_wake_map_viewport(2.0)
	for _j: int in range(10):
		await get_tree().process_frame
	_loading_screen.call("set_progress", 1.0)
	await get_tree().create_timer(0.45).timeout
	_loading_screen.call("close")
	_loading_busy = false
	# A partida já abre com o tempo correndo; dicas, crises e propostas param o relógio sozinhas.
	if _game_shell.visible and state != null and not state.game_over and not state.victory_completed:
		_set_clock_paused(false)
	elif _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible:
		_free_mode_shell.call("resume_clock")


## Aviso pequeno enquanto a troca de qualidade recompõe as cenas.
func _apply_graphics_with_notice() -> void:
	if _loading_screen == null or _loading_busy:
		_apply_all_settings()
		return
	_loading_busy = true
	_loading_screen.call("open_small", "Mudando a imagem", "Leva alguns segundos", _last_applied_theme_era)
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_all_settings()
	await get_tree().create_timer(0.7).timeout
	_loading_screen.call("close")
	_loading_busy = false


func _on_settings_changed() -> void:
	var wanted: String = str(settings.graphics_quality)
	if DisplayServer.get_name() != "headless" and not _applied_graphics_quality.is_empty() and wanted != _applied_graphics_quality:
		_apply_graphics_with_notice()
	else:
		_apply_all_settings()


func _country_year(country_id: String, year: String) -> String:
	var cname: String = str(catalog.get_country(country_id).get("name", ""))
	if cname.is_empty():
		cname = str(FreeModeStateScript.get_nation_template(country_id).get("name", country_id.to_upper()))
	return "%s, %s" % [cname, year]


func _open_saves_screen() -> void:
	_saves_screen.call("open_screen", SaveManagerScript.peek_save_summary(catalog), FreeModeStateScript.peek_save_summary(), _audio_mgr)


func _warmup_shaders_once() -> void:
	if _shader_warmup_done or DisplayServer.get_name() == "headless":
		return
	_shader_warmup_done = true
	# Em aparelhos Ultra-Leve / Econômico (2–4 GB RAM / Zero-Copy), não compila shaders pesados não usados!
	if _perf_skip_shader_warmup or _perf_zero_copy_glass:
		return
	# Pre-compile GLES3 shaders on 4x4 off-screen quads during TitleScreen to eliminate post-election stall!
	var holder: Control = Control.new()
	holder.name = "ShaderWarmupHolder"
	holder.position = Vector2(-64.0, -64.0)
	holder.size = Vector2(16.0, 16.0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)

	for sh_path: String in [
		"res://scenes/ui/shaders/liquid_glass_lite.gdshader",
		"res://scenes/ui/shaders/liquid_glass.gdshader",
		"res://scenes/map/map_cartographic.gdshader"
	]:
		var sh: Shader = ResourceCacheScript.get_shader(sh_path)
		if sh != null:
			var q: ColorRect = ColorRect.new()
			q.size = Vector2(4.0, 4.0)
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			q.material = sm
			holder.add_child(q)

	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(holder):
		holder.queue_free()


func _wake_map_viewport(grace_sec: float = 1.6) -> void:
	_map_wake_timer_sec = maxf(_map_wake_timer_sec, grace_sec)
	if DisplayServer.get_name() != "headless":
		OS.low_processor_usage_mode = false
	if _game_shell != null and _game_shell.visible and active_tab == "map":
		if _subviewport != null and _subviewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
			_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _world_map != null:
			_world_map.call("set_rendering_active", true)


func _update_viewport_gating() -> void:
	if _subviewport == null or _world_map == null or _workshop_tab == null:
		return
	var in_game: bool = (_game_shell != null and _game_shell.visible)
	var map_live: bool = (in_game and active_tab == "map")
	var hangar_live: bool = (in_game and active_tab == "workshop")

	# Freezing _subviewport when occluded preserves GPU/VRAM (<= 2 active viewports in Free Mode!)
	if _viewport_container != null:
		_viewport_container.visible = in_game
	_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if map_live else SubViewport.UPDATE_DISABLED
	_world_map.call("set_rendering_active", map_live)
	_workshop_tab.call("set_hangar_active", hangar_live)
	if map_live:
		_map_wake_timer_sec = maxf(_map_wake_timer_sec, 1.6)
	var in_free_mode: bool = (_free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible)
	if DisplayServer.get_name() != "headless":
		OS.low_processor_usage_mode = (_perf_low_proc_idle and not in_game and not in_free_mode)


func _layout_game_shell() -> void:
	if _spread_build and not is_shell_ready:
		return
	if _game_shell == null or _top_hud == null or _stage == null or _bottom_nav == null:
		return
	var shell_sz: Vector2 = size
	if shell_sz.x <= 10.0 or shell_sz.y <= 10.0:
		shell_sz = Vector2(1080.0, 1920.0)

	_game_shell.position = Vector2.ZERO
	_game_shell.size = shell_sz

	_viewport_container.position = Vector2.ZERO
	_viewport_container.size = shell_sz
	if _world_map != null:
		_world_map.call("on_viewport_resized", shell_sz)

	# Fora do mapa cada tela tem o próprio título; o topo com data e dinheiro é só do mapa.
	var on_map: bool = active_tab == "map"
	_top_hud.visible = on_map
	var top_h: float = _top_hud.get_combined_minimum_size().y if on_map else HollowayThemeScript.get_safe_area_top_inset(shell_sz.y)
	var nav_h: float = maxf(_bottom_nav.get_combined_minimum_size().y, _bottom_nav.custom_minimum_size.y)

	_top_hud.position = Vector2.ZERO
	_top_hud.size = Vector2(shell_sz.x, top_h)

	_bottom_nav.position = Vector2(0.0, shell_sz.y - nav_h)
	_bottom_nav.size = Vector2(shell_sz.x, nav_h)
	# O painel de forças deixa a barra de baixo à mão.
	_force_inspector_drawer.offset_bottom = -nav_h

	var stage_h: float = maxf(240.0, shell_sz.y - top_h - nav_h)
	_stage.position = Vector2(0.0, top_h)
	_stage.size = Vector2(shell_sz.x, stage_h)

	if _map_tab != null:
		_map_tab.apply_responsive_height(stage_h)
		var drawer_h: float = _map_tab.custom_minimum_size.y
		if _world_map != null:
			_world_map.call("set_ui_pan_margins", top_h, nav_h + drawer_h)
	call_deferred("_layout_force_sidebar")


func _layout_force_sidebar() -> void:
	if _force_rail == null or _map_touch_spacer == null or _map_touch_spacer.size.y < 120.0:
		return
	# Com a gaveta aberta sobra pouco mapa: o contador sai para não ficar cortado.
	_force_rail.visible = not bool(_map_tab.call("is_sheet_expanded"))
	_force_rail.call("fit_to", _map_touch_spacer.size)


func _refresh_force_sidebar() -> void:
	if state == null or _force_rail == null:
		return
	var gsum: Dictionary = ProductionPlannerScript.compute_global_summary(state)
	var values: Dictionary = (gsum.get("service_by_type", {}) as Dictionary).duplicate()
	values["troops"] = int(state.nation.get("divisions", 0))
	values["intel"] = roundi(IntelligenceSystemScript.get_level(state))
	var producing: Dictionary = {"troops": bool(state.auto_recruit_config.get("enabled", false))}
	var queued: Dictionary = gsum.get("queued_by_type", {}) as Dictionary
	for vtype: String in ["tank", "aircraft", "helicopter", "ship"]:
		producing[vtype] = int(queued.get(vtype, 0)) > 0
	_force_rail.call("set_era", state.era)
	_force_rail.call("set_values", values, producing, {"helicopter": HelicopterProgramScript.is_available(state)})
	if _force_inspector_drawer != null:
		_force_inspector_drawer.call("refresh_if_open", state, catalog)
	_layout_force_sidebar()


func _open_pause_menu() -> void:
	if state == null or _pause_menu == null:
		return
	_set_clock_paused(true)
	var works: int = 1 if typeof(state.active_megaproject) == TYPE_DICTIONARY else 0
	_pause_menu.call("open_menu", state.era, "%s, %s, semana %d de 12" % [
		str(catalog.get_country(state.player_country_id).get("name", "")), LayoutKitScript.quarter_text(state.year, state.quarter), state.current_week
	], [
		[CurrencyFormatterScript.fmt(float(state.nation.get("treasury", 0.0))), "em caixa"],
		["%.0f%%" % float(state.nation.get("approval", 50.0)), "de aprovação"],
		[str(works), "obra em curso" if works == 1 else "obras em curso"]
	], not state.game_over and not state.victory_completed, _audio_mgr)


func _set_clock_paused(paused: bool) -> void:
	_clock_paused = paused
	_week_accum_sec = 0.0
	_wake_map_viewport(1.6)
	_sync_clock_ui_and_map()


func _open_force_inspector(category: String) -> void:
	if state == null or _force_inspector_drawer == null:
		return
	_force_inspector_drawer.call("open_for_category", category, state, catalog, _audio_mgr)


func _on_open_workshop_for_vehicle(vehicle_type: String) -> void:
	_on_tab_selected("workshop")
	if _workshop_tab != null and not vehicle_type.is_empty():
		_workshop_tab.call("_select_vehicle", vehicle_type)


func _get_effective_speed() -> int:
	return 0 if _clock_paused else _active_speed_mode


func _process(delta: float) -> void:
	# Governador dinâmico anti-travamento + Micro-Escalador Dinâmico 3D (G6) ativo em TODAS as telas
	if _perf_mgr != null and DisplayServer.get_name() != "headless":
		var downgraded: Dictionary = _perf_mgr.call("record_frame_delta", delta) as Dictionary
		if not downgraded.is_empty():
			_apply_performance_specs(downgraded)
		else:
			var dyn_sc: float = float(_perf_mgr.call("record_dynamic_resolution_delta", delta))
			if dyn_sc > 0.0:
				_apply_dynamic_3d_scale(dyn_sc)

	if state == null:
		return

	# Demand-driven map SubViewport sleeping on mobile: when paused, untouched & no flights, sleep to ~5% GPU!
	if DisplayServer.get_name() != "headless" and _game_shell != null and _game_shell.visible and active_tab == "map" and _world_map != null:
		var has_live_motion: bool = (
			not _clock_paused
			or typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY
			or typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY
			or typeof(state.active_flashpoint) == TYPE_DICTIONARY
			or bool(_world_map.call("is_camera_moving"))
		)
		if has_live_motion:
			_map_wake_timer_sec = maxf(_map_wake_timer_sec, 1.2)
			if _subviewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
				_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				_world_map.call("set_rendering_active", true)
			OS.low_processor_usage_mode = false
		else:
			if _map_wake_timer_sec > 0.0:
				_map_wake_timer_sec -= delta
			else:
				if _subviewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
					_subviewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
					_world_map.call("set_rendering_active", false)
				if _perf_low_proc_idle:
					OS.low_processor_usage_mode = true

	var modal_blocking: bool = (
		not _game_shell.visible
		or (_crisis_modal != null and _crisis_modal.visible)
		or (_turn_report_modal != null and _turn_report_modal.visible)
		or (_ending_modal != null and _ending_modal.visible)
		or (_nuclear_sequence != null and _nuclear_sequence.visible)
		or (_recap_modal != null and _recap_modal.visible)
		or (_legacy_hall_modal != null and _legacy_hall_modal.visible)
		or (_weekly_challenge_modal != null and _weekly_challenge_modal.visible)
		or (_advisor_overlay != null and _advisor_overlay.visible)
		or (_settings_modal != null and _settings_modal.visible)
		or (_help_sheet != null and _help_sheet.visible)
		or (_force_inspector_drawer != null and _force_inspector_drawer.visible)
		or (_pause_menu != null and _pause_menu.visible)
		or _loading_busy
	)

	var eff_speed: int = _get_effective_speed()
	var dip_mult: float = 1.0
	if eff_speed == 5:
		dip_mult = 2.6
	elif eff_speed == 10:
		dip_mult = 4.8

	if typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY and not modal_blocking:
		var step_res: Dictionary = DiplomacySystemScript.advance_diplomatic_mission(state, catalog, delta * dip_mult)
		if bool(step_res.get("completed", false)):
			var outcome: Dictionary = step_res.get("outcome", {}) as Dictionary
			if _audio_mgr != null:
				_audio_mgr.play_sfx("turn_advance")
			SaveManagerScript.save_game(state)
			_sound_result(outcome)
			_map_tab.show_feedback(str(outcome.get("message", "")))
			_refresh_all()
			_present_diplomatic_outcome_popup(outcome)
		elif bool(step_res.get("phase_changed", false)):
			_dirty_tabs["map"] = true
			if active_tab == "map":
				_refresh_tab_if_dirty("map")

	# AI-Initiated Inbound Diplomatic Flight animation -> auto-pause & present bilateral dilemma on landing!
	if typeof(state.active_inbound_diplomatic_mission) == TYPE_DICTIONARY and not modal_blocking:
		var inb_step: Dictionary = DiplomacySystemScript.advance_inbound_ai_mission(state, catalog, delta * dip_mult)
		if bool(inb_step.get("completed", false)):
			_clock_paused = true
			_sync_clock_ui_and_map()
			if _audio_mgr != null:
				_audio_mgr.play_sfx("turn_advance")
			SaveManagerScript.save_game(state)
			_refresh_all()
			_present_next_modal_if_needed()

	# Neutrality Flashpoint Live Map Animation -> focus camera, animate intercept/blast, then auto-pause & open dispatch!
	if typeof(state.active_flashpoint) == TYPE_DICTIONARY and not modal_blocking:
		var fp_cur: Dictionary = state.active_flashpoint as Dictionary
		if str(fp_cur.get("phase", "")) == "animating_on_map":
			var fp_uid: String = "%s_%d_%d" % [str(fp_cur.get("id", "")), state.total_turns_elapsed, state.current_week]
			if _focused_flashpoint_id != fp_uid and _world_map != null:
				_focused_flashpoint_id = fp_uid
				var inter_d: Dictionary = fp_cur.get("intercept_px", {}) as Dictionary
				_world_map.call("focus_pixel_smooth", Vector2(float(inter_d.get("x", 1024.0)), float(inter_d.get("y", 512.0))), false)
			var fp_step: Dictionary = NeutralityFlashpointsScript.advance_flashpoint_animation(state, delta)
			if bool(fp_step.get("completed_animation", false)):
				_clock_paused = true
				_sync_clock_ui_and_map()
				if _audio_mgr != null:
					_audio_mgr.play_sfx("crisis_alert")
				_refresh_all()
				_present_next_modal_if_needed()

	if not modal_blocking and eff_speed > 0:
		var clk_res: Dictionary = WeeklyClockSystemScript.tick(state, catalog, _week_accum_sec, delta, eff_speed, true)
		_week_accum_sec = float(clk_res.get("accum_sec", 0.0))
		var weeks_adv: int = int(clk_res.get("weeks_advanced", 0))
		var q_completed: bool = bool(clk_res.get("quarter_completed", false))
		var evs: Array = clk_res.get("events", []) as Array
		if weeks_adv > 0:
			# In-place zero-churn HUD update every week!
			_top_hud.refresh_weekly_in_place(state)
			_bottom_nav.set_time_state(_clock_paused, _active_speed_mode, state.current_week, state.era)
			_world_map.call("sync_front_targets", state)
			if not evs.is_empty():
				var latest_ev: String = str(evs[evs.size() - 1])
				_map_tab.show_feedback(latest_ev)
				if _audio_mgr != null:
					_audio_mgr.play_sfx("crisis_alert" if latest_ev.find("ATAQUE") != -1 or latest_ev.find("ROMPIDA") != -1 else "click")
			if q_completed or not evs.is_empty():
				_refresh_all()
				if _present_next_modal_if_needed():
					pass
				elif state.era_transition_ready or state.victory_completed:
					_clock_paused = true
					_sync_clock_ui_and_map()
					if state.victory_completed and typeof(state.ending_record) == TYPE_DICTIONARY:
						_shown_victory_campaign_id = state.campaign_id
						_present_ending_with_legacy(state.ending_record as Dictionary)
					elif typeof(state.last_turn_report) == TYPE_DICTIONARY:
						_turn_report_modal.show_report(state.last_turn_report as Dictionary, state)


func _on_pause_toggled() -> void:
	_clock_paused = not _clock_paused
	_week_accum_sec = 0.0
	_wake_map_viewport(1.6)
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	_sync_clock_ui_and_map()


func _on_time_speed_toggled() -> void:
	_active_speed_mode = WeeklyClockSystemScript.cycle_active_speed(_active_speed_mode)
	_week_accum_sec = 0.0
	_wake_map_viewport(1.2)
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	_sync_clock_ui_and_map()


func _sync_clock_ui_and_map() -> void:
	if _top_hud != null and state != null:
		_bottom_nav.set_time_state(_clock_paused, _active_speed_mode, state.current_week, state.era)
	if _world_map != null:
		var eff: int = _get_effective_speed()
		var anim_sc: float = 1.0 if eff == 0 else WeeklyClockSystemScript.get_map_animation_scale(eff)
		_world_map.call("set_animation_speed_scale", anim_sc)


func _on_map_drag_started() -> void:
	if active_tab == "map" and _map_tab != null and not _map_tab.is_collapsed:
		_map_tab.set_collapsed(true)


func _on_oil_shortcut_pressed() -> void:
	_on_tab_selected("country")
	if _country_tab != null:
		_country_tab.call("focus_oil_supply")


func _open_advisor_help(screen_id: String) -> void:
	if _advisor_overlay != null:
		var era_id: int = 3 if screen_id.begins_with("free_") else (state.era if state != null else 1)
		_advisor_overlay.call("set_era_style", era_id)
		_advisor_overlay.call("open_help_for_screen", screen_id, settings, _audio_mgr)


func _open_free_mode_advisor_help(screen_id: String) -> void:
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", 3)
		_advisor_overlay.call("open_help_for_screen", screen_id, settings, _audio_mgr)


func _on_free_mode_tab_changed(tab_id: String) -> void:
	if _advisor_overlay != null and _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible:
		_advisor_overlay.call("set_era_style", 3)
		_advisor_overlay.call("try_show_for_screen", "free_" + tab_id, settings, _audio_mgr)


func _open_complete_glossary(screen_id: String = "map") -> void:
	if screen_id.begins_with("free_") and _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible:
		_free_mode_shell.call("open_commander_glossary", screen_id)
		return
	if _help_sheet == null:
		return
	var items: Array = [
		{"title": "Mapa", "body": "Toque em um país para negociar, espionar ou invadir. Na guerra, escolha quantas divisões mandar e lance a ofensiva. Vencendo, você decide como administrar o território."},
		{"title": "País", "body": "Divida o dinheiro entre defesa, indústria, saúde e ciência. Aqui também ficam os recursos, o mercado e os megaprojetos."},
		{"title": "Gabinete", "body": "Cada ministro dá um bônus e pode perder a lealdade. Verba abaixo de 15% deixa o ministro insatisfeito."},
		{"title": "Oficina", "body": "Monte tanques, aviões, helicópteros e navios. Os engenheiros dizem o que está sobrando e o que falta. Peças novas custam P&D, os pontos de pesquisa que a ciência rende a cada turno."},
		{"title": "Contador de forças", "body": "Fica na direita do mapa. Toque para ver suas tropas, recrutar e investir em inteligência. Recrutar uma divisão custa $ 20M."},
		{"title": "Dinheiro", "body": "Os valores aparecem em $ mil, em $ M, que são milhões, e em $ B, que são bilhões."},
		{"title": "Minério, petróleo e alimentos", "body": "O minério alimenta as fábricas. O petróleo move tanques, aviões e navios: sem ele, suas tropas perdem 35% da força. Os alimentos sustentam a população."},
		{"title": "Quando faltar petróleo", "body": "Em País, abra Recursos e mercado. Invista na indústria do petróleo para produzir mais todo turno ou compre no mercado. Um acordo secreto com um país produtor também ajuda."},
		{"title": "Espionagem e acordo secreto", "body": "Espionar custa $ 16M e rende pesquisa, mas piora a relação. O acordo secreto custa $ 14M e traz recursos sem exigir aliança. A espionagem abre na Guerra Fria."},
		{"title": "Corrida de armas e defesa digital", "body": "A corrida de armas mede o risco nuclear na Guerra Fria. A defesa digital protege seu país na terceira era: abaixo de 40, o combate perde 10%."},
		{"title": "Crises", "body": "O jogo avisa 2 turnos antes de cada crise grave. Use esse tempo."}
	]
	_help_sheet.call("open", "Como jogar", items)


func _on_help_requested(_title_text: String, _items: Array) -> void:
	_open_advisor_help(active_tab)


func _open_settings_modal() -> void:
	if _settings_modal != null:
		var in_active_campaign: bool = (
			(_game_shell != null and _game_shell.visible and state != null)
			or (_free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible)
		)
		_settings_modal.call("open_modal", settings, _audio_mgr, "user://settings.json", SaveManagerScript.DEFAULT_SAVE_PATH, in_active_campaign)


func _on_save_and_exit_to_menu_from_settings() -> void:
	_save_all_active_state()
	_clock_paused = true
	_sync_clock_ui_and_map()
	_show_title_screen()


func _open_about_licenses_modal() -> void:
	if _about_licenses_modal != null:
		var era_id: int = 3 if (_free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible) else (state.era if state != null else 1)
		_about_licenses_modal.call("open_modal", _audio_mgr, era_id)


func _build_confirm_nav_modal() -> void:
	_confirm_nav_modal = ConfirmSheetScript.new({"card": "ConfirmNavCard", "title": "ConfirmNavTitle", "body": "ConfirmNavBody", "accept": "ConfirmNavAcceptBtn", "cancel": "ConfirmNavCancelBtn"})
	_confirm_nav_modal.name = "ConfirmNavModal"
	_confirm_layer.add_child(_confirm_nav_modal)


func _open_confirm_nav_modal(mode: String) -> void:
	if _confirm_nav_modal == null:
		return
	_confirm_nav_mode = mode
	var era_id: int = 3 if mode == "return_to_menu_free" else (state.era if state != null else 1)
	if mode == "quit_app":
		_confirm_nav_modal.call("open", era_id, _audio_mgr, "Sair do jogo?", "Suas partidas já estão salvas neste aparelho.", "Sair", "Ficar", _on_confirm_nav_accepted)
	else:
		_confirm_nav_modal.call("open", era_id, _audio_mgr, "Voltar ao menu?", "A partida é salva antes de sair.", "Salvar e sair", "Continuar jogando", _on_confirm_nav_accepted)


func _close_confirm_nav_modal() -> void:
	if _confirm_nav_modal != null:
		_confirm_nav_modal.visible = false
	_confirm_nav_mode = ""


func _on_confirm_nav_accepted() -> void:
	var mode: String = _confirm_nav_mode
	_close_confirm_nav_modal()
	_save_all_active_state()
	if mode == "quit_app":
		if DisplayServer.get_name() != "headless" and get_tree() != null:
			get_tree().quit()
	elif mode == "return_to_menu_free" or mode == "return_to_menu_story":
		_clock_paused = true
		_sync_clock_ui_and_map()
		_show_title_screen()


func _apply_all_settings() -> void:
	if settings == null:
		return
	if _audio_mgr != null:
		_audio_mgr.apply_settings(settings)

	_applied_graphics_quality = str(settings.graphics_quality)
	var specs: Dictionary = _perf_mgr.call("configure_from_setting", settings.graphics_quality) as Dictionary
	_apply_performance_specs(specs)


func _apply_performance_specs(specs: Dictionary) -> void:
	_last_perf_specs = specs.duplicate(true)
	var sc: float = float(specs.get("scale", 1.0))
	var msaa: int = int(specs.get("msaa", 0))
	var glass_q: int = int(specs.get("glass_quality", 1))
	var glass_blur: float = float(specs.get("glass_blur_radius", 1.6))
	var zero_copy: bool = bool(specs.get("glass_zero_copy", false))
	var sec_shadows: bool = bool(specs.get("secondary_shadows", true))
	var grain_on: bool = bool(specs.get("grain_enabled", true))
	var mini_shrink: int = int(specs.get("mini_stretch_shrink", 1))
	var mini_fps: int = int(specs.get("mini_fps_cap", 60))
	var hangar_segs: int = int(specs.get("hangar_segments", 32))
	var map_fx_q: int = int(specs.get("map_fx_quality", 1))
	var h_shadow: bool = bool(specs.get("hangar_key_shadow", false))
	var h_ssao: bool = bool(specs.get("hangar_ssao", false))
	var h_glow: bool = bool(specs.get("hangar_glow", false))
	var h_water_pbr: bool = bool(specs.get("hangar_water_pbr", true))
	var max_fps: int = int(specs.get("max_fps", 60))
	var disable_tweens: bool = bool(specs.get("disable_ui_tweens", false))
	var disable_pan: bool = bool(specs.get("disable_title_pan", false))
	_perf_skip_shader_warmup = bool(specs.get("skip_shader_warmup", false))

	_perf_zero_copy_glass = zero_copy
	_perf_low_proc_idle = bool(specs.get("low_processor_idle", false))

	UIFxScript.set_animations_enabled(not disable_tweens)
	if _title_screen != null and _title_screen.has_method("set_low_power_mode"):
		_title_screen.call("set_low_power_mode", disable_pan)
	HollowayThemeScript.set_liquid_glass_quality(glass_q, glass_blur, zero_copy)
	HollowayThemeScript.set_grain_enabled(grain_on, get_tree())

	if _world_map != null:
		_world_map.call("apply_performance_specs", sc, msaa, sec_shadows, mini_shrink, mini_fps, map_fx_q)
		if _world_map.has_method("apply_pacote_b_specs"):
			_world_map.call("apply_pacote_b_specs", specs)
	if _workshop_tab != null:
		_workshop_tab.call("apply_graphics_specs", sc, msaa, hangar_segs, h_shadow, h_ssao, h_glow, h_water_pbr)
		if _workshop_tab.has_method("apply_pacote_b_specs"):
			_workshop_tab.call("apply_pacote_b_specs", specs)
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.has_method("apply_performance_specs"):
		_free_mode_shell.call("apply_performance_specs", sc, msaa, hangar_segs, mini_shrink, map_fx_q, h_shadow, h_ssao, h_glow, h_water_pbr)
		if _free_mode_shell.has_method("apply_pacote_b_specs"):
			_free_mode_shell.call("apply_pacote_b_specs", specs)

	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = max_fps
	PerformanceManagerScript.apply_shadow_quality(str(specs.get("tier", "")))
	var lod_thresh: float = float(specs.get("mesh_lod_threshold", 1.5))
	var root_vp: Viewport = get_viewport()
	if root_vp != null:
		root_vp.scaling_3d_scale = sc
		root_vp.msaa_3d = msaa as Viewport.MSAA
		root_vp.mesh_lod_threshold = lod_thresh
	if _subviewport != null:
		_subviewport.scaling_3d_scale = sc
		_subviewport.msaa_3d = msaa as Viewport.MSAA
		_subviewport.mesh_lod_threshold = lod_thresh


func _apply_dynamic_3d_scale(dyn_sc: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root_vp: Viewport = get_viewport()
	if root_vp != null:
		root_vp.scaling_3d_scale = dyn_sc
	if _subviewport != null:
		_subviewport.scaling_3d_scale = dyn_sc
	if _world_map != null and _world_map.has_method("set_dynamic_3d_scale"):
		_world_map.call("set_dynamic_3d_scale", dyn_sc)
	if _workshop_tab != null and _workshop_tab.has_method("set_dynamic_3d_scale"):
		_workshop_tab.call("set_dynamic_3d_scale", dyn_sc)
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.has_method("set_dynamic_3d_scale"):
		_free_mode_shell.call("set_dynamic_3d_scale", dyn_sc)


func _on_advisor_tips_reset() -> void:
	if _game_shell.visible:
		_advisor_overlay.call("set_era_style", state.era if state != null else 1)
		_advisor_overlay.call("try_show_for_screen", active_tab, settings, _audio_mgr)
	elif _free_mode_shell != null and is_instance_valid(_free_mode_shell) and _free_mode_shell.visible:
		_advisor_overlay.call("set_era_style", 3)
		_advisor_overlay.call("try_show_for_screen", "free_" + str(_free_mode_shell.get("active_tab")), settings, _audio_mgr)
	elif _candidacy_screen.visible:
		var c_era: int = 3 if not _pending_free_mode_country_id.is_empty() else 1
		_advisor_overlay.call("set_era_style", c_era)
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
	var fm_summary: Dictionary = FreeModeStateScript.peek_save_summary()
	var legacy_prof: Dictionary = LegacyProfileManagerScript.load_profile()
	if _title_screen != null:
		_title_screen.call("refresh_save_state", summary, _audio_mgr, fm_summary)
	if _nation_select != null:
		_nation_select.populate(catalog, bool(summary.get("exists", false)), _audio_mgr, legacy_prof)


func _open_legacy_hall_modal() -> void:
	if _legacy_hall_modal == null:
		return
	var prof: Dictionary = LegacyProfileManagerScript.load_profile()
	_legacy_hall_modal.call("open_modal", prof, _audio_mgr)


func _open_weekly_challenge_modal() -> void:
	if _weekly_challenge_modal == null:
		return
	var ch: Dictionary = WeeklyChallengeSystemScript.generate_challenge(catalog)
	var prof: Dictionary = LegacyProfileManagerScript.load_profile()
	var w_recs: Dictionary = prof.get("weekly_challenge_records", {}) as Dictionary
	_weekly_challenge_modal.call("open_modal", ch, w_recs, _audio_mgr)


func _on_start_weekly_challenge() -> void:
	if settings != null:
		settings.call("reset_for_new_career")
	var weekly_state: RefCounted = WeeklyChallengeSystemScript.create_challenge_game_state(catalog)
	SaveManagerScript.save_game(weekly_state)
	enter_campaign(weekly_state)
	if typeof(weekly_state.weekly_challenge_meta) == TYPE_DICTIONARY:
		var wm: Dictionary = weekly_state.weekly_challenge_meta as Dictionary
		_map_tab.show_feedback("DESAFIO SEMANAL %s: %s (%s)." % [
			str(wm.get("week_key", "")),
			str(wm.get("title", "")),
			str(wm.get("modifier_label", ""))
		])


func _present_ending_with_legacy(ending_rec: Dictionary) -> void:
	if state == null or _ending_modal == null or ending_rec.is_empty():
		return
	if _recorded_legacy_campaign_id != state.campaign_id:
		_recorded_legacy_campaign_id = state.campaign_id
		_last_legacy_result = LegacyProfileManagerScript.record_campaign_completion(state, catalog, ending_rec)
		if typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY:
			var wm: Dictionary = state.weekly_challenge_meta as Dictionary
			var wk_key: String = str(wm.get("week_key", WeeklyChallengeSystemScript.get_current_week_key()))
			var sh_code: String = str(ending_rec.get("weekly_share_code", WeeklyChallengeSystemScript.build_share_code(wk_key, state.player_country_id, float(ending_rec.get("final_score", 0.0)))))
			LegacyProfileManagerScript.record_weekly_challenge_result(wk_key, state.player_country_id, float(ending_rec.get("final_score", 0.0)), bool(ending_rec.get("is_victory", false)), sh_code)
	if str(ending_rec.get("id", "")) == NuclearEscalationSystemScript.ENDING_ID:
		if not _nuclear_sequence.visible:
			_nuclear_sequence.move_to_front()
			_nuclear_sequence.call("play", ending_rec, state.era, _audio_mgr)
		return
	_ending_modal.call("show_ending", ending_rec, state.era, _last_legacy_result)


func _on_viewport_resized() -> void:
	if _top_hud != null:
		_top_hud.apply_safe_area_inset()
	if _bottom_nav != null:
		_bottom_nav.call("apply_safe_area_inset")
	_layout_game_shell()


func _update_responsive_heights() -> void:
	_layout_game_shell()


func _ensure_free_mode_shell() -> Control:
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell):
		return _free_mode_shell
	_free_mode_shell = FreeModeShellScript.new()
	_free_mode_shell.name = "FreeModeShell"
	_free_mode_shell.visible = false
	_free_mode_shell.exit_to_title_requested.connect(_show_title_screen)
	_free_mode_shell.settings_requested.connect(_open_settings_modal)
	_free_mode_shell.advisor_help_requested.connect(_open_free_mode_advisor_help)
	_free_mode_shell.tab_changed.connect(_on_free_mode_tab_changed)
	_free_mode_shell.covered_check = func() -> bool:
		return _loading_busy or (_advisor_overlay != null and _advisor_overlay.visible) or (_settings_modal != null and _settings_modal.visible) or (_help_sheet != null and _help_sheet.visible)
	add_child(_free_mode_shell)
	if _free_mode_select != null and is_instance_valid(_free_mode_select):
		move_child(_free_mode_shell, _free_mode_select.get_index() + 1)
	if not _last_perf_specs.is_empty() and _free_mode_shell.has_method("apply_performance_specs"):
		_free_mode_shell.call(
			"apply_performance_specs",
			float(_last_perf_specs.get("scale", 1.0)),
			int(_last_perf_specs.get("msaa", 0)),
			int(_last_perf_specs.get("hangar_segments", 32)),
			int(_last_perf_specs.get("mini_stretch_shrink", 2)),
			int(_last_perf_specs.get("map_fx_quality", 1)),
			bool(_last_perf_specs.get("hangar_key_shadow", false)),
			bool(_last_perf_specs.get("hangar_ssao", false)),
			bool(_last_perf_specs.get("hangar_glow", false)),
			bool(_last_perf_specs.get("hangar_water_pbr", true))
		)
		if _free_mode_shell.has_method("apply_pacote_b_specs"):
			_free_mode_shell.call("apply_pacote_b_specs", _last_perf_specs)
	return _free_mode_shell


func _destroy_free_mode_shell() -> void:
	if _free_mode_shell != null and is_instance_valid(_free_mode_shell):
		_free_mode_shell.call("leave_free_mode")
		if _free_mode_shell.get_parent() != null:
			_free_mode_shell.get_parent().remove_child(_free_mode_shell)
		_free_mode_shell.queue_free()
	_free_mode_shell = null


func _show_title_screen() -> void:
	_pending_free_mode_country_id = ""
	_destroy_free_mode_shell()
	if _last_applied_theme_era != 1:
		theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)
		_last_applied_theme_era = 1
	_refresh_entry_screens()
	_title_screen.visible = true
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_game_shell.visible = false
	_update_viewport_gating()
	if _audio_mgr != null:
		_audio_mgr.end_match()
	_title_screen.call("sync_music")
	if _advisor_overlay != null:
		_advisor_overlay.call("_close_overlay")


func _show_nation_select() -> void:
	_pending_free_mode_country_id = ""
	if _last_applied_theme_era != 1:
		theme = HollowayThemeScript.build_theme(HollowayThemeScript.ACCENT_PRIMARY, 1)
		_last_applied_theme_era = 1
	_refresh_entry_screens()
	_audio_mgr.set_era_music(1)
	_title_screen.visible = false
	_nation_select.visible = true
	_candidacy_screen.visible = false
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_destroy_free_mode_shell()
	_game_shell.visible = false
	_update_viewport_gating()
	if _advisor_overlay != null:
		_advisor_overlay.call("_close_overlay")


func _show_free_mode_select() -> void:
	_pending_free_mode_country_id = ""
	if _last_applied_theme_era != 3:
		var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
		theme = HollowayThemeScript.build_theme(pal3["accent"] as Color, 3)
		_last_applied_theme_era = 3
	_audio_mgr.set_free_music()
	_title_screen.visible = false
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = false
	_destroy_free_mode_shell()
	_game_shell.visible = false
	_update_viewport_gating()
	if _free_mode_select != null:
		_free_mode_select.call("open_selector", _audio_mgr)
	if _advisor_overlay != null:
		_advisor_overlay.call("_close_overlay")


func _build_free_mode_catalog_bridge(selected_cid: String = "bra") -> RefCounted:
	var bridge: RefCounted = CatalogLoaderScript.new()
	bridge.countries = catalog.countries.duplicate(true)
	bridge.ministers = catalog.ministers.duplicate(true)
	bridge.tank_parts = catalog.tank_parts.duplicate(true)
	bridge.advanced_tank_parts = catalog.advanced_tank_parts.duplicate(true)
	bridge.aircraft_parts = catalog.aircraft_parts.duplicate(true)
	bridge.ship_parts = catalog.ship_parts.duplicate(true)
	bridge.helicopter_parts = catalog.helicopter_parts.duplicate(true)
	bridge.all_parts = catalog.all_parts.duplicate(true)
	bridge.crises = catalog.crises.duplicate(true)
	bridge.era_crises = catalog.era_crises.duplicate(true)
	bridge.all_crises = catalog.all_crises.duplicate(true)
	bridge.candidacy_debates = catalog.candidacy_debates.duplicate(true)
	bridge.alt_history_scenarios = catalog.alt_history_scenarios.duplicate(true)
	bridge.random_events = catalog.random_events.duplicate(true)
	bridge.megaprojects = catalog.megaprojects.duplicate(true)
	bridge.storylets = catalog.storylets.duplicate(true)
	bridge.neutrality_flashpoints = catalog.neutrality_flashpoints.duplicate(true)
	bridge.countries_by_id = catalog.countries_by_id.duplicate(true)
	bridge.ministers_by_id = catalog.ministers_by_id.duplicate(true)
	bridge.parts_by_id = catalog.parts_by_id.duplicate(true)
	bridge.crises_by_id = catalog.crises_by_id.duplicate(true)
	bridge.alt_scenarios_by_id = catalog.alt_scenarios_by_id.duplicate(true)
	bridge.random_events_by_id = catalog.random_events_by_id.duplicate(true)
	bridge.megaprojects_by_id = catalog.megaprojects_by_id.duplicate(true)
	bridge.storylets_by_id = catalog.storylets_by_id.duplicate(true)
	bridge.flashpoints_by_id = catalog.flashpoints_by_id.duplicate(true)
	bridge.is_loaded = true

	var fm_list: Array = FreeModeStateScript.load_nations_catalog()
	var bra_fallback: Dictionary = catalog.get_country("bra")
	var chosen_name: String = "Nação"
	var chosen_region: String = "americas"
	var neighbor_name: String = "nações vizinhas"
	var rival_name: String = "potências rivais"
	for n_v: Variant in fm_list:
		var n: Dictionary = (n_v as Dictionary).duplicate(true)
		var cid: String = str(n.get("id", ""))
		if cid.is_empty():
			continue
		if cid == selected_cid:
			chosen_name = str(n.get("name", cid.to_upper()))
			chosen_region = str(n.get("region", "americas"))
		if not n.has("default_cabinet"):
			n["default_cabinet"] = (bra_fallback.get("default_cabinet", {}) as Dictionary).duplicate(true)
		if not n.has("alignment"):
			n["alignment"] = "neutral"
		if not n.has("era_profiles"):
			n["era_profiles"] = {}
		bridge.countries_by_id[cid] = n

	for n_v2: Variant in fm_list:
		var n2: Dictionary = n_v2 as Dictionary
		var cid2: String = str(n2.get("id", ""))
		if cid2 == selected_cid:
			continue
		if neighbor_name == "nações vizinhas" and str(n2.get("region", "")) == chosen_region:
			neighbor_name = str(n2.get("name", "nações vizinhas"))
		elif rival_name == "potências rivais" and str(n2.get("region", "")) != chosen_region:
			rival_name = str(n2.get("name", "potências rivais"))

	# Carrega os 10 debates contemporâneos (2026+) e resolve todas as variáveis sem deixar chaves cruas!
	if FileAccess.file_exists("res://data/free_mode_debates.json"):
		var f: FileAccess = FileAccess.open("res://data/free_mode_debates.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				var raw_debs: Array = (parsed as Dictionary).get("debates", []) as Array
				if not raw_debs.is_empty():
					var vars: Dictionary = {
						"{country}": chosen_name,
						"{neighbor}": neighbor_name,
						"{rival}": rival_name
					}
					bridge.candidacy_debates = _resolve_placeholders_recursive(raw_debs, vars) as Array
	return bridge


static func _resolve_placeholders_recursive(val: Variant, vars: Dictionary) -> Variant:
	if typeof(val) == TYPE_STRING:
		var s: String = str(val)
		for k: Variant in vars.keys():
			s = s.replace(str(k), str(vars[k]))
		return s
	if typeof(val) == TYPE_DICTIONARY:
		var out_d: Dictionary = {}
		var d: Dictionary = val as Dictionary
		for dk: Variant in d.keys():
			out_d[dk] = _resolve_placeholders_recursive(d[dk], vars)
		return out_d
	if typeof(val) == TYPE_ARRAY:
		var out_a: Array = []
		for item: Variant in (val as Array):
			out_a.append(_resolve_placeholders_recursive(item, vars))
		return out_a
	return val


func _on_start_free_mode(country_id: String, with_prologue: bool) -> void:
	if with_prologue:
		_pending_free_mode_country_id = country_id
		_free_mode_catalog_bridge = _build_free_mode_catalog_bridge(country_id)
		_title_screen.visible = false
		_nation_select.visible = false
		if _free_mode_select != null:
			_free_mode_select.visible = false
		_destroy_free_mode_shell()
		_game_shell.visible = false
		_update_viewport_gating()
		_candidacy_screen.visible = true
		_candidacy_screen.call("start_for_country", country_id, _free_mode_catalog_bridge, _audio_mgr, -1, "medium", "historical", 0, "", true)
		if _advisor_overlay != null:
			_advisor_overlay.call("set_era_style", 3)
			_advisor_overlay.call("try_show_for_screen", "free_candidacy", settings, _audio_mgr)
		return

	var dyn_seed: int = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 2026
	var fm_state: RefCounted = FreeModeStateScript.create_new(country_id, dyn_seed)
	if fm_state != null and fm_state.has_method("ensure_valid_cabinet"):
		fm_state.call("ensure_valid_cabinet")
	FreeModeStateScript.save_game(fm_state)
	_enter_free_mode(fm_state)


func _on_continue_free_mode() -> void:
	var loaded: Dictionary = FreeModeStateScript.load_game()
	if bool(loaded.get("ok", false)) and loaded.get("state", null) != null:
		_enter_free_mode(loaded["state"] as RefCounted)


func _enter_free_mode(fm_state: RefCounted) -> void:
	if _perf_mgr != null:
		_perf_mgr.call("begin_loading_grace")
	_pending_free_mode_country_id = ""
	if fm_state != null and fm_state.has_method("ensure_valid_cabinet"):
		if bool(fm_state.call("ensure_valid_cabinet")):
			FreeModeStateScript.save_game(fm_state)
	if _last_applied_theme_era != 3:
		var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
		theme = HollowayThemeScript.build_theme(pal3["accent"] as Color, 3)
		_last_applied_theme_era = 3
	_title_screen.visible = false
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_game_shell.visible = false
	_update_viewport_gating()
	if _audio_mgr != null:
		_audio_mgr.start_match(3, true)
	var fm_shell: Control = _ensure_free_mode_shell()
	if fm_shell != null:
		if _free_mode_catalog_bridge == null:
			_free_mode_catalog_bridge = _build_free_mode_catalog_bridge()
		fm_shell.call("enter_free_mode", fm_state, _audio_mgr, _free_mode_catalog_bridge)
	_update_viewport_gating()
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", 3)
		_advisor_overlay.call("try_show_for_screen", "free_map", settings, _audio_mgr)


func _on_candidacy_back_requested() -> void:
	if not _pending_free_mode_country_id.is_empty():
		_show_free_mode_select()
	else:
		_show_nation_select()


func _on_open_candidacy_prologue(country_id: String) -> void:
	_pending_free_mode_country_id = ""
	if settings != null:
		settings.call("reset_for_new_career")
	var diff_mode: String = str(_nation_select.call("get_selected_difficulty")) if _nation_select != null else "medium"
	var time_mode: String = str(_nation_select.call("get_selected_timeline")) if _nation_select != null else "historical"
	var mastery_lvl: int = int(_nation_select.call("get_selected_mastery")) if _nation_select != null else 0
	var dossier_id: String = str(_nation_select.call("get_selected_legacy_dossier")) if _nation_select != null else ""
	_title_screen.visible = false
	_nation_select.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_destroy_free_mode_shell()
	_game_shell.visible = false
	_update_viewport_gating()
	_candidacy_screen.visible = true
	_candidacy_screen.call("start_for_country", country_id, catalog, _audio_mgr, -1, diff_mode, time_mode, mastery_lvl, dossier_id, false)
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", 1)
		_advisor_overlay.call("try_show_for_screen", "candidacy", settings, _audio_mgr)


func _save_state_safely() -> void:
	if state != null:
		SaveManagerScript.save_game(state)


func _on_candidacy_finished(final_state: RefCounted) -> void:
	# Pós-eleição: abre a Formação Estratégica do Gabinete (4 pastas) antes de entrar no Mapa!
	_title_screen.visible = false
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_game_shell.visible = false
	_update_viewport_gating()
	var is_fm: bool = (not _pending_free_mode_country_id.is_empty())
	var active_cat: RefCounted = _free_mode_catalog_bridge if (is_fm and _free_mode_catalog_bridge != null) else catalog
	if is_fm and final_state != null:
		final_state.era = 3
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = true
		_cabinet_formation_screen.call("start_for_state", final_state, active_cat, _audio_mgr, is_fm)
	else:
		_on_cabinet_formation_confirmed(final_state)


func _on_cabinet_formation_confirmed(final_state: RefCounted) -> void:
	if not _pending_free_mode_country_id.is_empty():
		var fm_cid: String = _pending_free_mode_country_id
		var dyn_seed: int = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 2026
		var chosen_cab: Dictionary = (final_state.cabinet as Dictionary).duplicate(true) if final_state != null else {}
		var fm_state: RefCounted = FreeModeStateScript.create_new(fm_cid, dyn_seed, "medium", chosen_cab)
		if final_state != null:
			fm_state.budget = (final_state.budget as Dictionary).duplicate(true)
			var pn: Dictionary = fm_state.nations.get(fm_cid, {}) as Dictionary
			if not pn.is_empty():
				var app_bonus: float = clampf((float(final_state.nation.get("approval", 60.0)) - 60.0) * 0.4, -8.0, 12.0)
				pn["legitimacy"] = clampf(float(pn.get("legitimacy", 70.0)) + app_bonus, 30.0, 95.0)
				fm_state.nations[fm_cid] = pn
		FreeModeStateScript.save_game(fm_state)
		_enter_free_mode(fm_state)
		return
	enter_campaign(final_state)
	call_deferred("_save_state_safely")


func enter_campaign(campaign_state: RefCounted) -> void:
	if _perf_mgr != null:
		_perf_mgr.call("begin_loading_grace")
	_pending_free_mode_country_id = ""
	state = campaign_state
	_clock_paused = true
	_active_speed_mode = 1
	_week_accum_sec = 0.0
	selected_country_id = state.player_country_id
	_title_screen.visible = false
	_nation_select.visible = false
	_candidacy_screen.visible = false
	if _cabinet_formation_screen != null:
		_cabinet_formation_screen.visible = false
	if _free_mode_select != null:
		_free_mode_select.visible = false
	_destroy_free_mode_shell()
	if _ending_modal != null:
		_ending_modal.visible = false
	_game_shell.visible = true
	if _audio_mgr != null:
		_audio_mgr.start_match(state.era)
	# Populate labels once (also calls refresh_state once) — avoid redundant double refresh_state & double layout!
	_world_map.populate_countries(catalog, state)
	_world_map.focus_country(catalog, selected_country_id, true)
	_mark_all_tabs_dirty()
	_world_map_dirty = false
	active_tab = "map"
	_bottom_nav.set_active_tab("map")
	_viewport_container.visible = true
	_map_overlay_vbox.visible = true
	_cabinet_tab.visible = false
	_country_tab.visible = false
	_workshop_tab.visible = false
	_update_viewport_gating()
	_sync_clock_ui_and_map()
	_top_hud.refresh(state, catalog)
	_bottom_nav.set_turn_button_state(state.era_transition_ready, state.get_unresolved_crises().size(), state.era, state.victory_completed, state.phase_index, state.pending_midterm_election)
	_refresh_oil_alert()
	_refresh_tab_if_dirty("map")
	_layout_game_shell()
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", state.era)
		_advisor_overlay.call("try_show_for_screen", "map", settings, _audio_mgr)
	if state.total_turns_elapsed == 0 and state.timeline_mode == "divergent" and not state.alt_history_bulletins.is_empty() and not state.alt_bulletin_acknowledged and _shown_bulletin_campaign_id != state.campaign_id:
		_shown_bulletin_campaign_id = state.campaign_id
		state.alt_bulletin_acknowledged = true
		_crisis_modal.call("show_alt_history_bulletins", state.alt_history_bulletins, state.era)


func _on_start_new_campaign_direct(country_id: String) -> void:
	if settings != null:
		settings.call("reset_for_new_career")
	var diff_mode: String = str(_nation_select.call("get_selected_difficulty")) if _nation_select != null else "medium"
	var time_mode: String = str(_nation_select.call("get_selected_timeline")) if _nation_select != null else "historical"
	var mastery_lvl: int = int(_nation_select.call("get_selected_mastery")) if _nation_select != null else 0
	var dossier_id: String = str(_nation_select.call("get_selected_legacy_dossier")) if _nation_select != null else ""
	var dyn_seed: int = 193801
	if time_mode == "divergent":
		dyn_seed = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 1001
	var new_state: RefCounted = GameStateScript.create_new(country_id, catalog, dyn_seed, diff_mode, time_mode, [], mastery_lvl)
	if not dossier_id.is_empty():
		LegacyProfileManagerScript.apply_legacy_directive(new_state, dossier_id)
	SaveManagerScript.save_game(new_state)
	enter_campaign(new_state)


func _on_continue_save() -> void:
	var loaded: Dictionary = SaveManagerScript.load_game()
	if bool(loaded.get("ok", false)) and loaded.get("state", null) != null:
		enter_campaign(loaded["state"] as RefCounted)
		if bool(loaded.get("recovered_from_backup", false)):
			_map_tab.show_feedback("Campanha restaurada com segurança a partir do backup íntegro (.bak).")
		if _recap_modal != null and state != null and not state.game_over and not state.victory_completed:
			var recap_data: Dictionary = RecapGeneratorScript.build_recap(state, catalog)
			_recap_modal.call("show_recap", recap_data, state.era)


func _on_map_gui_input(event: InputEvent) -> void:
	if _world_map != null and active_tab == "map":
		_wake_map_viewport(1.6)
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
	_map_tab.set_collapsed(false)
	_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)


func _on_country_selected(country_id: String) -> void:
	selected_country_id = country_id
	if _audio_mgr != null:
		_audio_mgr.play_sfx("click")
	if _world_map != null:
		_world_map.call("reset_camera_input")
	_world_map.refresh_state(catalog, state)
	_map_tab.set_sheet_expanded(false)
	_map_tab.set_collapsed(false)
	_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)


func _mark_all_tabs_dirty() -> void:
	_dirty_tabs["map"] = true
	_dirty_tabs["cabinet"] = true
	_dirty_tabs["country"] = true
	_dirty_tabs["workshop"] = true
	_world_map_dirty = true


func _refresh_tab_if_dirty(tab_id: String) -> void:
	if state == null or not bool(_dirty_tabs.get(tab_id, true)):
		return
	_dirty_tabs[tab_id] = false
	match tab_id:
		"map":
			if _world_map_dirty:
				_world_map.refresh_state(catalog, state)
				_world_map_dirty = false
			_map_tab.refresh(state, catalog, selected_country_id, _audio_mgr)
		"cabinet":
			_cabinet_tab.refresh(state, catalog, _audio_mgr)
		"country":
			_country_tab.refresh(state, catalog, _audio_mgr)
		"workshop":
			_workshop_tab.refresh(state, catalog, _audio_mgr)


func _on_tab_selected(tab_id: String) -> void:
	var t0_ms: int = Time.get_ticks_msec()
	var changed: bool = (active_tab != tab_id)
	if tab_id == "map" and not changed and state != null and _game_shell.visible:
		_on_recenter_map()
		return
	if tab_id == "country" and not str(_country_tab.get("page")).is_empty():
		_country_tab.call("open_page", "")
	elif tab_id == "cabinet" and not str(_cabinet_tab.get("page")).is_empty():
		_cabinet_tab.call("open_ministry", "")
	elif tab_id == "workshop" and not str(_workshop_tab.get("page")).is_empty():
		_workshop_tab.call("open_page", "")
	if _force_inspector_drawer != null:
		_force_inspector_drawer.call("close_drawer")
	active_tab = tab_id
	if _world_map != null:
		_world_map.call("reset_camera_input")
	_bottom_nav.set_active_tab(tab_id)
	_viewport_container.visible = true
	_map_overlay_vbox.visible = (tab_id == "map")
	_cabinet_tab.visible = (tab_id == "cabinet")
	_country_tab.visible = (tab_id == "country")
	_workshop_tab.visible = (tab_id == "workshop")

	_update_viewport_gating()
	_refresh_tab_if_dirty(tab_id)

	if changed:
		if tab_id == "cabinet":
			UIFxScript.animate_tab_enter(_cabinet_tab)
		elif tab_id == "country":
			UIFxScript.animate_tab_enter(_country_tab)
		elif tab_id == "workshop":
			UIFxScript.animate_tab_enter(_workshop_tab)
		elif tab_id == "map":
			UIFxScript.animate_tab_enter(_map_overlay_vbox)

	_layout_game_shell()

	if _perf_mgr != null and DisplayServer.get_name() != "headless":
		var elapsed_ms: float = float(Time.get_ticks_msec() - t0_ms)
		var step_specs: Dictionary = _perf_mgr.call("record_transition_duration_ms", elapsed_ms) as Dictionary
		if not step_specs.is_empty():
			_apply_performance_specs(step_specs)

	if _game_shell.visible and _advisor_overlay != null:
		var era_id: int = state.era if state != null else 1
		_advisor_overlay.call("set_era_style", era_id)
		_advisor_overlay.call("try_show_for_screen", tab_id, settings, _audio_mgr)


func _refresh_all() -> void:
	if state == null:
		return
	_wake_map_viewport(1.6)
	if _last_applied_theme_era != state.era:
		var era_pal: Dictionary = HollowayThemeScript.get_era_palette(state.era)
		theme = HollowayThemeScript.build_theme(era_pal["accent"] as Color, state.era)
		_last_applied_theme_era = state.era
	if _audio_mgr != null:
		_audio_mgr.set_era_music(state.era)
	if _advisor_overlay != null:
		_advisor_overlay.call("set_era_style", state.era)
	_top_hud.refresh(state, catalog)
	_bottom_nav.set_time_state(_clock_paused, _active_speed_mode, state.current_week, state.era)
	_bottom_nav.set_turn_button_state(state.era_transition_ready, state.get_unresolved_crises().size(), state.era, state.victory_completed, state.phase_index, state.pending_midterm_election)
	_refresh_oil_alert()
	_refresh_force_sidebar()

	# Dirty-Flag Lazy UI: rebuild ONLY the active tab immediately; mark hidden tabs dirty!
	_mark_all_tabs_dirty()
	_refresh_tab_if_dirty(active_tab)
	_layout_game_shell()


func _refresh_oil_alert() -> void:
	var oil: float = float((state.nation.get("stockpile", {}) as Dictionary).get("oil", 0.0))
	_oil_alert_btn.visible = oil < 10.0
	if oil < 10.0:
		_oil_alert_btn.text = "Petróleo acabando: restam %.0f" % oil


func _present_next_modal_if_needed() -> bool:
	if state == null:
		return false
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_present_ending_with_legacy(state.ending_record as Dictionary)
		return true
	var pending_crises: Array = state.get_unresolved_crises()
	if not pending_crises.is_empty():
		var first_ac: Dictionary = pending_crises[0] as Dictionary
		var crisis_def: Dictionary = catalog.get_crisis(str(first_ac.get("crisis_id", "")))
		_crisis_modal.show_crisis(crisis_def, 1, pending_crises.size(), state.era, CrisisDirectorScript.read_metric(state, str((crisis_def.get("trigger", {}) as Dictionary).get("metric", ""))))
		return true
	if typeof(state.active_flashpoint) == TYPE_DICTIONARY:
		var fp_mod: Dictionary = state.active_flashpoint as Dictionary
		if str(fp_mod.get("phase", "")) == "awaiting_decision":
			_crisis_modal.call("show_flashpoint", fp_mod, state.era)
			return true
	if typeof(state.pending_clarification_dispatch) == TYPE_DICTIONARY:
		_crisis_modal.call("show_clarification_dispatch", state.pending_clarification_dispatch as Dictionary, state.era)
		return true
	if typeof(state.pending_inbound_dilemma) == TYPE_DICTIONARY:
		_crisis_modal.call("show_inbound_dilemma", state.pending_inbound_dilemma as Dictionary, state.era)
		return true
	if typeof(state.pending_storylet) == TYPE_DICTIONARY:
		_crisis_modal.call("show_storylet", state.pending_storylet as Dictionary, state.era)
		return true
	if typeof(state.pending_occupation_choice) == TYPE_DICTIONARY:
		_crisis_modal.call("show_occupation_choice", state.pending_occupation_choice as Dictionary, catalog, state.era)
		return true
	if typeof(state.pending_random_event) == TYPE_DICTIONARY:
		_crisis_modal.call("show_random_event", state.pending_random_event as Dictionary, state.era)
		return true
	if typeof(state.last_diplomatic_outcome) == TYPE_DICTIONARY:
		var dip_out: Dictionary = state.last_diplomatic_outcome as Dictionary
		var dip_oid: String = str(dip_out.get("outcome_id", str(dip_out.get("message", ""))))
		if not dip_oid.is_empty() and dip_oid != _shown_diplomatic_outcome_id:
			_present_diplomatic_outcome_popup(dip_out)
			return true
	if state.pending_midterm_election:
		_open_midterm_election_screen()
		return true
	if state.victory_completed and typeof(state.ending_record) == TYPE_DICTIONARY and _shown_victory_campaign_id != state.campaign_id:
		_shown_victory_campaign_id = state.campaign_id
		_present_ending_with_legacy(state.ending_record as Dictionary)
		return true
	return false


func _on_next_turn_pressed() -> void:
	if state == null:
		return
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_present_ending_with_legacy(state.ending_record as Dictionary)
		return
	if typeof(state.active_flashpoint) == TYPE_DICTIONARY and str((state.active_flashpoint as Dictionary).get("phase", "")) == "animating_on_map":
		NeutralityFlashpointsScript.complete_flashpoint_animation_immediately(state)
	if _present_next_modal_if_needed():
		return

	if state.victory_completed:
		if typeof(state.ending_record) == TYPE_DICTIONARY:
			_present_ending_with_legacy(state.ending_record as Dictionary)
		elif typeof(state.last_turn_report) == TYPE_DICTIONARY:
			_turn_report_modal.show_report(state.last_turn_report as Dictionary, state)
		return

	if state.era_transition_ready and state.phase_index < 5:
		if _audio_mgr != null:
			_audio_mgr.play_sfx("turn_advance")
		var tr_res: Dictionary = EraTransitionSystemScript.transition_to_next_phase(state, catalog, true)
		_refresh_all()
		if bool(tr_res.get("ok", false)) and typeof(tr_res.get("transition", null)) == TYPE_DICTIONARY:
			var tr_dict: Dictionary = tr_res["transition"] as Dictionary
			_turn_report_modal.show_era_transition(tr_dict, state.era)
			var to_ph: int = int(tr_dict.get("to_phase", 0))
			if _advisor_overlay != null and settings != null and (to_ph == 3 or to_ph == 5):
				var adv_key: String = "era2_workshop_unlock" if to_ph == 3 else "era3_workshop_unlock"
				_advisor_overlay.call("try_show_for_screen", adv_key, settings, _audio_mgr)
		return

	if _audio_mgr != null:
		_audio_mgr.play_sfx("turn_advance")
	var res: Dictionary = TurnEngineScript.advance_turn(state, catalog, true)
	if bool(res.get("ok", false)) and not state.game_over and not state.victory_completed and state.get_unresolved_crises().is_empty():
		RandomEventSystemScript.try_trigger_organic_event(state, catalog, false)
	_refresh_all()
	if state.game_over and typeof(state.ending_record) == TYPE_DICTIONARY:
		_present_ending_with_legacy(state.ending_record as Dictionary)
	elif state.victory_completed and typeof(state.ending_record) == TYPE_DICTIONARY:
		_shown_victory_campaign_id = state.campaign_id
		_present_ending_with_legacy(state.ending_record as Dictionary)
	elif bool(res.get("ok", false)) and typeof(res.get("report", null)) == TYPE_DICTIONARY:
		_turn_report_modal.show_report(res["report"] as Dictionary, state)


func _present_diplomatic_outcome_popup(outcome: Dictionary) -> void:
	if outcome.is_empty() or _crisis_modal == null or state == null:
		return
	var oid: String = str(outcome.get("outcome_id", str(outcome.get("message", ""))))
	if not oid.is_empty():
		_shown_diplomatic_outcome_id = oid
	_crisis_modal.call("show_diplomatic_outcome", outcome, state.era)


func _on_turn_report_closed() -> void:
	if state == null:
		return
	_present_next_modal_if_needed()


func _on_crisis_choice(crisis_id: String, choice_id: String) -> void:
	var res: Dictionary = CrisisDirectorScript.resolve_crisis(state, catalog, crisis_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_random_event_choice(event_id: String, choice_id: String) -> void:
	var res: Dictionary = RandomEventSystemScript.resolve_random_event(state, catalog, event_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_storylet_choice(storylet_id: String, choice_id: String) -> void:
	var res: Dictionary = StoryletEngineScript.resolve_storylet(state, catalog, storylet_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_flashpoint_choice(flashpoint_id: String, choice_id: String) -> void:
	var res: Dictionary = NeutralityFlashpointsScript.resolve_flashpoint(state, catalog, flashpoint_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_clarification_choice(dispatch_id: String, choice_id: String) -> void:
	var res: Dictionary = NeutralityFlashpointsScript.resolve_clarification_dispatch(state, catalog, dispatch_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_inbound_dilemma_choice(dilemma_id: String, choice_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.resolve_inbound_dilemma(state, catalog, dilemma_id, choice_id)
	SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_market_purchase(seller_id: String, resource_key: String) -> void:
	var res: Dictionary = MarketSystemScript.buy_resource_lot(state, catalog, seller_id, resource_key)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_oil_industry_upgrade() -> void:
	var res: Dictionary = EconomySystemScript.invest_national_oil_industry(state, catalog)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_occupation_doctrine_changed(country_id: String, doctrine: String) -> void:
	var res: Dictionary = DiplomacySystemScript.set_occupation_doctrine(state, catalog, country_id, doctrine)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()
	_present_next_modal_if_needed()


func _on_support_bloc(target_bloc: String) -> void:
	var res: Dictionary = BlocAIScript.support_or_align_bloc(state, target_bloc, catalog)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_neutrality() -> void:
	var res: Dictionary = BlocAIScript.reaffirm_neutrality(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_diplomacy(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.start_diplomatic_mission(state, catalog, country_id)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_cancel_diplomatic_mission() -> void:
	var res: Dictionary = DiplomacySystemScript.cancel_diplomatic_mission(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_secret_pact(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.propose_secret_pact(state, catalog, country_id)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_declare_war(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.declare_war_on_country(state, catalog, country_id)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_send_allied_reinforcements(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.send_allied_reinforcements(state, catalog, country_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_request_allied_defense(country_id: String) -> void:
	var res: Dictionary = DiplomacySystemScript.request_allied_defense_aid(state, catalog, country_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_espionage(country_id: String) -> void:
	var res: Dictionary = BlocAIScript.run_espionage_operation(state, country_id)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_mobilize() -> void:
	var res: Dictionary = BlocAIScript.mobilize_division(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_front_divisions_changed(front_id: String, delta: int) -> void:
	var res: Dictionary = BlocAIScript.adjust_front_divisions(state, front_id, delta)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_front_max_requested(front_id: String) -> void:
	var res: Dictionary = BlocAIScript.assign_max_divisions_to_front(state, front_id)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_front_offensive_requested(front_id: String) -> void:
	var res: Dictionary = BlocAIScript.launch_front_offensive(state, catalog, front_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_minister_appointed(ministry: String, minister_id: String) -> void:
	var res: Dictionary = CabinetSystemScript.appoint_minister(state, catalog, ministry, minister_id)
	_sound_result(res)
	_cabinet_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_budget_updated(defense: int, industry: int, health: int, science: int, spending_rate: float) -> void:
	TurnEngineScript.set_budget(state, defense, industry, health, science, spending_rate)
	_refresh_all()


func _on_part_unlock(part_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.unlock_part(state, catalog, part_id)
	_sound_result(res)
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
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_production_start(blueprint_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.start_production(state, blueprint_id)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_production_pause_toggled(order_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.toggle_pause_production(state, order_id)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_production_cancel(order_id: String) -> void:
	var res: Dictionary = WeaponDesignerScript.cancel_production_order(state, order_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_blueprint_archive_toggled(blueprint_id: String, archived: bool) -> void:
	var res: Dictionary = WeaponDesignerScript.archive_blueprint(state, blueprint_id, archived)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_units_retire(blueprint_id: String, quantity: int) -> void:
	var res: Dictionary = WeaponDesignerScript.retire_obsolete_units(state, blueprint_id, quantity)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_units_export(blueprint_id: String, quantity: int) -> void:
	var res: Dictionary = WeaponDesignerScript.export_obsolete_units(state, catalog, blueprint_id, quantity)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_auto_production_changed(blueprint_id: String, enabled: bool, cadence: String, quantity: int) -> void:
	var res: Dictionary = ProductionPlannerScript.set_auto_production_rule(state, blueprint_id, enabled, cadence, quantity)
	_sound_result(res)
	_workshop_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _on_auto_recruit_changed(enabled: bool, target_divisions: int) -> void:
	var res: Dictionary = ProductionPlannerScript.set_auto_recruit_config(state, enabled, target_divisions)
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_refresh_all()


func _open_midterm_election_screen() -> void:
	if state == null or _candidacy_screen == null:
		return
	_clock_paused = true
	_sync_clock_ui_and_map()
	_game_shell.visible = false
	_update_viewport_gating()
	_candidacy_screen.visible = true
	_candidacy_screen.call("start_midterm_for_state", state, catalog, _audio_mgr)


func _on_midterm_election_completed(session: Dictionary) -> void:
	if state == null:
		return
	var res: Dictionary = CandidacySystemScript.apply_midterm_election_to_state(state, session)
	SaveManagerScript.save_game(state)
	_candidacy_screen.visible = false
	_game_shell.visible = true
	_update_viewport_gating()
	_sound_result(res)
	_map_tab.show_feedback(str(res.get("message", "")))
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_megaproject_start(mp_id: String) -> void:
	if state == null:
		return
	var res: Dictionary = MegaprojectSystemScript.start_megaproject(state, catalog, mp_id)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_megaproject_pause_toggled() -> void:
	if state == null:
		return
	var res: Dictionary = MegaprojectSystemScript.toggle_pause_megaproject(state)
	if bool(res.get("ok", false)):
		SaveManagerScript.save_game(state)
	_sound_result(res)
	_country_tab.call("show_feedback", str(res.get("message", "")))
	_refresh_all()


func _on_continue_endgame_infinite() -> void:
	if state == null:
		return
	var res: Dictionary = EraTransitionSystemScript.enter_endgame_infinite(state, catalog, true)
	_ending_modal.visible = false
	_refresh_all()
	if bool(res.get("ok", false)) and typeof(res.get("transition", null)) == TYPE_DICTIONARY:
		_turn_report_modal.show_era_transition(res["transition"] as Dictionary, state.era)


func _on_export_empire_summary() -> void:
	if state == null:
		return
	var res: Dictionary = MegaprojectSystemScript.export_empire_summary_to_file(state, catalog)
	var msg: String = str(res.get("message", ""))
	if bool(res.get("ok", false)) and DisplayServer.get_name() != "headless":
		var txt: String = str(res.get("formatted_text", ""))
		if not txt.is_empty():
			DisplayServer.clipboard_set(txt)
			msg += " (Copiado para a área de transferência!)"
	if _ending_modal != null and _ending_modal.visible:
		_ending_modal.call("show_export_feedback", msg)
	if _country_tab != null:
		_country_tab.call("show_feedback", msg)
	_map_tab.show_feedback(msg)


## Ação recusada tem som próprio, no lugar do clique.
func _sound_result(res: Dictionary) -> void:
	if _audio_mgr != null and not bool(res.get("ok", true)):
		_audio_mgr.call("play_sfx", "denied")
