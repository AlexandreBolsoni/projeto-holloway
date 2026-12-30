class_name TerritorialAccessSystem
extends RefCounted
## Serviço Geográfico Compartilhado (GEO-1 · Fonte Única de Verdade em core/):
## - Separa estritamente fronteiras terrestres reais (land_neighbors) de zonas marítimas (sea_zones).
## - Calcula rotas válidas de ataque/logística considerando posse dinâmica atual (owner_id),
##   corredores autorizados (transit + offensive_staging) e conectividade naval operacional.
## - Utilizado de forma idêntica pelo jogador, Utility AI do Modo Livre e validações do Modo História.

const SEA_ZONE_GRAPH: Dictionary = {
	"atlantic_north": ["atlantic_south", "caribbean", "north_sea_baltic", "mediterranean"],
	"atlantic_south": ["atlantic_north", "indian_ocean", "pacific_east"],
	"caribbean": ["atlantic_north", "pacific_east"],
	"north_sea_baltic": ["atlantic_north"],
	"mediterranean": ["atlantic_north", "black_sea", "red_sea"],
	"black_sea": ["mediterranean"],
	"red_sea": ["mediterranean", "indian_ocean"],
	"persian_gulf": ["indian_ocean"],
	"indian_ocean": ["atlantic_south", "red_sea", "persian_gulf", "south_china_sea"],
	"south_china_sea": ["indian_ocean", "pacific_west"],
	"pacific_west": ["south_china_sea", "pacific_east"],
	"pacific_east": ["pacific_west", "caribbean", "atlantic_south"]
}

const FREE_MODE_LAND_NEIGHBORS: Dictionary = {
	"bra": ["arg", "bol", "col", "ven"],
	"arg": ["bra", "bol"],
	"bol": ["bra", "arg"],
	"col": ["bra", "ven"],
	"ven": ["bra", "col"],
	"usa": ["can", "mex"],
	"can": ["usa"],
	"mex": ["usa"],
	"esp": ["fra"],
	"fra": ["esp", "deu", "che", "ita"],
	"deu": ["fra", "che", "pol"],
	"che": ["fra", "deu", "ita"],
	"ita": ["fra", "che"],
	"pol": ["deu", "ukr", "rus"],
	"ukr": ["pol", "rus"],
	"gbr": [],
	"mar": [],
	"sen": [],
	"nga": [],
	"ago": [],
	"zaf": [],
	"eth": ["egy"],
	"egy": ["eth", "isr", "pse"],
	"isr": ["egy", "pse"],
	"pse": ["egy", "isr"],
	"rus": ["pol", "ukr", "kaz", "chn", "prk"],
	"tur": ["irn", "irq"],
	"irn": ["tur", "irq", "pak"],
	"irq": ["tur", "irn", "sau"],
	"sau": ["irq"],
	"kaz": ["rus", "chn"],
	"chn": ["rus", "kaz", "ind", "pak", "vnm", "prk"],
	"ind": ["chn", "pak"],
	"pak": ["irn", "chn", "ind"],
	"vnm": ["chn"],
	"prk": ["chn", "rus", "kor"],
	"kor": ["prk"],
	"jpn": [],
	"idn": [],
	"aus": []
}

const FREE_MODE_SEA_ZONES: Dictionary = {
	"bra": ["atlantic_south"],
	"arg": ["atlantic_south"],
	"bol": [],
	"col": ["caribbean", "pacific_east"],
	"ven": ["caribbean"],
	"usa": ["atlantic_north", "caribbean", "pacific_east"],
	"can": ["atlantic_north", "pacific_east"],
	"mex": ["caribbean", "pacific_east"],
	"esp": ["atlantic_north", "mediterranean"],
	"fra": ["atlantic_north", "mediterranean"],
	"deu": ["north_sea_baltic"],
	"che": [],
	"ita": ["mediterranean"],
	"pol": ["north_sea_baltic"],
	"ukr": ["black_sea"],
	"gbr": ["atlantic_north", "north_sea_baltic"],
	"mar": ["atlantic_north", "mediterranean"],
	"sen": ["atlantic_north"],
	"nga": ["atlantic_south"],
	"ago": ["atlantic_south"],
	"zaf": ["atlantic_south", "indian_ocean"],
	"eth": [],
	"egy": ["mediterranean", "red_sea"],
	"isr": ["mediterranean", "red_sea"],
	"pse": ["mediterranean"],
	"rus": ["north_sea_baltic", "black_sea", "pacific_west"],
	"tur": ["mediterranean", "black_sea"],
	"irn": ["persian_gulf"],
	"irq": ["persian_gulf"],
	"sau": ["red_sea", "persian_gulf"],
	"kaz": [],
	"chn": ["south_china_sea", "pacific_west"],
	"ind": ["indian_ocean"],
	"pak": ["indian_ocean"],
	"vnm": ["south_china_sea"],
	"prk": ["pacific_west"],
	"kor": ["pacific_west"],
	"jpn": ["pacific_west"],
	"idn": ["indian_ocean", "south_china_sea"],
	"aus": ["indian_ocean", "pacific_west"]
}

const STORY_MODE_LAND_NEIGHBORS: Dictionary = {
	"bra": ["bol"],
	"bol": ["bra"],
	"deu": ["che", "ussr"],
	"che": ["deu"],
	"ussr": ["deu", "irn"],
	"irn": ["ussr"],
	"usa": [],
	"gbr": [],
	"jpn": []
}

const STORY_MODE_SEA_ZONES: Dictionary = {
	"bra": ["atlantic_south"],
	"bol": [],
	"deu": ["north_sea_baltic"],
	"che": [],
	"ussr": ["north_sea_baltic", "black_sea", "pacific_west"],
	"irn": ["persian_gulf"],
	"usa": ["atlantic_north", "pacific_east"],
	"gbr": ["atlantic_north", "north_sea_baltic"],
	"jpn": ["pacific_west"]
}


static func _is_free_mode_state(state: RefCounted) -> bool:
	return state != null and state.get("territories") != null and typeof(state.get("territories")) == TYPE_DICTIONARY and not (state.get("territories") as Dictionary).is_empty()


static func get_land_neighbors(state: RefCounted, territory_id: String) -> Array[String]:
	var out: Array[String] = []
	if _is_free_mode_state(state):
		var nations: Dictionary = state.get("nations") as Dictionary
		if nations.has(territory_id):
			var nd: Dictionary = nations[territory_id] as Dictionary
			if nd.has("land_neighbors") and typeof(nd["land_neighbors"]) == TYPE_ARRAY:
				for nb_v: Variant in (nd["land_neighbors"] as Array):
					out.append(str(nb_v))
				return out
		for nb_s: Variant in (FREE_MODE_LAND_NEIGHBORS.get(territory_id, []) as Array):
			out.append(str(nb_s))
		return out
	for nb_st: Variant in (STORY_MODE_LAND_NEIGHBORS.get(territory_id, []) as Array):
		out.append(str(nb_st))
	return out


static func get_sea_zones(state: RefCounted, territory_id: String) -> Array[String]:
	var out: Array[String] = []
	if _is_free_mode_state(state):
		var nations: Dictionary = state.get("nations") as Dictionary
		if nations.has(territory_id):
			var nd: Dictionary = nations[territory_id] as Dictionary
			if nd.has("sea_zones") and typeof(nd["sea_zones"]) == TYPE_ARRAY:
				for sz_v: Variant in (nd["sea_zones"] as Array):
					out.append(str(sz_v))
				return out
		for sz_s: Variant in (FREE_MODE_SEA_ZONES.get(territory_id, []) as Array):
			out.append(str(sz_s))
		return out
	for sz_st: Variant in (STORY_MODE_SEA_ZONES.get(territory_id, []) as Array):
		out.append(str(sz_st))
	return out


static func get_territory_controller(state: RefCounted, territory_id: String) -> String:
	if _is_free_mode_state(state):
		var terrs: Dictionary = state.get("territories") as Dictionary
		if terrs.has(territory_id):
			return str((terrs[territory_id] as Dictionary).get("owner_id", ""))
		return ""
	return territory_id


static func get_controlled_territories(state: RefCounted, country_id: String) -> Array[String]:
	var out: Array[String] = []
	if _is_free_mode_state(state):
		var terrs: Dictionary = state.get("territories") as Dictionary
		var keys: Array = terrs.keys()
		keys.sort()
		for tid_v: Variant in keys:
			var tid: String = str(tid_v)
			if str((terrs[tid] as Dictionary).get("owner_id", "")) == country_id:
				out.append(tid)
		return out
	if not country_id.is_empty():
		out.append(country_id)
	return out


static func has_direct_land_border(state: RefCounted, attacker_id: String, target_territory_id: String) -> bool:
	var owned: Array[String] = get_controlled_territories(state, attacker_id)
	for own_tid: String in owned:
		if get_land_neighbors(state, own_tid).has(target_territory_id):
			return true
	return false


static func has_naval_projection(state: RefCounted, attacker_id: String, context: Dictionary = {}) -> bool:
	if bool(context.get("force_no_naval", false)):
		return false
	if context.has("naval_projection_override"):
		return bool(context["naval_projection_override"])
	var owned: Array[String] = get_controlled_territories(state, attacker_id)
	var has_coast: bool = false
	for own_tid: String in owned:
		if not get_sea_zones(state, own_tid).is_empty():
			has_coast = true
			break
	if not has_coast:
		return false
	if _is_free_mode_state(state):
		if attacker_id == str(state.get("player_country_id")):
			var ars: Dictionary = state.get("arsenal") as Dictionary
			return int(ars.get("ship", 0)) >= 1
		var nations: Dictionary = state.get("nations") as Dictionary
		if nations.has(attacker_id):
			var nd: Dictionary = nations[attacker_id] as Dictionary
			if nd.has("naval_capacity"):
				return int(nd.get("naval_capacity", 0)) >= 1
			return bool(nd.get("is_coastal", false)) and int(nd.get("divisions", 0)) >= 4
		return false
	# Modo História
	if attacker_id == str(state.get("player_country_id")):
		var nat: Dictionary = state.get("nation") as Dictionary
		var fleet: int = int((nat.get("arsenal", {}) as Dictionary).get("ship", 0))
		if fleet > 0:
			return true
		var inv: Dictionary = state.get("units_in_service") as Dictionary if typeof(state.get("units_in_service")) == TYPE_DICTIONARY else {}
		return int(inv.get("ship", 0)) >= 1 or int(nat.get("divisions", 0)) >= 5
	return true


static func find_sea_route(
	state: RefCounted,
	attacker_id: String,
	target_territory_id: String,
	context: Dictionary = {}
) -> Dictionary:
	var blocked_zones: Array = context.get("blocked_sea_zones", []) as Array
	var start_zones: Array[String] = []
	for own_tid: String in get_controlled_territories(state, attacker_id):
		for sz: String in get_sea_zones(state, own_tid):
			if not blocked_zones.has(sz) and not start_zones.has(sz):
				start_zones.append(sz)
	var goal_zones: Array[String] = []
	for gsz: String in get_sea_zones(state, target_territory_id):
		if not blocked_zones.has(gsz) and not goal_zones.has(gsz):
			goal_zones.append(gsz)

	if start_zones.is_empty() or goal_zones.is_empty():
		return {"connected": false, "sea_path": [], "reason": "Sem conexão costeira operacional entre atacante e alvo."}
	if not has_naval_projection(state, attacker_id, context):
		return {"connected": false, "sea_path": [], "reason": "Capacidade naval insuficiente para desembarque marítimo (produza ao menos 1 Navio na Oficina)."}

	# BFS sobre SEA_ZONE_GRAPH
	var queue: Array = []
	var visited: Dictionary = {}
	var parent_z: Dictionary = {}
	start_zones.sort()
	for sz0: String in start_zones:
		queue.append(sz0)
		visited[sz0] = true
		parent_z[sz0] = ""

	var found_goal: String = ""
	var head: int = 0
	while head < queue.size():
		var cur: String = str(queue[head])
		head += 1
		if goal_zones.has(cur):
			found_goal = cur
			break
		var nbs: Array = (SEA_ZONE_GRAPH.get(cur, []) as Array).duplicate()
		nbs.sort()
		for nb_v: Variant in nbs:
			var nb: String = str(nb_v)
			if blocked_zones.has(nb) or visited.has(nb):
				continue
			visited[nb] = true
			parent_z[nb] = cur
			queue.append(nb)

	if found_goal.is_empty():
		return {"connected": false, "sea_path": [], "reason": "Rota marítima bloqueada ou mares desconectados."}

	var spath: Array[String] = []
	var walk: String = found_goal
	while not walk.is_empty():
		spath.push_front(walk)
		walk = str(parent_z.get(walk, ""))
	return {"connected": true, "sea_path": spath, "reason": ""}


## Encontra o menor corredor terrestre potencial (até max_hops países intermediários),
## independente de autorização, para informar a UI/IA quais anfitriões precisam liberar passagem.
static func find_potential_land_corridor(
	state: RefCounted,
	attacker_id: String,
	target_territory_id: String,
	max_foreign_hops: int = 2
) -> Dictionary:
	var target_owner: String = get_territory_controller(state, target_territory_id)
	var owned: Array[String] = get_controlled_territories(state, attacker_id)
	if owned.is_empty():
		return {"found": false, "path": [], "grantors": [], "staging_grantor": ""}

	if has_direct_land_border(state, attacker_id, target_territory_id):
		for o0: String in owned:
			if get_land_neighbors(state, o0).has(target_territory_id):
				return {"found": true, "direct": true, "path": [o0, target_territory_id], "grantors": [], "staging_grantor": ""}

	# BFS sobre territórios terrestres, contando saltos estrangeiros
	var queue: Array = []
	var best_hops: Dictionary = {}
	for o_tid: String in owned:
		queue.append({"tid": o_tid, "path": [o_tid], "grantors": [], "hops": 0})
		best_hops[o_tid] = 0

	var head: int = 0
	while head < queue.size():
		var item: Dictionary = queue[head] as Dictionary
		head += 1
		var cur_tid: String = str(item["tid"])
		var cur_path: Array = item["path"] as Array
		var cur_grantors: Array = item["grantors"] as Array
		var cur_hops: int = int(item["hops"])

		var nbs: Array[String] = get_land_neighbors(state, cur_tid)
		nbs.sort()
		for nb: String in nbs:
			if nb == target_territory_id:
				var final_path: Array[String] = []
				for pv: Variant in cur_path:
					final_path.append(str(pv))
				final_path.append(target_territory_id)
				var final_grantors: Array[String] = []
				for gv: Variant in cur_grantors:
					var gs: String = str(gv)
					if not final_grantors.has(gs):
						final_grantors.append(gs)
				var staging_g: String = str(cur_grantors[cur_grantors.size() - 1]) if not cur_grantors.is_empty() else ""
				return {
					"found": true,
					"direct": final_grantors.is_empty(),
					"path": final_path,
					"grantors": final_grantors,
					"staging_grantor": staging_g
				}

			var ctrl: String = get_territory_controller(state, nb)
			if ctrl.is_empty() or ctrl == target_owner:
				continue
			var next_hops: int = cur_hops if ctrl == attacker_id else (cur_hops + 1)
			if next_hops > max_foreign_hops:
				continue
			if best_hops.has(nb) and int(best_hops[nb]) <= next_hops:
				continue
			best_hops[nb] = next_hops
			var np: Array = cur_path.duplicate()
			np.append(nb)
			var ng: Array = cur_grantors.duplicate()
			if ctrl != attacker_id:
				ng.append(ctrl)
			queue.append({"tid": nb, "path": np, "grantors": ng, "hops": next_hops})

	return {"found": false, "direct": false, "path": [], "grantors": [], "staging_grantor": ""}


## Encontra a melhor rota ATUALMENTE AUTORIZADA (fronteira direta -> corredor autorizado -> rota marítima).
static func find_authorized_attack_route(
	state: RefCounted,
	attacker_id: String,
	target_territory_id: String,
	access_validator: Callable,
	context: Dictionary = {}
) -> Dictionary:
	var target_owner: String = get_territory_controller(state, target_territory_id)
	var owned: Array[String] = get_controlled_territories(state, attacker_id)
	if owned.is_empty() or target_owner.is_empty():
		return {"reachable": false, "route_type": "none", "path": [], "grantors": [], "missing_grantors": [], "reason": "Território ou controlador inválido."}

	# 1. Fronteira terrestre direta
	for o0: String in owned:
		if get_land_neighbors(state, o0).has(target_territory_id):
			return {
				"reachable": true,
				"route_type": "direct_land",
				"path": [o0, target_territory_id],
				"grantors": [],
				"missing_grantors": [],
				"reason": ""
			}

	# 2. Corredor terrestre autorizado (BFS exigindo transit nos intermediários e offensive_staging no último elo!)
	var max_hops: int = int(context.get("max_corridor_hops", 3))
	var queue: Array = []
	var visited_hops: Dictionary = {}
	for o_tid: String in owned:
		queue.append({"tid": o_tid, "path": [o_tid], "grantors": [], "hops": 0})
		visited_hops[o_tid] = 0

	var head: int = 0
	while head < queue.size():
		var item: Dictionary = queue[head] as Dictionary
		head += 1
		var cur_tid: String = str(item["tid"])
		var cur_path: Array = item["path"] as Array
		var cur_grantors: Array = item["grantors"] as Array
		var cur_hops: int = int(item["hops"])

		var nbs: Array[String] = get_land_neighbors(state, cur_tid)
		nbs.sort()
		for nb: String in nbs:
			if nb == target_territory_id:
				if cur_grantors.is_empty():
					return {
						"reachable": true,
						"route_type": "direct_land",
						"path": cur_path + [target_territory_id],
						"grantors": [],
						"missing_grantors": [],
						"reason": ""
					}
				var last_grantor: String = str(cur_grantors[cur_grantors.size() - 1])
				# O último elo antes da fronteira do alvo DEVE autorizar offensive_staging!
				if access_validator.is_valid() and bool(access_validator.call(state, last_grantor, attacker_id, target_owner, "offensive_staging")):
					var fp: Array[String] = []
					for pv: Variant in cur_path:
						fp.append(str(pv))
					fp.append(target_territory_id)
					var fg: Array[String] = []
					for gv: Variant in cur_grantors:
						var gs: String = str(gv)
						if not fg.has(gs):
							fg.append(gs)
					return {
						"reachable": true,
						"route_type": "corridor",
						"path": fp,
						"grantors": fg,
						"missing_grantors": [],
						"reason": ""
					}
				continue

			var ctrl: String = get_territory_controller(state, nb)
			if ctrl.is_empty() or ctrl == target_owner:
				continue
			var next_hops: int = cur_hops if ctrl == attacker_id else (cur_hops + 1)
			if next_hops > max_hops:
				continue
			if ctrl != attacker_id:
				if not access_validator.is_valid():
					continue
				# Permite transitar pelo território se concedeu ao menos "transit" (ou "offensive_staging") para o alvo
				if not bool(access_validator.call(state, ctrl, attacker_id, target_owner, "transit")):
					continue
			if visited_hops.has(nb) and int(visited_hops[nb]) <= next_hops:
				continue
			visited_hops[nb] = next_hops
			var np: Array = cur_path.duplicate()
			np.append(nb)
			var ng: Array = cur_grantors.duplicate()
			if ctrl != attacker_id:
				ng.append(ctrl)
			queue.append({"tid": nb, "path": np, "grantors": ng, "hops": next_hops})

	# 3. Rota marítima operacional (exige zonas conectadas + projeção naval!)
	var sea_res: Dictionary = find_sea_route(state, attacker_id, target_territory_id, context)
	if bool(sea_res.get("connected", false)):
		return {
			"reachable": true,
			"route_type": "naval",
			"path": sea_res.get("sea_path", []),
			"grantors": [],
			"missing_grantors": [],
			"reason": ""
		}

	# Nenhuma rota válida agora — descobrir corredor potencial para informar o jogador com clareza
	var pot: Dictionary = find_potential_land_corridor(state, attacker_id, target_territory_id, 2)
	var missing_g: Array[String] = []
	if bool(pot.get("found", false)):
		for g_v: Variant in (pot.get("grantors", []) as Array):
			var g_id: String = str(g_v)
			var req_scope: String = "offensive_staging" if g_id == str(pot.get("staging_grantor", "")) else "transit"
			if not access_validator.is_valid() or not bool(access_validator.call(state, g_id, attacker_id, target_owner, req_scope)):
				if not missing_g.has(g_id):
					missing_g.append(g_id)

	var reason_msg: String = str(sea_res.get("reason", "Sem fronteira terrestre direta, corredor autorizado ou rota marítima válida."))
	if not missing_g.is_empty():
		reason_msg = "Sem fronteira direta ou rota naval — solicite passagem militar ofensiva (staging) via: %s." % ", ".join(PackedStringArray(missing_g))
	return {
		"reachable": false,
		"route_type": "none",
		"path": pot.get("path", []),
		"grantors": [],
		"missing_grantors": missing_g,
		"staging_grantor": str(pot.get("staging_grantor", "")),
		"reason": reason_msg
	}
