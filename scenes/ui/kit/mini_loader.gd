class_name MiniLoader
extends Control
## Carregador pequeno: um círculo gira enquanto o tanque, o avião e o navio se preenchem um depois do outro.

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const ICONS: Array[String] = ["forca_tanques", "forca_avioes", "forca_navios"]
const STEP_SEC: float = 2.0
const TURN_SEC: float = 1.3

var accent: Color = Color("#DDB04E")
var ink: Color = Color("#EFE6CC")
var _time: float = 0.0


func _init(diameter_units: float = 90.0) -> void:
	custom_minimum_size = Vector2.ONE * float(Kit.px(diameter_units))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_text = "Carregando"


func set_colors(p_accent: Color, p_ink: Color) -> void:
	accent = p_accent
	ink = p_ink
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var d: float = minf(size.x, size.y)
	var c: Vector2 = size * 0.5
	var w: float = maxf(Kit.U * 3.0, d / 26.0)
	var r: float = (d - w) * 0.5
	draw_arc(c, r, 0.0, TAU, 64, Color(ink, 0.14), w, true)
	var a: float = _time / TURN_SEC * TAU
	draw_arc(c, r, a, a + TAU * 0.28, 24, accent, w, true)
	var idx: int = int(_time / STEP_SEC) % ICONS.size()
	var tex: Texture2D = ResourceCacheScript.get_texture(Kit.ICON_DIR + ICONS[idx] + ".svg")
	if tex == null:
		return
	var t: float = fmod(_time, STEP_SEC)
	var fade: float = clampf(minf(t / 0.2, (STEP_SEC - t) / 0.2), 0.0, 1.0)
	var fill: float = clampf((t - 0.25) / 1.35, 0.0, 1.0)
	var k: float = d * 0.5
	var box: Rect2 = Rect2(c - Vector2.ONE * k * 0.5, Vector2.ONE * k)
	draw_texture_rect(tex, box, false, Color(ink, 0.28 * fade))
	var ts: Vector2 = tex.get_size()
	draw_texture_rect_region(tex, Rect2(box.position, Vector2(k * fill, k)), Rect2(0.0, 0.0, ts.x * fill, ts.y), Color(ink, fade))
