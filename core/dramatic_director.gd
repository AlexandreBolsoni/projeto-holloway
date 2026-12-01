class_name DramaticDirector
extends RefCounted
## Diretor de Ritmo Dramático (estilo RimWorld · 100% determinístico):
## - Mede campaign_heat (0..100) e comfortable_streak_turns.
## - Se o jogador passar 5+ turnos confortáveis no verde, injeta uma Reviravolta/Dilema de Alto Risco.
## - Se estiver à beira da derrota (Aprovação < 25 ou Caixa < -$ 80M), suspende desastres punitivos
##   e oferece um Pacto Faustiano salvador com preço futuro gravado em memory_tags.
## - Ao entrar nas Eras II e III, prioriza Ecos de Cicatrizes Intergeracionais.

const SeededRngScript = preload("res://core/seeded_rng.gd")
const StoryletEngineScript = preload("res://core/storylet_engine.gd")

const COMFORT_STREAK_TRIGGER: int = 5
const FAUSTIAN_APPROVAL_THRESHOLD: float = 25.0
const FAUSTIAN_TREASURY_THRESHOLD: float = -80.0
const FAUSTIAN_COOLDOWN_TURNS: int = 14
const STORYLET_COOLDOWN_TURNS: int = 3
const NORMAL_STORYLET_PROB: float = 0.44


static func is_turn_comfortable(state: RefCounted, last_net_treasury: float) -> bool:
	if state == null:
		return false
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var approval: float = float(state.nation.get("approval", 50.0))
	return (
		last_net_treasury > 5.0
		and treasury >= 60.0
		and approval >= 58.0
		and state.get_active_fronts_count() == 0
		and state.get_unresolved_crises().is_empty()
	)


static func compute_campaign_heat(state: RefCounted) -> float:
	if state == null:
		return 30.0
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var approval: float = float(state.nation.get("approval", 50.0))
	var deficit_stress: float = maxf(0.0, -treasury) * 0.45
	var approval_stress: float = maxf(0.0, 50.0 - approval) * 1.15
	var war_stress: float = float(state.get_active_fronts_count()) * 18.0 + float(state.war_exhaustion_turns) * 2.0
	var crisis_stress: float = float(state.get_unresolved_crises().size()) * 18.0 + float(state.active_warnings.size()) * 7.0
	var comfort_cooling: float = float(state.comfortable_streak_turns) * 5.0
	var raw_heat: float = 20.0 + deficit_stress + approval_stress + war_stress + crisis_stress - comfort_cooling
	return clampf(roundf(raw_heat * 10.0) / 10.0, 0.0, 100.0)


static func is_in_faustian_emergency(state: RefCounted) -> bool:
	if state == null:
		return false
	var treasury: float = float(state.nation.get("treasury", 0.0))
	var approval: float = float(state.nation.get("approval", 50.0))
	return approval < FAUSTIAN_APPROVAL_THRESHOLD or treasury < FAUSTIAN_TREASURY_THRESHOLD


static func evaluate_turn_pacing(
	state: RefCounted,
	catalog: RefCounted,
	last_net_treasury: float = 0.0,
	force_storylet: bool = false
) -> Dictionary:
	if state == null or catalog == null:
		return {"triggered": false, "zone": "none", "campaign_heat": 0.0}

	state.storylet_cooldown_turns = maxi(0, state.storylet_cooldown_turns - 1)
	state.faustian_cooldown_turns = maxi(0, state.faustian_cooldown_turns - 1)

	if is_turn_comfortable(state, last_net_treasury):
		state.comfortable_streak_turns += 1
	else:
		state.comfortable_streak_turns = 0

	state.campaign_heat = compute_campaign_heat(state)

	if not force_storylet:
		if state.game_over or state.victory_completed or state.era_transition_ready:
			return {"triggered": false, "zone": "blocked_state", "campaign_heat": state.campaign_heat}
		if not state.get_unresolved_crises().is_empty():
			return {"triggered": false, "zone": "blocked_crisis", "campaign_heat": state.campaign_heat}
		if typeof(state.pending_storylet) == TYPE_DICTIONARY or typeof(state.active_flashpoint) == TYPE_DICTIONARY:
			return {"triggered": false, "zone": "blocked_pending", "campaign_heat": state.campaign_heat}

	var rng: RefCounted = SeededRngScript.new(state.event_rng_state)

	# 1. Zone 1 — Near Collapse: Offer a Faustian Pact (salvadora com cicatriz futura!)
	if is_in_faustian_emergency(state) and (state.faustian_cooldown_turns == 0 or force_storylet):
		var faust_card: Dictionary = StoryletEngineScript.pick_weighted_storylet(state, catalog, rng, ["faustian_pact"])
		state.event_rng_state = rng.state
		if not faust_card.is_empty():
			state.faustian_cooldown_turns = FAUSTIAN_COOLDOWN_TURNS
			state.storylet_cooldown_turns = STORYLET_COOLDOWN_TURNS
			return {
				"triggered": true,
				"zone": "faustian_emergency",
				"campaign_heat": state.campaign_heat,
				"storylet": faust_card
			}

	# 2. Zone 2 — Too Comfortable (5+ quiet green turns): Inject Dramatic Twist!
	if state.comfortable_streak_turns >= COMFORT_STREAK_TRIGGER:
		var twist_card: Dictionary = StoryletEngineScript.pick_weighted_storylet(state, catalog, rng, ["dramatic_twist"])
		if twist_card.is_empty():
			twist_card = StoryletEngineScript.pick_weighted_storylet(state, catalog, rng, ["politics", "unexpected"])
		state.event_rng_state = rng.state
		if not twist_card.is_empty():
			state.comfortable_streak_turns = 0
			state.storylet_cooldown_turns = STORYLET_COOLDOWN_TURNS
			return {
				"triggered": true,
				"zone": "comfort_twist",
				"campaign_heat": state.campaign_heat,
				"storylet": twist_card
			}

	# 3. Zone 3 — Intergenerational Scar Echoes in Era II & Era III
	if state.era >= 2 and (state.storylet_cooldown_turns == 0 or force_storylet):
		var eligible_scars: Array = StoryletEngineScript.get_eligible_storylets(state, catalog, ["intergenerational_scar"], true)
		if not eligible_scars.is_empty() and (force_storylet or rng.chance(0.65)):
			var scar_card: Dictionary = StoryletEngineScript.pick_weighted_storylet(state, catalog, rng, ["intergenerational_scar"])
			state.event_rng_state = rng.state
			if not scar_card.is_empty():
				state.storylet_cooldown_turns = STORYLET_COOLDOWN_TURNS + 1
				return {
					"triggered": true,
					"zone": "intergenerational_scar",
					"campaign_heat": state.campaign_heat,
					"storylet": scar_card
				}

	# 4. Zone 4 — Balanced Organic Flow (suppresses random 'unexpected' hits when heat is already >= 68!)
	if state.storylet_cooldown_turns > 0 and not force_storylet:
		state.event_rng_state = rng.state
		return {"triggered": false, "zone": "cooldown", "campaign_heat": state.campaign_heat}

	if not force_storylet and not rng.chance(NORMAL_STORYLET_PROB):
		state.event_rng_state = rng.state
		return {"triggered": false, "zone": "normal_quiet", "campaign_heat": state.campaign_heat}

	var families: Array = ["opportunity", "politics", "era_milestone"]
	if state.campaign_heat < 68.0:
		families.append("unexpected")

	var org_card: Dictionary = StoryletEngineScript.pick_weighted_storylet(state, catalog, rng, families)
	state.event_rng_state = rng.state
	if not org_card.is_empty():
		state.storylet_cooldown_turns = STORYLET_COOLDOWN_TURNS
		return {
			"triggered": true,
			"zone": "normal_storylet",
			"campaign_heat": state.campaign_heat,
			"storylet": org_card
		}

	return {"triggered": false, "zone": "none", "campaign_heat": state.campaign_heat}
