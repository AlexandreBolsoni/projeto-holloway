class_name FleetList
extends RefCounted
## Produção em andamento e modelos em serviço, usados pela Oficina e pelo painel de forças.
## Tocar em um modelo abre as ações dele ali mesmo.

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")

const TYPE_NAMES: Dictionary = {"tank": "Tanque", "aircraft": "Avião", "helicopter": "Helicóptero", "ship": "Navio"}


static func orders_of(state: RefCounted, vtype: String = "") -> Array:
	return state.production_queue.filter(func(o: Variant) -> bool: return vtype.is_empty() or str((o as Dictionary).get("vehicle_type", "tank")) == vtype)


static func models_of(state: RefCounted, vtype: String = "", archived: bool = false) -> Array:
	return state.blueprints.filter(func(b: Variant) -> bool:
		var bp: Dictionary = b as Dictionary
		return (vtype.is_empty() or str(bp.get("vehicle_type", "tank")) == vtype) and bool(bp.get("archived", false)) == archived
	)


## do: ações por nome: pause(id), cancel(id).
static func add_orders(box: VBoxContainer, kit: RefCounted, state: RefCounted, vtype: String, do: Dictionary) -> void:
	for o_v: Variant in orders_of(state, vtype):
		var o: Dictionary = o_v as Dictionary
		var id: String = str(o.get("id", ""))
		var paused: bool = bool(o.get("paused", false))
		var total: int = maxi(1, int(o.get("total_turns", 2)))
		var left: int = clampi(int(o.get("turns_remaining", 1)), 1, total)
		var ratio: float = clampf((float(total - left) + 0.35) / float(total), 0.0, 1.0)
		var v: VBoxContainer = kit.vbox(4.0)
		v.name = "ProductionOrderCard_%s" % id
		box.add_child(v)
		v.add_child(kit.gap(8.0))
		var h: HBoxContainer = kit.hbox(12.0)
		v.add_child(h)
		var c: VBoxContainer = kit.vbox(1.0)
		h.add_child(c)
		c.add_child(kit.body(str(o.get("blueprint_name", "Projeto"))))
		c.add_child(kit.note("Parado, sem gastar" if paused else ("Chega no próximo turno" if left == 1 else "Chega em %d turnos" % left) + ", %s por turno" % CurrencyFormatterScript.fmt(float(o.get("cost_per_turn", 0.0))), 13.0))
		h.add_child(kit.head("%d%%" % roundi(ratio * 100.0), 21.0, kit.muted if paused else kit.ink))
		v.add_child(kit.bar(ratio, kit.muted if paused else kit.accent))
		var acts: HBoxContainer = kit.hbox(22.0)
		v.add_child(acts)
		acts.add_child(kit.link("PauseOrderBtn_%s" % id, "Continuar" if paused else "Pausar", func() -> void: (do["pause"] as Callable).call(id)))
		acts.add_child(kit.link("CancelOrderBtn_%s" % id, "Cancelar e receber 60%", func() -> void: (do["cancel"] as Callable).call(id), kit.muted))
		box.add_child(kit.rule())


## do: open(id), produce(id), retire(id), sell(id) e, na Oficina, archive(id, bool) e auto(id, ligado, ritmo, quantidade).
static func add_models(box: VBoxContainer, kit: RefCounted, state: RefCounted, models: Array, opened: String, do: Dictionary, show_type: bool) -> void:
	for bp_v: Variant in models:
		var bp: Dictionary = bp_v as Dictionary
		var id: String = str(bp.get("id", ""))
		var archived: bool = bool(bp.get("archived", false))
		var units: int = int(bp.get("units_in_service", 0))
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		var dep: float = state.get_era_deprecation_factor(int(bp.get("era_designed", 1)))
		var detail: String = (str(TYPE_NAMES.get(str(bp.get("vehicle_type", "tank")), "Tanque")) + ", " if show_type else "") + "poder %.0f" % float(stats.get("combat_score", 0.0))
		if dep < 1.0:
			detail += ". Ficou antigo: rende %.0f%%" % (dep * 100.0)
		box.add_child(kit.row("BlueprintCard_%s" % id, str(bp.get("name", "")), detail, str(units), func() -> void: (do["open"] as Callable).call("" if opened == id else id)))
		if opened != id:
			continue
		var acts: HFlowContainer = HFlowContainer.new()
		acts.name = "BlueprintActions_%s" % id
		acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		acts.add_theme_constant_override("h_separation", Kit.px(22.0))
		box.add_child(acts)
		if not archived:
			var cost: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(stats)
			var price: float = float(cost.get("total_treasury_cost", 0.0))
			acts.add_child(kit.link("ProduceBtn_%s" % id, "Produzir por %s" % CurrencyFormatterScript.fmt(price), func() -> void: (do["produce"] as Callable).call(id), kit.accent))
		if units > 0:
			acts.add_child(kit.link("RetireUnitBtn_%s" % id, "Aposentar um", func() -> void: (do["retire"] as Callable).call(id)))
			acts.add_child(kit.link("ExportUnitBtn_%s" % id, "Vender um", func() -> void: (do["sell"] as Callable).call(id)))
		if do.has("archive"):
			acts.add_child(kit.link("ArchiveBlueprintBtn_%s" % id, "Trazer de volta" if archived else "Arquivar", func() -> void: (do["archive"] as Callable).call(id, not archived), kit.muted))
		if do.has("auto") and not archived:
			var rule: Dictionary = ProductionPlannerScript.get_auto_rule(state, id)
			var on: bool = bool(rule.get("enabled", false))
			var cadence: String = str(rule.get("cadence", "quarterly"))
			var qty: int = clampi(int(rule.get("quantity", 1)), 1, 4)
			box.add_child(kit.check_row("AutoProdToggleBtn_%s" % id, "Produzir sozinho", "Encomenda mais sem você pedir", on, func(v: bool) -> void: (do["auto"] as Callable).call(id, v, cadence, qty)))
			if on:
				var weekly: bool = cadence == "weekly"
				box.add_child(kit.row("AutoProdCadenceBtn_%s" % id, "De quanto em quanto tempo", "", "Toda semana" if weekly else "Todo turno", func() -> void: (do["auto"] as Callable).call(id, true, "quarterly" if weekly else "weekly", qty)))
				box.add_child(kit.row("AutoProdQtyBtn_%s" % id, "Quantos por vez", "", str(qty), func() -> void: (do["auto"] as Callable).call(id, true, cadence, (qty % 4) + 1)))
		else:
			box.add_child(kit.rule())
