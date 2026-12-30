class_name IntelligenceSystem
extends RefCounted
## Serviço de inteligência nos dois modos (puro, determinístico e offline).
## O nível (0-100) vive em `espionage_level` do estado. Ele melhora o poder de fogo das tropas,
## deixa mais certas as estimativas sobre outros países e reduz o risco de exposição nos Bastidores.

const BASE_LEVEL: float = 20.0
const LEVEL_GAIN: float = 6.0
const FIREPOWER_PER_POINT: float = 0.0015
const MAX_UNCERTAINTY: float = 0.40
const MIN_UNCERTAINTY: float = 0.03
const STAFF_SHARE: float = 0.006


static func get_level(state: RefCounted) -> float:
	return clampf(float(state.espionage_level), 0.0, 100.0)


## Nível de partida (20) é neutro; investir até 100 rende +12% e abandonar o serviço custa -3%.
static func firepower_factor(level: float) -> float:
	return 1.0 + (clampf(level, 0.0, 100.0) - BASE_LEVEL) * FIREPOWER_PER_POINT


static func exposure_factor(level: float) -> float:
	return clampf(1.0 - (level - BASE_LEVEL) * 0.005, 0.60, 1.10)


static func get_investment_cost(state: RefCounted) -> float:
	return roundf(16.0 + maxf(0.0, get_level(state) - BASE_LEVEL) * 0.30)


static func get_staff(state: RefCounted) -> int:
	var fs: Dictionary = state.nation.get("force_structure", {}) as Dictionary
	var troops: float = float((fs.get("personnel", {}) as Dictionary).get("active_operational", 0))
	return maxi(100, roundi(troops * STAFF_SHARE * (0.5 + get_level(state) / 40.0) / 50.0) * 50)


static func invest(state: RefCounted) -> Dictionary:
	if state == null:
		return {"ok": false, "message": "Estado inválido."}
	if get_level(state) >= 100.0:
		return {"ok": false, "message": "O serviço de inteligência já está no nível máximo."}
	var cost: float = get_investment_cost(state)
	var nation: Dictionary = state.nation
	var treasury: float = float(nation.get("treasury", 0.0))
	if treasury < cost:
		return {"ok": false, "message": "Caixa insuficiente para ampliar a inteligência (custa $ %.0fM)." % cost}
	nation["treasury"] = roundf((treasury - cost) * 10.0) / 10.0
	state.espionage_level = clampf(get_level(state) + LEVEL_GAIN, 0.0, 100.0)
	return {
		"ok": true,
		"level": state.espionage_level,
		"cost": cost,
		"message": "Inteligência ampliada para o nível %.0f." % state.espionage_level
	}


## Faixa em que o valor real de outro país está. Quanto maior o nível, mais estreita.
## O desvio é fixo por país, para a faixa não ficar pulando a cada atualização de tela.
static func estimate_range(level: float, true_value: float, country_id: String) -> Dictionary:
	var unc: float = lerpf(MAX_UNCERTAINTY, MIN_UNCERTAINTY, clampf(level, 0.0, 100.0) / 100.0)
	var skew: float = float(absi(country_id.hash()) % 100) / 100.0
	return {
		"low": maxi(0, floori(true_value * (1.0 - unc * (0.5 + skew)))),
		"high": maxi(0, ceili(true_value * (1.0 + unc * (1.5 - skew)))),
		"uncertainty": unc
	}
