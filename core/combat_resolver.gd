class_name CombatResolver
extends RefCounted

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")

const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const IntelligenceSystemScript = preload("res://core/intelligence_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")

## Fração da tropa enviada que sai de combate por trimestre, numa luta equilibrada.
const FRONT_LOSS_RATE: float = 0.06
const EQUIPPED_ARMOR_BONUS: float = 0.35
const FULL_WING_SUPPORT: float = 8.0


static func resolve_fronts(
	state: RefCounted,
	multipliers: Dictionary,
	supply_factor: float,
	rng: RefCounted,
	step_scale: float = 1.0,
	weekly_mode: bool = false
) -> Array:
	var reports: Array = []
	var active_count: int = state.get_active_fronts_count()
	if active_count <= 0:
		return reports

	var defense_mult: float = float(multipliers.get("defense", 1.0))
	var armored_bonus: float = float(multipliers.get("armored_doctrine_bonus", 0.0))

	# Combine Tanks, Aircraft (air superiority), and Ships (naval fire support) with Era deprecation
	var total_arsenal_power: float = 0.0
	var breakdown_notes: Array[String] = []
	var deprecation_notes: Array[String] = []
	var active_unit_names: Array[String] = []

	for bp_var: Variant in state.blueprints:
		var bp: Dictionary = bp_var as Dictionary
		var units: int = int(bp.get("units_in_service", 0))
		if units <= 0:
			continue
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		var score: float = float(stats.get("combat_score", 35.0))
		var fail_risk: int = int(stats.get("failure_risk", 0))
		var vtype: String = str(bp.get("vehicle_type", "tank"))
		var era_designed: int = int(bp.get("era_designed", 1))
		var bp_name: String = str(bp.get("name", "Unidade"))
		active_unit_names.append(bp_name)

		var reliability_factor: float = 1.0
		if fail_risk > 0 and rng.chance(float(fail_risk) / 100.0):
			reliability_factor = 0.60
			breakdown_notes.append("Pane mecânica/técnica no modelo '%s' (-40%% eficiência neste trimestre; risco %d%%)." % [bp_name, fail_risk])

		var deprecation_factor: float = state.get_era_deprecation_factor(era_designed)
		if deprecation_factor < 1.0:
			deprecation_notes.append("Obsolescência: '%s' (Era %d) operando a %.0f%% na Era %d." % [bp_name, era_designed, deprecation_factor * 100.0, state.era])

		var doctrine_mult: float = (1.0 + armored_bonus) if vtype == "tank" else (1.08 if vtype == "aircraft" else (1.07 if vtype == "helicopter" else 1.05))
		total_arsenal_power += float(units) * (score / 3.2) * doctrine_mult * reliability_factor * deprecation_factor

	var mp_bonuses: Dictionary = MegaprojectSystemScript.compute_permanent_bonuses(state, null)
	var diff_params: Dictionary = DifficultyConfigScript.get_effective_params(state.difficulty_mode, int(state.mastery_level))
	var counterattack_enabled: bool = bool(diff_params.get("counterattack_enabled", true))
	var mastery_enemy_mult: float = float(diff_params.get("enemy_front_power_mult", 1.0))
	var coal_dict: Dictionary = state.anti_hegemony_coalition as Dictionary
	var coal_active: bool = bool(coal_dict.get("active", false))
	var coal_members: Array = coal_dict.get("members", []) as Array

	var oob: Dictionary = _compute_formation_effects(state)
	var land_quality: float = float(oob["land_quality"])
	var support_per_front: float = float(oob["air_naval_support"]) / float(active_count)
	var intel_factor: float = IntelligenceSystemScript.firepower_factor(IntelligenceSystemScript.get_level(state))
	var arsenal_power_per_front: float = total_arsenal_power / float(active_count)
	var allied_def_info: Dictionary = DiplomacySystemScript.compute_allied_defense_support(state)
	var allied_def_bonus_total: float = float(allied_def_info.get("defense_power_bonus", 0.0))
	var cyber_factor: float = 1.0
	if state.era >= 3 and state.cyber_defense_level < 40.0:
		cyber_factor = 0.90

	for i: int in range(state.fronts.size()):
		var front: Dictionary = (state.fronts[i] as Dictionary).duplicate(true)
		if str(front.get("status", "")) != "active":
			continue

		var is_defensive_front: bool = not bool(front.get("is_player_invasion", false))
		var allied_front_power: float = (allied_def_bonus_total / float(active_count)) if is_defensive_front else 0.0

		var assigned_divs: int = int(front.get("player_divisions_assigned", 0))
		var infantry_power: float = float(assigned_divs) * 14.0 * land_quality
		var offensive_active: bool = bool(front.get("offensive_launched", false))
		var offensive_mult: float = 1.15 if (offensive_active and bool(front.get("offensive_fueled", true))) else (1.05 if offensive_active else 1.0)
		var def_dome_mult: float = (1.0 + float(mp_bonuses.get("defensive_front_bonus", 0.0))) if is_defensive_front else 1.0
		var sat_mult: float = 1.0 + float(mp_bonuses.get("air_naval_combat_bonus", 0.0))
		var raw_player_power: float = (infantry_power + (arsenal_power_per_front + support_per_front) * sat_mult + allied_front_power) * offensive_mult * def_dome_mult
		var effective_player_power: float = raw_player_power * defense_mult * supply_factor * cyber_factor * intel_factor
		var enemy_strength: float = roundf(float(front.get("enemy_strength", 65.0)) * mastery_enemy_mult * 10.0) / 10.0
		var opp_id_f: String = str(front.get("opponent_country_id", ""))
		var counterattack_triggered: bool = false
		var coalition_boosted: bool = false
		if counterattack_enabled and assigned_divs == 0:
			enemy_strength = roundf(enemy_strength * 1.22 * 10.0) / 10.0
			counterattack_triggered = true
		if coal_active and coal_members.has(opp_id_f):
			enemy_strength = roundf(enemy_strength * 1.25 * 10.0) / 10.0
			coalition_boosted = true

		var power_sum: float = maxf(15.0, effective_player_power + enemy_strength)
		var delta_cap: float = 24.0 * clampf(step_scale, 0.15, 1.0)
		var delta_progress: float = clampf(((effective_player_power - enemy_strength) / power_sum) * 46.0 * step_scale, -delta_cap, delta_cap)
		var new_progress: float = clampf(float(front.get("progress", 0.0)) + delta_progress, -100.0, 100.0)
		front["progress"] = roundf(new_progress * 10.0) / 10.0
		if not weekly_mode:
			front["offensive_launched"] = false

		var total_divs: int = maxi(1, int(state.nation.get("divisions", 1)))
		var losses: int = MilitaryOobSystemScript.apply_war_losses(
			state.nation, "", FRONT_LOSS_RATE * step_scale * 2.0 * enemy_strength / power_sum,
			float(assigned_divs) / float(total_divs)
		)

		var tank_advantage_pct: int = 0
		if infantry_power > 0.0 and arsenal_power_per_front > 0.0:
			tank_advantage_pct = roundi((arsenal_power_per_front / infantry_power) * 100.0)
		elif arsenal_power_per_front > 0.0:
			tank_advantage_pct = 100

		var status_text: String = "Em curso"
		if new_progress >= 100.0:
			front["status"] = "won"
			front["player_divisions_assigned"] = 0
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + 8.0, 0.0, 100.0)
			state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + 30.0) * 10.0) / 10.0
			if bool(front.get("is_player_invasion", false)):
				var opp_cid: String = str(front.get("opponent_country_id", ""))
				var plunder: Dictionary = front.get("plunder_resources", {}) as Dictionary
				var stock_w: Dictionary = state.nation.get("stockpile", {}) as Dictionary
				stock_w["ore"] = roundf((float(stock_w.get("ore", 0.0)) + float(plunder.get("ore", 8.0)) * 0.8) * 10.0) / 10.0
				stock_w["oil"] = roundf((float(stock_w.get("oil", 0.0)) + float(plunder.get("oil", 6.0)) * 0.8) * 10.0) / 10.0
				stock_w["food"] = roundf((float(stock_w.get("food", 0.0)) + float(plunder.get("food", 8.0)) * 0.8) * 10.0) / 10.0
				state.nation["stockpile"] = stock_w
				if not opp_cid.is_empty():
					state.conquered_tributes[opp_cid] = {
						"doctrine": "cooperative",
						"requires_garrison": false,
						"base_plunder": plunder.duplicate(true),
						"ore": roundf(float(plunder.get("ore", 0.0)) * 0.30 * 10.0) / 10.0,
						"oil": roundf(float(plunder.get("oil", 0.0)) * 0.30 * 10.0) / 10.0,
						"food": roundf(float(plunder.get("food", 0.0)) * 0.30 * 10.0) / 10.0,
						"treasury": 5.0
					}
					state.pending_occupation_choice = {
						"country_id": opp_cid,
						"front_name": str(front.get("name", "")),
						"plunder": plunder.duplicate(true)
					}
			status_text = "Vitória decisiva na frente!"
		elif new_progress <= -100.0:
			front["status"] = "lost"
			front["player_divisions_assigned"] = 0
			if not bool(front.get("is_player_invasion", false)):
				state.defensive_fronts_lost_in_era += 1
			state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) - 10.0, 0.0, 100.0)
			status_text = "Frente rompida pelo adversário."

		state.fronts[i] = front

		var summary_parts: Array[String] = []
		summary_parts.append("%s: avanço %s (progresso %s%%)." % [str(front.get("name", "Frente")), CurrencyFormatterScript.dec(delta_progress, true), CurrencyFormatterScript.dec(new_progress)])
		if arsenal_power_per_front > 0.0:
			summary_parts.append("Arsenal próprio (%s) gerou +%d%% de superioridade de combate." % [", ".join(PackedStringArray(active_unit_names)), tank_advantage_pct])
		if allied_front_power > 0.0:
			summary_parts.append("Defesa mútua aliada somou +%.0f de poder na linha de frente." % allied_front_power)
		if supply_factor < 1.0:
			summary_parts.append("Suprimentos críticos reduziram a eficiência em -35%.")
		if cyber_factor < 1.0:
			summary_parts.append("Interferência cibernética reduziu o comando tático em -10%.")
		if counterattack_triggered:
			summary_parts.append("CONTRA-OFENSIVA DA IA: linha desguarnecida (0 divisões) sofreu assalto tático (+22% força inimiga)!")
		if coalition_boosted:
			summary_parts.append("Aliança Defensiva da Coalizão Anti-Hegemônica reforçou o adversário em +25%.")
		for note: String in breakdown_notes:
			summary_parts.append(note)
		for dep_note: String in deprecation_notes:
			summary_parts.append(dep_note)

		reports.append({
			"front_id": str(front.get("id", "")),
			"front_name": str(front.get("name", "")),
			"assigned_divisions": assigned_divs,
			"player_power": roundf(effective_player_power * 10.0) / 10.0,
			"enemy_strength": enemy_strength,
			"tank_power_bonus": roundf(arsenal_power_per_front * defense_mult * supply_factor * 10.0) / 10.0,
			"tank_advantage_pct": tank_advantage_pct,
			"losses": losses,
			"delta_progress": roundf(delta_progress * 10.0) / 10.0,
			"progress": float(front["progress"]),
			"status": str(front["status"]),
			"status_text": status_text,
			"breakdowns": breakdown_notes.duplicate(),
			"deprecations": deprecation_notes.duplicate(),
			"summary": " ".join(PackedStringArray(summary_parts))
		})

	return reports


## Qualidade das divisões (tropa completa, blindados equipados) e apoio das alas e esquadras equipadas.
## País recém-criado, com tropa completa e sem veículos, vale exatamente 1,0 e 0,0.
static func _compute_formation_effects(state: RefCounted) -> Dictionary:
	var out: Dictionary = {"land_quality": 1.0, "air_naval_support": 0.0}
	if not state.nation.has("force_structure"):
		return out
	var bp_by_id: Dictionary = {}
	for bp_v: Variant in state.blueprints:
		bp_by_id[str((bp_v as Dictionary).get("id", ""))] = bp_v
	var forms: Dictionary = (state.nation["force_structure"] as Dictionary).get("formations", {}) as Dictionary
	var land_sum: float = 0.0
	var land_n: int = 0
	for br: String in MilitaryOobSystemScript.BRANCHES:
		for f_v: Variant in (forms.get(br, []) as Array):
			var p: Dictionary = MilitaryOobSystemScript.compute_formation_combat_power(f_v as Dictionary, bp_by_id, state.era)
			var staff: float = float(p["f_staff"])
			var equip: float = float(p["r_equip"])
			if br == "infantry" or br == "armored":
				land_n += 1
				land_sum += staff * (1.0 + (EQUIPPED_ARMOR_BONUS * equip if br == "armored" else 0.0))
			else:
				out["air_naval_support"] = float(out["air_naval_support"]) + staff * equip * float(p["m_tech"]) * FULL_WING_SUPPORT
	if land_n > 0:
		out["land_quality"] = land_sum / float(land_n)
	return out
