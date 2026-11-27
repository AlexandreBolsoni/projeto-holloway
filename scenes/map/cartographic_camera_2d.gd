class_name CartographicCamera2D
extends Camera2D
## Câmera Cartográfica Edge-to-Edge:
## - Mantém proporção exata 2:1 (zoom uniforme Vector2(z, z), ZERO achatamento).
## - Calcula min_zoom dinamicamente pela altura da viewport para ocupar 100% de cima a baixo sem faixas vazias.

signal map_tapped(map_pixel: Vector2)

const MAP_SIZE: Vector2 = Vector2(2048.0, 1024.0)
const BASE_MAX_ZOOM: float = 4.40
const DRAG_THRESHOLD: float = 12.0

var target_pos: Vector2 = MAP_SIZE * 0.5
var target_zoom: float = 2.0
var _explicit_vp_size: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _press_pos: Vector2 = Vector2.ZERO
var _moved: bool = false
var _last_pinch: float = 0.0
var _mouse_down: bool = false


func _ready() -> void:
	enabled = true
	enforce_bounds_immediate()


func set_viewport_size_hint(vp_sz: Vector2) -> void:
	if vp_sz.x > 10.0 and vp_sz.y > 10.0:
		_explicit_vp_size = vp_sz
		enforce_bounds_immediate()


func get_effective_viewport_size() -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	if _explicit_vp_size.x > 10.0 and _explicit_vp_size.y > 10.0:
		if vp.x <= 10.0 or vp.y <= 10.0 or DisplayServer.get_name() == "headless":
			return _explicit_vp_size
	if vp.x <= 10.0 or vp.y <= 10.0:
		return Vector2(1080.0, 1920.0)
	return vp


func get_dynamic_min_zoom() -> float:
	var vp: Vector2 = get_effective_viewport_size()
	# Exact zoom so 1024px map height fills 100% of viewport height (and 2048px >= viewport width)
	return maxf(vp.y / MAP_SIZE.y, vp.x / MAP_SIZE.x) * 1.004


func get_dynamic_max_zoom() -> float:
	return maxf(BASE_MAX_ZOOM, get_dynamic_min_zoom() * 2.25)


func get_visible_map_rect() -> Rect2:
	var vp: Vector2 = get_effective_viewport_size()
	var z: float = maxf(0.1, zoom.x)
	var vis_sz: Vector2 = vp / z
	return Rect2(position - vis_sz * 0.5, vis_sz)


func enforce_bounds_immediate() -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom, min_z, max_z)
	zoom = Vector2(target_zoom, target_zoom)
	_clamp_target_for_zoom(target_zoom)
	position = target_pos


func _process(delta: float) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom, min_z, max_z)

	if zoom.x < min_z * 0.998:
		enforce_bounds_immediate()
		return

	var t: float = 1.0 - exp(-12.0 * delta)
	var next_z: float = clampf(lerpf(zoom.x, target_zoom, t), min_z, max_z)
	zoom = Vector2(next_z, next_z)
	_clamp_target_for_zoom(target_zoom)
	position = _clamp_pos_for_zoom(position.lerp(target_pos, t), next_z)


func focus_pixel(px: Vector2, new_zoom: float = -1.0, immediate: bool = false) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	if new_zoom > 0.0:
		target_zoom = clampf(maxf(new_zoom, min_z * 1.04), min_z, max_z)
	else:
		target_zoom = clampf(target_zoom, min_z, max_z)
	target_pos = px
	_clamp_target_for_zoom(target_zoom)
	if immediate:
		zoom = Vector2(target_zoom, target_zoom)
		position = _clamp_pos_for_zoom(target_pos, target_zoom)


func step_zoom(factor_delta: float) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom - factor_delta * 0.24, min_z, max_z)
	_clamp_target_for_zoom(target_zoom)


func handle_input(event: InputEvent, local_pos: Vector2) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_press_pos = st.position
				_moved = false
			elif _touches.size() == 2:
				_moved = true
				_last_pinch = _pinch_dist()
		else:
			var single_tap: bool = (_touches.size() == 1 and not _moved)
			_touches.erase(st.index)
			if single_tap:
				map_tapped.emit(_screen_to_map(st.position))
			if _touches.size() < 2:
				_last_pinch = 0.0
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			if sd.position.distance_to(_press_pos) > DRAG_THRESHOLD:
				_moved = true
			target_pos -= sd.relative / maxf(0.1, zoom.x)
			_clamp_target_for_zoom(target_zoom)
		elif _touches.size() >= 2:
			_moved = true
			var d: float = _pinch_dist()
			if _last_pinch > 0.0 and d > 0.0:
				target_zoom = clampf(target_zoom * (d / _last_pinch), min_z, max_z)
				_clamp_target_for_zoom(target_zoom)
			_last_pinch = d
	elif _touches.is_empty() and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_zoom = clampf(target_zoom * 1.14, min_z, max_z)
			_clamp_target_for_zoom(target_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_zoom = clampf(target_zoom / 1.14, min_z, max_z)
			_clamp_target_for_zoom(target_zoom)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_down = true
				_moved = false
				_press_pos = local_pos
			else:
				if _mouse_down and not _moved:
					map_tapped.emit(_screen_to_map(local_pos))
				_mouse_down = false
	elif _touches.is_empty() and _mouse_down and event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if local_pos.distance_to(_press_pos) > DRAG_THRESHOLD:
			_moved = true
		target_pos -= mm.relative / maxf(0.1, zoom.x)
		_clamp_target_for_zoom(target_zoom)


func _screen_to_map(vp_pos: Vector2) -> Vector2:
	var vp_size: Vector2 = get_effective_viewport_size()
	return position + (vp_pos - vp_size * 0.5) / maxf(0.1, zoom.x)


func _pinch_dist() -> float:
	var k: Array = _touches.keys()
	return (_touches[k[0]] as Vector2).distance_to(_touches[k[1]] as Vector2) if k.size() >= 2 else 0.0


func _clamp_pos_for_zoom(pos: Vector2, z: float) -> Vector2:
	var vp: Vector2 = get_effective_viewport_size()
	var half_vis: Vector2 = (vp * 0.5) / maxf(0.1, z)
	var min_x: float = minf(MAP_SIZE.x * 0.5, half_vis.x)
	var max_x: float = maxf(MAP_SIZE.x * 0.5, MAP_SIZE.x - half_vis.x)
	var min_y: float = minf(MAP_SIZE.y * 0.5, half_vis.y)
	var max_y: float = maxf(MAP_SIZE.y * 0.5, MAP_SIZE.y - half_vis.y)
	return Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))


func _clamp_target_for_zoom(z: float) -> void:
	target_pos = _clamp_pos_for_zoom(target_pos, z)
