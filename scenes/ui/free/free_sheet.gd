class_name FreeSheet
extends "res://scenes/ui/map_tab.gd"
## Gaveta do mapa no Modo Livre: guerra em curso, seu país com as propostas, um território seu ou o país tocado.
## Toda ação sai pelo sinal order_requested; quem mexe na partida é a tela do Modo Livre.

signal order_requested(kind: String, args: Array)

const FreeTextScript = preload("res://scenes/ui/free/free_text.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const WarEligibilityServiceScript = preload("res://core/war_eligibility_service.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const BattlefrontGeometryScript = preload("res://scenes/map/battlefront_geometry.gd")

const SUPPLY: Dictionary = {"open": "Suprimento chegando", "strained": "Suprimento fraco", "blocked": "Suprimento cortado"}

var _st: RefCounted
var _pid: String = ""
var _shown_id: String = ""
var _live: Array = []


func refresh_free(state: RefCounted, territory_id: String, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_st = state
	_pid = state.player_country_id
	_kit = EraKitScript.new(3, _audio_mgr)
	add_theme_stylebox_override("panel", _kit.sheet_box())
	queue_redraw()
	_handle_bar.queue_redraw()
	_feedback_lbl.add_theme_color_override("font_color", _kit.accent)
	_live.clear()
	for box: Control in [_title_box, _detail_box, _content]:
		EraKitScript.clear(box)

	var td: Dictionary = state.territories.get(territory_id, {}) as Dictionary
	var owner_id: String = str(td.get("owner_id", territory_id))
	var home: bool = territory_id == _pid and owner_id == _pid
	var foreign: bool = owner_id != _pid
	if _shown_id != territory_id:
		_shown_id = territory_id
		set_sheet_expanded(foreign)
	var mine: Array = _wars(true)
	if home and not mine.is_empty():
		_build_war_summary(mine[0] as Dictionary, mine.size())
	elif home:
		_build_home()
	elif foreign:
		_build_foreign(td, territory_id, owner_id)
	else:
		_build_own_territory(td, territory_id)

	if home:
		_build_state_links()
	if not foreign:
		_build_troops(td)
	for w_v: Variant in mine:
		var w: Dictionary = w_v as Dictionary
		if home or str(w.get("target_territory_id", "")) == territory_id or str(w.get("attacker_id", "")) == owner_id:
			_build_war_controls(w)
	if home:
		_build_other_wars()
	_content.add_child(_kit.gap(20.0))
	UIFxScript.enable_touch_scroll_passthrough(_content)
	_queue_fit()


## Atualiza só os números das frentes a cada semana, para a rolagem não pular.
func sync_wars() -> void:
	for v_v: Variant in _live:
		var v: Dictionary = v_v as Dictionary
		if not is_instance_valid(v["label"]):
			continue
		for w_v: Variant in _st.active_wars:
			var w: Dictionary = w_v as Dictionary
			if str(w.get("id", "")) == str(v["id"]):
				var p: float = _progress(w)
				(v["label"] as Label).text = str(v["format"]) % (absf(p) if bool(v["abs"]) else p)
				if v["bar"] != null:
					(v["bar"] as Control).set_meta("ratio", absf(p) / 100.0)
					(v["bar"] as Control).queue_redraw()


func _order(kind: String, args: Array = []) -> void:
	order_requested.emit(kind, args)


func _wars(of_player: bool) -> Array:
	var out: Array = []
	for w_v: Variant in _st.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and ([str(w.get("attacker_id", "")), str(w.get("defender_id", ""))].has(_pid)) == of_player:
			out.append(w)
	return out


func _defending(w: Dictionary) -> bool:
	return str(w.get("defender_id", "")) == _pid


## Progresso visto pelo jogador: positivo é bom para ele.
func _progress(w: Dictionary) -> float:
	var p: float = float(w.get("progress", 0.0))
	return -p if _defending(w) else p


func _place(w: Dictionary) -> String:
	var tid: String = str(w.get("target_territory_id", ""))
	return str((_st.territories.get(tid, {}) as Dictionary).get("name", tid))


func _war_title(w: Dictionary) -> String:
	return "%s contra %s" % [_st.get_nation_name(str(w.get("attacker_id", ""))), _st.get_nation_name(str(w.get("defender_id", "")))]


func _troops_in(w: Dictionary) -> int:
	if _defending(w):
		return int((_st.territories.get(str(w.get("target_territory_id", "")), {}) as Dictionary).get("garrison_divisions", 0))
	return int(w.get("attacker_divisions", 0))


func _trend(w: Dictionary) -> Array:
	var d: float = float(w.get("last_delta", 0.0)) * (-1.0 if _defending(w) else 1.0)
	if BattlefrontGeometryScript.is_stalemate(d):
		return ["Frente parada", _kit.muted]
	return ["Avançando", _kit.accent] if d >= 0.0 else ["Recuando", _kit.danger]


func _offensive_on(w: Dictionary) -> bool:
	return bool(w.get("offensive_boost", false)) and str(w.get("offensive_actor", "")) == _pid


func _divisions(n: int) -> String:
	return "%d %s" % [n, "divisão" if n == 1 else "divisões"]


# --- O que aparece com a gaveta fechada ----------------------------------------------------

func _build_war_summary(w: Dictionary, total: int) -> void:
	var p: float = _progress(w)
	var tone: Color = _kit.danger if p <= -0.5 else _kit.accent
	var big: Label = _kit.head("%.0f%%" % absf(p), 40.0, tone)
	big.name = "FreeWarNumber"
	_title(_war_title(w), big, 24.0)
	var line: HBoxContainer = _kit.hbox(8.0)
	var what: String = "Você está sendo invadido" if _defending(w) else "%s no ataque" % _divisions(_troops_in(w))
	if total > 1:
		what += ", e mais %d frente%s" % [total - 1, "" if total == 2 else "s"]
	line.add_child(_kit.note(what))
	var word: String = "sem avanço"
	if absf(p) >= 0.5:
		word = ("perdido" if p < 0.0 else "de vantagem") if _defending(w) else ("de recuo" if p < 0.0 else "ocupado")
	line.add_child(Kit.label(word, 14.0, _kit.muted))
	_detail_box.add_child(line)
	var bar: Control = _kit.bar(absf(p) / 100.0, tone, 6.0)
	_detail_box.add_child(bar)
	_live.append({"id": str(w.get("id", "")), "label": big, "format": "%.0f%%", "abs": true, "bar": bar})
	var wid: String = str(w.get("id", ""))
	var main: Button = _kit.price_btn("StartOffensiveButton", "Ofensiva em marcha" if _offensive_on(w) else "Lançar ofensiva", "" if _offensive_on(w) else "$ 12M", func() -> void: _order("war_offensive", [wid]), 48.0)
	main.disabled = _offensive_on(w)
	_actions(main, _more_link("Mais"))


func _build_home() -> void:
	var n: Dictionary = _st.nations.get(_pid, {}) as Dictionary
	var props: Array = _st.pending_ai_proposals
	if props.is_empty():
		var side: Label = Kit.label("Modo Livre", 14.0, _kit.muted)
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_title(str(n.get("name", "")), side)
	else:
		_title("1 proposta" if props.size() == 1 else "%d propostas" % props.size())
		var who: Array = []
		for p_v: Variant in props:
			var nm: String = str((p_v as Dictionary).get("proposer_name", ""))
			if not who.has(nm):
				who.append(nm)
		var shown: Array = who if who.size() <= 3 else who.slice(0, 2) + ["mais %d" % (who.size() - 2)]
		_detail_box.add_child(_kit.note("%s %s resposta" % [FreeTextScript.names(shown), "espera" if who.size() == 1 else "esperam"]))
	var legit: float = float(n.get("legitimacy", 72.0))
	var tension: float = _st.compute_global_tension()
	_detail_box.add_child(_kit.stats([
		["%.0f%%" % legit, "de legitimidade", _kit.danger if legit < 40.0 else _kit.ink],
		["%.0f" % tension, "tensão mundial", _kit.danger if tension >= 75.0 else _kit.ink],
		["%d de %d" % [_st.get_owned_territories(_pid).size(), _st.territories.size()], "territórios"]
	]))
	var h: HBoxContainer = _kit.hbox(16.0)
	if props.is_empty():
		h.add_child(_kit.price_btn("FreeRecruitBtn", "Recrutar", "$ 20M", func() -> void: _order("recruit"), 48.0))
	else:
		h.add_child(_kit.main_btn("FreeModeProposalsBtn", "Ver propostas", func() -> void: _order("open_proposals"), 18.0, 48.0))
	h.add_child(_kit.link("FreeModeIntrigueBtn", "Bastidores", func() -> void: _order("open_intrigue")))
	h.add_child(_more_link("Mais"))
	_detail_box.add_child(h)


func _close_btn() -> Button:
	return _kit.icon_btn("MapRecenterButton", "fechar", "Voltar ao seu país", func() -> void: recenter_requested.emit())


func _build_own_territory(td: Dictionary, tid: String) -> void:
	_title(str(td.get("name", tid)), _close_btn())
	var garrison: int = int(td.get("garrison_divisions", 0))
	var unrest: float = float(td.get("unrest", 0.0))
	_detail_box.add_child(_kit.stats([
		[str(garrison), "divisão aqui" if garrison == 1 else "divisões aqui", _kit.danger if garrison == 0 else _kit.ink],
		[str(_st.get_unassigned_divisions(_pid)), "livres"],
		["%.0f%%" % unrest, "de revolta", _kit.danger if unrest >= 50.0 else _kit.ink]
	]))
	_detail_box.add_child(_kit.note("Território ocupado por você. Sem tropas, ele pode se revoltar ou ser retomado."))
	_actions(_kit.main_btn("GarrisonMoreBtn", "Enviar uma divisão", func() -> void: _order("garrison", [1]), 18.0, 48.0), _more_link())


func _build_foreign(td: Dictionary, tid: String, owner_id: String) -> void:
	_title(str(td.get("name", tid)), _close_btn())
	var fav: Dictionary = TreatySystemScript.compute_favorability(_st, _pid, owner_id)
	var score: float = float(fav.get("score", 50.0))
	var tension: float = float(fav.get("tension", 12.0))
	var row: HBoxContainer = _kit.stats([
		[EraKitScript.pretty(str(fav.get("label", "Neutro"))), "confiança %.0f%%" % score, _kit.danger if score < 24.0 else _kit.ink],
		["%.0f" % tension, "de tensão", _kit.danger if tension >= 65.0 else _kit.ink],
		[FirepowerSystemScript.describe_country(_st, owner_id), "poder de fogo"]
	])
	row.name = "FreeBilateralMetersCard"
	((row.get_child(0) as Control).get_node("Caption") as Label).name = "FreeBilateralFavorabilityLabel"
	((row.get_child(1) as Control).get_node("Value") as Label).name = "FreeBilateralTensionLabel"
	_detail_box.add_child(row)
	var line: String = _divisions(int(td.get("garrison_divisions", 0))) + " na defesa."
	if owner_id != tid:
		line = "Ocupado por %s, com %s" % [_st.get_nation_name(owner_id), line]
	_detail_box.add_child(_kit.note(line))
	var war: bool = bool(fav.get("at_war", false))
	var active: Dictionary = {}
	for t_v: Variant in TreatySystemScript.get_active_treaties_between(_st, _pid, owner_id):
		active[str((t_v as Dictionary).get("type", ""))] = t_v
	if not war:
		for t: Array in [
			[TreatySystemScript.TYPE_NON_AGGRESSION, "Pacto de não agressão", "Ninguém ataca por 12 turnos"],
			[TreatySystemScript.TYPE_TRADE_RESOURCES, "Acordo de comércio", "Recursos e $ 6M por turno, por 16 turnos"],
			[TreatySystemScript.TYPE_ALLIANCE, "Aliança", "Defesa em conjunto e pesquisa, por 20 turnos"]
		]:
			var type: String = str(t[0])
			var on: bool = active.has(type)
			var detail: String = "Em vigor, faltam %s" % FreeTextScript.turns(int((active[type] as Dictionary).get("turns_remaining", 1))) if on else str(t[2])
			var b: Button = _kit.row("FreeTreatyBtn_%s" % type, str(t[1]), detail, "", func() -> void: _order("treaty", [owner_id, type]))
			if on:
				_kit.disable_row(b)
			_content.add_child(b)
	_build_invasion(td, tid, owner_id)


func _build_invasion(td: Dictionary, tid: String, owner_id: String) -> void:
	if TerritoryControlSystemScript.has_active_war_for_territory(_st, tid):
		return
	var elig: Dictionary = WarEligibilityServiceScript.can_start_war(_st, _pid, tid)
	if bool(elig.get("blocked_by_treaty", false)):
		_content.add_child(_kit.disable_row(_kit.row("FreeWarLockedBtn", "Invadir", "Travado: há um tratado em vigor", "", func() -> void: pass, _kit.danger)))
		_content.add_child(_kit.row("FreeBreakTreatyBtn", "Romper o tratado", "Libera o ataque, mas custa 30 de legitimidade", "", func() -> void: _order("break_treaty", [owner_id]), _kit.danger))
		return
	if bool(elig.get("allowed", false)):
		var by: String = {"naval": "Ataque pelo mar", "corridor": "Passando pelo país que deu passagem"}.get(str(elig.get("route_type", "")), "Ataque pela fronteira")
		var b: Button = _kit.row("FreeDeclareWarBtn", "Retomar" if str(td.get("original_owner_id", tid)) == _pid else "Invadir", by, "", func() -> void: _order("declare_war", [tid]), _kit.danger)
		_content.add_child(b)
		return
	var why: Label = _kit.note(FreeTextScript.tidy(str(elig.get("reason_pt", ""))).get_slice(" — ", 0).trim_suffix(".") + ".")
	why.name = "FreeGeoBlockedLabel"
	_content.add_child(_kit.gap(12.0))
	_content.add_child(why)
	var hosts: Array = elig.get("missing_grantors", []) as Array
	if not bool(elig.get("blocked_by_geography", false)) or hosts.is_empty():
		return
	var host: String = str(hosts[0])
	var scope: String = MilitaryAccessSystemScript.SCOPE_OFFENSIVE_STAGING if hosts.size() == 1 else MilitaryAccessSystemScript.SCOPE_TRANSIT
	var host_name: String = _st.get_nation_name(host)
	_content.add_child(_kit.row("FreeRequestMilitaryAccessBtn", "Pedir passagem: %s" % host_name, "Suas tropas atravessam este país", "", func() -> void: _order("access", [host, tid, scope, 0.0])))
	_content.add_child(_kit.row("FreeRequestMilitaryAccessPaidBtn", "Pagar pela passagem", "Mais chance de aceitarem", "$ 20M", func() -> void: _order("access", [host, tid, scope, 20.0])))


# --- O que aparece com a gaveta aberta -----------------------------------------------------

func _build_state_links() -> void:
	var n: int = _st.pending_ai_proposals.size()
	_content.add_child(_kit.row("FreeProposalsRow", "Propostas", "Tratados que outros países oferecem", str(n) if n > 0 else "Nenhuma", func() -> void: _order("open_proposals")))
	_content.add_child(_kit.row("FreeIntrigueRow", "Bastidores", "Aproxime ou afaste dois outros países", "", func() -> void: _order("open_intrigue")))


func _build_troops(td: Dictionary) -> void:
	_section("Tropas")
	var free: int = _st.get_unassigned_divisions(_pid)
	_content.add_child(_kit.row("DivisionsRow", "Divisões", "%d %s para enviar" % [free, "livre" if free == 1 else "livres"], str(int((_st.nations.get(_pid, {}) as Dictionary).get("divisions", 0)))))
	_stepper("%s na defesa deste território" % _divisions(int(td.get("garrison_divisions", 0))), "FreeGarrisonMinusBtn", "FreeGarrisonPlusBtn", "FreeGarrisonMaxBtn", func(d: int) -> void: _order("garrison", [d]))
	_content.add_child(_kit.rule())
	_content.add_child(_kit.row("FreeRecruitRow", "Recrutar divisão", "Reforça a defesa e o ataque", "$ 20M", func() -> void: _order("recruit")))
	var cfg: Dictionary = _st.auto_recruit_config
	var on: bool = bool(cfg.get("enabled", false))
	var goal: int = clampi(int(cfg.get("target_divisions", 12)), 2, 60)
	_content.add_child(_kit.check_row("FreeAutoRecruitQuickBtn", "Recrutar sozinho", "Quando sobrar dinheiro, até chegar à meta", on, func(v: bool) -> void: _order("auto_recruit", [v, goal])))
	_content.add_child(_kit.row("AutoRecruitTargetBtn", "Meta de divisões", "", str(goal), func() -> void: _order("auto_recruit", [on, 8 if goal >= 24 else goal + 4])))


## Menos, mais e "enviar todas". on_step recebe -1, 1 ou 0 (todas).
func _stepper(text: String, minus: String, plus: String, all: String, on_step: Callable, box: Node = null) -> void:
	var h: HBoxContainer = _kit.hbox(4.0)
	h.custom_minimum_size.y = float(Kit.px(56.0))
	var cap: Label = _kit.note(text)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cap)
	for step: Array in [[minus, "−", -1], [plus, "+", 1]]:
		var b: Button = _kit.link(str(step[0]), "", func() -> void: on_step.call(int(step[2])))
		b.text = str(step[1])
		b.add_theme_font_size_override("font_size", Kit.px(26.0))
		b.custom_minimum_size.x = float(Kit.px(48.0))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	var m: Button = _kit.link(all, "Todas", func() -> void: on_step.call(0))
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	(box if box != null else _content).add_child(h)


func _build_war_controls(w: Dictionary) -> void:
	var wid: String = str(w.get("id", ""))
	var box: VBoxContainer = _kit.vbox()
	box.name = "FreeWarFrontCard_%s" % wid
	_content.add_child(box)
	box.add_child(_kit.section(_war_title(w), "%+.0f%%" % _progress(w)))
	var num: Label = (box.get_child(0).get_child(1) as Control).get_child(1) as Label
	_live.append({"id": wid, "label": num, "format": "%+.0f%%", "abs": false, "bar": null})
	box.add_child(_kit.gap(10.0))
	var h: HBoxContainer = _kit.hbox(8.0)
	box.add_child(h)
	var tr: Array = _trend(w)
	var trend: Label = _kit.body(str(tr[0]), 15.0, tr[1] as Color)
	trend.name = "FreeWarTrendLabel_%s" % wid
	h.add_child(trend)
	var supply: Label = Kit.label(str(SUPPLY.get(str(w.get("supply_state", "open")), "Suprimento fraco")), 14.0, _kit.muted if str(w.get("supply_state", "open")) == "open" else _kit.danger)
	supply.name = "FreeWarSupplyLabel_%s" % wid
	h.add_child(supply)
	_stepper("%s %s" % [_divisions(_troops_in(w)), "defendendo" if _defending(w) else "atacando"], "FreeWarDivMinusBtn_%s" % wid, "FreeWarDivPlusBtn_%s" % wid, "FreeWarDivMaxBtn_%s" % wid, func(d: int) -> void: _order("war_divisions", [wid, d]), box)
	box.add_child(_kit.rule())
	var off: Button = _kit.row("FreeWarOffensiveBtn_%s" % wid, "Lançar ofensiva", "Já lançada neste turno" if _offensive_on(w) else "Empurra a frente em 14%. Gasta 5 de petróleo", "" if _offensive_on(w) else "$ 12M", func() -> void: _order("war_offensive", [wid]))
	if _offensive_on(w):
		_kit.disable_row(off)
	box.add_child(off)
	box.add_child(_kit.row("FreeWarCeasefireBtn_%s" % wid, "Pedir cessar-fogo", "Quem está vencendo costuma recusar", "", func() -> void: _order("peace", [wid, false])))
	box.add_child(_kit.row("FreeWarNegotiatedPeaceBtn_%s" % wid, "Pagar pela paz", "Encerra a guerra e abre uma trégua", "$ 25M", func() -> void: _order("peace", [wid, true])))


func _build_other_wars() -> void:
	var others: Array = _wars(false)
	if others.is_empty():
		return
	_section("Guerras no mundo")
	for w_v: Variant in others:
		var w: Dictionary = w_v as Dictionary
		_content.add_child(_kit.row("WorldWarRow", _war_title(w), "Disputam %s" % _place(w), "%+.0f%%" % float(w.get("progress", 0.0))))
