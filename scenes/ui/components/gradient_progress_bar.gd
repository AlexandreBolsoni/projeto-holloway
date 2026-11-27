class_name GradientProgressBar
extends Control
## Barra de progresso contínua em formato de cápsula arredondada com GradientTexture2D + Shader SDF.
## Substitui 100% das barras segmentadas com degradê fluido, brilho sutil e Tween suave.

const CapsuleShader = preload("res://scenes/ui/components/gradient_capsule.gdshader")

const PRESETS: Dictionary = {
	"emerald": [Color("#235D44"), Color("#6CA37C")],
	"cyan": [Color("#1E5263"), Color("#3CCEE8")],
	"gold": [Color("#7D5E24"), Color("#E2BC64")],
	"amber": [Color("#8A4A1C"), Color("#E89646")],
	"coral": [Color("#6B242B"), Color("#DF5A5A")],
	"indigo": [Color("#363E7D"), Color("#7B89F4")]
}

var min_value: float = 0.0
var max_value: float = 100.0
var value: float = 50.0:
	set(v):
		value = v
		_displayed_value = v
		_sync_shader()

var marker_ratio: float = -1.0:
	set(m):
		marker_ratio = m
		_sync_shader()

var color_start: Color = Color("#7D5E24")
var color_end: Color = Color("#E2BC64")

var _displayed_value: float = 50.0
var _surface: ColorRect
var _mat: ShaderMaterial
var _grad: Gradient
var _grad_tex: GradientTexture2D
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0.0, 20.0)
	_build_internal()


func _ready() -> void:
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_on_resized()


func _build_internal() -> void:
	if _surface != null:
		return
	_grad = Gradient.new()
	_grad.set_color(0, color_start)
	_grad.set_color(1, color_end)

	_grad_tex = GradientTexture2D.new()
	_grad_tex.gradient = _grad
	_grad_tex.width = 128
	_grad_tex.height = 4
	_grad_tex.fill = GradientTexture2D.FILL_LINEAR
	_grad_tex.fill_from = Vector2(0.0, 0.5)
	_grad_tex.fill_to = Vector2(1.0, 0.5)

	_mat = ShaderMaterial.new()
	_mat.shader = CapsuleShader
	_mat.set_shader_parameter("grad_tex", _grad_tex)

	_surface = ColorRect.new()
	_surface.name = "CapsuleSurface"
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.material = _mat
	add_child(_surface)
	_sync_shader()


func setup(
	p_val: float,
	p_max: float = 100.0,
	preset_or_color: Variant = "gold",
	p_marker_ratio: float = -1.0,
	p_height: float = 20.0
) -> GradientProgressBar:
	_build_internal()
	min_value = 0.0
	max_value = maxf(0.001, p_max)
	custom_minimum_size = Vector2(0.0, clampf(p_height, 14.0, 36.0))
	set_gradient_style(preset_or_color)
	marker_ratio = p_marker_ratio
	value = p_val
	_on_resized()
	return self


func set_gradient_style(preset_or_color: Variant) -> void:
	_build_internal()
	if typeof(preset_or_color) == TYPE_STRING:
		var key: String = str(preset_or_color).to_lower()
		var pair: Array = PRESETS.get(key, PRESETS["gold"]) as Array
		color_start = pair[0] as Color
		color_end = pair[1] as Color
	elif typeof(preset_or_color) == TYPE_COLOR:
		var end_c: Color = preset_or_color as Color
		color_start = end_c.darkened(0.42)
		color_end = end_c.lightened(0.08)
	elif typeof(preset_or_color) == TYPE_ARRAY and (preset_or_color as Array).size() >= 2:
		var arr: Array = preset_or_color as Array
		color_start = arr[0] as Color
		color_end = arr[1] as Color

	_grad.set_color(0, color_start)
	_grad.set_color(1, color_end)
	_sync_shader()


func animate_to(new_val: float, duration: float = 0.25) -> void:
	var prev_disp: float = _displayed_value
	value = new_val
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or duration <= 0.01:
		_displayed_value = new_val
		_sync_shader()
		return
	_displayed_value = prev_disp
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_displayed_step, prev_disp, new_val, duration)


func _set_displayed_step(v: float) -> void:
	_displayed_value = v
	_sync_shader()


func _on_resized() -> void:
	if _mat == null:
		return
	var eff_size: Vector2 = Vector2(
		maxf(size.x, maxf(custom_minimum_size.x, 120.0)),
		maxf(size.y, maxf(custom_minimum_size.y, 18.0))
	)
	_mat.set_shader_parameter("rect_size", eff_size)


func _sync_shader() -> void:
	if _mat == null:
		return
	var span: float = maxf(0.001, max_value - min_value)
	var ratio: float = clampf((_displayed_value - min_value) / span, 0.0, 1.0)
	_mat.set_shader_parameter("fill_ratio", ratio)
	_mat.set_shader_parameter("marker_ratio", marker_ratio)
