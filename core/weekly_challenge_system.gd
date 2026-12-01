class_name WeeklyChallengeSystem
extends RefCounted
## Desafio Semanal 100% Offline (Seed YYYY-WW + Hash FNV-1a + Código Exportável):
## - Usa apenas o relógio local do aparelho (ou week_key injetável em testes) para gerar
##   o mesmo cenário curto focado (12–16 turnos · 15–20 min) para todos os jogadores na semana.
## - Zero chamadas de rede; gera código verificável pronto para futuro modo online/comparativo.

const GameStateScript = preload("res://core/game_state.gd")
const SeededRngScript = preload("res://core/seeded_rng.gd")
const EndingSystemScript = preload("res://core/ending_system.gd")

const CHALLENGE_TEMPLATES: Array = [
	{
		"id": "wk_missile_crisis",
		"title": "Crise dos Mísseis Oceânicos (1962)",
		"description": "A Guerra Fria atingiu o ponto de ebulição. Evite a escalada nuclear total e encerre os 12 turnos com Aprovação e Defesa intactas.",
		"phase_index": 3,
		"start_year": 1962,
		"turn_limit": 12,
		"base_tension": 74.0,
		"objective_text": "Sobreviva 12 turnos sob Tensão >= 70 sem perder frentes e mantendo Aprovação >= 50%.",
		"preferred_countries": ["usa", "ussr", "bra", "gbr"]
	},
	{
		"id": "wk_south_atlantic",
		"title": "Bloqueio do Atlântico Sul (1941)",
		"description": "Submarinos rivais rondam o oceano e ameaçam nossas rotas de exportação. Mantenha a indústria ativa e proteja a soberania marítima.",
		"phase_index": 1,
		"start_year": 1941,
		"turn_limit": 14,
		"base_tension": 64.0,
		"objective_text": "Conclua 14 turnos com Indústria >= 50 e estoque de Petróleo positivo.",
		"preferred_countries": ["bra", "gbr", "usa", "jpn"]
	},
	{
		"id": "wk_nonaligned_coldwar",
		"title": "Guerra Fria Sem Alianças (1958)",
		"description": "Os dois superpolos exigem submissão diplomática. Governe de forma estritamente Não-Alinhada por 14 turnos.",
		"phase_index": 3,
		"start_year": 1958,
		"turn_limit": 14,
		"base_tension": 58.0,
		"objective_text": "Conclua 14 turnos mantendo soberania e Aprovação >= 55%.",
		"preferred_countries": ["bra", "che", "irn", "bol"]
	},
	{
		"id": "wk_energy_collapse",
		"title": "Colapso Energético Global (2026)",
		"description": "Uma crise severa de combustíveis abalou a Era Tecnológica. Alcance autossuficiência e vença a escassez em 12 turnos.",
		"phase_index": 5,
		"start_year": 2026,
		"turn_limit": 12,
		"base_tension": 68.0,
		"objective_text": "Chegue ao Turno 12 com Caixa positivo e reservas energéticas estabilizadas.",
		"preferred_countries": ["jpn", "deu", "che", "bra"]
	},
	{
		"id": "wk_alpine_fortress",
		"title": "Fortaleza Alpina Sitiada (1940)",
		"description": "Cercado por potências em guerra total, transforme ciência, finanças e defesa em dissuasão intransponível por 12 turnos.",
		"phase_index": 1,
		"start_year": 1940,
		"turn_limit": 12,
		"base_tension": 70.0,
		"objective_text": "Resista por 12 turnos sem capitular, com Pesquisa >= 60.",
		"preferred_countries": ["che", "bol", "irn", "bra"]
	},
	{
		"id": "wk_orbital_sprint",
		"title": "Corrida Orbital Relâmpago (1965)",
		"description": "O mundo observa os céus. Acelere P&D e engenharia militar para liderar a corrida espacial em 14 turnos.",
		"phase_index": 3,
		"start_year": 1965,
		"turn_limit": 14,
		"base_tension": 56.0,
		"objective_text": "Maximize Pesquisa, Projetos da Oficina e Ranking Global ao fim de 14 turnos.",
		"preferred_countries": ["usa", "ussr", "deu", "gbr"]
	},
	{
		"id": "wk_cyber_summit",
		"title": "Cúpula sob Ataque Cibernético (2028)",
		"description": "Redes elétricas e satélites sofrem invasões coordenadas. Eleve a Ciberdefesa e proteja a economia digital por 12 turnos.",
		"phase_index": 5,
		"start_year": 2028,
		"turn_limit": 12,
		"base_tension": 66.0,
		"objective_text": "Encerre 12 turnos com Ciberdefesa >= 60 e sem colapso fiscal.",
		"preferred_countries": ["gbr", "usa", "jpn", "deu"]
	},
	{
		"id": "wk_embargo_industry",
		"title": "Industrialização sob Embargo (1947)",
		"description": "Em plena reconstrução pós-guerra, barreiras comerciais fecham mercados externos. Erga o parque industrial em 16 turnos.",
		"phase_index": 2,
		"start_year": 1947,
		"turn_limit": 16,
		"base_tension": 44.0,
		"objective_text": "Conclua 16 turnos elevando Indústria e concluindo ao menos 1 Megaprojeto.",
		"preferred_countries": ["bra", "bol", "irn", "ussr"]
	}
]

const SPECIAL_MODIFIERS: Array = [
	{
		"id": "sem_aliancas",
		"label": "Soberania Solitária (Sem Alianças)",
		"description": "Inicia estritamente Não-Alinhado; exige diplomacia independente.",
		"icon": "shield"
	},
	{
		"id": "consumo_petroleo_dobrado",
		"label": "Crise Petrolífera (Consumo de Petróleo 1,6×)",
		"description": "Operações militares e industriais consomem 60% mais Petróleo por turno.",
		"icon": "oil"
	},
	{
		"id": "pd_acelerado",
		"label": "Salto Científico (+45% Pontos de P&D)",
		"description": "Laboratórios nacionais produzem +45% mais Pontos de P&D por trimestre.",
		"icon": "science"
	},
	{
		"id": "tensao_critica",
		"label": "Relógio do Juízo Final (+15 Tensão Inicial)",
		"description": "O mundo começa à beira da ruptura global (+15 pontos na Tensão inicial).",
		"icon": "warning"
	},
	{
		"id": "orcamento_austero",
		"label": "Austeridade Extrema (Receita -12%)",
		"description": "Arrecadação fiscal reduzida em -12%, exigindo máxima eficiência orçamentária.",
		"icon": "treasury"
	}
]


static func get_current_week_key() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	var yr: int = int(dt.get("year", 2026))
	var mo: int = int(dt.get("month", 1))
	var dy: int = int(dt.get("day", 1))
	var doy: int = _day_of_year(yr, mo, dy)
	var wk: int = clampi(int((doy - 1) / 7) + 1, 1, 53)
	return "%04d-W%02d" % [yr, wk]


static func _day_of_year(yr: int, mo: int, dy: int) -> int:
	var days_in_month: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if (yr % 4 == 0 and yr % 100 != 0) or (yr % 400 == 0):
		days_in_month[1] = 29
	var total: int = 0
	for m: int in range(clampi(mo - 1, 0, 11)):
		total += days_in_month[m]
	return total + clampi(dy, 1, 31)


## Hash determinístico FNV-1a de 32 bits puro (100% offline e idêntico em qualquer celular!).
static func compute_week_seed(week_key: String) -> int:
	var h: int = 2166136261
	var bytes: PackedByteArray = ("HOLLOWAY_WEEKLY_" + week_key.strip_edges().to_upper()).to_utf8_buffer()
	for b: int in bytes:
		h = (h ^ b) & 0x7FFFFFFF
		h = ((h * 16777619) & 0x7FFFFFFF)
	return maxi(1001, h)


static func generate_challenge(
	catalog: RefCounted,
	override_week_key: String = ""
) -> Dictionary:
	var wk_key: String = override_week_key.strip_edges().to_upper() if not override_week_key.strip_edges().is_empty() else get_current_week_key()
	var wk_seed: int = compute_week_seed(wk_key)
	var rng: RefCounted = SeededRngScript.new(wk_seed)

	var tpl_idx: int = rng.next_range_int(0, CHALLENGE_TEMPLATES.size() - 1)
	var tpl: Dictionary = (CHALLENGE_TEMPLATES[tpl_idx] as Dictionary).duplicate(true)

	var mod_idx: int = rng.next_range_int(0, SPECIAL_MODIFIERS.size() - 1)
	var modifier: Dictionary = (SPECIAL_MODIFIERS[mod_idx] as Dictionary).duplicate(true)

	var pref_list: Array = tpl.get("preferred_countries", ["bra"]) as Array
	var cid: String = str(pref_list[rng.next_range_int(0, maxi(0, pref_list.size() - 1))])
	var c_def: Dictionary = catalog.get_country(cid) if catalog != null else {}
	var c_name: String = str(c_def.get("name", cid.to_upper()))

	var short_hex: String = "%04X" % (wk_seed & 0xFFFF)
	var compact_wk: String = wk_key.replace("-", "")
	var seed_code: String = "SEM-%s-%s" % [compact_wk, short_hex]

	return {
		"week_key": wk_key,
		"seed": wk_seed,
		"seed_code": seed_code,
		"template_id": str(tpl["id"]),
		"title": str(tpl["title"]),
		"description": str(tpl["description"]),
		"objective_text": str(tpl["objective_text"]),
		"phase_index": int(tpl["phase_index"]),
		"start_year": int(tpl["start_year"]),
		"turn_limit": int(tpl["turn_limit"]),
		"base_tension": float(tpl["base_tension"]),
		"country_id": cid,
		"country_name": c_name,
		"modifier": modifier
	}


static func create_challenge_game_state(
	catalog: RefCounted,
	override_week_key: String = ""
) -> RefCounted:
	var ch: Dictionary = generate_challenge(catalog, override_week_key)
	var cid: String = str(ch["country_id"])
	var wk_seed: int = int(ch["seed"])
	var gs: RefCounted = GameStateScript.create_new(cid, catalog, wk_seed, "medium", "historical")

	var p_idx: int = clampi(int(ch.get("phase_index", 1)), 1, 5)
	gs.apply_phase_setup(p_idx)
	gs.year = int(ch.get("start_year", gs.year))
	gs.quarter = 1
	gs.turn = 1
	gs.max_turns_in_era = clampi(int(ch.get("turn_limit", 12)), 8, 20)
	gs.global_tension = clampf(float(ch.get("base_tension", 55.0)), 10.0, 95.0)
	gs.unlocked_part_ids = catalog.get_default_unlocked_part_ids(gs.era)

	var mod: Dictionary = ch.get("modifier", {}) as Dictionary
	var mod_id: String = str(mod.get("id", ""))
	if mod_id == "sem_aliancas":
		gs.player_bloc = "non_aligned"
		gs.bloc_alignment_support = {"target_bloc": "", "level": 0}
	elif mod_id == "tensao_critica":
		gs.global_tension = clampf(gs.global_tension + 15.0, 0.0, 98.0)

	# Calibrate Era 2/3 starting stats cleanly so short scenario feels balanced and immediately playable
	if gs.era == 2:
		gs.nation["industry"] = maxf(float(gs.nation.get("industry", 40.0)), 52.0)
		gs.nation["research"] = maxf(float(gs.nation.get("research", 35.0)), 50.0)
		gs.nation["research_points"] = maxf(float(gs.nation.get("research_points", 20.0)), 35.0)
		gs.arms_race_index = 42.0
	elif gs.era >= 3:
		gs.nation["industry"] = maxf(float(gs.nation.get("industry", 40.0)), 62.0)
		gs.nation["research"] = maxf(float(gs.nation.get("research", 35.0)), 64.0)
		gs.nation["research_points"] = maxf(float(gs.nation.get("research_points", 20.0)), 45.0)
		gs.cyber_defense_level = 42.0

	gs.weekly_challenge_meta = {
		"week_key": str(ch["week_key"]),
		"seed_code": str(ch["seed_code"]),
		"template_id": str(ch["template_id"]),
		"title": str(ch["title"]),
		"objective_text": str(ch["objective_text"]),
		"modifier_id": mod_id,
		"modifier_label": str(mod.get("label", "")),
		"turn_limit": gs.max_turns_in_era
	}
	return gs


static func build_share_code(week_key: String, country_id: String, score: float) -> String:
	var compact_wk: String = week_key.strip_edges().to_upper().replace("-", "")
	var cid_up: String = country_id.strip_edges().to_upper()
	var score_i: int = clampi(int(roundf(score)), 0, 99999)
	var body: String = "HLW1-%s-%s-S%04d" % [compact_wk, cid_up, score_i]
	var chk: int = _checksum16(body)
	return "%s-%04X" % [body, chk]


static func validate_share_code(code: String) -> Dictionary:
	var cleaned: String = code.strip_edges().to_upper()
	var parts: PackedStringArray = cleaned.split("-")
	if parts.size() != 5 or parts[0] != "HLW1":
		return {"valid": false, "message": "Formato de código inválido."}
	var body: String = "%s-%s-%s-%s" % [parts[0], parts[1], parts[2], parts[3]]
	var expected_hex: String = "%04X" % _checksum16(body)
	if parts[4] != expected_hex:
		return {"valid": false, "message": "Checksum do código de legado não confere."}
	return {
		"valid": true,
		"week_code": parts[1],
		"country_id": parts[2].to_lower(),
		"score": int(parts[3].substr(1)) if parts[3].begins_with("S") else 0
	}


static func evaluate_weekly_challenge_ending(state: RefCounted, catalog: RefCounted) -> Dictionary:
	var rec: Dictionary = EndingSystemScript.evaluate_victory_ending(state, catalog)
	var wc: Dictionary = state.weekly_challenge_meta as Dictionary if typeof(state.weekly_challenge_meta) == TYPE_DICTIONARY else {}
	var wk_key: String = str(wc.get("week_key", get_current_week_key()))
	var share_code: String = build_share_code(wk_key, state.player_country_id, float(rec.get("final_score", 0.0)))
	rec["is_weekly_challenge"] = true
	rec["weekly_week_key"] = wk_key
	rec["weekly_title"] = str(wc.get("title", "Desafio da Semana"))
	rec["weekly_share_code"] = share_code
	rec["badge"] = "DESAFIO DA SEMANA CONCLUÍDO · %s" % wk_key
	state.ending_record = rec
	return rec


static func _checksum16(text: String) -> int:
	var h: int = 0x811C
	for b: int in text.to_utf8_buffer():
		h = ((h ^ b) * 0x0101) & 0xFFFF
	return h
