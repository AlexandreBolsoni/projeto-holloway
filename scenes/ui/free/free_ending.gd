class_name FreeEnding
extends "res://scenes/ui/ending_epilogue_modal.gd"
## Marco ou queda no Modo Livre. Nos marcos dá para seguir jogando sem data para acabar.

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")


func show_free_ending(ending: Dictionary, legacy: Dictionary, total_territories: int) -> void:
	_scroll.scroll_vertical = 0
	begin(3)
	var won: bool = bool(ending.get("is_victory", true))
	body.add_child(kit.gap(20.0))
	body.add_child(Kit.label("Você chegou a um marco" if won else "Queda histórica", 15.0, kit.accent if won else kit.danger, kit.bold))
	var t: Label = kit.head(FreeTextScript.tidy(str(ending.get("title", "Desfecho"))), 46.0)
	t.name = "FreeEndingTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.note(FreeTextScript.tidy(str(ending.get("subtitle", ""))), 15.0))
	if won:
		body.add_child(_art(3, BrandMarkScript.FREE_MODE_LOOK))
	else:
		body.add_child(kit.gap(12.0))
	var story: Label = kit.body(plain(FreeTextScript.tidy(str(ending.get("narrative", "")))), 16.0)
	story.name = "FreeEndingNarrative"
	body.add_child(story)
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())
	body.add_child(kit.gap(14.0))
	body.add_child(kit.stats([
		["%.0f" % float(ending.get("final_score", 0.0)), "pontos", kit.accent],
		["%d de %d" % [int(ending.get("territories_owned", 1)), total_territories], "territórios"],
		[str(int(ending.get("total_turns", 1))), "turnos"]
	]))
	var path: Array = ending.get("highlights", []) as Array
	if not path.is_empty():
		body.add_child(kit.section("O caminho até aqui"))
		for h_v: Variant in path:
			body.add_child(kit.gap(10.0))
			body.add_child(kit.body(FreeTextScript.tidy(str(h_v))))
	var lesson: String = str(ending.get("lesson", ""))
	if not lesson.is_empty():
		body.add_child(kit.gap(16.0))
		body.add_child(kit.note(FreeTextScript.tidy(lesson)))
	_build_legacy(ending, legacy)
	body.add_child(kit.gap(14.0))
	body.add_child(kit.note("Final novo na Sala de Legado." if bool(legacy.get("newly_unlocked_ending", false)) else "Este final já está na Sala de Legado."))
	var leave: Callable = func() -> void:
		hide_page()
		return_to_title_requested.emit()
	if bool(ending.get("can_continue_sandbox", false)):
		footer.add_child(kit.main_btn("FreeEndingContinueSandboxBtn", "Continuar jogando", func() -> void:
			hide_page()
			continue_endgame_infinite_requested.emit()
		, 20.0, 54.0, "turn_advance"))
		var b: Button = kit.link("FreeEndingMenuBtn", "Voltar ao menu", leave)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		footer.add_child(b)
	else:
		footer.add_child(kit.main_btn("FreeEndingMenuBtn", "Voltar ao menu", leave))
	finish()
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance" if won else "crisis_alert")
	show_page()
