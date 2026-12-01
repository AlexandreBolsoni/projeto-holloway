class_name TurnReportModal
extends ColorRect

signal closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _margin: MarginContainer
var _card: PanelContainer
var _title_lbl: Label
var _body_lbl: Label
var _ok_btn: Button
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.86)
	visible = false

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 48)
	_margin.add_theme_constant_override("margin_bottom", 48)
	add_child(_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	_margin.add_child(vcenter)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 26, 26, 0.96))
	vcenter.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	_card.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 38)
	vbox.add_child(_title_lbl)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.10)
	vbox.add_child(hair)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_body_lbl = Label.new()
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 27)
	scroll.add_child(_body_lbl)

	_ok_btn = Button.new()
	_ok_btn.text = "CONFIRMAR RELATÓRIO"
	_ok_btn.custom_minimum_size = Vector2(0, 128)
	_ok_btn.add_theme_font_size_override("font_size", 30)
	IconRegistryScript.apply_button_icon(_ok_btn, "check", Color("#0D1014"))
	_ok_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	UIFxScript.bind_button(_ok_btn)
	vbox.add_child(_ok_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func _apply_era_theme(era: int) -> void:
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 44 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 44 + bot_in)

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.90, pal["accent"] as Color))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")
	_title_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	_body_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
		_ok_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_ok_btn, era, Color(0, 0, 0, 0), true, 24, 18, 16)


func show_report(report: Dictionary, state: RefCounted) -> void:
	_apply_era_theme(state.era)
	var econ: Dictionary = report.get("economy", {}) as Dictionary
	var bloc: Dictionary = report.get("bloc_ai", {}) as Dictionary
	var crises: Dictionary = report.get("crises", {}) as Dictionary
	var combat_reports: Array = report.get("combat_reports", []) as Array
	var completed_tanks: Array = report.get("completed_tanks", []) as Array
	var promise_events: Array = report.get("promise_events", []) as Array
	var mp_rep: Dictionary = report.get("megaproject", {}) as Dictionary
	var wf_rep: Dictionary = report.get("war_fatigue", {}) as Dictionary

	_title_lbl.text = "RELATÓRIO DO TURNO %d · %s" % [int(report.get("turn", 1)), str(report.get("date_label", ""))]

	var lines: Array[String] = []
	lines.append("ECONOMIA & PILARES")
	var rev_v: float = float(econ.get("gross_revenue", 0.0))
	var upk_v: float = float(econ.get("upkeep", 0.0))
	var net_v: float = float(econ.get("net_treasury", 0.0))
	lines.append("• Receita: +$ %.1fM | Manutenção: -$ %.1fM | Saldo: %s$ %.1fM" % [
		rev_v,
		upk_v,
		"+" if net_v >= 0.0 else "-",
		absf(net_v)
	])
	lines.append("• Saúde: %+.1f | Saneamento: %+.1f | Indústria: %+.1f | Pesquisa: %+.1f (+%.0f P&D)" % [
		float(econ.get("delta_health", 0.0)),
		float(econ.get("delta_sanitation", 0.0)),
		float(econ.get("delta_industry", 0.0)),
		float(econ.get("delta_research", 0.0)),
		float(econ.get("research_points_gain", 0.0))
	])

	if not promise_events.is_empty():
		lines.append("\nCOMPROMISSOS DE CAMPANHA")
		for pe_var: Variant in promise_events:
			var pe: Dictionary = pe_var as Dictionary
			lines.append("• %s" % str(pe.get("message", "")))

	if not completed_tanks.is_empty():
		lines.append("\nPRODUÇÃO DE ARMAMENTOS CONCLUÍDA")
		for t_var: Variant in completed_tanks:
			lines.append("• Novo esquadrão/batalhão entregue: %s" % str(t_var))

	var mp_msg: String = str(mp_rep.get("message", ""))
	if not mp_msg.is_empty():
		lines.append("\nMEGAPROJETO NACIONAL")
		lines.append("• %s" % mp_msg)

	var wf_msg: String = str(wf_rep.get("message", ""))
	if not wf_msg.is_empty():
		lines.append("\nFADIGA DE GUERRA")
		lines.append("• %s" % wf_msg)

	if bool(report.get("election_triggered", false)):
		lines.append("\nCONVOCAÇÃO ELEITORAL")
		lines.append("• Urnas abertas para o Pleito Nacional Periódico (3 debates estratégicos)!")

	lines.append("\nGEOPOLÍTICA & TENSÃO GLOBAL")
	lines.append("• Tensão Global: %.1f/100 (%+.1f)" % [
		float(bloc.get("global_tension", state.global_tension)),
		float(bloc.get("tension_delta", 0.0))
	])
	var opened_fronts: Array = bloc.get("opened_fronts", []) as Array
	for of_var: Variant in opened_fronts:
		var of: Dictionary = of_var as Dictionary
		lines.append("• NOVA FRENTE ABERTA: %s (%d divisão(ões) alocada(s))." % [
			str(of.get("name", "Frente")),
			int(of.get("player_divisions_assigned", 0))
		])

	if not combat_reports.is_empty():
		lines.append("\nRELATÓRIO DE FRENTES ATIVAS")
		for cr_var: Variant in combat_reports:
			var cr: Dictionary = cr_var as Dictionary
			lines.append("• %s" % str(cr.get("summary", "")))

	var new_w: Array = crises.get("new_warnings", []) as Array
	if not new_w.is_empty():
		lines.append("\nALERTAS PRÉVIOS (2 TURNOS PARA CONTER)")
		for nw_var: Variant in new_w:
			var nw: Dictionary = nw_var as Dictionary
			lines.append("• %s: %s" % [str(nw.get("title", "")), str(nw.get("message", ""))])

	var trig_c: Array = crises.get("triggered_crises", []) as Array
	if not trig_c.is_empty():
		lines.append("\nCRISES ATIVADAS NESTE TRIMESTRE")
		for tc_var: Variant in trig_c:
			var tc: Dictionary = tc_var as Dictionary
			lines.append("• %s (requer decisão imediata)." % str(tc.get("title", "")))

	var loan_reps: Array = report.get("loan_repayments", []) as Array
	if not loan_reps.is_empty():
		lines.append("\n CRÉDITOS INTERNACIONAIS RECEBIDOS")
		for lr_var: Variant in loan_reps:
			lines.append("• %s" % str(lr_var))

	var def_warns: Array = report.get("defeat_warnings", []) as Array
	if not def_warns.is_empty():
		lines.append("\nALERTAS DE ESTABILIDADE DO ESTADO")
		for dw_var: Variant in def_warns:
			lines.append("• %s" % str(dw_var))

	if bool(report.get("era_transition_ready", false)) and typeof(state.era_legacy) == TYPE_DICTIONARY:
		var leg: Dictionary = state.era_legacy as Dictionary
		if bool(report.get("victory_completed", false)):
			lines.append("\nCAMPANHA HISTÓRICA CONCLUÍDA (%d TURNOS)!" % state.total_turns_elapsed)
		else:
			lines.append("\nFASE %d CONCLUÍDA — PRONTO PARA A PRÓXIMA FASE HISTÓRICA" % state.phase_index)
		lines.append("• Pontuação Nacional: %.1f | Doutrina: %s | Projetos Preservados: %d" % [
			float(leg.get("final_score", 0.0)),
			str(leg.get("dominant_doctrine", "")),
			(leg.get("preserved_blueprint_ids", []) as Array).size()
		])

	lines.append("\nAutosave local gravado em user://saves/autosave.json.")
	_body_lbl.text = "\n".join(PackedStringArray(lines))
	visible = true


func show_era_transition(transition_record: Dictionary, new_era: int) -> void:
	_apply_era_theme(new_era)
	var era_pal: Dictionary = HollowayThemeScript.get_era_palette(new_era)
	var to_phase: int = int(transition_record.get("to_phase", 0))
	var phase_titles: Dictionary = {
		2: "PAZ I · RECONSTRUÇÃO & DIPLOMACIA",
		3: "GUERRA FRIA · CORTINA & ÁTOMO",
		4: "PAZ II · GLOBALIZAÇÃO, CHIPS & IA",
		5: "3ª GUERRA MUNDIAL · MALHA & ÓRBITA",
		6: "NOVA ORDEM GLOBAL (2035+ INFINITO)"
	}
	var hdr_title: String = str(phase_titles.get(to_phase, str(era_pal["era_name"]).to_upper()))
	_title_lbl.text = "TRANSIÇÃO HISTÓRICA · %s" % hdr_title

	var lines: Array[String] = []
	lines.append(str(transition_record.get("summary", "")))
	if to_phase == 3 or (to_phase == 0 and new_era == 2):
		lines.append("\nNOVOS POLOS DA ERA CORTINA & ÁTOMO:")
		lines.append("• Polo Alfa: liderado por %s" % str(transition_record.get("pole_alpha_name", "Alfa")))
		lines.append("• Polo Beta: liderado por %s" % str(transition_record.get("pole_beta_name", "Beta")))
		lines.append("• Operações de Espionagem liberadas na aba Mapa e P&D acelerado (+25%).")
	elif to_phase == 5 or (to_phase == 0 and new_era == 3):
		var mods: Array = transition_record.get("auto_unlocked_modules", []) as Array
		lines.append("\nSALTO PARA MALHA & ÓRBITA:")
		lines.append("• Módulos de vanguarda liberados pelo legado de P&D: %d" % mods.size())
		lines.append("• Defesa Cibernética inicial: %.0f/100" % float(transition_record.get("starting_cyber_defense", 30.0)))
	lines.append("\nCampanha salva localmente em user://saves/autosave.json.")
	_body_lbl.text = "\n".join(PackedStringArray(lines))
	visible = true
