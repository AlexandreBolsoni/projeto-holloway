class_name TestMapAndModels
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const UnitMiniatures3DScript = preload("res://scenes/map/unit_miniatures_3d.gd")

const ID_MAP_PATH: String = "res://assets/map/world_id_map.png"
const ANCHORS_PATH: String = "res://assets/map/map_anchors.json"


static func run(t: RefCounted) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	t.assert_true(catalog.load_all(), "Catálogo deve carregar para validação das rotas costeiras")

	# 1. Verify exact coastal route counts per nation (USA=2, BRA=1, CHE=0, BOL=0)
	var bra: Dictionary = catalog.get_country("bra")
	var usa: Dictionary = catalog.get_country("usa")
	var gbr: Dictionary = catalog.get_country("gbr")
	var deu: Dictionary = catalog.get_country("deu")
	var ussr: Dictionary = catalog.get_country("ussr")
	var irn: Dictionary = catalog.get_country("irn")
	var jpn: Dictionary = catalog.get_country("jpn")
	var che: Dictionary = catalog.get_country("che")
	var bol: Dictionary = catalog.get_country("bol")

	t.assert_eq((bra.get("coast_patrol_routes", []) as Array).size(), 1, "Brasil deve possuir exatamente 1 rota costeira (Atlântico)")
	t.assert_eq((usa.get("coast_patrol_routes", []) as Array).size(), 2, "Estados Unidos devem possuir exatamente 2 rotas costeiras (Atlântico e Pacífico)")
	t.assert_eq((gbr.get("coast_patrol_routes", []) as Array).size(), 1, "Reino Unido deve possuir 1 rota marítima")
	t.assert_eq((deu.get("coast_patrol_routes", []) as Array).size(), 1, "Alemanha deve possuir 1 rota marítima")
	t.assert_eq((ussr.get("coast_patrol_routes", []) as Array).size(), 1, "União Soviética deve possuir 1 rota marítima")
	t.assert_eq((irn.get("coast_patrol_routes", []) as Array).size(), 1, "Irã deve possuir 1 rota marítima")
	t.assert_eq((jpn.get("coast_patrol_routes", []) as Array).size(), 1, "Japão deve possuir 1 rota marítima no Pacífico")
	t.assert_eq((che.get("coast_patrol_routes", []) as Array).size(), 0, "Suíça (sem mar) deve possuir 0 rotas navais")
	t.assert_eq((bol.get("coast_patrol_routes", []) as Array).size(), 0, "Bolívia (sem mar) deve possuir 0 rotas navais")

	# 2. Mathematically validate 100% of waypoints AND 100% of polyline segments fall on ocean pixels in world_id_map.png
	var id_tex: Texture2D = load(ID_MAP_PATH) as Texture2D
	t.assert_true(id_tex != null, "world_id_map.png deve carregar para validação pixel a pixel de oceano")
	var id_img: Image = id_tex.get_image()
	if id_img.is_compressed():
		id_img.decompress()

	var total_waypoints_checked: int = 0
	var total_segments_checked: int = 0
	var any_land_hit: bool = false

	for c_var: Variant in catalog.countries:
		var c: Dictionary = c_var as Dictionary
		var cid: String = str(c.get("id", ""))
		var routes: Array = c.get("coast_patrol_routes", []) as Array
		for r_idx: int in range(routes.size()):
			var route: Array = routes[r_idx] as Array
			var px_pts: Array[Vector2] = []
			for wp_var: Variant in route:
				var wp: Dictionary = wp_var as Dictionary
				var pt: Vector2 = UnitMiniatures3DScript.lonlat_to_logical_px(float(wp["lon"]), float(wp["lat"]))
				px_pts.append(pt)
				total_waypoints_checked += 1
				if not _is_ocean_pixel(id_img, int(roundf(pt.x)), int(roundf(pt.y))):
					any_land_hit = true
					t.assert_true(false, "Waypoint de '%s' (rota %d, px %s) caiu em terra!" % [cid, r_idx, str(pt)])

			for seg_i: int in range(px_pts.size() - 1):
				var a: Vector2 = px_pts[seg_i]
				var b: Vector2 = px_pts[seg_i + 1]
				var steps: int = maxi(8, int(ceilf(a.distance_to(b) * 2.0)))
				total_segments_checked += 1
				for s: int in range(steps + 1):
					var sample: Vector2 = a.lerp(b, float(s) / float(steps))
					if not _is_ocean_pixel(id_img, int(roundf(sample.x)), int(roundf(sample.y))):
						any_land_hit = true
						t.assert_true(false, "Segmento %d->%d de '%s' (rota %d) cruzou terra no pixel %s!" % [seg_i, seg_i + 1, cid, r_idx, str(sample)])

	t.assert_false(any_land_hit, "100%% dos %d waypoints e %d segmentos marítimos devem permanecer exclusivamente no oceano" % [total_waypoints_checked, total_segments_checked])
	t.assert_true(total_waypoints_checked >= 25, "Conjunto global de waypoints marítimos validados deve cobrir todas as frotas costeiras")

	# 3. Verify 3D Unit Miniatures spawn exact coastal ships (2 for USA AI, 1 each for other 5 coastal, 0 for CHE/BOL) + aircraft shadows
	var anchors_file: FileAccess = FileAccess.open(ANCHORS_PATH, FileAccess.READ)
	var anchors_json: Dictionary = JSON.parse_string(anchors_file.get_as_text()) as Dictionary
	anchors_file.close()
	var anchors: Dictionary = anchors_json.get("countries", {}) as Dictionary

	var st_che: RefCounted = GameStateScript.create_new("che", catalog, 193801)
	var minis: Node3D = UnitMiniatures3DScript.new()
	minis.call("_ready")
	minis.call("rebuild_miniatures", st_che, catalog, anchors)

	# With landlocked Switzerland as player (0 player ships): BRA(1) + DEU(1) + USSR(1) + USA(2) + GBR(1) + IRN(1) + JPN(1) = 8 ships!
	var ships_root: Node3D = minis.get_node("ShipsRoot") as Node3D
	var shadows_root: Node3D = minis.get_node("ShadowsRoot") as Node3D
	var aircraft_root: Node3D = minis.get_node("AircraftRoot") as Node3D
	t.assert_eq(ships_root.get_child_count(), 8, "Mapa deve instanciar exatamente 8 frotas navais (2 nos EUA + 6 nas demais costeiras incluindo Japão + 0 na Suíça/Bolívia)")
	t.assert_eq(shadows_root.get_child_count(), aircraft_root.get_child_count(), "Cada aeronave 3D no mapa deve possuir sombra projetada de altitude correspondente")

	# Advance simulation frames to verify ping-pong ship navigation stays 100% over ocean
	for _frame: int in range(25):
		minis.call("_process", 0.25)
	for ship_child: Node in ships_root.get_children():
		var s3d: Node3D = ship_child as Node3D
		var map_px_x: int = int(roundf(s3d.position.x / 0.01 + 1024.0))
		var map_px_y: int = int(roundf(s3d.position.z / 0.01 + 512.0))
		t.assert_true(_is_ocean_pixel(id_img, map_px_x, map_px_y), "Navio animado em patrulha deve permanecer sobre pixel de oceano (%d, %d)" % [map_px_x, map_px_y])

	minis.free()


static func _is_ocean_pixel(id_img: Image, x: int, y: int) -> bool:
	var ix: int = clampi(x, 0, id_img.get_width() - 1)
	var iy: int = clampi(y, 0, id_img.get_height() - 1)
	var col: Color = id_img.get_pixel(ix, iy)
	return col.r < 0.02 and col.g < 0.02 and col.b < 0.02
