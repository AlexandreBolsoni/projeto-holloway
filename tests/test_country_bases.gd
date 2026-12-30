class_name TestCountryBases
extends RefCounted
## Bases por porte do país: nenhuma instalação sai da fronteira, tipos variam com o território e a
## quantidade acompanha a indústria.

const Topology = preload("res://core/geographic_topology_service.gd")
const Planner = preload("res://core/strategic_route_planner.gd")
const Meshes = preload("res://scenes/map/tactical_miniature_meshes_3d.gd")
const LivingMapScript = preload("res://scenes/map/free_mode_living_map_3d.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const LowpolyLibrary = preload("res://scenes/shared/lowpoly_model_library.gd")

const FAMILIES: Array[String] = ["depot_sites", "airbase_sites", "naval_sites", "support_sites"]


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Todo tipo tem os três níveis de detalhe, e a pegada do modelo não passa da usada na conferência
	for kind: String in Meshes.FACILITIES.keys():
		var node: Node3D = Meshes.create_facility({"kind": kind, "scale": 1.0, "angle_rad": 0.0}, true)
		var reach: float = float((Meshes.FACILITIES[kind] as Dictionary)["reach"])
		var box: AABB = LowpolyLibrary.get_mesh(Meshes.PACK, kind + "_core").get_aabb()
		t.assert_true(maxf(box.size.x, box.size.z) <= reach + 0.012, "Modelo '%s' cabe na pegada planejada (%.3f)" % [kind, maxf(box.size.x, box.size.z)])
		for layer: String in ["MacroCore", "RegionalLayer", "TacticalLayer"]:
			t.assert_true(node.get_node_or_null(layer) != null, "Base '%s' tem a camada %s" % [kind, layer])
		node.free()

	# 2. Pixel a pixel: a base desenhada, girada como no jogo, fica dentro do país nos dois mapas
	var cache: Dictionary = Topology.get_prebaked_topology_cache()
	for mode: String in ["free_mode", "story_mode"]:
		var id_map: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/%s.png" % ("free_mode_id_map" if mode == "free_mode" else "world_id_map")))
		var leaks: Array[String] = []
		var total: int = 0
		for cid: String in (cache[mode] as Dictionary).keys():
			var topo: Dictionary = (cache[mode] as Dictionary)[cid] as Dictionary
			for family: String in FAMILIES:
				for site_v: Variant in (topo[family] as Array):
					total += 1
					if not _site_is_inside(id_map, site_v as Dictionary, int(topo["map_index"]), mode == "story_mode", family == "naval_sites"):
						leaks.append("%s/%s" % [cid, str((site_v as Dictionary)["kind"])])
		t.assert_true(total > (400 if mode == "free_mode" else 90), "%s: mapa com bases em todos os países (%d)" % [mode, total])
		t.assert_eq(leaks, [] as Array[String], "%s: nenhuma base invade o vizinho ou sai do território" % mode)

	# 3. Porte do país: pequenos têm bases menores, grandes têm tipos exclusivos
	var free: Dictionary = cache["free_mode"] as Dictionary
	for cid: String in free.keys():
		var count: int = 0
		for family: String in FAMILIES:
			count += ((free[cid] as Dictionary)[family] as Array).size()
		t.assert_true(count >= 1, "%s tem ao menos uma base" % cid)
	t.assert_true(_largest_px(free["isr"]) < 6.0, "Israel recebe só postos pequenos")
	t.assert_true(_largest_px(free["ita"]) < _largest_px(free["ind"]) and _largest_px(free["ind"]) < _largest_px(free["rus"]), "Tamanho das bases cresce com o país")
	for big: String in ["bra", "usa", "can", "rus", "chn", "aus"]:
		t.assert_true(_kinds(free[big]).has("air_command") and _kinds(free[big]).has("missile_base"), "%s tem comando aéreo e base de mísseis" % big)
	for small: String in ["isr", "pse", "che", "kor", "ita", "deu"]:
		t.assert_false(_kinds(free[small]).has("air_command") or _kinds(free[small]).has("missile_base"), "%s não recebe instalação gigante" % small)

	# 4. Quantidade acompanha a economia e respeita o limite de época
	var army: Dictionary = {"infantry_divisions": 8, "armored_divisions": 4, "air_wings": 3, "naval_squadrons": 3}
	var poor: Dictionary = Planner.get_country_plan("free_mode", "bra", {"is_coastal": true, "industry": 20.0, "treasury": 40.0, "force_structure": army}, 2)
	var rich: Dictionary = Planner.get_country_plan("free_mode", "bra", {"is_coastal": true, "industry": 100.0, "treasury": 600.0, "force_structure": army}, 2)
	t.assert_true(Meshes.interleave_sites(poor).size() < Meshes.interleave_sites(rich).size(), "Indústria maior sustenta mais bases (%d < %d)" % [Meshes.interleave_sites(poor).size(), Meshes.interleave_sites(rich).size()])
	t.assert_true(Meshes.interleave_sites(rich).size() >= 14, "País grande e rico espalha muitas bases")
	var wartime: Dictionary = Planner.get_country_plan("story_mode", "usa", {"is_coastal": true, "industry": 100.0, "treasury": 600.0, "force_structure": army}, 2, ["helibase", "missile_base"])
	for s_v: Variant in Meshes.interleave_sites(wartime):
		t.assert_false(["helibase", "missile_base"].has(str((s_v as Dictionary)["kind"])), "Sem heliporto nem silo antes da época")

	# 5. Todo país com litoral tem porto, e a quantidade segue a força: potências > médios > pequenos
	var st: RefCounted = FreeModeStateScript.create_new("bra", 4040)
	var counts: Dictionary = {}
	for cid: String in st.nations.keys():
		var nation: Dictionary = st.nations[cid] as Dictionary
		var plan: Dictionary = Planner.get_country_plan("free_mode", cid, nation, 2 if bool(nation.get("is_coastal", false)) else 0)
		counts[cid] = Meshes.interleave_sites(plan).size()
		if bool(nation.get("is_coastal", false)) and cid != "pse": # Gaza não comporta um cais nesta escala
			t.assert_true((plan["navals"] as Array).size() >= 1, "%s tem litoral e tem porto" % cid)
		if not ["pse", "isr", "che"].has(cid):
			t.assert_true((plan["airbases"] as Array).size() >= 1, "%s tem base aérea" % cid)
	for power: String in ["usa", "chn", "rus"]:
		for other: String in counts.keys():
			if not ["usa", "chn", "rus"].has(other):
				t.assert_true(int(counts[power]) > int(counts[other]), "%s tem mais bases que %s (%d > %d)" % [power, other, counts[power], counts[other]])
	t.assert_true(int(counts["bra"]) > int(counts["nga"]), "Brasil tem mais bases que a Nigéria (%d > %d)" % [counts["bra"], counts["nga"]])

	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 6. Só quem participa do jogo tem bases no mapa
	var story_ids: Array = catalog.countries.map(func(c: Dictionary) -> String: return str(c["id"]))
	for site_owner: String in (cache["free_mode"] as Dictionary).keys():
		t.assert_true(st.nations.has(site_owner), "Modo Livre: %s só tem base porque participa do jogo" % site_owner)
	for site_owner: String in (cache["story_mode"] as Dictionary).keys():
		t.assert_true(story_ids.has(site_owner), "História: %s só tem base porque participa do jogo" % site_owner)

	for power: String in ["usa", "ussr"]:
		var gs: RefCounted = GameStateScript.create_new(power, catalog, 193801)
		var power_plan: Dictionary = Planner.get_country_plan("story_mode", power, gs.nation.duplicate(true), 2, ["helibase", "missile_base"])
		t.assert_true(Meshes.interleave_sites(power_plan).size() >= 10, "História: %s começa com bases de potência" % power)

	# 7. Mapa vivo: tudo aparece nos dois níveis de detalhe, em poucas chamadas de desenho
	for high: bool in [true, false]:
		var living: Node3D = LivingMapScript.new() as Node3D
		tree.root.add_child(living)
		await tree.process_frame
		living.call("set_3d_detail_high", high)
		living.call("rebuild_from_state", st)
		var stats: Dictionary = living.call("get_living_3d_stats") as Dictionary
		var drawn: int = int(stats["depots"]) + int(stats["airbases"]) + int(stats["navals"]) + int(stats["supports"]) + int(stats["compact_markers"])
		var marks: int = (living.get("base_marks") as Array).size()
		t.assert_true(drawn >= 300, "Bases das 40 nações desenhadas (%d)" % drawn)
		t.assert_eq(marks, drawn, "Todas as bases vão para a camada do mapa")
		tree.root.remove_child(living)
		living.queue_free()


static func _kinds(topo: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for family: String in FAMILIES:
		for s_v: Variant in (topo[family] as Array):
			out[str((s_v as Dictionary)["kind"])] = true
	return out


static func _largest_px(topo: Dictionary) -> float:
	var best: float = 0.0
	for family: String in FAMILIES:
		for s_v: Variant in (topo[family] as Array):
			best = maxf(best, Meshes.get_facility_reach(s_v as Dictionary) * 100.0)
	return best


static func _site_is_inside(id_map: Image, site: Dictionary, idx: int, story: bool, naval: bool) -> bool:
	var box: AABB = LowpolyLibrary.get_mesh(Meshes.PACK, str(site["kind"]) + "_core").get_aabb()
	var half: Vector3 = box.size * 0.5 * float(site["scale"]) * 100.0
	var basis: Basis = Basis(Vector3.UP, float(site["angle_rad"]))
	var px: Array = site["px"] as Array
	for i: int in range(9):
		for j: int in range(9):
			var p: Vector3 = basis * Vector3(half.x * (float(i) / 4.0 - 1.0), 0.0, half.z * (float(j) / 4.0 - 1.0))
			var c: Color = id_map.get_pixel(posmod(int(floorf(float(px[0]) + p.x)), 2048), clampi(int(floorf(float(px[1]) + p.z)), 0, 1023))
			var r: int = c.r8
			var land: int = (int((r + 14) / 28.0) if story else int((r + 3) / 6.0)) if c.g8 >= 128 else 0
			var is_sea: bool = land == 0 and r < 5 and c.g8 < 5 and c.b8 < 5
			if land == idx and not (idx == 0 and is_sea):
				continue
			if not (naval and is_sea):
				return false
	return true
