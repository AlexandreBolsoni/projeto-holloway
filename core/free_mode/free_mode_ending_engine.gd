class_name FreeModeEndingEngine
extends RefCounted
## Motor de 8 Finais Dinâmicos Paramétricos do MODO LIVRE (40 Nações Contemporâneas 2026+):
## - Gera crônicas personalizadas por nação, região, arquétipo, aliado, rival, veículo 3D destaque
##   e decisões registradas (story_tags), garantindo ZERO placeholders cruas "{...}".
## - Todos os 7 marcos de vitória/legado oferecem "CONTINUAR JOGANDO LIVREMENTE" (sandbox infinito!),
##   e cada marco dispara apenas uma vez por campanha (via state.triggered_ending_ids).

const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const FreeModeStoryEngineScript = preload("res://core/free_mode/free_mode_story_engine.gd")

const ENDING_IDS: Array[String] = [
	"fm_ending_hegemony",
	"fm_ending_peace_architect",
	"fm_ending_shadow_master",
	"fm_ending_tech_superpower",
	"fm_ending_energy_empire",
	"fm_ending_phoenix",
	"fm_ending_decade_2036",
	"fm_ending_regime_fall"
]


static func evaluate_endings(state: RefCounted) -> Dictionary:
	if state == null:
		return {}
	if state.game_over:
		return state.ending_record if typeof(state.ending_record) == TYPE_DICTIONARY else {}

	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var total_t: int = maxi(1, state.territories.size())
	var share: float = float(owned.size()) / float(total_t)
	var leg: float = float(pn.get("legitimacy", 70.0))
	var tr: float = float(pn.get("treasury", 0.0))
	var app: float = float(pn.get("approval", 60.0))
	var ind: float = float(pn.get("industry", 50.0))
	var res: float = float(pn.get("research", 50.0))

	var active_treaties_cnt: int = 0
	var active_trade_cnt: int = 0
	var allied_cnt: int = 0
	for tr_v: Variant in state.treaties:
		var td: Dictionary = tr_v as Dictionary
		if str(td.get("status", "")) != "active":
			continue
		if str(td.get("party_a", "")) != pid and str(td.get("party_b", "")) != pid:
			continue
		active_treaties_cnt += 1
		var ttype: String = str(td.get("type", ""))
		if ttype == TreatySystemScript.TYPE_TRADE_RESOURCES:
			active_trade_cnt += 1
		elif ttype == TreatySystemScript.TYPE_ALLIANCE:
			allied_cnt += 1

	var allied_share: float = float(owned.size() + allied_cnt) / float(total_t)
	var active_bp_service: int = 0
	for bp_v: Variant in state.blueprints:
		if int((bp_v as Dictionary).get("in_service", 0)) > 0:
			active_bp_service += 1

	# 1. DEFEAT CHECK (8: Queda do Regime — always interrupts!)
	if owned.is_empty() or tr <= -220.0 or app <= 8.0:
		var reason_txt: String = "a perda de todos os territórios sob sua bandeira"
		if tr <= -220.0:
			reason_txt = "a insolvência soberana do Tesouro Nacional sob custos insustentáveis"
		elif app <= 8.0:
			reason_txt = "o esgotamento da estabilidade interna e da confiança popular"
		var def_rec: Dictionary = build_ending_record(state, "fm_ending_regime_fall", reason_txt)
		state.ending_record = def_rec
		state.pending_ending = def_rec
		state.game_over = true
		if not state.triggered_ending_ids.has("fm_ending_regime_fall"):
			state.triggered_ending_ids.append("fm_ending_regime_fall")
		return def_rec

	# 2. VICTORY & MILESTONE CHECKS (each triggers once; player may continue sandbox freely!)
	var chosen_id: String = ""
	if (owned.size() >= 12 or share >= 0.30 or allied_share >= 0.85) and not state.triggered_ending_ids.has("fm_ending_hegemony"):
		chosen_id = "fm_ending_hegemony"
	elif leg >= 88.0 and active_treaties_cnt >= 4 and state.active_wars.is_empty() and not state.triggered_ending_ids.has("fm_ending_peace_architect"):
		chosen_id = "fm_ending_peace_architect"
	elif state.instigated_wars_count >= 3 and state.exposed_false_flags_count == 0 and tr >= 120.0 and not state.triggered_ending_ids.has("fm_ending_shadow_master"):
		chosen_id = "fm_ending_shadow_master"
	elif ind >= 85.0 and res >= 85.0 and tr >= 400.0 and active_bp_service >= 2 and not state.triggered_ending_ids.has("fm_ending_tech_superpower"):
		chosen_id = "fm_ending_tech_superpower"
	elif state.oil_industry_level >= 3 and active_trade_cnt >= 3 and tr >= 250.0 and not state.triggered_ending_ids.has("fm_ending_energy_empire"):
		chosen_id = "fm_ending_energy_empire"
	elif state.homeland_recaptured and not state.triggered_ending_ids.has("fm_ending_phoenix"):
		chosen_id = "fm_ending_phoenix"
	elif state.turn >= 40 and not state.triggered_ending_ids.has("fm_ending_decade_2036"):
		chosen_id = "fm_ending_decade_2036"

	if chosen_id.is_empty():
		return {}

	var rec: Dictionary = build_ending_record(state, chosen_id)
	state.triggered_ending_ids.append(chosen_id)
	state.ending_record = rec
	state.pending_ending = rec
	if not state.victory_completed:
		state.victory_completed = true
	return rec


static func build_ending_record(state: RefCounted, ending_id: String, extra_reason: String = "") -> Dictionary:
	var ctx: Dictionary = FreeModeStoryEngineScript.build_context_variables(state)
	var tokens: Dictionary = (ctx["tokens"] as Dictionary).duplicate(true)
	var pid: String = state.player_country_id
	var pn: Dictionary = state.nations.get(pid, {}) as Dictionary
	var owned: Array[String] = state.get_owned_territories(pid)
	var leg: float = float(pn.get("legitimacy", 72.0))
	var tr: float = float(pn.get("treasury", 0.0))

	tokens["{territories_owned}"] = str(owned.size())
	tokens["{treaties_count}"] = str(state.treaties.size())
	tokens["{instigated_wars}"] = str(state.instigated_wars_count)
	tokens["{date_label}"] = state.get_date_label()
	tokens["{reason}"] = extra_reason if not extra_reason.is_empty() else "o cerco estratégico das potências rivais"

	var is_victory: bool = (ending_id != "fm_ending_regime_fall")
	var icon_id: String = "trophy"
	var title_tpl: String = ""
	var subtitle_tpl: String = ""
	var body_tpl: String = ""
	var lesson_tpl: String = ""

	match ending_id:
		"fm_ending_hegemony":
			icon_id = "crown"
			title_tpl = "HEGEMONIA GLOBAL · A ERA DE {country}"
			subtitle_tpl = "{territories_owned} territórios sob sua bandeira em {date_label}"
			body_tpl = "Sob a doutrina de {archetype}, {country} redesenhou o mapa contemporâneo a partir de {region}. Sustentado por {flagship_unit} e superando a resistência de {rival}, seu governo consolidou supremacia estratégica incontestável."
			lesson_tpl = "Você pode continuar jogando livremente para consolidar o controle total das 40 nações ou mediar uma nova ordem mundial."
		"fm_ending_peace_architect":
			icon_id = "dove"
			title_tpl = "ARQUITETURA DA PAZ · LIDERANÇA DE {country}"
			subtitle_tpl = "Legitimidade global acima de 88% com diplomacia exemplar"
			body_tpl = "Em vez de incendiar fronteiras, {country} construiu uma rede estável de tratados com {ally} e parceiros de {region}. Mesmo sob pressões de {rival}, sua reputação diplomática intacta transformou sua capital em referência mundial de mediação."
			lesson_tpl = "O mundo respeita sua assinatura. Continue no modo livre para liderar alianças globais ou expandir sua indústria tecnológica."
		"fm_ending_shadow_master":
			icon_id = "spy"
			title_tpl = "MESTRE DAS SOMBRAS · A MÃO OCULTA DE {country}"
			subtitle_tpl = "{instigated_wars} conflitos instigados nos bastidores sem exposição"
			body_tpl = "Enquanto potências como {rival} exauriam divisões em guerras regionais, {country} prosperava em silêncio. Sem jamais ser desmascarado, seu serviço de bastidores reescreveu o equilíbrio de forças em {region} e no planeta."
			lesson_tpl = "Seu nome não consta nos relatórios oficiais — apenas nos cofres cheios. Continue expandindo sua influência oculta."
		"fm_ending_tech_superpower":
			icon_id = "rocket"
			title_tpl = "SUPERPOTÊNCIA TECNOLÓGICA · FUTURO DE {country}"
			subtitle_tpl = "Vanguarda industrial, P&D de elite e frota 3D moderna"
			body_tpl = "Com indústria e pesquisa acima de 85 pontos, {country} liderou o salto tecnológico do século XXI. Os projetos nacionais — liderados por {flagship_unit} — tornaram suas Forças Armadas e sua economia referência absoluta diante de {rival}."
			lesson_tpl = "Sua Oficina 3D domina a fronteira tecnológica. Continue projetando novas gerações de blindados, caças e navios."
		"fm_ending_energy_empire":
			icon_id = "oil"
			title_tpl = "IMPÉRIO ENERGÉTICO & MERCANTIL · {country}"
			subtitle_tpl = "Autonomia de refino Nível 3/3 e rotas comerciais globais"
			body_tpl = "Através de refinarias de nível máximo e tratados comerciais com {ally} e {neighbor}, {country} converteu rotas oceânicas e energia estratégica em prosperidade contínua, financiando um Tesouro invejado em todo o globo."
			lesson_tpl = "O comércio mundial pulsa pelos seus portos. Continue expandindo tratados e rotas mercantes no Mapa Vivo 3D."
		"fm_ending_phoenix":
			icon_id = "shield"
			title_tpl = "FÊNIX SOBERANA · A RECONQUISTA DE {country}"
			subtitle_tpl = "Retomada heroica da soberania após ofensiva rival"
			body_tpl = "Quando muitos davam {country} como vencido, o comando nacional reorganizou guarnições, mobilizou {flagship_unit} e reconquistou seu solo natal diante de {rival}, entrando para a história como símbolo de resiliência."
			lesson_tpl = "A soberania foi reconquistada com bravura. Fortaleça suas fronteiras e escreva o próximo capítulo."
		"fm_ending_decade_2036":
			icon_id = "medal"
			title_tpl = "BALANÇO DA DÉCADA (2026–2036) · {country}"
			subtitle_tpl = "10 anos de governança soberana em {region}"
			body_tpl = "Ao completar uma década no comando de {country} sob a linha de {archetype}, sua gestão contabiliza {territories_owned} territórios, alianças construídas com {ally} e rivalidades administradas frente a {rival}."
			lesson_tpl = "Uma década concluída com êxito! O Modo Livre continua indefinidamente — siga liderando {country} rumo a 2040 e além."
		_:
			is_victory = false
			icon_id = "flag_white"
			title_tpl = "QUEDA DO REGIME · O FIM DE UM CICLO EM {country}"
			subtitle_tpl = "Encerrado em {date_label} após {reason}"
			body_tpl = "A trajetória de {country} chegou ao limite diante de {reason}, sob intensa pressão de {rival}. Embora o governo tenha caído, os registros desta campanha servem de lição para a próxima estratégia."
			lesson_tpl = "Dica estratégica: proteja sempre a capital com guarnições, evite romper pactos sem reserva e mantenha saldo positivo antes de expandir."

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
		highlights.append(FreeModeStoryEngineScript.resolve_text("Conduziu {country} sob a doutrina de {archetype}.", tokens))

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
		"country_name": state.get_nation_name(pid),
		"ended_at_date": state.get_date_label(),
		"total_turns": state.turn,
		"territories_owned": owned.size(),
		"final_score": roundf((float(owned.size()) * 45.0 + leg * 2.5 + maxf(0.0, tr) * 0.2 + float(state.story_tags.size()) * 15.0) * 10.0) / 10.0
	}
