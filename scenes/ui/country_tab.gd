class_name CountryTab
extends "res://scenes/ui/kit/era_page.gd"
## País: resumo e orçamento na primeira tela; caixa, recursos, obras e territórios em telas próprias.

signal budget_updated(defense: int, industry: int, health: int, science: int, spending_rate: float)
signal market_purchase_requested(seller_id: String, resource_key: String)
signal oil_industry_upgrade_requested()
signal occupation_doctrine_changed(country_id: String, doctrine: String)
signal megaproject_start_requested(mp_id: String)
signal megaproject_pause_toggled()
signal export_empire_requested()
signal help_requested(title: String, items: Array)

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")
const BudgetBarScript = preload("res://scenes/ui/kit/budget_bar.gd")

const RESOURCES: Array = [["oil", "Petróleo", "petróleo"], ["ore", "Minério", "minério"], ["food", "Alimentos", "alimentos"]]
const STOCK_FULL: float = 60.0
const MARKET_ROWS: int = 5

var _draft_budget: Dictionary = {"defense": 25, "industry": 25, "health": 25, "science": 25, "spending_rate": 1.0}
var _selected_market_resource: String = "oil"
var _picked_seller: String = ""
var _picked_project: String = ""
var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _fallback_catalog: RefCounted


func refresh(state: RefCounted, catalog: RefCounted = null, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	if catalog != null:
		_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	for k: String in ["defense", "industry", "health", "science"]:
		_draft_budget[k] = int(state.budget.get(k, 25))
	_draft_budget["spending_rate"] = float(state.budget.get("spending_rate", 1.0))
	_rebuild_ui()


func show_feedback(msg: String) -> void:
	set_message(msg)
	_rebuild_ui()


func open_page(page_id: String) -> void:
	page = page_id
	_message = ""
	_picked_seller = ""
	_picked_project = ""
	_rebuild_ui()


func focus_oil_supply() -> void:
	_selected_market_resource = "oil"
	open_page("resources")


## Devolve true quando havia uma tela de dentro aberta para fechar.
func handle_back() -> bool:
	if page.is_empty():
		return false
	open_page("")
	return true


func _back() -> void:
	open_page("")


func _get_active_catalog() -> RefCounted:
	if _catalog_ref != null:
		return _catalog_ref
	if _fallback_catalog == null:
		_fallback_catalog = CatalogLoaderScript.new()
		_fallback_catalog.load_all()
	return _fallback_catalog


## Previsão do próximo turno, sem mexer no estado do jogo.
func compute_live_forecast() -> Dictionary:
	if _state_ref == null:
		return {}
	var cat: RefCounted = _get_active_catalog()
	return EconomySystemScript.preview_turn(_state_ref, cat, CabinetSystemScript.compute_multipliers(_state_ref, cat), _draft_budget)


func _rebuild_ui() -> void:
	if body == null or _state_ref == null:
		return
	begin(int(_state_ref.era), _audio_mgr)
	match page:
		"treasury":
			_build_treasury()
		"resources":
			_build_resources()
		"megaprojects":
			_build_megaprojects()
		"occupied":
			_build_occupied()
		"memory":
			_build_memory()
		_:
			_build_overview()
	finish()


# --- Primeira tela ---------------------------------------------------------------------

func _build_overview() -> void:
	var n: Dictionary = _state_ref.nation
	var cat: RefCounted = _get_active_catalog()
	var f: Dictionary = compute_live_forecast()
	header(str(cat.get_country(_state_ref.player_country_id).get("name", "Seu país")), _state_ref.get_bloc_display_name(_state_ref.player_bloc, cat))
	body.add_child(kit.gap(8.0))
	var net: float = float(f.get("net_treasury", 0.0))
	var approval: float = float(n.get("approval", 50.0))
	var top: HBoxContainer = kit.stats([
		[money(float(n.get("treasury", 0.0))), "%s por turno" % signed_money(net), kit.accent],
		["%.0f%%" % approval, "de aprovação", kit.danger if approval < 40.0 else kit.ink]
	], 36.0)
	top.name = "FiscalForecastCard"
	var tap: Button = Kit.tap_area("OpenTreasuryButton", "Ver de onde vem e para onde vai o dinheiro")
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func() -> void: open_page("treasury"))
	(top.get_child(0) as Control).add_child(tap)
	tap.top_level = false
	body.add_child(top)

	for w_v: Variant in _state_ref.active_warnings:
		var w: Dictionary = w_v as Dictionary
		var left: int = int(w.get("turns_remaining", 1))
		body.add_child(kit.gap(14.0))
		body.add_child(_alert("%s, em %d turno%s. %s" % [EraKitScript.pretty(str(w.get("title", "Alerta"))), left, "" if left == 1 else "s", str(w.get("message", ""))], kit.danger if left <= 1 else kit.warn))

	body.add_child(kit.gap(20.0))
	var pillars: VBoxContainer = kit.vbox()
	pillars.name = "PillarsForecastCard"
	body.add_child(pillars)
	for p: Array in [["Indústria", "industry", 30.0], ["Pesquisa", "research", 25.0], ["Saúde", "health", 45.0], ["Saneamento", "sanitation", 42.0]]:
		var v: float = float(n.get(str(p[1]), 40.0))
		var d: float = float(f.get("delta_%s" % p[1], 0.0))
		var bar_row: HBoxContainer = kit.bar_row(str(p[0]), v, 100.0, kit.danger if v < float(p[2]) else kit.ink)
		bar_row.tooltip_text = ("%+.1f por turno" % d).replace(".", ",")
		pillars.add_child(bar_row)

	var sec: VBoxContainer = kit.section("Orçamento", "arraste para ajustar", 18.0)
	sec.get_child(sec.get_child_count() - 1).queue_free()
	body.add_child(sec)
	var bb: Control = BudgetBarScript.new().setup(kit, _draft_budget)
	bb.name = "BudgetBar"
	bb.changed.connect(func(parts: Dictionary) -> void:
		for k: String in ["defense", "industry", "health", "science"]:
			_draft_budget[k] = int(parts[k])
		_commit_budget()
	)
	body.add_child(bb)
	var rate: float = float(_draft_budget["spending_rate"])
	var cur: String = "low" if rate < 0.95 else ("high" if rate > 1.05 else "normal")
	body.add_child(kit.segments([["low", "Economizar"], ["normal", "Normal"], ["high", "Gastar mais"]], cur, func(id: String) -> void:
		_draft_budget["spending_rate"] = {"low": 0.85, "normal": 1.0, "high": 1.2}[id]
		_commit_budget()
	, "SpendingRate_"))

	body.add_child(kit.gap(20.0))
	body.add_child(kit.rule())
	body.add_child(kit.row("OpenResourcesButton", "Recursos e mercado", "", _resource_hint(f), func() -> void: open_page("resources")))
	body.add_child(kit.row("OpenMegaprojectsButton", "Megaprojetos", "", "1 em obra" if typeof(_state_ref.active_megaproject) == TYPE_DICTIONARY else "Nenhum", func() -> void: open_page("megaprojects")))
	var occ: int = _state_ref.conquered_tributes.size()
	body.add_child(kit.row("OpenOccupiedButton", "Territórios ocupados", "", str(occ) if occ > 0 else "Nenhum", func() -> void: open_page("occupied")))
	if not _state_ref.memory_tags.is_empty() or not _state_ref.campaign_promises.is_empty():
		body.add_child(kit.row("OpenMemoryButton", "Promessas e memória", "", "", func() -> void: open_page("memory")))
	for r: Node in body.get_children():
		if r is Button and r.has_node("RowBox"):
			var val: Label = r.find_child("RowValue", true, false) as Label
			if val != null:
				val.remove_theme_font_override("font")
				val.add_theme_font_size_override("font_size", Kit.px(14.0))
				val.add_theme_color_override("font_color", kit.muted)
	help_link("CountryHelpButton", func() -> void: help_requested.emit("Como funciona o País", []))


func _resource_hint(f: Dictionary) -> String:
	var stock: Dictionary = _state_ref.nation.get("stockpile", {}) as Dictionary
	for r: Array in RESOURCES:
		var have: float = float(stock.get(str(r[0]), 0.0))
		var d: float = float(f.get("%s_delta" % r[0], 0.0))
		if have < 10.0 or (d < 0.0 and have / absf(d) < 4.0):
			return "%s baixo" % r[1]
	return "Em dia"


func _alert(text: String, tint: Color) -> HBoxContainer:
	var h: HBoxContainer = kit.hbox(12.0)
	var ic: TextureRect = Kit.icon("alerta", 24.0, tint)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	h.add_child(kit.body(text, 14.0))
	return h


# --- Caixa -----------------------------------------------------------------------------

func _build_treasury() -> void:
	var f: Dictionary = compute_live_forecast()
	var net: float = float(f.get("net_treasury", 0.0))
	var back: HBoxContainer = kit.hbox()
	back.add_child(kit.icon_btn("PageBackButton", "voltar", "Voltar", _back))
	body.add_child(back)
	body.add_child(kit.head(money(float(_state_ref.nation.get("treasury", 0.0))), 64.0, kit.accent))
	body.add_child(kit.note("em caixa. %s %s por turno." % ["Entram" if net >= 0.0 else "Saem", money(absf(net))]))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	var lines: Array = [
		["Impostos e comércio", float(f.get("base_revenue", 0.0))],
		["Aliança e territórios", float(f.get("outside_revenue", 0.0))],
		["Megaprojetos prontos", float(f.get("megaproject_treasury_bonus", 0.0))],
		["Forças armadas", -float(f.get("military_upkeep", 0.0))],
		["Serviços e indústria", -float(f.get("civil_upkeep", 0.0))],
		["Gabinete", -float(f.get("cabinet_salary", 0.0))],
		["Obras", -float(f.get("megaproject_upkeep", 0.0))],
		["Fábricas de armas", -float(f.get("production_cost", 0.0))],
		["Custo do império", -float(f.get("overextension_cost", 0.0)) - float(f.get("occupation_unrest_cost", 0.0))],
		["Acordos secretos", -float(f.get("secret_pact_fees", 0.0))],
		["Ritmo de gastos", -float(f.get("spending_rate_cost", 0.0))]
	]
	for l: Array in lines:
		if absf(float(l[1])) < 0.05:
			continue
		var r: Button = kit.row("CashLine", str(l[0]), "", signed_money(float(l[1])), Callable(), Color(0, 0, 0, 0), 48.0)
		if float(l[1]) > 0.0:
			(r.find_child("RowValue", true, false) as Label).add_theme_color_override("font_color", kit.accent)
		body.add_child(r)
	body.add_child(kit.gap(10.0))
	var total: HBoxContainer = kit.title_row("Sobra" if net >= 0.0 else "Falta", "", 24.0)
	total.name = "FiscalEquationLabel"
	total.add_child(kit.head(signed_money(net), 26.0, kit.accent if net >= 0.0 else kit.danger))
	body.add_child(total)
	var notes: Array[String] = []
	var war: int = int(_state_ref.war_exhaustion_turns)
	if war > 0:
		notes.append("%d turnos seguidos em guerra%s." % [war, ": o povo está cansado e a aprovação cai" if war > 8 else ""])
	if bool((_state_ref.anti_hegemony_coalition as Dictionary).get("active", false)):
		notes.append("Outros países formaram uma coalizão contra você: sem comércio e com defesa 25% maior.")
	if net < 0.0:
		notes.append("Gastar menos, aposentar veículos antigos ou reduzir divisões melhora a conta.")
	if not notes.is_empty():
		body.add_child(kit.section("Para ficar de olho"))
		for t: String in notes:
			body.add_child(kit.gap(8.0))
			body.add_child(kit.body(t))


# --- Recursos e mercado ------------------------------------------------------------------

func _build_resources() -> void:
	var f: Dictionary = compute_live_forecast()
	var stock: Dictionary = _state_ref.nation.get("stockpile", {}) as Dictionary
	header("Recursos", "%s em caixa" % money(float(_state_ref.nation.get("treasury", 0.0))), _back)
	body.add_child(kit.gap(8.0))
	body.add_child(kit.rule())
	for r: Array in RESOURCES:
		var have: float = float(stock.get(str(r[0]), 0.0))
		var d: float = float(f.get("%s_delta" % r[0], 0.0))
		var turns: int = ceili(have / absf(d)) if d < -0.05 else 99
		var low: bool = have < 10.0 or turns <= 3
		var v: VBoxContainer = kit.vbox(4.0)
		body.add_child(v)
		v.add_child(kit.gap(8.0))
		var h: HBoxContainer = kit.hbox()
		v.add_child(h)
		h.add_child(kit.body(str(r[1])))
		h.add_child(kit.head("%.0f" % have, 26.0, kit.danger if low else kit.ink))
		v.add_child(kit.bar(have / STOCK_FULL, kit.danger if low else kit.accent))
		var foot: HBoxContainer = kit.hbox()
		v.add_child(foot)
		foot.add_child(kit.note(("%+.1f por turno" % d).replace(".", ","), 13.0))
		if turns <= 6:
			foot.add_child(Kit.label("Acaba em %d turno%s" % [turns, "" if turns == 1 else "s"], 13.0, kit.danger if turns <= 3 else kit.warn))
		v.add_child(kit.gap(8.0))
		body.add_child(kit.rule())

	_build_oil_industry()

	var market: VBoxContainer = kit.section("Comprar no mercado", "lote de 12")
	market.name = "GlobalMarketCard"
	body.add_child(market)
	var tabs: Array = []
	for r2: Array in RESOURCES:
		tabs.append([r2[0], r2[1]])
	body.add_child(kit.text_tabs(tabs, _selected_market_resource, func(id: String) -> void:
		_selected_market_resource = id
		_picked_seller = ""
		_rebuild_ui()
	, "MarketTab_"))
	body.add_child(kit.rule())
	var offers: Array = MarketSystemScript.list_offers(_state_ref, _get_active_catalog(), _selected_market_resource)
	var picked: Dictionary = {}
	for i: int in range(mini(MARKET_ROWS, offers.size())):
		var o: Dictionary = offers[i] as Dictionary
		var cid: String = str(o.get("country_id", ""))
		var blocked: bool = bool(o.get("blocked", false))
		var bought: bool = bool(o.get("already_bought_this_turn", false))
		if _picked_seller.is_empty() and not blocked and not bought:
			_picked_seller = cid
		if cid == _picked_seller:
			picked = o
		var detail: String = "Já comprou neste turno" if bought else EraKitScript.pretty(str(o.get("tier_label", ""))).replace(" · ", ", ")
		body.add_child(kit.pick_row("BuyMarket_%s_%s" % [cid, _selected_market_resource], str(o.get("country_name", "")), detail, "" if blocked else money(float(o.get("price", 20.0))), cid == _picked_seller, func() -> void:
			_picked_seller = cid
			_rebuild_ui()
		, [], blocked or bought))
	if offers.is_empty():
		body.add_child(kit.gap(10.0))
		body.add_child(kit.note("Ninguém está vendendo este recurso agora."))
	if not picked.is_empty():
		var seller: String = _picked_seller
		var res: String = _selected_market_resource
		var res_name: String = ""
		for r3: Array in RESOURCES:
			if str(r3[0]) == res:
				res_name = str(r3[2])
		footer.add_child(kit.price_btn("BuyMarketButton", "Comprar %s" % res_name, money(float(picked.get("price", 20.0))), func() -> void:
			_picked_seller = ""
			market_purchase_requested.emit(seller, res)
		))


func _build_oil_industry() -> void:
	var level: int = clampi(int(_state_ref.oil_industry_level), 0, 3)
	var next: Dictionary = EconomySystemScript.get_next_oil_industry_tier(_state_ref)
	var box: VBoxContainer = kit.vbox()
	box.name = "OilIndustryCard"
	body.add_child(box)
	box.add_child(kit.section("Refinarias próprias", "nível %d de 3" % level))
	var now: float = EconomySystemScript.get_oil_industry_bonus(level)
	if next.is_empty():
		box.add_child(kit.gap(8.0))
		box.add_child(kit.body("No nível máximo: rendem %.0f de petróleo por turno." % now))
		return
	var needs: String = "Pede indústria %.0f" % float(next.get("req_industry", 30.0))
	if float(next.get("req_rd", 0.0)) > 0.0:
		needs += " e %.0f de pesquisa" % float(next.get("req_rd", 0.0))
	box.add_child(kit.row("UpgradeOilIndustryButton", str(next.get("name", "")).replace(" & ", " e "), "Passa de %.0f para %.0f de petróleo por turno. %s." % [now, float(next.get("oil_bonus_total", 3.0)), needs], money(float(next.get("cost_treasury", 35.0))), func() -> void: oil_industry_upgrade_requested.emit()))


# --- Megaprojetos ------------------------------------------------------------------------

func _build_megaprojects() -> void:
	header("Megaprojetos", "", _back)
	var act: Dictionary = _state_ref.active_megaproject as Dictionary if typeof(_state_ref.active_megaproject) == TYPE_DICTIONARY else {}
	if not act.is_empty():
		var done: int = int(act.get("turns_invested", 0))
		var total: int = maxi(1, int(act.get("duration_turns", 10)))
		var paused: bool = bool(act.get("paused", false))
		var stalled: bool = bool(act.get("stalled_last_turn", false))
		var box: VBoxContainer = kit.vbox(4.0)
		box.name = "ActiveMegaprojectPanel"
		body.add_child(box)
		box.add_child(kit.gap(6.0))
		box.add_child(kit.note("Obra parada por você" if paused else ("Parada: falta dinheiro ou minério" if stalled else "Em obra")))
		var h: HBoxContainer = kit.hbox(12.0)
		box.add_child(h)
		var nm: Label = kit.body(_clean(str(act.get("name", ""))), 23.0)
		nm.add_theme_font_override("font", kit.font)
		h.add_child(nm)
		h.add_child(kit.head("%d de %d" % [done, total], 21.0, kit.accent))
		box.add_child(kit.bar(float(done) / float(total), kit.danger if stalled else kit.accent))
		box.add_child(kit.note("Custa %s e %.0f de minério por turno." % [money(float(act.get("cost_per_turn_treasury", 10.0))), float(act.get("cost_per_turn_ore", 2.0))]))
		box.add_child(kit.link("TogglePauseMegaprojectBtn", "Retomar a obra" if paused else "Parar sem perder o que já foi feito", func() -> void: megaproject_pause_toggled.emit()))
		(box.get_child(box.get_child_count() - 1) as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var list: VBoxContainer = kit.vbox()
	list.name = "MegaprojectsCard"
	body.add_child(list)
	list.add_child(kit.section("Próximas obras"))
	var phase: int = int(_state_ref.phase_index)
	var chosen: Dictionary = {}
	var finished: Array[String] = []
	for mp_v: Variant in MegaprojectSystemScript.get_available_projects(_state_ref, _get_active_catalog()):
		var mp: Dictionary = mp_v as Dictionary
		var mid: String = str(mp.get("id", ""))
		if bool(mp.get("is_active", false)):
			continue
		if int(mp.get("completed_count", 0)) > 0 and not bool(mp.get("available_to_start", false)):
			finished.append(_clean(str(mp.get("name", mid))))
			continue
		var locked: bool = int(mp.get("min_phase", 1)) > phase
		if _picked_project.is_empty() and not locked:
			_picked_project = mid
		if mid == _picked_project:
			chosen = mp
		var saved: int = int(mp.get("saved_progress", 0))
		var when: String = "Abre na fase %d" % int(mp.get("min_phase", 1)) if locked else ("Faltam %d de %d turnos" % [int(mp.get("duration_turns", 10)) - saved, int(mp.get("duration_turns", 10))] if saved > 0 else "%d turnos. %s" % [int(mp.get("duration_turns", 10)), _clean(str(mp.get("effects_summary", "")))])
		list.add_child(kit.pick_row("StartMegaproject_%s" % mid, _clean(str(mp.get("name", mid))), when, "" if locked or saved > 0 else money(float(mp.get("start_cost_treasury", 15.0))), mid == _picked_project, func() -> void:
			_picked_project = mid
			_rebuild_ui()
		, [], locked))
	if not finished.is_empty():
		body.add_child(kit.section("Prontas"))
		for t: String in finished:
			body.add_child(kit.row("DoneProject", t, "", ""))
	if _state_ref.is_endgame_infinite or typeof(_state_ref.achieved_victory_record) == TYPE_DICTIONARY:
		body.add_child(kit.gap(10.0))
		var ex: Button = kit.link("CountryExportEmpireBtn", "Guardar um resumo do império em arquivo", func() -> void: export_empire_requested.emit())
		ex.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		body.add_child(ex)
	if not chosen.is_empty():
		var go: String = _picked_project
		var saved2: int = int(chosen.get("saved_progress", 0))
		footer.add_child(kit.note("Cada turno de obra custa %s e %.0f de minério.%s" % [money(float(chosen.get("cost_per_turn_treasury", 10.0))), float(chosen.get("cost_per_turn_ore", 2.0)), " A obra atual fica guardada." if not act.is_empty() else ""], 13.0))
		footer.add_child(kit.price_btn("StartMegaprojectButton", "Retomar a obra" if saved2 > 0 else "Começar a obra", "" if saved2 > 0 else money(float(chosen.get("start_cost_treasury", 15.0))), func() -> void:
			_picked_project = ""
			megaproject_start_requested.emit(go)
		))


# --- Territórios ocupados ----------------------------------------------------------------

func _build_occupied() -> void:
	var tr: Dictionary = _state_ref.conquered_tributes
	header("Ocupados", "%d território%s" % [tr.size(), "" if tr.size() == 1 else "s"], _back)
	if tr.is_empty():
		body.add_child(kit.gap(12.0))
		body.add_child(kit.body("Você ainda não ocupa nenhum território. Quando vencer uma frente, a escolha de como administrar aparece aqui."))
		return
	var cat: RefCounted = _get_active_catalog()
	var card: VBoxContainer = kit.vbox()
	card.name = "OccupiedTerritoriesCard"
	body.add_child(card)
	for occ_id: String in tr.keys():
		var t: Dictionary = tr[occ_id] as Dictionary
		var doc: String = str(t.get("doctrine", "cooperative"))
		card.add_child(kit.gap(20.0))
		card.add_child(kit.head(str(cat.get_country(occ_id).get("name", occ_id.to_upper())), 26.0))
		card.add_child(kit.gap(4.0))
		card.add_child(kit.stats([
			[money(float(t.get("treasury", 5.0))), "por turno", kit.accent],
			["+%.0f" % float(t.get("ore", 0.0)), "minério"],
			["+%.0f" % float(t.get("oil", 0.0)), "petróleo"],
			["+%.0f" % float(t.get("food", 0.0)), "alimentos"]
		], 24.0))
		card.add_child(kit.gap(12.0))
		card.add_child(kit.rule())
		card.add_child(kit.pick_row("Doctrine_%s_cooperative" % occ_id, "Cooperar", "Rende 30% dos recursos e não prende tropas", "", doc == "cooperative", func() -> void: occupation_doctrine_changed.emit(occ_id, "cooperative")))
		card.add_child(kit.pick_row("Doctrine_%s_extractive" % occ_id, "Extrair", "Rende 70%, mas exige uma divisão livre vigiando", "", doc == "extractive", func() -> void: occupation_doctrine_changed.emit(occ_id, "extractive")))


# --- Promessas e memória -----------------------------------------------------------------

func _build_memory() -> void:
	header("Promessas", "", _back)
	if _state_ref.campaign_promises.is_empty() and _state_ref.memory_tags.is_empty():
		body.add_child(kit.gap(12.0))
		body.add_child(kit.note("Nenhuma promessa em aberto."))
	if not _state_ref.campaign_promises.is_empty():
		body.add_child(kit.section("O que você prometeu"))
		for p_v: Variant in _state_ref.campaign_promises:
			var p: Dictionary = p_v as Dictionary
			var st: String = str(p.get("status", "active"))
			var r: Button = kit.row("PromiseRow", str(p.get("title", "")), "Cumprida: +8% de aprovação e $ 20M" if st == "fulfilled" else ("Quebrada: 10% a menos de aprovação" if st == "broken" else "Prazo: até o 4º turno"), "", Callable(), kit.ok if st == "fulfilled" else (kit.danger if st == "broken" else kit.ink))
			body.add_child(r)
	if not _state_ref.memory_tags.is_empty():
		var mem: VBoxContainer = kit.vbox()
		mem.name = "HistoricalMemoryCard"
		body.add_child(mem)
		mem.add_child(kit.section("O que o mundo lembra"))
		for tag_v: Variant in _state_ref.memory_tags:
			var led: Dictionary = _state_ref.memory_ledger.get(str(tag_v), {}) as Dictionary
			var who: String = str(led.get("minister_name", ""))
			var when: String = str(led.get("recorded_date", ""))
			mem.add_child(kit.row("MemoryRow", str(led.get("treaty_name", tag_v)), when + ((", " if not when.is_empty() else "") + who if not who.is_empty() else ""), ""))


static func _clean(t: String) -> String:
	return t.replace(" & ", " e ").replace(" · ", ", ").replace("/T", " por turno").replace(" ao concluir", "").strip_edges()


func _commit_budget() -> void:
	budget_updated.emit(int(_draft_budget["defense"]), int(_draft_budget["industry"]), int(_draft_budget["health"]), int(_draft_budget["science"]), float(_draft_budget["spending_rate"]))
