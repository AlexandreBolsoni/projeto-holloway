extends SceneTree
## Desenha assets/map/bases/icons.png: seis ícones e um ponto, em vermelho (desenho) sobre a sombra.
## uso: godot --headless -s tools/base_art/bake_icons.gd
const CELL: int = 96
const PATHS: Array[String] = [
	"M7 6h7l1.800 3H23v2.200h-6.200l.7 1.800H21l1.500 2.500L21 19H3l-1.500-3.500L3 13h3.500L7 6z",
	"M12 2l2 6.500 8 4v2.200l-8-2.200V18l3 2v2l-5-1.300L7 22v-2l3-2v-5.500l-8 2.200v-2.200l8-4L12 2z",
	"M9 4h4v3h3l1.500 4H22l-2.500 7H4.500L2 11h4.500L8 7h1V4zm-3 16h12l1.500 2H4.500L6 20z",
	"M2 3.500h18V5h-8.100v2.100c2.700.2 4.900 1.800 5.800 4.200l.3.700H22V9.500h1.500v6H22V14l-6.300 1.100c-.8 1.500-2.400 2.400-4.200 2.400H7.200c-2.600 0-4.700-2-4.700-4.400C2.500 9.800 5.600 7.200 10.100 7V5H2V3.500z",
	"M4.500 4.500a11 11 0 0 0 15 15l-6.300-6.300 2.600-2.600a1.700 1.700 0 1 0-1.400-1.400l-2.600 2.600zM8 18l-2 4h9l-2-3z",
	"M12 2c2 2 3 5 3 8v6l3 3v2h-4l-1-1h-2l-1 1H6v-2l3-3v-6c0-3 1-6 3-8z",
	"M12 9a3 3 0 1 0 0 6 3 3 0 1 0 0-6z"
]


func _init() -> void:
	var out: Image = Image.create_empty(CELL * PATHS.size(), CELL, true, Image.FORMAT_RGBA8)
	for i: int in range(PATHS.size()):
		# folga em volta para a sombra: o desenho ocupa 24 de 34
		var svg: String = "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='-5 -5 34 34'><path fill='#fff' d='%s'/></svg>" % [CELL, CELL, PATHS[i]]
		var img: Image = Image.new()
		img.load_svg_from_string(svg, 1.0)
		var blur: Image = img.duplicate() as Image
		blur.resize(CELL / 8, CELL / 8, Image.INTERPOLATE_LANCZOS)
		blur.resize(CELL, CELL, Image.INTERPOLATE_CUBIC)
		for y: int in range(CELL):
			for x: int in range(CELL):
				var a: float = img.get_pixel(x, y).a
				var sh: float = clampf(blur.get_pixel(x, maxi(0, y - 3)).a * 1.5, 0.0, 0.85)
				var alpha: float = a + sh * (1.0 - a)
				out.set_pixel(i * CELL + x, y, Color(a / maxf(alpha, 0.001), 0.0, 0.0, alpha))
	out.save_png("res://assets/map/bases/icons.png")
	quit()
