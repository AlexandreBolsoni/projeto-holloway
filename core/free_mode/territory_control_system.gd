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
		var att_power: float = (float(att_divs) * 16.0 + att_arsenal) * att_tech * (0.94 + rng.next_float() * 0.12)
		# Unguarded territory (0 garrison) collapses very quickly!
		var def_base: float = 8.0 if def_garrison == 0 else (float(def_garrison) * 18.0 + def_arsenal)
		var def_power: float = def_base * def_tech * (1.0 + allied_def_bonus) * (0.94 + rng.next_float() * 0.12)

		var delta_prog: float = ((att_power - def_power) / maxf(18.0, att_power + def_power)) * 68.0
		if def_garrison == 0:
			delta_prog = maxf(delta_prog, 46.0)
		delta_prog = clampf(delta_prog, -42.0, 56.0)

		var new_prog: float = clampf(roundf((float(w.get("progress", 0.0)) + delta_prog) * 10.0) / 10.0, -100.0, 100.0)
		w["progress"] = new_prog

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
