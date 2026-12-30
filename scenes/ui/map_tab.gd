class_name MapTab
extends PanelContainer
## Gaveta do mapa. Fechada mostra só o que importa agora: a frente em curso, o país do jogador ou o país tocado.
## Arrastar para cima, ou tocar em "Mais opções", abre alianças, frentes e recrutamento.

signal support_bloc_requested(target_bloc: String)
signal neutrality_requested()
signal diplomacy_requested(country_id: String)
signal cancel_diplomatic_mission_requested()
signal secret_pact_requested(country_id: String)
signal declare_war_requested(country_id: String)
signal send_allied_reinforcements_requested(country_id: String)
signal request_allied_defense_requested(country_id: String)
signal espionage_requested(country_id: String)
signal mobilize_requested()
signal auto_recruit_changed(enabled: bool, target_divisions: int)
signal front_divisions_changed(front_id: String, delta: int)
signal front_max_requested(front_id: String)
signal front_offensive_requested(front_id: String)
signal recenter_requested()
signal collapse_toggled(collapsed: bool)

const FirepowerSystemScript = preload("res://core/firepower_system.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")

const FEEDBACK_SEC: float = 9.0

var is_collapsed: bool = false
var is_expanded_half: bool = false
var _last_stage_height: float = 1280.0
var _header_drag_active: bool = false
var _header_drag_start_y: float = 0.0
var _outer_vbox: VBoxContainer
var _handle_bar: Control
var _head: VBoxContainer
var _title_box: VBoxContainer
var _detail_box: VBoxContainer
var _body_scroll: ScrollContainer
var _content: VBoxContainer
var _feedback_lbl: Label
var _feedback_left: float = 0.0
var _kit: RefCounted
var _audio_mgr: RefCounted
var _shows_other_country: bool = false
var _more_btn: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kit = EraKitScript.new(1)
	add_theme_stylebox_override("panel", _kit.sheet_box())
	draw.connect(func() -> void: _kit.draw_ruler(self))

	_outer_vbox = VBoxContainer.new()
	_outer_vbox.add_theme_constant_override("separation", 0)
	add_child(_outer_vbox)

	_handle_bar = Control.new()
	_handle_bar.name = "SheetDragHandleZone"
	_handle_bar.custom_minimum_size = Vector2(0.0, float(Kit.px(14.0)))
	_handle_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_handle_bar.gui_input.connect(_on_header_drag_input)
	_handle_bar.draw.connect(func() -> void:
		var w: float = 40.0 * Kit.U
		_handle_bar.draw_rect(Rect2((_handle_bar.size.x - w) * 0.5, 2.0 * Kit.U, w, 4.0 * Kit.U), _kit.track)
	)
	_outer_vbox.add_child(_handle_bar)

	_head = VBoxContainer.new()
	_head.name = "SheetHead"
	_head.add_theme_constant_override("separation", Kit.px(8.0))
	_head.gui_input.connect(_on_header_drag_input)
	_head.minimum_size_changed.connect(_queue_fit)
	_outer_vbox.add_child(_head)
	_title_box = _kit.vbox()
	_head.add_child(_title_box)
	_feedback_lbl = _kit.body("", 14.0, _kit.accent)
	_feedback_lbl.name = "MapFeedback"
	_feedback_lbl.max_lines_visible = 3
	_feedback_lbl.visible = false
	_head.add_child(_feedback_lbl)
	_detail_box = _kit.vbox(8.0)
	_head.add_child(_detail_box)

	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_scroll.visible = false
	UIFxScript.configure_mobile_scroll(_body_scroll, 14)
	_outer_vbox.add_child(_body_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 0)
	_body_scroll.add_child(_content)


func is_sheet_expanded() -> bool:
	return is_expanded_half and not is_collapsed


func set_sheet_expanded(expanded: bool) -> void:
	if expanded and is_collapsed:
		is_collapsed = false
	if is_expanded_half == expanded and _body_scroll.visible == expanded:
		return
	is_expanded_half = expanded
	_sync_parts()


func set_collapsed(collapsed_state: bool) -> void:
	if collapsed_state:
		is_expanded_half = false
	if is_collapsed == collapsed_state:
		return
	is_collapsed = collapsed_state
	_sync_parts()


func _sync_parts() -> void:
	_detail_box.visible = not is_collapsed
	_body_scroll.visible = is_sheet_expanded()
	_body_scroll.scroll_vertical = 0
	if is_instance_valid(_more_btn):
		_more_btn.text = "Fechar" if is_sheet_expanded() else str(_more_btn.get_meta("closed_text"))
	apply_responsive_height(_last_stage_height)
	collapse_toggled.emit(is_collapsed)


func _on_header_drag_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev as InputEventScreenTouch
		if st.pressed:
			_header_drag_active = true
			_header_drag_start_y = st.position.y
		else:
			_header_drag_active = false
	elif ev is InputEventScreenDrag and _header_drag_active:
		var sd: InputEventScreenDrag = ev as InputEventScreenDrag
		_handle_sheet_vertical_swipe(sd.position.y - _header_drag_start_y)
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_header_drag_active = true
				_header_drag_start_y = mb.position.y
			else:
				_header_drag_active = false
	elif ev is InputEventMouseMotion and _header_drag_active:
		var mm: InputEventMouseMotion = ev as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_header_drag_active = false
			return
		_handle_sheet_vertical_swipe(mm.position.y - _header_drag_start_y)


func _handle_sheet_vertical_swipe(dy: float) -> void:
	if dy <= -32.0:
		_header_drag_active = false
		if is_collapsed:
			set_collapsed(false)
		else:
			set_sheet_expanded(true)
	elif dy >= 36.0:
		_header_drag_active = false
		if is_expanded_half:
			set_sheet_expanded(false)
		else:
			set_collapsed(true)



var _fit_queued: bool = false

func _queue_fit() -> void:
	if _fit_queued or not is_inside_tree():
		return
	_fit_queued = true
	(func() -> void:
		_fit_queued = false
		var before: float = custom_minimum_size.y
		apply_responsive_height(_last_stage_height)
		if absf(before - custom_minimum_size.y) > 1.0:
			collapse_toggled.emit(is_collapsed)
	).call_deferred()


## A altura vem do conteúdo do resumo; aberta, ocupa pouco mais da metade da tela.
func apply_responsive_height(stage_height: float) -> void:
	if stage_height > 100.0:
		_last_stage_height = stage_height
	var box: StyleBox = get_theme_stylebox("panel")
	var frame: float = box.content_margin_top + box.content_margin_bottom + _handle_bar.custom_minimum_size.y
	var head_h: float = _head.get_combined_minimum_size().y + frame
	if is_sheet_expanded():
		custom_minimum_size = Vector2(0.0, clampf(_last_stage_height * 0.60, minf(head_h + 380.0, _last_stage_height * 0.78), _last_stage_height * 0.78))
	else:
		custom_minimum_size = Vector2(0.0, head_h)


func show_feedback(msg: String) -> void:
	_feedback_lbl.text = EraKitScript.pretty(msg)
	_feedback_lbl.visible = not msg.is_empty()
	_feedback_left = FEEDBACK_SEC
	_queue_fit()


func _process(delta: float) -> void:
	if _feedback_left > 0.0 and is_visible_in_tree():
		_feedback_left -= delta
		if _feedback_left <= 0.0:
			_feedback_lbl.visible = false
			_queue_fit()


# --- Conteúdo ---------------------------------------------------------------------------

func refresh(state: RefCounted, catalog: RefCounted, selected_country_id: String, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_kit = EraKitScript.new(int(state.era), _audio_mgr)
	add_theme_stylebox_override("panel", _kit.sheet_box())
	queue_redraw()
	_handle_bar.queue_redraw()
	_feedback_lbl.add_theme_color_override("font_color", _kit.accent)
	EraKitScript.clear(_title_box)
	EraKitScript.clear(_detail_box)
	EraKitScript.clear(_content)

	var target_id: String = selected_country_id if not selected_country_id.is_empty() else state.player_country_id
	var is_player: bool = (target_id == state.player_country_id)
	var was_other: bool = _shows_other_country
	_shows_other_country = not is_player
	var fronts: Array = []
	for f_var: Variant in state.fronts:
		if str((f_var as Dictionary).get("status", "")) == "active":
			fronts.append(f_var)
	fronts.sort_custom(func(a: Variant, b: Variant) -> bool: return absf(float((a as Dictionary).get("progress", 0.0))) > absf(float((b as Dictionary).get("progress", 0.0))))

	if not is_player:
		_build_other_country(state, catalog, target_id)
	elif fronts.is_empty():
		_build_own_country(state, catalog)
	else:
		_build_front_summary(state, fronts[0] as Dictionary, fronts.size())
	_build_mission(state)

	if is_player:
		_build_recruit_rows(state)
	for f2: Variant in fronts:
		_build_front_controls(state, f2 as Dictionary)
	_build_blocs(state, catalog)
	_build_world_wars(state)
	_content.add_child(_kit.gap(20.0))
	UIFxScript.enable_touch_scroll_passthrough(_content)
	if _shows_other_country != was_other:
		set_sheet_expanded(_shows_other_country)
	_queue_fit()


func _title(text: String, side: Control = null, units: float = 30.0) -> void:
	var h: HBoxContainer = _kit.hbox(10.0)
	var t: Label = _kit.head(text, units)
	t.name = "SheetTitle"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(t)
	if side != null:
		h.add_child(side)
	_title_box.add_child(h)


func _actions(main: Button, extra: Button) -> void:
	var h: HBoxContainer = _kit.hbox(18.0)
	main.size_flags_stretch_ratio = 1.0
	h.add_child(main)
	h.add_child(extra)
	_detail_box.add_child(h)


func _more_link(text: String = "Mais opções") -> Button:
	var b: Button = _kit.link("MapMoreButton", "Fechar" if is_sheet_expanded() else text, func() -> void: set_sheet_expanded(not is_sheet_expanded()))
	b.set_meta("closed_text", text)
	_more_btn = b
	return b


func _build_own_country(state: RefCounted, catalog: RefCounted) -> void:
	var side: Label = Kit.label(state.get_bloc_display_name(state.player_bloc, catalog), 14.0, _kit.muted)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title(str(catalog.get_country(state.player_country_id).get("name", "")), side)
	var third: Array = [FirepowerSystemScript.describe_country(state, state.player_country_id), "poder de fogo"]
	if state.era == 2:
		third = ["%.0f" % state.arms_race_index, "armamentos"]
	elif state.era == 3:
		third = ["%.0f" % state.cyber_defense_level, "defesa digital"]
	var approval: float = float(state.nation.get("approval", 50.0))
	_detail_box.add_child(_kit.stats([
		["%.0f%%" % approval, "de aprovação", _kit.danger if approval < 40.0 else _kit.ink],
		["%.0f" % state.global_tension, "tensão mundial", _kit.danger if state.global_tension >= 75.0 else _kit.ink],
		third
	]))
	_actions(_kit.price_btn("MobilizeDivisionButton", "Recrutar divisão", "$ 20M", func() -> void: mobilize_requested.emit(), 48.0), _more_link("Alianças"))


func _build_front_summary(state: RefCounted, front: Dictionary, total: int) -> void:
	var fid: String = str(front.get("id", ""))
	var progress: float = float(front.get("progress", 0.0))
	var launched: bool = bool(front.get("offensive_launched", false))
	var losing: bool = progress < 0.0
	var tone: Color = _kit.danger if losing else _kit.accent
	var big: Label = _kit.head("%d%%" % absi(roundi(progress)), 40.0, tone)
	_title(str(front.get("name", "Frente")), big, 28.0)
	var divs: int = int(front.get("player_divisions_assigned", 0))
	var line: HBoxContainer = _kit.hbox(8.0)
	var what: String = "%d %s %s" % [divs, "divisão" if divs == 1 else "divisões", "avançando" if launched else "na defesa"]
	if total > 1:
		what += ", e mais %d frente%s" % [total - 1, "" if total == 2 else "s"]
	line.add_child(_kit.note(what))
	var cap: Label = Kit.label("perdido" if losing else "ocupado", 14.0, _kit.muted)
	line.add_child(cap)
	_detail_box.add_child(line)
	_detail_box.add_child(_kit.bar(absf(progress) / 100.0, tone, 6.0))
	var main: Button
	if launched:
		main = _kit.main_btn("ReinforceFrontButton", "Reforçar a frente", func() -> void: front_divisions_changed.emit(fid, 1), 18.0, 48.0)
		main.disabled = state.get_free_divisions() <= 0
	else:
		main = _kit.main_btn("StartOffensiveButton", "Lançar a ofensiva", func() -> void: front_offensive_requested.emit(fid), 18.0, 48.0, "turn_advance")
	_actions(main, _more_link("Mais"))


func _build_other_country(state: RefCounted, catalog: RefCounted, cid: String) -> void:
	var country: Dictionary = catalog.get_country(cid)
	var ai: Dictionary = state.ai_nations.get(cid, {}) as Dictionary
	var close: Button = _kit.icon_btn("MapRecenterButton", "fechar", "Voltar ao seu país", func() -> void: recenter_requested.emit())
	_title(str(country.get("name", cid.to_upper())), close)
	var rel: float = float(ai.get("relation_with_player", 0.0))
	var bloc: String = str(ai.get("bloc", "non_aligned"))
	_detail_box.add_child(_kit.stats([
		[_stance_pt(str(ai.get("stance", "neutral"))), "relação %+.0f" % rel, _kit.danger if rel <= -30.0 else _kit.ink],
		[FirepowerSystemScript.describe_country(state, cid), "poder de fogo"],
		[_dynamic_bloc_button_label(state, catalog, bloc), "aliança"]
	]))
	var at_war: bool = DiplomacySystemScript.has_active_front_against(state, cid)
	var war: Dictionary = BlocAIScript.find_active_ai_war_for(state, cid)
	var out: Dictionary = country.get("resource_output", {}) as Dictionary
	var facts: Array[String] = ["Produz %.0f de minério e %.0f de petróleo por turno" % [float(out.get("ore", 0.0)), float(out.get("oil", 0.0))]]
	if not war.is_empty():
		facts.append("está em guerra: %s" % str(war.get("name", "")))
	elif bool(ai.get("under_attack", false)):
		facts.append("está sob ataque")
	_detail_box.add_child(_kit.note(", ".join(PackedStringArray(facts)) + "."))

	var mission: bool = typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY
	var dip: Button = _kit.row("DiplomacyMissionButton", "Negociar um acordo", "Já há uma missão em viagem" if mission else "Ida e volta, de 2 a 4 rodadas", "$ 12M", func() -> void: diplomacy_requested.emit(cid))
	if mission or at_war:
		_kit.disable_row(dip)
	_content.add_child(dip)
	var neutral: bool = bloc == "non_aligned"
	var same_bloc: bool = state.player_bloc != "non_aligned" and bloc == state.player_bloc
	if neutral and not at_war:
		var done: bool = state.secret_pacts.has(cid)
		var pact: Button = _kit.row("SecretPactButton", "Acordo secreto", "Em vigor" if done else "Recursos por fora, com risco de escândalo", "" if done else "$ 14M", func() -> void: secret_pact_requested.emit(cid))
		if done:
			_kit.disable_row(pact)
		_content.add_child(pact)
	if state.era >= 2:
		_content.add_child(_kit.row("EspionageButton", "Espionar", "Rende 14 de pesquisa", "$ 16M", func() -> void: espionage_requested.emit(cid)))
	if (rel >= 15.0 or same_bloc) and not at_war:
		_content.add_child(_kit.row("SendAlliedReinforcementsButton", "Enviar reforço", "Uma divisão sua ajuda este país", "", func() -> void: send_allied_reinforcements_requested.emit(cid)))
		if state.get_active_fronts_count() > 0 and (rel >= 25.0 or same_bloc):
			_content.add_child(_kit.row("RequestAlliedDefenseButton", "Pedir socorro", "Tropas deste país ajudam na sua frente", "", func() -> void: request_allied_defense_requested.emit(cid)))
	if not at_war:
		_content.add_child(_kit.row("DeclareWarButton", "Invadir" if neutral else "Declarar guerra", "A tensão mundial sobe", "", func() -> void: declare_war_requested.emit(cid), _kit.danger))


func _build_mission(state: RefCounted) -> void:
	if typeof(state.active_diplomatic_mission) != TYPE_DICTIONARY:
		return
	var m: Dictionary = state.active_diplomatic_mission as Dictionary
	var h: HBoxContainer = _kit.hbox(12.0)
	h.name = "ActiveDiplomacyBanner"
	h.add_child(_kit.note("Missão em %s, rodada %d de %d. %s" % [
		str(m.get("target_name", "")), int(m.get("current_round", 1)), int(m.get("total_rounds", 2)),
		EraKitScript.pretty(DiplomacySystemScript.get_phase_label_pt(str(m.get("phase", ""))))
	]))
	h.add_child(_kit.link("CancelMissionButton", "Cancelar", func() -> void: cancel_diplomatic_mission_requested.emit()))
	_detail_box.add_child(h)


func _section(text: String) -> void:
	_content.add_child(_kit.gap(20.0))
	_content.add_child(_kit.head(text, 22.0))
	_content.add_child(_kit.gap(6.0))
	_content.add_child(_kit.rule())


func _build_recruit_rows(state: RefCounted) -> void:
	_section("Tropas")
	var free: int = state.get_free_divisions()
	_content.add_child(_kit.row("DivisionsRow", "Divisões", "%d %s para enviar" % [free, "livre" if free == 1 else "livres"], str(int(state.nation.get("divisions", 0)))))
	if state.get_active_fronts_count() > 0:
		_content.add_child(_kit.row("MobilizeDivisionRow", "Recrutar divisão", "Reforça a defesa e o ataque", "$ 20M", func() -> void: mobilize_requested.emit()))
	var cfg: Dictionary = state.auto_recruit_config
	var on: bool = bool(cfg.get("enabled", false))
	var goal: int = clampi(int(cfg.get("target_divisions", 12)), 2, 60)
	_content.add_child(_kit.check_row("AutoRecruitToggleBtn", "Recrutar sozinho", "Quando sobrar dinheiro, até chegar à meta", on, func(v: bool) -> void: auto_recruit_changed.emit(v, goal)))
	_content.add_child(_kit.row("AutoRecruitTargetBtn", "Meta de divisões", "", str(goal), func() -> void: auto_recruit_changed.emit(on, 8 if goal >= 24 else goal + 4)))


func _build_front_controls(state: RefCounted, front: Dictionary) -> void:
	var fid: String = str(front.get("id", ""))
	var launched: bool = bool(front.get("offensive_launched", false))
	var divs: int = int(front.get("player_divisions_assigned", 0))
	var box: VBoxContainer = _kit.vbox(8.0)
	box.name = "FrontCard_%s" % fid
	_content.add_child(box)
	box.add_child(_kit.gap(12.0))
	box.add_child(_kit.title_row(str(front.get("name", "Frente")), "%+.0f%%" % float(front.get("progress", 0.0)), 22.0))
	var h: HBoxContainer = _kit.hbox(6.0)
	box.add_child(h)
	var cap: Label = _kit.note("%d na frente, %d na reserva" % [divs, state.get_free_divisions()])
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cap)
	for step: Array in [["FrontMinusBtn_", "−", -1], ["FrontPlusBtn_", "+", 1]]:
		var b: Button = _kit.link(str(step[0]) + fid, "", func() -> void: front_divisions_changed.emit(fid, int(step[2])))
		b.text = str(step[1])
		b.add_theme_font_size_override("font_size", Kit.px(26.0))
		b.custom_minimum_size.x = float(Kit.px(48.0))
		h.add_child(b)
	h.add_child(_kit.link("FrontMaxBtn_%s" % fid, "Enviar todas", func() -> void: front_max_requested.emit(fid)))
	var off: Button = _kit.main_btn("LaunchOffensiveBtn_%s" % fid, "Ofensiva em marcha" if launched else "Lançar a ofensiva", func() -> void: front_offensive_requested.emit(fid), 18.0, 48.0, "turn_advance")
	off.disabled = launched
	box.add_child(off)


func _build_blocs(state: RefCounted, catalog: RefCounted) -> void:
	_section("Alianças")
	if state.player_bloc != "non_aligned":
		var mine: Array[String] = []
		for am: Variant in BlocAIScript.get_bloc_members(state, catalog, state.player_bloc):
			mine.append(str((am as Dictionary).get("name", "")))
		_bloc_line("PlayerBlocRosterCard", state.player_bloc, state.get_bloc_display_name(state.player_bloc, catalog), "Sua aliança: %s" % ", ".join(PackedStringArray(mine)), null)
		return
	var level: int = int(state.bloc_alignment_support.get("level", 0))
	var target: String = str(state.bloc_alignment_support.get("target_bloc", ""))
	for b_id: String in BlocAIScript.get_available_blocs(state.era, state):
		var names: Array[String] = []
		for m_var: Variant in BlocAIScript.get_bloc_members(state, catalog, b_id):
			names.append(str((m_var as Dictionary).get("name", "")))
		var go: Button = _kit.link("SupportBlocBtn_%s" % b_id, "Entrar" if level == 1 and target == b_id else "Apoiar", func() -> void: support_bloc_requested.emit(b_id))
		_bloc_line("BlocRosterCard_%s" % b_id, b_id, _dynamic_bloc_button_label(state, catalog, b_id), ("Membros: %s" % ", ".join(PackedStringArray(names))) if not names.is_empty() else "Membros: aliança em formação", go)
	_content.add_child(_kit.row("NeutralityButton", "Reafirmar a neutralidade", "Baixa a tensão mundial em 3", "$ 10M", func() -> void: neutrality_requested.emit()))


func _bloc_line(node_name: String, b_id: String, title: String, members: String, action: Button) -> void:
	var box: VBoxContainer = _kit.vbox(8.0)
	box.name = node_name
	_content.add_child(box)
	var h: HBoxContainer = _kit.hbox(12.0)
	box.add_child(_kit.gap(2.0))
	box.add_child(h)
	var sw: ColorRect = ColorRect.new()
	sw.name = "BlocColorSwatch_%s" % b_id
	sw.color = HollowayThemeScript.get_bloc_color(b_id)
	sw.custom_minimum_size = Vector2(4.0, 36.0) * Kit.U
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(sw)
	var v: VBoxContainer = _kit.vbox(1.0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(_kit.body(title))
	var l: Label = _kit.note(members, 13.0)
	l.name = "BlocMembersLabel_%s" % b_id
	v.add_child(l)
	if action != null:
		h.add_child(action)
	box.add_child(_kit.rule())


func _build_world_wars(state: RefCounted) -> void:
	var wars: Array = BlocAIScript.get_active_ai_wars(state)
	if wars.is_empty():
		return
	_section("Guerras no mundo")
	for w_v: Variant in wars:
		var w: Dictionary = w_v as Dictionary
		_content.add_child(_kit.row("WorldWarRow", str(w.get("name", "")), "", "%+.0f%%" % float(w.get("progress", 0.0))))


static func _dynamic_bloc_button_label(state: RefCounted, catalog: RefCounted, bloc_id: String) -> String:
	match bloc_id:
		"allies":
			return "Aliados"
		"axis":
			return "Eixo"
		"comintern":
			return "Oriental"
		"sovereign_league":
			return "Liga Soberana"
		"pacific_empire":
			return "Pacífico"
		"pole_alpha":
			return "Polo %s" % state.get_pole_leader_name("pole_alpha", catalog)
		"pole_beta":
			return "Polo %s" % state.get_pole_leader_name("pole_beta", catalog)
		_:
			return "Neutro"


static func _stance_pt(stance: String) -> String:
	match stance:
		"allied":
			return "Aliado"
		"friendly":
			return "Amigável"
		"tense":
			return "Tenso"
		"hostile":
			return "Hostil"
		_:
			return "Neutro"
