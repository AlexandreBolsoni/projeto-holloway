class_name LoadingScreen
extends Control
## Carregamento. Tela cheia ao começar um modo; aviso pequeno nas trocas rápidas, como a qualidade da imagem.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const BrandMarkScript = preload("res://scenes/ui/kit/brand_mark.gd")
const SceneBackdropScript = preload("res://scenes/ui/kit/scene_backdrop.gd")
const AmbientParticlesScript = preload("res://scenes/ui/kit/ambient_particles.gd")
const MiniLoaderScript = preload("res://scenes/ui/kit/mini_loader.gd")

const SCENES: Array[String] = ["ltank1", "lship1", "laircraft1"]
const BG: Color = Color("#120B04")
const LOGO_W: float = 190.0
const TIPS: Array[String] = [
	"Toda crise grave avisa dois turnos antes. Use esse tempo.",
	"Na oficina, os engenheiros dizem o que está sobrando e o que falta.",
	"Aprovação baixa para as fábricas. Cuide da saúde e do salário.",
	"Sem petróleo, os tanques não avançam. Confira o estoque antes da guerra.",
	"Um acordo assinado custa menos do que uma frente aberta."
]

var _full: Control
var _bg: TextureRect
var _bar_fill: ColorRect
var _bar_back: ColorRect
var _title: Label
var _logo: TextureRect
var _status: Label
var _tip: Label
var _popup: ColorRect
var _popup_card: PanelContainer
var _popup_title: Label
var _popup_detail: Label
var _popup_loader: Control
var _target: float = 0.0
var _shown: float = 0.0
var _scene_index: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_full()
	_build_popup()
	resized.connect(_layout)
	_layout()


func _build_full() -> void:
	_full = Control.new()
	_full.name = "FullLoading"
	_full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_full)
	_bg = SceneBackdropScript.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.call("param", "base_color", BG)
	_full.add_child(_bg)
	var p: Control = AmbientParticlesScript.new(0)
	p.name = "Particles"
	_full.add_child(p)
	_logo = BrandMarkScript.picture("logo_stacked_1", LOGO_W)
	_logo.name = "LoadingLogo"
	_full.add_child(_logo)
	_bar_back = Kit.rule(Color(1, 1, 1, 0.2), 3.0)
	_full.add_child(_bar_back)
	_bar_fill = Kit.rule(Color("#DDB04E"), 3.0)
	_full.add_child(_bar_fill)
	_title = Kit.label("", 44.0, Color("#EFE6CC"), Kit.font_menu())
	_title.name = "LoadingTitle"
	_full.add_child(_title)
	_status = Kit.label("", 16.0, Color("#D9CFB4"))
	_status.name = "LoadingStatus"
	_full.add_child(_status)
	_tip = Kit.label("", 16.0, Color("#D9CFB4"))
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_full.add_child(_tip)


func _build_popup() -> void:
	_popup = ColorRect.new()
	_popup.name = "SmallLoading"
	_popup.color = Color(0.024, 0.063, 0.059, 0.72)
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.visible = false
	add_child(_popup)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.add_child(center)
	_popup_card = PanelContainer.new()
	_popup_card.custom_minimum_size = Vector2(250.0, 272.0) * Kit.U
	center.add_child(_popup_card)
	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", Kit.px(8.0))
	_popup_card.add_child(col)
	_popup_loader = MiniLoaderScript.new(120.0)
	_popup_loader.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_popup_loader)
	_popup_title = Kit.label("", 24.0, Color.WHITE, Kit.font_menu())
	_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_popup_title)
	_popup_detail = Kit.label("", 15.0, Color.WHITE)
	_popup_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_popup_detail)


func _layout() -> void:
	if _bg == null or size.y < 100.0:
		return
	var h: float = size.y / Kit.U
	var w: float = size.x / Kit.U
	var base_y: float = h - 218.0
	var fit: float = minf(1.0, h / 844.0)
	var logo_top: float = 34.0 + HollowayThemeScript.get_safe_area_top_inset(size.y) / Kit.U
	_bg.call("place_image", Rect2((w - 390.0 * fit) * 0.5, (h - 844.0 * fit) * 0.35, 390.0 * fit, 844.0 * fit), 0.0 if fit >= 0.999 else 0.12)
	_bg.call("fades", BG, logo_top + 60.0, logo_top + LOGO_W * 0.911 + 110.0, h - 330.0, h - 125.0, 0.95, 0.94)
	_bg.call("glow", AmbientParticlesScript.COLORS[0], Rect2(30.0, 60.0, 330.0, 420.0), 0.0, 80.0, 0.12)
	(_full.get_node("Particles") as Control).call("set_area", Rect2(Vector2.ZERO, size))
	Kit.place(_logo, (w - LOGO_W) * 0.5, logo_top, LOGO_W, LOGO_W * 0.911)
	Kit.place(_bar_back, 30.0, base_y, w - 60.0, 3.0)
	_bar_fill.position = _bar_back.position
	Kit.place(_title, 30.0, base_y + 16.0, w - 60.0, 54.0)
	Kit.place(_status, 30.0, base_y + 70.0, w - 60.0, 26.0)
	Kit.place(_tip, 30.0, h - 100.0, w - 60.0, 64.0)
	_sync_bar()


## Abre a tela cheia. look: era da partida, ou o Modo Livre, para o metal da logo.
func open_full(title: String, status: String, scene: int = -1, look: int = 1) -> void:
	BrandMarkScript.set_asset(_logo, "logo_stacked_%d" % clampi(look, 1, BrandMarkScript.FREE_MODE_LOOK))
	_scene_index = scene if scene >= 0 else randi() % SCENES.size()
	_bg.call("set_image", "res://assets/menu/boot/%s.webp" % SCENES[_scene_index])
	_title.text = title
	_status.text = status
	_tip.text = TIPS[randi() % TIPS.size()]
	_target = 0.0
	_shown = 0.0
	_full.visible = true
	_popup.visible = false
	visible = true
	_sync_bar()


## Aviso pequeno por cima da tela atual, nas cores da era.
func open_small(title: String, detail: String, era: int = 1) -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var card: StyleBoxFlat = Kit.flat_box((pal["surface"] as Color), 28.0 if era == 2 else 4.0)
	card.set_content_margin_all(float(Kit.px(20.0)))
	_popup_card.add_theme_stylebox_override("panel", card)
	_popup_loader.call("set_colors", pal["accent"] as Color, pal["text_primary"] as Color)
	_popup_title.text = title
	_popup_title.add_theme_color_override("font_color", pal["text_primary"] as Color)
	_popup_detail.text = detail
	_popup_detail.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_full.visible = false
	_popup.visible = true
	visible = true


## Avanço real, de 0 a 1; a barra só anda para a frente.
func set_progress(ratio: float, status: String = "") -> void:
	_target = clampf(maxf(_target, ratio), 0.0, 1.0)
	if not status.is_empty():
		_status.text = status


func close() -> void:
	visible = false
	_popup.visible = false
	_bg.call("release")
	_logo.texture = null


func _process(delta: float) -> void:
	if not visible or not _full.visible:
		return
	_shown = move_toward(_shown, _target, delta * 2.4)
	_sync_bar()


func _sync_bar() -> void:
	_bar_fill.size = Vector2(_bar_back.size.x * _shown, _bar_back.size.y)
	_bg.call("param", "reveal", _shown)
