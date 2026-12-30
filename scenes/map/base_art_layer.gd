class_name BaseArtLayer
extends Node2D
## Bases no mapa plano, abaixo das miniaturas em movimento: ícones de longe, desenho visto de cima de perto.
## São duas chamadas de desenho para o mapa inteiro. A folha da época só é lida quando alguém se aproxima.

const MapMeshes = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const ArtShader = preload("res://scenes/map/base_art.gdshader")
const IconShader = preload("res://scenes/map/base_icons.gdshader")

const SHEET_PATH: String = "res://assets/map/bases/era%d.webp"
const ICONS_PATH: String = "res://assets/map/bases/icons.png"
const SHEET_SIZE: Vector2 = Vector2(2048.0, 2560.0)
## Lugar de cada desenho na folha (tools/base_art/pack_atlas.py).
const RECTS: Dictionary = {
	"air_command": Rect2(0, 0, 1024, 907),
	"shipyard": Rect2(1024, 0, 1024, 1024),
	"airbase": Rect2(0, 1024, 1024, 944),
	"depot": Rect2(1024, 1024, 512, 466),
	"missile_base": Rect2(1536, 1024, 512, 465),
	"helibase": Rect2(1024, 1536, 512, 461),
	"radar": Rect2(1536, 1536, 512, 469),
	"naval_post": Rect2(0, 2048, 490, 507),
	"outpost": Rect2(512, 2048, 512, 471),
	"airstrip": Rect2(1024, 2048, 512, 314)
}
## Ordem dos ícones em icons.png; o último é o ponto.
const ICON_INDEX: Dictionary = {
	"depot": 0, "outpost": 0, "airbase": 1, "airstrip": 1, "air_command": 1,
	"shipyard": 2, "naval_post": 2, "helibase": 3, "radar": 4, "missile_base": 5
}
const ICON_CELLS: int = 7
const MAIN_KINDS: Array[String] = ["shipyard", "air_command", "airbase", "missile_base"]
const INK: Array[Color] = [Color("#EFE6CC"), Color("#EDF1EA"), Color("#F1F7FB")]

## Zoom da câmera em que cada troca acontece.
const DETAIL_FROM: float = 3.4
const DETAIL_TO: float = 4.6
const FOREIGN_FROM: float = 5.4
const FOREIGN_TO: float = 7.0
const ICONS_OUT_FROM: float = 8.5
const ICONS_OUT_TO: float = 11.0
const ART_FROM: float = 8.5
const ART_TO: float = 13.0
const PRELOAD_ZOOM: float = 6.0
const LABELS_OUT_FROM: float = 9.0
const LABELS_OUT_TO: float = 13.0

var _era: int = 0
var _zoom: float = 1.0
var _art: MultiMeshInstance2D
var _icons: MultiMeshInstance2D
var _art_mat: ShaderMaterial
var _icon_mat: ShaderMaterial
var _sheet_era: int = 0
var _loading_path: String = ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art_mat = ShaderMaterial.new()
	_art_mat.shader = ArtShader
	_icon_mat = ShaderMaterial.new()
	_icon_mat.shader = IconShader
	_icon_mat.set_shader_parameter("icons", load(ICONS_PATH))
	_icon_mat.set_shader_parameter("cells", float(ICON_CELLS))
	_art = _make_instance("BaseDrawings", _art_mat)
	_icons = _make_instance("BaseIcons", _icon_mat)
	set_process(false)
	sync_zoom(_zoom)


func _make_instance(node_name: String, mat: ShaderMaterial) -> MultiMeshInstance2D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = quad
	var node: MultiMeshInstance2D = MultiMeshInstance2D.new()
	node.name = node_name
	node.multimesh = mm
	node.material = mat
	add_child(node)
	return node


## sites: [{"site": base do planejador, "own": é do jogador}]
func set_sites(sites: Array, era: int) -> void:
	_era = clampi(era, 1, 3)
	_icon_mat.set_shader_parameter("ink", INK[_era - 1])
	var drawn: Array = sites.filter(func(s: Dictionary) -> bool: return not (s["site"] as Dictionary).get("art", []).is_empty())
	# o desenho menor fica por cima do maior
	drawn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float((a["site"] as Dictionary)["art"][2]) > float((b["site"] as Dictionary)["art"][2]))
	_art.multimesh.instance_count = drawn.size()
	for i: int in range(drawn.size()):
		var site: Dictionary = (drawn[i] as Dictionary)["site"] as Dictionary
		var rect: Rect2 = RECTS[str(site["kind"])] as Rect2
		var art: Array = site["art"] as Array
		var w: float = float(art[2])
		# a malha do Godot tem o lado de cima em +Y; no mapa, Y cresce para baixo
		var size: Vector2 = Vector2(w, -w * rect.size.y / rect.size.x)
		_art.multimesh.set_instance_transform_2d(i, Transform2D(float(art[3]), size, 0.0, Vector2(float(art[0]), float(art[1]))))
		_art.multimesh.set_instance_custom_data(i, Color(rect.position.x / SHEET_SIZE.x, rect.position.y / SHEET_SIZE.y, rect.size.x / SHEET_SIZE.x, rect.size.y / SHEET_SIZE.y))
	# os ícones do jogador ficam por cima
	var marks: Array = sites.duplicate()
	marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return not bool(a["own"]) and bool(b["own"]))
	_icons.multimesh.instance_count = marks.size()
	for j: int in range(marks.size()):
		var mark: Dictionary = marks[j] as Dictionary
		var s: Dictionary = mark["site"] as Dictionary
		_icons.multimesh.set_instance_transform_2d(j, Transform2D(0.0, Vector2(1.0, -1.0), 0.0, get_site_px(s)))
		_icons.multimesh.set_instance_custom_data(j, Color(float(ICON_INDEX[str(s["kind"])]), 1.0 if bool(mark["own"]) else 0.0, 1.0 if MAIN_KINDS.has(str(s["kind"])) else 0.0, 0.0))
	sync_zoom(_zoom)


## Centro da base na tela do mapa: o do desenho, quando existe.
static func get_site_px(site: Dictionary) -> Vector2:
	var p: Array = site.get("art", site["px"]) as Array
	return Vector2(float(p[0]), float(p[1]))


func sync_zoom(cam_zoom: float) -> void:
	_zoom = cam_zoom
	if _art == null:
		return
	var art_show: float = smoothstep(ART_FROM, ART_TO, cam_zoom)
	var icon_show: float = 1.0 - smoothstep(ICONS_OUT_FROM, ICONS_OUT_TO, cam_zoom)
	if cam_zoom >= PRELOAD_ZOOM:
		_request_sheet()
	if _sheet_era != _era:
		art_show = 0.0
		icon_show = 1.0
	_art.visible = art_show > 0.004
	_icons.visible = icon_show > 0.004
	_art_mat.set_shader_parameter("show", art_show)
	_icon_mat.set_shader_parameter("show", icon_show)
	_icon_mat.set_shader_parameter("cam_zoom", cam_zoom)
	_icon_mat.set_shader_parameter("detail", smoothstep(DETAIL_FROM, DETAIL_TO, cam_zoom))
	_icon_mat.set_shader_parameter("foreign", smoothstep(FOREIGN_FROM, FOREIGN_TO, cam_zoom))


## Nomes dos países somem de perto, para não cobrir as bases.
static func get_label_alpha(cam_zoom: float) -> float:
	return 1.0 - smoothstep(LABELS_OUT_FROM, LABELS_OUT_TO, cam_zoom)


func _request_sheet() -> void:
	if _era == 0 or _sheet_era == _era or not _loading_path.is_empty():
		return
	_loading_path = SHEET_PATH % _era
	if DisplayServer.get_name() == "headless" or ResourceLoader.load_threaded_request(_loading_path) != OK:
		_take_sheet(load(_loading_path) as Texture2D)
		return
	set_process(true)


func _process(_delta: float) -> void:
	if ResourceLoader.load_threaded_get_status(_loading_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	_take_sheet(ResourceLoader.load_threaded_get(_loading_path) as Texture2D)
	sync_zoom(_zoom)


func _take_sheet(tex: Texture2D) -> void:
	var era_of_path: int = int(_loading_path.get_file().substr(3, 1))
	_loading_path = ""
	if tex == null:
		return
	_art_mat.set_shader_parameter("sheet", tex)
	_sheet_era = era_of_path


func get_stats() -> Dictionary:
	return {
		"icons": _icons.multimesh.instance_count,
		"drawings": _art.multimesh.instance_count,
		"icons_visible": _icons.visible,
		"drawings_visible": _art.visible,
		"sheet_era": _sheet_era
	}
