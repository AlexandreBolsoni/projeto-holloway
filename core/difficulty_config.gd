class_name DifficultyConfig
extends RefCounted
## Configuração transparente dos 3 Modos de Dificuldade Globais (separados da dificuldade natural do país).

const MODE_EASY: String = "easy"
const MODE_MEDIUM: String = "medium"
const MODE_HARD: String = "hard"

const VALID_MODES: Array[String] = ["easy", "medium", "hard"]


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
				"short_label": "FÁCIL",
				"description": "+20% Receita, +25% Caixa inicial, IA 20% mais moderada, 3 turnos de aviso em crises e sem derrota abrupta.",
				"revenue_mult": 1.20,
				"starting_treasury_mult": 1.25,
				"ai_growth_mult": 0.80,
				"severe_warning_turns": 3,
				"risk_prob_offset": -0.20,
				"defeat_enabled": false,
				"collapse_turn_limit": 999,
				"lost_fronts_limit": 999
			}
		MODE_HARD:
			return {
				"id": MODE_HARD,
				"label": "Difícil (Alto Comando)",
				"short_label": "DIFÍCIL",
				"description": "-12% Receita, -15% Caixa inicial, IA 25% mais agressiva, 1 turno de aviso e derrota rigorosa em 2 turnos de colapso.",
				"revenue_mult": 0.88,
				"starting_treasury_mult": 0.85,
				"ai_growth_mult": 1.25,
				"severe_warning_turns": 1,
				"risk_prob_offset": 0.15,
				"defeat_enabled": true,
				"collapse_turn_limit": 2,
				"lost_fronts_limit": 2
			}
		_:
			return {
				"id": MODE_MEDIUM,
				"label": "Médio (Estrategista)",
				"short_label": "MÉDIO",
				"description": "Equilíbrio padrão: 2 turnos de aviso prévio em crises severas e tolerância de 3 turnos antes de colapso.",
				"revenue_mult": 1.00,
				"starting_treasury_mult": 1.00,
				"ai_growth_mult": 1.00,
				"severe_warning_turns": 2,
				"risk_prob_offset": 0.0,
				"defeat_enabled": true,
				"collapse_turn_limit": 3,
				"lost_fronts_limit": 2
			}
