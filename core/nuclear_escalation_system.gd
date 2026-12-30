class_name NuclearEscalationSystem
extends RefCounted
## Relógio nuclear do modo História (a partir da Guerra Fria).
## Sobe devagar enquanto o mundo está em tensão e corrida armamentista máximas, e depressa quando o
## jogador alimenta guerras. Recua quando a tensão cai. Ao encher, ainda há 2 turnos para evitar o fim.

const ENDING_ID: String = "defeat_nuclear_war"
const MIN_ERA: int = 2
const CRITICAL_TENSION: float = 95.0
const CRITICAL_ARMS_RACE: float = 80.0
const PASSIVE_GAIN: float = 1.5
const INVASION_GAIN: float = 6.0
const CONQUEST_GAIN: float = 1.0
const COOLING: float = 7.0
const COUNTDOWN_TURNS: int = 2
const AVERTED_CLOCK: float = 60.0
const WARNING_CLOCK: float = 50.0


static func is_available(state: RefCounted) -> bool:
	return int(state.era) >= MIN_ERA and typeof(state.weekly_challenge_meta) != TYPE_DICTIONARY


static func process_turn(state: RefCounted) -> Dictionary:
	if not is_available(state):
		state.nuclear_clock = 0.0
		state.nuclear_countdown = 0
		return {"detonated": false, "warning": ""}

	var critical: bool = state.global_tension >= CRITICAL_TENSION and state.arms_race_index >= CRITICAL_ARMS_RACE

	if state.nuclear_countdown > 0:
		if not critical:
			state.nuclear_countdown = 0
			state.nuclear_clock = AVERTED_CLOCK
			return {"detonated": false, "warning": "GUERRA NUCLEAR EVITADA: a queda da tensão fez as potências recuarem."}
		state.nuclear_countdown -= 1
		if state.nuclear_countdown <= 0:
			return {"detonated": true, "warning": ""}
		return {"detonated": false, "warning": _countdown_text(state.nuclear_countdown)}

	if critical:
		var gain: float = PASSIVE_GAIN
		for f_v: Variant in state.fronts:
			var f: Dictionary = f_v as Dictionary
			if str(f.get("status", "")) == "active" and bool(f.get("is_player_invasion", false)):
				gain += INVASION_GAIN
		gain += CONQUEST_GAIN * float(state.conquered_tributes.size())
		state.nuclear_clock = clampf(state.nuclear_clock + gain, 0.0, 100.0)
	else:
		state.nuclear_clock = maxf(0.0, state.nuclear_clock - COOLING)

	if state.nuclear_clock >= 100.0:
		# Um turno a mais que o prazo: o jogador recebe 2 turnos inteiros para agir
		state.nuclear_countdown = COUNTDOWN_TURNS + 1
		return {"detonated": false, "warning": _countdown_text(state.nuclear_countdown)}
	if critical and state.nuclear_clock >= WARNING_CLOCK:
		return {
			"detonated": false,
			"warning": "RISCO NUCLEAR em %.0f%%: encerre invasões e baixe a Tensão Global para menos de %.0f." % [state.nuclear_clock, CRITICAL_TENSION]
		}
	return {"detonated": false, "warning": ""}


static func _countdown_text(turns_left: int) -> String:
	return "ULTIMATO NUCLEAR: faltam %d turno(s) para a guerra total. Baixe a Tensão Global para menos de %.0f agora!" % [turns_left, CRITICAL_TENSION]
