class_name HelpBottomSheet
extends "res://scenes/ui/kit/era_modal.gd"
## Como jogar: cada assunto com o nome e uma explicação curta.

signal sheet_closed()


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func open(title_text: String, items: Array) -> void:
	var era: int = clampi(int(_audio_mgr.get("current_era")), 1, 3) if _audio_mgr != null else 1
	_scroll.scroll_vertical = 0
	begin(era)
	header(EraKitScript.pretty(title_text), "", close_sheet)
	(body.find_child("PageBackButton", true, false) as Button).name = "HelpCloseButton"
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	for it_v: Variant in items:
		var it: Dictionary = it_v as Dictionary
		body.add_child(kit.gap(14.0))
		var t: Label = kit.head(str(it.get("title", "")).replace(" & ", " e "), 20.0)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(t)
		body.add_child(kit.gap(2.0))
		body.add_child(kit.note(str(it.get("body", "")), 15.0))
		body.add_child(kit.gap(14.0))
		body.add_child(kit.rule())
	finish()
	show_page()


func close_sheet() -> void:
	if not visible:
		return
	hide_page()
	sheet_closed.emit()


func close() -> void:
	close_sheet()
