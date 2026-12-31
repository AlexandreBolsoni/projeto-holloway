class_name CandidacyScreen
extends "res://scenes/ui/kit/era_modal.gd"
## Eleição: um debate por tela, com os votos em destaque, e depois o resultado e as promessas.

signal candidacy_finished(final_state: RefCounted)
signal midterm_election_completed(session: Dictionary)
signal back_requested()
signal help_requested(title: String, items: Array)

const CandidacySystemScript = preload("res://core/candidacy_system.gd")

const BONUSES: Array = [["research_points", "P&D"], ["health", "Saúde"], ["ore", "Minério"], ["oil", "Petróleo"]]

var _session: Dictionary = {}
var _live_state_ref: RefCounted
var _catalog: RefCounted
var _free_mode_2026: bool = false


func start_for_country(
	country_id: String,
	catalog: RefCounted,
	audio_mgr: RefCounted = null,
	custom_seed: int = -1,
	difficulty_mode: String = "medium",
	timeline_mode: String = "historical",
	mastery_level: int = 0,
	legacy_dossier_id: String = "",
	free_mode_2026: bool = false
) -> void:
	_catalog = catalog
	_audio_mgr = audio_mgr
	_live_state_ref = null
	_free_mode_2026 = free_mode_2026
	var seed_val: int = custom_seed
	if seed_val <= 0:
		seed_val = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 1001
	_session = CandidacySystemScript.start_candidacy(country_id, catalog, seed_val, not free_mode_2026, [], difficulty_mode, timeline_mode, mastery_level, legacy_dossier_id)
	_refresh_view(false)


func start_midterm_for_state(live_state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_catalog = catalog
	_audio_mgr = audio_mgr
	_live_state_ref = live_state
	_free_mode_2026 = false
	_session = CandidacySystemScript.start_midterm_election(live_state, catalog)
	_refresh_view(false)


func _is_midterm() -> bool:
	return str(_session.get("mode", "prologue")) == "midterm"


func _get_theme_era() -> int:
	if _free_mode_2026:
		return 3
	return clampi(int(_live_state_ref.era), 1, 3) if _is_midterm() and _live_state_ref != null else 1


func _refresh_view(_animate_poll: bool) -> void:
	_scroll.scroll_vertical = 0
	mouse_filter = Control.MOUSE_FILTER_STOP
	fit_safe_area()
	begin(_get_theme_era())
	var news: Array = _session.get("alt_bulletins", []) as Array
	if bool(_session.get("completed", false)):
		_build_result()
	elif not bool(_session.get("bulletin_acknowledged", true)) and not news.is_empty():
		_build_news(news)
	else:
		_build_debate()
	finish()


func _build_news(news: Array) -> void:
	body.add_child(kit.gap(16.0))
	body.add_child(kit.note("Janeiro de 1938", 15.0))
	var t: Label = kit.head("O mundo começou diferente", 40.0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(14.0))
	body.add_child(kit.rule())
	for b_v: Variant in news:
		var b: Dictionary = b_v as Dictionary
		body.add_child(kit.gap(16.0))
		var h: Label = kit.head(EraKitScript.pretty(str(b.get("headline", ""))), 24.0)
		h.name = "NewspaperHeadlineLabel"
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(h)
		body.add_child(kit.gap(4.0))
		body.add_child(kit.body(plain(str(b.get("body", "")))))
	footer.add_child(kit.main_btn("ProceedToDebatesBtn", "Ir para os debates", func() -> void:
		CandidacySystemScript.acknowledge_bulletin(_session)
		_refresh_view(false)
	))


func _build_debate() -> void:
	var debate: Dictionary = CandidacySystemScript.get_current_debate(_session, _catalog)
	if debate.is_empty():
		return
	var top: HBoxContainer = kit.hbox(10.0)
	var where: Label = kit.note("Debate %d de %d" % [int(_session.get("debate_index", 0)) + 1, maxi(1, int(_session.get("total_debates", 5)))], 15.0)
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not _is_midterm():
		var back: Button = kit.icon_btn("CandidacyBackButton", "voltar", "Voltar", func() -> void: back_requested.emit())
		var pull: MarginContainer = MarginContainer.new()
		pull.add_theme_constant_override("margin_left", -Kit.px(12.0))
		pull.add_child(back)
		top.add_child(pull)
		top.add_theme_constant_override("separation", 0)
	top.add_child(where)
	var day: Label = Kit.label("Dia %d de %d" % [int(_session.get("day", 1)), maxi(1, int(_session.get("total_days", 14)))], 15.0, kit.muted)
	day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(day)
	body.add_child(top)
	var votes: float = float(_session.get("polling_pct", 50.0))
	body.add_child(kit.big_stat("%.0f%%" % votes, "dos votos. Precisa de 50%.", 54.0))
	body.add_child(kit.gap(4.0))
	var bar: Control = kit.bar(votes / 100.0, kit.accent, 6.0, 0.5)
	bar.name = "PollBar"
	body.add_child(bar)
	body.add_child(kit.gap(24.0))
	var mult: float = float(debate.get("vote_multiplier", 1.0))
	if bool(debate.get("is_repercussion", false)):
		var weight: RegEx = RegEx.create_from_string("\\s*\\(peso[^)]*\\)")
		var rep: HBoxContainer = kit.alert_row(weight.sub(plain(str(debate.get("repercussion_reason", ""))), "") + " Esta resposta vale mais votos.")
		rep.name = "RepercussionBanner"
		body.add_child(rep)
		body.add_child(kit.gap(18.0))
	var t: Label = kit.head(str(debate.get("title", "")).strip_edges(), 30.0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(6.0))
	body.add_child(kit.body(plain(str(debate.get("prompt", "")))))
	body.add_child(kit.gap(20.0))
	body.add_child(kit.rule())
	for ch_v: Variant in (debate.get("choices", []) as Array):
		var ch: Dictionary = ch_v as Dictionary
		var cid: String = str(ch.get("id", ""))
		var delta: float = float(ch.get("vote_delta", 0.0))
		var r: Button = kit.row("Decree_%s" % cid, str(ch.get("label", "")), plain(str(ch.get("description", "")).strip_edges()), "%s%.0f%%" % ["+" if delta >= 0.0 else "−", absf(delta)], Callable(), Color(0, 0, 0, 0), 74.0)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.pressed.connect(func() -> void:
			CandidacySystemScript.answer_debate(_session, _catalog, cid)
			_refresh_view(true)
		)
		UIFxScript.bind_button(r, _audio_mgr, "click", false)
		var v: Label = r.find_child("RowValue", true, false) as Label
		v.add_theme_font_size_override("font_size", Kit.px(22.0))
		v.add_theme_color_override("font_color", kit.accent if delta >= 0.0 else kit.danger)
		var extra: Array = _choice_tags(ch)
		if not extra.is_empty():
			r.find_child("RowTitle", true, false).get_parent().add_child(kit.tags(extra))
		body.add_child(r)
	body.add_child(kit.gap(12.0))
	body.add_child(kit.note(plain(str(debate.get("tutorial_hint", "")))))
	help_link("CandidacyHelpButton", func() -> void: help_requested.emit("", []))
	var skip: Button = kit.link("SkipDebatesButton", "Pular os debates", _skip_debates, kit.muted)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.add_child(skip)


func _choice_tags(ch: Dictionary) -> Array:
	var out: Array = []
	var prom: Variant = ch.get("promise", null)
	if typeof(prom) == TYPE_DICTIONARY:
		out.append(["Vira promessa: cumprir até o %dº turno" % int((prom as Dictionary).get("deadline_turn", 4)), 0])
	var sb: Dictionary = ch.get("start_bonus", {}) as Dictionary
	if float(sb.get("treasury", 0.0)) != 0.0:
		out.append([signed_money(float(sb["treasury"])), 1 if float(sb["treasury"]) > 0.0 else -1])
	for b: Array in BONUSES:
		var v: float = float(sb.get(str(b[0]), 0.0))
		if v != 0.0:
			out.append(["%s %+.0f" % [str(b[1]), v], 1 if v > 0.0 else -1])
	var tens: float = float(sb.get("tension_delta", 0.0))
	if tens != 0.0:
		out.append(["Tensão %+.0f" % tens, -1 if tens > 0.0 else 1])
	return out


## Responde o resto com a postura equilibrada, sem criar promessas.
func _skip_debates() -> void:
	while not bool(_session.get("completed", false)):
		var id: String = CandidacySystemScript.get_choice_id_for_stance(_session, _catalog, "balanced")
		if not bool(CandidacySystemScript.answer_debate(_session, _catalog, id).get("ok", false)):
			break
	_refresh_view(false)


func _build_result() -> void:
	var mid: bool = _is_midterm()
	var votes: float = float(_session.get("polling_pct", 50.0))
	var won: bool = votes >= 50.0
	body.add_child(kit.gap(40.0))
	body.add_child(kit.note(str(_session.get("year_label", "")) if mid else ("Janeiro de 2026" if _free_mode_2026 else "Janeiro de 1938"), 15.0))
	var big: Label = kit.head("%.0f%%" % votes, 112.0, kit.accent)
	big.name = "ResultVotes"
	big.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top: HBoxContainer = kit.hbox(8.0)
	top.add_child(big)
	var seal: TextureRect = BrandMarkScript.seal(BrandMarkScript.FREE_MODE_LOOK if _free_mode_2026 else _get_theme_era(), 132.0)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(seal)
	body.add_child(top)
	body.add_child(kit.body("dos votos. Você venceu." if won else "dos votos. Você governa em coalizão.", 16.0, kit.muted))
	body.add_child(kit.gap(24.0))
	var t: Label = kit.head("Mais um mandato" if mid else "Agora o governo é seu", 30.0)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	body.add_child(kit.gap(12.0))
	var card: VBoxContainer = kit.vbox()
	card.name = "InaugurationCard"
	body.add_child(card)
	var promises: Array = []
	var preview: RefCounted = null
	if mid and _live_state_ref != null:
		var shift: float = roundf((votes - 48.0) * 0.42 * 10.0) / 10.0
		var sb: Dictionary = _session.get("start_bonuses", {}) as Dictionary
		var nat: Dictionary = _live_state_ref.nation as Dictionary
		promises = (_session.get("promises", []) as Array).slice(0, 2)
		card.add_child(kit.stats([
			["%.0f%%" % clampf(float(nat.get("approval", 50.0)) + shift, 20.0, 96.0), "de aprovação"],
			[money(float(nat.get("treasury", 0.0)) + float(sb.get("treasury", 0.0)) * 0.65), "em caixa"],
			["%.0f" % (float(nat.get("research_points", 0.0)) + float(sb.get("research_points", 0.0))), "P&D"]
		], 24.0))
	elif not mid:
		preview = CandidacySystemScript.finalize_into_game_state(_session, _catalog, 193801)
		promises = preview.campaign_promises
		card.add_child(kit.stats([
			["%.0f%%" % float(preview.nation.get("approval", 60.0)), "de aprovação"],
			[money(float(preview.nation.get("treasury", 100.0))), "em caixa"],
			["%.0f" % float(preview.nation.get("research_points", 20.0)), "P&D"]
		], 24.0))
	if promises.is_empty():
		body.add_child(kit.gap(18.0))
		body.add_child(kit.note("Você não fez nenhuma promessa.", 15.0))
	else:
		body.add_child(kit.section("O que você prometeu"))
		var cut: RegEx = RegEx.create_from_string("\\s+até o Turno \\d+\\.?$")
		for p_v: Variant in promises:
			var p: Dictionary = p_v as Dictionary
			body.add_child(kit.row("Promise_%s" % str(p.get("id", "")), plain(cut.sub(str(p.get("title", "")), "")), "", "%dº turno" % int(p.get("deadline_turn", 4))))
		body.add_child(kit.gap(12.0))
		body.add_child(kit.note("Cumprir rende 8% de aprovação e $ 20M. Quebrar custa 10% de aprovação."))
	if mid:
		footer.add_child(kit.main_btn("ResumeMandateButton", "Voltar ao governo", func() -> void: midterm_election_completed.emit(_session), 20.0, 54.0, "turn_advance"))
	else:
		footer.add_child(kit.main_btn("StartMandateButton", "Formar o gabinete", func() -> void: candidacy_finished.emit(preview), 20.0, 54.0, "turn_advance"))
