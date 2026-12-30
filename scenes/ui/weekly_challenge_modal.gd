class_name WeeklyChallengeModal
extends "res://scenes/ui/kit/era_modal.gd"
## Desafio da semana: um cenário curto, igual para todos pela data do aparelho, sem internet.

signal start_weekly_requested()
signal closed()

var _challenge: Dictionary = {}
var _records: Dictionary = {}


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func open_modal(challenge: Dictionary, weekly_records: Dictionary = {}, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_challenge = challenge
	_records = weekly_records
	_message = ""
	_rebuild()
	show_page()


func _rebuild() -> void:
	begin(1, _audio_mgr)
	var h: HBoxContainer = kit.hbox()
	h.custom_minimum_size.y = float(Kit.px(40.0))
	h.add_child(kit.icon_btn("CloseWeeklyChallengeButton", "voltar", "Voltar", func() -> void:
		hide_page()
		closed.emit()
	))
	body.add_child(h)
	var left: int = _days_left()
	var when: Label = kit.note("Desafio da semana, " + ("termina hoje" if left == 0 else ("termina amanhã" if left == 1 else "termina em %d dias" % left)))
	when.name = "WeeklyBadgeLabel"
	body.add_child(when)
	# O ano já aparece na lista; no título ele só repete.
	var title: Label = kit.head(str(_challenge.get("title", "Operação da semana")).get_slice(" (", 0), 40.0)
	title.name = "WeeklyTitleLabel"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)
	body.add_child(kit.gap(6.0))
	body.add_child(kit.body(plain(str(_challenge.get("description", ""))), 16.0))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())
	var rule_def: Dictionary = _challenge.get("modifier", {}) as Dictionary
	body.add_child(kit.fact_row("País", str(_challenge.get("country_name", "Brasil"))))
	body.add_child(kit.fact_row("Ano", str(int(_challenge.get("start_year", 1938)))))
	body.add_child(kit.fact_row("Duração", "%d turnos" % int(_challenge.get("turn_limit", 14))))
	var rule_text: String = str(rule_def.get("label", "Nenhuma"))
	body.add_child(kit.fact_row("Regra especial", rule_text.get_slice(" (", 0), "WeeklyModifierLabel"))
	if rule_text.contains(" ("):
		body.add_child(kit.note(rule_text.get_slice(" (", 1).trim_suffix(")") + "."))
	body.add_child(kit.gap(10.0))
	var why: String = plain(str(rule_def.get("description", "")))
	if not why.is_empty():
		body.add_child(kit.note(why))
		body.add_child(kit.gap(12.0))
	body.add_child(kit.head("Para vencer", 20.0))
	body.add_child(kit.gap(2.0))
	var goal: Label = kit.body(plain(str(_challenge.get("objective_text", ""))))
	goal.name = "WeeklyObjectiveLabel"
	body.add_child(goal)
	var wk: String = str(_challenge.get("week_key", ""))
	if _records.has(wk):
		var rec: Dictionary = _records[wk] as Dictionary
		var code: String = str(rec.get("share_code", ""))
		body.add_child(kit.gap(16.0))
		var best: HBoxContainer = kit.big_stat("%.0f" % float(rec.get("best_score", 0.0)), "seu recorde na semana")
		best.name = "WeeklyRecordPanel"
		body.add_child(best)
		body.add_child(kit.link("CopyWeeklyShareCodeBtn", "Copiar código para desafiar alguém", func() -> void:
			if DisplayServer.get_name() != "headless":
				DisplayServer.clipboard_set(code)
			_message = "Código %s copiado." % code
			_rebuild()
		))
		if not _message.is_empty():
			body.add_child(kit.note(_message))
	footer.add_child(kit.main_btn("StartWeeklyChallengeButton", "Começar o desafio", func() -> void:
		hide_page()
		start_weekly_requested.emit()
	))
	finish()


## O desafio troca na segunda-feira.
static func _days_left() -> int:
	var wd: int = int(Time.get_date_dict_from_system().get("weekday", 0))
	return (7 - wd) % 7
