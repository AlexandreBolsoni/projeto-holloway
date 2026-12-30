class_name WarEligibilityService
extends RefCounted
## Serviço Único de Elegibilidade de Guerra (GEO-2 · Seção 9):
## Chamado de forma IDÊNTICA pelo jogador, Utility AI do Modo Livre, Intriga, Coalizão e Modo História.
## Garante que nenhuma nação (jogador ou IA) consiga declarar guerra sem rota válida e livre de tratados.

const TerritorialAccessSystemScript = preload("res://core/territorial_access_system.gd")
const MilitaryAccessSystemScript = preload("res://core/military_access_system.gd")
const TreatySystemScript = preload("res://core/free_mode/treaty_system.gd")


static func can_start_war(
	state: RefCounted,
	attacker_id: String,
	target_territory_id: String,
	context: Dictionary = {}
) -> Dictionary:
	if state == null or attacker_id.is_empty() or target_territory_id.is_empty():
		return _deny("invalid", "Atacante ou território-alvo inválido.")

	var is_free: bool = TerritorialAccessSystemScript._is_free_mode_state(state)
	var defender_id: String = TerritorialAccessSystemScript.get_territory_controller(state, target_territory_id)
	if defender_id.is_empty() or attacker_id == defender_id:
		return _deny("same_owner", "Este território já pertence ao atacante ou é inválido.")

	if is_free:
		var nations: Dictionary = state.get("nations") as Dictionary
		if not nations.has(attacker_id) or not nations.has(defender_id):
			return _deny("missing_nation", "Nação atacante ou defensora não encontrada.")
		if bool((nations[attacker_id] as Dictionary).get("is_eliminated", false)) or bool((nations[defender_id] as Dictionary).get("is_eliminated", false)):
			return _deny("eliminated", "Atacante ou alvo já foi eliminado.")

		# 3. Guerra duplicada no mesmo território
		for w_v: Variant in (state.get("active_wars") as Array):
			var w: Dictionary = w_v as Dictionary
			if str(w.get("status", "")) == "active" and str(w.get("target_territory_id", "")) == target_territory_id:
				return _deny("already_active", "Já existe uma ofensiva territorial em curso sobre este território.")

		# 4. Trava de tratados vinculantes (TreatySystem prevalece sempre!)
		var tr_check: Dictionary = TreatySystemScript.can_invade(state, attacker_id, defender_id)
		if not bool(tr_check.get("allowed", false)):
			var res_t: Dictionary = _deny("treaty", str(tr_check.get("reason", "Invasão bloqueada por tratado ativo.")))
			res_t["blocked_by_treaty"] = true
			res_t["blocking_treaty"] = tr_check.get("blocking_treaty", {})
			return res_t

	# 5-8. Validação geográfica + corredores autorizados (fronteira direta, corredor com staging ou naval)
	var access_fn: Callable = func(s: RefCounted, grantor: String, benef: String, tgt: String, req_scope: String) -> bool:
		return MilitaryAccessSystemScript.has_valid_access(s, grantor, benef, tgt, req_scope, false)

	var route: Dictionary = TerritorialAccessSystemScript.find_authorized_attack_route(
		state, attacker_id, target_territory_id, access_fn, context
	)
	if not bool(route.get("reachable", false)):
		var res_r: Dictionary = _deny("no_route", str(route.get("reason", "Sem rota geográfica ou passagem militar autorizada.")))
		res_r["blocked_by_geography"] = true
		res_r["missing_grantors"] = route.get("missing_grantors", [])
		res_r["staging_grantor"] = str(route.get("staging_grantor", ""))
		res_r["potential_path"] = route.get("path", [])
		return res_r

	# 9. Limite de divisões do corredor (se aplicável)
	var max_divs_allowed: int = 999
	var grantors: Array = route.get("grantors", []) as Array
	for g_v: Variant in grantors:
		var auth: Dictionary = MilitaryAccessSystemScript.get_active_authorization(state, str(g_v), attacker_id, defender_id, false)
		if not auth.is_empty():
			max_divs_allowed = mini(max_divs_allowed, int(auth.get("max_divisions", 999)))

	var rt: String = str(route.get("route_type", "direct_land"))
	var ready_pt: String = "Rota pronta: fronteira terrestre direta."
	if rt == "naval":
		ready_pt = "Rota pronta: projeção naval operacional."
	elif rt == "corridor":
		ready_pt = "Rota pronta: corredor militar autorizado."

	return {
		"allowed": true,
		"code": "ok",
		"route_type": rt,
		"path": route.get("path", []),
		"grantors": grantors,
		"max_divisions_allowed": max_divs_allowed,
		"blocked_by_treaty": false,
		"blocked_by_geography": false,
		"reason": "",
		"reason_pt": ready_pt
	}


static func _deny(code: String, reason: String) -> Dictionary:
	return {
		"allowed": false,
		"code": code,
		"route_type": "none",
		"path": [],
		"grantors": [],
		"missing_grantors": [],
		"staging_grantor": "",
		"potential_path": [],
		"max_divisions_allowed": 0,
		"blocked_by_treaty": false,
		"blocked_by_geography": false,
		"reason": reason,
		"reason_pt": reason
	}
