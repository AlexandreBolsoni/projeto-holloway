class_name LegacyProfileManager
extends RefCounted
## Perfil Permanente 100% Offline (user://profile_legacy.json) — Separado do Autosave:
## - Persiste os 9 Finais desbloqueados, pistas contrafactuais ("E se?"), Museu de Veículos da Oficina,
##   Crônica de Campanhas, 9 Dossiês Desclassificados (Derrota Produtiva estilo Hades),
##   Escada de Maestria (Quarta Estrela Oculta 1–10) e recordes de Desafios Semanais.

const MilitaryOobSystemScript = preload("res://core/military_oob_system.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const FreeModeEndingsScript = preload("res://core/free_mode/free_mode_endings.gd")

const PROFILE_SCHEMA_VERSION: int = 1
const DEFAULT_PROFILE_PATH: String = "user://profile_legacy.json"
const MAX_MUSEUM_VEHICLES: int = 18
const MAX_CHRONICLES: int = 15

const ALL_ENDINGS_CATALOG: Array = [
	{
		"id": "end_hegemony",
		"index": 1,
		"is_victory": true,
		"badge_icon": "trophy",
		"title": "Hegemonia Global Absoluta",
		"mystery_title": "Final I · O Trono Planetário",
		"counterfactual_hint": "E se sua nação chegasse ao fim da 3ª Guerra em #1 no Ranking Global, liderando um Polo da Guerra Fria ou administrando 2+ conquistas?"
	},
	{
		"id": "end_new_order",
		"index": 2,
		"is_victory": true,
		"badge_icon": "dove",
		"title": "Arquiteto da Nova Ordem",
		"mystery_title": "Final II · A Coalizão do Século",
		"counterfactual_hint": "E se você chegasse a 2035 no Top 3 global com 3+ aliados fiéis e Aprovação Popular >= 68%?"
	},
	{
		"id": "end_tech_vanguard",
		"index": 3,
		"is_victory": true,
		"badge_icon": "satellite",
		"title": "Vanguarda Tecnológica",
		"mystery_title": "Final III · Horizonte Orbital",
		"counterfactual_hint": "E se a ciência dominasse o século com Pesquisa >= 88, Ciberdefesa >= 80 e 3+ modelos de Era III em serviço?"
	},
	{
		"id": "end_armed_peace",
		"index": 4,
		"is_victory": true,
		"badge_icon": "shield",
		"title": "Potência da Paz Armada",
		"mystery_title": "Final IV · O Refúgio Inviolável",
		"counterfactual_hint": "E se uma nação atravessasse 1938–2035 sem jamais lançar invasões ofensivas, mantendo Saúde >= 75 e Aprovação >= 75%?"
	},
	{
		"id": "end_iron_empire",
		"index": 5,
		"is_victory": true,
		"badge_icon": "sword",
		"title": "Império de Ferro",
		"mystery_title": "Final V · A Sombra das Legiões",
		"counterfactual_hint": "E se o Estado conquistasse 3+ territórios governando pelo temor (Tensão >= 75 ou Aprovação < 50%)?"
	},
	{
		"id": "end_survivor",
		"index": 6,
		"is_victory": true,
		"badge_icon": "medal",
		"title": "Sobrevivente da História",
		"mystery_title": "Final VI · De Pé Entre Ruínas",
		"counterfactual_hint": "E se o país sobrevivesse a todas as 5 fases até 2035 equilibrando pragmatismo, concessões e crises?"
	},
	{
		"id": "defeat_capitulation",
		"index": 7,
		"is_victory": false,
		"badge_icon": "flag_white",
		"title": "Capitulação Territorial",
		"mystery_title": "Desfecho VII · Fronteiras Rompidas",
		"counterfactual_hint": "Registro histórico desbloqueado caso duas frentes defensivas sejam rompidas na mesma Era (rende Dossiê de Defesa)."
	},
	{
		"id": "defeat_coup",
		"index": 8,
		"is_victory": false,
		"badge_icon": "warning",
		"title": "Golpe de Estado",
		"mystery_title": "Desfecho VIII · Ruptura Institucional",
		"counterfactual_hint": "Registro histórico desbloqueado quando Aprovação (< 15%) ou Lealdade do Gabinete (< 20%) colapsam sem resposta."
	},
	{
		"id": "defeat_bankruptcy",
		"index": 9,
		"is_victory": false,
		"badge_icon": "trend_down",
		"title": "Falência Soberana",
		"mystery_title": "Desfecho IX · Colapso do Tesouro",
		"counterfactual_hint": "Registro histórico desbloqueado se o Caixa permanecer abaixo de -$ 150M por turnos consecutivos (rende Dossiê Fiscal)."
	},
	{
		"id": "defeat_nuclear_war",
		"index": 10,
		"is_victory": false,
		"badge_icon": "warning",
		"title": "O Último Dia",
		"mystery_title": "Desfecho X · Silêncio no Rádio",
		"counterfactual_hint": "E se, da Guerra Fria em diante, você insistisse em invadir com a Tensão Global e a corrida armamentista no máximo?"
	}
]

const DECLASSIFIED_DOSSIERS: Array = [
	{
		"id": "dos_fiscal_contingency",
		"title": "Protocolo de Liquidez de Emergência",
		"origin_ending": "defeat_bankruptcy",
		"icon": "treasury",
		"bonus_summary": "+$ 10M extras no Caixa no Turno 1",
		"effects": {"treasury": 10.0}
	},
	{
		"id": "dos_deep_defense",
		"title": "Doutrina de Defesa em Profundidade",
		"origin_ending": "defeat_capitulation",
		"icon": "shield",
		"bonus_summary": "+1 Divisão territorial na reserva no Turno 1",
		"effects": {"divisions": 1}
	},
	{
		"id": "dos_cabinet_cohesion",
		"title": "Arquivo de Coesão Ministerial",
		"origin_ending": "defeat_coup",
		"icon": "users",
		"bonus_summary": "+5% Aprovação Popular inicial no Turno 1",
		"effects": {"approval": 5.0}
	},
	{
		"id": "dos_modular_blueprints",
		"title": "Acervo de Engenharia Modular",
		"origin_ending": "end_tech_vanguard",
		"icon": "science",
		"bonus_summary": "+10 Pontos de P&D iniciais na Oficina",
		"effects": {"research_points": 10.0}
	},
	{
		"id": "dos_peace_dividend",
		"title": "Dividendo da Paz Armada",
		"origin_ending": "end_armed_peace",
		"icon": "health",
		"bonus_summary": "+5 Saúde e +5 Saneamento no Turno 1",
		"effects": {"health": 5.0, "sanitation": 5.0}
	},
	{
		"id": "dos_strategic_stockpile",
		"title": "Reserva Estratégica de Insumos",
		"origin_ending": "end_hegemony",
		"icon": "oil",
		"bonus_summary": "+8 Minério e +8 Petróleo no estoque inicial",
		"effects": {"ore": 8.0, "oil": 8.0}
	},
	{
		"id": "dos_iron_logistics",
		"title": "Manual de Logística de Ferro",
		"origin_ending": "end_iron_empire",
		"icon": "ore",
		"bonus_summary": "+10 Alimentos e +6 Minério no Turno 1",
		"effects": {"food": 10.0, "ore": 6.0}
	},
	{
		"id": "dos_diplomatic_corridor",
		"title": "Corredor Diplomático de 1938",
		"origin_ending": "end_new_order",
		"icon": "dove",
		"bonus_summary": "-4 Tensão Global inicial + $ 6M no Caixa",
		"effects": {"global_tension": -4.0, "treasury": 6.0}
	},
	{
		"id": "dos_sovereign_legacy",
		"title": "Selo do Alto Comando Histórico",
		"origin_ending": "end_survivor",
		"icon": "medal",
		"bonus_summary": "+$ 8M, +6 P&D e +3% Aprovação no Turno 1",
		"effects": {"treasury": 8.0, "research_points": 6.0, "approval": 3.0}
	}
]


static func create_empty_profile() -> Dictionary:
	return {
		"profile_schema_version": PROFILE_SCHEMA_VERSION,
		"total_campaigns_finished": 0,
		"total_victories": 0,
		"highest_mastery_unlocked": 0,
		"highest_mastery_cleared": 0,
		"unlocked_endings": {},
		"free_mode_unlocked_endings": {},
		"declassified_dossiers": [],
		"vehicle_museum": [],
		"campaign_chronicles": [],
		"free_mode_chronicles": [],
		"weekly_challenge_records": {}
	}


static func get_all_endings_catalog() -> Array:
	return ALL_ENDINGS_CATALOG.duplicate(true)


static func get_free_mode_endings_catalog() -> Array:
	return FreeModeEndingsScript.get_catalog()


static func get_declassified_dossiers_catalog() -> Array:
	return DECLASSIFIED_DOSSIERS.duplicate(true)


static func get_dossier_by_id(dossier_id: String) -> Dictionary:
	for d_v: Variant in DECLASSIFIED_DOSSIERS:
		var d: Dictionary = d_v as Dictionary
		if str(d.get("id", "")) == dossier_id:
			return d.duplicate(true)
	return {}


static func load_profile(path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	if not SaveManagerScript.is_safe_user_path(path):
		return create_empty_profile()

	var loaded: Dictionary = _read_profile_file(path)
	if not loaded.is_empty():
		return _sanitize_profile(loaded)

	var bak_path: String = path + ".bak"
	if FileAccess.file_exists(bak_path):
		var bak_loaded: Dictionary = _read_profile_file(bak_path)
		if not bak_loaded.is_empty():
			return _sanitize_profile(bak_loaded)

	return create_empty_profile()


static func save_profile(profile: Dictionary, path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	if not SaveManagerScript.is_safe_user_path(path):
		return {"ok": false, "message": "Caminho de perfil rejeitado por segurança."}

	var sanitized: Dictionary = _sanitize_profile(profile)
	var dir_path: String = path.get_base_dir()
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var json_text: String = JSON.stringify(sanitized, "\t")
	var tmp_path: String = path + ".tmp"
	var bak_path: String = path + ".bak"

	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Falha ao gravar perfil de legado."}
	f.store_string(json_text)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_dst, abs_bak)

	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		var df: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if df == null:
			return {"ok": false, "message": "Falha ao promover arquivo de perfil."}
		df.store_string(json_text)
		df.flush()
		df.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)

	return {"ok": true, "path": path}


static func delete_profile(path: String = DEFAULT_PROFILE_PATH) -> bool:
	if not SaveManagerScript.is_safe_user_path(path):
		return false
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	return true


static func record_campaign_completion(
	state: RefCounted,
	catalog: RefCounted,
	ending_record: Dictionary,
	path: String = DEFAULT_PROFILE_PATH
) -> Dictionary:
	var profile: Dictionary = load_profile(path)
	if state == null or ending_record.is_empty():
		return {"ok": false, "profile": profile}

	var eid: String = str(ending_record.get("id", "end_survivor"))
	var is_victory: bool = bool(ending_record.get("is_victory", false))
	var score: float = float(ending_record.get("final_score", 0.0))
	var cid: String = state.player_country_id
	var c_name: String = str(ending_record.get("country_name", cid.to_upper()))
	var end_date: String = str(ending_record.get("ended_at_date", state.get_date_label()))
	var mastery_lvl: int = clampi(int(state.mastery_level), 0, 10)

	profile["total_campaigns_finished"] = int(profile.get("total_campaigns_finished", 0)) + 1

	var unlocked: Dictionary = (profile.get("unlocked_endings", {}) as Dictionary).duplicate(true)
	var newly_unlocked_ending: bool = not unlocked.has(eid)
	var prev_e: Dictionary = (unlocked.get(eid, {}) as Dictionary).duplicate(true)
	var prev_best: float = float(prev_e.get("best_score", -1.0))
	unlocked[eid] = {
		"count": int(prev_e.get("count", 0)) + 1,
		"best_score": maxf(prev_best, score),
		"country_id": cid if score >= prev_best else str(prev_e.get("country_id", cid)),
		"country_name": c_name if score >= prev_best else str(prev_e.get("country_name", c_name)),
		"date": end_date,
		"mastery": maxi(int(prev_e.get("mastery", 0)), mastery_lvl)
	}
	profile["unlocked_endings"] = unlocked

	# Hidden Mastery Ladder ("Quarta Estrela" 1..10)
	var prev_mastery_unlocked: int = int(profile.get("highest_mastery_unlocked", 0))
	var newly_unlocked_mastery: int = 0
	if is_victory:
		profile["total_victories"] = int(profile.get("total_victories", 0)) + 1
		var next_unlock: int = clampi(mastery_lvl + 1, 1, 10)
		if next_unlock > prev_mastery_unlocked:
			profile["highest_mastery_unlocked"] = next_unlock
			newly_unlocked_mastery = next_unlock
		if mastery_lvl > int(profile.get("highest_mastery_cleared", 0)):
			profile["highest_mastery_cleared"] = mastery_lvl

	# Productive Defeat & Victory Declassified Dossier (Hades-style persistent unlock!)
	var dossiers: Array = (profile.get("declassified_dossiers", []) as Array).duplicate(true)
	var newly_unlocked_dossier: Dictionary = _pick_and_unlock_dossier(dossiers, eid)
	profile["declassified_dossiers"] = dossiers

	# Vehicle Engineering Museum (preserves top workshop designs across all campaigns!)
	var museum: Array = (profile.get("vehicle_museum", []) as Array).duplicate(true)
	for bp_v: Variant in state.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		var bp_name: String = str(bp.get("name", "")).strip_edges()
		if bp_name.is_empty():
			continue
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		var pwr: float = roundf(float(stats.get("combat_score", 40.0)) * 10.0) / 10.0
		var vtype: String = str(bp.get("vehicle_type", "tank"))
		var era_d: int = clampi(int(bp.get("era_designed", 1)), 1, 3)
		var entry_key: String = "%s|%s|%s|%d" % [cid, vtype, bp_name.to_lower(), era_d]
		var replaced: bool = false
		for mi: int in range(museum.size()):
			var existing: Dictionary = museum[mi] as Dictionary
			if str(existing.get("key", "")) == entry_key:
				if pwr > float(existing.get("power_rating", 0.0)):
					existing["power_rating"] = pwr
					existing["units_built"] = maxi(int(existing.get("units_built", 0)), int(bp.get("units_in_service", 0)))
					museum[mi] = existing
				replaced = true
				break
		if not replaced:
			museum.append({
				"key": entry_key,
				"name": bp_name,
				"country_id": cid,
				"country_name": c_name,
				"vehicle_type": vtype,
				"era": era_d,
				"power_rating": pwr,
				"units_built": int(bp.get("units_in_service", 0))
			})
	museum.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("power_rating", 0.0)) > float(b.get("power_rating", 0.0))
	)
	if museum.size() > MAX_MUSEUM_VEHICLES:
		museum.resize(MAX_MUSEUM_VEHICLES)
	profile["vehicle_museum"] = museum

	# Historical Campaign Chronicle
	var chronicles: Array = (profile.get("campaign_chronicles", []) as Array).duplicate(true)
	chronicles.insert(0, {
		"ending_id": eid,
		"ending_title": str(ending_record.get("title", "")),
		"is_victory": is_victory,
		"country_id": cid,
		"country_name": c_name,
		"date": end_date,
		"turns": int(ending_record.get("total_turns", state.total_turns_elapsed)),
		"score": score,
		"difficulty": state.difficulty_mode,
		"mastery": mastery_lvl
	})
	if chronicles.size() > MAX_CHRONICLES:
		chronicles.resize(MAX_CHRONICLES)
	profile["campaign_chronicles"] = chronicles

	save_profile(profile, path)
	var suggestion: Dictionary = pick_counterfactual_suggestion(profile, eid)

	return {
		"ok": true,
		"profile": profile,
		"newly_unlocked_ending": newly_unlocked_ending,
		"newly_unlocked_dossier": newly_unlocked_dossier,
		"newly_unlocked_mastery": newly_unlocked_mastery,
		"counterfactual_suggestion": suggestion
	}


static func record_weekly_challenge_result(
	week_key: String,
	country_id: String,
	score: float,
	completed: bool,
	share_code: String,
	path: String = DEFAULT_PROFILE_PATH
) -> Dictionary:
	var profile: Dictionary = load_profile(path)
	if week_key.is_empty():
		return {"ok": false, "profile": profile}
	var records: Dictionary = (profile.get("weekly_challenge_records", {}) as Dictionary).duplicate(true)
	var prev: Dictionary = (records.get(week_key, {}) as Dictionary).duplicate(true)
	var prev_score: float = float(prev.get("best_score", -1.0))
	records[week_key] = {
		"country_id": country_id,
		"best_score": maxf(prev_score, score),
		"completed": bool(prev.get("completed", false)) or completed,
		"share_code": share_code if score >= prev_score else str(prev.get("share_code", share_code))
	}
	profile["weekly_challenge_records"] = records
	save_profile(profile, path)
	return {"ok": true, "profile": profile}


static func record_free_mode_completion(
	state: RefCounted,
	ending_record: Dictionary,
	path: String = DEFAULT_PROFILE_PATH
) -> Dictionary:
	var profile: Dictionary = load_profile(path)
	if state == null or ending_record.is_empty():
		return {"ok": false, "profile": profile}

	var eid: String = str(ending_record.get("id", "fm_defeat_internal_fragmentation"))
	var is_victory: bool = bool(ending_record.get("is_victory", false))
	var score: float = float(ending_record.get("final_score", 0.0))
	var cid: String = str(ending_record.get("country_id", state.player_country_id))
	var c_name: String = str(ending_record.get("country_name", state.get_nation_name(cid)))
	var end_date: String = str(ending_record.get("ended_at_date", state.get_date_label()))
	var peak_sh: float = clampf(float(ending_record.get("peak_territory_share", state.peak_territory_share)), 0.0, 1.0)

	var fm_unlocked: Dictionary = (profile.get("free_mode_unlocked_endings", {}) as Dictionary).duplicate(true)
	var newly_unlocked: bool = not fm_unlocked.has(eid)
	var prev_e: Dictionary = (fm_unlocked.get(eid, {}) as Dictionary).duplicate(true)
	var prev_best: float = float(prev_e.get("best_score", -1.0))
	fm_unlocked[eid] = {
		"count": int(prev_e.get("count", 0)) + 1,
		"best_score": maxf(prev_best, score),
		"country_id": cid if score >= prev_best else str(prev_e.get("country_id", cid)),
		"country_name": c_name if score >= prev_best else str(prev_e.get("country_name", c_name)),
		"date": end_date,
		"peak_share": maxf(float(prev_e.get("peak_share", 0.0)), peak_sh),
		"is_victory": is_victory
	}
	profile["free_mode_unlocked_endings"] = fm_unlocked

	var fm_chrons: Array = (profile.get("free_mode_chronicles", []) as Array).duplicate(true)
	fm_chrons.insert(0, {
		"ending_id": eid,
		"ending_title": str(ending_record.get("title", "")),
		"is_victory": is_victory,
		"country_id": cid,
		"country_name": c_name,
		"date": end_date,
		"turns": int(ending_record.get("total_turns", state.turn)),
		"territories": int(ending_record.get("territories_owned", 0)),
		"peak_share": peak_sh,
		"score": score
	})
	if fm_chrons.size() > MAX_CHRONICLES:
		fm_chrons.resize(MAX_CHRONICLES)
	profile["free_mode_chronicles"] = fm_chrons

	save_profile(profile, path)
	var suggestion: Dictionary = pick_free_mode_counterfactual(profile, eid)
	return {
		"ok": true,
		"profile": profile,
		"newly_unlocked_ending": newly_unlocked,
		"counterfactual_suggestion": suggestion
	}


static func pick_free_mode_counterfactual(profile: Dictionary, current_ending_id: String) -> Dictionary:
	var unlocked: Dictionary = profile.get("free_mode_unlocked_endings", {}) as Dictionary
	var cat: Array = get_free_mode_endings_catalog()
	for e_v: Variant in cat:
		var e: Dictionary = e_v as Dictionary
		var eid: String = str(e.get("id", ""))
		if eid != current_ending_id and bool(e.get("is_victory", false)) and not unlocked.has(eid):
			return e.duplicate(true)
	for e_v2: Variant in cat:
		var e2: Dictionary = e_v2 as Dictionary
		var eid2: String = str(e2.get("id", ""))
		if eid2 != current_ending_id and not unlocked.has(eid2):
			return e2.duplicate(true)
	return {}


static func pick_counterfactual_suggestion(profile: Dictionary, current_ending_id: String) -> Dictionary:
	var unlocked: Dictionary = profile.get("unlocked_endings", {}) as Dictionary
	# Prefer locked Victory endings first so players always have a tantalizing "What if?" goal!
	for e_v: Variant in ALL_ENDINGS_CATALOG:
		var e: Dictionary = e_v as Dictionary
		var eid: String = str(e.get("id", ""))
		if eid == current_ending_id:
			continue
		if bool(e.get("is_victory", false)) and not unlocked.has(eid):
			return e.duplicate(true)
	for e_v2: Variant in ALL_ENDINGS_CATALOG:
		var e2: Dictionary = e_v2 as Dictionary
		var eid2: String = str(e2.get("id", ""))
		if eid2 != current_ending_id and not unlocked.has(eid2):
			return e2.duplicate(true)
	return {}


static func apply_legacy_directive(state: RefCounted, dossier_id: String) -> Dictionary:
	if state == null or dossier_id.is_empty():
		return {"ok": false, "message": "Nenhuma diretriz de legado selecionada."}
	var dos: Dictionary = get_dossier_by_id(dossier_id)
	if dos.is_empty():
		return {"ok": false, "message": "Dossiê de legado não encontrado."}

	var eff: Dictionary = dos.get("effects", {}) as Dictionary
	if eff.has("treasury"):
		state.nation["treasury"] = roundf((float(state.nation.get("treasury", 0.0)) + float(eff["treasury"])) * 10.0) / 10.0
	if eff.has("approval"):
		state.nation["approval"] = clampf(float(state.nation.get("approval", 50.0)) + float(eff["approval"]), 0.0, 100.0)
	if eff.has("health"):
		state.nation["health"] = clampf(float(state.nation.get("health", 50.0)) + float(eff["health"]), 0.0, 100.0)
	if eff.has("sanitation"):
		state.nation["sanitation"] = clampf(float(state.nation.get("sanitation", 50.0)) + float(eff["sanitation"]), 0.0, 100.0)
	if eff.has("research_points"):
		state.nation["research_points"] = float(state.nation.get("research_points", 0.0)) + float(eff["research_points"])
	if eff.has("divisions"):
		MilitaryOobSystemScript.change_land_divisions(state.nation, int(eff["divisions"]))
	if eff.has("global_tension"):
		state.global_tension = clampf(roundf((state.global_tension + float(eff["global_tension"])) * 10.0) / 10.0, 0.0, 100.0)

	var stock: Dictionary = (state.nation.get("stockpile", {}) as Dictionary).duplicate(true)
	for rk: String in ["ore", "oil", "food"]:
		if eff.has(rk):
			stock[rk] = roundf((float(stock.get(rk, 0.0)) + float(eff[rk])) * 10.0) / 10.0
	state.nation["stockpile"] = stock
	state.active_legacy_dossier_id = dossier_id

	return {
		"ok": true,
		"dossier": dos,
		"message": "Diretriz de Legado aplicada: %s (%s)." % [str(dos["title"]), str(dos["bonus_summary"])]
	}


static func _pick_and_unlock_dossier(dossiers: Array, ending_id: String) -> Dictionary:
	# 1. Unlock exact dossier mapped to this ending if not yet unlocked
	for d_v: Variant in DECLASSIFIED_DOSSIERS:
		var d: Dictionary = d_v as Dictionary
		var did: String = str(d.get("id", ""))
		if str(d.get("origin_ending", "")) == ending_id and not dossiers.has(did):
			dossiers.append(did)
			return d.duplicate(true)
	# 2. Otherwise unlock the next locked dossier so even repeated defeats stay productive (Hades loop!)
	for d_v2: Variant in DECLASSIFIED_DOSSIERS:
		var d2: Dictionary = d_v2 as Dictionary
		var did2: String = str(d2.get("id", ""))
		if not dossiers.has(did2):
			dossiers.append(did2)
			return d2.duplicate(true)
	return {}


static func _read_profile_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	return {}


static func _sanitize_profile(raw: Dictionary) -> Dictionary:
	var base: Dictionary = create_empty_profile()
	base["profile_schema_version"] = PROFILE_SCHEMA_VERSION
	base["total_campaigns_finished"] = maxi(0, int(raw.get("total_campaigns_finished", 0)))
	base["total_victories"] = maxi(0, int(raw.get("total_victories", 0)))
	base["highest_mastery_unlocked"] = clampi(int(raw.get("highest_mastery_unlocked", 0)), 0, 10)
	base["highest_mastery_cleared"] = clampi(int(raw.get("highest_mastery_cleared", 0)), 0, 10)
	if typeof(raw.get("unlocked_endings", null)) == TYPE_DICTIONARY:
		base["unlocked_endings"] = (raw["unlocked_endings"] as Dictionary).duplicate(true)
	if typeof(raw.get("free_mode_unlocked_endings", null)) == TYPE_DICTIONARY:
		base["free_mode_unlocked_endings"] = (raw["free_mode_unlocked_endings"] as Dictionary).duplicate(true)
	if typeof(raw.get("declassified_dossiers", null)) == TYPE_ARRAY:
		base["declassified_dossiers"] = (raw["declassified_dossiers"] as Array).duplicate(true)
	if typeof(raw.get("vehicle_museum", null)) == TYPE_ARRAY:
		base["vehicle_museum"] = (raw["vehicle_museum"] as Array).duplicate(true)
	if typeof(raw.get("campaign_chronicles", null)) == TYPE_ARRAY:
		base["campaign_chronicles"] = (raw["campaign_chronicles"] as Array).duplicate(true)
	if typeof(raw.get("free_mode_chronicles", null)) == TYPE_ARRAY:
		base["free_mode_chronicles"] = (raw["free_mode_chronicles"] as Array).duplicate(true)
	if typeof(raw.get("weekly_challenge_records", null)) == TYPE_DICTIONARY:
		base["weekly_challenge_records"] = (raw["weekly_challenge_records"] as Dictionary).duplicate(true)
	return base
