class_name MilitaryAccessSystem
extends RefCounted
## Sistema Compartilhado de Autorizações de Passagem Militar e Corredores (GEO-2 / GEO-3 / GEO-4):
## - Separa estritamente Aliança, Trânsito Militar (transit), Staging Ofensivo (offensive_staging)
##   e Participação como Beligerante (o anfitrião NÃO entra automaticamente na guerra).
## - Avalia pedidos via Utility AI normalizada (0..100) com pesos por arquétipo no Modo Livre
##   e regras de bloco/relação/tensão no Modo História, devolvendo 4 resultados possíveis + justificativa pt-BR.
## - Implementa revogação com aviso de 1 turno durante guerra ativa (Opção B: open -> contested -12% -> blocked -28%).

const TerritorialAccessSystemScript = preload("res://core/territorial_access_system.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")

const SCOPE_TRANSIT: String = "transit"
const SCOPE_OFFENSIVE_STAGING: String = "offensive_staging"

const STATUS_ACTIVE: String = "active"
const STATUS_REVOCATION_PENDING: String = "revocation_pending"
const STATUS_REVOKED: String = "revoked"
const STATUS_EXPIRED: String = "expired"

const ARCHETYPE_WEIGHTS: Dictionary = {
	"peacemaker": {
		"gain": 0.22, "alliance": 0.34, "threat": 0.24, "comp": 0.14, "fit": -14.0,
		"retaliation": 0.36, "escalation": 0.38, "domestic": 0.24, "hegemony": 0.26
	},
	"regional_protector": {
		"gain": 0.28, "alliance": 0.36, "threat": 0.38, "comp": 0.16, "fit": -4.0,
		"retaliation": 0.30, "escalation": 0.26, "domestic": 0.18, "hegemony": 0.34
	},
	"pragmatist": {
		"gain": 0.32, "alliance": 0.26, "threat": 0.24, "comp": 0.34, "fit": 0.0,
		"retaliation": 0.32, "escalation": 0.22, "domestic": 0.20, "hegemony": 0.22
	},
	"opportunist": {
		"gain": 0.40, "alliance": 0.20, "threat": 0.34, "comp": 0.28, "fit": 8.0,
		"retaliation": 0.26, "escalation": 0.14, "domestic": 0.14, "hegemony": 0.18
	}
}


static func _get_auth_list(state: RefCounted) -> Array:
	if state == null:
		return []
	var arr_v: Variant = state.get("military_access_authorizations")
	if typeof(arr_v) == TYPE_ARRAY:
		return arr_v as Array
	return []


static func _is_free_mode(state: RefCounted) -> bool:
	return TerritorialAccessSystemScript._is_free_mode_state(state)


static func has_valid_access(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	required_scope: String = SCOPE_TRANSIT,
	allow_pending: bool = false
) -> bool:
	if state == null or grantor_id == beneficiary_id:
		return grantor_id == beneficiary_id
	var cur_turn: int = int(state.get("turn"))
	for a_v: Variant in _get_auth_list(state):
		var a: Dictionary = a_v as Dictionary
		var st: String = str(a.get("status", ""))
		if st != STATUS_ACTIVE and not (allow_pending and st == STATUS_REVOCATION_PENDING):
			continue
		if str(a.get("grantor_id", "")) != grantor_id or str(a.get("beneficiary_id", "")) != beneficiary_id:
			continue
		if cur_turn > int(a.get("expiry_turn", 0)):
			continue
		var tgt: String = str(a.get("target_country_id", ""))
		if not tgt.is_empty() and not target_country_id.is_empty() and tgt != target_country_id:
			continue
		var sc: String = str(a.get("scope", SCOPE_TRANSIT))
		if required_scope == SCOPE_OFFENSIVE_STAGING and sc != SCOPE_OFFENSIVE_STAGING:
			continue
		return true
	return false


static func get_active_authorization(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	allow_pending: bool = false
) -> Dictionary:
	if state == null:
		return {}
	var cur_turn: int = int(state.get("turn"))
	for a_v: Variant in _get_auth_list(state):
		var a: Dictionary = a_v as Dictionary
		var st: String = str(a.get("status", ""))
		if st != STATUS_ACTIVE and not (allow_pending and st == STATUS_REVOCATION_PENDING):
			continue
		if str(a.get("grantor_id", "")) != grantor_id or str(a.get("beneficiary_id", "")) != beneficiary_id:
			continue
		if cur_turn > int(a.get("expiry_turn", 0)):
			continue
		var tgt: String = str(a.get("target_country_id", ""))
		if not tgt.is_empty() and not target_country_id.is_empty() and tgt != target_country_id:
			continue
		return a.duplicate(true)
	return {}


static func evaluate_access_request(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	scope: String = SCOPE_OFFENSIVE_STAGING,
	compensation: float = 0.0
) -> Dictionary:
	if state == null or grantor_id == beneficiary_id or grantor_id == target_country_id or beneficiary_id == target_country_id:
		return {
			"decision": "refuse",
			"score": 0.0,
			"suggested_compensation": 0.0,
			"max_divisions": 0,
			"reason_pt": "Solicitação inválida: anfitrião, solicitante e alvo devem ser países distintos."
		}

	if _is_free_mode(state):
		return _evaluate_free_mode_request(state, grantor_id, beneficiary_id, target_country_id, scope, compensation)
	return _evaluate_story_mode_request(state, grantor_id, beneficiary_id, target_country_id, scope, compensation)


static func _evaluate_free_mode_request(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	scope: String,
	compensation: float
) -> Dictionary:
	var nations: Dictionary = state.get("nations") as Dictionary
	if not nations.has(grantor_id) or not nations.has(beneficiary_id) or not nations.has(target_country_id):
		return {"decision": "refuse", "score": 0.0, "suggested_compensation": 0.0, "max_divisions": 0, "reason_pt": "País não encontrado no catálogo."}

	var gn: Dictionary = nations[grantor_id] as Dictionary
	var bn: Dictionary = nations[beneficiary_id] as Dictionary
	var tn: Dictionary = nations[target_country_id] as Dictionary
	if bool(gn.get("is_eliminated", false)) or bool(tn.get("is_eliminated", false)):
		return {"decision": "refuse", "score": 0.0, "suggested_compensation": 0.0, "max_divisions": 0, "reason_pt": "País anfitrião ou alvo não está ativo."}

	# Impedimentos absolutos (capacidade de aceitar):
	# 1. Anfitrião em guerra contra solicitante
	for w_v: Variant in (state.get("active_wars") as Array):
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var wa: String = str(w.get("attacker_id", ""))
		var wd: String = str(w.get("defender_id", ""))
		if (wa == grantor_id and wd == beneficiary_id) or (wa == beneficiary_id and wd == grantor_id):
			return {"decision": "refuse", "score": 0.0, "suggested_compensation": 0.0, "max_divisions": 0, "reason_pt": "O país anfitrião está em guerra aberta contra sua nação."}

	# 2. Anfitrião possui tratado vinculante ativo com o alvo (não cede base ofensiva contra parceiro de pacto!)
	if scope == SCOPE_OFFENSIVE_STAGING and TreatySystemScript.has_active_treaty(state, grantor_id, target_country_id):
		return {
			"decision": "refuse",
			"score": 5.0,
			"suggested_compensation": 0.0,
			"max_divisions": 0,
			"reason_pt": "O país mantém tratado diplomático ativo com o alvo e recusa ceder passagem ofensiva."
		}

	var arch: String = str(gn.get("archetype", "pragmatist"))
	var w_map: Dictionary = ARCHETYPE_WEIGHTS.get(arch, ARCHETYPE_WEIGHTS["pragmatist"]) as Dictionary

	# Fatores normalizados 0..100
	var fav_dict: Dictionary = TreatySystemScript.compute_favorability(state, beneficiary_id, grantor_id)
	var alliance_val: float = float(fav_dict.get("score", 50.0))
	if TreatySystemScript.has_active_treaty(state, grantor_id, beneficiary_id, TreatySystemScript.TYPE_ALLIANCE):
		alliance_val = clampf(alliance_val + 26.0, 0.0, 100.0)
	elif TreatySystemScript.has_active_treaty(state, grantor_id, beneficiary_id, TreatySystemScript.TYPE_TRADE_RESOURCES):
		alliance_val = clampf(alliance_val + 12.0, 0.0, 100.0)

	var t_grantor_target: float = float(state.call("get_tension", grantor_id, target_country_id))
	var target_fear: float = float(tn.get("fear", 12.0))
	var target_terrs: int = (state.call("get_owned_territories", target_country_id) as Array).size()
	var target_threat: float = clampf(t_grantor_target * 0.72 + target_fear * 0.45 + float(maxi(0, target_terrs - 1)) * 14.0, 0.0, 100.0)

	var strategic_gain: float = clampf(target_threat * 0.65 + (25.0 if str(gn.get("region", "")) == str(tn.get("region", "")) else 8.0), 0.0, 100.0)
	var comp_val: float = clampf(compensation * 2.5, 0.0, 100.0)

	var g_divs: float = maxf(2.0, float(gn.get("divisions", 5)))
	var t_divs: float = float(tn.get("divisions", 5))
	var border_exposed: float = 22.0 if TerritorialAccessSystemScript.has_direct_land_border(state, grantor_id, target_country_id) else 8.0
	var retaliation_risk: float = clampf((t_divs / g_divs) * 32.0 + border_exposed, 0.0, 100.0)

	var g_tension: float = float(state.get("global_tension"))
	var escalation_risk: float = clampf(g_tension * 0.60 + (22.0 if scope == SCOPE_OFFENSIVE_STAGING else 6.0), 0.0, 100.0)

	var b_breakers: int = int(bn.get("pact_breaker_count", 0))
	var domestic_cost: float = clampf((100.0 - float(gn.get("approval", 60.0))) * 0.65 + float(b_breakers) * 28.0, 0.0, 100.0)

	var b_terrs: int = (state.call("get_owned_territories", beneficiary_id) as Array).size()
	var requester_hegemony: float = clampf(float(maxi(0, b_terrs - 1)) * 18.0 + float(bn.get("fear", 12.0)) * 0.55, 0.0, 100.0)

	var positive: float = (
		strategic_gain * float(w_map["gain"])
		+ alliance_val * float(w_map["alliance"])
		+ target_threat * float(w_map["threat"])
		+ comp_val * float(w_map["comp"])
	)
	var negative: float = (
		retaliation_risk * float(w_map["retaliation"])
		+ escalation_risk * float(w_map["escalation"])
		+ domestic_cost * float(w_map["domestic"])
		+ requester_hegemony * float(w_map["hegemony"])
	)
	var score: float = clampf(roundf((44.0 + positive - negative + float(w_map["fit"])) * 10.0) / 10.0, 0.0, 100.0)

	var decision: String = "refuse"
	var sug_comp: float = 0.0
	var max_divs: int = 12
	if score >= 56.0:
		decision = "accept"
		max_divs = 14 if alliance_val >= 75.0 else 10
	elif score >= 42.0:
		decision = "accept_with_conditions"
		sug_comp = 20.0
		max_divs = 10
		if compensation >= sug_comp:
			decision = "accept"
	elif score >= 30.0:
		decision = "counteroffer"
		sug_comp = 35.0
		max_divs = 6
		if compensation >= sug_comp:
			decision = "accept"
	else:
		decision = "refuse"
		max_divs = 0

	var reason_pt: String = _explain_decision(
		decision,
		target_threat,
		alliance_val,
		retaliation_risk,
		escalation_risk,
		requester_hegemony,
		domestic_cost,
		sug_comp
	)

	return {
		"decision": decision,
		"score": score,
		"suggested_compensation": sug_comp,
		"max_divisions": max_divs,
		"reason_pt": reason_pt,
		"factors": {
			"strategic_gain": roundf(strategic_gain),
			"alliance_value": roundf(alliance_val),
			"target_threat": roundf(target_threat),
			"retaliation_risk": roundf(retaliation_risk),
			"escalation_risk": roundf(escalation_risk),
			"requester_hegemony": roundf(requester_hegemony)
		}
	}


static func _evaluate_story_mode_request(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	scope: String,
	compensation: float
) -> Dictionary:
	var ai_nations: Dictionary = state.get("ai_nations") as Dictionary
	if not ai_nations.has(grantor_id):
		return {"decision": "refuse", "score": 0.0, "suggested_compensation": 0.0, "max_divisions": 0, "reason_pt": "País anfitrião não disponível."}
	var g_ai: Dictionary = ai_nations[grantor_id] as Dictionary
	var t_ai: Dictionary = ai_nations.get(target_country_id, {}) as Dictionary
	var g_bloc: String = str(g_ai.get("bloc", "non_aligned"))
	var t_bloc: String = str(t_ai.get("bloc", "non_aligned"))
	var p_bloc: String = str(state.get("player_bloc"))
	var rel: float = float(g_ai.get("relation_with_player", 0.0))
	var g_tens: float = float(state.get("global_tension"))

	if not g_bloc.is_empty() and g_bloc != "non_aligned" and g_bloc == t_bloc:
		return {"decision": "refuse", "score": 4.0, "suggested_compensation": 0.0, "max_divisions": 0, "reason_pt": "O anfitrião integra o mesmo bloco do alvo e bloqueou a passagem."}

	var score: float = 42.0 + rel * 0.45 + clampf(compensation * 1.4, 0.0, 28.0) - g_tens * 0.12
	if p_bloc != "non_aligned" and p_bloc == g_bloc:
		score += 24.0
	if scope == SCOPE_OFFENSIVE_STAGING:
		score -= 10.0
	score = clampf(roundf(score * 10.0) / 10.0, 0.0, 100.0)

	var decision: String = "accept" if score >= 56.0 else ("accept_with_conditions" if score >= 42.0 else "refuse")
	var sug_comp: float = 20.0 if decision == "accept_with_conditions" else 0.0
	if decision == "accept_with_conditions" and compensation >= sug_comp:
		decision = "accept"
	var reason_pt: String = "Passagem autorizada pelo alinhamento estratégico do bloco." if decision == "accept" else ("O governo exige $ 20M de compensação logística." if decision == "accept_with_conditions" else "Relações bilaterais insuficientes ou risco de abrir nova frente de bloco.")
	return {
		"decision": decision,
		"score": score,
		"suggested_compensation": sug_comp,
		"max_divisions": 10 if decision != "refuse" else 0,
		"reason_pt": reason_pt
	}


static func _explain_decision(
	decision: String,
	target_threat: float,
	alliance_val: float,
	retaliation_risk: float,
	escalation_risk: float,
	requester_hegemony: float,
	domestic_cost: float,
	sug_comp: float
) -> String:
	if decision == "accept":
		if target_threat >= 55.0:
			return "O país vê vantagem estratégica em enfraquecer um rival regional."
		if alliance_val >= 72.0:
			return "O aliado autorizou o corredor para sustentar a parceria de segurança."
		return "O governo aprovou o corredor militar com termos equilibrados."
	if decision == "accept_with_conditions" or decision == "counteroffer":
		return "O governo exige compensação econômica ($ %.0fM) para cobrir escolta, suprimento e risco político." % sug_comp
	if domestic_cost >= 52.0:
		return "A desconfiança por quebra de pactos ou pressão interna impediu a autorização."
	if requester_hegemony >= 52.0:
		return "A operação aumentaria demais sua hegemonia na região."
	if retaliation_risk >= escalation_risk:
		return "O país anfitrião teme retaliação militar direta do país-alvo."
	return "O governo rejeitou a passagem para evitar escalada de tensão regional."


static func request_military_access(
	state: RefCounted,
	grantor_id: String,
	beneficiary_id: String,
	target_country_id: String,
	scope: String = SCOPE_OFFENSIVE_STAGING,
	compensation: float = 0.0,
	duration_turns: int = 8,
	max_divisions: int = 12,
	force_approve: bool = false
) -> Dictionary:
	if state == null:
		return {"ok": false, "decision": "refuse", "message": "Estado inválido."}

	var eval_res: Dictionary = evaluate_access_request(state, grantor_id, beneficiary_id, target_country_id, scope, compensation)
	var dec: String = "accept" if force_approve else str(eval_res.get("decision", "refuse"))
	if dec != "accept":
		return {
			"ok": false,
			"decision": dec,
			"score": float(eval_res.get("score", 0.0)),
			"suggested_compensation": float(eval_res.get("suggested_compensation", 0.0)),
			"max_divisions": int(eval_res.get("max_divisions", 0)),
			"message": str(eval_res.get("reason_pt", "Pedido de passagem militar recusado."))
		}

	# Cobra compensação financeira se oferecida
	if compensation > 0.0 and _is_free_mode(state):
		var nations: Dictionary = state.get("nations") as Dictionary
		if nations.has(beneficiary_id):
			var bn: Dictionary = (nations[beneficiary_id] as Dictionary).duplicate(true)
			if float(bn.get("treasury", 0.0)) < compensation:
				return {"ok": false, "decision": "refuse", "message": "Caixa insuficiente para pagar compensação de passagem ($ %.0fM)." % compensation}
			bn["treasury"] = roundf((float(bn["treasury"]) - compensation) * 10.0) / 10.0
			nations[beneficiary_id] = bn
		if nations.has(grantor_id):
			var gn: Dictionary = (nations[grantor_id] as Dictionary).duplicate(true)
			gn["treasury"] = roundf((float(gn.get("treasury", 0.0)) + compensation) * 10.0) / 10.0
			nations[grantor_id] = gn

	var eff_max_divs: int = mini(max_divisions, maxi(4, int(eval_res.get("max_divisions", max_divisions))))
	var auths: Array = _get_auth_list(state)
	var next_seq: int = maxi(1, int(state.get("next_access_seq")))
	state.set("next_access_seq", next_seq + 1)
	var cur_turn: int = int(state.get("turn"))
	var entry: Dictionary = {
		"id": "macc_%d" % next_seq,
		"grantor_id": grantor_id,
		"beneficiary_id": beneficiary_id,
		"target_country_id": target_country_id,
		"scope": scope,
		"status": STATUS_ACTIVE,
		"start_turn": cur_turn,
		"expiry_turn": cur_turn + maxi(2, duration_turns),
		"max_divisions": eff_max_divs,
		"compensation_paid": compensation,
		"supply_allowed": true,
		"revocation_grace_turns": 0
	}
	auths.append(entry)
	state.set("military_access_authorizations", auths)

	# Consequência diplomática realista: alvo reage com tensão contra o anfitrião (sem torná-lo beligerante!)
	if _is_free_mode(state):
		var tension_hit: float = 16.0 if scope == SCOPE_OFFENSIVE_STAGING else 6.0
		state.call("shift_tension", target_country_id, grantor_id, tension_hit)
		state.call("shift_tension", beneficiary_id, grantor_id, -4.0)
		var scope_lbl: String = "staging ofensivo" if scope == SCOPE_OFFENSIVE_STAGING else "trânsito militar"
		var ev_msg: String = "CORREDOR AUTORIZADO: %s liberou %s para %s contra %s (%dT, máx. %d DIV)." % [
			str(state.call("get_nation_name", grantor_id)),
			scope_lbl,
			str(state.call("get_nation_name", beneficiary_id)),
			str(state.call("get_nation_name", target_country_id)),
			maxi(2, duration_turns),
			eff_max_divs
		]
		state.call("push_event", ev_msg)
		return {"ok": true, "decision": "accept", "authorization": entry.duplicate(true), "reason_pt": str(eval_res.get("reason_pt", "")), "message": ev_msg}

	return {"ok": true, "decision": "accept", "authorization": entry.duplicate(true), "reason_pt": str(eval_res.get("reason_pt", "")), "message": "Corredor militar autorizado."}


static func revoke_military_access(state: RefCounted, auth_id: String, immediate: bool = false) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	var auths: Array = _get_auth_list(state)
	for i: int in range(auths.size()):
		var a: Dictionary = (auths[i] as Dictionary).duplicate(true)
		if str(a.get("id", "")) != auth_id:
			continue
		if str(a.get("status", "")) == STATUS_REVOKED or str(a.get("status", "")) == STATUS_EXPIRED:
			return {"ok": false, "message": "Autorização já encerrada."}

		var g_id: String = str(a.get("grantor_id", ""))
		var b_id: String = str(a.get("beneficiary_id", ""))
		var used_in_active_war: bool = _is_grantor_used_in_active_war(state, g_id, b_id)

		if used_in_active_war and not immediate:
			# Opção B: aviso com prazo de 1 turno para retirada (rota passa a contested)
			a["status"] = STATUS_REVOCATION_PENDING
			a["revocation_grace_turns"] = 1
			auths[i] = a
			state.set("military_access_authorizations", auths)
			var warn_msg: String = "AVISO DE CORREDOR: %s notificou revogação de passagem de %s (1 turno de prazo — suprimento contestado)." % [g_id.to_upper(), b_id.to_upper()]
			if _is_free_mode(state):
				warn_msg = "AVISO DE CORREDOR: %s notificou revogação de passagem de %s (1 turno de prazo — suprimento -12%%)." % [
					str(state.call("get_nation_name", g_id)),
					str(state.call("get_nation_name", b_id))
				]
				state.call("push_event", warn_msg)
			return {"ok": true, "status": STATUS_REVOCATION_PENDING, "grace_turns": 1, "message": warn_msg}

		a["status"] = STATUS_REVOKED
		a["revocation_grace_turns"] = 0
		auths[i] = a
		state.set("military_access_authorizations", auths)
		return {"ok": true, "status": STATUS_REVOKED, "grace_turns": 0, "message": "Autorização de passagem militar revogada."}
	return {"ok": false, "message": "Autorização não encontrada."}


static func _is_grantor_used_in_active_war(state: RefCounted, grantor_id: String, beneficiary_id: String) -> bool:
	if not _is_free_mode(state):
		return false
	for w_v: Variant in (state.get("active_wars") as Array):
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) != beneficiary_id:
			continue
		var cgs: Array = w.get("corridor_grantors", []) as Array
		if cgs.has(grantor_id):
			return true
	return false


static func process_turn_access_updates(state: RefCounted) -> Array[String]:
	var notes: Array[String] = []
	if state == null:
		return notes
	var auths: Array = _get_auth_list(state)
	var cur_turn: int = int(state.get("turn"))
	for i: int in range(auths.size()):
		var a: Dictionary = (auths[i] as Dictionary).duplicate(true)
		var st: String = str(a.get("status", ""))
		if st == STATUS_REVOCATION_PENDING:
			var rem_g: int = int(a.get("revocation_grace_turns", 0)) - 1
			a["revocation_grace_turns"] = maxi(0, rem_g)
			if rem_g <= 0:
				a["status"] = STATUS_REVOKED
				notes.append("Corredor militar %s → %s encerrado após prazo de retirada." % [str(a.get("grantor_id", "")), str(a.get("beneficiary_id", ""))])
		elif st == STATUS_ACTIVE and cur_turn > int(a.get("expiry_turn", 0)):
			a["status"] = STATUS_EXPIRED
			notes.append("Autorização de passagem militar %s → %s expirou." % [str(a.get("grantor_id", "")), str(a.get("beneficiary_id", ""))])
		auths[i] = a
	state.set("military_access_authorizations", auths)
	return notes


## Avalia dinamicamente o estado logístico de uma guerra ativa (open / contested / blocked).
static func evaluate_war_corridor_supply(state: RefCounted, war: Dictionary) -> Dictionary:
	var att_id: String = str(war.get("attacker_id", ""))
	var def_id: String = str(war.get("defender_id", ""))
	var tid: String = str(war.get("target_territory_id", ""))
	var rtype: String = str(war.get("route_type", "direct_land"))

	# Se o atacante ganhou fronteira direta (ex.: conquistou território intermediário), rota fica 100% aberta!
	if TerritorialAccessSystemScript.has_direct_land_border(state, att_id, tid):
		return {"supply_state": "open", "attack_mult": 1.0, "label": "Rota Direta Aberta"}

	if rtype == "naval":
		var sea_chk: Dictionary = TerritorialAccessSystemScript.find_sea_route(state, att_id, tid)
		if bool(sea_chk.get("connected", false)):
			return {"supply_state": "open", "attack_mult": 1.0, "label": "Rota Naval Aberta"}
		return {"supply_state": "blocked", "attack_mult": 0.72, "label": "Rota Naval Bloqueada (-28%)"}

	if rtype == "corridor":
		# Verifica se o corredor terrestre continua válido (incluindo mudança de dono intermediário!)
		var strict_ok: Dictionary = TerritorialAccessSystemScript.find_authorized_attack_route(
			state, att_id, tid,
			func(s: RefCounted, g: String, b: String, t: String, sc: String) -> bool:
				return has_valid_access(s, g, b, t, sc, false)
		)
		if bool(strict_ok.get("reachable", false)):
			return {"supply_state": "open", "attack_mult": 1.0, "label": "Corredor Aberto"}

		# Verifica se ainda está no prazo de graça (revocation_pending -> contested -12%)
		var pending_ok: Dictionary = TerritorialAccessSystemScript.find_authorized_attack_route(
			state, att_id, tid,
			func(s: RefCounted, g: String, b: String, t: String, sc: String) -> bool:
				return has_valid_access(s, g, b, t, sc, true)
		)
		if bool(pending_ok.get("reachable", false)):
			return {"supply_state": "contested", "attack_mult": 0.88, "label": "Corredor Contestado (-12%)"}

		return {"supply_state": "blocked", "attack_mult": 0.72, "label": "Corredor Bloqueado (-28%)"}

	return {"supply_state": "open", "attack_mult": 1.0, "label": "Rota Aberta"}
