class_name TreatySystem
extends RefCounted
## Sistema de Tratados Vinculantes do Modo Livre (docs/LORE_BIBLE.md):
## - Pacto de Não-Agressão (12T), Tratado Comercial & Recursos (16T) e Aliança / Proteção Formal (20T).
## - Bloqueia invasão (can_invade == false) enquanto o tratado vigorar.
## - Romper Tratado (Traição) libera invasão, mas derruba -30 Legitimidade, alerta o alvo,
##   adiciona marca "Quebrador de Pactos" e reduz -40% a aceitação global de tratados futuros.

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")

const TYPE_NON_AGGRESSION: String = "non_aggression"
const TYPE_TRADE_RESOURCES: String = "trade_resources"
const TYPE_ALLIANCE: String = "alliance_protection"

const TREATY_SPECS: Dictionary = {
	"non_aggression": {
		"id": "non_aggression",
		"label": "Pacto de Não-Agressão",
		"duration_turns": 12,
		"tension_cool_per_turn": 2.0,
		"max_tension_to_sign": 55.0,
		"description": "Proíbe invasão mútua por 12 turnos e reduz a tensão bilateral (-2/T)."
	},
	"trade_resources": {
		"id": "trade_resources",
		"label": "Tratado Comercial & Recursos",
		"duration_turns": 16,
		"tension_cool_per_turn": 1.5,
		"max_tension_to_sign": 48.0,
		"description": "Proíbe invasão por 16 turnos e entrega suprimentos (Minério/Petróleo) + $ 6M por turno."
	},
	"alliance_protection": {
		"id": "alliance_protection",
		"label": "Aliança & Proteção Mútua",
		"duration_turns": 20,
		"tension_cool_per_turn": 3.0,
		"max_tension_to_sign": 36.0,
		"description": "Proíbe invasão por 20 turnos, soma defesa mútua (+22% poder) e +4 P&D/T."
	}
}


static func get_treaty_spec(treaty_type: String) -> Dictionary:
	return (TREATY_SPECS.get(treaty_type, TREATY_SPECS[TYPE_NON_AGGRESSION]) as Dictionary).duplicate(true)


static func get_active_treaties_between(state: RefCounted, country_a: String, country_b: String) -> Array:
	var out: Array = []
	if state == null or country_a == country_b:
		return out
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		if (pa == country_a and pb == country_b) or (pa == country_b and pb == country_a):
			out.append(tr)
	return out


static func has_active_treaty(state: RefCounted, country_a: String, country_b: String, treaty_type: String = "") -> bool:
	for tr_v: Variant in get_active_treaties_between(state, country_a, country_b):
		var tr: Dictionary = tr_v as Dictionary
		if treaty_type.is_empty() or str(tr.get("type", "")) == treaty_type:
			return true
	return false


static func can_invade(state: RefCounted, attacker_id: String, defender_id: String) -> Dictionary:
	if state == null or attacker_id == defender_id:
		return {"allowed": false, "blocking_treaty": {}, "reason": "Alvo inválido."}
	var active_list: Array = get_active_treaties_between(state, attacker_id, defender_id)
	if not active_list.is_empty():
		var tr: Dictionary = active_list[0] as Dictionary
		var spec: Dictionary = get_treaty_spec(str(tr.get("type", TYPE_NON_AGGRESSION)))
		return {
			"allowed": false,
			"blocking_treaty": tr.duplicate(true),
			"reason": "Invasão bloqueada por %s ativo (%dT restantes). Rompa o tratado primeiro para declarar guerra." % [
				str(spec.get("label", "Tratado")),
				int(tr.get("turns_remaining", 1))
			]
		}
	return {"allowed": true, "blocking_treaty": {}, "reason": ""}


static func compute_acceptance_chance(
	state: RefCounted,
	proposer_id: String,
	target_id: String,
	treaty_type: String
) -> float:
	if state == null or not state.nations.has(proposer_id) or not state.nations.has(target_id):
		return 0.0
	var proposer: Dictionary = state.nations[proposer_id] as Dictionary
	var target: Dictionary = state.nations[target_id] as Dictionary
	var spec: Dictionary = get_treaty_spec(treaty_type)
	var tension: float = state.get_tension(proposer_id, target_id)

	if tension > float(spec.get("max_tension_to_sign", 50.0)) + 12.0:
		return 0.0

	var base_p: float = 0.72 if treaty_type == TYPE_NON_AGGRESSION else (0.62 if treaty_type == TYPE_TRADE_RESOURCES else 0.48)
	base_p -= (tension / 100.0) * 0.45

	var arch: String = str(target.get("archetype", "pragmatist"))
	if arch == "peacemaker":
		base_p += 0.14
	elif arch == "pragmatist" and treaty_type == TYPE_TRADE_RESOURCES:
		base_p += 0.16
	elif arch == "regional_protector" and treaty_type == TYPE_ALLIANCE:
		base_p += 0.10
	elif arch == "opportunist":
		base_p -= 0.06

	var leg: float = float(proposer.get("legitimacy", 70.0))
	var fear: float = float(proposer.get("fear", 12.0))
	var breakers: int = int(proposer.get("pact_breaker_count", 0))

	base_p += ((leg - 50.0) / 100.0) * 0.30
	if arch == "peacemaker" or arch == "regional_protector":
		base_p -= (fear / 100.0) * 0.25

	# Marca "Quebrador de Pactos": -40% de aceitação global por quebra (LORE_BIBLE.md!)
	base_p -= float(breakers) * 0.40
	return clampf(base_p, 0.04, 0.96)


static func compute_favorability(
	state: RefCounted,
	country_a: String,
	country_b: String
) -> Dictionary:
	if state == null or country_a == country_b or not state.nations.has(country_a) or not state.nations.has(country_b):
		return {
			"score": 50.0,
			"label": "Neutro",
			"bar_preset": "cyan",
			"tension": 12.0,
			"tension_label": "Calma",
			"at_war": false
		}

	var tension: float = state.get_tension(country_a, country_b)
	var t_lbl: String = "Calma"
	if tension >= 75.0:
		t_lbl = "Crítica"
	elif tension >= 50.0:
		t_lbl = "Elevada"
	elif tension >= 28.0:
		t_lbl = "Moderada"

	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		if (att_id == country_a and def_id == country_b) or (att_id == country_b and def_id == country_a):
			return {
				"score": 0.0,
				"label": "Em Guerra",
				"bar_preset": "coral",
				"tension": tension,
				"tension_label": "Em Guerra",
				"at_war": true
			}

	var na: Dictionary = state.nations[country_a] as Dictionary
	var nb: Dictionary = state.nations[country_b] as Dictionary
	var score: float = 88.0 - tension * 0.85

	for tr_v: Variant in get_active_treaties_between(state, country_a, country_b):
		var tr: Dictionary = tr_v as Dictionary
		var t_type: String = str(tr.get("type", ""))
		if t_type == TYPE_ALLIANCE:
			score += 26.0
		elif t_type == TYPE_TRADE_RESOURCES:
			score += 16.0
		elif t_type == TYPE_NON_AGGRESSION:
			score += 12.0

	var leg_a: float = float(na.get("legitimacy", 70.0))
	var fear_a: float = float(na.get("fear", 12.0))
	var breakers_a: int = int(na.get("pact_breaker_count", 0))
	score += (leg_a - 55.0) * 0.25
	score -= fear_a * 0.18
	score -= float(breakers_a) * 14.0

	if str(na.get("region", "")) == str(nb.get("region", "")):
		score += 4.0

	score = clampf(roundf(score * 10.0) / 10.0, 0.0, 100.0)

	var fav_lbl: String = "Pragmático"
	var preset: String = "cyan"
	if score >= 80.0:
		fav_lbl = "Aliado Fiel"
		preset = "emerald"
	elif score >= 62.0:
		fav_lbl = "Amigável"
		preset = "emerald"
	elif score >= 42.0:
		fav_lbl = "Pragmático"
		preset = "cyan"
	elif score >= 24.0:
		fav_lbl = "Desconfiado"
		preset = "amber"
	else:
		fav_lbl = "Hostil"
		preset = "coral"

	return {
		"score": score,
		"label": fav_lbl,
		"bar_preset": preset,
		"tension": tension,
		"tension_label": t_lbl,
		"at_war": false
	}


static func sign_treaty(
	state: RefCounted,
	party_a: String,
	party_b: String,
	treaty_type: String,
	bypass_acceptance: bool = false
) -> Dictionary:
	if state == null or party_a == party_b:
		return {"ok": false, "message": "Partes inválidas para tratado."}
	if not state.nations.has(party_a) or not state.nations.has(party_b):
		return {"ok": false, "message": "Nação não encontrada."}
	if has_active_treaty(state, party_a, party_b, treaty_type):
		return {"ok": false, "message": "Já existe este tratado ativo entre as duas nações."}

	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		var wa: String = str(w.get("attacker_id", ""))
		var wd: String = str(w.get("defender_id", ""))
		if (wa == party_a and wd == party_b) or (wa == party_b and wd == party_a):
			return {"ok": false, "message": "Não é possível assinar tratado durante guerra aberta entre os dois países."}

	var spec: Dictionary = get_treaty_spec(treaty_type)
	if not bypass_acceptance:
		var chance: float = compute_acceptance_chance(state, party_a, party_b, treaty_type)
		if chance < 0.42:
			return {
				"ok": false,
				"accepted": false,
				"acceptance_chance": chance,
				"message": "%s recusou %s (chance %.0f%% — melhore Legitimidade, reduza tensão ou evite quebrar pactos)." % [
					state.get_nation_name(party_b),
					str(spec["label"]),
					chance * 100.0
				]
			}

	var tid: String = "tr_%d" % state.next_treaty_seq
	state.next_treaty_seq += 1

	# Determine primary resource traded from partner B's strongest resource output
	var nb: Dictionary = state.nations[party_b] as Dictionary
	var ro_b: Dictionary = nb.get("resource_output", {}) as Dictionary
	var trade_res: String = "oil" if float(ro_b.get("oil", 0.0)) >= float(ro_b.get("ore", 0.0)) else "ore"

	var entry: Dictionary = {
		"id": tid,
		"type": treaty_type,
		"label": str(spec["label"]),
		"party_a": party_a,
		"party_b": party_b,
		"signed_turn": state.turn,
		"duration_turns": int(spec["duration_turns"]),
		"turns_remaining": int(spec["duration_turns"]),
		"trade_resource": trade_res,
		"status": "active",
		"broken_by": ""
	}
	state.treaties.append(entry)
	state.shift_tension(party_a, party_b, -8.0)

	# Signing peaceful treaties boosts Legitimacy modestly
	var na: Dictionary = state.nations[party_a] as Dictionary
	na["legitimacy"] = clampf(float(na.get("legitimacy", 70.0)) + 2.5, 0.0, 100.0)
	state.nations[party_a] = na

	var msg: String = "%s firmado entre %s e %s (%dT · invasão bloqueada)." % [
		str(spec["label"]),
		state.get_nation_name(party_a),
		state.get_nation_name(party_b),
		int(spec["duration_turns"])
	]
	state.push_event(msg)
	return {"ok": true, "accepted": true, "treaty": entry.duplicate(true), "message": msg}


static func break_treaty(state: RefCounted, breaker_id: String, partner_id: String) -> Dictionary:
	var active_list: Array = get_active_treaties_between(state, breaker_id, partner_id)
	if active_list.is_empty():
		return {"ok": false, "message": "Não há tratado ativo para romper com esta nação."}

	var broken_labels: Array[String] = []
	for i: int in range(state.treaties.size()):
		var tr: Dictionary = (state.treaties[i] as Dictionary).duplicate(true)
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		if (pa == breaker_id and pb == partner_id) or (pa == partner_id and pb == breaker_id):
			tr["status"] = "broken"
			tr["broken_by"] = breaker_id
			tr["broken_turn"] = state.turn
			state.treaties[i] = tr
			broken_labels.append(str(tr.get("label", "Tratado")))

	# Apply Bible penalties: -30 Legitimacy, +18 Fear, Pact Breaker mark (-40% future acceptance), alert target!
	if state.nations.has(breaker_id):
		var br: Dictionary = (state.nations[breaker_id] as Dictionary).duplicate(true)
		br["legitimacy"] = clampf(float(br.get("legitimacy", 70.0)) - 30.0, 0.0, 100.0)
		br["fear"] = clampf(float(br.get("fear", 12.0)) + 18.0, 0.0, 100.0)
		br["pact_breaker_count"] = int(br.get("pact_breaker_count", 0)) + 1
		state.nations[breaker_id] = br

	state.shift_tension(breaker_id, partner_id, 45.0)
	for other_id_v: Variant in state.nations.keys():
		var oid: String = str(other_id_v)
		if oid != breaker_id and oid != partner_id:
			state.shift_tension(breaker_id, oid, 8.0)

	# 1T emergency alert to betrayed target: reinforces homeland garrison by +1 if free divisions exist
	if state.territories.has(partner_id):
		var td: Dictionary = (state.territories[partner_id] as Dictionary).duplicate(true)
		if str(td.get("owner_id", "")) == partner_id and state.get_unassigned_divisions(partner_id) > 0:
			td["garrison_divisions"] = int(td.get("garrison_divisions", 0)) + 1
			state.territories[partner_id] = td

	var msg: String = "TRAIÇÃO DIPLOMÁTICA: %s rompeu %s com %s! (-30 Legitimidade, marca 'Quebrador de Pactos' e -40%% aceitação global)." % [
		state.get_nation_name(breaker_id),
		", ".join(PackedStringArray(broken_labels)),
		state.get_nation_name(partner_id)
	]
	state.push_event(msg)
	return {
		"ok": true,
		"broken_count": broken_labels.size(),
		"message": msg
	}


## Poucas propostas por vez e com prazo: sem isso os 39 vizinhos enchem a mesa do jogador a cada turno.
const MAX_PENDING_PROPOSALS: int = 3
const PROPOSAL_LIFETIME_TURNS: int = 3


## Quem não teve resposta no prazo retira a proposta, sem ofensa.
static func expire_old_proposals(state: RefCounted) -> int:
	var kept: Array = []
	for p_v: Variant in state.pending_ai_proposals:
		if state.turn - int((p_v as Dictionary).get("created_turn", 0)) < PROPOSAL_LIFETIME_TURNS and kept.size() < MAX_PENDING_PROPOSALS:
			kept.append(p_v)
	var dropped: int = state.pending_ai_proposals.size() - kept.size()
	state.pending_ai_proposals = kept
	return dropped


static func can_queue_proposal(state: RefCounted, proposer_id: String) -> bool:
	if state.pending_ai_proposals.size() >= MAX_PENDING_PROPOSALS:
		return false
	for p_v: Variant in state.pending_ai_proposals:
		if str((p_v as Dictionary).get("proposer_id", "")) == proposer_id:
			return false
	return true


static func queue_ai_proposal(
	state: RefCounted,
	proposer_id: String,
	treaty_type: String,
	reason_pt: String = ""
) -> Dictionary:
	if state == null or proposer_id == state.player_country_id:
		return {}
	if has_active_treaty(state, proposer_id, state.player_country_id, treaty_type):
		return {}
	if not can_queue_proposal(state, proposer_id):
		return {}

	var spec: Dictionary = get_treaty_spec(treaty_type)
	var pid: String = "prop_%d" % state.next_proposal_seq
	state.next_proposal_seq += 1
	var prop: Dictionary = {
		"id": pid,
		"proposer_id": proposer_id,
		"proposer_name": state.get_nation_name(proposer_id),
		"type": treaty_type,
		"label": str(spec["label"]),
		"duration_turns": int(spec["duration_turns"]),
		"reason": reason_pt if not reason_pt.is_empty() else str(spec["description"]),
		"created_turn": state.turn
	}
	state.pending_ai_proposals.append(prop)
	return prop


static func respond_to_ai_proposal(state: RefCounted, proposal_id: String, accept: bool) -> Dictionary:
	for i: int in range(state.pending_ai_proposals.size()):
		var p: Dictionary = state.pending_ai_proposals[i] as Dictionary
		if str(p.get("id", "")) != proposal_id:
			continue
		state.pending_ai_proposals.remove_at(i)
		var proposer_id: String = str(p.get("proposer_id", ""))
		var t_type: String = str(p.get("type", TYPE_NON_AGGRESSION))
		if accept:
			return sign_treaty(state, state.player_country_id, proposer_id, t_type, true)
		state.shift_tension(state.player_country_id, proposer_id, 4.0)
		return {
			"ok": true,
			"accepted": false,
			"message": "Proposta de %s de %s recusada." % [str(p.get("label", "Tratado")), str(p.get("proposer_name", proposer_id))]
		}
	return {"ok": false, "message": "Proposta diplomática não encontrada."}


static func process_turn_benefits(state: RefCounted) -> Array[String]:
	var notes: Array[String] = []
	for i: int in range(state.treaties.size()):
		var tr: Dictionary = (state.treaties[i] as Dictionary).duplicate(true)
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		var t_type: String = str(tr.get("type", TYPE_NON_AGGRESSION))
		var spec: Dictionary = get_treaty_spec(t_type)

		# Cool bilateral tension
		state.shift_tension(pa, pb, -float(spec.get("tension_cool_per_turn", 1.5)))

		# Apply treaty resource/cash/R&D delivery to both signatories
		var r_key: String = str(tr.get("trade_resource", "ore"))
		for side_id: String in [pa, pb]:
			if not state.nations.has(side_id):
				continue
			var nd: Dictionary = (state.nations[side_id] as Dictionary).duplicate(true)
			if t_type == TYPE_TRADE_RESOURCES:
				nd["treasury"] = roundf((float(nd.get("treasury", 0.0)) + 6.0) * 10.0) / 10.0
				var stk: Dictionary = (nd.get("stockpile", {}) as Dictionary).duplicate(true)
				stk[r_key] = roundf((float(stk.get(r_key, 0.0)) + 5.0) * 10.0) / 10.0
				nd["stockpile"] = stk
			elif t_type == TYPE_ALLIANCE:
				nd["research_points"] = float(nd.get("research_points", 0.0)) + 4.0
			state.nations[side_id] = nd

		var rem: int = int(tr.get("turns_remaining", 1)) - 1
		tr["turns_remaining"] = rem
		if rem <= 0:
			tr["status"] = "expired"
			var exp_msg: String = "%s entre %s e %s chegou ao fim do prazo." % [
				str(tr.get("label", "Tratado")),
				state.get_nation_name(pa),
				state.get_nation_name(pb)
			]
			notes.append(exp_msg)
			state.push_event(exp_msg)
		state.treaties[i] = tr
	return notes


static func cancel_all_treaties_between(state: RefCounted, country_a: String, country_b: String) -> int:
	if state == null:
		return 0
	var cancelled: int = 0
	for i: int in range(state.treaties.size()):
		var tr: Dictionary = (state.treaties[i] as Dictionary).duplicate(true)
		if str(tr.get("status", "")) != "active":
			continue
		var pa: String = str(tr.get("party_a", ""))
		var pb: String = str(tr.get("party_b", ""))
		if (pa == country_a and pb == country_b) or (pa == country_b and pb == country_a):
			tr["status"] = "cancelled"
			state.treaties[i] = tr
			cancelled += 1
	return cancelled


static func get_allied_defense_bonus(state: RefCounted, defender_id: String) -> float:
	var allies: int = 0
	for tr_v: Variant in state.treaties:
		var tr: Dictionary = tr_v as Dictionary
		if str(tr.get("status", "")) != "active" or str(tr.get("type", "")) != TYPE_ALLIANCE:
			continue
		if str(tr.get("party_a", "")) == defender_id or str(tr.get("party_b", "")) == defender_id:
			allies += 1
	return minf(0.45, float(allies) * 0.22)
