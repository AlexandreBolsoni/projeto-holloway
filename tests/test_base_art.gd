class_name TestBaseArt
extends RefCounted
## Bases desenhadas no mapa: cada uma cabe no seu país, não encosta em outra, e a troca entre ícone e desenho
## segue o zoom.

const Topology = preload("res://core/geographic_topology_service.gd")
const Layer = preload("res://scenes/map/base_art_layer.gd")
const Meshes = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const LivingMapScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")

const FAMILIES: Array[String] = ["depot_sites", "airbase_sites", "naval_sites", "support_sites"]
const QUAY: float = -0.08


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Folhas, ícones e tabela de lugares combinam com o que o gerador escreveu
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/base_art/masks.json")) as Dictionary
	for kind: String in Meshes.FACILITIES.keys():
		t.assert_true(Layer.RECTS.has(kind) and Layer.ICON_INDEX.has(kind), "'%s' tem desenho e ícone" % kind)
		var r: Array = (spec["rects"] as Dictionary)[kind] as Array
		t.assert_eq(Layer.RECTS[kind], Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])), "'%s' está no lugar certo da folha" % kind)
	for era: int in [1, 2, 3]:
		var tex: Texture2D = load(Layer.SHEET_PATH % era) as Texture2D
		t.assert_true(tex != null and Vector2(tex.get_size()) == Layer.SHEET_SIZE, "Folha da época %d carrega no tamanho certo" % era)
	t.assert_eq((load(Layer.ICONS_PATH) as Texture2D).get_width(), 96 * Layer.ICON_CELLS, "Ícones carregam")

	# 2. Desenho dentro do país (porto: metade na terra, metade no mar) e sem encostar em outro
	var points: Dictionary = _mask_points(spec)
	var cache: Dictionary = Topology.get_prebaked_topology_cache()
	for mode: String in ["free_mode", "story_mode"]:
		var story: bool = mode == "story_mode"
		var id_map: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/%s.png" % ("world_id_map" if story else "free_mode_id_map")))
		var outside: Array[String] = []
		var overlaps: Array[String] = []
		var missing: int = 0
		for cid: String in (cache[mode] as Dictionary).keys():
			var topo: Dictionary = (cache[mode] as Dictionary)[cid] as Dictionary
			var placed: Array = []
			for family: String in FAMILIES:
				for site_v: Variant in (topo[family] as Array):
					var site: Dictionary = site_v as Dictionary
					var art: Array = site.get("art", []) as Array
					if art.size() != 4:
						missing += 1
						continue
					# Golfo Pérsico: litoral menor que um cais; o posto fica em solo iraquiano
					if not (cid == "irq" and family == "naval_sites") and not _art_fits(id_map, art, points[str(site["kind"])] as Array, int(topo["map_index"]), story, family == "naval_sites"):
						outside.append("%s/%s" % [cid, str(site["kind"])])
					for other: Array in placed:
						var gap_x: float = absf(float(other[0]) - float(art[0]))
						var dist: float = Vector2(minf(gap_x, 2048.0 - gap_x), float(other[1]) - float(art[1])).length()
						if dist < (float(other[2]) + float(art[2])) * 0.40 * 0.84:
							overlaps.append("%s/%s" % [cid, str(site["kind"])])
					placed.append(art)
		t.assert_eq(missing, 0, "%s: toda base tem desenho" % mode)
		t.assert_eq(outside, [] as Array[String], "%s: nenhum desenho sai do país" % mode)
		t.assert_eq(overlaps, [] as Array[String], "%s: nenhum desenho cobre outro" % mode)

	# 3. O primeiro porto fica no território principal, não em ilha distante
	for port: Array in [["gbr", Vector2(1010.0, 180.0)], ["fra", Vector2(1040.0, 260.0)]]:
		var first: Array = ((((cache["free_mode"] as Dictionary)[port[0]] as Dictionary)["naval_sites"] as Array)[0] as Dictionary)["px"] as Array
		t.assert_true(Vector2(float(first[0]), float(first[1])).distance_to(port[1] as Vector2) < 90.0, "%s: primeiro porto na Europa" % str(port[0]))

	# 4. Zoom: ícones de longe, desenho de perto, nunca os dois sumidos
	var layer: Node2D = Layer.new()
	tree.root.add_child(layer)
	var free_bra: Dictionary = (cache["free_mode"] as Dictionary)["bra"] as Dictionary
	var sites: Array = []
	for family: String in FAMILIES:
		for site_v: Variant in (free_bra[family] as Array):
			sites.append({"site": site_v, "own": true})
	sites.append({"site": {"kind": "outpost", "px": [900.0, 500.0]}, "own": false}) # território mínimo: só o ícone
	layer.call("sync_zoom", 3.0)
	layer.call("set_sites", sites, 3)
	var far: Dictionary = layer.call("get_stats") as Dictionary
	t.assert_eq([far["icons"], far["drawings"]], [sites.size(), sites.size() - 1], "Todas as bases entram na camada")
	t.assert_eq([far["icons_visible"], far["drawings_visible"], far["sheet_era"]], [true, false, 0], "De longe só há ícones, e a folha nem é lida")
	for z: float in [6.5, 8.9, 9.5, 10.5, 12.0, 20.0, 34.0, 8.0, 2.0]:
		layer.call("sync_zoom", z)
		var now: Dictionary = layer.call("get_stats") as Dictionary
		t.assert_true(bool(now["icons_visible"]) or bool(now["drawings_visible"]), "Zoom %.1f: a base aparece" % z)
		t.assert_eq(bool(now["drawings_visible"]), z > Layer.ART_FROM + 0.09, "Zoom %.1f: desenho só de perto" % z)
	layer.call("sync_zoom", 20.0)
	t.assert_eq(int((layer.call("get_stats") as Dictionary)["sheet_era"]), 3, "Folha da época certa")
	layer.call("set_sites", sites, 1)
	t.assert_eq(int((layer.call("get_stats") as Dictionary)["sheet_era"]), 1, "Trocar de época troca a folha")
	layer.call("set_sites", [], 1)
	t.assert_eq(int((layer.call("get_stats") as Dictionary)["icons"]), 0, "Sem bases, camada vazia")
	tree.root.remove_child(layer)
	layer.free()
	t.assert_true(Layer.get_label_alpha(4.0) > 0.99 and Layer.get_label_alpha(20.0) < 0.01, "Nome do país some de perto")

	# 5. Unidades param de crescer de perto; tanques das bases só com o desenho
	t.assert_eq(Meshes.get_unit_zoom_scale(3.0), 1.0, "De longe as unidades não mudam")
	t.assert_true(Meshes.get_unit_zoom_scale(20.0) < 0.5 and Meshes.get_unit_zoom_scale(200.0) >= 0.3, "De perto encolhem até um limite")
	var living: Node3D = LivingMapScript.new() as Node3D
	tree.root.add_child(living)
	await tree.process_frame
	living.call("rebuild_from_state", FreeModeStateScript.create_new("bra", 4040))
	var patrols: Node3D = living.get("_patrol_root") as Node3D
	t.assert_true(patrols.get_child_count() >= 8, "Tanques de patrulha criados (%d)" % patrols.get_child_count())
	for step: Array in [[4.0, false], [20.0, true], [4.0, false]]:
		living.call("sync_with_2d_camera", Vector2(700, 700), step[0], Vector2(1080, 1920))
		t.assert_eq(patrols.visible, step[1], "Zoom %.0f: patrulha %s" % [step[0], "aparece" if step[1] else "escondida"])
	tree.root.remove_child(living)
	living.queue_free()


static func _mask_points(spec: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for kind: String in (spec["masks"] as Dictionary).keys():
		var rows: Array = (spec["masks"] as Dictionary)[kind] as Array
		var r: Array = (spec["rects"] as Dictionary)[kind] as Array
		var ratio: float = float(r[3]) / float(r[2])
		var pts: Array[Vector2] = []
		for j: int in range(rows.size()):
			for i: int in range(str(rows[j]).length()):
				if str(rows[j])[i] == "1":
					pts.append(Vector2((float(i) + 0.5) / float(rows.size()) - 0.5, ((float(j) + 0.5) / float(rows.size()) - 0.5) * ratio))
		out[kind] = pts
	return out


static func _art_fits(id_map: Image, art: Array, pts: Array, idx: int, story: bool, naval: bool) -> bool:
	var xf: Transform2D = Transform2D(float(art[3]), Vector2(float(art[0]), float(art[1])))
	var own: int = 0
	var land_total: int = 0
	var sea: int = 0
	var sea_total: int = 0
	var foreign: int = 0
	for p: Vector2 in pts:
		var at: Vector2 = xf * (p * float(art[2]))
		var c: Color = id_map.get_pixel(posmod(int(floorf(at.x)), 2048), clampi(int(floorf(at.y)), 0, 1023))
		var land: int = (int((c.r8 + 14) / 28.0) if story else int((c.r8 + 3) / 6.0)) if c.g8 >= 128 else 0
		var is_sea: bool = land == 0 and c.r8 < 5 and c.g8 < 5 and c.b8 < 5
		var is_own: bool = land == idx and not (idx == 0 and is_sea)
		foreign += int(not is_own and not is_sea)
		if naval and p.x > QUAY + 0.06:
			sea_total += 1
			sea += int(is_sea)
		elif not naval or p.x < QUAY - 0.06:
			land_total += 1
			own += int(is_own)
	if float(foreign) / float(pts.size()) > 0.02:
		return false
	if naval:
		return float(own) / float(land_total) >= 0.58 and float(sea) / float(sea_total) >= 0.58
	return float(own) / float(land_total) >= 0.96
