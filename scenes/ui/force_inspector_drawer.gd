class_name ForceInspectorDrawer
extends "res://scenes/ui/kit/era_page.gd"
## Painel de forças, aberto pelo contador da direita do mapa: tropas, veículos de cada tipo e inteligência.
## O contador continua à mão na beira direita para trocar de força com um toque.

signal produce_blueprint_requested(blueprint_id: String)
signal pause_order_requested(order_id: String)
signal cancel_order_requested(order_id: String)
signal retire_units_requested(blueprint_id: String, quantity: int)
signal export_units_requested(blueprint_id: String, quantity: int)
signal mobilize_division_requested()
signal recruit_branch_requested(branch: String)
signal convert_branch_requested(source_branch: String, target_branch: String)
signal demobilize_branch_requested(branch: String)
signal mobilization_posture_requested(posture: String)
signal intelligence_invested(message: String)
signal auto_recruit_changed(enabled: bool, target_divisions: int)
signal open_workshop_requested(vehicle_type: String)
signal closed()

const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const FirepowerSystemScript = preload("res://core/firepower_system.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const FleetListScript = preload("res://scenes/ui/kit/fleet_list.gd")
const ForceRailScript = preload("res://scenes/ui/kit/force_rail.gd")

const CATEGORIES: Dictionary = {
	"troops": ["Tropas", ""],
	"tank": ["Tanques", "tanques em serviço"],
	"aircraft": ["Aviões", "aviões em serviço"],
	"helicopter": ["Helicópteros", "helicópteros em serviço"],
	"ship": ["Navios", "navios em serviço"],
	"intel": ["Inteligência", ""]
}
const BRANCHES: Array = [
	["infantry", "Infantaria", "12 mil soldados, pronta em 1 turno"],
	["armored", "Blindada", "14 mil soldados e 2 lotes de tanques, 2 turnos"],
	["air", "Ala aérea", "3,5 mil pessoas e 3 lotes de aeronaves, 2 turnos"],
	["naval", "Esquadra", "2,8 mil marinheiros e 2 lotes de navios, 2 turnos"]
]
const BRANCH_OF: Dictionary = {"tank": "armored", "aircraft": "air", "helicopter": "air", "ship": "naval"}

var _active_category: String = "troops"
var _opened: String = ""
var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _rail: PanelContainer
var _rail_box: Control


func _ready() -> void:
	super._ready()
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_rail_box = Control.new()
	_rail_box.name = "RailBox"
	_rail_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rail_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rail_box)
	_rail = ForceRailScript.new("InspectorRailBtn_")
	_rail.name = "InspectorRail"
	_rail.force_pressed.connect(_switch_to)
	_rail_box.add_child(_rail)
	resized.connect(_layout_rail)


func _layout_rail() -> void:
	if _rail == null or size.y < 200.0:
		return
	var top: float = HollowayThemeScript.get_safe_area_top_inset(size.y)
	_col.offset_top = top
	_col.offset_right = -(float(ForceRailScript.WIDTH) + 2.0) * Kit.U
	_rail_box.offset_top = top + 70.0 * Kit.U
	_rail.call("fit_to", Vector2(size.x, size.y - _rail_box.offset_top))


func open_for_category(category: String, state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_active_category = category if CATEGORIES.has(category) else "troops"
	_opened = ""
	_message = ""
	_state_ref = state
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	visible = true
	_rebuild_ui()


func _switch_to(category: String) -> void:
	if category == _active_category:
		close_drawer()
		return
	open_for_category(category, _state_ref, _catalog_ref)


func refresh_if_open(state: RefCounted, catalog: RefCounted) -> void:
	_state_ref = state
	_catalog_ref = catalog
	if visible:
		_rebuild_ui()


func close_drawer() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func get_active_category() -> String:
	return _active_category


func _rebuild_ui() -> void:
	if body == null or _state_ref == null or _catalog_ref == null:
		return
	page = _active_category
	begin(int(_state_ref.era), _audio_mgr)
	var top: HBoxContainer = kit.title_row(str(CATEGORIES[_active_category][0]), "", 42.0)
	top.get_child(0).name = "ForceInspectorTitle"
	top.add_child(kit.icon_btn("ForceInspectorCloseBtn", "fechar", "Fechar e voltar ao mapa", close_drawer))
	body.add_child(top)
	if not _message.is_empty():
		body.add_child(kit.body(_message, 14.0, kit.accent))
	match _active_category:
		"troops":
			_build_troops()
		"intel":
			_build_intel()
		_:
			_build_vehicles(_active_category)
	finish()
	_sync_rail()


func _sync_rail() -> void:
	var sum: Dictionary = ProductionPlannerScript.compute_global_summary(_state_ref)
	var values: Dictionary = (sum.get("service_by_type", {}) as Dictionary).duplicate()
	values["troops"] = int(_nation().get("divisions", 0))
	values["intel"] = roundi(IntelligenceSystemScript.get_level(_state_ref))
	var queued: Dictionary = sum.get("queued_by_type", {}) as Dictionary
	var producing: Dictionary = {}
	for t: String in ["tank", "aircraft", "helicopter", "ship"]:
		producing[t] = int(queued.get(t, 0)) > 0
	_rail.call("set_era", int(_state_ref.era))
	_rail.call("set_values", values, producing, {"helicopter": HelicopterProgramScript.is_available(_state_ref)})
	_rail.call("set_selected", _active_category)
	_layout_rail()


# --- Dados da nação, iguais nos dois modos -------------------------------------------------

func _nation() -> Dictionary:
	if "nations" in _state_ref and typeof(_state_ref.get("nations")) == TYPE_DICTIONARY:
		var nds: Dictionary = _state_ref.get("nations") as Dictionary
		if nds.has(_state_ref.player_country_id):
			return nds[_state_ref.player_country_id] as Dictionary
	return _state_ref.nation


func _commit(n: Dictionary) -> void:
	if "nations" in _state_ref and typeof(_state_ref.get("nations")) == TYPE_DICTIONARY:
		var nds: Dictionary = _state_ref.get("nations") as Dictionary
		nds[_state_ref.player_country_id] = n
		_state_ref.set("nations", nds)
		if _state_ref.has_method("sync_views"):
			_state_ref.call("sync_views")
	else:
		_state_ref.nation = n


## Roda uma ação de formação numa cópia; só grava se der certo.
func _formation_action(work: Callable, after: Signal, args: Array, rebalance: bool = true) -> void:
	var n: Dictionary = _nation().duplicate(true)
	var res: Dictionary = work.call(n) as Dictionary
	set_message(str(res.get("message", "")))
	if bool(res.get("ok", false)):
		if rebalance:
			MilitaryOobSystemScript.rebalance_equipment_allocations(n, _state_ref.blueprints, int(_state_ref.era))
		_commit(n)
		after.emit.callv(args)
	_rebuild_ui()


static func _people(v: int) -> String:
	if v >= 1000000:
		return ("%.1f mi" % (float(v) / 1000000.0)).replace(".", ",")
	if v >= 10000:
		return "%d mil" % roundi(float(v) / 1000.0)
	if v >= 1000:
		return ("%.1f mil" % (float(v) / 1000.0)).replace(".", ",").replace(",0", "")
	return str(v)


# --- Tropas ------------------------------------------------------------------------------

func _build_troops() -> void:
	var n: Dictionary = _nation()
	var divs: int = int(n.get("divisions", 0))
	if n.has("force_structure"):
		_build_people(n)
	else:
		body.add_child(kit.stat(str(divs), "divisões", 46.0, kit.accent))
	body.add_child(kit.gap(14.0))
	var cfg: Dictionary = _state_ref.auto_recruit_config
	var on: bool = bool(cfg.get("enabled", false))
	var goal: int = clampi(int(cfg.get("target_divisions", 12)), 2, 60)
	body.add_child(kit.check_row("InspectorAutoRecruitBtn", "Recrutar sozinho", "até chegar a %d divisões" % goal, on, func(v: bool) -> void: auto_recruit_changed.emit(v, goal)))
	body.add_child(kit.row("InspectorAutoRecruitGoal", "Meta de divisões", "", str(goal), func() -> void: auto_recruit_changed.emit(on, 8 if goal >= 24 else goal + 4)))
	body.add_child(kit.row("UpkeepRow", "Custo das divisões", "%.0f de petróleo e %.0f de alimentos por turno" % [float(divs) * 0.45, float(divs) * 0.60], money(float(divs) * 0.90)))
	var fronts: Array = _state_ref.fronts.filter(func(f: Variant) -> bool: return str((f as Dictionary).get("status", "")) == "active")
	if not fronts.is_empty():
		body.add_child(kit.section("Frentes"))
		for f_v: Variant in fronts:
			var f: Dictionary = f_v as Dictionary
			body.add_child(kit.row("FrontRow", str(f.get("name", "Frente")), "%d divisões suas" % int(f.get("player_divisions_assigned", 0)), "%+.0f%%" % float(f.get("progress", 0.0))))
	_firepower_foot()
	footer.add_child(kit.price_btn("InspectorMobilizeBtn", "Recrutar divisão", "$ 20M", func() -> void: mobilize_division_requested.emit()))


func _build_people(n: Dictionary) -> void:
	var sum: Dictionary = MilitaryOobSystemScript.get_summary_for_ui(n, _state_ref.blueprints, int(_state_ref.era))
	var p: Dictionary = sum.get("personnel", {}) as Dictionary
	var br: Dictionary = sum.get("branches", {}) as Dictionary
	var troops: Dictionary = {}
	for b: Array in BRANCHES:
		troops[b[0]] = int((br.get(str(b[0]), {}) as Dictionary).get("operational_troops", 0))
	var card: VBoxContainer = kit.vbox()
	card.name = "OobPersonnelCard"
	body.add_child(card)
	card.add_child(kit.head(_people(int(p.get("active_operational", 0))), 46.0, kit.accent))
	card.add_child(kit.note("soldados na ativa"))
	card.add_child(kit.gap(12.0))
	var c3: Color = Color("#7F8E5A") if kit.era == 1 else (Color("#8FC3B4") if kit.era == 2 else Color("#4B7BE0"))
	var land: int = int(troops["infantry"]) + int(troops["armored"])
	card.add_child(kit.split_bar([
		["Terra", land, _people(land), kit.ink],
		["Mar", troops["naval"], _people(int(troops["naval"])), kit.accent],
		["Ar", troops["air"], _people(int(troops["air"])), c3]
	]))
	card.add_child(kit.gap(6.0))
	card.add_child(kit.note("%s na reserva, %s em treino, %s feridos." % [_people(int(p.get("available_reserves", 0))), _people(int(p.get("in_training", 0))), _people(int(p.get("unavailable_wounded", 0)))], 13.0))
	var excess: int = int(p.get("over_mobilization_excess", 0))
	if excess > 0:
		card.add_child(kit.gap(6.0))
		card.add_child(kit.body("Há %s soldados acima do limite de paz. Você tem %d turnos para dispensar." % [_people(excess), int(p.get("over_mobilization_grace_turns", 0))], 14.0, kit.danger))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())
	for b2: Array in BRANCHES:
		_build_branch(n, br.get(str(b2[0]), {}) as Dictionary, b2)
	var queue: Array = sum.get("training_queue", []) as Array
	if not queue.is_empty():
		var parts: Array[String] = []
		for q_v: Variant in queue:
			var q: Dictionary = q_v as Dictionary
			var nm: String = str(q.get("branch", ""))
			for b3: Array in BRANCHES:
				if str(b3[0]) == nm:
					nm = str(b3[1])
			parts.append("%s em %d turno%s" % [nm, int(q.get("turns_remaining", 1)), "" if int(q.get("turns_remaining", 1)) == 1 else "s"])
		body.add_child(kit.gap(8.0))
		body.add_child(kit.note("Em treino: %s." % ", ".join(PackedStringArray(parts)), 13.0))
	body.add_child(kit.section("Quantas pessoas na ativa", "", 20.0))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.segments([["peace", "Paz"], ["partial", "Parcial"], ["total_war", "Guerra"]], str(p.get("mobilization_posture", "peace")), _set_posture, "OobPostureBtn_"))
	body.add_child(kit.gap(6.0))
	body.add_child(kit.note("Até 1% da população em paz, 2,2% no parcial e 4% na guerra.", 13.0))


func _set_posture(id: String) -> void:
	var war: bool = _state_ref.has_method("get_active_fronts_count") and _state_ref.get_active_fronts_count() > 0
	if "active_wars" in _state_ref:
		for w_v: Variant in (_state_ref.get("active_wars") as Array):
			var w: Dictionary = w_v as Dictionary
			war = war or (str(w.get("status", "")) == "active" and _state_ref.player_country_id in [str(w.get("attacker_id", "")), str(w.get("defender_id", ""))])
	var tension: float = float(_state_ref.global_tension) if "global_tension" in _state_ref else 25.0
	_formation_action(func(n: Dictionary) -> Dictionary: return MilitaryOobSystemScript.set_mobilization_posture(n, id, war, tension), mobilization_posture_requested, [id], false)


func _build_branch(n: Dictionary, info: Dictionary, meta: Array) -> void:
	var id: String = str(meta[0])
	var coast: bool = bool(n.get("is_coastal", true))
	var count: int = int(info.get("count", 0))
	var free: int = int(info.get("reserve_count", 0))
	if id == "naval" and not coast:
		body.add_child(kit.disable_row(kit.row("OobBranchCard_naval", str(meta[1]), "Seu país não tem mar", "")))
		return
	var cover: int = roundi(float(info.get("avg_coverage", 1.0)) * 100.0)
	var detail: String = "Nenhuma ainda" if count == 0 else "%s%s" % ["Todas em posição" if free == 0 else ("1 livre" if free == 1 else "%d livres" % free), ", %d%% equipada" % cover if id != "infantry" else ""]
	body.add_child(kit.row("OobBranchCard_%s" % id, str(meta[1]), detail, str(count), func() -> void:
		_opened = "" if _opened == id else id
		_rebuild_ui()
	))
	if _opened != id:
		return
	var box: VBoxContainer = kit.vbox()
	body.add_child(box)
	box.add_child(kit.gap(8.0))
	box.add_child(kit.note("%s. Poder %.0f." % [str(meta[2]), float(info.get("total_power", 0.0))], 13.0))
	var acts: HFlowContainer = HFlowContainer.new()
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	acts.add_theme_constant_override("h_separation", Kit.px(22.0))
	box.add_child(acts)
	acts.add_child(kit.link("OobRecruitBtn_%s" % id, "Recrutar por %s" % money(float(MilitaryOobSystemScript.RECRUIT_COST_TREASURY[id])), func() -> void:
		_formation_action(func(nd: Dictionary) -> Dictionary: return MilitaryOobSystemScript.enqueue_recruit(nd, id, coast), recruit_branch_requested, [id], false)
	, kit.accent))
	if free > 0:
		var other: String = {"infantry": "armored", "armored": "infantry"}.get(id, "")
		if not other.is_empty():
			acts.add_child(kit.link("OobConvertBtn_%s" % id, "Virar blindada" if other == "armored" else "Virar infantaria", func() -> void:
				_formation_action(func(nd: Dictionary) -> Dictionary: return MilitaryOobSystemScript.enqueue_conversion(nd, id, other, coast), convert_branch_requested, [id, other])
			))
		acts.add_child(kit.link("OobDismissBtn_%s" % id, "Dispensar uma", func() -> void:
			_formation_action(func(nd: Dictionary) -> Dictionary: return MilitaryOobSystemScript.demobilize_formation(nd, id, coast), demobilize_branch_requested, [id])
		, kit.muted))
	box.add_child(kit.rule())


func _firepower_foot() -> void:
	var fp: Dictionary = FirepowerSystemScript.get_player_firepower(_state_ref)
	var rank: Dictionary = FirepowerSystemScript.get_player_rank(_state_ref)
	var v: VBoxContainer = kit.vbox()
	v.name = "FirepowerCard"
	footer.add_child(v)
	var cap: Label = kit.note("Poder de fogo do país", 13.0)
	cap.name = "FirepowerTotalLabel"
	v.add_child(cap)
	var h: HBoxContainer = kit.hbox(8.0)
	v.add_child(h)
	var total: Label = kit.head("%d" % roundi(float(fp["total"])), 24.0)
	total.name = "FirepowerValue"
	total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(total)
	var r: Label = Kit.label("%dº de %d países" % [int(rank["rank"]), int(rank["total"])], 13.0, kit.muted)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(r)


# --- Inteligência --------------------------------------------------------------------------

func _build_intel() -> void:
	var level: float = IntelligenceSystemScript.get_level(_state_ref)
	var fp: Dictionary = FirepowerSystemScript.get_player_firepower(_state_ref)
	var big: Label = kit.head("%.0f" % level, 46.0, kit.accent)
	big.name = "IntelligenceLabel"
	body.add_child(big)
	body.add_child(kit.note("de 100"))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.bar(level / 100.0, kit.accent, 8.0))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	body.add_child(kit.row("IntelStaff", "Agentes e analistas", "", _people(IntelligenceSystemScript.get_staff(_state_ref))))
	body.add_child(kit.row("IntelBonus", "Efeito no combate", "As tropas sabem onde atacar", ("%+.1f%%" % ((float(fp["intel_factor"]) - 1.0) * 100.0)).replace(".", ",")))
	var unc: float = float(IntelligenceSystemScript.estimate_range(level, 100.0, "x")["uncertainty"])
	body.add_child(kit.row("IntelError", "Erro ao espiar outros", "Quanto a força deles pode ser diferente", "%.0f%%" % (unc * 100.0)))
	_firepower_foot()
	var cost: float = IntelligenceSystemScript.get_investment_cost(_state_ref)
	var b: Button = kit.price_btn("InvestIntelligenceBtn", "Ampliar" if level < 100.0 else "No nível máximo", money(cost) if level < 100.0 else "", func() -> void:
		var r: Dictionary = IntelligenceSystemScript.invest(_state_ref)
		if bool(r.get("ok", false)):
			_commit(_state_ref.nation)
		set_message(str(r.get("message", "")))
		intelligence_invested.emit(str(r.get("message", "")))
		_rebuild_ui()
	)
	b.disabled = level >= 100.0 or float(_state_ref.nation.get("treasury", 0.0)) < cost
	footer.add_child(b)


# --- Tanques, aviões, helicópteros e navios ------------------------------------------------

func _build_vehicles(vtype: String) -> void:
	if vtype == "helicopter" and not HelicopterProgramScript.is_available(_state_ref):
		body.add_child(kit.gap(12.0))
		body.add_child(kit.body("Os helicópteros abrem em %d." % HelicopterProgramScript.FIRST_STORY_YEAR))
		return
	var units: int = 0
	var power: float = 0.0
	var oil: float = 0.0
	for bp_v: Variant in _state_ref.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if str(bp.get("vehicle_type", "tank")) != vtype:
			continue
		var st: Dictionary = bp.get("stats", {}) as Dictionary
		var u: int = int(bp.get("units_in_service", 0))
		units += u
		power += float(u) * float(st.get("combat_score", 0.0)) * _state_ref.get_era_deprecation_factor(int(bp.get("era_designed", 1)))
		oil += float(u) * float(st.get("fuel_use", 2.0))
	body.add_child(kit.head(str(units), 46.0, kit.accent))
	body.add_child(kit.note(str(CATEGORIES[vtype][1])))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.stats([["%.0f" % power, "poder"], ["%.0f" % oil, "petróleo"], [money(float(units) * 1.8), "por turno"]], 22.0))
	var n: Dictionary = _nation()
	if n.has("force_structure"):
		var br: String = str(BRANCH_OF[vtype])
		var info: Dictionary = (MilitaryOobSystemScript.get_summary_for_ui(n, _state_ref.blueprints, int(_state_ref.era)).get("branches", {}) as Dictionary).get(br, {}) as Dictionary
		if int(info.get("count", 0)) > 0:
			var cover: float = float(info.get("avg_coverage", 0.0))
			body.add_child(kit.gap(12.0))
			var l: Label = kit.note("%s com %d%% do equipamento que pede." % [{"armored": "Divisões blindadas", "air": "Alas aéreas", "naval": "Esquadras"}[br], roundi(cover * 100.0)], 13.0)
			l.name = "OobCoverageLabel_%s" % vtype
			body.add_child(l)
			body.add_child(kit.gap(4.0))
			body.add_child(kit.bar(cover, kit.warn if cover < 0.6 else kit.ink, 5.0))
	var act: Dictionary = {
		"pause": func(id: String) -> void: pause_order_requested.emit(id),
		"cancel": func(id: String) -> void: cancel_order_requested.emit(id),
		"produce": func(id: String) -> void: produce_blueprint_requested.emit(id),
		"retire": func(id: String) -> void: retire_units_requested.emit(id, 1),
		"sell": func(id: String) -> void: export_units_requested.emit(id, 1),
		"open": func(id: String) -> void:
			_opened = id
			_rebuild_ui()
	}
	if not FleetListScript.orders_of(_state_ref, vtype).is_empty():
		body.add_child(kit.section("Na fábrica"))
		FleetListScript.add_orders(body, kit, _state_ref, vtype, act)
	body.add_child(kit.section("Modelos"))
	var models: Array = FleetListScript.models_of(_state_ref, vtype)
	if models.is_empty():
		body.add_child(kit.gap(8.0))
		body.add_child(kit.note("Nenhum projeto ainda. Desenhe o primeiro na Oficina."))
	FleetListScript.add_models(body, kit, _state_ref, models, _opened, act, false)
	footer.add_child(kit.main_btn("InspectorOpenWorkshopBtn", "Abrir a Oficina", func() -> void:
		close_drawer()
		open_workshop_requested.emit(vtype)
	))
