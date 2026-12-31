class_name CrisisModal
extends "res://scenes/ui/kit/era_modal.gd"
## Tudo que pede uma decisão: crises, acontecimentos, propostas, incidentes, ocupação e resultado de missões.

signal choice_selected(crisis_id: String, choice_id: String)
signal random_event_choice_selected(event_id: String, choice_id: String)
signal storylet_choice_selected(storylet_id: String, choice_id: String)
signal flashpoint_choice_selected(flashpoint_id: String, choice_id: String)
signal clarification_choice_selected(dispatch_id: String, choice_id: String)
signal inbound_dilemma_choice_selected(dilemma_id: String, choice_id: String)
signal occupation_choice_selected(country_id: String, doctrine: String)
signal diplomatic_secret_pact_requested(country_id: String)
signal bulletin_acknowledged()

const CATEGORY_LABELS: Dictionary = {"health": "Saúde", "economy": "Economia", "loyalty": "Gabinete", "supply": "Suprimentos", "diplomacy": "Diplomacia"}
const FAMILY_LABELS: Dictionary = {
	"opportunity": "Oportunidade", "unexpected": "Imprevisto", "politics": "Política", "era_milestone": "Marco da época",
	"dramatic_twist": "Reviravolta", "intergenerational_scar": "O passado voltou", "faustian_pact": "Pacto perigoso", "diplomatic_dilemma": "Diplomacia"
}
## Número que disparou a crise: [legenda, em %].
const METRICS: Dictionary = {
	"health": ["de saúde", false], "sanitation": ["de saneamento", false], "approval": ["de aprovação", true], "min_loyalty": ["de lealdade", false],
	"oil": ["de petróleo", false], "food": ["de alimentos", false], "ore": ["de minério", false], "global_tension": ["de tensão mundial", false],
	"arms_race_index": ["na corrida de armas", false], "cyber_defense_level": ["de defesa digital", false]
}
## Efeito: [nome, em %, bom quando cai].
const EFFECTS: Dictionary = {
	"approval": ["Aprovação", true, false], "health": ["Saúde", false, false], "sanitation": ["Saneamento", false, false],
	"industry": ["Indústria", false, false], "research": ["Pesquisa", false, false], "research_points": ["P&D", false, false],
	"divisions": ["Divisões", false, false], "ore": ["Minério", false, false], "oil": ["Petróleo", false, false], "food": ["Alimentos", false, false],
	"cabinet_loyalty": ["Lealdade", false, false], "espionage_level": ["Inteligência", false, false], "cyber_defense_level": ["Defesa digital", false, false],
	"ally_relations": ["Aliados", false, false], "rival_relations": ["Rivais", false, false], "aggressor_rel": ["Relação com o agressor", false, false],
	"partner_rel": ["Relação com o parceiro", false, false], "target_rel": ["Relação com o destino", false, false],
	"arms_race_index": ["Corrida de armas", false, true], "global_tension": ["Tensão", false, true]
}
const SPECIAL_EFFECTS: Dictionary = {
	"unlock_random_part": ["Ganha uma peça", 1], "schedule_loan_repayment": ["+ $ 36M em 4 turnos", 1], "accelerate_queue": ["Fábrica 1 turno mais rápida", 1],
	"betray_bloc": ["Sai do bloco", -1], "open_hostile_war": ["Começa uma guerra", -1], "open_war_aggressor": ["Guerra contra o agressor", -1],
	"impose_aggressor_embargo": ["Embargo comercial", -1], "escort_patrol_bonus": ["Escolta naval", 1]
}
const SEALED_MODES: Array[String] = ["crisis", "random_event", "storylet", "occupation"]
const STANCES: Dictionary = {"allied": "Aliado", "friendly": "Amigável", "tense": "Tenso", "hostile": "Hostil"}

var _current_id: String = ""
var _modal_mode: String = "crisis"


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func _start(mode: String, id: String, era: int, kicker: String, title: String, text: String, side: String = "") -> void:
	_modal_mode = mode
	_current_id = id
	_scroll.scroll_vertical = 0
	begin(clampi(era, 1, 3))
	_heading(kicker, title, text, side)


func _heading(kicker: String, title: String, text: String, side: String = "") -> void:
	body.add_child(kit.gap(16.0))
	var top: HBoxContainer = kit.hbox(10.0)
	var k: Label = kit.note(kicker, 15.0)
	k.name = "EventKicker"
	top.add_child(k)
	if not side.is_empty():
		top.add_child(Kit.label(side, 14.0, kit.muted))
	body.add_child(top)
	body.add_child(kit.gap(2.0))
	var t: Label = kit.head(title, 40.0)
	t.name = "EventTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(8.0))
	var d: Label = kit.body(plain(text), 16.0)
	d.name = "EventText"
	body.add_child(d)
	body.add_child(kit.gap(20.0))
	body.add_child(kit.rule())


func _finish_event(sfx: String) -> void:
	# Só o que o seu governo decide leva o selo; propostas de fora, não.
	if _modal_mode in SEALED_MODES:
		body.add_child(kit.gap(14.0))
		body.add_child(BrandMarkScript.stamp(kit.era, 104.0))
	finish()
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", sfx)
	show_page()


func _add_choices(choices: Array) -> void:
	# Os números do nome já aparecem como efeitos embaixo.
	var no_figures: RegEx = RegEx.create_from_string("\\s*\\([^)]*\\d[^)]*\\)")
	for ch_v: Variant in choices:
		var ch: Dictionary = ch_v as Dictionary
		var id: String = str(ch.get("id", ""))
		body.add_child(kit.choice_row("Choice_%s" % id, no_figures.sub(str(ch.get("label", "Decidir")), "", true), plain(str(ch.get("description", ""))), _effect_tags(ch), func() -> void: _choose(id)))


func _choose(ch_id: String) -> void:
	hide_page()
	match _modal_mode:
		"random_event":
			random_event_choice_selected.emit(_current_id, ch_id)
		"storylet":
			storylet_choice_selected.emit(_current_id, ch_id)
		"flashpoint":
			flashpoint_choice_selected.emit(_current_id, ch_id)
		"clarification":
			clarification_choice_selected.emit(_current_id, ch_id)
		"inbound_dilemma":
			inbound_dilemma_choice_selected.emit(_current_id, ch_id)
		"occupation":
			occupation_choice_selected.emit(_current_id, ch_id)
		_:
			choice_selected.emit(_current_id, ch_id)


func _effect_tags(choice: Dictionary) -> Array:
	var out: Array = []
	var effects: Dictionary = choice.get("effects", {}) as Dictionary
	for key: String in effects.keys():
		if SPECIAL_EFFECTS.has(key):
			out.append(SPECIAL_EFFECTS[key])
			continue
		var v: float = float(effects[key])
		if is_zero_approx(v):
			continue
		if key == "treasury":
			out.append([signed_money(v), 1 if v > 0.0 else -1])
			continue
		var meta: Array = EFFECTS.get(key, [key.capitalize(), false, false]) as Array
		out.append(["%s %s%s%s" % [str(meta[0]), "+" if v > 0.0 else "−", _num(absf(v)), "%" if bool(meta[1]) else ""], 1 if (v > 0.0) != bool(meta[2]) else -1])
	if bool(choice.get("tilts_favor_to_sender", false)):
		out.append(["Aproxima do bloco deles", 0])
	if bool(choice.get("adds_permanent_scar", false)) or not (choice.get("memory_tags_add", []) as Array).is_empty():
		out.append(["Fica na memória do país", 0])
	return out


static func _num(v: float) -> String:
	return "%.0f" % v if is_equal_approx(v, roundf(v)) else ("%.1f" % v).replace(".", ",")


## now: o valor atual do número que causou a crise, quando quem chama souber.
func show_crisis(crisis: Dictionary, queue_index: int = 1, queue_total: int = 1, era: int = 1, now: float = NAN) -> void:
	_modal_mode = "crisis"
	_current_id = str(crisis.get("id", ""))
	_scroll.scroll_vertical = 0
	begin(clampi(era, 1, 3))
	var trig: Dictionary = crisis.get("trigger", {}) as Dictionary
	var metric: String = str(trig.get("metric", ""))
	if not is_nan(now) and METRICS.has(metric):
		var m: Array = METRICS[metric] as Array
		var pct: String = "%" if bool(m[1]) else ""
		var limit: float = float(trig.get("threshold", 0.0))
		var low: bool = str(trig.get("operator", "<")).begins_with("<")
		var big: Label = kit.head("%.0f%s" % [now, pct], 92.0, kit.accent)
		big.name = "CrisisNumber"
		body.add_child(big)
		body.add_child(kit.body("%s. O limite era %.0f%s." % [str(m[0]), limit, pct], 16.0, kit.muted))
		body.add_child(kit.gap(10.0))
		var span: float = maxf(100.0, now) if not metric in ["oil", "food", "ore"] else maxf(limit * 3.0, now)
		body.add_child(kit.bar(now / span, kit.accent if low else kit.danger, 6.0, limit / span))
	_heading(str(CATEGORY_LABELS.get(str(crisis.get("category", "")), "Crise")), str(crisis.get("title", "Crise nacional")), str(crisis.get("description", "")), "%d de %d" % [queue_index, queue_total] if queue_total > 1 else "")
	_add_choices(crisis.get("choices", []) as Array)
	var lead: int = int(crisis.get("warning_lead_turns", 2))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note("O aviso foi dado há %d turnos." % lead))
	_finish_event("crisis_alert")


func show_random_event(ev: Dictionary, era: int = 1) -> void:
	_start("random_event", str(ev.get("id", "")), era, str(FAMILY_LABELS.get(str(ev.get("family", "")), "Acontecimento")), str(ev.get("title", "Acontecimento")), str(ev.get("description", "")))
	_add_choices(ev.get("choices", []) as Array)
	_finish_event("turn_advance")


func show_storylet(st: Dictionary, era: int = 1) -> void:
	var fam: String = str(st.get("family", "opportunity"))
	_start("storylet", str(st.get("id", "")), era, str(FAMILY_LABELS.get(fam, "Acontecimento")), str(st.get("title", "Acontecimento")), str(st.get("description", "")))
	_add_choices(st.get("choices", []) as Array)
	if fam == "faustian_pact":
		body.add_child(kit.gap(12.0))
		body.add_child(kit.note("Resolve agora, mas cobra um preço alto no futuro."))
	_finish_event("crisis_alert" if fam in ["faustian_pact", "dramatic_twist"] else "turn_advance")


func show_flashpoint(fp: Dictionary, era: int = 1) -> void:
	_start("flashpoint", str(fp.get("id", "")), era, "Risco de guerra", str(fp.get("title", "Incidente")), str(fp.get("description", "")), str(fp.get("aggressor_name", "")))
	_add_choices(fp.get("choices", []) as Array)
	_finish_event("crisis_alert")


func show_clarification_dispatch(disp: Dictionary, era: int = 1) -> void:
	_start("clarification", str(disp.get("id", "")), era, "Pedem explicação", str(disp.get("title", "Pedido de explicação")), str(disp.get("description", "")), str(disp.get("target_name", "")))
	_add_choices(disp.get("choices", []) as Array)
	_finish_event("crisis_alert")


func show_inbound_dilemma(dil: Dictionary, era: int = 1) -> void:
	var who: String = str(dil.get("sender_name", ""))
	_start("inbound_dilemma", str(dil.get("id", "")), era, "Proposta de outro país", str(dil.get("title", "Proposta")), str(dil.get("description", "")), who)
	_add_choices(dil.get("choices", []) as Array)
	_finish_event("turn_advance")


func show_occupation_choice(occ: Dictionary, catalog: RefCounted, era: int = 1) -> void:
	var cid: String = str(occ.get("country_id", ""))
	var who: String = str(catalog.get_country(cid).get("name", cid.to_upper())) if catalog != null else cid.to_upper()
	_start("occupation", cid, era, "Você venceu", who, "Suas tropas controlam o território. Como você vai administrar?")
	_add_choices([
		{"id": "cooperative", "label": "Cooperar", "description": "Rende 30% dos recursos e $ 5M por turno. Não precisa de tropas.", "effects": {"treasury": 5.0, "approval": 2.0}},
		{"id": "extractive", "label": "Extrair", "description": "Rende 70% dos recursos e $ 12M por turno. Sem uma divisão livre, começa uma revolta.", "effects": {"treasury": 12.0, "global_tension": 3.0}}
	])
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note("Dá para mudar depois, na tela do País."))
	_finish_event("turn_advance")


func show_alt_history_bulletins(bulletins: Array, era: int = 1) -> void:
	if bulletins.is_empty():
		return
	_modal_mode = "bulletin"
	_current_id = "alt_bulletin"
	_scroll.scroll_vertical = 0
	begin(clampi(era, 1, 3))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.note("História alternativa", 15.0))
	var t: Label = kit.head("O mundo começou diferente", 40.0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())
	for b_v: Variant in bulletins:
		var b: Dictionary = b_v as Dictionary
		body.add_child(kit.gap(16.0))
		var h: Label = kit.head(str(b.get("title", "")), 24.0)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(h)
		body.add_child(kit.gap(4.0))
		body.add_child(kit.body(plain(str(b.get("body", b.get("headline", ""))))))
	footer.add_child(kit.main_btn("AcknowledgeBulletinBtn", "Assumir o comando", _acknowledge))
	_finish_event("turn_advance")


func _acknowledge() -> void:
	hide_page()
	bulletin_acknowledged.emit()


func show_diplomatic_outcome(outcome: Dictionary, era: int = 1) -> void:
	if outcome.is_empty():
		return
	var tid: String = str(outcome.get("target_country_id", ""))
	var who: String = str(outcome.get("target_name", tid.to_upper()))
	var kind: String = str(outcome.get("outcome_type", "treaty_signed"))
	var title: String = "Tratado assinado"
	if kind == "counterproposal":
		title = "Acordo comercial fechado"
	elif kind == "refused_open_alliance":
		title = "Aliança pública recusada"
	_start("diplomatic_outcome", tid, era, "Missão diplomática", title, str(outcome.get("message", "")), who)
	var card: VBoxContainer = kit.vbox()
	card.name = "DiplomaticOutcomeSummaryCard"
	body.add_child(card)
	card.add_child(kit.fact_row("Relação", "%s, %+.0f" % [str(STANCES.get(str(outcome.get("new_stance", "")), "Neutro")), float(outcome.get("new_relation", 0.0))]))
	var delta: float = float(outcome.get("relation_delta", 0.0))
	if delta != 0.0:
		card.add_child(kit.fact_row("Mudança", "%+.0f" % delta))
	var cash: float = float(outcome.get("treasury_delta", 0.0))
	if cash != 0.0:
		card.add_child(kit.fact_row("Dinheiro", signed_money(cash)))
	var amount: float = float(outcome.get("resource_amount", 0.0))
	var res: String = str(outcome.get("resource_label", ""))
	if amount > 0.0 and not res.is_empty():
		card.add_child(kit.fact_row(res, "+%.0f" % amount))
	var tens: float = float(outcome.get("tension_delta", 0.0))
	if tens != 0.0:
		card.add_child(kit.fact_row("Tensão mundial", ("%+.1f" % tens).replace(".", ",")))
	if bool(outcome.get("secret_pact_suggested", false)):
		card.add_child(kit.choice_row("DiplomaticOutcomeSecretPactBtn", "Fechar um acordo secreto", "Eles aceitam negociar sem ninguém saber. Traz recursos todo turno.", [["− $ 14M", -1]], func() -> void:
			hide_page()
			diplomatic_secret_pact_requested.emit(tid)
		))
	footer.add_child(kit.main_btn("AcknowledgeDiplomaticOutcomeBtn", "Continuar", _acknowledge))
	_finish_event("turn_advance")
