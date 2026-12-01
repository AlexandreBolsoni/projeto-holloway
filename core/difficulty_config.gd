class_name DifficultyConfig
extends RefCounted
## Configuração transparente dos 3 Modos de Dificuldade Globais v0.8 (independentes do país escolhido):
## - easy (Recruta): receita 1.05x, IA 0.80x, aviso 3T, reconstrução assistida sem Game Over abrupto.
## - medium (Estrategista): receita reequilibrada 0.82x, IA 1.00x com contra-ofensivas, aviso 2T, derrota em 3T de colapso.
## - hard (Alto Comando): receita 0.70x, IA 1.25x agressiva + sabotagens, aviso 1T, derrota em 2T de colapso ou 2 frentes perdidas.

const MODE_EASY: String = "easy"
const MODE_MEDIUM: String = "medium"
const MODE_HARD: String = "hard"

const VALID_MODES: Array[String] = ["easy", "medium", "hard"]
const MAX_MASTERY_LEVEL: int = 10

const MASTERY_TIERS: Array = [
	{"level": 1, "roman": "I", "title": "Maestria I · Peso do Império", "summary": "Custo de Império (Overextension) +15%."},
	{"level": 2, "roman": "II", "title": "Maestria II · Corrida Rival", "summary": "Crescimento militar/técnico da IA +8% e pressão de espionagem +10%."},
	{"level": 3, "roman": "III", "title": "Maestria III · Logística Severa", "summary": "Manutenção de divisões e frotas +12%."},
	{"level": 4, "roman": "IV", "title": "Maestria IV · Barril de Pólvora", "summary": "Tensão Global inicial +8 já em 1938."},
	{"level": 5, "roman": "V", "title": "Maestria V · Orçamento de Guerra", "summary": "Custo de Megaprojetos e produção na Oficina +12%."},
	{"level": 6, "roman": "VI", "title": "Maestria VI · Contenção Global", "summary": "Coalizão Anti-Hegemônica forma-se já com 2 conquistas (1,28× liderança)."},
	{"level": 7, "roman": "VII", "title": "Maestria VII · Exaustão Precoce", "summary": "Fadiga de Guerra inicia 2 turnos mais cedo (alerta 5T, queda > 6T)."},
	{"level": 8, "roman": "VIII", "title": "Maestria VIII · Protecionismo", "summary": "Preços de importação no Mercado Global +20%."},
	{"level": 9, "roman": "IX", "title": "Maestria IX · Guerra Híbrida", "summary": "Sabotagem estratégica da IA exige Ciberdefesa >= 72."},
	{"level": 10, "roman": "X", "title": "Maestria X · Alto Comando Supremo", "summary": "Receita fiscal -8% adicional + frentes rivais com +15% poder tático."}
]


static func get_mastery_tier_info(level: int) -> Dictionary:
	var lvl: int = clampi(level, 0, MAX_MASTERY_LEVEL)
	if lvl <= 0:
		return {"level": 0, "roman": "0", "title": "Padrão (Sem Maestria)", "label": "Padrão (Sem Maestria)", "summary": "Regras padrão do modo de dificuldade escolhido."}
	var info: Dictionary = (MASTERY_TIERS[lvl - 1] as Dictionary).duplicate(true)
	info["label"] = str(info.get("title", "Maestria %d" % lvl))
	return info


static func get_mastery_modifiers(mastery_level: int) -> Dictionary:
	var m: int = clampi(mastery_level, 0, MAX_MASTERY_LEVEL)
	return {
		"level": m,
		"overextension_mult": 1.15 if m >= 1 else 1.0,
		"ai_growth_bonus": 0.08 if m >= 2 else 0.0,
		"espionage_pressure_bonus": 0.10 if m >= 2 else 0.0,
		"military_upkeep_mult": 1.12 if m >= 3 else 1.0,
		"initial_tension_bonus": 8.0 if m >= 4 else 0.0,
		"project_prod_cost_mult": 1.12 if m >= 5 else 1.0,
		"coalition_conquest_req": 2 if m >= 6 else 3,
		"coalition_lead_ratio": 1.28 if m >= 6 else 1.38,
		"war_fatigue_warn_turn": 5 if m >= 7 else 7,
		"war_fatigue_penalty_turn": 7 if m >= 7 else 9,
		"market_price_mult": 1.20 if m >= 8 else 1.0,
		"sabotage_cyber_req": 72.0 if m >= 9 else 65.0,
		"revenue_extra_mult": 0.92 if m >= 10 else 1.0,
		"enemy_front_power_mult": 1.15 if m >= 10 else 1.0
	}


static func get_effective_params(mode: String, mastery_level: int = 0) -> Dictionary:
	var base: Dictionary = get_params(mode)
	var mods: Dictionary = get_mastery_modifiers(mastery_level)
	for mk: String in mods.keys():
		if mk != "level":
			base[mk] = mods[mk]
	base["mastery_level"] = int(mods["level"])
	base["revenue_mult"] = roundf(float(base["revenue_mult"]) * float(mods["revenue_extra_mult"]) * 1000.0) / 1000.0
	base["ai_growth_mult"] = roundf((float(base["ai_growth_mult"]) + float(mods["ai_growth_bonus"])) * 1000.0) / 1000.0
	base["mastery_modifiers"] = mods
	return base


static func normalize_mode(mode: String) -> String:
	var cleaned: String = mode.strip_edges().to_lower()
	if VALID_MODES.has(cleaned):
		return cleaned
	return MODE_MEDIUM


static func get_params(mode: String) -> Dictionary:
	var norm: String = normalize_mode(mode)
	match norm:
		MODE_EASY:
			return {
				"id": MODE_EASY,
				"label": "Fácil (Recruta)",
				"short_label": "RECRUTA",
				"description": "Receita 1,05×, Caixa inicial +15%, IA 0,80× moderada, 3 turnos de aviso em crises e plano de reconstrução sem Game Over abrupto.",
				"revenue_mult": 1.05,
				"starting_treasury_mult": 1.15,
				"ai_growth_mult": 0.80,
				"severe_warning_turns": 3,
				"risk_prob_offset": -0.18,
				"defeat_enabled": false,
				"counterattack_enabled": false,
				"sabotage_enabled": false,
				"collapse_turn_limit": 999,
				"lost_fronts_limit": 999
			}
		MODE_HARD:
			return {
				"id": MODE_HARD,
				"label": "Difícil (Alto Comando)",
				"short_label": "ALTO COMANDO",
				"description": "Receita 0,70×, Caixa inicial -15%, IA 1,25× agressiva com sabotagens e contra-ofensivas, 1T de aviso em crises e derrota em 2T de colapso ou 2 frentes perdidas.",
				"revenue_mult": 0.70,
				"starting_treasury_mult": 0.85,
				"ai_growth_mult": 1.25,
				"severe_warning_turns": 1,
				"risk_prob_offset": 0.16,
				"defeat_enabled": true,
				"counterattack_enabled": true,
				"sabotage_enabled": true,
				"collapse_turn_limit": 2,
				"lost_fronts_limit": 2
			}
		_:
			return {
				"id": MODE_MEDIUM,
				"label": "Médio (Estrategista)",
				"short_label": "ESTRATEGISTA",
				"description": "Receita reequilibrada (0,82×), IA 1,00× com evolução bélica e contra-ofensivas, 2T de aviso prévio e derrota justa após 3T de colapso ou 2 frentes perdidas.",
				"revenue_mult": 0.82,
				"starting_treasury_mult": 1.00,
				"ai_growth_mult": 1.00,
				"severe_warning_turns": 2,
				"risk_prob_offset": 0.0,
				"defeat_enabled": true,
				"counterattack_enabled": true,
				"sabotage_enabled": false,
				"collapse_turn_limit": 3,
				"lost_fronts_limit": 2
			}
