class_name NationSelectView
extends Control
## Seleção de Países Tela Cheia + Configuração de Dificuldade Global & Linha Histórica/Divergente.

signal nation_chosen(country_id: String)
signal quick_start_chosen(country_id: String)
signal continue_save_requested()
signal back_to_title_requested()
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"
const ICON_TREASURY: String = "res://assets/icons/treasury.svg"
const ICON_ECONOMY: String = "res://assets/icons/economy.svg"
const ICON_HEALTH: String = "res://assets/icons/health.svg"
const ICON_SCIENCE: String = "res://assets/icons/science.svg"
const ICON_ORE: String = "res://assets/icons/ore.svg"
const ICON_OIL: String = "res://assets/icons/oil.svg"
const ICON_FOOD: String = "res://assets/icons/food.svg"
const ICON_DEFENSE: String = "res://assets/icons/defense.svg"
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

var selected_difficulty_mode: String = "medium"
var selected_timeline_mode: String = "historical"
var selected_mastery_level: int = 0
var selected_legacy_dossier_id: String = ""

var _safe_margin: MarginContainer
var _setup_panel: PanelContainer
var _diff_buttons: Dictionary = {}
var _timeline_buttons: Dictionary = {}
var _mastery_box: VBoxContainer
var _mastery_lbl: Label
var _mastery_minus_btn: Button
var _mastery_plus_btn: Button
var _highest_mastery_unlocked: int = 0
var _dossier_box: HBoxContainer
var _dossier_cycle_btn: Button
var _unlocked_dossier_ids: Array[String] = []
var _setup_summary_lbl: Label
var _cards_box: VBoxContainer
var _continue_btn: Button
var _back_btn: Button
var _help_btn: Button
var _catalog_ref: RefCounted
var _audio_mgr: RefCounted
var _expanded_country_id: String = "bra"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)

	var bg: ColorRect = ColorRect.new()
	bg.color = pal["base"] as Color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 24)
	_safe_margin.add_theme_constant_override("margin_right", 24)
	_safe_margin.add_theme_constant_override("margin_top", 24)
	_safe_margin.add_theme_constant_override("margin_bottom", 20)
	add_child(_safe_margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 14)
	_safe_margin.add_child(root_vbox)

	# Clean Editorial Header
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	root_vbox.add_child(hdr_row)

	_back_btn = Button.new()
	_back_btn.name = "NationSelectBackButton"
	_back_btn.text = "←"
	_back_btn.custom_minimum_size = Vector2(100, 100)
	_back_btn.add_theme_font_size_override("font_size", 38)
	UIFxScript.style_tertiary(_back_btn, pal["text_primary"] as Color, 14, 12, 18)
	_back_btn.pressed.connect(func() -> void: back_to_title_requested.emit())
	UIFxScript.bind_button(_back_btn, null, "click", false)
	hdr_row.add_child(_back_btn)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 4)
	hdr_row.add_child(title_col)

	var title: Label = Label.new()
	title.text = "NOVA CARREIRA · 1938"
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	title_col.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "Defina dificuldade, linha histórica e escolha sua potência."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 25)
	subtitle.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	title_col.add_child(subtitle)

	_help_btn = Button.new()
	_help_btn.name = "NationSelectHelpButton"
	_help_btn.text = "?"
	_help_btn.custom_minimum_size = Vector2(100, 100)
	_help_btn.add_theme_font_size_override("font_size", 34)
	UIFxScript.style_tertiary(_help_btn, pal["accent"] as Color, 14, 12, 18)
	IconRegistryScript.apply_button_icon(_help_btn, "help", pal["accent"] as Color, true, 36)
	_help_btn.pressed.connect(_open_select_help)
	UIFxScript.bind_button(_help_btn, null, "click", false)
	hdr_row.add_child(_help_btn)

	_continue_btn = Button.new()
	_continue_btn.text = "RETOMAR CAMPANHA SALVA (AUTOSAVE)"
	_continue_btn.custom_minimum_size = Vector2(0, 114)
	_continue_btn.add_theme_font_size_override("font_size", 27)
	if disp_f != null:
		_continue_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_continue_btn, 1, pal["accent"] as Color)
	IconRegistryScript.apply_button_icon(_continue_btn, "play", pal["accent"] as Color)
	_continue_btn.visible = false
	_continue_btn.pressed.connect(func() -> void: continue_save_requested.emit())
	root_vbox.add_child(_continue_btn)

	# Campaign Setup Card: Global Difficulty (Easy/Medium/Hard) + Timeline (1938 Historical / Divergent)
	_setup_panel = PanelContainer.new()
	_setup_panel.name = "CampaignSetupPanel"
	_setup_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 18, Color(0, 0, 0, 0), 18))
	root_vbox.add_child(_setup_panel)

	var setup_vbox: VBoxContainer = VBoxContainer.new()
	setup_vbox.add_theme_constant_override("separation", 10)
	_setup_panel.add_child(setup_vbox)

	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	setup_vbox.add_child(diff_row)

	for d_meta_var: Variant in [
		{"id": "easy", "label": "FÁCIL · RECRUTA"},
		{"id": "medium", "label": "MÉDIO · ESTRATEGISTA"},
		{"id": "hard", "label": "DIFÍCIL · ALTO COMANDO"}
	]:
		var dm: Dictionary = d_meta_var as Dictionary
		var d_id: String = str(dm["id"])
		var d_btn: Button = Button.new()
		d_btn.name = "DifficultyBtn_%s" % d_id
		d_btn.text = str(dm["label"])
		d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_btn.custom_minimum_size = Vector2(0, 92)
		d_btn.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			d_btn.add_theme_font_override("font", disp_f)
		d_btn.pressed.connect(func() -> void:
			selected_difficulty_mode = d_id
			_refresh_setup_controls()
			_rebuild_accordion()
		)
		diff_row.add_child(d_btn)
		_diff_buttons[d_id] = d_btn

	var time_row: HBoxContainer = HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 8)
	setup_vbox.add_child(time_row)

	for t_meta_var: Variant in [
		{"id": "historical", "label": "1938 HISTÓRICO", "icon": "scroll"},
		{"id": "divergent", "label": "LINHA DIVERGENTE", "icon": "bolt"}
	]:
		var tm: Dictionary = t_meta_var as Dictionary
		var t_id: String = str(tm["id"])
		var t_btn: Button = Button.new()
		t_btn.name = "TimelineBtn_%s" % t_id
		t_btn.text = str(tm["label"])
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.custom_minimum_size = Vector2(0, 92)
		t_btn.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			t_btn.add_theme_font_override("font", disp_f)
		IconRegistryScript.apply_button_icon(t_btn, str(tm["icon"]), pal["text_secondary"] as Color)
		t_btn.pressed.connect(func() -> void:
			selected_timeline_mode = t_id
			_refresh_setup_controls()
		)
		time_row.add_child(t_btn)
		_timeline_buttons[t_id] = t_btn

	_setup_summary_lbl = Label.new()
	_setup_summary_lbl.name = "SetupSummaryLabel"
	_setup_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_setup_summary_lbl.add_theme_font_size_override("font_size", 23)
	_setup_summary_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	setup_vbox.add_child(_setup_summary_lbl)

	# Hidden Mastery Ladder ("Quarta Estrela Oculta" 1..10) — strictly hidden until first victory!
	_mastery_box = VBoxContainer.new()
	_mastery_box.name = "MasterySelectorBox"
	_mastery_box.visible = false
	_mastery_box.add_theme_constant_override("separation", 6)
	setup_vbox.add_child(_mastery_box)

	var m_row: HBoxContainer = HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 10)
	_mastery_box.add_child(m_row)

	var m_ic: TextureRect = IconRegistryScript.make_icon_rect("star", 26, pal["accent"] as Color)
	m_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m_row.add_child(m_ic)

	_mastery_lbl = Label.new()
	_mastery_lbl.name = "MasteryTierLabel"
	_mastery_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mastery_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mastery_lbl.add_theme_font_size_override("font_size", 23)
	_mastery_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		_mastery_lbl.add_theme_font_override("font", disp_f)
	m_row.add_child(_mastery_lbl)

	_mastery_minus_btn = Button.new()
	_mastery_minus_btn.name = "MasteryMinusBtn"
	_mastery_minus_btn.text = "-"
	_mastery_minus_btn.custom_minimum_size = Vector2(74, 68)
	_mastery_minus_btn.add_theme_font_size_override("font_size", 28)
	_mastery_minus_btn.pressed.connect(func() -> void:
		selected_mastery_level = clampi(selected_mastery_level - 1, 0, _highest_mastery_unlocked)
		_refresh_setup_controls()
	)
	m_row.add_child(_mastery_minus_btn)

	_mastery_plus_btn = Button.new()
	_mastery_plus_btn.name = "MasteryPlusBtn"
	_mastery_plus_btn.text = "+"
	_mastery_plus_btn.custom_minimum_size = Vector2(74, 68)
	_mastery_plus_btn.add_theme_font_size_override("font_size", 28)
	_mastery_plus_btn.pressed.connect(func() -> void:
		selected_mastery_level = clampi(selected_mastery_level + 1, 0, _highest_mastery_unlocked)
		_refresh_setup_controls()
	)
	m_row.add_child(_mastery_plus_btn)

	# Optional Declassified Legacy Directive selector (hidden until >= 1 dossier unlocked)
	_dossier_box = HBoxContainer.new()
	_dossier_box.name = "LegacyDossierBox"
	_dossier_box.visible = false
	_dossier_box.add_theme_constant_override("separation", 10)
	setup_vbox.add_child(_dossier_box)

	_dossier_cycle_btn = Button.new()
	_dossier_cycle_btn.name = "LegacyDossierCycleBtn"
	_dossier_cycle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_cycle_btn.custom_minimum_size = Vector2(0, 74)
	_dossier_cycle_btn.add_theme_font_size_override("font_size", 22)
	_dossier_cycle_btn.pressed.connect(_cycle_legacy_dossier)
	_dossier_box.add_child(_dossier_cycle_btn)

	root_vbox.add_child(TacticalDividerScript.new().setup("POTÊNCIAS E DOSSIÊS ESTRATÉGICOS", 1))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(scroll, 14)
	root_vbox.add_child(scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_cards_box)

	_refresh_setup_controls()
	_apply_safe_area()
	resized.connect(_apply_safe_area)


func get_selected_difficulty() -> String:
	return selected_difficulty_mode


func get_selected_timeline() -> String:
	return selected_timeline_mode


func get_selected_mastery() -> int:
	return clampi(selected_mastery_level, 0, _highest_mastery_unlocked)


func get_selected_legacy_dossier() -> String:
	return selected_legacy_dossier_id


func _cycle_legacy_dossier() -> void:
	if _unlocked_dossier_ids.is_empty():
		selected_legacy_dossier_id = ""
		return
	var opts: Array[String] = [""]
	for did: String in _unlocked_dossier_ids:
		opts.append(did)
	var idx: int = opts.find(selected_legacy_dossier_id)
	var next_idx: int = (idx + 1) % opts.size()
	selected_legacy_dossier_id = opts[next_idx]
	_refresh_setup_controls()


func _refresh_setup_controls() -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	for d_key: String in _diff_buttons.keys():
		var btn: Button = _diff_buttons[d_key] as Button
		if d_key == selected_difficulty_mode:
			var fill_col: Color = pal["accent"] as Color
			if d_key == "easy":
				fill_col = pal["ok"] as Color
			elif d_key == "hard":
				fill_col = pal["danger"] as Color
			UIFxScript.style_primary(btn, 1, fill_col, d_key != "hard", 14, 10, 14)
		else:
			UIFxScript.style_secondary(btn, 1, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 14, 10, 14)
		UIFxScript.bind_button(btn, _audio_mgr, "click")

	for t_key: String in _timeline_buttons.keys():
		var tbtn: Button = _timeline_buttons[t_key] as Button
		var t_icon: String = "bolt" if t_key == "divergent" else "scroll"
		if t_key == selected_timeline_mode:
			var t_col: Color = (pal["accent_secondary"] if t_key == "divergent" else pal["accent"]) as Color
			UIFxScript.style_primary(tbtn, 1, t_col, true, 14, 10, 14)
			IconRegistryScript.apply_button_icon(tbtn, t_icon, Color("#0D1014"))
		else:
			UIFxScript.style_secondary(tbtn, 1, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 14, 10, 14)
			IconRegistryScript.apply_button_icon(tbtn, t_icon, pal["text_secondary"] as Color)
		UIFxScript.bind_button(tbtn, _audio_mgr, "click")

	if _setup_summary_lbl != null:
		var d_desc: String = str(DifficultyConfigScript.get_params(selected_difficulty_mode).get("description", ""))
		var t_desc: String = "Blocos originais de 1938 com desfecho aberto." if selected_timeline_mode == "historical" else "Sorteia 1–2 Viradas Mundiais críveis em 1938 com Telegrama de Imprensa."
		_setup_summary_lbl.text = "%s · %s" % [d_desc, t_desc]

	if _mastery_box != null:
		_mastery_box.visible = (_highest_mastery_unlocked > 0)
		if _highest_mastery_unlocked > 0:
			selected_mastery_level = clampi(selected_mastery_level, 0, _highest_mastery_unlocked)
			if selected_mastery_level == 0:
				_mastery_lbl.text = "QUARTA ESTRELA · MAESTRIA DESATIVADA (0/%d)" % _highest_mastery_unlocked
			else:
				var ti: Dictionary = DifficultyConfigScript.get_mastery_tier_info(selected_mastery_level)
				_mastery_lbl.text = "%s · %s" % [str(ti.get("label", "Maestria")), str(ti.get("summary", ""))]
			_mastery_minus_btn.disabled = (selected_mastery_level <= 0)
			_mastery_plus_btn.disabled = (selected_mastery_level >= _highest_mastery_unlocked)
			UIFxScript.style_secondary(_mastery_minus_btn, 1, pal["accent"] as Color, pal["text_primary"] as Color, 8, 6, 10)
			UIFxScript.style_secondary(_mastery_plus_btn, 1, pal["accent"] as Color, pal["text_primary"] as Color, 8, 6, 10)
			UIFxScript.bind_button(_mastery_minus_btn, _audio_mgr, "click", false)
			UIFxScript.bind_button(_mastery_plus_btn, _audio_mgr, "click", false)

	if _dossier_box != null:
		_dossier_box.visible = not _unlocked_dossier_ids.is_empty()
		if not _unlocked_dossier_ids.is_empty():
			if selected_legacy_dossier_id.is_empty() or not _unlocked_dossier_ids.has(selected_legacy_dossier_id):
				selected_legacy_dossier_id = ""
				_dossier_cycle_btn.text = "DIRETIVA DE LEGADO (T1): NENHUMA · TOQUE PARA ESCOLHER"
			else:
				var ddef: Dictionary = LegacyProfileManagerScript.get_dossier_by_id(selected_legacy_dossier_id)
				_dossier_cycle_btn.text = "DIRETIVA T1: %s" % str(ddef.get("title", selected_legacy_dossier_id))
			UIFxScript.style_secondary(_dossier_cycle_btn, 1, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 12, 8, 12)
			IconRegistryScript.apply_button_icon(_dossier_cycle_btn, "document", pal["accent_secondary"] as Color)
			UIFxScript.bind_button(_dossier_cycle_btn, _audio_mgr, "click", false)


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_top", 22 + top_in)
	_safe_margin.add_theme_constant_override("margin_bottom", 18 + bot_in)


func populate(catalog: RefCounted, has_existing_save: bool, audio_mgr: RefCounted = null, legacy_profile: Dictionary = {}) -> void:
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_highest_mastery_unlocked = clampi(int(legacy_profile.get("highest_mastery_unlocked", 0)), 0, DifficultyConfigScript.MAX_MASTERY_LEVEL)
	selected_mastery_level = clampi(selected_mastery_level, 0, _highest_mastery_unlocked)
	_unlocked_dossier_ids.clear()
	var raw_dd: Variant = legacy_profile.get("declassified_dossiers", [])
	if typeof(raw_dd) == TYPE_ARRAY:
		for dk_v: Variant in (raw_dd as Array):
			var dk: String = str(dk_v)
			if not LegacyProfileManagerScript.get_dossier_by_id(dk).is_empty() and not _unlocked_dossier_ids.has(dk):
				_unlocked_dossier_ids.append(dk)
	_unlocked_dossier_ids.sort()
	if not _unlocked_dossier_ids.has(selected_legacy_dossier_id):
		selected_legacy_dossier_id = ""
	_continue_btn.visible = has_existing_save
	UIFxScript.bind_button(_continue_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_back_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_help_btn, _audio_mgr, "click", false)

	if _expanded_country_id.is_empty() and not catalog.countries.is_empty():
		_expanded_country_id = str((catalog.countries[0] as Dictionary).get("id", "bra"))

	_refresh_setup_controls()
	_rebuild_accordion()


func _rebuild_accordion() -> void:
	if _catalog_ref == null or _cards_box == null:
		return
	for child: Node in _cards_box.get_children():
		_cards_box.remove_child(child)
		child.queue_free()

	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	for c_var: Variant in _catalog_ref.countries:
		var c: Dictionary = c_var as Dictionary
		_cards_box.add_child(_build_country_dossier(c, disp_f, mono_f))
	UIFxScript.enable_touch_scroll_passthrough(_cards_box)


func _build_country_dossier(country: Dictionary, disp_f: Font, mono_f: Font) -> PanelContainer:
	var cid: String = str(country.get("id", ""))
	var is_expanded: bool = (cid == _expanded_country_id)
	var bloc: String = str(country.get("bloc", "non_aligned"))
	var bloc_col: Color = HollowayThemeScript.get_bloc_color(bloc)
	var stats: Dictionary = country.get("starting_stats", {}) as Dictionary
	var res: Dictionary = country.get("resource_output", {}) as Dictionary
	var tr_mult: float = float(DifficultyConfigScript.get_params(selected_difficulty_mode).get("starting_treasury_mult", 1.0))

	var card: PanelContainer = PanelContainer.new()
	card.name = "Dossier_%s" % cid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, is_expanded, 22, bloc_col if is_expanded else Color(0, 0, 0, 0), 18))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var hdr_wrap: PanelContainer = PanelContainer.new()
	hdr_wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	vbox.add_child(hdr_wrap)

	var header_btn: Button = Button.new()
	header_btn.name = "ExpandNation_%s" % cid
	header_btn.custom_minimum_size = Vector2(0, 112)
	header_btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_tertiary(header_btn, HollowayThemeScript.TEXT_PRIMARY, 0, 0, 14)
	header_btn.pressed.connect(func() -> void:
		if _expanded_country_id != cid:
			_expanded_country_id = cid
			_rebuild_accordion()
	)
	UIFxScript.bind_button(header_btn, _audio_mgr, "click")
	hdr_wrap.add_child(header_btn)

	var hdr_content: VBoxContainer = VBoxContainer.new()
	hdr_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_content.add_theme_constant_override("separation", 10)
	hdr_wrap.add_child(hdr_content)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 16)
	hdr_content.add_child(top_row)

	var flag_tex: Texture2D = _load_tex(str(FLAG_PATHS.get(cid, "")))
	if flag_tex != null:
		var fr: TextureRect = TextureRect.new()
		fr.texture = flag_tex
		fr.custom_minimum_size = Vector2(72, 48)
		fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(fr)

	var name_lbl: Label = Label.new()
	name_lbl.text = str(country.get("name", "")).to_upper()
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_size_override("font_size", 36)
	name_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_PRIMARY if is_expanded else HollowayThemeScript.TEXT_PRIMARY)
	if disp_f != null:
		name_lbl.add_theme_font_override("font", disp_f)
	top_row.add_child(name_lbl)

	var coastal_tag: String = "Costeiro" if bool(country.get("is_coastal", true)) else "Sem Mar"
	var chip: PanelContainer = PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", HollowayThemeScript.make_chip(bloc_col, 0.22))
	top_row.add_child(chip)

	var right_meta: Label = Label.new()
	right_meta.text = "%s · %s  %s" % [
		HollowayThemeScript.get_bloc_name(bloc),
		coastal_tag,
		"▾" if is_expanded else "▸"
	]
	right_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_meta.add_theme_font_size_override("font_size", 24)
	right_meta.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if disp_f != null:
		right_meta.add_theme_font_override("font", disp_f)
	chip.add_child(right_meta)

	var desc_lbl: Label = Label.new()
	desc_lbl.text = str(country.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_lbl.add_theme_font_size_override("font_size", 27)
	desc_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_SECONDARY)
	hdr_content.add_child(desc_lbl)

	if not is_expanded:
		return card

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	vbox.add_child(hair)

	var ind_v: float = float(stats.get("industry", 40.0))
	var hlt_v: float = float(stats.get("health", 50.0))
	var res_v: float = float(stats.get("research", 35.0))
	var start_tr: float = roundf(float(stats.get("treasury", 0.0)) * tr_mult * 10.0) / 10.0

	var row_a: HBoxContainer = HBoxContainer.new()
	row_a.add_theme_constant_override("separation", 16)
	vbox.add_child(row_a)
	row_a.add_child(_make_stat_col(ICON_TREASURY, CurrencyFormatterScript.fmt(start_tr), "CAIXA", HollowayThemeScript.ACCENT_PRIMARY, mono_f, -1.0, "gold"))
	row_a.add_child(_make_stat_col(ICON_ECONOMY, "%.0f" % ind_v, "INDÚSTRIA", HollowayThemeScript.ACCENT_PRIMARY, mono_f, ind_v, "gold"))
	row_a.add_child(_make_stat_col(ICON_HEALTH, "%.0f" % hlt_v, "SAÚDE", HollowayThemeScript.STATUS_OK, mono_f, hlt_v, "emerald"))
	row_a.add_child(_make_stat_col(ICON_SCIENCE, "%.0f" % res_v, "PESQUISA", HollowayThemeScript.ACCENT_SCIENCE, mono_f, res_v, "cyan"))

	var row_b: HBoxContainer = HBoxContainer.new()
	row_b.add_theme_constant_override("separation", 16)
	vbox.add_child(row_b)
	row_b.add_child(_make_stat_col(ICON_ORE, "+%.0f" % float(res.get("ore", 0.0)), "MINÉRIO/T", HollowayThemeScript.TEXT_SECONDARY, mono_f, -1.0, "gold"))
	row_b.add_child(_make_stat_col(ICON_OIL, "+%.0f" % float(res.get("oil", 0.0)), "PETRÓLEO/T", HollowayThemeScript.STATUS_WARN, mono_f, -1.0, "amber"))
	row_b.add_child(_make_stat_col(ICON_FOOD, "+%.0f" % float(res.get("food", 0.0)), "ALIMENTOS/T", HollowayThemeScript.STATUS_OK, mono_f, -1.0, "emerald"))
	row_b.add_child(_make_stat_col(ICON_DEFENSE, "%d DIV" % int(stats.get("divisions", 0)), "EXÉRCITO", HollowayThemeScript.STATUS_DANGER, mono_f, -1.0, "coral"))

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var pick_btn: Button = Button.new()
	pick_btn.name = "StartPrologue_%s" % cid
	pick_btn.text = "INICIAR PRÓLOGO (14 DIAS)  ▸"
	pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_btn.custom_minimum_size = Vector2(0, 126)
	pick_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		pick_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(pick_btn, 1, Color(0, 0, 0, 0), true, 22, 16, 16)
	pick_btn.pressed.connect(func() -> void: nation_chosen.emit(cid))
	UIFxScript.bind_button(pick_btn, _audio_mgr, "click")
	btn_row.add_child(pick_btn)

	var quick_btn: Button = Button.new()
	quick_btn.name = "QuickTurn1_%s" % cid
	quick_btn.text = "TURNO 1 DIRETO"
	quick_btn.custom_minimum_size = Vector2(248, 126)
	quick_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		quick_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(quick_btn, 1, bloc_col, HollowayThemeScript.TEXT_PRIMARY, 18, 16, 16)
	quick_btn.pressed.connect(func() -> void: quick_start_chosen.emit(cid))
	UIFxScript.bind_button(quick_btn, _audio_mgr, "click")
	btn_row.add_child(quick_btn)

	return card


func _make_stat_col(icon_path: String, num_str: String, label_str: String, tint: Color, mono_f: Font, bar_val: float, preset: String) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)

	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)

	var tex: Texture2D = _load_tex(icon_path)
	if tex != null:
		var ir: TextureRect = TextureRect.new()
		ir.texture = tex
		ir.custom_minimum_size = Vector2(26, 26)
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.modulate = tint
		h.add_child(ir)

	var nl: Label = Label.new()
	nl.text = num_str
	nl.add_theme_font_size_override("font_size", 34)
	nl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if mono_f != null:
		nl.add_theme_font_override("font", mono_f)
	h.add_child(nl)

	var cl: Label = Label.new()
	cl.text = label_str
	cl.add_theme_font_size_override("font_size", 23)
	cl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_MUTED)
	v.add_child(cl)

	if bar_val >= 0.0:
		var gbar: Control = GradientProgressBarScript.new().setup(bar_val, 100.0, preset, -1.0, 14.0)
		v.add_child(gbar)

	return v


func _open_select_help() -> void:
	help_requested.emit("SOBRE O PROJETO HOLLOWAY (1938)", [
		{
			"title": "Dificuldade Global & Linha Divergente",
			"color": HollowayThemeScript.ACCENT_PRIMARY,
			"body": "Escolha entre Fácil, Médio ou Difícil com qualquer país, e alterne entre 1938 Histórico ou Linha Divergente (viradas geopolíticas e novos finais)."
		}
	])


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
