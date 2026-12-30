class_name MapZoomDetailController
extends RefCounted
## Controlador Determinístico de Zoom-Reveal com Histerese Canônica (Seção 10.1 v1.7.2):
## - Projeção exata sob Camera3D.PROJECTION_ORTHOGONAL + KEEP_HEIGHT:
##     projected_px_logical = 100.0 * d_world * cam_zoom
## - Limiares únicos: Macro <-> Regional [22.0 / 19.0 px], Regional <-> Tático [40.0 / 35.0 px].
## - Inicialização conservadora dentro da banda de histerese (sem histórico prévio).
## - 6 gatilhos reativos: cam_zoom, viewport_size, orientation/aspect, facility_scale, perf_tier, internal_3d_res.

const STAGE_UNSET: int = -1
const STAGE_MACRO: int = 0
const STAGE_REGIONAL: int = 1
const STAGE_TACTICAL: int = 2

const ENTER_REGIONAL_PX: float = 22.0
const EXIT_REGIONAL_PX: float = 19.0
const ENTER_TACTICAL_PX: float = 40.0
const EXIT_TACTICAL_PX: float = 35.0

var _entries: Array = [] # [{ "root": Node3D, "regional": Node3D, "tactical": Node3D, "d_world": float, "is_player": bool, "stage": int }]
var _last_zoom: float = -1.0
var _last_vp_size: Vector2 = Vector2.ZERO
var _last_aspect: float = -1.0
var _perf_tier: String = "balanced"
var _internal_3d_scale: float = 1.0
var _stretch_shrink: int = 2
var _dirty: bool = true
var _evaluations_count: int = 0


static func compute_projected_px_logical(d_world: float, cam_zoom: float) -> float:
	return 100.0 * maxf(0.0, d_world) * maxf(0.05, cam_zoom)


static func get_stage_cap_for_tier(tier: String, is_player: bool) -> int:
	if tier == "ultra_light":
		return STAGE_REGIONAL
	if tier == "eco":
		return STAGE_TACTICAL if is_player else STAGE_REGIONAL
	return STAGE_TACTICAL


static func evaluate_stage(prev_stage: int, projected_px: float, stage_cap: int) -> int:
	var raw_stage: int = STAGE_MACRO
	if prev_stage == STAGE_UNSET:
		# Regra conservadora determinística na inicialização (dentro de [19,22) fica MACRO; [35,40) fica REGIONAL)
		if projected_px >= ENTER_TACTICAL_PX:
			raw_stage = STAGE_TACTICAL
		elif projected_px >= ENTER_REGIONAL_PX:
			raw_stage = STAGE_REGIONAL
		else:
			raw_stage = STAGE_MACRO
	elif prev_stage == STAGE_MACRO:
		if projected_px >= ENTER_TACTICAL_PX:
			raw_stage = STAGE_TACTICAL
		elif projected_px >= ENTER_REGIONAL_PX:
			raw_stage = STAGE_REGIONAL
		else:
			raw_stage = STAGE_MACRO
	elif prev_stage == STAGE_REGIONAL:
		if projected_px >= ENTER_TACTICAL_PX:
			raw_stage = STAGE_TACTICAL
		elif projected_px <= EXIT_REGIONAL_PX:
			raw_stage = STAGE_MACRO
		else:
			raw_stage = STAGE_REGIONAL
	else: # STAGE_TACTICAL
		if projected_px <= EXIT_REGIONAL_PX:
			raw_stage = STAGE_MACRO
		elif projected_px <= EXIT_TACTICAL_PX:
			raw_stage = STAGE_REGIONAL
		else:
			raw_stage = STAGE_TACTICAL
	return mini(raw_stage, stage_cap)


func clear() -> void:
	_entries.clear()
	_dirty = true


func register_facility(root: Node3D, d_world: float, is_player: bool = false) -> void:
	if root == null:
		return
	var reg_n: Node3D = root.get_node_or_null("RegionalLayer") as Node3D
	var tac_n: Node3D = root.get_node_or_null("TacticalLayer") as Node3D
	_entries.append({
		"root": root,
		"regional": reg_n,
		"tactical": tac_n,
		"d_world": maxf(0.02, d_world),
		"is_player": is_player,
		"stage": STAGE_UNSET
	})
	_dirty = true


## Gatilho 1, 2 e 3: Zoom da câmera + Tamanho do Viewport + Orientação/Proporção (9:16 <-> 9:20)
func sync_camera_and_viewport(cam_zoom: float, vp_size: Vector2) -> void:
	var aspect: float = vp_size.x / maxf(1.0, vp_size.y)
	var zoom_changed: bool = absf(cam_zoom - _last_zoom) > 0.015
	var vp_changed: bool = _last_vp_size.distance_to(vp_size) > 1.0
	var aspect_changed: bool = absf(aspect - _last_aspect) > 0.005
	if not _dirty and not zoom_changed and not vp_changed and not aspect_changed:
		return
	_last_zoom = cam_zoom
	_last_vp_size = vp_size
	_last_aspect = aspect
	_evaluate_all()


## Gatilho 4: Alteração de escala de modelo
func notify_facility_scale_changed(root: Node3D, new_d_world: float) -> void:
	for i: int in range(_entries.size()):
		var e: Dictionary = _entries[i] as Dictionary
		if e["root"] == root:
			e["d_world"] = maxf(0.02, new_d_world)
			_entries[i] = e
			_dirty = true
			break
	if _dirty and _last_zoom > 0.0:
		_evaluate_all()


## Gatilho 5: Alteração do perfil de desempenho (manual ou governador dinâmico)
func notify_performance_tier_changed(new_tier: String) -> void:
	if _perf_tier == new_tier:
		return
	_perf_tier = new_tier
	_dirty = true
	if _last_zoom > 0.0:
		_evaluate_all()


## Gatilho 6: Alteração da resolução interna 3D (scaling_3d_scale / stretch_shrink)
func notify_internal_3d_resolution_changed(scale_3d: float, stretch_shrink: int) -> void:
	if absf(scale_3d - _internal_3d_scale) < 0.01 and stretch_shrink == _stretch_shrink:
		return
	_internal_3d_scale = scale_3d
	_stretch_shrink = maxi(1, stretch_shrink)
	_dirty = true
	if _last_zoom > 0.0:
		_evaluate_all()


func get_debug_stats() -> Dictionary:
	var counts: Dictionary = {"macro": 0, "regional": 0, "tactical": 0}
	for e_v: Variant in _entries:
		var stg: int = int((e_v as Dictionary)["stage"])
		if stg == STAGE_TACTICAL:
			counts["tactical"] = int(counts["tactical"]) + 1
		elif stg == STAGE_REGIONAL:
			counts["regional"] = int(counts["regional"]) + 1
		else:
			counts["macro"] = int(counts["macro"]) + 1
	return {
		"registered": _entries.size(),
		"evaluations": _evaluations_count,
		"tier": _perf_tier,
		"last_zoom": _last_zoom,
		"counts": counts
	}


func _evaluate_all() -> void:
	_dirty = false
	_evaluations_count += 1
	var eff_zoom: float = maxf(0.1, _last_zoom)
	for i: int in range(_entries.size()):
		var e: Dictionary = _entries[i] as Dictionary
		var root_n: Node3D = e["root"] as Node3D
		if root_n == null or not is_instance_valid(root_n):
			continue
		var p_px: float = compute_projected_px_logical(float(e["d_world"]), eff_zoom)
		var cap: int = get_stage_cap_for_tier(_perf_tier, bool(e["is_player"]))
		var nxt_stage: int = evaluate_stage(int(e["stage"]), p_px, cap)
		if nxt_stage != int(e["stage"]):
			e["stage"] = nxt_stage
			_entries[i] = e
			var reg_n: Node3D = e["regional"] as Node3D
			var tac_n: Node3D = e["tactical"] as Node3D
			if reg_n != null and is_instance_valid(reg_n):
				reg_n.visible = (nxt_stage >= STAGE_REGIONAL)
			if tac_n != null and is_instance_valid(tac_n):
				tac_n.visible = (nxt_stage >= STAGE_TACTICAL)
