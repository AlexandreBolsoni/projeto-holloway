class_name MilitaryOobSystem
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
## Núcleo Canônico de Ordem de Batalha (OOB), Conservação Estável de Efetivos,
## Alocação Exclusiva de Equipamentos por Formação, Fórmula Definitiva de Combate
## e Paridade Econômico-Material da IA (v1.7.2 — 100% determinístico e offline).

const BRANCHES: Array[String] = ["infantry", "armored", "air", "naval"]
const LAND_BRANCHES: Array[String] = ["infantry", "armored"]

const NOMINAL_TROOPS: Dictionary = {
	"infantry": 12000,
	"armored": 14000,
	"air": 3500,
	"naval": 2800
}

const BATCHES_REQUIRED: Dictionary = {
	"infantry": 0,
	"armored": 2,
	"air": 3,
	"naval": 2
}

const BRANCH_TO_VEHICLE_TYPE: Dictionary = {
	"armored": "tank",
	"air": "aircraft",
	"naval": "ship"
}

## Tipos aceitos por ramo: as alas aéreas podem ser equipadas com aviões ou com helicópteros.
const BRANCH_ACCEPTED_TYPES: Dictionary = {
	"armored": ["tank"],
	"air": ["aircraft", "helicopter"],
	"naval": ["ship"]
}

const UNITS_PER_BATCH: Dictionary = {
	"tank": 90,
	"aircraft": 24,
	"helicopter": 24,
	"ship": 3
}

const BASE_COMBAT_POWER: Dictionary = {
	"infantry": 16.0,
	"armored": 26.0,
	"air": 22.0,
	"naval": 24.0
}

const UNEQUIPPED_ALPHA: Dictionary = {
	"infantry": 1.00,
	"armored": 0.35,
	"air": 0.15,
	"naval": 0.15
}

const RECRUIT_COST_TREASURY: Dictionary = {
	"infantry": 20.0,
	"armored": 28.0,
	"air": 32.0,
	"naval": 36.0
}

const RECRUIT_COST_ORE: Dictionary = {
	"infantry": 5.0,
	"armored": 8.0,
	"air": 8.0,
	"naval": 10.0
}

const RECRUIT_TURNS: Dictionary = {
	"infantry": 1,
	"armored": 2,
	"air": 2,
	"naval": 2
}

const AI_BATCH_COST_TREASURY: Dictionary = {
	"tank": 22.0,
	"aircraft": 26.0,
	"ship": 32.0
}

const AI_BATCH_COST_ORE: Dictionary = {
	"tank": 8.0,
	"aircraft": 8.0,
	"ship": 12.0
}

const MIN_COMBAT_STAFF_RATIO: float = 0.25
const ACCOUNTING_COHORT_RATE: float = 0.060
const POSTURE_PEACE: String = "peace"
const POSTURE_PARTIAL: String = "partial"
const POSTURE_TOTAL_WAR: String = "total_war"

const MOBILIZATION_RATES: Dictionary = {
	"peace": 0.010,
	"partial": 0.022,
	"total_war": 0.040
}

# Catálogo Demográfico Canônico Único (40 Nações Modo Livre 2026 + 9 Nações Modo História 1939)
const CANONICAL_DEMOGRAPHICS: Dictionary = {
	"bra":  {"real_2026_m": 213.0,  "free_base_m": 213.0,  "real_1939_m": 41.2,  "story_era1_m": 41.2,  "free_override": false, "story_override": false},
	"usa":  {"real_2026_m": 340.0,  "free_base_m": 340.0,  "real_1939_m": 131.0, "story_era1_m": 131.0, "free_override": false, "story_override": false},
	"can":  {"real_2026_m": 41.0,   "free_base_m": 41.0,   "real_1939_m": 11.3,  "story_era1_m": 11.3,  "free_override": false, "story_override": false},
	"mex":  {"real_2026_m": 131.0,  "free_base_m": 131.0,  "real_1939_m": 19.4,  "story_era1_m": 19.4,  "free_override": false, "story_override": false},
	"arg":  {"real_2026_m": 46.0,   "free_base_m": 46.0,   "real_1939_m": 14.0,  "story_era1_m": 14.0,  "free_override": false, "story_override": false},
	"col":  {"real_2026_m": 53.0,   "free_base_m": 53.0,   "real_1939_m": 8.9,   "story_era1_m": 8.9,   "free_override": false, "story_override": false},
	"bol":  {"real_2026_m": 12.6,   "free_base_m": 12.6,   "real_1939_m": 2.7,   "story_era1_m": 5.2,   "free_override": false, "story_override": true},
	"esp":  {"real_2026_m": 48.5,   "free_base_m": 48.5,   "real_1939_m": 25.6,  "story_era1_m": 25.6,  "free_override": false, "story_override": false},
	"fra":  {"real_2026_m": 66.5,   "free_base_m": 66.5,   "real_1939_m": 41.9,  "story_era1_m": 41.9,  "free_override": false, "story_override": false},
	"deu":  {"real_2026_m": 84.5,   "free_base_m": 84.5,   "real_1939_m": 69.3,  "story_era1_m": 69.3,  "free_override": false, "story_override": false},
	"gbr":  {"real_2026_m": 69.0,   "free_base_m": 69.0,   "real_1939_m": 47.8,  "story_era1_m": 47.8,  "free_override": false, "story_override": false},
	"ita":  {"real_2026_m": 58.8,   "free_base_m": 58.8,   "real_1939_m": 43.9,  "story_era1_m": 43.9,  "free_override": false, "story_override": false},
	"pol":  {"real_2026_m": 37.5,   "free_base_m": 37.5,   "real_1939_m": 35.1,  "story_era1_m": 35.1,  "free_override": false, "story_override": false},
	"che":  {"real_2026_m": 9.0,    "free_base_m": 9.0,    "real_1939_m": 4.2,   "story_era1_m": 6.5,   "free_override": false, "story_override": true},
	"ukr":  {"real_2026_m": 37.0,   "free_base_m": 37.0,   "real_1939_m": 40.5,  "story_era1_m": 40.5,  "free_override": false, "story_override": false},
	"sen":  {"real_2026_m": 18.5,   "free_base_m": 18.5,   "real_1939_m": 2.3,   "story_era1_m": 5.0,   "free_override": false, "story_override": true},
	"mar":  {"real_2026_m": 38.2,   "free_base_m": 38.2,   "real_1939_m": 7.6,   "story_era1_m": 7.6,   "free_override": false, "story_override": false},
	"egy":  {"real_2026_m": 116.0,  "free_base_m": 116.0,  "real_1939_m": 16.5,  "story_era1_m": 16.5,  "free_override": false, "story_override": false},
	"nga":  {"real_2026_m": 232.0,  "free_base_m": 232.0,  "real_1939_m": 28.0,  "story_era1_m": 28.0,  "free_override": false, "story_override": false},
	"zaf":  {"real_2026_m": 63.0,   "free_base_m": 63.0,   "real_1939_m": 10.2,  "story_era1_m": 10.2,  "free_override": false, "story_override": false},
	"eth":  {"real_2026_m": 132.0,  "free_base_m": 132.0,  "real_1939_m": 16.0,  "story_era1_m": 16.0,  "free_override": false, "story_override": false},
	"ago":  {"real_2026_m": 38.0,   "free_base_m": 38.0,   "real_1939_m": 3.7,   "story_era1_m": 5.0,   "free_override": false, "story_override": true},
	"rus":  {"real_2026_m": 144.0,  "free_base_m": 144.0,  "real_1939_m": 109.0, "story_era1_m": 109.0, "free_override": false, "story_override": false},
	"tur":  {"real_2026_m": 86.0,   "free_base_m": 86.0,   "real_1939_m": 17.4,  "story_era1_m": 17.4,  "free_override": false, "story_override": false},
	"irn":  {"real_2026_m": 90.0,   "free_base_m": 90.0,   "real_1939_m": 14.9,  "story_era1_m": 14.9,  "free_override": false, "story_override": false},
	"sau":  {"real_2026_m": 37.0,   "free_base_m": 37.0,   "real_1939_m": 2.7,   "story_era1_m": 5.0,   "free_override": false, "story_override": true},
	"isr":  {"real_2026_m": 9.9,    "free_base_m": 13.5,   "real_1939_m": 1.5,   "story_era1_m": 5.0,   "free_override": true,  "story_override": true},
	"kaz":  {"real_2026_m": 20.5,   "free_base_m": 20.5,   "real_1939_m": 6.1,   "story_era1_m": 6.1,   "free_override": false, "story_override": false},
	"chn":  {"real_2026_m": 1410.0, "free_base_m": 1410.0, "real_1939_m": 517.0, "story_era1_m": 517.0, "free_override": false, "story_override": false},
	"ind":  {"real_2026_m": 1450.0, "free_base_m": 1450.0, "real_1939_m": 318.0, "story_era1_m": 318.0, "free_override": false, "story_override": false},
	"jpn":  {"real_2026_m": 123.5,  "free_base_m": 123.5,  "real_1939_m": 71.4,  "story_era1_m": 71.4,  "free_override": false, "story_override": false},
	"kor":  {"real_2026_m": 51.7,   "free_base_m": 51.7,   "real_1939_m": 15.6,  "story_era1_m": 15.6,  "free_override": false, "story_override": false},
	"idn":  {"real_2026_m": 283.0,  "free_base_m": 283.0,  "real_1939_m": 69.4,  "story_era1_m": 69.4,  "free_override": false, "story_override": false},
	"vnm":  {"real_2026_m": 101.0,  "free_base_m": 101.0,  "real_1939_m": 19.6,  "story_era1_m": 19.6,  "free_override": false, "story_override": false},
	"pak":  {"real_2026_m": 251.0,  "free_base_m": 251.0,  "real_1939_m": 28.0,  "story_era1_m": 28.0,  "free_override": false, "story_override": false},
	"aus":  {"real_2026_m": 27.2,   "free_base_m": 27.2,   "real_1939_m": 7.0,   "story_era1_m": 7.0,   "free_override": false, "story_override": false},
	"irq":  {"real_2026_m": 46.5,   "free_base_m": 46.5,   "real_1939_m": 3.8,   "story_era1_m": 5.0,   "free_override": false, "story_override": true},
	"pse":  {"real_2026_m": 5.5,    "free_base_m": 6.5,    "real_1939_m": 1.5,   "story_era1_m": 5.0,   "free_override": true,  "story_override": true},
	"prk":  {"real_2026_m": 26.5,   "free_base_m": 26.5,   "real_1939_m": 8.5,   "story_era1_m": 8.5,   "free_override": false, "story_override": false},
	"ven":  {"real_2026_m": 29.4,   "free_base_m": 29.4,   "real_1939_m": 3.7,   "story_era1_m": 5.0,   "free_override": false, "story_override": true},
	"ussr": {"real_2026_m": 144.0,  "free_base_m": 144.0,  "real_1939_m": 170.6, "story_era1_m": 170.6, "free_override": false, "story_override": false}
}


static func get_canonical_demographic_base_m(country_id: String, mode: String = "free_mode", fallback_pop_index: float = 50.0) -> float:
	var cid: String = country_id.strip_edges().to_lower()
	if CANONICAL_DEMOGRAPHICS.has(cid):
		var rec: Dictionary = CANONICAL_DEMOGRAPHICS[cid] as Dictionary
		if mode == "story_mode":
			return float(rec.get("story_era1_m", 25.0))
		return float(rec.get("free_base_m", 35.0))
	# Fallback defensivo exclusivo para países hipotéticos de testes fora do catálogo 40+9
	var idx: float = clampf(fallback_pop_index, 10.0, 100.0)
	if idx <= 40.0:
		return lerpf(10.0, 25.0, (idx - 10.0) / 30.0)
	elif idx <= 60.0:
		return lerpf(25.0, 55.0, (idx - 40.0) / 20.0)
	elif idx <= 80.0:
		return lerpf(55.0, 130.0, (idx - 60.0) / 20.0)
	return lerpf(130.0, 240.0, (idx - 80.0) / 20.0)


static func compute_staff_factor(rho_f: float) -> float:
	var r: float = clampf(rho_f, 0.0, 1.0)
	if r >= MIN_COMBAT_STAFF_RATIO:
		return r
	return (r * r) / MIN_COMBAT_STAFF_RATIO


static func compute_tech_multiplier(q_raw: float) -> float:
	return clampf(0.55 + 0.90 * (clampf(q_raw, 0.0, 100.0) / 100.0), 0.45, 1.55)


static func is_formation_combat_effective(formation: Dictionary) -> bool:
	var branch: String = str(formation.get("branch", "infantry"))
	var nom: float = float(maxi(1, int(NOMINAL_TROOPS.get(branch, 12000))))
	var op: float = float(maxi(0, int(formation.get("operational_troops", 0))))
	return (op / nom) >= MIN_COMBAT_STAFF_RATIO


## Fórmula Definitiva de Combate por Formação Individual (Seção 5.4 da v1.7.2):
## P_comb(f) = B_b * f_staff(rho_f) * RDY_f * [alpha_b * (1 - R_f) + R_f * M_tech(Q_raw_f)]
static func compute_formation_combat_power(
	formation: Dictionary,
	blueprints_by_id: Dictionary = {},
	current_era: int = 3,
	ai_pool_branch_opt: Dictionary = {}
) -> Dictionary:
	var branch: String = str(formation.get("branch", "infantry"))
	var base_power: float = float(BASE_COMBAT_POWER.get(branch, 16.0))
	var alpha_b: float = float(UNEQUIPPED_ALPHA.get(branch, 1.0))
	var nom: float = float(maxi(1, int(NOMINAL_TROOPS.get(branch, 12000))))
	var op: float = float(clampi(int(formation.get("operational_troops", int(nom))), 0, int(nom)))
	var rho_f: float = op / nom
	var f_staff: float = compute_staff_factor(rho_f)
	var rdy_f: float = clampf(float(formation.get("readiness", 1.0)), 0.25, 1.0)
	var d_req: int = int(BATCHES_REQUIRED.get(branch, 0))

	var r_f: float = 0.0
	var q_raw: float = 50.0
	var m_tech: float = 1.0
	var alloc_count: int = 0

	if d_req > 0:
		var allocs: Array = formation.get("allocated_batches", []) as Array
		var weighted_q: float = 0.0
		for a_v: Variant in allocs:
			var a: Dictionary = a_v as Dictionary
			var qty: int = maxi(0, int(a.get("qty", 0)))
			if qty <= 0:
				continue
			alloc_count += qty
			var bp_id: String = str(a.get("blueprint_id", ""))
			if bp_id == "__ai_pool__" and not ai_pool_branch_opt.is_empty():
				var ai_sc: float = float(ai_pool_branch_opt.get("avg_score", 50.0))
				weighted_q += float(qty) * ai_sc
			elif blueprints_by_id.has(bp_id):
				var bp: Dictionary = blueprints_by_id[bp_id] as Dictionary
				var stats: Dictionary = bp.get("stats", {}) as Dictionary
				var sc: float = float(stats.get("combat_score", float(bp.get("combat_power", 50.0))))
				var era_d: int = int(bp.get("era_designed", current_era))
				var dep: float = _era_deprecation_factor(era_d, current_era)
				weighted_q += float(qty) * sc * dep
			else:
				weighted_q += float(qty) * float(a.get("eff_score", 50.0))

		r_f = clampf(float(alloc_count) / float(d_req), 0.0, 1.0)
		if alloc_count > 0:
			q_raw = weighted_q / float(alloc_count)
			m_tech = compute_tech_multiplier(q_raw)

	var equip_term: float = alpha_b * (1.0 - r_f) + r_f * m_tech
	var power: float = base_power * f_staff * rdy_f * equip_term
	return {
		"power": roundf(power * 100.0) / 100.0,
		"rho_f": rho_f,
		"f_staff": f_staff,
		"readiness": rdy_f,
		"r_equip": r_f,
		"q_raw": q_raw,
		"m_tech": m_tech,
		"equip_term": equip_term,
		"allocated_count": alloc_count,
		"required_count": d_req,
		"combat_effective": rho_f >= MIN_COMBAT_STAFF_RATIO
	}


static func _era_deprecation_factor(era_designed: int, current_era: int) -> float:
	var gap: int = current_era - era_designed
	if gap <= 0:
		return 1.0
	if gap == 1:
		return 0.72
	return 0.45


static func _make_formation(seq: int, branch: String, assign_type: String = "reserve", assign_target: String = "", troops: int = -1, rdy: float = 1.0) -> Dictionary:
	var nom: int = int(NOMINAL_TROOPS.get(branch, 12000))
	var op: int = nom if troops < 0 else clampi(troops, 0, nom)
	var prefix: String = branch.substr(0, 3)
	return {
		"id": "%s_%03d" % [prefix, seq],
		"branch": branch,
		"assignment_type": assign_type,
		"assignment_target": assign_target,
		"operational_troops": op,
		"readiness": clampf(rdy, 0.25, 1.0),
		"allocated_batches": []
	}


static func ensure_nation_oob(
	nation: Dictionary,
	country_id: String,
	mode: String = "free_mode",
	is_coastal: bool = true,
	territories: Dictionary = {},
	active_wars: Array = [],
	is_legacy_migration: bool = false,
	era: int = 3
) -> Dictionary:
	if nation.has("force_structure") and typeof(nation["force_structure"]) == TYPE_DICTIONARY:
		var fs_exist: Dictionary = nation["force_structure"] as Dictionary
		if fs_exist.has("formations") and fs_exist.has("personnel"):
			reconcile_land_divisions(nation)
			_recompute_derived_fields(nation, is_coastal)
			return nation

	var cid: String = country_id.strip_edges().to_lower()
	var d0: int = maxi(0, int(nation.get("divisions", 4)))
	var ind: float = float(nation.get("industry", 50.0))
	var tr: float = float(nation.get("treasury", 120.0))
	var res: float = float(nation.get("research", 50.0))
	var pop_idx: float = float(nation.get("population_index", 50.0))

	var inf0: int = d0
	var arm0: int = 0
	var air0: int = 0
	var nav0: int = 0

	if not is_legacy_migration:
		if mode == "story_mode":
			arm0 = 2 if d0 >= 9 else (1 if (d0 >= 6 and ind >= 65.0) else 0)
			inf0 = maxi(0, d0 - arm0)
			air0 = 2 if ind >= 65.0 else 1
			nav0 = 0 if not is_coastal else (2 if (cid == "gbr" or cid == "usa" or cid == "jpn") else 1)
		else:
			arm0 = 3 if d0 >= 10 else (2 if d0 >= 7 else (1 if (d0 >= 5 and ind >= 50.0) else 0))
			inf0 = maxi(0, d0 - arm0)
			air0 = 3 if d0 >= 12 else (2 if (d0 >= 8 and ind >= 68.0) else 1)
			nav0 = 0 if not is_coastal else (2 if (d0 >= 12 and ind >= 70.0) else (1 if (ind >= 44.0 or d0 >= 6) else 0))

	var seq: int = 1
	var formations: Dictionary = {"infantry": [], "armored": [], "air": [], "naval": []}

	# Distribuir terrestres entre frentes e guarnições existentes sem jamais duplicar
	var garr_needs: Array = []
	for tid_v: Variant in territories.keys():
		var tid: String = str(tid_v)
		var td: Dictionary = territories[tid] as Dictionary
		if str(td.get("owner_id", "")) == cid:
			var gc: int = maxi(0, int(td.get("garrison_divisions", 0)))
			if gc > 0:
				garr_needs.append({"target": tid, "count": gc})
	garr_needs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["target"]) < str(b["target"]))

	var front_needs: Array = []
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) == "active" and str(w.get("attacker_id", "")) == cid:
			var fc: int = maxi(0, int(w.get("attacker_divisions", 0)))
			if fc > 0:
				front_needs.append({"target": str(w.get("id", "")), "count": fc})

	# Preenche frentes primeiro com blindados + infantaria, depois guarnições, depois reserva
	var land_pool: Array[String] = []
	for _i: int in range(arm0):
		land_pool.append("armored")
	for _j: int in range(inf0):
		land_pool.append("infantry")

	var lp_idx: int = 0
	for fn_d: Variant in front_needs:
		var fd: Dictionary = fn_d as Dictionary
		var need_f: int = int(fd["count"])
		for _k: int in range(need_f):
			if lp_idx >= land_pool.size():
				break
			var br: String = land_pool[lp_idx]
			lp_idx += 1
			(formations[br] as Array).append(_make_formation(seq, br, "front", str(fd["target"])))
			seq += 1
	for gn_d: Variant in garr_needs:
		var gd: Dictionary = gn_d as Dictionary
		var need_g: int = int(gd["count"])
		for _k2: int in range(need_g):
			if lp_idx >= land_pool.size():
				break
			var br2: String = land_pool[lp_idx]
			lp_idx += 1
			(formations[br2] as Array).append(_make_formation(seq, br2, "garrison", str(gd["target"])))
			seq += 1
	while lp_idx < land_pool.size():
		var br3: String = land_pool[lp_idx]
		lp_idx += 1
		(formations[br3] as Array).append(_make_formation(seq, br3, "reserve", ""))
		seq += 1

	for _a: int in range(air0):
		(formations["air"] as Array).append(_make_formation(seq, "air", "home_patrol", cid))
		seq += 1
	for _nv: int in range(nav0):
		(formations["naval"] as Array).append(_make_formation(seq, "naval", "coastal_patrol", cid))
		seq += 1

	# Coorte Demográfica Estável B_mil (6%) e Limite de Mobilização Ativa L_mob (Paz 1%)
	var demo_m: float = get_canonical_demographic_base_m(cid, mode, pop_idx)
	var b_demo: float = demo_m * 1000000.0
	var b_mil: int = int(roundf(b_demo * ACCOUNTING_COHORT_RATE))
	var active_op: int = 0
	for br_k: String in BRANCHES:
		for f_v: Variant in (formations[br_k] as Array):
			active_op += int((f_v as Dictionary).get("operational_troops", 0))
	if b_mil < active_op:
		b_mil = active_op
		demo_m = roundf((float(b_mil) / (ACCOUNTING_COHORT_RATE * 1000000.0)) * 10.0) / 10.0

	var civ_elig: int = maxi(0, b_mil - active_op)

	# Dotação inicial coerente com cenário para IA (ZERO equipamento inventado em migração legada!)
	var ai_pool: Dictionary = {
		"tank": {"operational": 0, "in_maintenance": 0, "avg_score": 50.0},
		"aircraft": {"operational": 0, "in_maintenance": 0, "avg_score": 50.0},
		"ship": {"operational": 0, "in_maintenance": 0, "avg_score": 50.0}
	}
	if not is_legacy_migration:
		var eta0: float = clampf(0.35 + 0.65 * ((0.60 * ind + 0.40 * (minf(tr, 200.0) / 2.0)) / 100.0), 0.25, 1.0)
		var q0: float = clampf(36.0 + 0.42 * res, 38.0, 76.0) if mode != "story_mode" else clampf(30.0 + 0.35 * res, 32.0, 62.0)
		ai_pool["tank"] = {
			"operational": int(roundf(float(arm0 * int(BATCHES_REQUIRED["armored"])) * eta0)),
			"in_maintenance": 0,
			"avg_score": roundf(q0 * 10.0) / 10.0
		}
		ai_pool["aircraft"] = {
			"operational": int(roundf(float(air0 * int(BATCHES_REQUIRED["air"])) * eta0)),
			"in_maintenance": 0,
			"avg_score": roundf(q0 * 10.0) / 10.0
		}
		ai_pool["ship"] = {
			"operational": 0 if not is_coastal else int(roundf(float(nav0 * int(BATCHES_REQUIRED["naval"])) * eta0)),
			"in_maintenance": 0,
			"avg_score": roundf(q0 * 10.0) / 10.0
		}

	nation["is_coastal"] = is_coastal
	nation["force_structure"] = {
		"next_formation_seq": seq,
		"formations": formations,
		"infantry_divisions": inf0,
		"armored_divisions": arm0,
		"air_wings": air0,
		"naval_squadrons": nav0,
		"total_formations_all_branches": inf0 + arm0 + air0 + nav0,
		"training_queue": [],
		"personnel": {
			"demographic_base_m": demo_m,
			"accounting_cohort_pool": b_mil,
			"mobilization_posture": POSTURE_PEACE,
			"active_mobilization_limit": int(roundf(demo_m * 1000000.0 * float(MOBILIZATION_RATES[POSTURE_PEACE]))),
			"active_nominal": active_op,
			"active_operational": active_op,
			"unavailable_wounded": 0,
			"in_training": 0,
			"permanent_casualties": 0,
			"demobilized_ineligible": 0,
			"civilian_eligible_pool": civ_elig,
			"available_reserves": 0,
			"recovered_total": 0,
			"demobilized_total": 0,
			"over_mobilization_grace_turns": 0
		},
		"equipment_maintenance": {},
		"equipment_lost_total": 0,
		"ai_equipment_pool": ai_pool,
		"ai_production_orders": [],
		"era_ref": era
	}
	_recompute_derived_fields(nation, is_coastal)
	if not is_legacy_migration:
		rebalance_ai_equipment_allocations(nation)
	return nation


static func _recompute_derived_fields(nation: Dictionary, is_coastal: bool = true) -> void:
	if not nation.has("force_structure"):
		return
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var forms: Dictionary = fs.get("formations", {}) as Dictionary
	if not is_coastal and forms.has("naval"):
		(forms["naval"] as Array).clear()
	var inf_c: int = (forms.get("infantry", []) as Array).size()
	var arm_c: int = (forms.get("armored", []) as Array).size()
	var air_c: int = (forms.get("air", []) as Array).size()
	var nav_c: int = (forms.get("naval", []) as Array).size()
	fs["infantry_divisions"] = inf_c
	fs["armored_divisions"] = arm_c
	fs["air_wings"] = air_c
	fs["naval_squadrons"] = nav_c
	fs["total_formations_all_branches"] = inf_c + arm_c + air_c + nav_c
	# Contrato imutável: nation["divisions"] === infantry + armored
	nation["divisions"] = inf_c + arm_c

	var p: Dictionary = fs.get("personnel", {}) as Dictionary
	var nom_sum: int = 0
	var op_sum: int = 0
	for br: String in BRANCHES:
		var br_nom: int = int(NOMINAL_TROOPS[br])
		for f_v: Variant in (forms.get(br, []) as Array):
			var fd: Dictionary = f_v as Dictionary
			nom_sum += br_nom
			op_sum += clampi(int(fd.get("operational_troops", 0)), 0, br_nom)

	var train_sum: int = 0
	for ord_v: Variant in (fs.get("training_queue", []) as Array):
		var ord: Dictionary = ord_v as Dictionary
		train_sum += maxi(0, int(ord.get("soldiers_locked", 0)))

	p["active_nominal"] = nom_sum
	p["active_operational"] = op_sum
	p["in_training"] = train_sum

	var b_mil: int = int(p.get("accounting_cohort_pool", 600000))
	var unavail: int = maxi(0, int(p.get("unavailable_wounded", 0)))
	var dead: int = maxi(0, int(p.get("permanent_casualties", 0)))
	var demob_inelig: int = maxi(0, int(p.get("demobilized_ineligible", 0)))
	var civ_elig: int = maxi(0, b_mil - (op_sum + unavail + train_sum + dead + demob_inelig))
	p["civilian_eligible_pool"] = civ_elig

	var demo_m: float = float(p.get("demographic_base_m", 10.0))
	var posture: String = str(p.get("mobilization_posture", POSTURE_PEACE))
	var mob_rate: float = float(MOBILIZATION_RATES.get(posture, 0.010))
	var l_mob: int = int(roundf(demo_m * 1000000.0 * mob_rate))
	p["active_mobilization_limit"] = l_mob

	var c_uniform: int = op_sum + unavail + train_sum
	p["available_reserves"] = mini(civ_elig, maxi(0, l_mob - c_uniform))
	p["over_mobilization_excess"] = maxi(0, c_uniform - l_mob)
	fs["personnel"] = p
	nation["force_structure"] = fs


static func validate_invariants(nation: Dictionary, blueprints: Array = []) -> Dictionary:
	var errs: Array[String] = []
	if not nation.has("force_structure"):
		return {"ok": false, "errors": ["force_structure ausente"]}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var forms: Dictionary = fs.get("formations", {}) as Dictionary
	var inf_c: int = (forms.get("infantry", []) as Array).size()
	var arm_c: int = (forms.get("armored", []) as Array).size()
	var nav_c: int = (forms.get("naval", []) as Array).size()
	if int(nation.get("divisions", -1)) != inf_c + arm_c:
		errs.append("Contrato violado: nation.divisions (%d) != inf+arm (%d)" % [int(nation.get("divisions", -1)), inf_c + arm_c])
	if not bool(nation.get("is_coastal", true)) and nav_c > 0:
		errs.append("País sem litoral possui %d esquadra(s) naval(is)" % nav_c)

	var seen_ids: Dictionary = {}
	var op_calc: int = 0
	var used_by_bp: Dictionary = {}
	for br: String in BRANCHES:
		for f_v: Variant in (forms.get(br, []) as Array):
			var fd: Dictionary = f_v as Dictionary
			var fid: String = str(fd.get("id", ""))
			if seen_ids.has(fid):
				errs.append("ID de formação duplicado: %s" % fid)
			seen_ids[fid] = true
			op_calc += int(fd.get("operational_troops", 0))
			for a_v: Variant in (fd.get("allocated_batches", []) as Array):
				var a: Dictionary = a_v as Dictionary
				var bpid: String = str(a.get("blueprint_id", ""))
				if not bpid.is_empty() and bpid != "__ai_pool__":
					used_by_bp[bpid] = int(used_by_bp.get(bpid, 0)) + int(a.get("qty", 0))

	var p: Dictionary = fs.get("personnel", {}) as Dictionary
	var b_mil: int = int(p.get("accounting_cohort_pool", 0))
	var sum6: int = op_calc + int(p.get("unavailable_wounded", 0)) + int(p.get("in_training", 0)) + int(p.get("permanent_casualties", 0)) + int(p.get("demobilized_ineligible", 0)) + int(p.get("civilian_eligible_pool", 0))
	if sum6 != b_mil:
		errs.append("Conservação violada: soma 6 compartimentos (%d) != B_mil (%d)" % [sum6, b_mil])

	var maint_map: Dictionary = fs.get("equipment_maintenance", {}) as Dictionary
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var bpid: String = str(bp.get("id", ""))
		var in_svc: int = int(bp.get("units_in_service", 0))
		var alloc: int = int(used_by_bp.get(bpid, 0))
		var maint: int = int(maint_map.get(bpid, 0))
		if alloc + maint > in_svc:
			errs.append("Dupla alocação de lote %s: alloc(%d)+maint(%d) > in_service(%d)" % [bpid, alloc, maint, in_svc])

	return {"ok": errs.is_empty(), "errors": errs}


static func set_mobilization_posture(
	nation: Dictionary,
	posture: String,
	has_active_war: bool = false,
	global_tension: float = 20.0
) -> Dictionary:
	if not MOBILIZATION_RATES.has(posture):
		return {"ok": false, "message": "Postura de mobilização inválida."}
	if posture == POSTURE_PARTIAL and (not has_active_war and global_tension < 50.0):
		return {"ok": false, "message": "Mobilização Parcial requer Tensão Global >= 50 ou guerra ativa."}
	if posture == POSTURE_TOTAL_WAR and not has_active_war:
		return {"ok": false, "message": "Guerra Total só pode ser decretada em conflito armado ativo."}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var p: Dictionary = fs["personnel"] as Dictionary
	var old_posture: String = str(p.get("mobilization_posture", POSTURE_PEACE))
	p["mobilization_posture"] = posture
	if posture == POSTURE_PEACE and old_posture != POSTURE_PEACE:
		p["over_mobilization_grace_turns"] = 2 # Alerta com 2 turnos de carência (AGENTS.md)
	elif posture != POSTURE_PEACE:
		p["over_mobilization_grace_turns"] = 0
	fs["personnel"] = p
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, bool(nation.get("is_coastal", true)))
	return {"ok": true, "posture": posture, "active_mobilization_limit": int((nation["force_structure"]["personnel"] as Dictionary)["active_mobilization_limit"])}


static func apply_combat_casualties(nation: Dictionary, branch: String, assignment_target: String, total_casualties: int) -> Dictionary:
	if total_casualties <= 0 or not nation.has("force_structure"):
		return {"dead": 0, "wounded": 0, "applied": 0}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var list: Array = (fs["formations"] as Dictionary).get(branch, []) as Array
	var targets: Array[int] = []
	for i: int in range(list.size()):
		var fd: Dictionary = list[i] as Dictionary
		if assignment_target.is_empty() or str(fd.get("assignment_target", "")) == assignment_target:
			if int(fd.get("operational_troops", 0)) > 0:
				targets.append(i)
	if targets.is_empty():
		return {"dead": 0, "wounded": 0, "applied": 0}

	var rem: int = total_casualties
	var applied: int = 0
	var per_u: int = maxi(1, int(ceilf(float(total_casualties) / float(targets.size()))))
	for idx_f: int in targets:
		if rem <= 0:
			break
		var fd: Dictionary = list[idx_f] as Dictionary
		var cur_op: int = int(fd.get("operational_troops", 0))
		var loss: int = mini(cur_op, mini(rem, per_u))
		fd["operational_troops"] = cur_op - loss
		list[idx_f] = fd
		rem -= loss
		applied += loss
	if rem > 0:
		for idx_f2: int in targets:
			if rem <= 0:
				break
			var fd2: Dictionary = list[idx_f2] as Dictionary
			var cur_op2: int = int(fd2.get("operational_troops", 0))
			var loss2: int = mini(cur_op2, rem)
			fd2["operational_troops"] = cur_op2 - loss2
			list[idx_f2] = fd2
			rem -= loss2
			applied += loss2

	var dead_add: int = int(floorf(float(applied) * 0.40))
	var wound_add: int = applied - dead_add
	var p: Dictionary = fs["personnel"] as Dictionary
	p["permanent_casualties"] = int(p.get("permanent_casualties", 0)) + dead_add
	p["unavailable_wounded"] = int(p.get("unavailable_wounded", 0)) + wound_add
	fs["personnel"] = p
	(fs["formations"] as Dictionary)[branch] = list
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, bool(nation.get("is_coastal", true)))
	return {"dead": dead_add, "wounded": wound_add, "applied": applied}


static func enqueue_recruit(nation: Dictionary, branch: String, is_coastal: bool = true) -> Dictionary:
	if not BRANCHES.has(branch):
		return {"ok": false, "message": "Ramo militar inválido."}
	if branch == "naval" and not is_coastal:
		return {"ok": false, "message": "Nação sem saída para o mar não pode formar Esquadras Navais."}
	if not nation.has("force_structure"):
		return {"ok": false, "message": "Estrutura OOB não inicializada."}
	_recompute_derived_fields(nation, is_coastal)

	var fs: Dictionary = nation["force_structure"] as Dictionary
	var p: Dictionary = fs["personnel"] as Dictionary
	var nom: int = int(NOMINAL_TROOPS[branch])
	var avail: int = int(p.get("available_reserves", 0))
	if avail < nom:
		return {"ok": false, "message": "Reserva disponível insuficiente (%d / %d militares). Eleve a postura de mobilização ou aguarde recuperação." % [avail, nom]}

	var cost_t: float = float(RECRUIT_COST_TREASURY[branch])
	var cost_o: float = float(RECRUIT_COST_ORE[branch])
	var tr: float = float(nation.get("treasury", 0.0))
	var stk: Dictionary = (nation.get("stockpile", {}) as Dictionary).duplicate(true)
	if tr < cost_t:
		return {"ok": false, "message": "Caixa insuficiente (requer $ %.0fM)." % cost_t}
	if float(stk.get("ore", 0.0)) < cost_o:
		return {"ok": false, "message": "Minério insuficiente (requer %.0f MIN)." % cost_o}

	nation["treasury"] = roundf((tr - cost_t) * 10.0) / 10.0
	stk["ore"] = roundf((float(stk.get("ore", 0.0)) - cost_o) * 10.0) / 10.0
	nation["stockpile"] = stk

	var tq: Array = fs.get("training_queue", []) as Array
	var turns_req: int = int(RECRUIT_TURNS[branch])
	tq.append({
		"branch": branch,
		"is_conversion": false,
		"source_branch": "",
		"soldiers_locked": nom,
		"turns_remaining": turns_req,
		"total_turns": turns_req
	})
	fs["training_queue"] = tq
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, is_coastal)
	return {"ok": true, "turns_remaining": turns_req, "soldiers_locked": nom, "message": "Formação %s em treinamento (%d turno(s) · %d militares)." % [branch.to_upper(), turns_req, nom]}


## Conversão usando o efetivo REAL existente s_actual da formação em reserva (Seção 4.2 v1.7.2)
static func enqueue_conversion(nation: Dictionary, source_branch: String, target_branch: String, is_coastal: bool = true) -> Dictionary:
	if source_branch == target_branch or not BRANCHES.has(source_branch) or not BRANCHES.has(target_branch):
		return {"ok": false, "message": "Conversão de ramo inválida."}
	if source_branch == "air" or source_branch == "naval":
		return {"ok": false, "message": "Para redirecionar Alas Aéreas ou Esquadras Navais, desmobilize e recrute o novo ramo."}
	if target_branch == "naval" and not is_coastal:
		return {"ok": false, "message": "País sem litoral não pode converter formações para Esquadra Naval."}
	if not nation.has("force_structure"):
		return {"ok": false, "message": "Estrutura OOB não inicializada."}
	_recompute_derived_fields(nation, is_coastal)

	var fs: Dictionary = nation["force_structure"] as Dictionary
	var src_list: Array = (fs["formations"] as Dictionary).get(source_branch, []) as Array
	var pick_idx: int = -1
	for i: int in range(src_list.size()):
		if str((src_list[i] as Dictionary).get("assignment_type", "")) == "reserve":
			pick_idx = i
			break
	if pick_idx == -1:
		return {"ok": false, "message": "Nenhuma formação de %s livre na reserva (retire de frentes/guarnições antes de converter)." % source_branch.to_upper()}

	var is_land_swap: bool = (LAND_BRANCHES.has(source_branch) and LAND_BRANCHES.has(target_branch))
	var cost_mult: float = 0.50 if is_land_swap else 0.65
	var turns_req: int = 1 if is_land_swap else 2
	var cost_t: float = roundf(float(RECRUIT_COST_TREASURY[target_branch]) * cost_mult * 10.0) / 10.0
	var tr: float = float(nation.get("treasury", 0.0))
	if tr < cost_t:
		return {"ok": false, "message": "Caixa insuficiente para conversão (requer $ %sM)." % CurrencyFormatterScript.dec(cost_t)}

	var f_src: Dictionary = src_list[pick_idx] as Dictionary
	var s_actual: int = maxi(0, int(f_src.get("operational_troops", 0)))
	var s_nom_target: int = int(NOMINAL_TROOPS[target_branch])
	var p: Dictionary = fs["personnel"] as Dictionary
	var avail_res: int = int(p.get("available_reserves", 0))

	var soldiers_locked: int = 0
	var drawn_from_res: int = 0
	var surplus_to_civ: int = 0
	var surplus_to_inelig: int = 0

	if s_actual < s_nom_target:
		var min_comm: int = int(ceilf(float(s_nom_target) * 0.50))
		if s_actual + avail_res < min_comm:
			return {"ok": false, "message": "Efetivo real (%d) + reserva (%d) abaixo do mínimo de 50%% (%d) para comissionar %s." % [s_actual, avail_res, min_comm, target_branch.to_upper()]}
		drawn_from_res = mini(s_nom_target - s_actual, avail_res)
		soldiers_locked = s_actual + drawn_from_res
	else:
		soldiers_locked = s_nom_target
		var surplus: int = s_actual - s_nom_target
		surplus_to_civ = int(floorf(float(surplus) * 0.85))
		surplus_to_inelig = surplus - surplus_to_civ
		p["demobilized_ineligible"] = int(p.get("demobilized_ineligible", 0)) + surplus_to_inelig
		p["demobilized_total"] = int(p.get("demobilized_total", 0)) + surplus

	# Remove formação de origem (liberando automaticamente todos os lotes alocados para free_stock!)
	src_list.remove_at(pick_idx)
	(fs["formations"] as Dictionary)[source_branch] = src_list
	nation["treasury"] = roundf((tr - cost_t) * 10.0) / 10.0

	var tq: Array = fs.get("training_queue", []) as Array
	tq.append({
		"branch": target_branch,
		"is_conversion": true,
		"source_branch": source_branch,
		"soldiers_locked": soldiers_locked,
		"turns_remaining": turns_req,
		"total_turns": turns_req
	})
	fs["training_queue"] = tq
	fs["personnel"] = p
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, is_coastal)
	return {
		"ok": true,
		"s_actual": s_actual,
		"soldiers_locked": soldiers_locked,
		"drawn_from_res": drawn_from_res,
		"surplus_to_civ": surplus_to_civ,
		"surplus_to_inelig": surplus_to_inelig,
		"turns_remaining": turns_req,
		"message": "Conversão %s -> %s iniciada (%d militares em retreinamento · %d turno(s))." % [source_branch.to_upper(), target_branch.to_upper(), soldiers_locked, turns_req]
	}


static func demobilize_formation(nation: Dictionary, branch: String, is_coastal: bool = true) -> Dictionary:
	if not BRANCHES.has(branch) or not nation.has("force_structure"):
		return {"ok": false, "message": "Ramo inválido."}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var list: Array = (fs["formations"] as Dictionary).get(branch, []) as Array
	var pick_idx: int = -1
	for i: int in range(list.size()):
		if str((list[i] as Dictionary).get("assignment_type", "")) == "reserve":
			pick_idx = i
			break
	if pick_idx == -1:
		return {"ok": false, "message": "Só é permitido desmobilizar formações livres na reserva (retire de frentes/guarnições primeiro)."}

	var fd: Dictionary = list[pick_idx] as Dictionary
	var s_op: int = maxi(0, int(fd.get("operational_troops", 0)))
	var to_civ: int = int(floorf(float(s_op) * 0.85))
	var to_inelig: int = s_op - to_civ
	list.remove_at(pick_idx)
	(fs["formations"] as Dictionary)[branch] = list

	var p: Dictionary = fs["personnel"] as Dictionary
	p["demobilized_ineligible"] = int(p.get("demobilized_ineligible", 0)) + to_inelig
	p["demobilized_total"] = int(p.get("demobilized_total", 0)) + s_op
	fs["personnel"] = p
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, is_coastal)
	return {
		"ok": true,
		"returned_to_civ": to_civ,
		"moved_to_ineligible": to_inelig,
		"message": "Formação %s desmobilizada: %d devolvidos à reserva civil (85%%) e %d veteranos dispensados (15%%)." % [branch.to_upper(), to_civ, to_inelig]
	}


static func process_personnel_turn(
	nation: Dictionary,
	country_id: String,
	health: float = 60.0,
	sanitation: float = 60.0,
	has_supply_surplus: bool = true,
	in_peace_growth: bool = true
) -> Dictionary:
	if not nation.has("force_structure"):
		return {"completed": [], "recovered": 0, "over_mob_penalty": 0.0, "warning": ""}
	var is_coastal: bool = bool(nation.get("is_coastal", true))
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var p: Dictionary = fs["personnel"] as Dictionary

	reconcile_land_divisions(nation)
	fs = nation["force_structure"] as Dictionary
	p = fs["personnel"] as Dictionary

	# 1. Crescimento demográfico suave em paz (+0.12%/trimestre escalado por saúde/saneamento -> adiciona diretamente a B_mil e P_civ_elig)
	if in_peace_growth:
		var growth_rate: float = clampf(0.0008 + ((health + sanitation) / 200.0) * 0.0010, 0.0005, 0.0018)
		var old_demo_m: float = float(p.get("demographic_base_m", 10.0))
		var new_demo_m: float = old_demo_m * (1.0 + growth_rate)
		var new_b_mil: int = int(roundf(new_demo_m * 1000000.0 * ACCOUNTING_COHORT_RATE))
		if new_b_mil > int(p.get("accounting_cohort_pool", 0)):
			p["demographic_base_m"] = roundf(new_demo_m * 1000.0) / 1000.0
			p["accounting_cohort_pool"] = new_b_mil

	# 2. Recuperação de feridos (25% base até 42% com Saúde alta -> transfere de unavailable para civ_elig)
	var unavail: int = maxi(0, int(p.get("unavailable_wounded", 0)))
	var rec_rate: float = clampf(0.25 + (health / 100.0) * 0.17, 0.25, 0.42)
	var recovered: int = int(floorf(float(unavail) * rec_rate)) if unavail > 0 else 0
	if unavail > 0 and recovered == 0:
		recovered = mini(unavail, 250)
	p["unavailable_wounded"] = unavail - recovered
	p["recovered_total"] = int(p.get("recovered_total", 0)) + recovered
	fs["personnel"] = p
	nation["force_structure"] = fs

	# 3. Avanço da fila de treinamento / conversão
	var completed: Array[String] = []
	var rem_q: Array = []
	var next_seq: int = int(fs.get("next_formation_seq", 100))
	for ord_v: Variant in (fs.get("training_queue", []) as Array):
		var ord: Dictionary = (ord_v as Dictionary).duplicate(true)
		var rem_t: int = int(ord.get("turns_remaining", 1)) - 1
		if rem_t <= 0:
			var br: String = str(ord.get("branch", "infantry"))
			if br == "naval" and not is_coastal:
				# Reembolso de pessoal caso tenha perdido litoral durante o treino
				continue
			var troops_ready: int = maxi(1, int(ord.get("soldiers_locked", int(NOMINAL_TROOPS[br]))))
			var def_assign: String = "home_patrol" if br == "air" else ("coastal_patrol" if br == "naval" else "reserve")
			var def_target: String = country_id if (br == "air" or br == "naval") else ""
			var nf: Dictionary = _make_formation(next_seq, br, def_assign, def_target, troops_ready, 0.92)
			next_seq += 1
			((fs["formations"] as Dictionary)[br] as Array).append(nf)
			completed.append(br)
		else:
			ord["turns_remaining"] = rem_t
			rem_q.append(ord)
	fs["training_queue"] = rem_q
	fs["next_formation_seq"] = next_seq
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, is_coastal)

	# 4. Reforço automático de formações desfalcadas (até 20% do déficit/turno a partir de available_reserves)
	if has_supply_surplus:
		var avail_r: int = int((nation["force_structure"]["personnel"] as Dictionary).get("available_reserves", 0))
		if avail_r > 0:
			for br_r: String in BRANCHES:
				var nom_r: int = int(NOMINAL_TROOPS[br_r])
				var flist: Array = ((nation["force_structure"]["formations"] as Dictionary)[br_r] as Array)
				for i: int in range(flist.size()):
					if avail_r <= 0:
						break
					var fd: Dictionary = flist[i] as Dictionary
					var cur_t: int = int(fd.get("operational_troops", nom_r))
					if cur_t < nom_r:
						var def_t: int = nom_r - cur_t
						var add_t: int = mini(avail_r, maxi(1, int(ceilf(float(def_t) * 0.20))))
						fd["operational_troops"] = cur_t + add_t
						flist[i] = fd
						avail_r -= add_t
				(nation["force_structure"]["formations"] as Dictionary)[br_r] = flist
			_recompute_derived_fields(nation, is_coastal)

	# 5. Regra de carência de 2 turnos para excesso de mobilização pós-guerra
	var p_now: Dictionary = (nation["force_structure"] as Dictionary)["personnel"] as Dictionary
	var excess: int = int(p_now.get("over_mobilization_excess", 0))
	var over_penalty: float = 0.0
	var warn_msg: String = ""
	if excess > 0 and str(p_now.get("mobilization_posture", POSTURE_PEACE)) == POSTURE_PEACE:
		var grace: int = int(p_now.get("over_mobilization_grace_turns", 0))
		if grace > 0:
			p_now["over_mobilization_grace_turns"] = grace - 1
			warn_msg = "ALERTA DE DESMOBILIZAÇÃO: Excesso de %d militares em tempo de paz (%d turno(s) de carência antes da sobretaxa fiscal)." % [excess, grace]
		else:
			over_penalty = clampf(roundf((float(excess) / 25000.0) * 1.5 * 10.0) / 10.0, 1.0, 25.0)
			nation["treasury"] = roundf((float(nation.get("treasury", 0.0)) - over_penalty) * 10.0) / 10.0
			warn_msg = "SOBRETAXA PÓS-GUERRA: Excesso de %d militares em paz custou -$ %sM." % [excess, CurrencyFormatterScript.dec(over_penalty)]
	(nation["force_structure"] as Dictionary)["personnel"] = p_now

	return {"completed": completed, "recovered": recovered, "over_mob_penalty": over_penalty, "warning": warn_msg}


## Política Determinística de Alocação Exclusiva de Equipamentos por Formação Individual (Seção 5.2 v1.7.2)
static func rebalance_equipment_allocations(
	nation: Dictionary,
	blueprints: Array,
	current_era: int = 3,
	territories: Dictionary = {},
	active_wars: Array = [],
	bilateral_tension: Dictionary = {},
	country_id: String = ""
) -> void:
	if not nation.has("force_structure"):
		return
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var maint_map: Dictionary = fs.get("equipment_maintenance", {}) as Dictionary

	var war_map: Dictionary = {}
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		war_map[str(w.get("id", ""))] = w

	for br: String in ["armored", "air", "naval"]:
		var accepted: Array = BRANCH_ACCEPTED_TYPES[br] as Array
		var d_req: int = int(BATCHES_REQUIRED[br])
		var flist: Array = (fs["formations"] as Dictionary).get(br, []) as Array
		# Limpa alocações anteriores antes de redistribuir atomicamente
		for i: int in range(flist.size()):
			var f_clr: Dictionary = flist[i] as Dictionary
			f_clr["allocated_batches"] = []
			flist[i] = f_clr

		# 1. Coleta lotes usáveis (units_in_service - in_maintenance) ordenados por qualidade efetiva
		var usable_bps: Array = []
		for bp_v: Variant in blueprints:
			var bp: Dictionary = bp_v as Dictionary
			if not accepted.has(str(bp.get("vehicle_type", ""))) or bool(bp.get("archived", false)):
				continue
			var bpid: String = str(bp.get("id", ""))
			var in_svc: int = maxi(0, int(bp.get("units_in_service", 0)))
			var in_m: int = maxi(0, int(maint_map.get(bpid, 0)))
			var usable: int = maxi(0, in_svc - in_m)
			if usable <= 0:
				continue
			var stats: Dictionary = bp.get("stats", {}) as Dictionary
			var sc: float = float(stats.get("combat_score", float(bp.get("combat_power", 50.0))))
			var dep: float = _era_deprecation_factor(int(bp.get("era_designed", current_era)), current_era)
			usable_bps.append({
				"id": bpid,
				"remaining": usable,
				"eff_q": sc * dep,
				"fail_risk": int(stats.get("failure_risk", 0))
			})
		usable_bps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if absf(float(a["eff_q"]) - float(b["eff_q"])) > 0.001:
				return float(a["eff_q"]) > float(b["eff_q"])
			if int(a["fail_risk"]) != int(b["fail_risk"]):
				return int(a["fail_risk"]) < int(b["fail_risk"])
			return str(a["id"]) < str(b["id"])
		)

		# 2. Ordena formações elegíveis por prioridade operacional (5 níveis determinísticos)
		var f_order: Array = []
		var nom_b: float = float(NOMINAL_TROOPS[br])
		for idx: int in range(flist.size()):
			var fd: Dictionary = flist[idx] as Dictionary
			var atype: String = str(fd.get("assignment_type", "reserve"))
			if atype == "retraining":
				continue
			var rho: float = float(int(fd.get("operational_troops", 0))) / nom_b
			var atgt: String = str(fd.get("assignment_target", ""))
			var tier: int = 4
			var urgency: float = 0.0
			if rho < MIN_COMBAT_STAFF_RATIO:
				tier = 5
			elif atype == "front" or atype == "front_support" or atype == "amphibious_escort":
				tier = 1
				if war_map.has(atgt):
					var wd: Dictionary = war_map[atgt] as Dictionary
					var home_def: float = 1000.0 if (not country_id.is_empty() and str(wd.get("target_territory_id", "")) == country_id) else 0.0
					urgency = home_def + absf(float(wd.get("progress", 0.0)))
			elif atype == "garrison":
				var threat: float = 0.0
				if territories.has(atgt):
					var td: Dictionary = territories[atgt] as Dictionary
					threat += float(td.get("unrest", 0.0))
				if not country_id.is_empty():
					for tk_v: Variant in bilateral_tension.keys():
						var tk: String = str(tk_v)
						if tk.find(country_id) != -1 and float(bilateral_tension[tk]) >= 60.0:
							threat += float(bilateral_tension[tk])
				if threat > 0.0:
					tier = 2
					urgency = threat
				else:
					tier = 3
			elif atype == "home_patrol" or atype == "coastal_patrol":
				tier = 3
			else:
				tier = 4
			f_order.append({"idx": idx, "tier": tier, "urgency": urgency, "rho": rho, "id": str(fd.get("id", ""))})

		f_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["tier"]) != int(b["tier"]):
				return int(a["tier"]) < int(b["tier"])
			if absf(float(a["urgency"]) - float(b["urgency"])) > 0.01:
				return float(a["urgency"]) > float(b["urgency"])
			if absf(float(a["rho"]) - float(b["rho"])) > 0.001:
				return float(a["rho"]) > float(b["rho"])
			return str(a["id"]) < str(b["id"])
		)

		# 3. Alocação exclusiva gulosa (zero duplicação de lotes)
		var bp_cursor: int = 0
		for fo_v: Variant in f_order:
			var fo: Dictionary = fo_v as Dictionary
			var f_idx: int = int(fo["idx"])
			var fd: Dictionary = flist[f_idx] as Dictionary
			var need: int = d_req
			var allocs: Array = []
			while need > 0 and bp_cursor < usable_bps.size():
				var cur_bp: Dictionary = usable_bps[bp_cursor] as Dictionary
				var rem_u: int = int(cur_bp["remaining"])
				if rem_u <= 0:
					bp_cursor += 1
					continue
				var take: int = mini(need, rem_u)
				cur_bp["remaining"] = rem_u - take
				usable_bps[bp_cursor] = cur_bp
				allocs.append({"blueprint_id": str(cur_bp["id"]), "qty": take, "eff_score": float(cur_bp["eff_q"])})
				need -= take
				if int(cur_bp["remaining"]) <= 0:
					bp_cursor += 1
			fd["allocated_batches"] = allocs
			flist[f_idx] = fd
		(fs["formations"] as Dictionary)[br] = flist
	nation["force_structure"] = fs


## Alocação exclusiva para nações IA a partir de ai_equipment_pool (mesma prioridade!)
static func rebalance_ai_equipment_allocations(
	nation: Dictionary,
	territories: Dictionary = {},
	active_wars: Array = []
) -> void:
	if not nation.has("force_structure"):
		return
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var ai_pool: Dictionary = fs.get("ai_equipment_pool", {}) as Dictionary
	for br: String in ["armored", "air", "naval"]:
		var vtype: String = str(BRANCH_TO_VEHICLE_TYPE[br])
		var d_req: int = int(BATCHES_REQUIRED[br])
		var pool_b: Dictionary = ai_pool.get(vtype, {}) as Dictionary
		var rem_batches: int = maxi(0, int(pool_b.get("operational", 0)))
		var avg_sc: float = float(pool_b.get("avg_score", 50.0))
		var flist: Array = (fs["formations"] as Dictionary).get(br, []) as Array
		var f_order: Array = []
		var nom_b: float = float(NOMINAL_TROOPS[br])
		for idx: int in range(flist.size()):
			var fd: Dictionary = flist[idx] as Dictionary
			fd["allocated_batches"] = []
			flist[idx] = fd
			var atype: String = str(fd.get("assignment_type", "reserve"))
			if atype == "retraining":
				continue
			var rho: float = float(int(fd.get("operational_troops", 0))) / nom_b
			var tier: int = 5 if rho < MIN_COMBAT_STAFF_RATIO else (1 if (atype == "front" or atype == "front_support" or atype == "amphibious_escort") else (2 if atype == "garrison" else (3 if (atype == "home_patrol" or atype == "coastal_patrol") else 4)))
			f_order.append({"idx": idx, "tier": tier, "rho": rho, "id": str(fd.get("id", ""))})
		f_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["tier"]) != int(b["tier"]):
				return int(a["tier"]) < int(b["tier"])
			if absf(float(a["rho"]) - float(b["rho"])) > 0.001:
				return float(a["rho"]) > float(b["rho"])
			return str(a["id"]) < str(b["id"])
		)
		for fo_v: Variant in f_order:
			if rem_batches <= 0:
				break
			var f_idx: int = int((fo_v as Dictionary)["idx"])
			var fd: Dictionary = flist[f_idx] as Dictionary
			var take: int = mini(d_req, rem_batches)
			rem_batches -= take
			fd["allocated_batches"] = [{"blueprint_id": "__ai_pool__", "qty": take, "eff_score": avg_sc}]
			flist[f_idx] = fd
		(fs["formations"] as Dictionary)[br] = flist
	nation["force_structure"] = fs


## Paridade Econômico-Material da IA: fila discreta pay-as-you-step (Seção 6.2 v1.7.2)
static func process_ai_equipment_turn(nation: Dictionary, has_defensive_war: bool = false) -> Dictionary:
	if not nation.has("force_structure"):
		return {"completed": [], "cancelled": [], "paid_treasury": 0.0, "paid_ore": 0.0}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var ai_pool: Dictionary = (fs.get("ai_equipment_pool", {}) as Dictionary).duplicate(true)
	var orders: Array = (fs.get("ai_production_orders", []) as Array).duplicate(true)
	var is_coastal: bool = bool(nation.get("is_coastal", true))
	var ind: float = float(nation.get("industry", 50.0))
	var res: float = float(nation.get("research", 50.0))
	var stk: Dictionary = (nation.get("stockpile", {}) as Dictionary).duplicate(true)
	var tr: float = float(nation.get("treasury", 0.0))
	var ore: float = float(stk.get("ore", 0.0))

	# 1. Libera lotes que estavam em manutenção no turno anterior
	for vt_m: String in ["tank", "aircraft", "ship"]:
		var pb_m: Dictionary = (ai_pool.get(vt_m, {"operational": 0, "in_maintenance": 0, "avg_score": 50.0}) as Dictionary).duplicate(true)
		var in_m: int = maxi(0, int(pb_m.get("in_maintenance", 0)))
		if in_m > 0:
			pb_m["operational"] = int(pb_m.get("operational", 0)) + in_m
			pb_m["in_maintenance"] = 0
		if vt_m == "ship" and not is_coastal:
			pb_m["operational"] = 0
			pb_m["in_maintenance"] = 0
		ai_pool[vt_m] = pb_m

	# 2. Avança ordens existentes em regime pay-as-you-step (ZERO progresso sem pagamento!)
	var completed: Array[String] = []
	var cancelled: Array[String] = []
	var rem_orders: Array = []
	var paid_tr: float = 0.0
	var paid_ore: float = 0.0

	for ord_v: Variant in orders:
		var ord: Dictionary = (ord_v as Dictionary).duplicate(true)
		var vt: String = str(ord.get("vehicle_type", "tank"))
		var cpt: float = float(ord.get("cost_per_turn", 11.0))
		var opt: float = float(ord.get("ore_per_turn", 4.0))
		var steps: int = int(ord.get("steps_done", 0))
		var total_t: int = maxi(1, int(ord.get("total_turns", 2)))
		var paused_t: int = int(ord.get("paused_turns", 0))

		if (vt == "ship" and not is_coastal) or bool(nation.get("is_eliminated", false)):
			var ref_tr0: float = roundf(float(steps) * cpt * 0.60 * 10.0) / 10.0
			var ref_or0: float = roundf(float(steps) * opt * 0.60 * 10.0) / 10.0
			tr = roundf((tr + ref_tr0) * 10.0) / 10.0
			ore = roundf((ore + ref_or0) * 10.0) / 10.0
			cancelled.append(vt)
			continue

		if tr >= cpt and ore >= opt:
			tr = roundf((tr - cpt) * 10.0) / 10.0
			ore = roundf((ore - opt) * 10.0) / 10.0
			paid_tr += cpt
			paid_ore += opt
			steps += 1
			ord["steps_done"] = steps
			ord["paused"] = false
			ord["paused_turns"] = 0
			if steps >= total_t:
				var pb: Dictionary = (ai_pool.get(vt, {"operational": 0, "in_maintenance": 0, "avg_score": 50.0}) as Dictionary).duplicate(true)
				var old_n: int = maxi(0, int(pb.get("operational", 0)))
				var old_sc: float = float(pb.get("avg_score", 50.0))
				var new_sc: float = clampf(38.0 + 0.42 * res, 40.0, 84.0)
				pb["operational"] = old_n + 1
				pb["avg_score"] = roundf(((old_sc * float(old_n) + new_sc) / float(old_n + 1)) * 10.0) / 10.0
				ai_pool[vt] = pb
				completed.append(vt)
			else:
				rem_orders.append(ord)
		else:
			paused_t += 1
			if paused_t > 3:
				# Cancelamento por insolvência prolongada com reembolso de 60% do efetivamente pago
				var ref_tr: float = roundf(float(steps) * cpt * 0.60 * 10.0) / 10.0
				var ref_or: float = roundf(float(steps) * opt * 0.60 * 10.0) / 10.0
				tr = roundf((tr + ref_tr) * 10.0) / 10.0
				ore = roundf((ore + ref_or) * 10.0) / 10.0
				cancelled.append(vt)
			else:
				ord["paused"] = true
				ord["paused_turns"] = paused_t
				rem_orders.append(ord)

	# 3. Abre novas ordens se houver déficit de cobertura (< 100%) e reserva fiscal segura
	var max_lines: int = 3 if ind >= 85.0 else (2 if ind >= 65.0 else 1)
	var min_res_tr: float = 30.0 if has_defensive_war else 40.0
	var branch_checks: Array = [
		{"br": "armored", "vt": "tank", "need": int(fs.get("armored_divisions", 0)) * int(BATCHES_REQUIRED["armored"])},
		{"br": "air", "vt": "aircraft", "need": int(fs.get("air_wings", 0)) * int(BATCHES_REQUIRED["air"])},
		{"br": "naval", "vt": "ship", "need": 0 if not is_coastal else int(fs.get("naval_squadrons", 0)) * int(BATCHES_REQUIRED["naval"])}
	]
	for bc_v: Variant in branch_checks:
		if rem_orders.size() >= max_lines:
			break
		var bc: Dictionary = bc_v as Dictionary
		var vt_c: String = str(bc["vt"])
		var req_b: int = int(bc["need"])
		if req_b <= 0:
			continue
		var cur_op: int = int((ai_pool.get(vt_c, {}) as Dictionary).get("operational", 0))
		var queued_b: int = 0
		for ro_v: Variant in rem_orders:
			if str((ro_v as Dictionary).get("vehicle_type", "")) == vt_c:
				queued_b += 1
		if cur_op + queued_b >= req_b:
			continue
		var t_prod: int = (3 if ind >= 60.0 else 4) if vt_c == "ship" else (2 if ind >= 55.0 else 3)
		var cpt_n: float = roundf((float(AI_BATCH_COST_TREASURY[vt_c]) / float(t_prod)) * 10.0) / 10.0
		var opt_n: float = roundf((float(AI_BATCH_COST_ORE[vt_c]) / float(t_prod)) * 10.0) / 10.0
		if tr >= min_res_tr + cpt_n and ore >= 6.0 + opt_n:
			rem_orders.append({
				"vehicle_type": vt_c,
				"total_turns": t_prod,
				"steps_done": 0,
				"cost_per_turn": cpt_n,
				"ore_per_turn": opt_n,
				"paused": false,
				"paused_turns": 0
			})

	nation["treasury"] = tr
	stk["ore"] = ore
	nation["stockpile"] = stk
	fs["ai_equipment_pool"] = ai_pool
	fs["ai_production_orders"] = rem_orders
	nation["force_structure"] = fs
	rebalance_ai_equipment_allocations(nation)
	return {"completed": completed, "cancelled": cancelled, "paid_treasury": paid_tr, "paid_ore": paid_ore}


## Soma poder de combate exclusivamente sobre formações atribuídas a uma frente/guerra ou território (sem mascarar por média!)
static func compute_assigned_combat_power(
	nation: Dictionary,
	assignment_type: String,
	assignment_target: String,
	blueprints: Array = [],
	current_era: int = 3,
	is_ai: bool = false
) -> Dictionary:
	if not nation.has("force_structure"):
		return {"total_power": 0.0, "formations_count": 0, "effective_count": 0, "avg_coverage": 0.0}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var bp_by_id: Dictionary = {}
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		bp_by_id[str(bp.get("id", ""))] = bp
	var ai_pool: Dictionary = fs.get("ai_equipment_pool", {}) as Dictionary

	var total_p: float = 0.0
	var cnt: int = 0
	var eff_cnt: int = 0
	var cov_sum: float = 0.0
	var cov_n: int = 0

	for br: String in BRANCHES:
		var vtype: String = str(BRANCH_TO_VEHICLE_TYPE.get(br, ""))
		var ai_br: Dictionary = (ai_pool.get(vtype, {}) as Dictionary) if (is_ai and not vtype.is_empty()) else {}
		for f_v: Variant in ((fs["formations"] as Dictionary).get(br, []) as Array):
			var fd: Dictionary = f_v as Dictionary
			var matches_type: bool = str(fd.get("assignment_type", "")) == assignment_type
			if assignment_type == "front" and (str(fd.get("assignment_type", "")) == "front_support" or str(fd.get("assignment_type", "")) == "amphibious_escort"):
				matches_type = true
			if not matches_type:
				continue
			if not assignment_target.is_empty() and str(fd.get("assignment_target", "")) != assignment_target:
				continue
			var res: Dictionary = compute_formation_combat_power(fd, bp_by_id, current_era, ai_br)
			total_p += float(res["power"])
			cnt += 1
			if bool(res["combat_effective"]):
				eff_cnt += 1
			if int(res["required_count"]) > 0:
				cov_sum += float(res["r_equip"])
				cov_n += 1

	return {
		"total_power": roundf(total_p * 100.0) / 100.0,
		"formations_count": cnt,
		"effective_count": eff_cnt,
		"avg_coverage": (cov_sum / float(cov_n)) if cov_n > 0 else 1.0
	}


## Única porta para somar ou tirar divisões terrestres fora da fila de treino: mantém total e formações iguais.
static func change_land_divisions(nation: Dictionary, delta: int, minimum: int = 0) -> int:
	var cur: int = int(nation.get("divisions", 0))
	var target: int = maxi(minimum, cur + delta)
	if nation.has("force_structure"):
		sync_land_divisions_delta(nation, target - cur)
	else:
		nation["divisions"] = target
	return int(nation.get("divisions", 0))


## Corrige saves antigos em que o total de divisões ficou diferente das formações (divisões pagas e perdidas).
static func reconcile_land_divisions(nation: Dictionary) -> void:
	if not nation.has("force_structure"):
		return
	var forms: Dictionary = (nation["force_structure"] as Dictionary).get("formations", {}) as Dictionary
	var have: int = (forms.get("infantry", []) as Array).size() + (forms.get("armored", []) as Array).size()
	sync_land_divisions_delta(nation, int(nation.get("divisions", have)) - have)


## Poder de todas as formações, separado por ramo.
static func compute_branch_power(nation: Dictionary, blueprints: Array, current_era: int, is_ai: bool) -> Dictionary:
	var out: Dictionary = {"infantry": 0.0, "armored": 0.0, "air": 0.0, "naval": 0.0}
	if not nation.has("force_structure"):
		return out
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var bp_by_id: Dictionary = {}
	for bp_v: Variant in blueprints:
		bp_by_id[str((bp_v as Dictionary).get("id", ""))] = bp_v
	var ai_pool: Dictionary = (fs.get("ai_equipment_pool", {}) as Dictionary) if is_ai else {}
	for br: String in BRANCHES:
		var ai_br: Dictionary = ai_pool.get(str(BRANCH_TO_VEHICLE_TYPE.get(br, "")), {}) as Dictionary
		for f_v: Variant in ((fs["formations"] as Dictionary).get(br, []) as Array):
			out[br] = float(out[br]) + float(compute_formation_combat_power(f_v as Dictionary, bp_by_id, current_era, ai_br)["power"])
	return out


## Manda alas aéreas e esquadras apoiarem as guerras do país (atacando ou defendendo), em rodízio.
## Esquadra só apoia alvo com litoral. Sem guerra, voltam para a patrulha.
static func assign_air_naval_support(nation: Dictionary, country_id: String, active_wars: Array, nations: Dictionary) -> void:
	if not nation.has("force_structure"):
		return
	var air_wars: Array[String] = []
	var sea_wars: Array[String] = []
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active":
			continue
		if str(w.get("attacker_id", "")) != country_id and str(w.get("defender_id", "")) != country_id:
			continue
		air_wars.append(str(w.get("id", "")))
		if bool((nations.get(str(w.get("target_territory_id", "")), {}) as Dictionary).get("is_coastal", true)):
			sea_wars.append(str(w.get("id", "")))
	var forms: Dictionary = (nation["force_structure"] as Dictionary)["formations"] as Dictionary
	for br: String in ["air", "naval"]:
		var wars: Array[String] = air_wars if br == "air" else sea_wars
		var idx: int = 0
		for f_v: Variant in (forms.get(br, []) as Array):
			var fd: Dictionary = f_v as Dictionary
			if wars.is_empty():
				fd["assignment_type"] = "home_patrol" if br == "air" else "coastal_patrol"
				fd["assignment_target"] = country_id
			else:
				fd["assignment_type"] = "front_support"
				fd["assignment_target"] = wars[idx % wars.size()]
				idx += 1


## Baixas de guerra: `rate` é a fração da tropa engajada que sai de combate. Ar e mar perdem metade.
static func apply_war_losses(nation: Dictionary, assignment_target: String, rate: float, engaged_share: float = 1.0) -> int:
	if rate <= 0.0 or not nation.has("force_structure"):
		return 0
	var applied: int = 0
	for br: String in BRANCHES:
		var troops: int = 0
		for f_v: Variant in (((nation["force_structure"] as Dictionary)["formations"] as Dictionary).get(br, []) as Array):
			var fd: Dictionary = f_v as Dictionary
			if assignment_target.is_empty() or str(fd.get("assignment_target", "")) == assignment_target:
				troops += int(fd.get("operational_troops", 0))
		var br_rate: float = rate if LAND_BRANCHES.has(br) else rate * 0.5
		var loss: int = roundi(float(troops) * clampf(engaged_share, 0.0, 1.0) * br_rate)
		applied += int(apply_combat_casualties(nation, br, assignment_target, loss)["applied"])
	return applied


## Sincroniza adições/remoções diretas legadas de divisões (ex.: recrutamento instantâneo de testes antigos)
static func sync_land_divisions_delta(nation: Dictionary, delta: int) -> void:
	if delta == 0 or not nation.has("force_structure"):
		return
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var inf_list: Array = (fs["formations"] as Dictionary).get("infantry", []) as Array
	var next_seq: int = int(fs.get("next_formation_seq", 100))
	if delta > 0:
		for _i: int in range(delta):
			inf_list.append(_make_formation(next_seq, "infantry", "reserve", ""))
			next_seq += 1
	else:
		var rem: int = -delta
		for i: int in range(inf_list.size() - 1, -1, -1):
			if rem <= 0:
				break
			if str((inf_list[i] as Dictionary).get("assignment_type", "")) == "reserve":
				inf_list.remove_at(i)
				rem -= 1
	(fs["formations"] as Dictionary)["infantry"] = inf_list
	fs["next_formation_seq"] = next_seq
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, bool(nation.get("is_coastal", true)))


## Sincroniza atribuições de guarnições/frentes terrestres a partir das projeções do Modo Livre
static func sync_land_assignments_from_free_mode(nation: Dictionary, country_id: String, territories: Dictionary, active_wars: Array) -> void:
	if not nation.has("force_structure"):
		return
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var forms: Dictionary = fs["formations"] as Dictionary
	var all_land: Array = []
	for br: String in ["armored", "infantry"]:
		var fl: Array = forms.get(br, []) as Array
		for i: int in range(fl.size()):
			var fd: Dictionary = fl[i] as Dictionary
			if str(fd.get("assignment_type", "")) != "retraining":
				fd["assignment_type"] = "reserve"
				fd["assignment_target"] = ""
				fl[i] = fd
				all_land.append({"branch": br, "idx": i})
		forms[br] = fl

	var cursor: int = 0
	for w_v: Variant in active_wars:
		var w: Dictionary = w_v as Dictionary
		if str(w.get("status", "")) != "active" or str(w.get("attacker_id", "")) != country_id:
			continue
		var need_w: int = maxi(0, int(w.get("attacker_divisions", 0)))
		var wid: String = str(w.get("id", ""))
		for _k: int in range(need_w):
			if cursor >= all_land.size():
				break
			var ref_l: Dictionary = all_land[cursor] as Dictionary
			cursor += 1
			var flw: Array = forms[str(ref_l["branch"])] as Array
			var fdw: Dictionary = flw[int(ref_l["idx"])] as Dictionary
			fdw["assignment_type"] = "front"
			fdw["assignment_target"] = wid
			flw[int(ref_l["idx"])] = fdw
			forms[str(ref_l["branch"])] = flw

	var tids: Array[String] = []
	for tid_v: Variant in territories.keys():
		var tid: String = str(tid_v)
		if str((territories[tid] as Dictionary).get("owner_id", "")) == country_id:
			tids.append(tid)
	tids.sort()
	for tid_s: String in tids:
		var need_g: int = maxi(0, int((territories[tid_s] as Dictionary).get("garrison_divisions", 0)))
		for _kg: int in range(need_g):
			if cursor >= all_land.size():
				break
			var ref_g: Dictionary = all_land[cursor] as Dictionary
			cursor += 1
			var flg: Array = forms[str(ref_g["branch"])] as Array
			var fdg: Dictionary = flg[int(ref_g["idx"])] as Dictionary
			fdg["assignment_type"] = "garrison"
			fdg["assignment_target"] = tid_s
			flg[int(ref_g["idx"])] = fdg
			forms[str(ref_g["branch"])] = flg

	fs["formations"] = forms
	nation["force_structure"] = fs
	_recompute_derived_fields(nation, bool(nation.get("is_coastal", true)))


static func get_summary_for_ui(nation: Dictionary, blueprints: Array = [], current_era: int = 3) -> Dictionary:
	if not nation.has("force_structure"):
		return {}
	var fs: Dictionary = nation["force_structure"] as Dictionary
	var p: Dictionary = fs.get("personnel", {}) as Dictionary
	var forms: Dictionary = fs.get("formations", {}) as Dictionary
	var bp_by_id: Dictionary = {}
	for bp_v: Variant in blueprints:
		var bp: Dictionary = bp_v as Dictionary
		bp_by_id[str(bp.get("id", ""))] = bp

	var branches_summary: Dictionary = {}
	for br: String in BRANCHES:
		var fl: Array = forms.get(br, []) as Array
		var count_b: int = fl.size()
		var nom_b: int = count_b * int(NOMINAL_TROOPS[br])
		var op_b: int = 0
		var cov_sum: float = 0.0
		var power_sum: float = 0.0
		var reserve_cnt: int = 0
		for f_v: Variant in fl:
			var fd: Dictionary = f_v as Dictionary
			op_b += int(fd.get("operational_troops", 0))
			if str(fd.get("assignment_type", "")) == "reserve":
				reserve_cnt += 1
			var cp: Dictionary = compute_formation_combat_power(fd, bp_by_id, current_era)
			cov_sum += float(cp["r_equip"])
			power_sum += float(cp["power"])
		branches_summary[br] = {
			"count": count_b,
			"reserve_count": reserve_cnt,
			"nominal_troops": nom_b,
			"operational_troops": op_b,
			"staff_ratio": float(op_b) / float(maxi(1, nom_b)),
			"avg_coverage": (cov_sum / float(maxi(1, count_b))) if int(BATCHES_REQUIRED[br]) > 0 else 1.0,
			"total_power": roundf(power_sum * 10.0) / 10.0
		}

	return {
		"personnel": p.duplicate(true),
		"branches": branches_summary,
		"training_queue": (fs.get("training_queue", []) as Array).duplicate(true),
		"total_formations": int(fs.get("total_formations_all_branches", 0))
	}
