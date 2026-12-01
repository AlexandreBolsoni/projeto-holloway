class_name CartographicCamera2D
extends Camera2D
## Câmera Cartográfica Edge-to-Edge Livre (Norte/Sul/Leste/Oeste):
## - Mantém proporção exata 2:1 (zoom uniforme Vector2(z, z), ZERO achatamento).
## - Desbloqueia arrasto vertical completo compensando TopHud e gaveta inferior (MapTab/BottomNav),
##   permitindo trazer países do Norte para baixo do TopHud e do Sul para cima da gaveta em qualquer zoom.
## - Emite camera_updated() no fim exato do movimento no mesmo frame para ancoragem 1:1 do 3D.

signal map_tapped(map_pixel: Vector2)
signal map_drag_started()
signal camera_updated(cam_pos: Vector2, cam_zoom: float, vp_size: Vector2)

const MAP_SIZE: Vector2 = Vector2(2048.0, 1024.0)
const BASE_MAX_ZOOM: float = 4.60
const DRAG_THRESHOLD: float = 12.0

var target_pos: Vector2 = MAP_SIZE * 0.5
var target_zoom: float = 2.0
var pan_top_margin_px: float = 164.0
var pan_bottom_margin_px: float = 420.0

var _explicit_vp_size: Vector2 = Vector2.ZERO
var _touches: Dictionary = {}
var _press_pos: Vector2 = Vector2.ZERO
var _moved: bool = false
var _drag_notified: bool = false
var _last_pinch: float = 0.0
var _mouse_down: bool = false
var _last_touch_ms: int = 0


func is_user_dragging() -> bool:
	return (not _touches.is_empty()) or _mouse_down


func reset_input_state() -> void:
	_touches.clear()
	_mouse_down = false
	_moved = false
	_drag_notified = false
	_last_pinch = 0.0


func _ready() -> void:
	enabled = true
	enforce_bounds_immediate()


func set_viewport_size_hint(vp_sz: Vector2) -> void:
	if vp_sz.x > 10.0 and vp_sz.y > 10.0:
		_explicit_vp_size = vp_sz
		enforce_bounds_immediate()


func set_ui_pan_margins(top_px: float, bottom_px: float) -> void:
	pan_top_margin_px = clampf(top_px, 0.0, 480.0)
	pan_bottom_margin_px = clampf(bottom_px, 0.0, 900.0)
	_clamp_target_for_zoom(target_zoom)
	position = _clamp_pos_for_zoom(position, zoom.x)
	_emit_camera_updated()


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
	# Panoramic min_zoom calibrated to the open map band so continents fit comfortably while allowing full vertical pan
	var usable_h: float = maxf(480.0, vp.y - minf(vp.y * 0.24, pan_top_margin_px + pan_bottom_margin_px * 0.45))
	return maxf(usable_h / MAP_SIZE.y, vp.x / MAP_SIZE.x) * 1.004


func get_dynamic_max_zoom() -> float:
	return maxf(BASE_MAX_ZOOM, get_dynamic_min_zoom() * 2.65)


func get_visible_map_rect() -> Rect2:
	var vp: Vector2 = get_effective_viewport_size()
	var z: float = maxf(0.1, zoom.x)
	var vis_sz: Vector2 = vp / z
	return Rect2(position - vis_sz * 0.5, vis_sz)


func get_vertical_pan_bounds(z: float = -1.0) -> Vector2:
	var eff_z: float = zoom.x if z <= 0.0 else z
	var vp: Vector2 = get_effective_viewport_size()
	var half_vis_y: float = (vp.y * 0.5) / maxf(0.1, eff_z)
	var top_pad_map: float = pan_top_margin_px / maxf(0.1, eff_z)
	var bot_pad_map: float = pan_bottom_margin_px / maxf(0.1, eff_z)
	var raw_min_y: float = half_vis_y - top_pad_map
	var raw_max_y: float = (MAP_SIZE.y - half_vis_y) + bot_pad_map
	if raw_min_y > raw_max_y:
		var mid_y: float = (raw_min_y + raw_max_y) * 0.5
		return Vector2(mid_y, mid_y)
	return Vector2(raw_min_y, raw_max_y)


func enforce_bounds_immediate() -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom, min_z, max_z)
	zoom = Vector2(target_zoom, target_zoom)
	_clamp_target_for_zoom(target_zoom)
	position = _clamp_pos_for_zoom(target_pos, target_zoom)
	_emit_camera_updated()


func _process(delta: float) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom, min_z, max_z)

	if zoom.x < min_z * 0.998:
		enforce_bounds_immediate()
		return

	# While the user's finger or mouse is actively dragging, position is tracked 1:1 in handle_input:
	# skip position lerp so _process never fights finger movement or causes jitter/tremida!
	if is_user_dragging():
		_emit_camera_updated()
		return

	var pos_diff_sq: float = position.distance_squared_to(target_pos)
	var zoom_diff: float = absf(zoom.x - target_zoom)
	if pos_diff_sq < 0.0004 and zoom_diff < 0.0002:
		if position != target_pos or zoom.x != target_zoom:
			zoom = Vector2(target_zoom, target_zoom)
			position = _clamp_pos_for_zoom(target_pos, target_zoom)
			_emit_camera_updated()
		return

	# Snappier finger follow (18.0) so focus/zoom easing feels crisp and zero-lag
	var t: float = 1.0 - exp(-18.0 * delta)
	var next_z: float = clampf(lerpf(zoom.x, target_zoom, t), min_z, max_z)
	zoom = Vector2(next_z, next_z)
	_clamp_target_for_zoom(target_zoom)
	position = _clamp_pos_for_zoom(position.lerp(target_pos, t), next_z)
	_emit_camera_updated()


func focus_pixel(px: Vector2, new_zoom: float = -1.0, immediate: bool = false) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	if new_zoom > 0.0:
		target_zoom = clampf(maxf(new_zoom, min_z * 1.04), min_z, max_z)
	else:
		target_zoom = clampf(target_zoom, min_z, max_z)
	# Center the target country nicely inside the visible band between TopHud and MapTab
	var y_bias_px: float = (pan_bottom_margin_px - pan_top_margin_px) * 0.24
	target_pos = Vector2(px.x, px.y + y_bias_px / maxf(0.1, target_zoom))
	_clamp_target_for_zoom(target_zoom)
	if immediate:
		zoom = Vector2(target_zoom, target_zoom)
		position = _clamp_pos_for_zoom(target_pos, target_zoom)
	_emit_camera_updated()


func step_zoom(factor_delta: float) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()
	target_zoom = clampf(target_zoom - factor_delta * 0.24, min_z, max_z)
	_clamp_target_for_zoom(target_zoom)
	_emit_camera_updated()


func handle_input(event: InputEvent, local_pos: Vector2) -> void:
	var min_z: float = get_dynamic_min_zoom()
	var max_z: float = get_dynamic_max_zoom()

	if event is InputEventScreenTouch:
		_last_touch_ms = Time.get_ticks_msec()
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_press_pos = st.position
				_moved = false
				_drag_notified = false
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
		# Protege contra eventos de hover/arrasto órfãos em emuladores Android sem toque pressionado ativo!
		if not _touches.has(sd.index):
			return
		_last_touch_ms = Time.get_ticks_msec()
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			if sd.position.distance_to(_press_pos) > DRAG_THRESHOLD:
				_moved = true
				if not _drag_notified:
					_drag_notified = true
					map_drag_started.emit()
			var delta_map: Vector2 = sd.relative / maxf(0.1, zoom.x)
			# Immediate 1:1 tracking under finger: position and target_pos stay strictly identical!
			position = _clamp_pos_for_zoom(position - delta_map, zoom.x)
			target_pos = position
			_emit_camera_updated()
		elif _touches.size() >= 2:
			_moved = true
			var d: float = _pinch_dist()
			if _last_pinch > 0.0 and d > 0.0:
				target_zoom = clampf(target_zoom * (d / _last_pinch), min_z, max_z)
				zoom = Vector2(target_zoom, target_zoom)
				position = _clamp_pos_for_zoom(position, target_zoom)
				target_pos = position
				_emit_camera_updated()
			_last_pinch = d
	elif _touches.is_empty() and (Time.get_ticks_msec() - _last_touch_ms > 220) and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			target_zoom = clampf(target_zoom * 1.14, min_z, max_z)
			_clamp_target_for_zoom(target_zoom)
			_emit_camera_updated()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			target_zoom = clampf(target_zoom / 1.14, min_z, max_z)
			_clamp_target_for_zoom(target_zoom)
			_emit_camera_updated()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_down = true
				_moved = false
				_drag_notified = false
				_press_pos = local_pos
			else:
				if _mouse_down and not _moved:
					map_tapped.emit(_screen_to_map(local_pos))
				_mouse_down = false
	elif _touches.is_empty() and (Time.get_ticks_msec() - _last_touch_ms > 220) and event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		# Nunca arrastar ao passar o mouse sem botão esquerdo pressionado (corrige hover em emuladores!)
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_mouse_down = false
			return
		if not _mouse_down:
			return
		if local_pos.distance_to(_press_pos) > DRAG_THRESHOLD:
			_moved = true
			if not _drag_notified:
				_drag_notified = true
				map_drag_started.emit()
		var delta_m: Vector2 = mm.relative / maxf(0.1, zoom.x)
		position = _clamp_pos_for_zoom(position - delta_m, zoom.x)
		target_pos = position
		_emit_camera_updated()


func _emit_camera_updated() -> void:
	# Flush Camera2D's internal viewport transform immediately so 2D map, 3D units & labels stay 100% frame-locked!
	force_update_scroll()
	camera_updated.emit(position, maxf(0.1, zoom.x), get_effective_viewport_size())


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
	var y_bounds: Vector2 = get_vertical_pan_bounds(z)
	return Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, y_bounds.x, y_bounds.y))


func _clamp_target_for_zoom(z: float) -> void:
	target_pos = _clamp_pos_for_zoom(target_pos, z)
