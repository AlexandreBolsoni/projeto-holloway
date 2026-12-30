class_name TestGraphicsEvolutionV12
extends RefCounted
## Suíte 23 — Evolução Gráfica v1.2 (Pacote A: OS-0 + OS-1 + OS-2 + OS-3):
## Valida invariantes de texturas DEM/Color-ID, contratos de tier do PerformanceManager,
## troca limpa world_base vs world_base_neutral (zero iluminação dupla), congelamento no sleep,
## e limites geométricos/fallback do VehicleHangar3D nos gates H0..H5.

const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const WorldMap25DScript = preload("res://scenes/map/world_map_25d.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")


static func _read_text(res_path: String) -> String:
	if not FileAccess.file_exists(res_path):
		return ""
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return ""
	var txt: String = f.get_as_text()
	f.close()
	return txt


static func _field_has_owner_near(field: Image, px: Dictionary, idx: int) -> bool:
	for dy: int in range(-4, 5):
		for dx: int in range(-4, 5):
			if 255 - field.get_pixel(int(px["x"]) + dx, int(px["y"]) + dy).a8 == idx:
				return true
	return false


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Invariantes críticos dos mapas Color-ID (100% lossless, mipmaps=false)
	for id_imp: String in [
		"res://assets/map/world_id_map.png.import",
		"res://assets/map/free_mode_id_map.png.import"
	]:
		var txt: String = _read_text(id_imp)
		t.assert_true(not txt.is_empty(), "Arquivo .import presente: %s" % id_imp)
		t.assert_true(txt.contains("compress/mode=0"), "%s deve permanecer lossless (compress/mode=0)" % id_imp)
		t.assert_true(txt.contains("mipmaps/generate=false"), "%s deve permanecer sem mipmaps (mipmaps/generate=false)" % id_imp)

	# 2. Texturas OS-1 geradas de DEM numérico real + .import VRAM/mipmaps + atribuição
	for map_asset: String in [
		"res://assets/map/world_relief.png",
		"res://assets/map/world_relief_w.png",
		"res://assets/map/world_relief_e.png",
		"res://assets/map/world_depth.png",
		"res://assets/map/world_base_neutral.png"
	]:
		t.assert_true(FileAccess.file_exists(map_asset), "Asset OS-1 presente: %s" % map_asset)
		var imp_txt: String = _read_text(map_asset + ".import")
		t.assert_true(imp_txt.contains("compress/mode=2"), "%s deve usar compressão VRAM (compress/mode=2)" % map_asset)
		t.assert_true(imp_txt.contains("mipmaps/generate=true"), "%s deve gerar mipmaps (mipmaps/generate=true)" % map_asset)
		# 4096 é o maior lado que todo celular compatível aceita; o relevo fino usa duas metades
		var size_limit: int = 2048 if map_asset.ends_with("world_base_neutral.png") else 4096
		if size_limit == 4096:
			t.assert_true(imp_txt.contains("compress/channel_pack=1") and imp_txt.contains("compress/high_quality=false"), "%s guarda um canal só, com metade da memória" % map_asset)
		t.assert_true(imp_txt.contains("process/size_limit=%d" % size_limit), "%s deve respeitar size_limit=%d" % [map_asset, size_limit])

	var attr_doc: String = _read_text("res://docs/MAP_ELEVATION_ATTRIBUTION.md")
	t.assert_true(attr_doc.contains("ETOPO2v2c"), "Atribuição DEM oficial NOAA ETOPO2v2c documentada")

	# 3. PerformanceManager: separação GPU legada + contratos OS-0/OS-1/OS-2/OS-3 (sem OS-4)
	t.assert_true(
		not PerformanceManagerScript.ULTRA_LIGHT_GPU_TOKENS.has("mali-4"),
		"Mali-400 separado da lista GLES3 ULTRA_LIGHT_GPU_TOKENS"
	)
	t.assert_true(
		PerformanceManagerScript.LEGACY_DEFENSIVE_GPU_TOKENS.has("mali-4"),
		"Mali-400 mantido em LEGACY_DEFENSIVE_GPU_TOKENS como fallback defensivo"
	)

	var ul: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA_LIGHT)
	var eco: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ECO)
	var bal: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_BALANCED)
	var hi: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_HIGH)
	var ult: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA)

	t.assert_eq(int(ul.get("map_fx_quality", -1)), 0, "ultra_light usa map_fx_quality=0 (legado 3-fetch)")
	t.assert_eq(int(eco.get("map_fx_quality", -1)), 0, "eco usa map_fx_quality=0 (legado 3-fetch)")
	t.assert_eq(int(bal.get("map_fx_quality", -1)), 1, "balanced usa map_fx_quality=1 (4-fetch mutuamente exclusivo)")
	t.assert_eq(int(hi.get("map_fx_quality", -1)), 2, "high usa map_fx_quality=2 (relevo + cavidade + oceano)")
	t.assert_eq(int(ult.get("map_fx_quality", -1)), 2, "ultra usa map_fx_quality=2 (relevo + cavidade + oceano)")

	for sp_v: Variant in [ul, eco, bal, hi, ult]:
		var sp: Dictionary = sp_v as Dictionary
		var tname: String = str(sp.get("tier", ""))
		t.assert_false(sp.has("map_particles_enabled"), "OS-4 fora de escopo: %s não declara map_particles_enabled" % tname)
		t.assert_false(bool(sp.get("hangar_ssao", true)), "Gate H2 (SSAO) rejeitado em Compatibility: false em %s" % tname)
		t.assert_false(bool(sp.get("hangar_glow", true)), "Gate H3 (Glow) rejeitado em Compatibility: false em %s" % tname)

	t.assert_false(bool(ul.get("hangar_key_shadow", true)), "hangar_key_shadow=false em ultra_light")
	t.assert_false(bool(eco.get("hangar_key_shadow", true)), "hangar_key_shadow=false em eco")
	t.assert_false(bool(bal.get("hangar_key_shadow", true)), "hangar_key_shadow=false em balanced")
	t.assert_true(bool(hi.get("hangar_key_shadow", false)), "Gate H1 aprovado promovido para high")
	t.assert_true(bool(ult.get("hangar_key_shadow", false)), "Gate H1 aprovado promovido para ultra")
	t.assert_false(bool(ul.get("hangar_water_pbr", true)), "hangar_water_pbr=false em ultra_light")
	t.assert_true(bool(bal.get("hangar_water_pbr", false)), "Gate H4 aprovado promovido para balanced")
	t.assert_true(bool(ult.get("hangar_water_pbr", false)), "Gate H4 aprovado promovido para ultra")

	# 4. Shaders cartográficos OS-1/OS-2 contêm decodificação segura de normal e ramos mutuamente exclusivos
	for sh_path: String in [
		"res://scenes/map/map_cartographic.gdshader",
		"res://scenes/map/free_mode_cartographic.gdshader"
	]:
		var sh_code: String = _read_text(sh_path)
		t.assert_true(sh_code.contains("map_regions.gdshaderinc") and not sh_code.contains("id_tex"), "%s desenha fronteiras pelo campo de distâncias" % sh_path)
		t.assert_true(sh_code.contains("map_terrain.gdshaderinc"), "%s usa o relevo compartilhado" % sh_path)
		t.assert_true(sh_code.contains("uniform int map_fx_quality"), "%s declara map_fx_quality" % sh_path)
		t.assert_true(sh_code.contains("sample_relief") and sh_code.contains("micro_relief"), "%s desenha relevo e detalhe de perto" % sh_path)
		t.assert_true(sh_code.contains("shade_ocean_fx"), "%s implementa batimetria piecewise + ondas analíticas" % sh_path)

	# 4B. Campo de distâncias das fronteiras: cada país no lugar certo e sinais coerentes com o dono
	for spec: Array in [["free_mode_region_field", "free_mode_anchors", 40], ["world_region_field", "map_anchors", 9]]:
		var field_path: String = "res://assets/map/%s.png" % str(spec[0])
		var field_imp: String = _read_text(field_path + ".import")
		t.assert_true(field_imp.contains("compress/mode=0") and field_imp.contains("mipmaps/generate=false") and field_imp.contains("process/fix_alpha_border=false"),
			"%s é importado sem perda, sem mipmaps e sem retoque de cor" % field_path)
		var field: Image = (load(field_path) as Texture2D).get_image()
		t.assert_eq(field.get_size(), Vector2i(2048, 1024), "%s tem 2048x1024" % field_path)
		var countries: Dictionary = (JSON.parse_string(_read_text("res://assets/map/%s.json" % str(spec[1]))) as Dictionary)["countries"] as Dictionary
		t.assert_eq(countries.size(), int(spec[2]), "%s cobre todos os países do modo" % field_path)
		var misplaced: Array[String] = []
		for cid_v: Variant in countries.keys():
			var anchor: Dictionary = countries[cid_v] as Dictionary
			if not _field_has_owner_near(field, anchor["pixel"] as Dictionary, int(anchor["index"])):
				misplaced.append(str(cid_v))
		t.assert_eq(",".join(PackedStringArray(misplaced)), "", "%s: cada país aparece na sua posição" % field_path)
		var bad_signs: int = 0
		for y: int in range(0, 1024, 7):
			for x: int in range(0, 2048, 7):
				var texel: Color = field.get_pixel(x, y)
				if (texel.b8 >= 128) != (texel.a8 < 255) or texel.b8 == 128:
					bad_signs += 1
		t.assert_eq(bad_signs, 0, "%s: distância do litoral é positiva em terra e negativa no mar" % field_path)

	# 4C. Relevo: as duas metades se encaixam, e montanha tem mais contraste que planície
	var west: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/world_relief_w.png"))
	var east: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/map/world_relief_e.png"))
	t.assert_eq(west.get_size(), Vector2i(4096, 4096), "Metade oeste do relevo tem 4096x4096")
	t.assert_eq(east.get_size(), Vector2i(4096, 4096), "Metade leste do relevo tem 4096x4096")
	var seam: float = 0.0
	for y: int in range(4096):
		seam += absf(west.get_pixel(4095, y).r - east.get_pixel(0, y).r) / 4096.0
	t.assert_true(seam < 0.03, "Sem degrau na emenda das metades (diferença média %.4f)" % seam)
	t.assert_true(_relief_contrast(east, 86.0, 28.5) > _relief_contrast(west, -58.0, -3.0) * 3.0, "Himalaia tem mais relevo que a planície amazônica")

	# 5. WorldMap25D: cada nível gráfico carrega só as imagens que desenha, e pausa no sleep
	var wm: Node2D = WorldMap25DScript.new() as Node2D
	tree.root.add_child(wm)
	await tree.process_frame
	wm.call("apply_performance_specs", 0.6, 0, false, 2, 15, 0)
	var spr: Sprite2D = wm.get("_map_sprite") as Sprite2D
	var mat: ShaderMaterial = wm.get("_shader_mat") as ShaderMaterial
	t.assert_true(spr != null and spr.texture != null, "WorldMap25D possui Sprite2D com textura")
	t.assert_true(str(spr.texture.resource_path).ends_with("world_base_neutral.png"), "Todos os níveis usam a cor de terreno sem luz embutida")
	t.assert_eq(int(mat.get_shader_parameter("map_fx_quality")), 0, "Uniform map_fx_quality sincronizado em 0")
	t.assert_true(_param_path(mat, "relief_tex").ends_with("world_relief.png"), "Nível leve mostra o relevo na versão menor")
	t.assert_true(mat.get_shader_parameter("relief_east_tex") == null and mat.get_shader_parameter("depth_tex") == null, "Nível leve não segura o relevo fino nem a profundidade na memória")

	wm.call("apply_performance_specs", 1.0, 0, true, 1, 60, 1)
	t.assert_eq(int(mat.get_shader_parameter("map_fx_quality")), 1, "Uniform map_fx_quality sincronizado em 1")
	t.assert_true(mat.get_shader_parameter("depth_tex") != null and mat.get_shader_parameter("relief_east_tex") == null, "Nível médio soma a profundidade do mar")
	wm.call("apply_performance_specs", 1.0, 0, true, 1, 60, 2)
	t.assert_true(_param_path(mat, "relief_tex").ends_with("world_relief_w.png") and _param_path(mat, "relief_east_tex").ends_with("world_relief_e.png"), "Nível alto carrega as duas metades do relevo fino")
	t.assert_true(bool(mat.get_shader_parameter("relief_split")), "Nível alto avisa o shader das metades")

	wm.call("set_rendering_active", false)
	t.assert_false(wm.is_processing(), "WorldMap25D pausa _process no sleep (congelando ondas oceânicas)")
	wm.call("set_rendering_active", true)
	t.assert_true(wm.is_processing(), "WorldMap25D retoma _process quando ativo")

	tree.root.remove_child(wm)
	wm.queue_free()
	await tree.process_frame

	# 6. VehicleHangar3D: invariantes MeshInstance3D <= 10, ContactShadowQuad fallback, gates H0..H5
	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var hangar: Node3D = VehicleHangar3DScript.new() as Node3D
	tree.root.add_child(hangar)
	await tree.process_frame

	for g_id: String in ["H0", "H1", "H2", "H3", "H4", "H5"]:
		hangar.call("apply_experiment_gate", g_id)
		var st_g: Dictionary = hangar.call("get_render_stats") as Dictionary
		t.assert_true(bool(st_g.get("has_contact_shadow", false)), "ContactShadowQuad mantido como fallback em %s" % g_id)
		t.assert_eq(float(st_g.get("glow_bloom", -1.0)), 0.0, "glow_bloom sempre == 0.0 em %s" % g_id)

	hangar.call("apply_experiment_gate", "H5")
	var st_h5: Dictionary = hangar.call("get_render_stats") as Dictionary
	t.assert_true(bool(st_h5.get("key_shadow_enabled", false)), "H5 habilita Key Light shadow (H1)")
	t.assert_false(bool(st_h5.get("ssao_enabled", true)), "H5 mantém SSAO desligado (H2 rejeitado)")
	t.assert_false(bool(st_h5.get("glow_enabled", true)), "H5 mantém Glow desligado (H3 rejeitado)")
	t.assert_true(bool(st_h5.get("water_pbr_refined", false)), "H5 habilita água analítica + PBR refinado (H4)")

	var vehicle_samples: Dictionary = {
		"tank": {"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"},
		"aircraft": {"airframe": "af_wooden_monocoque", "engine": "aeng_piston_prop", "avionics": "aav_optical_sight", "payload": "apay_autocannon_20mm"},
		"ship": {"hull": "sh_corvette_hull", "propulsion": "sprop_steam_boiler", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"}
	}
	for vtype: String in ["tank", "aircraft", "ship"]:
		hangar.call("update_vehicle", vtype, vehicle_samples[vtype] as Dictionary, cat, 1, true, false, "bra")
		var vstats: Dictionary = hangar.call("get_render_stats") as Dictionary
		var mi_cnt: int = int(vstats.get("mesh_instances_count", 99))
		t.assert_true(mi_cnt > 0 and mi_cnt <= 10, "Hangar %s mantém invariante MeshInstance3D <= 10 (atual: %d)" % [vtype, mi_cnt])

	tree.root.remove_child(hangar)
	hangar.queue_free()
	await tree.process_frame


static func _param_path(mat: ShaderMaterial, param: String) -> String:
	var tex: Texture2D = mat.get_shader_parameter(param) as Texture2D
	return tex.resource_path if tex != null else ""


## Desvio médio em relação ao plano numa janela de 128 pontos do relevo fino.
static func _relief_contrast(half: Image, lon: float, lat: float) -> float:
	var x0: int = int((lon + 180.0) / 360.0 * 8192.0) % 4096
	var y0: int = int((83.0 - lat) / 143.0 * 4096.0)
	var total: float = 0.0
	for y: int in range(0, 128, 4):
		for x: int in range(0, 128, 4):
			total += absf(half.get_pixel(x0 + x, y0 + y).r - 0.5)
	return total / 1024.0
