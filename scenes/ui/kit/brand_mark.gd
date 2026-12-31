class_name BrandMark
extends RefCounted
## Logos e selo do jogo. O selo muda de metal com a era; o Modo Livre usa o quarto metal.

const Kit = preload("res://scenes/ui/kit/layout_kit.gd")
const DIR: String = "res://assets/brand/"
const GAME_NAME: String = "Projeto Holloway"
const FREE_MODE_LOOK: int = 4


## Imagem na largura pedida, na proporção do desenho. O nome fica para leitores de tela.
static func picture(asset: String, width_units: float, alt: String = GAME_NAME) -> TextureRect:
	var r: TextureRect = TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.accessibility_name = alt
	set_asset(r, asset)
	var ratio: float = 1.0
	if r.texture != null:
		ratio = float(r.texture.get_height()) / float(r.texture.get_width())
	r.custom_minimum_size = Vector2(width_units, width_units * ratio) * Kit.U
	return r


## Sem cache: a imagem sai da memória junto com a tela que a mostrou.
static func set_asset(r: TextureRect, asset: String) -> void:
	var path: String = DIR + asset + ".webp"
	r.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null


static func seal(look: int, units: float) -> TextureRect:
	var s: TextureRect = picture("seal_%d" % clampi(look, 1, FREE_MODE_LOOK), units, "Selo da nação")
	s.name = "NationSeal"
	return s


## Carimbo levemente torto, encostado à direita, embaixo de um documento do governo.
static func stamp(look: int, units: float) -> Control:
	var box: Control = Control.new()
	box.name = "SealStamp"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(0.0, units * 1.12) * Kit.U
	var s: TextureRect = seal(look, units)
	var side: float = units * Kit.U
	s.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	s.offset_left = -side * 1.06
	s.offset_right = -side * 0.06
	s.offset_top = side * 0.06
	s.offset_bottom = side * 1.06
	s.pivot_offset = Vector2.ONE * side * 0.5
	s.rotation = deg_to_rad(-9.0)
	box.add_child(s)
	return box
