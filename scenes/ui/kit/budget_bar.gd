class_name BudgetBar
extends Control
## Orçamento em uma barra só. Arrastar a divisa entre duas áreas passa dinheiro de uma para a outra.

signal changed(parts: Dictionary)

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")

const STEP: int = 5
const MIN_PART: int = 5
const MAX_PART: int = 70
const BAR: float = 30.0

var keys: Array[String] = ["defense", "industry", "health", "science"]
var labels: Array[String] = ["Defesa", "Indústria", "Saúde", "Ciência"]
var parts: Dictionary = {}
var _colors: Array[Color] = []
var _kit: RefCounted
var _drag: int = -1
var _before: Dictionary = {}


func setup(p_kit: RefCounted, p_parts: Dictionary) -> Control:
	_kit = p_kit
	parts = p_parts.duplicate()
	custom_minimum_size = Vector2(0.0, float(Kit.px(86.0)))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	match int(_kit.era):
		1: _colors = [Color("#EFE6CC"), Color("#DDB04E"), Color("#7F8E5A"), Color("#A95F49")]
		2: _colors = [Color("#F0924A"), Color("#8FC3B4"), Color("#F2EEE4"), Color("#4F8179")]
		_: _colors = [Color("#55D3EA"), Color("#4B7BE0"), Color("#DCE7F5"), Color("#2E4F86")]
	return self


func _edge(i: int) -> float:
	var total: int = 0
	for k: int in range(i + 1):
		total += int(parts.get(keys[k], 25))
	return size.x * float(total) / 100.0


func _draw() -> void:
	if _kit == null:
		return
	var body_f: Font = get_theme_default_font()
	var small: int = Kit.px(13.0)
	var gap_px: float = 3.0 * Kit.U
	var x: float = 0.0
	for i: int in range(keys.size()):
		var pct: int = int(parts.get(keys[i], 25))
		var x1: float = _edge(i)
		var box: StyleBoxFlat = Kit.flat_box(_colors[i], 8.0 if _kit.era == 2 else (2.0 if _kit.era == 3 else 0.0))
		draw_style_box(box, Rect2(x, 0.0, x1 - x - (gap_px if i < 3 else 0.0), BAR * Kit.U))
		var room: float = x1 - x - 4.0
		var name_w: float = body_f.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		if name_w <= room or i == 3:
			draw_string(body_f, Vector2(minf(x, size.x - name_w), (BAR + 21.0) * Kit.U), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, small, _kit.muted)
		else:
			draw_string(body_f, Vector2(x, (BAR + 21.0) * Kit.U), labels[i].substr(0, 3), HORIZONTAL_ALIGNMENT_LEFT, -1, small, _kit.muted)
		draw_string(_kit.bold, Vector2(x if i < 3 else minf(x, size.x - name_w), (BAR + 39.0) * Kit.U), "%d%%" % pct, HORIZONTAL_ALIGNMENT_LEFT, -1, small, _kit.ink)
		x = x1
	# Pegadores das três divisas
	for d: int in range(3):
		var cx: float = _edge(d) - gap_px * 0.5
		var on: bool = d == _drag
		var w: float = (5.0 if on else 3.0) * Kit.U
		draw_style_box(Kit.flat_box(_kit.ink, 99.0), Rect2(cx - w * 0.5, -4.0 * Kit.U, w, (BAR + 8.0) * Kit.U))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			_grab(mb.position)
		else:
			_release()
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_grab(st.position)
		else:
			_release()
	elif _drag >= 0 and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		move_edge(_drag, event.position.x)
		accept_event()


func _grab(at: Vector2) -> void:
	if at.y > (BAR + 14.0) * Kit.U:
		return
	var best: float = 30.0 * Kit.U
	_drag = -1
	for d: int in range(3):
		var dist: float = absf(at.x - _edge(d))
		if dist < best:
			best = dist
			_drag = d
	if _drag >= 0:
		_before = parts.duplicate()
		accept_event()
	queue_redraw()


func _release() -> void:
	if _drag < 0:
		return
	_drag = -1
	queue_redraw()
	accept_event()
	if parts != _before:
		changed.emit(parts.duplicate())


## Leva a divisa para a posição x, em passos de 5%, sem deixar nenhuma área abaixo do mínimo.
func move_edge(edge: int, x: float) -> void:
	var start: int = 0
	for k: int in range(edge):
		start += int(parts[keys[k]])
	var a: String = keys[edge]
	var b: String = keys[edge + 1]
	var pair: int = int(parts[a]) + int(parts[b])
	var want: int = roundi((clampf(x / maxf(1.0, size.x), 0.0, 1.0) * 100.0 - float(start)) / float(STEP)) * STEP
	want = clampi(want, maxi(MIN_PART, pair - MAX_PART), mini(MAX_PART, pair - MIN_PART))
	if want != int(parts[a]):
		parts[a] = want
		parts[b] = pair - want
		queue_redraw()
