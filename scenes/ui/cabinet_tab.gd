class_name CabinetTab
extends "res://scenes/ui/kit/era_page.gd"
## Gabinete: quatro pastas em uma lista. Tocar em uma abre os candidatos daquela pasta.

signal minister_appointed(ministry: String, minister_id: String)
signal help_requested(title: String, items: Array)

const CabinetSystemScript = preload("res://core/cabinet_system.gd")

const MINISTRIES: Array = [
	{"id": "defense", "label": "Defesa", "effect": "no combate", "ask": "Quem comanda as forças armadas?"},
	{"id": "economy", "label": "Economia", "effect": "na receita", "ask": "Quem cuida do dinheiro e das fábricas?"},
	{"id": "health", "label": "Saúde", "effect": "na saúde", "ask": "Quem cuida dos hospitais e do saneamento?"},
	{"id": "science", "label": "Ciência", "effect": "na pesquisa", "ask": "Quem conduz a pesquisa e a inteligência?"}
]
const LOW_LOYALTY: float = 35.0

var _picked: String = ""
var _state_ref: RefCounted
var _catalog_ref: RefCounted


func show_feedback(msg: String) -> void:
	set_message(msg)
	if _state_ref != null:
		refresh(_state_ref, _catalog_ref)


func open_ministry(ministry_id: String) -> void:
	page = ministry_id
	_picked = ""
	_message = ""
	refresh(_state_ref, _catalog_ref)


## Devolve true quando havia uma pasta aberta para fechar.
func handle_back() -> bool:
	if page.is_empty():
		return false
	open_ministry("")
	return true


func refresh(state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	_catalog_ref = catalog
	begin(int(state.era), audio_mgr)
	if page.is_empty():
		_build_list()
	else:
		_build_candidates()
	finish()


func _build_list() -> void:
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(_state_ref, _catalog_ref)
	header("Gabinete", "%s por turno" % money(float(mults.get("total_salary", 0.0))))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.rule())
	for m: Dictionary in MINISTRIES:
		body.add_child(_minister_row(m, mults))
	var ctx: Dictionary = CabinetSystemScript.analyze_global_context(_state_ref, _catalog_ref)
	body.add_child(kit.gap(16.0))
	var now: Label = kit.note(str(ctx.get("summary_pt", "")))
	now.name = "CabinetContextBanner"
	body.add_child(now)
	help_link("CabinetHelpButton", func() -> void: help_requested.emit("Como funciona o Gabinete", []), "Toque em uma pasta para ver candidatos.")


func _minister_row(meta: Dictionary, mults: Dictionary) -> Button:
	var id: String = str(meta["id"])
	var slot: Dictionary = _state_ref.cabinet.get(id, {}) as Dictionary
	var who: Dictionary = _catalog_ref.get_minister_for_era(str(slot.get("minister_id", "")), int(_state_ref.era))
	var loyalty: float = float(slot.get("current_loyalty", 70.0))
	var low: bool = loyalty <= LOW_LOYALTY
	var pct: int = roundi((float(mults.get(id, 1.0)) - 1.0) * 100.0)

	var b: Button = kit.row("SwapMinister_%s" % id, "", "", "")
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.tooltip_text = "Trocar quem cuida da pasta %s" % str(meta["label"])
	b.pressed.connect(func() -> void: open_ministry(id))
	UIFxScript.bind_button(b, _audio_mgr, "click")
	var v: VBoxContainer = b.get_node("RowBox").get_child(0).get_child(0) as VBoxContainer
	v.get_child(0).free()

	var top: HBoxContainer = kit.hbox(6.0)
	v.add_child(top)
	var cap: Label = kit.note(str(meta["label"]))
	cap.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(cap)
	top.add_child(kit.head("%+d%%" % pct, 21.0, kit.accent if pct >= 0 else kit.danger))
	var noun: Label = Kit.label(str(meta["effect"]), 14.0, kit.muted)
	noun.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(noun)

	# Nome comprido diminui até caber na linha.
	var who_name: String = str(who.get("name", "Pasta vaga"))
	var name_units: float = 24.0
	while name_units > 17.0 and kit.font.get_string_size(who_name, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.px(name_units)).x > 344.0 * Kit.U:
		name_units -= 1.0
	var name_l: Label = kit.head(who_name, name_units)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_l)
	v.add_child(kit.body(str(who.get("doctrine_label", "")), 14.0))
	v.add_child(kit.gap(5.0))
	var loy: HBoxContainer = kit.hbox(12.0)
	v.add_child(loy)
	loy.add_child(Kit.label("Lealdade", 13.0, kit.danger if low else kit.muted))
	loy.add_child(kit.bar(loyalty / 100.0, kit.danger if low else kit.ink, 5.0))
	loy.add_child(Kit.label("%.0f" % loyalty, 14.0, kit.danger if low else kit.ink, kit.bold))
	return b


func _build_candidates() -> void:
	var idx: int = 0
	for i: int in range(MINISTRIES.size()):
		if str(MINISTRIES[i]["id"]) == page:
			idx = i
	var meta: Dictionary = MINISTRIES[idx] as Dictionary
	header(str(meta["label"]), "Pasta %d de 4" % (idx + 1), func() -> void: open_ministry(""))
	body.add_child(kit.note(str(meta["ask"])))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	var active: String = str((_state_ref.cabinet.get(page, {}) as Dictionary).get("minister_id", ""))
	if _picked.is_empty():
		_picked = active
	var list: Array = _catalog_ref.get_ministers_by_ministry(page).duplicate()
	list.sort_custom(func(a: Variant, _b: Variant) -> bool: return str((a as Dictionary).get("id", "")) == active)
	var chosen: Dictionary = {}
	for c_v: Variant in list:
		var cid: String = str((c_v as Dictionary).get("id", ""))
		var c: Dictionary = _catalog_ref.get_minister_for_era(cid, int(_state_ref.era))
		if cid == _picked:
			chosen = c
		var pct: int = roundi((clampf(0.75 + 0.005 * float(c.get("competence", 60.0)) + float(c.get("doctrine_bonus", 0.08)), 0.70, 1.40) - 1.0) * 100.0)
		var loyalty: int = int(c.get("loyalty", 70))
		if cid == active:
			loyalty = roundi(float((_state_ref.cabinet.get(page, {}) as Dictionary).get("current_loyalty", 70.0)))
		var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, c)
		var verdict: String = str(fit.get("verdict_id", "balanced"))
		var effects: Array = [["%s %+d%%" % [str(meta["label"]), pct], 1 if pct >= 0 else -1], ["Lealdade %d" % loyalty, 1 if loyalty >= 60 else -1]]
		if verdict != "balanced":
			effects.append(["Ideal agora" if verdict == "ideal" else "Arriscado agora", 1 if verdict == "ideal" else -1])
		body.add_child(kit.pick_row("Candidate_%s" % cid, str(c.get("name", "")), str(c.get("doctrine_label", "")) + (", no cargo" if cid == active else ""), money(float(c.get("salary", 0.0))), cid == _picked, func() -> void:
			_picked = cid
			refresh(_state_ref, _catalog_ref)
		, effects, false, true))
	body.add_child(kit.gap(14.0))
	var about: Label = kit.body(str(chosen.get("bio", "")), 14.0)
	about.name = "MinisterBio_%s" % page
	body.add_child(about)
	var fit2: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, chosen)
	for side: Array in [["pros", kit.ok], ["cons", kit.danger]]:
		var arr: Array = fit2.get(str(side[0]), []) as Array
		if not arr.is_empty():
			body.add_child(kit.gap(6.0))
			body.add_child(kit.body(str(arr[0]), 14.0, side[1] as Color))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.note("O salário é pago a cada turno. Trocar custa $ 15M e 5% de aprovação."))
	if _picked == active:
		footer.add_child(kit.main_btn("NextMinistryButton", "Próxima: %s" % str(MINISTRIES[(idx + 1) % 4]["label"]), func() -> void: open_ministry(str(MINISTRIES[(idx + 1) % 4]["id"]))))
	else:
		var ministry: String = page
		var who: String = _picked
		footer.add_child(kit.price_btn("AppointMinisterButton", "Nomear", "$ 15M", func() -> void:
			page = ""
			_picked = ""
			minister_appointed.emit(ministry, who)
		))
