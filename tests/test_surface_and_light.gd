class_name TestSurfaceAndLight
extends RefCounted
## Suíte 34 — materiais e luz: detalhe de superfície e HDRI por nível gráfico, sombra de contato do tamanho
## do veículo, nuvens do mapa e imagens embutidas no app.

const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const HangarScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const MapTerrainTexturesScript = preload("res://scenes/map/map_terrain_textures.gd")
const SURFACE_SHADER: Shader = preload("res://scenes/shared/lowpoly_surface.gdshader")
const TANK_LIGHT: Dictionary = {"chassis": "ch_light_riveted"}
const EXPECTED_SURFACE: Dictionary = {"ultra_light": 0, "eco": 0, "balanced": 1, "high": 2, "ultra": 2}


static func run(t: RefCounted, tree: SceneTree) -> void:
	for era: int in [1, 2, 3]:
		t.assert_true(ResourceLoader.exists(HangarScript.HDRI_PATH % era), "HDRI da era %d embutido no app" % era)
		t.assert_true(ResourceLoader.exists(HangarScript.SKY_PATH % era), "Céu da era %d embutido no app" % era)
	t.assert_true(ResourceLoader.exists(HangarScript.SURFACE_PATH), "Mapa de normais e rugosidade embutido no app")
	t.assert_eq(str(MapTerrainTexturesScript.get_texture_paths(0)["cloud_tex"]), "", "Nível leve não carrega nuvens")
	t.assert_true(ResourceLoader.exists(str(MapTerrainTexturesScript.get_texture_paths(1)["cloud_tex"])), "Nuvens embutidas no app")

	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var hangar: Node3D = HangarScript.new() as Node3D
	tree.root.add_child(hangar)
	await tree.process_frame

	for tier: String in EXPECTED_SURFACE:
		var specs: Dictionary = PerformanceManagerScript.get_tier_specs(tier)
		var level: int = int(EXPECTED_SURFACE[tier])
		t.assert_eq(int(specs.get("hangar_surface_detail", -1)), level, "%s: nível de detalhe da superfície" % tier)
		hangar.call("apply_pacote_b_specs", specs)
		hangar.call("update_vehicle", "tank", TANK_LIGHT, cat, 1, true, false, "bra")
		var body: MeshInstance3D = _first_vehicle_mesh(hangar)
		t.assert_true(body != null, "%s: veículo montado" % tier)
		if body == null:
			continue
		var mat: ShaderMaterial = body.material_override as ShaderMaterial
		t.assert_eq(mat.shader == SURFACE_SHADER, level > 0, "%s: material detalhado só a partir do médio" % tier)
		if level > 0:
			t.assert_true(mat.get_shader_parameter("surface_tex") != null, "%s: imagem de superfície ligada" % tier)
			t.assert_eq(bool(mat.get_shader_parameter("three_sided")), level == 2, "%s: três projeções só no alto e ultra" % tier)

	# HDRI acompanha a era
	hangar.call("apply_pacote_b_specs", PerformanceManagerScript.get_tier_specs("ultra"))
	for era: int in [1, 2, 3]:
		hangar.call("update_vehicle", "tank", TANK_LIGHT, cat, era, true, false, "bra")
		t.assert_eq(int((hangar.call("get_render_stats") as Dictionary).get("hdri_era", 0)), era, "Ultra: HDRI da era %d em uso" % era)

	# Sombra de contato: do tamanho do veículo e dentro da plataforma
	var sizes: Dictionary = {}
	for kind: String in ["tank", "aircraft", "helicopter", "ship"]:
		hangar.call("update_vehicle", kind, {}, cat, 2, true, false, "bra")
		var size: Vector2 = (hangar.call("get_render_stats") as Dictionary).get("contact_footprint", Vector2.ZERO) as Vector2
		sizes[kind] = size
		t.assert_true(size.x > 0.05 and size.y > 0.3 and size.x < 4.0 and size.y < 4.0, "%s: sombra de contato com tamanho plausível (%s)" % [kind, size])
	t.assert_true((sizes["aircraft"] as Vector2).x > (sizes["tank"] as Vector2).x, "Avião faz sombra mais larga que o tanque")

	tree.root.remove_child(hangar)
	hangar.queue_free()
	await tree.process_frame


static func _first_vehicle_mesh(hangar: Node3D) -> MeshInstance3D:
	for child: Node in (hangar.get("_vehicle_root") as Node3D).get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
	return null
