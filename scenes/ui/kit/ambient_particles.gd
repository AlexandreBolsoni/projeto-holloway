class_name AmbientParticles
extends Control
## Brasas (0), neve (1) e faíscas (2) que passam pela frente das cenas dos menus.

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const COLORS: Array[Color] = [Color("#FFB04A"), Color("#DFF5EE"), Color("#7FE3FF")]
const DRIFT: Array[Vector2] = [Vector2(5.0, -60.0), Vector2(-6.6, 60.0), Vector2(34.0, -13.0)]

static var _dot: GradientTexture2D

var kind: int = 0
var area: Rect2 = Rect2()
var _emitters: Array[CPUParticles2D] = []


func _init(p_kind: int = 0) -> void:
	kind = clampi(p_kind, 0, 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_emitters.append(_make(30, 2.2, 0.8, 9.0, 1.0))
	_emitters.append(_make(9, 7.0, 0.36, 13.0, 0.64))
	visibility_changed.connect(_sync_emitting)


static func _dot_texture() -> Texture2D:
	if _dot == null:
		var g: Gradient = Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
	return _dot


func _make(count: int, dot_size: float, alpha: float, life: float, speed: float) -> CPUParticles2D:
	var p: CPUParticles2D = CPUParticles2D.new()
	p.texture = _dot_texture()
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.gravity = Vector2.ZERO
	var v: Vector2 = DRIFT[kind] * Kit.U * speed
	p.direction = v.normalized()
	p.spread = 6.0
	p.initial_velocity_min = v.length() * 0.75
	p.initial_velocity_max = v.length() * 1.2
	p.scale_amount_min = dot_size * Kit.U * 1.5 / 32.0 * 0.7
	p.scale_amount_max = dot_size * Kit.U * 1.5 / 32.0 * 1.3
	p.color = Color(COLORS[kind], alpha)
	var ramp: Gradient = Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	add_child(p)
	return p


## Área em pixels onde os pontos nascem.
func set_area(rect: Rect2) -> void:
	area = rect
	for p: CPUParticles2D in _emitters:
		p.position = rect.get_center()
		p.emission_rect_extents = rect.size * 0.5


func _sync_emitting() -> void:
	for p: CPUParticles2D in _emitters:
		p.emitting = is_visible_in_tree()
