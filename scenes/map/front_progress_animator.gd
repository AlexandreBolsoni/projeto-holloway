class_name FrontProgressAnimator
extends RefCounted
## Suaviza o avanço das frentes no mapa. A simulação anda em passos semanais; aqui o valor exibido
## desliza até o valor real, para a ocupação ser vista acontecendo enquanto o relógio corre.
## Somente visual: nunca altera o estado da guerra.

const SETTLE_SECONDS: float = 1.1
const EPSILON: float = 0.0008
## Passo que conta como ritmo máximo; qualquer passo real aparece com ao menos MIN_TREND.
const FULL_TREND_STEP: float = 0.04
const MIN_TREND: float = 0.30

var _targets: Dictionary = {}
var _shown: Dictionary = {}
var _trends: Dictionary = {}


## Recebe {id da frente: progresso de -1 a +1}. Frente nova já nasce no valor real; frente encerrada sai.
func sync_targets(targets: Dictionary, snap: bool = false) -> void:
	var trends: Dictionary = {}
	for id_v: Variant in targets.keys():
		var step: float = float(targets[id_v]) - float(_targets.get(id_v, targets[id_v]))
		trends[id_v] = float(_trends.get(id_v, 0.0)) if step == 0.0 else signf(step) * clampf(absf(step) / FULL_TREND_STEP, MIN_TREND, 1.0)
	_trends = trends
	_targets = targets.duplicate()
	var kept: Dictionary = {}
	for id_v: Variant in _targets.keys():
		kept[id_v] = float(_targets[id_v]) if snap or not _shown.has(id_v) else float(_shown[id_v])
	_shown = kept


## Aproxima os valores exibidos dos reais. Retorna true quando algo mudou.
func advance(delta: float) -> bool:
	var changed: bool = false
	var weight: float = 1.0 - exp(-maxf(0.0, delta) / SETTLE_SECONDS)
	for id_v: Variant in _targets.keys():
		var goal: float = float(_targets[id_v])
		var now: float = float(_shown.get(id_v, goal))
		if now == goal:
			continue
		var nxt: float = lerpf(now, goal, weight)
		_shown[id_v] = goal if absf(goal - nxt) < EPSILON else nxt
		changed = true
	return changed


func get_shown(id: String, fallback: float = 0.0) -> float:
	return float(_shown.get(id, fallback))


## Ritmo do último movimento real da frente, de -1 (recuando) a +1 (avançando).
func get_trend(id: String) -> float:
	return float(_trends.get(id, 0.0))


func get_all_shown() -> Dictionary:
	return _shown
