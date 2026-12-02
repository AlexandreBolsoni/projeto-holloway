class_name LegacyHallModal
extends ColorRect
## Sala de Legado & Árvore Contrafactual ("E se?") — 100% Offline:
## - Aba 1: Os 9 Finais (desbloqueados com medalha/pontuação + bloqueados com silhueta e dica "E se?").
## - Aba 2: Dossiês Desclassificados (Derrota Produtiva) & Museu de Engenharia Nacional.
## - Aba 3: Crônica de Campanhas, Maestria Oculta (1–10) & Histórico Semanal.

signal closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _margin: MarginContainer
var _card: PanelContainer
var _summary_lbl: Label
var _tab_buttons: Dictionary = {}
var _scroll: ScrollContainer
var _content_box: VBoxContainer
var _close_btn: Button
var _audio_mgr: RefCounted
var _profile: Dictionary = {}
var _active_subtab: String = "endings"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.90)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 22)
	_margin.add_theme_constant_override("margin_right", 22)
	_margin.add_theme_constant_override("margin_top", 36)
	_margin.add_theme_constant_override("margin_bottom", 32)
	add_child(_margin)

	_card = PanelContainer.new()
	_card.name = "LegacyHallCard"
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 24, 22, 0.94, pal["accent"] as Color))
	_margin.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	_card.add_child(vbox)

	# Header Row
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vbox.add_child(hdr)

	var h_ic: TextureRect = IconRegistryScript.make_icon_rect("trophy", 34, pal["accent"] as Color)
	h_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(h_ic)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	hdr.add_child(title_col)

	var title_lbl: Label = Label.new()
	title_lbl.text = "SALA DE LEGADO · ARQUIVO DE ESTADO"
	title_lbl.add_theme_font_size_override("font_size", 34)
	title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_col.add_child(title_lbl)

	_summary_lbl = Label.new()
	_summary_lbl.name = "LegacySummaryLabel"
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_lbl.add_theme_font_size_override("font_size", 23)
	_summary_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		_summary_lbl.add_theme_font_override("font", mono_f)
	title_col.add_child(_summary_lbl)

	# Sub-tab Selector Grid (2x2 clean fit on 9:16 and 9:20 vertical screens!)
	var tab_grid: GridContainer = GridContainer.new()
	tab_grid.columns = 2
	tab_grid.add_theme_constant_override("h_separation", 8)
	tab_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(tab_grid)

	for spec_v: Variant in [
		{"id": "endings", "label": "HISTÓRIA (9 FINAIS)"},
		{"id": "free_mode", "label": "MODO LIVRE (8 FINAIS)"},
		{"id": "dossiers", "label": "DOSSIÊS & MUSEU"},
		{"id": "chronicle", "label": "CRÔNICA & MAESTRIA"}
	]:
		var sp: Dictionary = spec_v as Dictionary
		var tid: String = str(sp["id"])
		var tbtn: Button = Button.new()
		tbtn.name = "LegacyTab_%s" % tid
		tbtn.text = str(sp["label"])
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 74)
		tbtn.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			tbtn.add_theme_font_override("font", disp_f)
		tbtn.pressed.connect(func() -> void:
			_active_subtab = tid
			_render_active_subtab()
		)
		tab_grid.add_child(tbtn)
		_tab_buttons[tid] = tbtn

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_scroll, 14)
	vbox.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.name = "LegacyContentBox"
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content_box)
	UIFxScript.enable_touch_scroll_passthrough(_scroll)

	_close_btn = Button.new()
	_close_btn.name = "LegacyCloseButton"
	_close_btn.text = "FECHAR SALA DE LEGADO"
	_close_btn.custom_minimum_size = Vector2(0, 102)
	_close_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_close_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_close_btn, 1, pal["accent"] as Color, pal["text_primary"] as Color, 18, 12, 16)
	IconRegistryScript.apply_button_icon(_close_btn, "close", pal["accent"] as Color)
	_close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	vbox.add_child(_close_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func open_modal(profile: Dictionary, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_profile = profile.duplicate(true)

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 30 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 26 + bot_in)

	var unlocked_endings: Dictionary = _profile.get("unlocked_endings", {}) as Dictionary
	var fm_unlocked: Dictionary = _profile.get("free_mode_unlocked_endings", {}) as Dictionary
	var dossiers: Array = _profile.get("declassified_dossiers", []) as Array
	var museum: Array = _profile.get("vehicle_museum", []) as Array
	var mastery_hi: int = int(_profile.get("highest_mastery_unlocked", 0))
	var mastery_txt: String = (" · Maestria %d/10" % mastery_hi) if mastery_hi > 0 else ""

	_summary_lbl.text = "%d/9 História · %d/8 Modo Livre · %d/9 Dossiês · %d Museu%s" % [
		unlocked_endings.size(),
		fm_unlocked.size(),
		dossiers.size(),
		museum.size(),
		mastery_txt
	]
	UIFxScript.bind_button(_close_btn, _audio_mgr, "click", false)
	_active_subtab = "endings"
	_render_active_subtab()
	visible = true


func _render_active_subtab() -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	for tid: String in _tab_buttons.keys():
		var b: Button = _tab_buttons[tid] as Button
		if tid == _active_subtab:
			UIFxScript.style_primary(b, 1, pal["accent"] as Color, true, 12, 8, 12)
		else:
			UIFxScript.style_secondary(b, 1, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 12, 8, 12)
		UIFxScript.bind_button(b, _audio_mgr, "click", false)

	for ch: Node in _content_box.get_children():
		_content_box.remove_child(ch)
		ch.queue_free()

	if _active_subtab == "endings":
		_build_endings_tree(pal, disp_f, mono_f)
	elif _active_subtab == "free_mode":
		_build_free_mode_endings_tree(disp_f, mono_f)
	elif _active_subtab == "dossiers":
		_build_dossiers_and_museum(pal, disp_f, mono_f)
	else:
		_build_chronicle_and_mastery(pal, disp_f, mono_f)

	UIFxScript.enable_touch_scroll_passthrough(_scroll)


func _build_free_mode_endings_tree(disp_f: Font, mono_f: Font) -> void:
	var pal3: Dictionary = HollowayThemeScript.get_era_palette(3)
	var unlocked: Dictionary = _profile.get("free_mode_unlocked_endings", {}) as Dictionary
	var cat: Array = LegacyProfileManagerScript.get_free_mode_endings_catalog()
	_content_box.add_child(TacticalDividerScript.new().setup("MODO LIVRE · 4 VITÓRIAS & 4 QUEDAS (%d/8)" % unlocked.size(), 3, pal3["accent"] as Color))

	for end_var: Variant in cat:
		var meta: Dictionary = end_var as Dictionary
		var eid: String = str(meta.get("id", ""))
		var is_open: bool = unlocked.has(eid)
		var is_vic: bool = bool(meta.get("is_victory", true))
		var border_col: Color = (pal3["ok"] if is_vic else pal3["danger"]) as Color if is_open else Color(0.26, 0.34, 0.44, 0.60)

		var card: PanelContainer = PanelContainer.new()
		card.name = "LegacyFreeEndingCard_%s" % eid
		card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(3, is_open, 18, border_col, 14))
		_content_box.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var ic_name: String = str(meta.get("badge_icon", "trophy")) if is_open else "help"
		var ic_tint: Color = border_col if is_open else Color(0.45, 0.54, 0.64, 0.85)
		var ic: TextureRect = IconRegistryScript.make_icon_rect(ic_name, 34, ic_tint)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)

		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)

		var t_lbl: Label = Label.new()
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.add_theme_font_size_override("font_size", 27)
		if disp_f != null:
			t_lbl.add_theme_font_override("font", disp_f)
		if is_open:
			var rec: Dictionary = unlocked[eid] as Dictionary
			t_lbl.text = "%s (%s)" % [str(meta.get("title", eid)), "VITÓRIA" if is_vic else "QUEDA HISTÓRICA"]
			t_lbl.add_theme_color_override("font_color", pal3["text_primary"] as Color)
			col.add_child(t_lbl)

			var stat_lbl: Label = Label.new()
			stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stat_lbl.text = "Alcançado %dx · Melhor: %.1f pts (%s · %s · Pico %.0f%%)" % [
				int(rec.get("count", 1)),
				float(rec.get("best_score", 0.0)),
				str(rec.get("country_name", "")),
				str(rec.get("date", "2026")),
				float(rec.get("peak_share", 0.0)) * 100.0
			]
			stat_lbl.add_theme_font_size_override("font_size", 22)
			stat_lbl.add_theme_color_override("font_color", border_col)
			if mono_f != null:
				stat_lbl.add_theme_font_override("font", mono_f)
			col.add_child(stat_lbl)
		else:
			t_lbl.text = "%s (BLOQUEADO)" % str(meta.get("mystery_title", "Final Livre Secreto"))
			t_lbl.add_theme_color_override("font_color", pal3["text_secondary"] as Color)
			col.add_child(t_lbl)

			var hint_lbl: Label = Label.new()
			hint_lbl.text = str(meta.get("counterfactual_hint", ""))
			hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint_lbl.add_theme_font_size_override("font_size", 22)
			hint_lbl.add_theme_color_override("font_color", pal3["accent"] as Color)
			col.add_child(hint_lbl)

	var fm_chrons: Array = _profile.get("free_mode_chronicles", []) as Array
	if not fm_chrons.is_empty():
		_content_box.add_child(TacticalDividerScript.new().setup("REGISTROS RECENTES DO MODO LIVRE (%d)" % fm_chrons.size(), 3, pal3["accent_secondary"] as Color))
		for ci: int in range(mini(6, fm_chrons.size())):
			var ch: Dictionary = fm_chrons[ci] as Dictionary
			var cl: Label = Label.new()
			cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cl.text = "• %s — %s (%s · Turno %d · %.0f pts)" % [
				str(ch.get("ending_title", "")),
				str(ch.get("country_name", "")),
				str(ch.get("date", "2026")),
				int(ch.get("turns", 1)),
				float(ch.get("score", 0.0))
			]
			cl.add_theme_font_size_override("font_size", 22)
			cl.add_theme_color_override("font_color", pal3["text_secondary"] as Color)
			_content_box.add_child(cl)


func _build_endings_tree(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var unlocked: Dictionary = _profile.get("unlocked_endings", {}) as Dictionary
	_content_box.add_child(TacticalDividerScript.new().setup("ÁRVORE CONTRAFACTUAL · 6 VITÓRIAS & 3 DERROTAS", 1))

	for end_var: Variant in LegacyProfileManagerScript.ALL_ENDINGS_CATALOG:
		var meta: Dictionary = end_var as Dictionary
		var eid: String = str(meta.get("id", ""))
		var is_open: bool = unlocked.has(eid)
		var is_vic: bool = bool(meta.get("is_victory", true))
		var border_col: Color = (pal["ok"] if is_vic else pal["danger"]) as Color if is_open else Color(0.28, 0.32, 0.38, 0.55)

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, is_open, 18, border_col, 14))
		_content_box.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var ic_name: String = str(meta.get("badge_icon", "trophy")) if is_open else "help"
		var ic_tint: Color = border_col if is_open else Color(0.45, 0.50, 0.56, 0.85)
		var ic: TextureRect = IconRegistryScript.make_icon_rect(ic_name, 34, ic_tint)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)

		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)

		var t_lbl: Label = Label.new()
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.add_theme_font_size_override("font_size", 27)
		if disp_f != null:
			t_lbl.add_theme_font_override("font", disp_f)
		if is_open:
			var rec: Dictionary = unlocked[eid] as Dictionary
			t_lbl.text = "%s (%s)" % [str(meta.get("title", eid)), "VITÓRIA" if is_vic else "DERROTA HISTÓRICA"]
			t_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
			col.add_child(t_lbl)

			var stat_lbl: Label = Label.new()
			stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			stat_lbl.text = "Alcançado %dx · Melhor: %.1f pts (%s · %s)" % [
				int(rec.get("count", 1)),
				float(rec.get("best_score", 0.0)),
				str(rec.get("country_name", "")),
				str(rec.get("date", ""))
			]
			stat_lbl.add_theme_font_size_override("font_size", 22)
			stat_lbl.add_theme_color_override("font_color", border_col)
			if mono_f != null:
				stat_lbl.add_theme_font_override("font", mono_f)
			col.add_child(stat_lbl)
		else:
			t_lbl.text = "ARQUIVO SELADO · %s" % str(meta.get("mystery_title", "Desfecho Oculto"))
			t_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			col.add_child(t_lbl)

			var hint_lbl: Label = Label.new()
			hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hint_lbl.text = str(meta.get("counterfactual_hint", "E se você tentasse outra estratégia?"))
			hint_lbl.add_theme_font_size_override("font_size", 23)
			hint_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
			col.add_child(hint_lbl)


func _build_dossiers_and_museum(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var unlocked_d: Array = _profile.get("declassified_dossiers", []) as Array
	_content_box.add_child(TacticalDividerScript.new().setup("DOSSIÊS DESCLASSIFICADOS (DIRETIVAS DE T1)", 1))

	for d_v: Variant in LegacyProfileManagerScript.DECLASSIFIED_DOSSIERS:
		var ddef: Dictionary = d_v as Dictionary
		var did: String = str(ddef.get("id", ""))
		var is_open: bool = unlocked_d.has(did)
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, is_open, 16, pal["accent"] as Color if is_open else Color(0, 0, 0, 0), 14))
		_content_box.add_child(card)

		var col: VBoxContainer = VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		card.add_child(col)

		var t_lbl: Label = Label.new()
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.text = str(ddef.get("title", did)) if is_open else "DOSSIÊ CLASSIFICADO · [BLOQUEADO]"
		t_lbl.add_theme_font_size_override("font_size", 26)
		t_lbl.add_theme_color_override("font_color", pal["accent"] as Color if is_open else pal["text_secondary"] as Color)
		if disp_f != null:
			t_lbl.add_theme_font_override("font", disp_f)
		col.add_child(t_lbl)

		var b_lbl: Label = Label.new()
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_lbl.text = str(ddef.get("bonus_summary", "")) if is_open else "Desbloqueia ao concluir uma campanha ou sobreviver a crises históricas específicas."
		b_lbl.add_theme_font_size_override("font_size", 23)
		b_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color if is_open else pal["text_secondary"] as Color)
		col.add_child(b_lbl)

	_content_box.add_child(TacticalDividerScript.new().setup("MUSEU DE ENGENHARIA NACIONAL", 1))
	var museum: Array = _profile.get("vehicle_museum", []) as Array
	if museum.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.text = "Projete tanques, aeronaves ou navios na Oficina e conclua uma campanha para eternizá-los no Museu Nacional."
		empty_lbl.add_theme_font_size_override("font_size", 24)
		empty_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_content_box.add_child(empty_lbl)
		return

	for v_var: Variant in museum:
		var veh: Dictionary = v_var as Dictionary
		var vcard: PanelContainer = PanelContainer.new()
		vcard.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 16, Color(0, 0, 0, 0), 12))
		_content_box.add_child(vcard)

		var vrow: HBoxContainer = HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 12)
		vcard.add_child(vrow)

		var vt: String = str(veh.get("vehicle_type", "tank"))
		var vic: TextureRect = IconRegistryScript.make_icon_rect(vt if ["tank", "aircraft", "ship"].has(vt) else "tank", 30, pal["accent_secondary"] as Color)
		vic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		vrow.add_child(vic)

		var vlbl: Label = Label.new()
		vlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vlbl.text = "%s · Combate %.0f · Era %d (%s · %d un.)" % [
			str(veh.get("name", "Protótipo")),
			float(veh.get("power_rating", 0.0)),
			int(veh.get("era", 1)),
			str(veh.get("country_name", "")),
			int(veh.get("units_built", 0))
		]
		vlbl.add_theme_font_size_override("font_size", 23)
		vlbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if mono_f != null:
			vlbl.add_theme_font_override("font", mono_f)
		vrow.add_child(vlbl)


func _build_chronicle_and_mastery(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var tot_c: int = int(_profile.get("total_campaigns_finished", 0))
	var tot_v: int = int(_profile.get("total_victories", 0))
	var tot_d: int = maxi(0, tot_c - tot_v)
	var m_hi: int = int(_profile.get("highest_mastery_unlocked", 0))

	var stats_card: PanelContainer = PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 18, Color(0, 0, 0, 0), 14))
	_content_box.add_child(stats_card)

	var stats_lbl: Label = Label.new()
	stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_lbl.text = "Campanhas Concluídas: %d  ·  Vitórias: %d  ·  Derrotas Históricas: %d" % [tot_c, tot_v, tot_d]
	stats_lbl.add_theme_font_size_override("font_size", 24)
	stats_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if mono_f != null:
		stats_lbl.add_theme_font_override("font", mono_f)
	stats_card.add_child(stats_lbl)

	if m_hi > 0:
		_content_box.add_child(TacticalDividerScript.new().setup("QUARTA ESTRELA · ESCADA DE MAESTRIA (%d/10)" % m_hi, 1))
		for lvl: int in range(1, DifficultyConfigScript.MAX_MASTERY_LEVEL + 1):
			var ti: Dictionary = DifficultyConfigScript.get_mastery_tier_info(lvl)
			var opened: bool = lvl <= m_hi
			var mlbl: Label = Label.new()
			mlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			mlbl.text = "%s: %s" % [str(ti.get("label", "Maestria")), str(ti.get("summary", ""))] if opened else "Maestria %d/10: Vença na Maestria %d para desbloquear." % [lvl, lvl - 1]
			mlbl.add_theme_font_size_override("font_size", 22)
			mlbl.add_theme_color_override("font_color", pal["ok"] as Color if opened else pal["text_secondary"] as Color)
			_content_box.add_child(mlbl)

	_content_box.add_child(TacticalDividerScript.new().setup("CRÔNICA DE CAMPANHAS RECENTES", 1))
	var chron: Array = _profile.get("campaign_chronicles", []) as Array
	if chron.is_empty():
		var c_empty: Label = Label.new()
		c_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_empty.text = "Nenhuma campanha encerrada ainda. Cada vitória ou derrota histórica será registrada permanentemente aqui."
		c_empty.add_theme_font_size_override("font_size", 24)
		c_empty.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_content_box.add_child(c_empty)
		return

	for entry_v: Variant in chron:
		var en: Dictionary = entry_v as Dictionary
		var elbl: Label = Label.new()
		elbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var tag_s: String = "VITÓRIA" if bool(en.get("is_victory", false)) else "DERROTA"
		elbl.text = "[%s] %s · %s · %.1f pts (%s · %dT)" % [
			tag_s,
			str(en.get("country_name", "")),
			str(en.get("ending_title", "")),
			float(en.get("score", 0.0)),
			str(en.get("date", "")),
			int(en.get("turns", 0))
		]
		elbl.add_theme_font_size_override("font_size", 23)
		elbl.add_theme_color_override("font_color", pal["ok"] as Color if bool(en.get("is_victory", false)) else pal["warn"] as Color)
		if disp_f != null:
			elbl.add_theme_font_override("font", disp_f)
		_content_box.add_child(elbl)
