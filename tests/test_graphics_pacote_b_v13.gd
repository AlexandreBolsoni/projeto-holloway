class_name TestGraphicsPacoteBV13
extends RefCounted
## Suíte 24 — Pacote B (v1.3 · Escalonamento Visual High/Ultra em GLES3):
## Valida todos os 18 requisitos escaláveis: contratos de tier no PerformanceManager,
## partículas OS-4 com cap rígido e congelamento no sleep, shaders OS-5 + micro-ruído + cáusticas,
## e Hangar 3D (PBR Multi-Mapa, Alpha Map, Panorama IBL, MultiMeshInstance3D GPU Instancing,
## Holofotes Volumétricos, Emissive Bloom Halo, GPUParticles3D, Gate B1 Planar e MeshInstance3D <= 10).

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


static func run(t: RefCounted, tree: SceneTree) -> void:
	# 1. Contratos de tier Pacote B no PerformanceManager
	var ul: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA_LIGHT)
	var eco: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ECO)
	var bal: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_BALANCED)
	var hi: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_HIGH)
	var ult: Dictionary = PerformanceManagerScript.get_tier_specs(PerformanceManagerScript.PRESET_ULTRA)

	# Ultra-Leve e Eco permanecem 100% leves (zero overhead Pacote B)
	for low_v: Variant in [ul, eco]:
		var sp: Dictionary = low_v as Dictionary
		var tn: String = str(sp.get("tier", ""))
		t.assert_false(bool(sp.get("map_micro_noise", true)), "%s: map_micro_noise=false" % tn)
		t.assert_false(bool(sp.get("map_caustics", true)), "%s: map_caustics=false" % tn)
		t.assert_false(bool(sp.get("map_atmosphere_scatter", true)), "%s: map_atmosphere_scatter=false" % tn)
		t.assert_eq(int(sp.get("map_particles_cap", -1)), 0, "%s: map_particles_cap=0" % tn)
		t.assert_eq(float(sp.get("map_color_grade_strength", -1.0)), 0.0, "%s: color_grade=0.0" % tn)
		t.assert_false(bool(sp.get("hangar_pbr_multimap", true)), "%s: hangar_pbr_multimap=false" % tn)
		t.assert_false(bool(sp.get("hangar_studio_panorama", true)), "%s: hangar_studio_panorama=false" % tn)
		t.assert_eq(int(sp.get("hangar_volumetric_beams", -1)), 0, "%s: hangar_volumetric_beams=0" % tn)
		t.assert_eq(int(sp.get("hangar_gpu_particles", -1)), 0, "%s: hangar_gpu_particles=0" % tn)
		t.assert_false(bool(sp.get("hangar_emissive_bloom_halo", true)), "%s: hangar_emissive_bloom_halo=false" % tn)
		t.assert_false(bool(sp.get("hangar_planar_reflection", true)), "%s: hangar_planar_reflection=false" % tn)

	# Balanced: nuvens leves + atmosfera sutil + color grading leve
	t.assert_eq(int(bal.get("map_particles_cap", -1)), 8, "balanced: map_particles_cap=8")
	t.assert_true(bool(bal.get("map_atmosphere_scatter", false)), "balanced: map_atmosphere_scatter=true")
	t.assert_true(float(bal.get("map_color_grade_strength", 0.0)) > 0.2, "balanced: color_grade ativo")
	t.assert_false(bool(bal.get("hangar_planar_reflection", true)), "balanced: planar_reflection=false")

	# High & Ultra: Pacote B completo escalonado
	t.assert_true(bool(hi.get("map_micro_noise", false)), "high: map_micro_noise=true")
	t.assert_true(bool(hi.get("map_caustics", false)), "high: map_caustics=true")
	t.assert_eq(int(hi.get("map_particles_cap", -1)), 18, "high: map_particles_cap=18")
	t.assert_true(bool(hi.get("hangar_pbr_multimap", false)), "high: hangar_pbr_multimap=true")
	t.assert_true(bool(hi.get("hangar_studio_panorama", false)), "high: hangar_studio_panorama=true")
	t.assert_eq(int(hi.get("hangar_volumetric_beams", -1)), 1, "high: 1 feixe volumétrico")
	t.assert_true(int(hi.get("hangar_gpu_particles", 0)) >= 8, "high: GPUParticles3D ativos")
	t.assert_true(bool(hi.get("hangar_emissive_bloom_halo", false)), "high: emissive halo ativo")
	t.assert_false(bool(hi.get("hangar_planar_reflection", true)), "high: planar_reflection exclusivo ultra")

	t.assert_eq(int(ult.get("map_particles_cap", -1)), 24, "ultra: map_particles_cap=24")
	t.assert_eq(int(ult.get("hangar_volumetric_beams", -1)), 2, "ultra: 2 feixes volumétricos")
	t.assert_eq(int(ult.get("hangar_gpu_particles", -1)), 16, "ultra: 16 GPUParticles3D")
	t.assert_true(bool(ult.get("hangar_pbr_multimap", false)), "ultra: PBR multi-mapa ativo")
	t.assert_true(bool(ult.get("hangar_studio_panorama", false)), "ultra: PanoramaSky IBL ativo")
	t.assert_true(bool(ult.get("hangar_emissive_bloom_halo", false)), "ultra: Emissive Bloom Halo ativo")
	t.assert_true(bool(ult.get("hangar_planar_reflection", false)), "ultra: Gate B1 Reflexo Planar aprovado e promovido")

	# 2. Shaders cartográficos contêm micro-ruído, cáusticas, SSS/dispersão e Color Grading OS-5
	for sh_p: String in [
		"res://scenes/map/map_cartographic.gdshader",
		"res://scenes/map/free_mode_cartographic.gdshader"
	]:
		var code: String = _read_text(sh_p)
		t.assert_true(code.contains("map_terrain.gdshaderinc") and code.contains("micro_relief("), "%s usa o detalhe de relevo de perto" % sh_p)
		t.assert_true(code.contains("uniform float caustics_strength"), "%s declara caustics_strength" % sh_p)
		t.assert_true(code.contains("uniform float scatter_strength"), "%s declara scatter_strength" % sh_p)
		t.assert_true(code.contains("uniform float color_grade_strength"), "%s declara color_grade_strength" % sh_p)

	# 3. WorldMap25D + MapAtmosphereParticles (OS-4): cap respeitado e pausa no sleep
	var wm: Node2D = WorldMap25DScript.new() as Node2D
	tree.root.add_child(wm)
	await tree.process_frame
	wm.call("apply_pacote_b_specs", ul)
	var st_ul: Dictionary = wm.call("get_atmosphere_stats") as Dictionary
	t.assert_eq(int(st_ul.get("cap", -1)), 0, "OS-4 em ultra_light: cap=0")
	t.assert_eq(float(wm.get("_shader_mat").get_shader_parameter("cloud_strength")), 0.0, "ultra_light: mapa sem nuvens")
	t.assert_false(bool(st_ul.get("is_active", true)), "OS-4 em ultra_light: inativo")

	wm.call("apply_pacote_b_specs", ult)
	var st_ult: Dictionary = wm.call("get_atmosphere_stats") as Dictionary
	t.assert_eq(int(st_ult.get("cap", -1)), 24, "OS-4 em ultra: cap=24")
	t.assert_true(float(wm.get("_shader_mat").get_shader_parameter("cloud_strength")) > 0.5, "ultra: nuvens do mapa ligadas")
	t.assert_true(bool(st_ult.get("has_alpha_textures", false)), "OS-4 possui texturas Alpha Map procedurais")
	t.assert_true(bool(st_ult.get("is_active", false)), "OS-4 ativo em ultra")

	wm.call("set_rendering_active", false)
	var st_sleep: Dictionary = wm.call("get_atmosphere_stats") as Dictionary
	t.assert_false(bool(st_sleep.get("is_active", true)), "OS-4 congela 100% no sleep")
	wm.call("set_rendering_active", true)

	tree.root.remove_child(wm)
	wm.queue_free()
	await tree.process_frame

	# 4. VehicleHangar3D: PBR multi-mapa, Alpha Map, Panorama IBL, MultiMeshInstance3D, Volumétrico, Emissive Halo, Planar B1, MeshInstance3D <= 10
	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()
	var hangar: Node3D = VehicleHangar3DScript.new() as Node3D
	tree.root.add_child(hangar)
	await tree.process_frame

	hangar.call("apply_pacote_b_specs", ult)
	var hst: Dictionary = hangar.call("get_render_stats") as Dictionary
	t.assert_true(bool(hst.get("has_pbr_multimap", false)), "Hangar ultra: PBR multi-mapa ativo (Normal 256 + Roughness + AO)")
	t.assert_true(bool(hst.get("has_alpha_map", false)), "Hangar ultra: Alpha Map procedural ativo")
	t.assert_true(bool(hst.get("studio_panorama_ibl", false)), "Hangar ultra: Studio Panorama Sky IBL ativo")
	t.assert_true(bool(hst.get("has_gpu_instancing", false)), "Hangar: GPU Instancing MultiMeshInstance3D ativo (>=24 instâncias)")
	t.assert_eq(int(hst.get("volumetric_beams", -1)), 2, "Hangar ultra: 2 feixes volumétricos ativos")
	t.assert_true(bool(hst.get("emissive_bloom_halo", false)), "Hangar ultra: Emissive Bloom Halo ativo")
	t.assert_false(bool(hst.get("ssao_enabled", true)), "Hangar ultra: SSAO Compatibility permanece false")
	t.assert_false(bool(hst.get("glow_enabled", true)), "Hangar ultra: Glow Compatibility permanece false (sem fundo cinza)")
	t.assert_true(bool(hst.get("has_contact_shadow", false)), "Hangar ultra: ContactShadowQuad preservado")

	var samples: Dictionary = {
		"tank": {"chassis": "ch_light_riveted", "engine": "eng_gas_inline", "armor": "arm_thin_plate", "armament": "wpn_37mm_rapid"},
		"aircraft": {"airframe": "af_wooden_monocoque", "engine": "aeng_piston_prop", "avionics": "aav_optical_sight", "payload": "apay_autocannon_20mm"},
		"ship": {"hull": "sh_corvette_hull", "propulsion": "sprop_steam_boiler", "armor": "sarm_deck_steel", "weapons": "swpn_dual_120mm"}
	}
	for vt: String in ["tank", "aircraft", "ship"]:
		hangar.call("update_vehicle", vt, samples[vt] as Dictionary, cat, 3, true, false, "bra")
		var vs: Dictionary = hangar.call("get_render_stats") as Dictionary
		var cnt: int = int(vs.get("mesh_instances_count", 99))
		t.assert_true(cnt > 0 and cnt <= 10, "Hangar Pacote B %s mantém MeshInstance3D <= 10 (atual: %d)" % [vt, cnt])

	tree.root.remove_child(hangar)
	hangar.queue_free()
	await tree.process_frame
