class_name TurnReportModal
extends "res://scenes/ui/kit/era_modal.gd"
## Relatório do turno: o saldo em destaque, o que mudou e o que pede atenção.

signal closed()

const PHASE_TITLES: Dictionary = {2: "Reconstrução", 3: "Guerra Fria", 4: "Globalização", 5: "Terceira Guerra", 6: "Nova ordem mundial"}


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func _close() -> void:
	hide_page()
	closed.emit()


func _big_title(text: String, units: float = 32.0) -> void:
	var t: Label = kit.head(text, units)
	t.name = "ReportTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)


func show_report(report: Dictionary, state: RefCounted) -> void:
	_scroll.scroll_vertical = 0
	begin(clampi(int(state.era), 1, 3))
	var econ: Dictionary = report.get("economy", {}) as Dictionary
	var bloc: Dictionary = report.get("bloc_ai", {}) as Dictionary
	var crises: Dictionary = report.get("crises", {}) as Dictionary
	var nation: Dictionary = state.nation as Dictionary
	body.add_child(kit.gap(16.0))
	var top: HBoxContainer = kit.hbox(10.0)
	var when: Label = kit.note(_when(report), 15.0)
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(when)
	top.add_child(BrandMarkScript.seal(int(state.era), 54.0))
	body.add_child(top)
	var net: float = float(econ.get("net_treasury", 0.0))
	var big: Label = kit.head(signed_money(net), 74.0, kit.accent if net >= 0.0 else kit.danger)
	big.name = "ReportNet"
	body.add_child(big)
	_big_title(_headline(report, net))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())

	for cr_v: Variant in (report.get("combat_reports", []) as Array):
		var cr: Dictionary = cr_v as Dictionary
		var now: float = float(cr.get("progress", 0.0))
		var step: float = float(cr.get("delta_progress", 0.0))
		body.add_child(kit.change_row(str(cr.get("front_name", "Frente")), "%.0f%%" % (now - step), "%.0f%%" % now, signi(roundi(step))))
	for it: Array in [["industry", "Indústria"], ["research", "Pesquisa"], ["health", "Saúde"], ["sanitation", "Saneamento"]]:
		var d: float = float(econ.get("delta_%s" % str(it[0]), 0.0))
		if absf(d) >= 0.5:
			var v: float = float(nation.get(str(it[0]), 50.0))
			body.add_child(kit.change_row(str(it[1]), "%.0f" % (v - d), "%.0f" % v, signi(roundi(d))))
	var tens: float = float(bloc.get("global_tension", state.global_tension if "global_tension" in state else 0.0))
	var dt: float = float(bloc.get("tension_delta", 0.0))
	if absf(dt) >= 0.5:
		body.add_child(kit.change_row("Tensão mundial", "%.0f" % (tens - dt), "%.0f" % tens, -signi(roundi(dt))))

	var alerts: Array[String] = _alerts(report, crises)
	if not alerts.is_empty():
		body.add_child(kit.gap(20.0))
		for a: String in alerts:
			body.add_child(kit.alert_row(a))
			body.add_child(kit.gap(12.0))

	var news: Array[String] = _news(report, bloc, state)
	if not news.is_empty():
		body.add_child(kit.section("O que aconteceu", "", 16.0))
		for n: String in news:
			body.add_child(kit.gap(10.0))
			body.add_child(kit.body(n))
	body.add_child(kit.gap(14.0))
	body.add_child(kit.note("Entraram %s e saíram %s." % [money(float(econ.get("gross_revenue", 0.0))), money(float(econ.get("upkeep", 0.0)))]))
	footer.add_child(kit.main_btn("ReportOkButton", "Seguir para o próximo turno" if not bool(report.get("era_transition_ready", false)) else "Continuar", _close))
	finish()
	show_page()


## O relatório guarda a data em maiúsculas; aqui ela vira texto corrido.
func _when(report: Dictionary) -> String:
	var d: String = str(report.get("date_label", ""))
	return pretty_date(d) if not d.is_empty() else "Turno %d" % int(report.get("turn", 1))


static func pretty_date(d: String) -> String:
	var re: RegEx = RegEx.create_from_string("(\\d{4})\\s*T(\\d)")
	var m: RegExMatch = re.search(d)
	return Kit.quarter_text(int(m.get_string(1)), int(m.get_string(2))) if m != null else EraKitScript.pretty(d)


## Uma frase que resume o turno, pela ordem do que mais importa.
func _headline(report: Dictionary, net: float) -> String:
	var crises: Dictionary = report.get("crises", {}) as Dictionary
	var trig: Array = crises.get("triggered_crises", []) as Array
	if not trig.is_empty():
		return str((trig[0] as Dictionary).get("title", "Crise nacional"))
	var fights: Array = report.get("combat_reports", []) as Array
	if not fights.is_empty():
		var step: float = float((fights[0] as Dictionary).get("delta_progress", 0.0))
		return "A frente avançou" if step > 0.5 else ("A frente recuou" if step < -0.5 else "A frente não se moveu")
	if not (crises.get("new_warnings", []) as Array).is_empty():
		return "Vem problema por aí"
	if not (report.get("completed_tanks", []) as Array).is_empty():
		return "A fábrica entregou"
	return "O caixa cresceu" if net >= 0.0 else "O caixa encolheu"


func _alerts(report: Dictionary, crises: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for c_v: Variant in (crises.get("triggered_crises", []) as Array):
		out.append("%s: você precisa decidir agora." % str((c_v as Dictionary).get("title", "")))
	for w_v: Variant in (crises.get("new_warnings", []) as Array):
		out.append(plain(str((w_v as Dictionary).get("message", ""))))
	for d_v: Variant in (report.get("defeat_warnings", []) as Array):
		out.append(plain(str(d_v)))
	return out


func _news(report: Dictionary, bloc: Dictionary, state: RefCounted) -> Array[String]:
	var out: Array[String] = []
	for t_v: Variant in (report.get("completed_tanks", []) as Array):
		out.append("Entrou em serviço: %s." % str((t_v as Dictionary).get("name", "novo modelo") if t_v is Dictionary else t_v))
	var points: float = float((report.get("economy", {}) as Dictionary).get("research_points_gain", 0.0))
	if points >= 1.0:
		out.append("A pesquisa rendeu %.0f pontos." % points)
	for f_v: Variant in (bloc.get("opened_fronts", []) as Array):
		out.append("Nova frente aberta: %s." % str((f_v as Dictionary).get("name", "Frente")))
	for p_v: Variant in (report.get("promise_events", []) as Array):
		out.append(plain(str((p_v as Dictionary).get("message", ""))))
	for key: String in ["megaproject", "war_fatigue"]:
		var msg: String = str((report.get(key, {}) as Dictionary).get("message", ""))
		if not msg.is_empty():
			out.append(plain(msg))
	for l_v: Variant in (report.get("loan_repayments", []) as Array):
		out.append(plain(str(l_v)))
	for c_v: Variant in (report.get("combat_reports", []) as Array):
		out.append(plain(str((c_v as Dictionary).get("summary", ""))))
	if bool(report.get("election_triggered", false)):
		out.append("Está na hora da eleição: 3 debates decidem o próximo mandato.")
	if bool(report.get("era_transition_ready", false)) and typeof(state.get("era_legacy")) == TYPE_DICTIONARY:
		var leg: Dictionary = state.get("era_legacy") as Dictionary
		var done: String = "A campanha terminou" if bool(report.get("victory_completed", false)) else "Esta fase da história terminou"
		out.append("%s com %.0f pontos. %d projetos seguem com você." % [done, float(leg.get("final_score", 0.0)), (leg.get("preserved_blueprint_ids", []) as Array).size()])
	return out


func show_era_transition(transition_record: Dictionary, new_era: int) -> void:
	_scroll.scroll_vertical = 0
	begin(clampi(new_era, 1, 3))
	var to_phase: int = int(transition_record.get("to_phase", 0))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.note("Uma nova fase começa", 15.0))
	_big_title(str(PHASE_TITLES.get(to_phase, str(Kit.ERA_TITLES.get(new_era, "Nova era")))), 56.0)
	body.add_child(kit.gap(10.0))
	body.add_child(kit.body(plain(str(transition_record.get("summary", ""))), 16.0))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	if to_phase == 3 or (to_phase == 0 and new_era == 2):
		body.add_child(kit.fact_row("Um bloco segue", str(transition_record.get("pole_alpha_name", ""))))
		body.add_child(kit.fact_row("O outro segue", str(transition_record.get("pole_beta_name", ""))))
		body.add_child(kit.gap(12.0))
		body.add_child(kit.body("Agora dá para espionar outros países pelo mapa, e a pesquisa rende 25% mais."))
	elif to_phase == 5 or (to_phase == 0 and new_era == 3):
		body.add_child(kit.fact_row("Peças novas liberadas", str((transition_record.get("auto_unlocked_modules", []) as Array).size())))
		body.add_child(kit.fact_row("Defesa digital", "%.0f de 100" % float(transition_record.get("starting_cyber_defense", 30.0))))
	footer.add_child(kit.main_btn("ReportOkButton", "Continuar", _close))
	finish()
	show_page()
