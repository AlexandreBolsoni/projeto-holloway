class_name FreeCountryPage
extends "res://scenes/ui/kit/era_page.gd"
## País no Modo Livre: caixa, orçamento, recursos, tratados e o que aconteceu no mundo.

signal order_requested(kind: String, args: Array)
signal help_requested()

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
const NationalOpsScript = preload("res://core/free_mode/free_mode_national_ops.gd")
const BudgetBarScript = preload("res://scenes/ui/kit/budget_bar.gd")

const RESOURCES: Array = [["oil", "Petróleo", "petróleo", 22.0], ["ore", "Minério", "minério", 18.0], ["food", "Alimentos", "alimentos", 16.0]]
const STOCK_FULL: float = 60.0
var _st: RefCounted
var _picked: String = "oil"


func refresh(state: RefCounted, audio_mgr: RefCounted = null) -> void:
	_st = state
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_rebuild()


func show_feedback(msg: String) -> void:
	set_message(FreeTextScript.tidy(msg))
	_rebuild()


func open_page(page_id: String) -> void:
	page = page_id
	_message = ""
	_rebuild()


func handle_back() -> bool:
	if page.is_empty():
		return false
	open_page("")
	return true


func _nation() -> Dictionary:
	return _st.nations.get(_st.player_country_id, {}) as Dictionary


func _rebuild() -> void:
	if body == null or _st == null:
		return
	begin(3, _audio_mgr)
	match page:
		"treasury":
			_build_treasury()
		"resources":
			_build_resources()
		"treaties":
			_build_treaties()
		"news":
			_build_news()
		_:
			_build_overview()
	finish()


func _build_overview() -> void:
	var n: Dictionary = _nation()
	var f: Dictionary = NationalOpsScript.preview_player_economy(_st)
	header(str(n.get("name", "Seu país")), "%d de %d territórios" % [_st.get_owned_territories(_st.player_country_id).size(), _st.territories.size()])
	body.add_child(kit.gap(8.0))
	var legit: float = float(n.get("legitimacy", 72.0))
	var top: HBoxContainer = kit.stats([
		[money(float(n.get("treasury", 0.0))), "%s por turno" % signed_money(float(f.get("net_treasury", 0.0))), kit.accent],
		["%.0f%%" % legit, "de legitimidade", kit.danger if legit < 40.0 else kit.ink]
	], 36.0)
	top.name = "FiscalForecastCard"
	var tap: Button = Kit.tap_area("OpenTreasuryButton", "Ver de onde vem e para onde vai o dinheiro")
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func() -> void: open_page("treasury"))
	(top.get_child(0) as Control).add_child(tap)
	body.add_child(top)

	body.add_child(kit.gap(20.0))
	var pillars: VBoxContainer = kit.vbox()
	pillars.name = "PillarsForecastCard"
	body.add_child(pillars)
	for p: Array in [["Aprovação", "approval", 40.0], ["Indústria", "industry", 30.0], ["Pesquisa", "research", 25.0], ["Saúde", "health", 45.0]]:
		var v: float = float(n.get(str(p[1]), 50.0))
		pillars.add_child(kit.bar_row(str(p[0]), v, 100.0, kit.danger if v < float(p[2]) else kit.ink))
	var fear: float = float(n.get("fear", 12.0))
	pillars.add_child(kit.bar_row("Temor", fear, 100.0, kit.danger if fear >= 65.0 else kit.ink))
	if fear >= 65.0:
		body.add_child(kit.gap(8.0))
		body.add_child(kit.alert_row("O mundo teme o seu país. Outras potências podem se unir contra você.", kit.danger))

	var sec: VBoxContainer = kit.section("Orçamento", "arraste para ajustar", 18.0)
	sec.get_child(sec.get_child_count() - 1).queue_free()
	body.add_child(sec)
	var bb: Control = BudgetBarScript.new().setup(kit, _st.budget)
	bb.name = "BudgetBar"
	bb.changed.connect(func(parts: Dictionary) -> void:
		order_requested.emit("budget", [int(parts["defense"]), int(parts["industry"]), int(parts["health"]), int(parts["science"]), float(_st.budget.get("spending_rate", 1.0))])
	)
	body.add_child(bb)
	var rate: float = float(_st.budget.get("spending_rate", 1.0))
	body.add_child(kit.segments([["low", "Economizar"], ["normal", "Normal"], ["high", "Gastar mais"]], "low" if rate < 0.95 else ("high" if rate > 1.05 else "normal"), func(id: String) -> void:
		var b: Dictionary = _st.budget
		order_requested.emit("budget", [int(b.get("defense", 25)), int(b.get("industry", 25)), int(b.get("health", 25)), int(b.get("science", 25)), float({"low": 0.85, "normal": 1.0, "high": 1.2}[id])])
	, "SpendingRate_"))

	body.add_child(kit.gap(20.0))
	body.add_child(kit.rule())
	var treaties: int = _active_treaties().size()
	for r: Array in [
		["OpenResourcesButton", "Recursos e mercado", _resource_hint(), "resources"],
		["OpenTreatiesButton", "Tratados", str(treaties) if treaties > 0 else "Nenhum", "treaties"],
		["OpenNewsButton", "O que aconteceu no mundo", "", "news"]
	]:
		var to: String = str(r[3])
		var b: Button = kit.row(str(r[0]), str(r[1]), "", str(r[2]), func() -> void: open_page(to))
		var val: Label = b.find_child("RowValue", true, false) as Label
		if val != null:
			val.remove_theme_font_override("font")
			val.add_theme_font_size_override("font_size", Kit.px(14.0))
			val.add_theme_color_override("font_color", kit.muted)
		body.add_child(b)
	help_link("CountryHelpButton", func() -> void: help_requested.emit())


func _resource_hint() -> String:
	var stock: Dictionary = _nation().get("stockpile", {}) as Dictionary
	for r: Array in RESOURCES:
		if float(stock.get(str(r[0]), 0.0)) < 10.0:
			return "%s baixo" % r[1]
	return "Em dia"


func _active_treaties() -> Array:
	var out: Array = []
	for t_v: Variant in _st.treaties:
		var t: Dictionary = t_v as Dictionary
		if str(t.get("status", "")) == "active" and [str(t.get("party_a", "")), str(t.get("party_b", ""))].has(_st.player_country_id):
			out.append(t)
	return out


func _build_treasury() -> void:
	var f: Dictionary = NationalOpsScript.preview_player_economy(_st)
	var net: float = float(f.get("net_treasury", 0.0))
	var over: float = float(f.get("overextension", 0.0))
	var back: HBoxContainer = kit.hbox()
	back.add_child(kit.icon_btn("PageBackButton", "voltar", "Voltar", func() -> void: open_page("")))
	body.add_child(back)
	body.add_child(kit.head(money(float(_nation().get("treasury", 0.0))), 64.0, kit.accent))
	body.add_child(kit.note("em caixa. %s %s por turno." % ["Entram" if net >= 0.0 else "Saem", money(absf(net))]))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	for l: Array in [
		["Impostos e territórios", float(f.get("gross_revenue", 0.0))],
		["Tropas, saúde e fábricas", over - float(f.get("upkeep", 0.0))],
		["Custo dos territórios ocupados", -over]
	]:
		if absf(float(l[1])) < 0.05:
			continue
		var r: Button = kit.row("CashLine", str(l[0]), "", signed_money(float(l[1])), Callable(), Color(0, 0, 0, 0), 48.0)
		if float(l[1]) > 0.0:
			(r.find_child("RowValue", true, false) as Label).add_theme_color_override("font_color", kit.accent)
		body.add_child(r)
	body.add_child(kit.gap(10.0))
	var total: HBoxContainer = kit.title_row("Sobra" if net >= 0.0 else "Falta", "", 24.0)
	total.add_child(kit.head(signed_money(net), 26.0, kit.accent if net >= 0.0 else kit.danger))
	body.add_child(total)
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note("A ciência rende %.0f pontos de pesquisa por turno. Você tem %.0f guardados." % [float(f.get("research_points_gain", 0.0)), float(_nation().get("research_points", 0.0))]))
	if net < 0.0:
		body.add_child(kit.gap(8.0))
		body.add_child(kit.note("Economizar no orçamento, pausar fábricas ou ter menos divisões melhora a conta."))


func _build_resources() -> void:
	var stock: Dictionary = _nation().get("stockpile", {}) as Dictionary
	header("Recursos", "%s em caixa" % money(float(_nation().get("treasury", 0.0))), func() -> void: open_page(""))
	body.add_child(kit.gap(8.0))
	body.add_child(kit.rule())
	var level: int = clampi(int(_st.oil_industry_level), 0, 3)
	var change: Dictionary = NationalOpsScript.compute_resource_change(_st, _st.player_country_id)
	for r: Array in RESOURCES:
		var have: float = float(stock.get(str(r[0]), 0.0))
		var made: float = float(change[r[0]])
		var low: bool = have < 10.0
		var v: VBoxContainer = kit.vbox(4.0)
		body.add_child(v)
		v.add_child(kit.gap(8.0))
		var h: HBoxContainer = kit.hbox()
		v.add_child(h)
		h.add_child(kit.body(str(r[1])))
		h.add_child(kit.head("%.0f" % have, 26.0, kit.danger if low else kit.ink))
		v.add_child(kit.bar(have / STOCK_FULL, kit.danger if low else kit.accent))
		v.add_child(kit.note("%s %.0f por turno" % ["Sobram" if made >= 0.0 else "Faltam", absf(made)], 13.0))
		v.add_child(kit.gap(8.0))
		body.add_child(kit.rule())

	body.add_child(kit.section("Refinarias próprias", "nível %d de 3" % level))
	if level >= 3:
		body.add_child(kit.gap(8.0))
		body.add_child(kit.body("No nível máximo: rendem %.0f de petróleo por turno." % NationalOpsScript.OIL_UPGRADE_BONUS[3]))
	else:
		body.add_child(kit.row("UpgradeOilIndustryButton", "Ampliar as refinarias", "Passa de %.0f para %.0f de petróleo por turno" % [NationalOpsScript.OIL_UPGRADE_BONUS[level], NationalOpsScript.OIL_UPGRADE_BONUS[level + 1]], money(NationalOpsScript.OIL_UPGRADE_COSTS[level]), func() -> void: order_requested.emit("oil_industry", [])))

	body.add_child(kit.section("Comprar no mercado"))
	var chosen: Array = RESOURCES[0]
	for r2: Array in RESOURCES:
		var id: String = str(r2[0])
		if id == _picked:
			chosen = r2
		body.add_child(kit.pick_row("FreeMarket_%s" % id, "12 de %s" % r2[2], "", money(float(r2[3])), id == _picked, func() -> void:
			_picked = id
			_rebuild()
		))
	footer.add_child(kit.price_btn("BuyMarketButton", "Comprar %s" % chosen[2], money(float(chosen[3])), func() -> void: order_requested.emit("market", [str(chosen[0])])))


func _build_treaties() -> void:
	header("Tratados", "", func() -> void: open_page(""))
	body.add_child(kit.gap(8.0))
	body.add_child(kit.rule())
	var list: Array = _active_treaties()
	for t_v: Variant in list:
		var t: Dictionary = t_v as Dictionary
		var other: String = str(t.get("party_b", "")) if str(t.get("party_a", "")) == _st.player_country_id else str(t.get("party_a", ""))
		body.add_child(kit.row("TreatyRow", _st.get_nation_name(other), FreeTextScript.treaty_name(t), FreeTextScript.turns(int(t.get("turns_remaining", 1)))))
	body.add_child(kit.gap(14.0))
	body.add_child(kit.note("Toque em um país no mapa para propor ou romper um tratado." if not list.is_empty() else "Nenhum tratado em vigor. Toque em um país no mapa para propor um."))


func _build_news() -> void:
	header("No mundo", "", func() -> void: open_page(""))
	var last: String = ""
	for i: int in range(mini(24, _st.recent_events.size())):
		var d: Array = FreeTextScript.dated(str(_st.recent_events[i]))
		if str(d[0]) != last:
			last = str(d[0])
			body.add_child(kit.section(last, "", 18.0))
		body.add_child(kit.gap(10.0))
		body.add_child(kit.body(str(d[1]), 14.0))
	if _st.recent_events.is_empty():
		body.add_child(kit.gap(14.0))
		body.add_child(kit.note("Nada de importante ainda."))
