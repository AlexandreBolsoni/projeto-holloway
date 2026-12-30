class_name MegaprojectSystem
extends RefCounted
## Sistema de Megaprojetos Nacionais (8–14 turnos · Efeito Zeigarnik) e Dossiê Exportável de Império:
## - Mantém metas estruturais de médio prazo desalinhadas das transições de fase.
## - Permite pausar/retomar obras sem perder os turnos já investidos.
## - Agrega bônus permanentes para Economia, Logística, Oficina, Combate e Ranking Global.

const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const DifficultyConfigScript = preload("res://core/difficulty_config.gd")


static func get_completion_count(state: RefCounted, mp_id: String) -> int:
	if state == null:
		return 0
	return int((state.completed_megaproject_counts as Dictionary).get(mp_id, 0))


static func is_completed_once(state: RefCounted, mp_id: String) -> bool:
	return get_completion_count(state, mp_id) > 0


static func get_available_projects(state: RefCounted, catalog: RefCounted) -> Array:
	var out: Array = []
	if state == null or catalog == null:
		return out
	var phase_idx: int = int(state.phase_index)
	var is_endgame: bool = bool(state.is_endgame_infinite) or phase_idx >= 6
	var active_id: String = ""
	if typeof(state.active_megaproject) == TYPE_DICTIONARY:
		active_id = str((state.active_megaproject as Dictionary).get("id", ""))

	for mp_var: Variant in catalog.get_megaprojects_for_phase(phase_idx):
		var mp: Dictionary = mp_var as Dictionary
		var mid: String = str(mp.get("id", ""))
		var comp_cnt: int = get_completion_count(state, mid)
		var repeatable: bool = bool(mp.get("repeatable_in_endgame", false)) and is_endgame
		var can_build_again: bool = (comp_cnt == 0) or repeatable
		var saved_prog: int = int((state.paused_megaprojects as Dictionary).get(mid, 0))
		mp["completed_count"] = comp_cnt
		mp["is_active"] = (mid == active_id)
		mp["saved_progress"] = saved_prog
		mp["available_to_start"] = can_build_again and (mid != active_id)
		out.append(mp)
	return out


static func start_megaproject(state: RefCounted, catalog: RefCounted, mp_id: String) -> Dictionary:
	if state == null or catalog == null:
		return {"ok": false, "message": "Estado ou catálogo indisponível."}
	var mp: Dictionary = catalog.get_megaproject(mp_id)
	if mp.is_empty():
		return {"ok": false, "message": "Megaprojeto '%s' não encontrado no catálogo." % mp_id}

	var min_phase: int = int(mp.get("min_phase", 1))
	if int(state.phase_index) < min_phase:
		return {"ok": false, "message": "Este Megaprojeto só libera na Fase %d." % min_phase}

	var comp_cnt: int = get_completion_count(state, mp_id)
	var repeatable: bool = bool(mp.get("repeatable_in_endgame", false)) and (bool(state.is_endgame_infinite) or int(state.phase_index) >= 6)
	if comp_cnt > 0 and not repeatable:
		return {"ok": false, "message": "O Megaprojeto '%s' já foi concluído nesta campanha." % str(mp.get("name", mp_id))}

	if typeof(state.active_megaproject) == TYPE_DICTIONARY:
		var cur_act: Dictionary = state.active_megaproject as Dictionary
		var cur_id: String = str(cur_act.get("id", ""))
		if cur_id == mp_id and not bool(cur_act.get("paused", false)):
			return {"ok": false, "message": "Este Megaprojeto já está em construção ativa."}
		# Save current project's progress cleanly into paused_megaprojects (Zeigarnik preservation!)
		if not cur_id.is_empty():
			state.paused_megaprojects[cur_id] = int(cur_act.get("turns_invested", 0))

	var resumed_turns: int = int(state.paused_megaprojects.get(mp_id, 0))
	var start_fee: float = 0.0 if resumed_turns > 0 else float(mp.get("start_cost_treasury", 15.0))
	var cur_tr: float = float(state.nation.get("treasury", 0.0))
	if start_fee > 0.0 and cur_tr < start_fee:
		return {
			"ok": false,
			"message": "Caixa insuficiente para mobilizar canteiro de obras (requer %s iniciais)." % CurrencyFormatterScript.fmt(start_fee)
		}

	if start_fee > 0.0:
		state.nation["treasury"] = roundf((cur_tr - start_fee) * 10.0) / 10.0
	state.paused_megaprojects.erase(mp_id)

	var mp_cost_mult: float = float(DifficultyConfigScript.get_mastery_modifiers(int(state.mastery_level)).get("project_prod_cost_mult", 1.0))
	var total_t: int = maxi(1, int(mp.get("duration_turns", 10)))
	state.active_megaproject = {
		"id": mp_id,
		"name": str(mp.get("name", mp_id)),
		"turns_invested": clampi(resumed_turns, 0, total_t - 1),
		"duration_turns": total_t,
		"cost_per_turn_treasury": roundf(float(mp.get("cost_per_turn_treasury", 10.0)) * mp_cost_mult * 10.0) / 10.0,
		"cost_per_turn_ore": float(mp.get("cost_per_turn_ore", 2.0)),
		"paused": false,
		"stalled_last_turn": false
	}

	var verb: String = "retomado (%d/%dT)" % [resumed_turns, total_t] if resumed_turns > 0 else "iniciado (0/%dT)" % total_t
	return {
		"ok": true,
		"resumed": resumed_turns > 0,
		"message": "Megaprojeto '%s' %s!" % [str(mp.get("name", mp_id)), verb]
	}


static func toggle_pause_megaproject(state: RefCounted) -> Dictionary:
	if state == null or typeof(state.active_megaproject) != TYPE_DICTIONARY:
		return {"ok": false, "message": "Nenhum Megaprojeto em andamento no momento."}
	var act: Dictionary = (state.active_megaproject as Dictionary).duplicate(true)
	var now_paused: bool = not bool(act.get("paused", false))
	act["paused"] = now_paused
	state.active_megaproject = act
	var status_s: String = "PAUSADO (progresso preservado)" if now_paused else "RETOMADO"
	return {
		"ok": true,
		"paused": now_paused,
		"message": "Megaprojeto '%s' %s." % [str(act.get("name", "Obra")), status_s]
	}


static func get_active_upkeep_preview(state: RefCounted) -> Dictionary:
	if state == null or typeof(state.active_megaproject) != TYPE_DICTIONARY:
		return {"treasury": 0.0, "ore": 0.0}
	var act: Dictionary = state.active_megaproject as Dictionary
	if bool(act.get("paused", false)):
		return {"treasury": 0.0, "ore": 0.0}
	return {
		"treasury": float(act.get("cost_per_turn_treasury", 0.0)),
		"ore": float(act.get("cost_per_turn_ore", 0.0))
	}


static func advance_turn(state: RefCounted, catalog: RefCounted) -> Dictionary:
	if state == null or catalog == null or typeof(state.active_megaproject) != TYPE_DICTIONARY:
		return {"active": false, "completed": false, "stalled": false, "message": ""}

	var act: Dictionary = (state.active_megaproject as Dictionary).duplicate(true)
	var mp_id: String = str(act.get("id", ""))
	var mp_def: Dictionary = catalog.get_megaproject(mp_id)
	if mp_def.is_empty():
		state.active_megaproject = null
		return {"active": false, "completed": false, "stalled": false, "message": ""}

	if bool(act.get("paused", false)):
		act["stalled_last_turn"] = false
		state.active_megaproject = act
		return {
			"active": true,
			"paused": true,
			"completed": false,
			"stalled": false,
			"message": "Megaprojeto '%s' permanece pausado (%d/%dT)." % [
				str(act.get("name", mp_id)),
				int(act.get("turns_invested", 0)),
				int(act.get("duration_turns", 10))
			]
		}

	var cost_tr: float = float(act.get("cost_per_turn_treasury", mp_def.get("cost_per_turn_treasury", 10.0)))
	var cost_ore: float = float(act.get("cost_per_turn_ore", mp_def.get("cost_per_turn_ore", 2.0)))
	var cur_tr: float = float(state.nation.get("treasury", 0.0))
	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	var cur_ore: float = float(stock.get("ore", 0.0))

	# Allow slight deficit down to -$ 40M if national credit holds, but stall if broke or lacking Ore
	if cur_tr - cost_tr < -40.0 or cur_ore < cost_ore:
		act["stalled_last_turn"] = true
		state.active_megaproject = act
		return {
			"active": true,
			"paused": false,
			"completed": false,
			"stalled": true,
			"message": "OBRA ATRASADA: '%s' congelou neste trimestre por falta de Caixa (%s) ou Minério (%.0f)." % [
				str(act.get("name", mp_id)),
				CurrencyFormatterScript.fmt(cost_tr),
				cost_ore
			]
		}

	state.nation["treasury"] = roundf((cur_tr - cost_tr) * 10.0) / 10.0
	stock["ore"] = maxf(0.0, roundf((cur_ore - cost_ore) * 10.0) / 10.0)
	state.nation["stockpile"] = stock

	var invested: int = int(act.get("turns_invested", 0)) + 1
	var total_t: int = maxi(1, int(act.get("duration_turns", mp_def.get("duration_turns", 10))))
	act["turns_invested"] = invested
	act["stalled_last_turn"] = false

	if invested >= total_t:
		_apply_instant_rewards(state, mp_def.get("instant_rewards", {}) as Dictionary)
		var prev_cnt: int = get_completion_count(state, mp_id)
		state.completed_megaproject_counts[mp_id] = prev_cnt + 1
		if not state.completed_megaproject_ids.has(mp_id):
			state.completed_megaproject_ids.append(mp_id)
		state.active_megaproject = null
		var done_msg: String = "MEGAPROJETO CONCLUÍDO: %s (%s)!" % [
			str(mp_def.get("name", mp_id)),
			str(mp_def.get("effects_summary", "Bônus permanentes ativos"))
		]
		return {
			"active": false,
			"completed": true,
			"completed_id": mp_id,
			"stalled": false,
			"message": done_msg
		}

	state.active_megaproject = act
	return {
		"active": true,
		"paused": false,
		"completed": false,
		"stalled": false,
		"turns_invested": invested,
		"duration_turns": total_t,
		"message": "Megaprojeto '%s' avançou para %d/%d turnos." % [str(act.get("name", mp_id)), invested, total_t]
	}


static func _apply_instant_rewards(state: RefCounted, rewards: Dictionary) -> void:
	for pillar: String in ["industry", "health", "sanitation", "research", "approval"]:
		if rewards.has(pillar):
			var cur: float = float(state.nation.get(pillar, 50.0))
			state.nation[pillar] = clampf(cur + float(rewards[pillar]), 0.0, 100.0)
	if rewards.has("research_points"):
		state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + float(rewards["research_points"])
	if rewards.has("espionage"):
		state.espionage_level = clampf(state.espionage_level + float(rewards["espionage"]), 0.0, 100.0)
	if rewards.has("cyber_defense"):
		state.cyber_defense_level = clampf(state.cyber_defense_level + float(rewards["cyber_defense"]), 0.0, 100.0)


static func compute_permanent_bonuses(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var totals: Dictionary = {
		"treasury_per_turn": 0.0,
		"ore_per_turn": 0.0,
		"oil_per_turn": 0.0,
		"food_per_turn": 0.0,
		"overextension_discount": 0.0,
		"supply_shortage_mitigation": 0.0,
		"complexity_reduction": 0,
		"rd_gain_mult": 0.0,
		"air_naval_combat_bonus": 0.0,
		"defensive_front_bonus": 0.0,
		"blocks_ai_sabotage": false,
		"ranking_score_bonus": 0.0
	}
	if state == null or catalog == null:
		return totals

	for mp_id_var: Variant in state.completed_megaproject_counts.keys():
		var mp_id: String = str(mp_id_var)
		var count: int = maxi(0, int(state.completed_megaproject_counts[mp_id]))
		if count <= 0:
			continue
		var mp_def: Dictionary = catalog.get_megaproject(mp_id)
		if mp_def.is_empty():
			continue
		var pb: Dictionary = mp_def.get("permanent_bonuses", {}) as Dictionary
		var mult_c: float = float(count)
		totals["treasury_per_turn"] = float(totals["treasury_per_turn"]) + float(pb.get("treasury_per_turn", 0.0)) * mult_c
		totals["ore_per_turn"] = float(totals["ore_per_turn"]) + float(pb.get("ore_per_turn", 0.0)) * mult_c
		totals["oil_per_turn"] = float(totals["oil_per_turn"]) + float(pb.get("oil_per_turn", 0.0)) * mult_c
		totals["food_per_turn"] = float(totals["food_per_turn"]) + float(pb.get("food_per_turn", 0.0)) * mult_c
		totals["overextension_discount"] = clampf(float(totals["overextension_discount"]) + float(pb.get("overextension_discount", 0.0)), 0.0, 0.50)
		totals["supply_shortage_mitigation"] = clampf(float(totals["supply_shortage_mitigation"]) + float(pb.get("supply_shortage_mitigation", 0.0)), 0.0, 0.75)
		totals["complexity_reduction"] = int(totals["complexity_reduction"]) + int(pb.get("complexity_reduction", 0))
		totals["rd_gain_mult"] = float(totals["rd_gain_mult"]) + float(pb.get("rd_gain_mult", 0.0))
		totals["air_naval_combat_bonus"] = float(totals["air_naval_combat_bonus"]) + float(pb.get("air_naval_combat_bonus", 0.0))
		totals["defensive_front_bonus"] = float(totals["defensive_front_bonus"]) + float(pb.get("defensive_front_bonus", 0.0))
		if int(pb.get("blocks_ai_sabotage", 0)) > 0:
			totals["blocks_ai_sabotage"] = true
		totals["ranking_score_bonus"] = float(totals["ranking_score_bonus"]) + float(pb.get("ranking_score_bonus", 0.0)) * mult_c
	return totals


static func build_exportable_empire_summary(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var c_def: Dictionary = catalog.get_country(state.player_country_id) if catalog != null else {}
	var c_name: String = str(c_def.get("name", state.player_country_id.to_upper()))
	var completed_names: Array[String] = []
	if catalog != null:
		for mid_var: Variant in state.completed_megaproject_counts.keys():
			var mid: String = str(mid_var)
			var cnt: int = int(state.completed_megaproject_counts[mid])
			if cnt <= 0:
				continue
			var mdef: Dictionary = catalog.get_megaproject(mid)
			var mname: String = str(mdef.get("name", mid))
			completed_names.append("%s (×%d)" % [mname, cnt] if cnt > 1 else mname)

	var summary_dict: Dictionary = {
		"campaign_id": state.campaign_id,
		"country_id": state.player_country_id,
		"country_name": c_name,
		"difficulty_mode": state.difficulty_mode,
		"timeline_mode": state.timeline_mode,
		"phase_index": state.phase_index,
		"phase_id": state.phase_id,
		"date_label": state.get_date_label(),
		"total_turns_elapsed": state.total_turns_elapsed,
		"treasury": float(state.nation.get("treasury", 0.0)),
		"approval": float(state.nation.get("approval", 0.0)),
		"industry": float(state.nation.get("industry", 0.0)),
		"research": float(state.nation.get("research", 0.0)),
		"health": float(state.nation.get("health", 0.0)),
		"divisions": int(state.nation.get("divisions", 0)),
		"units_in_service": state.get_total_units_in_service(),
		"conquered_territories": state.conquered_tributes.keys(),
		"completed_megaprojects": completed_names,
		"achieved_victory": state.achieved_victory_record
	}

	var lines: PackedStringArray = PackedStringArray([
		"=== DOSSIÊ HISTÓRICO DO IMPÉRIO · PROJETO HOLLOWAY ===",
		"Nação: %s  |  Data: %s (%d turnos)  |  Fase: %s" % [c_name, state.get_date_label(), state.total_turns_elapsed, state.get_phase_display_name()],
		"Dificuldade: %s  |  Caixa: %s  |  Aprovação: %.0f%%" % [
			state.difficulty_mode.to_upper(),
			CurrencyFormatterScript.fmt(float(state.nation.get("treasury", 0.0))),
			float(state.nation.get("approval", 0.0))
		],
		"Pilares: Indústria %.0f · Pesquisa %.0f · Saúde %.0f · Ciberdefesa %.0f" % [
			float(state.nation.get("industry", 0.0)),
			float(state.nation.get("research", 0.0)),
			float(state.nation.get("health", 0.0)),
			state.cyber_defense_level
		],
		"Forças: %d Divisões · %d Veículos em Serviço · %d Territórios Anexados" % [
			int(state.nation.get("divisions", 0)),
			state.get_total_units_in_service(),
			state.conquered_tributes.size()
		],
		"Megaprojetos Concluídos (%d): %s" % [
			completed_names.size(),
			", ".join(completed_names) if not completed_names.is_empty() else "Nenhum"
		]
	])
	summary_dict["formatted_text"] = "\n".join(lines)
	return summary_dict


static func export_empire_summary_to_file(
	state: RefCounted,
	catalog: RefCounted,
	custom_path: String = ""
) -> Dictionary:
	var summary: Dictionary = build_exportable_empire_summary(state, catalog)
	var safe_camp: String = state.campaign_id if not state.campaign_id.is_empty() else "imperio"
	var target_path: String = custom_path if not custom_path.is_empty() else ("user://saves/empire_summary_%s.json" % safe_camp)
	if not SaveManagerScript.is_safe_user_path(target_path):
		return {"ok": false, "message": "Caminho de exportação inválido."}

	var abs_dir: String = ProjectSettings.globalize_path(target_path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var f: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Não foi possível gravar o resumo neste aparelho."}
	f.store_string(JSON.stringify(summary, "\t"))
	f.flush()
	f.close()

	return {
		"ok": true,
		"path": target_path,
		"summary": summary,
		"formatted_text": str(summary.get("formatted_text", "")),
		"message": "Resumo do Império guardado neste aparelho, em %s." % target_path.get_file()
	}
