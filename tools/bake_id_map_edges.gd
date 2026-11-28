extends SceneTree
## Utilitário offline: pré-grava o contorno interno dos países jogáveis no canal Azul (B=255)
## de assets/map/world_id_map.png, reduzindo map_cartographic.gdshader de 7 para 3 leituras/pixel (-57%).
## Preserva 100% dos pixels de oceano (R=0, G=0, B=0).

const ID_MAP_PATH: String = "res://assets/map/world_id_map.png"
const HITGRID_BIN_PATH: String = "res://assets/map/world_hitgrid.bin"
const ID_GRID_W: int = 512
const ID_GRID_H: int = 256


func _initialize() -> void:
	var abs_path: String = ProjectSettings.globalize_path(ID_MAP_PATH)
	var img: Image = Image.new()
	var err: int = img.load(abs_path)
	if err != OK:
		printerr("Falha ao abrir world_id_map.png: ", err)
		quit(1)
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)

	var w: int = img.get_width()
	var h: int = img.get_height()
	var ids: PackedByteArray = PackedByteArray()
	ids.resize(w * h)

	for y: int in range(h):
		var row_off: int = y * w
		for x: int in range(w):
			var c: Color = img.get_pixel(x, y)
			var cid: int = 0
			if c.g > 0.5:
				var idx: int = int(floorf((c.r * 255.0 + 14.0) / 28.0))
				if idx >= 1 and idx <= 9:
					cid = idx
			ids[row_off + x] = cid

	var edge_pixels: int = 0
	var ocean_preserved: int = 0
	for y: int in range(h):
		var row_off: int = y * w
		for x: int in range(w):
			var cid: int = ids[row_off + x]
			var c: Color = img.get_pixel(x, y)
			if cid == 0:
				# Preserve ocean (0,0,0) and non-playable land untouched; never write B>0 on ocean
				if c.r < 0.02 and c.g < 0.02:
					c.b = 0.0
					img.set_pixel(x, y, c)
					ocean_preserved += 1
				continue

			var x_r: int = mini(w - 1, x + 2)
			var x_l: int = maxi(0, x - 2)
			var y_d: int = mini(h - 1, y + 2)
			var y_u: int = maxi(0, y - 2)
			var is_edge: bool = (
				ids[row_off + x_r] != cid
				or ids[row_off + x_l] != cid
				or ids[y_d * w + x] != cid
				or ids[y_u * w + x] != cid
			)
			c.b = 1.0 if is_edge else 0.0
			if is_edge:
				edge_pixels += 1
			img.set_pixel(x, y, c)

	var save_err: int = img.save_png(abs_path)
	if save_err != OK:
		printerr("Falha ao salvar world_id_map.png: ", save_err)
		quit(1)
		return

	# Pré-assar a grade compacta de toque 512x256 (128 KB) em binário puro para boot instantâneo (< 1 ms, 0 MB Image RAM!)
	var hitgrid: PackedByteArray = PackedByteArray()
	hitgrid.resize(ID_GRID_W * ID_GRID_H)
	hitgrid.fill(0)
	var scale_x: float = float(w) / float(ID_GRID_W)
	var scale_y: float = float(h) / float(ID_GRID_H)
	for gy: int in range(ID_GRID_H):
		var py0: int = clampi(int(floorf(float(gy) * scale_y)), 0, h - 1)
		var py1: int = clampi(int(floorf((float(gy) + 0.5) * scale_y)), 0, h - 1)
		var grow_off: int = gy * ID_GRID_W
		for gx: int in range(ID_GRID_W):
			var px0: int = clampi(int(floorf(float(gx) * scale_x)), 0, w - 1)
			var px1: int = clampi(int(floorf((float(gx) + 0.5) * scale_x)), 0, w - 1)
			var pid: int = ids[py1 * w + px1]
			if pid == 0:
				pid = ids[py0 * w + px0]
			if pid == 0:
				pid = ids[py0 * w + px1]
			if pid == 0:
				pid = ids[py1 * w + px0]
			hitgrid[grow_off + gx] = pid

	var bin_f: FileAccess = FileAccess.open(HITGRID_BIN_PATH, FileAccess.WRITE)
	if bin_f == null:
		printerr("Falha ao gravar world_hitgrid.bin")
		quit(1)
		return
	bin_f.store_buffer(hitgrid)
	bin_f.close()

	print("OK: canal Azul pré-gravado em %s (%dx%d · %d pixels de borda · %d oceanos preservados) + world_hitgrid.bin (%d bytes)." % [abs_path, w, h, edge_pixels, ocean_preserved, hitgrid.size()])
	quit(0)
