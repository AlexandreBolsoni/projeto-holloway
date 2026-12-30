class_name SceneBackdrop
extends TextureRect
## Cena de fundo dos menus novos. Tudo em unidades do desenho (tela de 390 de largura).

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const BackdropShader = preload("res://scenes/ui/kit/scene_backdrop.gdshader")
const ResourceCacheScript = preload("res://core/resource_cache.gd")

var image_path: String = ""
var _mat: ShaderMaterial = ShaderMaterial.new()
var _blank: ImageTexture


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	_mat.shader = BackdropShader
	material = _mat
	var img: Image = Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.fill(Color.BLACK)
	_blank = ImageTexture.create_from_image(img)
	texture = _blank
	resized.connect(_sync_size)


func _sync_size() -> void:
	_mat.set_shader_parameter("size_px", size)


func set_image(path: String) -> void:
	if path == image_path and texture != _blank:
		return
	release()
	image_path = path
	var tex: Texture2D = ResourceCacheScript.get_texture(path)
	texture = tex if tex != null else _blank


## Solta a cena da memória quando a tela sai de vista.
func release() -> void:
	if not image_path.is_empty():
		ResourceCacheScript.release_texture(image_path)
	image_path = ""
	texture = _blank


func param(key: String, value: Variant) -> void:
	_mat.set_shader_parameter(key, value)


func place_image(rect: Rect2, side_fade: float = 0.0) -> void:
	param("image_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y) * Kit.U)
	param("side_fade", side_fade)


func fades(color: Color, top_from: float, top_to: float, bottom_from: float, bottom_to: float, bottom_strength: float = 1.0, top_strength: float = 1.0) -> void:
	param("fade_color", color)
	param("top_fade", Vector2(top_from, maxf(top_to, top_from + 0.1)) * Kit.U)
	param("bottom_fade", Vector2(bottom_from, maxf(bottom_to, bottom_from + 0.1)) * Kit.U)
	param("bottom_strength", bottom_strength)
	param("top_strength", top_strength)


func glow(color: Color, rect: Rect2, phase: float = 0.0, travel: float = 100.0, strength: float = 0.25) -> void:
	param("glow_color", Color(color.r, color.g, color.b, strength))
	param("glow_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y) * Kit.U)
	param("glow_phase", phase)
	param("glow_travel", travel * Kit.U)
