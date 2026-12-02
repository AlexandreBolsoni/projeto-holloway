class_name FreeModeEndings
extends RefCounted
## Catálogo Oficial e Avaliador Matemático dos 8 Finais Exclusivos do MODO LIVRE (LORE_BIBLE.md):
## - 4 Vitórias: Soberano Absoluto do Globo, O Mestre das Sombras, Federação Global Pacífica,
##   Arquitetos do Caos Lucrativo.
## - 4 Quedas: O Império que Caiu (pós-apogeu >= 45%), Desmascarado pelo Mundo (>= 3 bandeiras falsas),
##   Fragmentação Interna (aprovação <= 8% por 2 turnos consecutivos com aviso prévio),
##   Colapso da Máquina de Guerra (caixa <= -$ 220M por 2 turnos consecutivos com aviso prévio).
## - Zero emojis Unicode (apenas IconRegistry) e sanitização rigorosa sem "{...}" cruas.

const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")

const FREE_MODE_ENDINGS_CATALOG: Array = [
	{
		"id": "fm_victory_sovereign_globe",
		"index": 1,
		"is_victory": true,
		"badge_icon": "crown",
		"title": "Soberano Absoluto do Globo",
		"mystery_title": "Final Livre I · Trono Planetário",
		"counterfactual_hint": "E se sua nação alcançasse 90%+ do globo sob sua bandeira ou aliança formal?"
	},
	{
		"id": "fm_victory_shadow_master",
		"index": 2,
		"is_victory": true,
		"badge_icon": "spy",
		"title": "O Mestre das Sombras",
		"mystery_title": "Final Livre II · A Mão Invisível",
		"counterfactual_hint": "E se você dominasse 60%+ do mapa instigando 5+ guerras nos bastidores mantendo Legitimidade >= 60%?"
	},
	{
		"id": "fm_victory_peaceful_federation",
		"index": 3,
		"is_victory": true,
		"badge_icon": "dove",
		"title": "Federação Global Pacífica",
		"mystery_title": "Final Livre III · Concórdia Mundial",
		"counterfactual_hint": "E se 80%+ das nações do globo se unissem sob suas alianças vinculantes com Legitimidade >= 80%?"
	},
	{
		"id": "fm_victory_chaos_architects",
		"index": 4,
		"is_victory": true,
		"badge_icon": "treasury",
		"title": "Arquitetos do Caos Lucrativo",
		"mystery_title": "Final Livre IV · Cofre do Século",
		"counterfactual_hint": "E se seu Tesouro ultrapassasse $ 2,5B vendendo armamentos e suprimentos para 6+ conflitos regionais?"
	},
	{
		"id": "fm_defeat_fallen_empire",
		"index": 5,
		"is_victory": false,
		"badge_icon": "flag_white",
		"title": "O Império que Caiu",
		"mystery_title": "Queda Livre V · Do Apogeu às Cinzas",
		"counterfactual_hint": "Desfecho desbloqueado ao atingir 45%+ do globo e depois perder conquistas em efeito dominó até capitular."
	},
	{
		"id": "fm_defeat_unmasked",
		"index": 6,
		"is_victory": false,
		"badge_icon": "warning",
		"title": "Desmascarado pelo Mundo",
		"mystery_title": "Queda Livre VI · Conspiração Exposta",
		"counterfactual_hint": "Desfecho desbloqueado ao ser exposto em 3+ Bandeiras Falsas e sucumbir à Coalizão Global."
	},
	{
		"id": "fm_defeat_internal_fragmentation",
		"index": 7,
		"is_victory": false,
		"badge_icon": "shield",
		"title": "Fragmentação Interna",
		"mystery_title": "Queda Livre VII · Ruptura Doméstica",
		"counterfactual_hint": "Desfecho desbloqueado se a Aprovação Popular permanecer <= 8% por 2 turnos consecutivos sob sobrecarga imperial."
	},
	{
		"id": "fm_defeat_bankruptcy",
		"index": 8,
		"is_victory": false,
		"badge_icon": "trend_down",
		"title": "Colapso da Máquina de Guerra",
		"mystery_title": "Queda Livre VIII · Insolvência Imperial",
		"counterfactual_hint": "Desfecho desbloqueado se o Caixa permanecer <= -$ 220M por 2 turnos consecutivos sem correção fiscal."
	}
]


static func get_catalog() -> Array:
	return FREE_MODE_ENDINGS_CATALOG.duplicate(true)


static func get_ending_ids() -> Array[String]:
	var ids: Array[String] = []
	for item_v: Variant in FREE_MODE_ENDINGS_CATALOG:
		ids.append(str((item_v as Dictionary).get("id", "")))
	return ids


static func evaluate_endings(state: RefCounted) -> Dictionary:
	if state == null:
		return {}
	if state.game_over:
		return state.ending_record if typeof(state.ending_record) == TYPE_DICTIONARY else {}

	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var total_t: float = maxf(1.0, float(state.territories.size()))
	var share: float = float(owned.size()) / total_t
	state.peak_territory_share = maxf(state.peak_territory_share, share)

	var leg: float = float(pn.get("legitimacy", 72.0))
	var tr: float = float(pn.get("treasury", 0.0))
	var app: float = float(pn.get("approval", 62.0))

	# Count formal allies for global control/federation thresholds
	var allied_cnt: int = 0
	for cid_v: Variant in state.nations.keys():
		var cid: String = str(cid_v)
		if cid != pid and not owned.has(cid) and TreatySystemScript.has_active_treaty(state, pid, cid, TreatySystemScript.TYPE_ALLIANCE):
			allied_cnt += 1
	var allied_share: float = float(owned.size() + allied_cnt) / total_t

	# Track 2-consecutive-turn fairness counters for domestic defeats (Rule #1!)
	if tr <= -220.0:
		state.critical_bankruptcy_turns += 1
		if state.critical_bankruptcy_turns == 1:
			state.push_event("ALERTA CRÍTICO (1 TURNO) · RISCO DE FALÊNCIA IMPERIAL: Caixa em $ %.0fM! Reduza gastos ou encerre frentes no próximo turno para evitar o Colapso da Máquina de Guerra." % tr)
	else:
		state.critical_bankruptcy_turns = 0

	if app <= 8.0:
		state.critical_approval_turns += 1
		if state.critical_approval_turns == 1:
			state.push_event("ALERTA CRÍTICO (1 TURNO) · RISCO DE FRAGMENTAÇÃO INTERNA: Aprovação em %.0f%%! Estabilize o país no próximo turno para evitar ruptura institucional." % app)
	else:
		state.critical_approval_turns = 0

	# 1. EVALUATE 4 DEFEATS (Strict fairness: domestic collapse requires 2 consecutive critical turns!)
	var defeat_id: String = ""
	if owned.is_empty():
		if state.peak_territory_share >= 0.45:
			defeat_id = "fm_defeat_fallen_empire"
		elif state.exposed_false_flags_count >= 3:
			defeat_id = "fm_defeat_unmasked"
		else:
			defeat_id = "fm_defeat_internal_fragmentation"
	elif state.exposed_false_flags_count >= 3 and not state.active_coalition_ids.is_empty() and owned.size() <= 1 and leg <= 15.0:
		defeat_id = "fm_defeat_unmasked"
	elif state.critical_bankruptcy_turns >= 2:
		defeat_id = "fm_defeat_bankruptcy"
	elif state.critical_approval_turns >= 2:
		defeat_id = "fm_defeat_internal_fragmentation"

	if not defeat_id.is_empty():
		var def_rec: Dictionary = build_ending_record(state, defeat_id)
		state.ending_record = def_rec
		state.pending_ending = def_rec
		state.game_over = true
		if not state.triggered_ending_ids.has(defeat_id):
			state.triggered_ending_ids.append(defeat_id)
		return def_rec

	# 2. EVALUATE 4 VICTORIES (each triggers once; player may continue sandbox freely!)
	var victory_id: String = ""
	if allied_share >= 0.90 and not state.triggered_ending_ids.has("fm_victory_sovereign_globe"):
		victory_id = "fm_victory_sovereign_globe"
	elif share >= 0.60 and state.instigated_wars_count >= 5 and leg >= 60.0 and not state.triggered_ending_ids.has("fm_victory_shadow_master"):
		victory_id = "fm_victory_shadow_master"
	elif allied_share >= 0.80 and leg >= 80.0 and not state.triggered_ending_ids.has("fm_victory_peaceful_federation"):
		victory_id = "fm_victory_peaceful_federation"
	elif tr >= 2500.0 and state.arms_sales_wars_fed >= 6 and not state.triggered_ending_ids.has("fm_victory_chaos_architects"):
		victory_id = "fm_victory_chaos_architects"

	if victory_id.is_empty():
		return {}

	var vic_rec: Dictionary = build_ending_record(state, victory_id)
	state.triggered_ending_ids.append(victory_id)
	state.ending_record = vic_rec
	state.pending_ending = vic_rec
	state.victory_completed = true
	return vic_rec


static func build_ending_record(state: RefCounted, ending_id: String) -> Dictionary:
	var ctx: Dictionary = FreeModeStoryEngineScript.build_context_variables(state)
	var tokens: Dictionary = (ctx["tokens"] as Dictionary).duplicate(true)
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var leg: float = float(pn.get("legitimacy", 72.0))
	var tr: float = float(pn.get("treasury", 0.0))

	tokens["{territories_owned}"] = str(owned.size())
	tokens["{peak_pct}"] = "%.0f%%" % (state.peak_territory_share * 100.0)
	tokens["{instigated_wars}"] = str(state.instigated_wars_count)
	tokens["{exposed_flags}"] = str(state.exposed_false_flags_count)
	tokens["{arms_wars}"] = str(state.arms_sales_wars_fed)
	tokens["{date_label}"] = state.get_date_label()

	var is_victory: bool = true
	var icon_id: String = "trophy"
	var title_tpl: String = ""
	var subtitle_tpl: String = ""
	var body_tpl: String = ""
	var lesson_tpl: String = ""

	match ending_id:
		"fm_victory_sovereign_globe":
			is_victory = true
			icon_id = "crown"
			title_tpl = "Soberano Absoluto do Globo"
			subtitle_tpl = "{country} unificou mais de 90% do planeta em {date_label}"
			body_tpl = "Partindo de {region}, {country} reescreveu a ordem global sob sua bandeira e rede de alianças formais. Liderado por {flagship_unit} e superando a oposição de {rival}, nenhum bloco restou capaz de contestar sua supremacia."
			lesson_tpl = "Vitória de Dominação registrada na Sala de Legado. Você pode continuar jogando livremente neste mapa!"
		"fm_victory_shadow_master":
			is_victory = true
			icon_id = "spy"
			title_tpl = "O Mestre das Sombras"
			subtitle_tpl = "{instigated_wars} guerras instigadas nos bastidores com Legitimidade preservada"
			body_tpl = "Enquanto potências como {rival} se desgastavam em disputas engenhosamente provocadas, {country} expandiu-se por mais de 60% do globo preservando sua assinatura limpa e respeitada diante de {ally}."
			lesson_tpl = "Vitória de Intriga registrada na Sala de Legado. Continue manipulando os bastidores ou busque outro final!"
		"fm_victory_peaceful_federation":
			is_victory = true
			icon_id = "dove"
			title_tpl = "Federação Global Pacífica"
			subtitle_tpl = "Mais de 80% do globo unido sob tratados vinculantes e alta Legitimidade"
			body_tpl = "Sob a doutrina de {archetype}, {country} transformou rivalidades históricas em tratados duradouros ao lado de {ally} e {neighbor}. A diplomacia venceu o século XXI sem depender do medo."
			lesson_tpl = "Vitória Diplomática registrada na Sala de Legado. O Modo Livre continua aberto para liderar a federação!"
		"fm_victory_chaos_architects":
			is_victory = true
			icon_id = "treasury"
			title_tpl = "Arquitetos do Caos Lucrativo"
			subtitle_tpl = "Mais de $ 2,5B acumulados alimentando {arms_wars} conflitos regionais"
			body_tpl = "Os estaleiros e fábricas de {country} — simbolizados por {flagship_unit} — converteram as tensões de {rival} em reservas monumentais no Tesouro, fazendo de sua economia a verdadeira dona do século."
			lesson_tpl = "Vitória Econômica registrada na Sala de Legado. Siga expandindo seu império financeiro livremente!"
		"fm_defeat_fallen_empire":
			is_victory = false
			icon_id = "flag_white"
			title_tpl = "O Império que Caiu"
			subtitle_tpl = "Do apogeu sobre {peak_pct} do globo até a capitulação em {date_label}"
			body_tpl = "{country} chegou a governar {peak_pct} das nações influentes do planeta, mas a Sobrecarga Imperial, rebeliões coordenadas e a contra-ofensiva de {rival} desmantelaram suas conquistas em efeito dominó até a queda final."
			lesson_tpl = "Lição histórica: ao ultrapassar 40% do mapa, consolide guarnições, eleve a Legitimidade e neutralize coalizões antes de novas invasões."
		"fm_defeat_unmasked":
			is_victory = false
			icon_id = "warning"
			title_tpl = "Desmascarado pelo Mundo"
			subtitle_tpl = "{exposed_flags} operações de Bandeira Falsa expostas perante a Coalizão Global"
			body_tpl = "Após múltiplas conspirações reveladas à imprensa internacional, antigas rivalidades desapareceram: potências lideradas por {rival} uniram-se em frente conjunta para derrubar o governo de {country}."
			lesson_tpl = "Lição histórica: intercale operações de Bastidores com mediações de paz e evite repetir Bandeira Falsa com Legitimidade baixa."
		"fm_defeat_bankruptcy":
			is_victory = false
			icon_id = "trend_down"
			title_tpl = "Colapso da Máquina de Guerra"
			subtitle_tpl = "Insolvência soberana confirmada após 2 trimestres críticos em {date_label}"
			body_tpl = "Os custos exponenciais de ocupação, guarnições e frentes abertas contra {rival} drenaram o Tesouro de {country} abaixo do ponto de retorno, paralisando as Forças Armadas e o Estado."
			lesson_tpl = "Lição histórica: acompanhe a previsão fiscal na aba PAÍS, use o Auto-Recrutamento com trava de caixa e pause lotes na Oficina em déficit."
		_:
			is_victory = false
			icon_id = "shield"
			title_tpl = "Fragmentação Interna"
			subtitle_tpl = "Ruptura institucional sob desgaste doméstico e sobrecarga em {date_label}"
			body_tpl = "Pressionado simultaneamente pela Sobrecarga Imperial e pela queda contínua de confiança popular, o governo de {country} perdeu sustentação política interna diante da crise com {rival}."
			lesson_tpl = "Lição histórica: mantenha investimentos em Saúde e estabilidade interna sempre que expandir fronteiras."

	var title_txt: String = FreeModeStoryEngineScript.resolve_text(title_tpl, tokens)
	var subtitle_txt: String = FreeModeStoryEngineScript.resolve_text(subtitle_tpl, tokens)
	var body_txt: String = FreeModeStoryEngineScript.resolve_text(body_tpl, tokens)
	var lesson_txt: String = FreeModeStoryEngineScript.resolve_text(lesson_tpl, tokens)

	var highlights: Array[String] = []
	for tag_v: Variant in state.story_tags:
		var clean_tag: String = FreeModeStoryEngineScript.resolve_text(str(tag_v), tokens)
		if not clean_tag.is_empty() and highlights.size() < 4:
			highlights.append(clean_tag)
	if highlights.is_empty():
		highlights.append(FreeModeStoryEngineScript.resolve_text("Conduziu {country} atingindo pico territorial de {peak_pct}.", tokens))

	return {
		"id": ending_id,
		"is_victory": is_victory,
		"can_continue_sandbox": is_victory,
		"icon": icon_id,
		"title": title_txt,
		"subtitle": subtitle_txt,
		"summary": subtitle_txt,
		"narrative": body_txt,
		"lesson": lesson_txt,
		"highlights": highlights,
		"country_id": pid,
		"country_name": state.get_nation_name(pid),
		"ended_at_date": state.get_date_label(),
		"total_turns": state.turn,
		"territories_owned": owned.size(),
		"peak_territory_share": state.peak_territory_share,
		"overstretch_index": state.overstretch_index,
		"coalition_size": state.active_coalition_ids.size(),
		"final_score": roundf((float(owned.size()) * 45.0 + state.peak_territory_share * 200.0 + leg * 2.5 + maxf(0.0, tr) * 0.2 + float(state.story_tags.size()) * 15.0) * 10.0) / 10.0
	}
