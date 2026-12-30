class_name IntrigueSystem
extends RefCounted
## Engenharia de Intriga ("Mexer os Pauzinhos" · docs/LORE_BIBLE.md):
## - Matriz bilateral_tension[A][B] para qualquer par de países (ex.: Senegal <-> Espanha).
## - 6 Operações Canônicas: Conversa de Aproximação, Mediação de Paz, Sussurro Diplomático (+16),
##   Operação de Bandeira Falsa (+28, risco de exposição), Apoio Militar Encoberto e Intervenção Estabilizadora.
## - Se desmascarado em Bandeira Falsa, A e B fazem paz imediata entre si e declaram guerra conjunta contra o jogador!

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const TerritoryControlSystemScript = preload("res://core/free_mode/territory_control_system.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")

const OPERATIONS: Array = [
	{
		"id": "rapprochement",
		"label": "Conversa de Aproximação",
		"icon": "handshake",
		"cost_treasury": 10.0,
		"tension_delta": -10.0,
		"exposure_risk": 0.0,
		"legitimacy_delta": 4.0,
		"description": "Aproxima os dois países (-10 tensão A↔B) e melhora sua imagem (+4 Legitimidade)."
	},
	{
		"id": "peace_mediation",
		"label": "Mediação de Paz",
		"icon": "dove",
		"cost_treasury": 16.0,
		"tension_delta": -18.0,
		"exposure_risk": 0.0,
		"legitimacy_delta": 8.0,
		"description": "Reduz drasticamente a tensão (-18) ou encerra uma guerra local ativa entre A e B (+8 Legitimidade)."
	},
	{
		"id": "diplomatic_whisper",
		"label": "Sussurro Diplomático",
		"icon": "megaphone",
		"cost_treasury": 12.0,
		"tension_delta": 16.0,
		"exposure_risk": 0.16,
		"legitimacy_delta": -2.0,
		"description": "Planta suspeitas nos bastidores elevando a tensão A↔B em +16 (risco de exposição: 16%)."
	},
	{
		"id": "false_flag",
		"label": "Operação de Bandeira Falsa",
		"icon": "spy",
		"cost_treasury": 22.0,
		"tension_delta": 28.0,
		"exposure_risk": 0.34,
		"legitimacy_delta": -6.0,
		"description": "Incidente encoberto (+28 tensão A↔B; >= 78 pode estourar guerra local). Se desmascarado, A e B unem-se contra você!"
	},
	{
		"id": "covert_arms_support",
		"label": "Apoio Militar Encoberto",
		"icon": "tank",
		"cost_treasury": 18.0,
		"tension_delta": 14.0,
		"exposure_risk": 0.24,
		"legitimacy_delta": -3.0,
		"description": "Vende armamento sigiloso a A contra B (+1 divisão para A, +$ 28M retorno bélico, +14 tensão A↔B)."
	},
	{
		"id": "stabilizing_intervention",
		"label": "Intervenção Estabilizadora",
		"icon": "sword",
		"cost_treasury": 20.0,
		"tension_delta": 0.0,
		"exposure_risk": 0.0,
		"legitimacy_delta": 0.0,
		"description": "Permite intervir militarmente sobre B (quando desgastado em guerra ou tensão >= 65) com metade da penalidade global."
	}
]


static func get_operations() -> Array:
	return OPERATIONS.duplicate(true)


static func get_operation_spec(op_id: String) -> Dictionary:
	for op_v: Variant in OPERATIONS:
		var op: Dictionary = op_v as Dictionary
		if str(op["id"]) == op_id:
			return op.duplicate(true)
	return {}


static func execute_operation(
	state: RefCounted,
	actor_id: String,
	country_a: String,
	country_b: String,
	op_id: String,
	force_exposure_mode: String = "auto" # "auto", "force_exposed", "force_clean" (para testes determinísticos)
) -> Dictionary:
	if state == null or not state.nations.has(actor_id) or not state.nations.has(country_a) or not state.nations.has(country_b):
		return {"ok": false, "message": "Selecione dois países válidos para a operação."}
	if country_a == country_b:
		return {"ok": false, "message": "Escolha dois países distintos (A e B)."}

	var spec: Dictionary = get_operation_spec(op_id)
	if spec.is_empty():
		return {"ok": false, "message": "Operação de intriga desconhecida."}

	var actor_n: Dictionary = (state.nations[actor_id] as Dictionary).duplicate(true)
	var cost: float = float(spec.get("cost_treasury", 12.0))
	if float(actor_n.get("treasury", 0.0)) < cost:
		return {"ok": false, "message": "Caixa insuficiente para '%s' (requer $ %.0fM)." % [str(spec["label"]), cost]}

	# Stabilizing Intervention requires B to be in an active war OR high bilateral tension >= 65
	if op_id == "stabilizing_intervention":
		var b_in_war: bool = _is_nation_in_war(state, country_b)
		var ab_tension: float = state.get_tension(country_a, country_b)
		if not b_in_war and ab_tension < 65.0:
			return {"ok": false, "message": "Intervenção Estabilizadora exige que %s esteja em guerra ou sob tensão >= 65 com %s." % [
				state.get_nation_name(country_b),
				state.get_nation_name(country_a)
			]}
		var inv_check: Dictionary = TreatySystemScript.can_invade(state, actor_id, country_b)
		if not bool(inv_check.get("allowed", false)):
			return {"ok": false, "blocked_by_treaty": true, "message": str(inv_check.get("reason", "Bloqueado por tratado ativo."))}
		actor_n["treasury"] = roundf((float(actor_n["treasury"]) - cost) * 10.0) / 10.0
		state.nations[actor_id] = actor_n
		var war_res: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, actor_id, country_b, true)
		war_res["operation_id"] = op_id
		return war_res

	actor_n["treasury"] = roundf((float(actor_n["treasury"]) - cost) * 10.0) / 10.0
	actor_n["legitimacy"] = clampf(float(actor_n.get("legitimacy", 70.0)) + float(spec.get("legitimacy_delta", 0.0)), 0.0, 100.0)

	# Covert arms sale yields profit + boosts A's military + counts toward Arms Dealer ending
	if op_id == "covert_arms_support":
		actor_n["treasury"] = roundf((float(actor_n["treasury"]) + 28.0) * 10.0) / 10.0
		var na: Dictionary = (state.nations[country_a] as Dictionary).duplicate(true)
		MilitaryOobSystemScript.change_land_divisions(na, 1)
		state.nations[country_a] = na
		if actor_id == state.player_country_id:
			state.arms_sales_wars_fed += 1

	state.nations[actor_id] = actor_n

	# Check exposure deterministically
	var risk: float = float(spec.get("exposure_risk", 0.0))
	if actor_id == state.player_country_id:
		risk *= IntelligenceSystemScript.exposure_factor(IntelligenceSystemScript.get_level(state))
	var exposed: bool = false
	if force_exposure_mode == "force_exposed":
		exposed = true
	elif force_exposure_mode == "force_clean":
		exposed = false
	elif risk > 0.0:
		var rng: RefCounted = SeededRngScript.new(state.rng_state + state.turn * 37)
		exposed = rng.chance(risk)
		state.rng_state = rng.state

	if exposed:
		return _handle_exposed_intrigue(state, actor_id, country_a, country_b, spec)

	# Peace mediation can end active war between A and B!
	var war_ended: bool = false
	if op_id == "peace_mediation":
		war_ended = _end_wars_between(state, country_a, country_b)

	var new_tension: float = state.shift_tension(country_a, country_b, float(spec.get("tension_delta", 0.0)))
	var war_ignited: bool = false

	# If tension crosses flashpoint threshold (>= 78) and no treaty blocks A <-> B, ignite local war!
	if float(spec.get("tension_delta", 0.0)) > 0.0 and new_tension >= 78.0:
		var ab_can: Dictionary = TreatySystemScript.can_invade(state, country_a, country_b)
		if bool(ab_can.get("allowed", false)) and not _are_nations_at_war(state, country_a, country_b):
			var w_open: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, country_a, country_b, false)
			if bool(w_open.get("ok", false)):
				war_ignited = true
				if actor_id == state.player_country_id:
					state.instigated_wars_count += 1

	var msg: String = "%s executada em %s ↔ %s (Tensão atual: %.0f/100)." % [
		str(spec["label"]),
		state.get_nation_name(country_a),
		state.get_nation_name(country_b),
		new_tension
	]
	if war_ignited:
		msg += " CONFLITO DEFLAGRADO: %s atacou %s!" % [state.get_nation_name(country_a), state.get_nation_name(country_b)]
	elif war_ended:
		msg += " CESSAR-FOGO ASSINADO entre %s e %s!" % [state.get_nation_name(country_a), state.get_nation_name(country_b)]
	state.push_event(msg)

	return {
		"ok": true,
		"exposed": false,
		"tension_after": new_tension,
		"war_ignited": war_ignited,
		"war_ended": war_ended,
		"message": msg
	}


static func _handle_exposed_intrigue(
	state: RefCounted,
	actor_id: String,
	country_a: String,
	country_b: String,
	spec: Dictionary
) -> Dictionary:
	var is_false_flag: bool = (str(spec.get("id", "")) == "false_flag")
	if actor_id == state.player_country_id and is_false_flag:
		state.exposed_false_flags_count += 1

	# Actor loses heavy Legitimacy & gains Fear
	if state.nations.has(actor_id):
		var act: Dictionary = (state.nations[actor_id] as Dictionary).duplicate(true)
		act["legitimacy"] = clampf(float(act.get("legitimacy", 70.0)) - (18.0 if is_false_flag else 12.0), 0.0, 100.0)
		act["fear"] = clampf(float(act.get("fear", 12.0)) + 15.0, 0.0, 100.0)
		state.nations[actor_id] = act

	# Joint reaction from A and B: immediate peace between A & B + both spike hostility against actor!
	_end_wars_between(state, country_a, country_b)
	state.set_tension(country_a, country_b, minf(state.get_tension(country_a, country_b), 18.0))
	if is_false_flag:
		state.set_tension(actor_id, country_a, maxf(state.get_tension(actor_id, country_a) + 42.0, 90.0))
		state.set_tension(actor_id, country_b, maxf(state.get_tension(actor_id, country_b) + 42.0, 90.0))
	else:
		state.shift_tension(actor_id, country_a, 38.0)
		state.shift_tension(actor_id, country_b, 38.0)

	# Break any treaties A or B had with the exposed manipulator & launch joint retaliation if False Flag!
	var joint_wars_opened: Array[String] = []
	for victim_id: String in [country_a, country_b]:
		if victim_id == actor_id:
			continue
		if TreatySystemScript.has_active_treaty(state, victim_id, actor_id):
			TreatySystemScript.break_treaty(state, victim_id, actor_id)
		if is_false_flag:
			var ret_res: Dictionary = TerritoryControlSystemScript.declare_territorial_war(state, victim_id, actor_id, true)
			if bool(ret_res.get("ok", false)):
				joint_wars_opened.append(victim_id)

	var msg: String = "DESMASCARADO! %s e %s descobriram '%s' de %s, selaram paz imediata entre si e reagiram em conjunto!" % [
		state.get_nation_name(country_a),
		state.get_nation_name(country_b),
		str(spec["label"]),
		state.get_nation_name(actor_id)
	]
	state.push_event(msg)
	return {
		"ok": true,
		"exposed": true,
		"joint_reaction": true,
		"joint_wars_opened": joint_wars_opened,
		"tension_ab_after": state.get_tension(country_a, country_b),
		"message": msg
	}


static func _end_wars_between(state: RefCounted, country_a: String, country_b: String) -> bool:
	var ended: bool = false
	for i: int in range(state.active_wars.size()):
		var w: Dictionary = (state.active_wars[i] as Dictionary).duplicate(true)
		if str(w.get("status", "")) != "active":
			continue
		var wa: String = str(w.get("attacker_id", ""))
		var wd: String = str(w.get("defender_id", ""))
		if (wa == country_a and wd == country_b) or (wa == country_b and wd == country_a):
			w["status"] = "ceasefire"
			state.active_wars[i] = w
			ended = true
	return ended


static func _are_nations_at_war(state: RefCounted, country_a: String, country_b: String) -> bool:
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var wa: String = str(w.get("attacker_id", ""))
		var wd: String = str(w.get("defender_id", ""))
		if (wa == country_a and wd == country_b) or (wa == country_b and wd == country_a):
			return true
	return false


static func _is_nation_in_war(state: RefCounted, country_id: String) -> bool:
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) == country_id or str(w.get("defender_id", "")) == country_id:
			return true
	return false
