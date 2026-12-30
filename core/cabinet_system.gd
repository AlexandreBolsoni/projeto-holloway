class_name CabinetSystem
extends RefCounted

const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")

const APPOINT_TREASURY_COST: float = 15.0
const APPOINT_APPROVAL_PENALTY: float = 5.0
const APPOINT_COOLDOWN_TURNS: int = 2


static func compute_multipliers(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var multipliers: Dictionary = {
		"defense": 1.0,
		"economy": 1.0,
		"health": 1.0,
		"science": 1.0,
		"total_salary": 0.0,
		"avg_engagement": 50.0,
		"armored_doctrine_bonus": 0.0,
		"modular_complexity_reduction": 0
	}
	var engagement_sum: float = 0.0
	var count: int = 0

	for ministry: String in ["defense", "economy", "health", "science"]:
		if not state.cabinet.has(ministry):
			continue
		var slot: Dictionary = state.cabinet[ministry] as Dictionary
		var minister_id: String = str(slot.get("minister_id", ""))
		var minister: Dictionary = catalog.get_minister(minister_id)
		if minister.is_empty():
			continue

		var competence: float = float(minister.get("competence", 60.0))
		var doctrine_bonus: float = float(minister.get("doctrine_bonus", 0.08))
		var loyalty: float = float(slot.get("current_loyalty", 70.0))
		var loyalty_penalty: float = -0.10 if loyalty < 35.0 else 0.0

		var mult: float = clampf(0.75 + 0.005 * competence + doctrine_bonus + loyalty_penalty, 0.70, 1.40)
		multipliers[ministry] = mult
		multipliers["total_salary"] = float(multipliers["total_salary"]) + float(minister.get("salary", 7.0))
		engagement_sum += float(minister.get("popular_engagement", 55.0))
		count += 1

		var doctrine: String = str(minister.get("doctrine", ""))
		if doctrine == "armored_spearhead":
			multipliers["armored_doctrine_bonus"] = 0.12
		elif doctrine == "modular_engineering":
			multipliers["modular_complexity_reduction"] = 4

	var mp_bonuses: Dictionary = MegaprojectSystemScript.compute_permanent_bonuses(state, catalog)
	multipliers["modular_complexity_reduction"] = int(multipliers["modular_complexity_reduction"]) + int(mp_bonuses.get("complexity_reduction", 0))

	if count > 0:
		multipliers["avg_engagement"] = engagement_sum / float(count)
	return multipliers


static func apply_turn_effects(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var mults: Dictionary = compute_multipliers(state, catalog)
	var avg_engagement: float = float(mults.get("avg_engagement", 50.0))
	var spending_rate: float = float(state.budget.get("spending_rate", 1.0))
	var treasury: float = float(state.nation.get("treasury", 0.0))

	var approval_delta: float = (avg_engagement - 52.0) / 10.0
	if spending_rate >= 1.15:
		approval_delta -= 2.5
	if treasury < 0.0:
		approval_delta -= 4.0

	state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + approval_delta, 0.0, 100.0)

	var current_approval: float = float(state.nation.get("approval", 50.0))
	var loyalty_changes: Dictionary = {}
	var ministry_budget_keys: Dictionary = {
		"defense": "defense",
		"economy": "industry",
		"health": "health",
		"science": "science"
	}

	for ministry: String in ["defense", "economy", "health", "science"]:
		if not state.cabinet.has(ministry):
			continue
		var slot: Dictionary = state.cabinet[ministry] as Dictionary
		var b_key: String = str(ministry_budget_keys[ministry])
		var share: int = int(state.budget.get(b_key, 25))
		var delta: float = 0.0
		if share < 15:
			delta -= 5.0
		elif share >= 25:
			delta += 2.0
		if current_approval < 35.0:
			delta -= 3.0
		var new_loyalty: float = clampf(float(slot.get("current_loyalty", 70.0)) + delta, 0.0, 100.0)
		slot["current_loyalty"] = new_loyalty
		state.cabinet[ministry] = slot
		loyalty_changes[ministry] = delta

	return {
		"multipliers": mults,
		"approval_delta": approval_delta,
		"loyalty_changes": loyalty_changes
	}


static func appoint_minister(
	state: RefCounted,
	catalog: RefCounted,
	ministry: String,
	minister_id: String
) -> Dictionary:
	var minister: Dictionary = catalog.get_minister_for_era(minister_id, state.era)
	if minister.is_empty():
		return {"ok": false, "message": "Ministro não encontrado no catálogo."}
	if str(minister.get("ministry", "")) != ministry:
		return {"ok": false, "message": "Este candidato pertence a outra pasta ministerial."}

	var current_slot: Dictionary = state.cabinet.get(ministry, {}) as Dictionary
	if str(current_slot.get("minister_id", "")) == minister_id:
		return {"ok": false, "message": "Este ministro já ocupa a pasta selecionada."}

	var last_turn: int = int(current_slot.get("appointed_on_turn", -10))
	if state.turn > 1 and (state.turn - last_turn) < APPOINT_COOLDOWN_TURNS:
		return {
			"ok": false,
			"message": "Pasta em período de transição. Aguarde %d turno(s) para nova troca." % [APPOINT_COOLDOWN_TURNS - (state.turn - last_turn)]
		}

	var treasury: float = float(state.nation.get("treasury", 0.0))
	if treasury < APPOINT_TREASURY_COST:
		return {"ok": false, "message": "Tesouro insuficiente (custo: $ %.0fM)." % APPOINT_TREASURY_COST}

	state.nation["treasury"] = treasury - APPOINT_TREASURY_COST
	state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) - APPOINT_APPROVAL_PENALTY, 0.0, 100.0)
	state.cabinet[ministry] = {
		"minister_id": minister_id,
		"current_loyalty": float(minister.get("loyalty", 70.0)),
		"appointed_on_turn": state.turn
	}
	return {
		"ok": true,
		"message": "%s assumiu a pasta (%s)." % [str(minister.get("name", "")), str(minister.get("doctrine_label", ""))]
	}


## Nomeação inicial gratuita do Gabinete logo após a posse eleitoral (montagem do zero nas 4 pastas).
static func appoint_initial_cabinet(
	state: RefCounted,
	catalog: RefCounted,
	selections: Dictionary
) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado ou catálogo indisponível."}
	var required: Array[String] = ["defense", "economy", "health", "science"]
	for m_key: String in required:
		var mid: String = str(selections.get(m_key, ""))
		if mid.is_empty():
			return {"ok": false, "message": "Selecione um candidato para cada uma das 4 pastas ministeriais."}
		var m_def: Dictionary = catalog.get_minister_for_era(mid, state.era)
		if m_def.is_empty() or str(m_def.get("ministry", "")) != m_key:
			return {"ok": false, "message": "Candidato inválido para a pasta '%s'." % m_key}

	for m_key: String in required:
		var mid2: String = str(selections[m_key])
		var m_def2: Dictionary = catalog.get_minister_for_era(mid2, state.era)
		state.cabinet[m_key] = {
			"minister_id": mid2,
			"current_loyalty": float(m_def2.get("loyalty", 72.0)),
			"appointed_on_turn": 0
		}
	return {"ok": true, "message": "Gabinete de Estado empossado com sucesso nas 4 pastas."}


## Análise do Âmbito Geral (pressão política externa, tensão mundial, guerras, saúde, caixa e corrida científica).
static func analyze_global_context(state: RefCounted, _catalog: RefCounted = null) -> Dictionary:
	if state == null:
		return {
			"primary_tag": "peacetime_growth",
			"active_tags": ["peacetime_growth"],
			"hostile_count": 0,
			"active_wars": 0,
			"global_tension": 35.0,
			"summary_pt": "Ambiente internacional estável — momento favorável para industrialização e reformas estruturais."
		}

	var tension: float = float(state.global_tension)
	var player_fronts: int = state.get_active_fronts_count()
	var world_wars: int = 0
	for w_v: Variant in state.ai_wars:
		if str((w_v as Dictionary).get("status", "")) == "active":
			world_wars += 1
	var hostile_cnt: int = 0
	var tense_cnt: int = 0
	for cid_v: Variant in state.ai_nations.keys():
		var ai: Dictionary = state.ai_nations[cid_v] as Dictionary
		var rel: float = float(ai.get("relation_with_player", 0.0))
		if rel <= -30.0:
			hostile_cnt += 1
		elif rel < 0.0:
			tense_cnt += 1

	var treasury: float = float(state.nation.get("treasury", 100.0))
	var approval: float = float(state.nation.get("approval", 60.0))
	var health_avg: float = (float(state.nation.get("health", 55.0)) + float(state.nation.get("sanitation", 50.0))) * 0.5

	var tags: Array[String] = []
	if player_fronts > 0:
		tags.append("active_war")
	if tension >= 58.0 or hostile_cnt >= 2 or world_wars >= 2:
		tags.append("high_tension")
	if treasury < 60.0:
		tags.append("fiscal_crisis")
	if health_avg < 52.0:
		tags.append("health_emergency")
	if state.era >= 2 or float(state.nation.get("research", 35.0)) < 42.0:
		tags.append("tech_race")
	if approval < 52.0:
		tags.append("political_pressure")
	if tags.is_empty():
		tags.append("peacetime_growth")

	var primary_tag: String = tags[0]
	var pressure_label: String = "BAIXA"
	if player_fronts > 0 or tension >= 70.0 or hostile_cnt >= 3:
		pressure_label = "CRÍTICA"
	elif tension >= 50.0 or hostile_cnt >= 1 or world_wars >= 1:
		pressure_label = "ELEVADA"
	elif tense_cnt >= 2:
		pressure_label = "MODERADA"

	var summary_parts: Array[String] = []
	summary_parts.append("Tensão mundial em %.0f, com pressão %s" % [tension, pressure_label.to_lower()])
	if player_fronts > 0:
		summary_parts.append("%d %s" % [player_fronts, "guerra aberta" if player_fronts == 1 else "guerras abertas"])
	elif world_wars > 0:
		summary_parts.append("%d %s entre outros países" % [world_wars, "guerra" if world_wars == 1 else "guerras"])
	if hostile_cnt > 0:
		summary_parts.append("%d %s" % [hostile_cnt, "país hostil" if hostile_cnt == 1 else "países hostis"])
	if health_avg < 52.0:
		summary_parts.append("saúde e saneamento fracos")
	if treasury < 60.0:
		summary_parts.append("caixa apertado")
	if state.era >= 2:
		summary_parts.append("corrida por pesquisa")

	return {
		"primary_tag": primary_tag,
		"active_tags": tags,
		"pressure_label": pressure_label,
		"hostile_count": hostile_cnt,
		"world_wars": world_wars,
		"player_fronts": player_fronts,
		"global_tension": tension,
		"summary_pt": ", ".join(PackedStringArray(summary_parts)) + "."
	}


## Avalia o encaixe estratégico de um candidato a ministro para a conjuntura atual (e quando trocar se o cenário mudar).
static func evaluate_candidate_fit(state: RefCounted, catalog: RefCounted, minister: Dictionary) -> Dictionary:
	var ctx: Dictionary = analyze_global_context(state, catalog)
	var active_tags: Array = ctx.get("active_tags", []) as Array
	var ideal_contexts: Array = minister.get("ideal_contexts", []) as Array

	var matches: int = 0
	for it_v: Variant in ideal_contexts:
		if active_tags.has(str(it_v)):
			matches += 1

	var comp: float = float(minister.get("competence", 70.0))
	var eng: float = float(minister.get("popular_engagement", 55.0))
	var loy: float = float(minister.get("loyalty", 70.0))
	var sal: float = float(minister.get("salary", 7.0))

	var score: float = 52.0 + float(matches) * 18.0 + (comp - 70.0) * 0.45 + (loy - 65.0) * 0.22
	if active_tags.has("political_pressure") and eng >= 68.0:
		score += 12.0
	if active_tags.has("political_pressure") and eng < 48.0:
		score -= 10.0
	if active_tags.has("fiscal_crisis") and sal >= 9.0:
		score -= 12.0
	if active_tags.has("fiscal_crisis") and sal <= 6.5:
		score += 8.0
	if loy < 60.0 and active_tags.has("high_tension"):
		score -= 8.0

	var fit_int: int = clampi(roundi(score), 18, 98)
	var verdict_id: String = "balanced"
	var verdict_label: String = "EQUILIBRADO"
	if fit_int >= 74:
		verdict_id = "ideal"
		verdict_label = "IDEAL PARA O MOMENTO"
	elif fit_int < 54:
		verdict_id = "risky"
		verdict_label = "ARRISCADO AGORA"

	var reason_pt: String = ""
	if verdict_id == "ideal":
		reason_pt = "Forte sinergia com a conjuntura atual (%s): maximiza rendimento imediato da pasta." % str(ctx.get("pressure_label", "MODERADA"))
	elif verdict_id == "risky":
		reason_pt = "Perfil pouco favorecido pelo momento atual — custo, baixa lealdade ou baixo apelo popular aumentam risco político."
	else:
		reason_pt = "Escolha sólida e estável para o cenário atual, mantendo margem para ajustes futuros."

	return {
		"fit_score": fit_int,
		"verdict_id": verdict_id,
		"verdict_label": verdict_label,
		"reason_pt": reason_pt,
		"switch_when_pt": str(minister.get("switch_advice", "Reavalie esta pasta na aba Gabinete se o país entrar em guerra ou crise fiscal.")),
		"education": str(minister.get("education", "Formação Superior de Estado-Maior")),
		"pros": (minister.get("pros", []) as Array).duplicate(true),
		"cons": (minister.get("cons", []) as Array).duplicate(true),
		"context": ctx
	}
