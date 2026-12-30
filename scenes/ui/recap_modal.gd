class_name RecapModal
extends "res://scenes/ui/kit/era_modal.gd"
## "Anteriormente": três frases do que estava acontecendo, ao retomar uma partida.

signal continue_pressed()

const TurnReport = preload("res://scenes/ui/turn_report_modal.gd")


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func show_recap(recap: Dictionary, era: int = 1) -> void:
	if recap.is_empty():
		return
	begin(clampi(int(recap.get("era", era)), 1, 3))
	body.add_child(kit.gap(44.0))
	var when: Label = kit.note(TurnReport.pretty_date(str(recap.get("subtitle", ""))), 15.0)
	when.name = "RecapMetaLabel"
	body.add_child(when)
	var t: Label = kit.head("Anteriormente: %s" % str(recap.get("country_name", "sua nação")), 42.0)
	t.name = "RecapTitleLabel"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(26.0))
	var box: VBoxContainer = kit.vbox(24.0)
	box.name = "RecapSentencesBox"
	body.add_child(box)
	var n: int = 0
	for s_v: Variant in (recap.get("sentences", []) as Array):
		n += 1
		var h: HBoxContainer = kit.hbox(16.0)
		var num: Label = kit.head(str(n), 28.0, kit.accent)
		num.custom_minimum_size.x = float(Kit.px(18.0))
		num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(num)
		var l: Label = kit.body(plain(str(s_v)), 17.0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		box.add_child(h)
	footer.add_child(kit.main_btn("RecapContinueButton", "Voltar ao comando", func() -> void:
		hide_page()
		continue_pressed.emit()
	))
	finish()
	show_page()
