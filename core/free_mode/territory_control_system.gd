class_name TerritoryControlSystem
extends RefCounted
## Controle Dinâmico de Territórios, Guarnições, Invasão Natal, Contra-Invasão e Conquistas IA x IA:
## - Cada um dos 36 territórios guarda owner_id e original_owner_id.
## - Permite distribuir guarnições por território e disputar tanto territórios natais quanto já ocupados!

const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")


static func set_territory_garrison(
	state: RefCounted,
	actor_id: String,
	territory_id: String,
	delta: int
) -> Dictionary:
	if state == null or not state.territories.has(territory_id):
		return {"ok": false, "message": "Território não encontrado."}
	var td: Dictionary = (state.territories[territory_id] as Dictionary).duplicate(true)
	if str(td.get("owner_id", "")) != actor_id:
		return {"ok": false, "message": "Você só pode alocar guarnições em territórios sob seu controle."}

	var cur_g: int = int(td.get("garrison_divisions", 0))
	if delta > 0:
		var free_d: int = state.get_unassigned_divisions(actor_id)
		if free_d < delta:
			return {"ok": false, "message": "Sem divisões livres suficientes na reserva (livres: %d)." % free_d}
		td["garrison_divisions"] = cur_g + delta
	elif delta < 0:
		if cur_g + delta < 0:
			return {"ok": false, "message": "Esta guarnição não possui divisões suficientes para retirar."}
		td["garrison_divisions"] = cur_g + delta

	state.territories[territory_id] = td
	return {
		"ok": true,
		"garrison": int(td["garrison_divisions"]),
		"message": "Guarnição em %s ajustada para %d divisão(ões)." % [str(td.get("name", territory_id)), int(td["garrison_divisions"])]
	}


static func assign_max_garrison(state: RefCounted, actor_id: String, territory_id: String) -> Dictionary:
	var free_d: int = state.get_unassigned_divisions(actor_id)
	if free_d <= 0:
		return {"ok": false, "message": "Nenhuma divisão livre na reserva."}
	return set_territory_garrison(state, actor_id, territory_id, free_d)


static func recruit_division(state: RefCounted, country_id: String) -> Dictionary:
	if state == null or not state.nations.has(country_id):
		return {"ok": false, "message": "Nação inválida."}
	var n: Dictionary = (state.nations[country_id] as Dictionary).duplicate(true)
	var tr: float = float(n.get("treasury", 0.0))
	var stk: Dictionary = (n.get("stockpile", {}) as Dictionary).duplicate(true)
	if tr < 20.0:
		return {"ok": false, "message": "Caixa insuficiente para recrutar divisão (requer $ 20M)."}
	if float(stk.get("ore", 0.0)) < 5.0:
		return {"ok": false, "message": "Minério insuficiente para equipar divisão (requer 5 MIN)."}

	n["treasury"] = roundf((tr - 20.0) * 10.0) / 10.0
	stk["ore"] = roundf((float(stk.get("ore", 0.0)) - 5.0) * 10.0) / 10.0
	n["stockpile"] = stk
	n["divisions"] = int(n.get("divisions", 0)) + 1
	state.nations[country_id] = n
	return {"ok": true, "divisions": int(n["divisions"]), "message": "Nova divisão mobilizada! Total: %d divisões." % int(n["divisions"])}


static func has_active_war_for_territory(state: RefCounted, territory_id: String) -> bool:
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and str(w.get("target_territory_id", "")) == territory_id:
			return true
	return false


static func get_active_war_for_territory(state: RefCounted, territory_id: String) -> Dictionary:
	if state == null:
		return {}
	for w_v: Variant in state.active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and str(w.get("target_territory_id", "")) == territory_id:
			return w.duplicate(true)
	return {}


static func reallocate_war_divisions(
	state: RefCounted,
	actor_id: String,
	war_id: String,
	delta: int
) -> Dictionary:
	if state == null or delta == 0:
		return {"ok": false, "message": "Operação inválida."}
	for i: int in range(state.active_wars.size()):
		var w: Dictionary = (state.active_wars[i] as Dictionary).duplicate(true)
		if str(w.get("id", "")) != war_id or str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		var tid: String = str(w.get("target_territory_id", ""))
		if actor_id == att_id:
			var cur_d: int = maxi(1, int(w.get("attacker_divisions", 1)))
			if delta > 0:
				var free_d: int = state.get_unassigned_divisions(actor_id)
				if free_d < delta:
					# Pull spare divisions (leaving >= 1) from actor's own garrisons if reserve is empty
					var need: int = delta - free_d
					for own_tid: String in state.get_owned_territories(actor_id):
						if need <= 0:
							break
						var otd: Dictionary = (state.territories[own_tid] as Dictionary).duplicate(true)
						var g_now: int = int(otd.get("garrison_divisions", 0))
						var pull: int = mini(need, maxi(0, g_now - 1))
						if pull > 0:
							otd["garrison_divisions"] = g_now - pull
							state.territories[own_tid] = otd
							need -= pull
							free_d += pull
				if free_d < delta:
					return {"ok": false, "message": "Sem divisões disponíveis na reserva ou guarnições para reforçar a frente."}
				w["attacker_divisions"] = cur_d + delta
			else:
				if cur_d + delta < 1:
					return {"ok": false, "message": "A frente ativa exige ao menos 1 divisão em combate (use Cessar-Fogo para encerrar)."}
				w["attacker_divisions"] = cur_d + delta
			state.active_wars[i] = w
			return {
				"ok": true,
				"divisions": int(w["attacker_divisions"]),
				"assigned_divisions": int(w["attacker_divisions"]),
				"message": "Frente em %s ajustada para %d divisão(ões) em operação." % [str(w.get("target_name", tid)), int(w["attacker_divisions"])]
			}
		elif actor_id == def_id:
			return set_territory_garrison(state, actor_id, tid, delta)
	return {"ok": false, "message": "Frente de guerra ativa não encontrada."}


static func assign_max_war_divisions(state: RefCounted, actor_id: String, war_id: String) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	var free_d: int = state.get_unassigned_divisions(actor_id)
	if free_d <= 0:
		# Count spare divisions > 1 across own garrisons
		var spare_total: int = 0
		for own_tid: String in state.get_owned_territories(actor_id):
			var g_now: int = int((state.territories[own_tid] as Dictionary).get("garrison_divisions", 0))
			spare_total += maxi(0, g_now - 1)
		free_d = spare_total
	if free_d <= 0:
		return {"ok": false, "message": "Nenhuma divisão disponível para enviar à frente."}
	return reallocate_war_divisions(state, actor_id, war_id, free_d)


static func launch_war_offensive(state: RefCounted, actor_id: String, war_id: String) -> Dictionary:
	if state == null or not state.nations.has(actor_id):
		return {"ok": false, "message": "Nação inválida."}
	for i: int in range(state.active_wars.size()):
		var w: Dictionary = (state.active_wars[i] as Dictionary).duplicate(true)
		if str(w.get("id", "")) != war_id or str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		if actor_id != att_id and actor_id != def_id:
			return {"ok": false, "message": "Sua nação não participa desta frente."}
		if bool(w.get("offensive_boost", false)) and str(w.get("offensive_actor", "")) == actor_id:
			return {"ok": false, "message": "Ofensiva já acionada neste turno para esta frente."}

		var n: Dictionary = (state.nations[actor_id] as Dictionary).duplicate(true)
		var tr: float = float(n.get("treasury", 0.0))
		var stk: Dictionary = (n.get("stockpile", {}) as Dictionary).duplicate(true)
		var oil: float = float(stk.get("oil", 0.0))
		if tr < 12.0 or oil < 5.0:
			return {"ok": false, "message": "Requer $ 12M e 5 PET para lançar ofensiva concentrada."}

		n["treasury"] = roundf((tr - 12.0) * 10.0) / 10.0
		stk["oil"] = roundf((oil - 5.0) * 10.0) / 10.0
		n["stockpile"] = stk
		state.nations[actor_id] = n

		var push: float = 14.0 if actor_id == att_id else -14.0
		var new_p: float = clampf(roundf((float(w.get("progress", 0.0)) + push) * 10.0) / 10.0, -95.0, 95.0)
		w["progress"] = new_p
		w["last_delta"] = push
		w["offensive_boost"] = true
		w["offensive_actor"] = actor_id
		state.active_wars[i] = w

		var t_name: String = str(w.get("target_name", w.get("target_territory_id", "")))
		var msg: String = "OFENSIVA EM %s: %s lançou assalto blindado/aéreo (%s%.0f%% na frente)!" % [
			t_name.to_upper(),
			state.get_nation_name(actor_id),
			"+" if push > 0.0 else "",
			push
		]
		state.push_event(msg)
		return {"ok": true, "progress": new_p, "message": msg}
	return {"ok": false, "message": "Frente de guerra não localizada."}


static func propose_peace_or_ceasefire(
	state: RefCounted,
	proposer_id: String,
	war_id: String,
	offer_concession: bool = false
) -> Dictionary:
	if state == null or not state.nations.has(proposer_id):
		return {"ok": false, "message": "Estado inválido."}
	for i: int in range(state.active_wars.size()):
		var w: Dictionary = (state.active_wars[i] as Dictionary).duplicate(true)
		if str(w.get("id", "")) != war_id or str(w.get("status", "")) != "active":
			continue
		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		if proposer_id != att_id and proposer_id != def_id:
			return {"ok": false, "message": "Apenas beligerantes diretos podem negociar cessar-fogo."}
		var other_id: String = def_id if proposer_id == att_id else att_id
		var prog: float = float(w.get("progress", 0.0))
		# Advantage from proposer's perspective (+100 means proposer is winning, -100 means losing)
		var prop_adv: float = prog if proposer_id == att_id else -prog
		var turns_open: int = maxi(0, state.turn - int(w.get("opened_turn", state.turn)))
		var prop_n: Dictionary = (state.nations[proposer_id] as Dictionary).duplicate(true)
		var other_n: Dictionary = (state.nations[other_id] as Dictionary).duplicate(true)

		if offer_concession and float(prop_n.get("treasury", 0.0)) < 25.0:
			return {"ok": false, "message": "Caixa insuficiente para oferecer compensação de paz ($ 25M)."}

		# Score >= 45 accepts ceasefire: winning, stalemate, war weariness, or $25M concession
		var peace_score: float = 48.0 + prop_adv * 0.45 + float(turns_open) * 6.5 + (float(prop_n.get("legitimacy", 70.0)) - 55.0) * 0.25
		if offer_concession:
			peace_score += 32.0
		if str(other_n.get("archetype", "")) == "peacemaker":
			peace_score += 14.0

		if peace_score < 45.0:
			return {
				"ok": false,
				"accepted": false,
				"message": "%s recusou o Cessar-Fogo por estar em vantagem militar na frente. Fortaleça a frente ou ofereça Paz com Compensação ($ 25M)." % state.get_nation_name(other_id)
			}

		if offer_concession:
			prop_n["treasury"] = roundf((float(prop_n.get("treasury", 0.0)) - 25.0) * 10.0) / 10.0
			other_n["treasury"] = roundf((float(other_n.get("treasury", 0.0)) + 25.0) * 10.0) / 10.0
		prop_n["legitimacy"] = clampf(float(prop_n.get("legitimacy", 70.0)) + 4.0, 0.0, 100.0)
		prop_n["fear"] = clampf(float(prop_n.get("fear", 12.0)) - 3.0, 0.0, 100.0)
		state.nations[proposer_id] = prop_n
		state.nations[other_id] = other_n

		w["status"] = "ceasefire"
		state.active_wars[i] = w
		state.set_tension(proposer_id, other_id, minf(38.0, state.get_tension(proposer_id, other_id)))

		# Register a 6-turn ceasefire non-aggression truce so neither side immediately re-attacks
		if not TreatySystemScript.has_active_treaty(state, proposer_id, other_id, TreatySystemScript.TYPE_NON_AGGRESSION):
			var tr_id: String = "tr_%d" % state.next_treaty_seq
			state.next_treaty_seq += 1
			state.treaties.append({
				"id": tr_id,
				"type": TreatySystemScript.TYPE_NON_AGGRESSION,
				"party_a": proposer_id,
				"party_b": other_id,
				"turns_remaining": 6,
				"signed_turn": state.turn,
				"status": "active"
			})

		var peace_msg: String = "CESSAR-FOGO ASSINADO: %s e %s encerraram as hostilidades em %s (trégua de 6 turnos)." % [
			state.get_nation_name(proposer_id),
			state.get_nation_name(other_id),
			str(w.get("target_name", w.get("target_territory_id", "")))
		]
		state.push_event(peace_msg)
		return {"ok": true, "accepted": true, "message": peace_msg}

	return {"ok": false, "message": "Frente ativa não encontrada para negociação."}


static func declare_territorial_war(
	state: RefCounted,
	attacker_id: String,
	target_territory_id: String,
	is_stabilizing_intervention: bool = false,
	committed_divisions: int = -1
) -> Dictionary:
	if state == null or not state.nations.has(attacker_id) or not state.territories.has(target_territory_id):
		return {"ok": false, "message": "Atacante ou território-alvo inválido."}

	var td: Dictionary = state.territories[target_territory_id] as Dictionary
	var defender_id: String = str(td.get("owner_id", ""))
	if defender_id.is_empty() or defender_id == attacker_id:
		return {"ok": false, "message": "Este território já pertence ao atacante."}

	# STRICT BINDING TREATY CHECK (can_invade == false blocks invasion until treaty is broken!)
	var inv_check: Dictionary = TreatySystemScript.can_invade(state, attacker_id, defender_id)
	if not bool(inv_check.get("allowed", false)):
		return {
			"ok": false,
			"blocked_by_treaty": true,
			"blocking_treaty": inv_check.get("blocking_treaty", {}),
			"message": str(inv_check.get("reason", "Invasão bloqueada por tratado ativo."))
		}

	if has_active_war_for_territory(state, target_territory_id):
		return {"ok": false, "message": "Já existe uma ofensiva territorial em curso sobre %s." % str(td.get("name", target_territory_id))}

	var att_n: Dictionary = (state.nations[attacker_id] as Dictionary).duplicate(true)
	var free_divs: int = state.get_unassigned_divisions(attacker_id)
	var use_divs: int = committed_divisions
	if use_divs <= 0:
		use_divs = maxi(2, mini(free_divs, maxi(2, int(floori(float(att_n.get("divisions", 5)) * 0.45)))))
	if free_divs < use_divs:
		# Pull from attacker's own territory garrisons if reserve is low (keeping at least 1 if possible)
		var deficit: int = use_divs - free_divs
		for tid_v: Variant in state.get_owned_territories(attacker_id):
			if deficit <= 0:
				break
			var own_td: Dictionary = (state.territories[tid_v] as Dictionary).duplicate(true)
			var g_cur: int = int(own_td.get("garrison_divisions", 0))
			var spare: int = maxi(0, g_cur - 1)
			var take: int = mini(spare, deficit)
			if take > 0:
				own_td["garrison_divisions"] = g_cur - take
				state.territories[tid_v] = own_td
				deficit -= take
				free_divs += take
		use_divs = mini(use_divs, free_divs)
	if use_divs <= 0:
		return {"ok": false, "message": "Sem divisões disponíveis para lançar invasão. Recrute tropas ou libere guarnições."}

	var wid: String = "fwar_%d" % state.next_war_seq
	state.next_war_seq += 1
	var is_reclamation: bool = (str(td.get("original_owner_id", "")) != defender_id)
	var is_homeland_assault: bool = (target_territory_id == defender_id)

	var war_entry: Dictionary = {
		"id": wid,
		"attacker_id": attacker_id,
		"defender_id": defender_id,
		"target_territory_id": target_territory_id,
		"target_name": str(td.get("name", target_territory_id)),
		"attacker_divisions": use_divs,
		"progress": 0.0,
		"last_delta": 8.0,
		"offensive_boost": false,
		"offensive_actor": "",
		"status": "active",
		"is_reclamation": is_reclamation,
		"is_homeland_assault": is_homeland_assault,
		"opened_turn": state.turn
	}
	state.active_wars.append(war_entry)

	# Moral judgment impact (Legitimacy & Fear — halved if Stabilizing Intervention!)
	var pen_mult: float = 0.5 if is_stabilizing_intervention else (0.55 if is_reclamation else 1.0)
	att_n["legitimacy"] = clampf(float(att_n.get("legitimacy", 70.0)) - 10.0 * pen_mult, 0.0, 100.0)
	att_n["fear"] = clampf(float(att_n.get("fear", 12.0)) + 12.0 * pen_mult, 0.0, 100.0)
	state.nations[attacker_id] = att_n

	state.set_tension(attacker_id, defender_id, maxf(88.0, state.get_tension(attacker_id, defender_id) + 35.0))

	var kind_tag: String = "CONTRA-INVASÃO" if is_reclamation else ("INVASÃO TERRITORIAL" if not is_homeland_assault else "INVASÃO DA CAPITAL")
	var msg: String = "%s: %s atacou %s (controlado por %s) com %d divisões!" % [
		kind_tag,
		state.get_nation_name(attacker_id),
		str(td.get("name", target_territory_id)),
		state.get_nation_name(defender_id),
		use_divs
	]
	state.push_event(msg)
	return {"ok": true, "war": war_entry.duplicate(true), "message": msg}


static func resolve_all_wars_turn(state: RefCounted, rng: RefCounted) -> Array:
	var reports: Array = []
	for i: int in range(state.active_wars.size()):
		var w: Dictionary = (state.active_wars[i] as Dictionary).duplicate(true)
		if str(w.get("status", "")) != "active":
			continue

		var att_id: String = str(w.get("attacker_id", ""))
		var def_id: String = str(w.get("defender_id", ""))
		var tid: String = str(w.get("target_territory_id", ""))
		if not state.territories.has(tid) or not state.nations.has(att_id) or not state.nations.has(def_id):
			w["status"] = "cancelled"
			state.active_wars[i] = w
			continue

		var td: Dictionary = (state.territories[tid] as Dictionary).duplicate(true)
		if str(td.get("owner_id", "")) != def_id:
			w["status"] = "cancelled"
			state.active_wars[i] = w
			continue

		var att_n: Dictionary = state.nations[att_id] as Dictionary
		var def_n: Dictionary = state.nations[def_id] as Dictionary
		var att_divs: int = maxi(1, int(w.get("attacker_divisions", 2)))
		var def_garrison: int = int(td.get("garrison_divisions", 0))

		var att_tech: float = 0.85 + float(att_n.get("research", 50.0)) * 0.005
		var def_tech: float = 0.85 + float(def_n.get("research", 50.0)) * 0.005
		var allied_def_bonus: float = TreatySystemScript.get_allied_defense_bonus(state, def_id)

		var att_arsenal: float = state.get_arsenal_combat_bonus() if att_id == state.player_country_id else 0.0
		var def_arsenal: float = state.get_arsenal_combat_bonus() if (def_id == state.player_country_id and def_garrison > 0) else 0.0
		var off_att_mult: float = 1.18 if (bool(w.get("offensive_boost", false)) and str(w.get("offensive_actor", "")) == att_id) else 1.0
		var off_def_mult: float = 1.18 if (bool(w.get("offensive_boost", false)) and str(w.get("offensive_actor", "")) == def_id) else 1.0
		var att_power: float = (float(att_divs) * 16.0 + att_arsenal) * att_tech * off_att_mult * (0.94 + rng.next_float() * 0.12)
		# Unguarded territory (0 garrison) collapses very quickly!
		var def_base: float = 8.0 if def_garrison == 0 else (float(def_garrison) * 18.0 + def_arsenal)
		var def_power: float = def_base * def_tech * off_def_mult * (1.0 + allied_def_bonus) * (0.94 + rng.next_float() * 0.12)

		var delta_prog: float = ((att_power - def_power) / maxf(18.0, att_power + def_power)) * 68.0
		if def_garrison == 0:
			delta_prog = maxf(delta_prog, 46.0)
		delta_prog = roundf(clampf(delta_prog, -42.0, 56.0) * 10.0) / 10.0

		var new_prog: float = clampf(roundf((float(w.get("progress", 0.0)) + delta_prog) * 10.0) / 10.0, -100.0, 100.0)
		w["progress"] = new_prog
		w["last_delta"] = delta_prog
		w["offensive_boost"] = false
		w["offensive_actor"] = ""

		if new_prog >= 100.0:
			w["status"] = "attacker_won"
			_transfer_territory_ownership(state, tid, att_id, def_id, mini(att_divs, 2))
			reports.append({
				"war_id": str(w["id"]),
				"outcome": "captured",
				"territory_id": tid,
				"new_owner": att_id,
				"previous_owner": def_id
			})
		elif new_prog <= -100.0:
			w["status"] = "defender_held"
			var rep_msg: String = "DEFESA VITORIOSA: %s repeliu o ataque de %s em %s!" % [
				state.get_nation_name(def_id),
				state.get_nation_name(att_id),
				str(td.get("name", tid))
			]
			state.push_event(rep_msg)
			reports.append({
				"war_id": str(w["id"]),
				"outcome": "repelled",
				"territory_id": tid,
				"owner": def_id
			})
		state.active_wars[i] = w

	return reports


static func _transfer_territory_ownership(
	state: RefCounted,
	territory_id: String,
	new_owner_id: String,
	old_owner_id: String,
	occupying_garrison: int
) -> void:
	var td: Dictionary = (state.territories[territory_id] as Dictionary).duplicate(true)
	td["owner_id"] = new_owner_id
	td["garrison_divisions"] = maxi(1, occupying_garrison)
	td["unrest"] = 0.0 if str(td.get("original_owner_id", "")) == new_owner_id else 28.0
	state.territories[territory_id] = td

	if territory_id == state.player_country_id and new_owner_id == state.player_country_id and old_owner_id != state.player_country_id:
		state.homeland_recaptured = true

	# Update peak player share
	var player_share: float = float(state.get_owned_territories(state.player_country_id).size()) / maxf(1.0, float(state.territories.size()))
	state.peak_territory_share = maxf(state.peak_territory_share, player_share)

	# Check if old owner lost all territories
	if state.get_owned_territories(old_owner_id).is_empty() and state.nations.has(old_owner_id):
		var old_n: Dictionary = (state.nations[old_owner_id] as Dictionary).duplicate(true)
		old_n["is_eliminated"] = true
		state.nations[old_owner_id] = old_n

	var cap_msg: String = "CONQUISTA TERRITORIAL: %s tomou o controle de %s (antes de %s)!" % [
		state.get_nation_name(new_owner_id),
		str(td.get("name", territory_id)),
		state.get_nation_name(old_owner_id)
	]
	state.push_event(cap_msg)
