class_name CabinetFormationScreen
extends "res://scenes/ui/kit/era_modal.gd"
## Formação do gabinete: quatro pastas, um ministro para cada uma, sem custo na posse.

signal cabinet_confirmed(final_state: RefCounted)

const CabinetSystemScript = preload("res://core/cabinet_system.gd")

const MINISTRIES: Array = [["defense", "Defesa"], ["economy", "Economia"], ["health", "Saúde"], ["science", "Ciência"]]

var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _active_ministry: String = "defense"
var _selections: Dictionary = {}
var _free_mode_2026: bool = false


func start_for_state(campaign_state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null, free_mode_2026: bool = false) -> void:
	_state_ref = campaign_state
	_catalog_ref = catalog
	_audio_mgr = audio_mgr
	_free_mode_2026 = free_mode_2026
	_active_ministry = "defense"
	_selections = {"defense": "", "economy": "", "health": "", "science": ""}
	_scroll.scroll_vertical = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	fit_safe_area()
	_rebuild()


func select_recommended_for_all() -> void:
	if _state_ref == null or _catalog_ref == null:
		return
	for m: Array in MINISTRIES:
		var best_id: String = ""
		var best: int = -1
		for raw_c: Variant in _catalog_ref.get_ministers_by_ministry(str(m[0])):
			var cid: String = str((raw_c as Dictionary).get("id", ""))
			var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, _catalog_ref.get_minister_for_era(cid, _state_ref.era))
			if int(fit.get("fit_score", 0)) > best:
				best = int(fit.get("fit_score", 0))
				best_id = cid
		_selections[str(m[0])] = best_id
	_rebuild()


func get_selected_count() -> int:
	return _selections.values().filter(func(v: Variant) -> bool: return not str(v).is_empty()).size()


func _rebuild() -> void:
	if _state_ref == null or _catalog_ref == null:
		return
	var era: int = 3 if _free_mode_2026 else clampi(int(_state_ref.era), 1, 3)
	begin(era)
	body.add_child(kit.gap(14.0))
	body.add_child(kit.note(str(_catalog_ref.get_country(_state_ref.player_country_id).get("name", "")), 15.0))
	body.add_child(kit.title_row("Monte seu gabinete", "%d de 4" % get_selected_count(), 40.0))
	var ctx: Dictionary = CabinetSystemScript.analyze_global_context(_state_ref, _catalog_ref)
	var now: Label = kit.note(str(ctx.get("summary_pt", "")), 14.0)
	now.name = "GlobalContextPanel"
	now.mouse_filter = Control.MOUSE_FILTER_PASS
	body.add_child(kit.gap(6.0))
	body.add_child(now)
	body.add_child(kit.gap(8.0))
	body.add_child(kit.text_tabs(MINISTRIES, _active_ministry, _open_ministry, "FormMinistryTab_"))
	body.add_child(kit.rule())

	var picked: String = str(_selections.get(_active_ministry, ""))
	var label: String = _label_of(_active_ministry)
	var chosen: Dictionary = {}
	for raw_c: Variant in _catalog_ref.get_ministers_by_ministry(_active_ministry):
		var cid: String = str((raw_c as Dictionary).get("id", ""))
		var c: Dictionary = _catalog_ref.get_minister_for_era(cid, era)
		if cid == picked:
			chosen = c
		var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, c)
		var pct: int = roundi((clampf(0.75 + 0.005 * float(c.get("competence", 70.0)) + float(c.get("doctrine_bonus", 0.08)), 0.70, 1.40) - 1.0) * 100.0)
		var loyalty: int = int(c.get("loyalty", 70))
		var effects: Array = [["%s %+d%%" % [label, pct], 1 if pct >= 0 else -1], ["Lealdade %d" % loyalty, 1 if loyalty >= 60 else -1]]
		var verdict: String = str(fit.get("verdict_id", "balanced"))
		if verdict != "balanced":
			effects.append(["Ideal agora" if verdict == "ideal" else "Arriscado agora", 1 if verdict == "ideal" else -1])
		body.add_child(kit.pick_row("CandidateCard_%s" % cid, str(c.get("name", "")), str(c.get("doctrine_label", "")), money(float(c.get("salary", 0.0))), cid == picked, func() -> void:
			_selections[_active_ministry] = cid
			_rebuild()
		, effects, false, true))
	if not chosen.is_empty():
		body.add_child(kit.gap(14.0))
		body.add_child(kit.body(str(chosen.get("bio", "")), 14.0))
		var fit2: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, chosen)
		for side: Array in [["pros", kit.ok], ["cons", kit.danger]]:
			var arr: Array = fit2.get(str(side[0]), []) as Array
			if not arr.is_empty():
				body.add_child(kit.gap(6.0))
				body.add_child(kit.body(plain(str(arr[0])), 14.0, side[1] as Color))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note("O salário sai do caixa a cada turno. Na posse, escolher é de graça."))

	var left: String = _next_empty()
	if left.is_empty():
		footer.add_child(kit.main_btn("ConfirmCabinetFormationButton", "Assumir o governo", _on_confirm_pressed, 20.0, 54.0, "turn_advance"))
	elif left == _active_ministry:
		var b: Button = kit.main_btn("NextMinistryButton", "Escolha quem cuida da pasta", func() -> void: pass)
		b.disabled = true
		b.add_theme_color_override("font_disabled_color", kit.muted)
		b.add_theme_stylebox_override("disabled", Kit.flat_box(kit.elevated, 99.0 if era == 2 else 2.0))
		footer.add_child(b)
	else:
		footer.add_child(kit.main_btn("NextMinistryButton", "Próxima: %s" % _label_of(left), func() -> void: _open_ministry(left)))
	var auto: Button = kit.link("AutoPickRecommendedCabinetButton", "Escolher por mim", select_recommended_for_all)
	auto.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.add_child(auto)
	finish()


func _open_ministry(id: String) -> void:
	_active_ministry = id
	_scroll.scroll_vertical = 0
	_rebuild()


func _label_of(id: String) -> String:
	for m: Array in MINISTRIES:
		if str(m[0]) == id:
			return str(m[1])
	return ""


func _next_empty() -> String:
	for m: Array in MINISTRIES:
		if str(_selections.get(str(m[0]), "")).is_empty():
			return str(m[0])
	return ""


func _on_confirm_pressed() -> void:
	if _state_ref == null or _catalog_ref == null or get_selected_count() < 4:
		return
	var res: Dictionary = CabinetSystemScript.appoint_initial_cabinet(_state_ref, _catalog_ref, _selections)
	if bool(res.get("ok", false)):
		hide_page()
		cabinet_confirmed.emit(_state_ref)
