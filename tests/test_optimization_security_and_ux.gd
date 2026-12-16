class_name TestOptimizationSecurityAndUX
extends RefCounted

const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const AudioManagerScript = preload("res://core/audio_manager.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const WeeklyClockSystemScript = preload("res://core/weekly_clock_system.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const MainScene = preload("res://scenes/main.tscn")

const TEST_SEC_SAVE: String = "user://saves/test_atomic_sec.json"
const TEST_SEC_SETTINGS: String = "user://saves/test_sec_settings.json"


static func run(t: RefCounted, tree: SceneTree) -> void:
	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()

	# 1. PerformanceManager: Hardware Auto-Detection (2GB/4GB/6GB+ RAM + GPU), 5 Tiers & Dynamic Anti-Stutter FPS Governor
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("Mali-G31", 4, 2048), "ultra_light", "Dispositivo 2 GB RAM deve auto-selecionar perfil Ultra-Leve")
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("Adreno 610", 8, 4096), "eco", "Dispositivo 4 GB RAM deve auto-selecionar perfil Econômico")
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("Mali-G52 MC2", 4, 4096), "eco", "GPU Mali-G52 + 4 GB RAM deve auto-selecionar perfil Econômico")
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("PowerVR GE8320", 4, 2048), "ultra_light", "PowerVR + 2 GB RAM deve auto-selecionar perfil Ultra-Leve")
	t.assert_eq(PerformanceManagerScript.detect_hardware_tier("Adreno 740", 8, 8192), "high", "Flagship Adreno 740 + 8 GB RAM deve auto-selecionar Alta")

	var ul_specs: Dictionary = PerformanceManagerScript.get_tier_specs("ultra_light")
	var eco_specs: Dictionary = PerformanceManagerScript.get_tier_specs("eco")
	var bal_specs: Dictionary = PerformanceManagerScript.get_tier_specs("balanced")
	var ult_specs: Dictionary = PerformanceManagerScript.get_tier_specs("ultra")
	t.assert_true(bool(ul_specs["glass_zero_copy"]), "Ultra-Leve (2 GB) deve ativar Liquid Glass Zero-Copy (sem BackBufferCopy)")
	t.assert_eq(int(ul_specs["mini_stretch_shrink"]), 2, "Ultra-Leve deve renderizar 3D em meia-resolução (stretch_shrink=2, -75%% pixels)")
	t.assert_false(bool(ul_specs["grain_enabled"]), "Ultra-Leve deve desligar overdraw de grão fullscreen")
	t.assert_true(bool(eco_specs["glass_zero_copy"]), "Econômico (3-4 GB) deve usar Liquid Glass Zero-Copy para rodar liso em TBDR")
	t.assert_near(float(eco_specs["scale"]), 0.75, 0.01, "Econômico deve usar escala 0.75x")
	t.assert_eq(int(eco_specs["glass_quality"]), 0, "Econômico deve usar Liquid Glass leve (quality 0)")
	t.assert_false(bool(eco_specs["secondary_shadows"]), "Econômico deve desligar sombras secundárias")
	t.assert_near(float(bal_specs["scale"]), 1.0, 0.01, "Equilibrado (padrão 6 GB+) deve usar escala nativa 1.0x")
	t.assert_near(float(ult_specs["scale"]), 1.5, 0.01, "Ultra deve respeitar teto seguro de VRAM 1.50x")

	# Verify Phosphor SVG IconRegistry loads 100% of registered vector icons
	var all_icons: Array[String] = IconRegistryScript.get_all_icon_ids()
	t.assert_true(all_icons.size() >= 60, "IconRegistry deve catalogar >= 60 ícones SVG vetoriais Phosphor (encontrados %d)" % all_icons.size())
	var loaded_icons: int = 0
	for ic_id: String in all_icons:
		if IconRegistryScript.get_icon(ic_id) != null:
			loaded_icons += 1
	t.assert_eq(loaded_icons, all_icons.size(), "100%% dos %d ícones SVG em IconRegistry devem carregar corretamente" % all_icons.size())

	var pm: RefCounted = PerformanceManagerScript.new()
	pm.configure_from_setting("high")
	var stepped_down: Dictionary = {}
	for _f: int in range(160):
		var res_gov: Dictionary = pm.record_frame_delta(0.032) # 32 ms = ~31 FPS (> 22 ms budget)
		if not res_gov.is_empty():
			stepped_down = res_gov
			break
	t.assert_false(stepped_down.is_empty(), "Governador de FPS deve reduzir 1 nível após > 3s abaixo de 45 FPS")
	t.assert_eq(str(stepped_down.get("tier", "")), "balanced", "Queda suave a partir de 'high' deve descer para 'balanced'")

	# 2. Offline Security: Path Traversal Guard, Atomic Write + .bak Recovery, SHA-256 & State Sanitizer
	t.assert_false(SaveManagerScript.is_safe_user_path("user://../evil.json"), "SaveManager deve bloquear path traversal com '..'")
	t.assert_false(SaveManagerScript.is_safe_user_path("res://" + "core/hack.json"), "SaveManager deve bloquear caminhos fora de user://")
	t.assert_false(SaveManagerScript.is_safe_user_path("C:/Windows/win.ini"), "SaveManager deve bloquear caminhos absolutos externos")
	t.assert_false(SettingsManagerScript.is_safe_user_path("user://../settings.json"), "SettingsManager deve bloquear path traversal")

	SaveManagerScript.delete_save(TEST_SEC_SAVE)
	var st_sec: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	var sv1: Dictionary = SaveManagerScript.save_game(st_sec, TEST_SEC_SAVE)
	t.assert_true(bool(sv1.get("ok", false)), "1º autosave atômico deve suceder")
	t.assert_true(str(sv1.get("integrity_sha256", "")).length() == 64, "Save deve gerar assinatura SHA-256 de 64 hex chars")

	st_sec.turn = 3
	var sv2: Dictionary = SaveManagerScript.save_game(st_sec, TEST_SEC_SAVE)
	t.assert_true(bool(sv2.get("ok", false)), "2º autosave atômico deve promover o anterior para .bak")
	t.assert_true(FileAccess.file_exists(TEST_SEC_SAVE + ".bak"), "Arquivo de backup .bak deve existir após rotação atômica")

	# Corrupt primary file (simulating mid-write battery failure) and verify automatic .bak recovery!
	var corrupt_f: FileAccess = FileAccess.open(TEST_SEC_SAVE, FileAccess.WRITE)
	corrupt_f.store_string("{\"schema_version\": 4, \"state\": TRUNCATED_POWER_LOSS")
	corrupt_f.close()
	var rec_load: Dictionary = SaveManagerScript.load_game(TEST_SEC_SAVE)
	t.assert_true(bool(rec_load.get("ok", false)), "load_game deve recuperar automaticamente do .bak se autosave.json corromper")
	t.assert_true(bool(rec_load.get("recovered_from_backup", false)), "Flag recovered_from_backup deve ser true na restauração")

	# Tamper with SHA-256 integrity on primary file -> must reject primary and fall back to valid .bak!
	var raw_bak_f: FileAccess = FileAccess.open(TEST_SEC_SAVE + ".bak", FileAccess.READ)
	var parsed_bak: Dictionary = JSON.parse_string(raw_bak_f.get_as_text()) as Dictionary
	raw_bak_f.close()
	var tampered_state: Dictionary = (parsed_bak["state"] as Dictionary).duplicate(true)
	tampered_state["turn"] = 999
	parsed_bak["state"] = tampered_state
	var tamp_f: FileAccess = FileAccess.open(TEST_SEC_SAVE, FileAccess.WRITE)
	tamp_f.store_string(JSON.stringify(parsed_bak))
	tamp_f.close()
	var sha_load: Dictionary = SaveManagerScript.load_game(TEST_SEC_SAVE)
	t.assert_true(bool(sha_load.get("ok", false)) and bool(sha_load.get("recovered_from_backup", false)), "Adulteração quebrando SHA-256 deve rejeitar o principal e restaurar o .bak íntegro")
	t.assert_eq((sha_load["state"] as RefCounted).turn, 1, "Estado restaurado do .bak deve preservar o turno íntegro original (T1)")
	SaveManagerScript.delete_save(TEST_SEC_SAVE)

	# State Sanitizer against NaN, Inf, out-of-range metrics, invalid budget sum & oversized blueprint names
	var dirty_d: Dictionary = st_sec.to_dict()
	(dirty_d["nation"] as Dictionary)["treasury"] = NAN
	(dirty_d["nation"] as Dictionary)["approval"] = 450.0
	(dirty_d["nation"] as Dictionary)["divisions"] = -5
	dirty_d["global_tension"] = INF
	dirty_d["budget"] = {"defense": 60, "industry": 60, "health": 50, "science": 50, "spending_rate": 9.0}
	dirty_d["blueprints"] = [{"id": "bp_1", "name": "Tanque\nInvasor\t123456789012345678901234567890EXTRA", "era_designed": 99, "units_in_service": -3}]
	var san: RefCounted = GameStateScript.from_dict(dirty_d)
	t.assert_true(is_finite(float(san.nation["treasury"])), "Sanitizer deve converter treasury NaN em valor finito")
	t.assert_near(float(san.nation["approval"]), 100.0, 0.01, "Sanitizer deve limitar approval em 0..100")
	t.assert_eq(int(san.nation["divisions"]), 0, "Sanitizer não pode permitir divisões negativas")
	t.assert_true(is_finite(san.global_tension) and san.global_tension <= 100.0, "Sanitizer deve neutralizar global_tension INF")
	var b_sum: int = int(san.budget["defense"]) + int(san.budget["industry"]) + int(san.budget["health"]) + int(san.budget["science"])
	t.assert_eq(b_sum, 100, "Sanitizer deve garantir soma orçamentária exata de 100%% (obtido %d)" % b_sum)
	var clean_bp_name: String = str((san.blueprints[0] as Dictionary).get("name", ""))
	t.assert_true(clean_bp_name.length() <= 32 and clean_bp_name.find("\n") == -1, "Nome de blueprint deve ser higienizado (<= 32 chars, sem controle)")

	# 3. National Oil Industry Program (Self-Sufficiency for Japan) & Zero-Clone EconomySystem.preview_turn()
	var st_jpn: RefCounted = GameStateScript.create_new("jpn", catalog, 193801)
	st_jpn.nation["treasury"] = 250.0
	st_jpn.nation["industry"] = 70.0
	st_jpn.nation["research_points"] = 80.0
	var mults_jpn: Dictionary = CabinetSystemScript.compute_multipliers(st_jpn, catalog)

	var tr_before_preview: float = float(st_jpn.nation["treasury"])
	var prev0: Dictionary = EconomySystemScript.preview_turn(st_jpn, catalog, mults_jpn, st_jpn.budget)
	t.assert_near(float(st_jpn.nation["treasury"]), tr_before_preview, 0.001, "preview_turn deve ser 100%% read-only (zero mutação em GameState)")
	var oil_delta_lvl0: float = float(prev0.get("oil_delta", 0.0))

	var up1: Dictionary = EconomySystemScript.invest_national_oil_industry(st_jpn, catalog)
	var up2: Dictionary = EconomySystemScript.invest_national_oil_industry(st_jpn, catalog)
	var up3: Dictionary = EconomySystemScript.invest_national_oil_industry(st_jpn, catalog)
	t.assert_true(bool(up1["ok"]) and bool(up2["ok"]) and bool(up3["ok"]), "Programa Nacional de Indústria Petrolífera deve evoluir Nível 1 -> 2 -> 3")
	t.assert_eq(st_jpn.oil_industry_level, 3, "oil_industry_level deve alcançar Nível 3")
	var prev3: Dictionary = EconomySystemScript.preview_turn(st_jpn, catalog, mults_jpn, st_jpn.budget)
	t.assert_near(float(prev3["oil_delta"]) - oil_delta_lvl0, 10.0, 0.15, "Nível 3 da Indústria Petrolífera deve adicionar +10 Petróleo/turno permanentes")

	# 4. Battlefront [MÁX] + [⚔ ENVIAR OFENSIVA] + Weekly Front Progression
	var st_war: RefCounted = GameStateScript.create_new("bra", catalog, 193801)
	st_war.nation["divisions"] = 14
	var front: Dictionary = BlocAIScript.open_front(st_war, catalog, "deu")
	var fid: String = str(front["id"])
	var max_res: Dictionary = BlocAIScript.assign_max_divisions_to_front(st_war, fid)
	t.assert_true(bool(max_res["ok"]), "Botão MÁX deve enviar todas as divisões livres para a frente")
	t.assert_eq(st_war.get_free_divisions(), 0, "Após MÁX, reserva livre deve ir a 0")
	t.assert_eq(int((st_war.fronts[0] as Dictionary)["player_divisions_assigned"]), 14, "Todas as 14 divisões devem estar alocadas na frente")

	var off_res: Dictionary = BlocAIScript.launch_front_offensive(st_war, catalog, fid)
	t.assert_true(bool(off_res["ok"]), "Botão Enviar / Lançar Ofensiva deve lançar assalto com sucesso")
	t.assert_true(bool((st_war.fronts[0] as Dictionary).get("offensive_launched", false)), "Frente deve ficar marcada com offensive_launched = true")
	var prog_after_launch: float = float((st_war.fronts[0] as Dictionary).get("progress", 0.0))
	t.assert_true(prog_after_launch > 0.0, "Lançar Ofensiva deve gerar avanço tático inicial imediato (obtido %.1f)" % prog_after_launch)

	WeeklyClockSystemScript.advance_one_week(st_war, catalog, false) # Week 2 -> weekly combat step!
	var prog_after_wk2: float = float((st_war.fronts[0] as Dictionary).get("progress", 0.0))
	t.assert_true(prog_after_wk2 != prog_after_launch, "Relógio semanal deve fazer a frente progredir semana a semana (Sem 2: %.1f -> %.1f)" % [prog_after_launch, prog_after_wk2])

	# 5. Live Scene Verification: Compact 128KB ID Grid, Baked Blue Edges, Free Vertical Pan, 1:1 3D Anchoring,
	#    Liquid Glass BackBufferCopy + Borderless Cards, 3-SubViewport Gating, Separated Pause/Speed & Complete Glossary!
	var main: Control = MainScene.instantiate() as Control
	tree.root.add_child(main)
	await tree.process_frame

	var map_vp: SubViewport = main.get_node("GameShell/MapViewportContainer").get_child(0) as SubViewport
	var world_map: Node2D = map_vp.get_child(0) as Node2D
	var workshop_tab: Control = main.get_node("GameShell/Stage/WorkshopTab") as Control
	var aud_mgr: RefCounted = main.get("_audio_mgr") as RefCounted

	# AudioManager era memory lifecycle: only 1 Era stream kept loaded in RAM
	aud_mgr.call("set_era_music", 1, 0.0)
	aud_mgr.call("set_era_music", 2, 0.0)
	aud_mgr.call("set_era_music", 3, 0.0)
	t.assert_true(int(aud_mgr.call("get_loaded_era_music_count")) <= 1, "AudioManager deve manter no máximo 1 trilha de Era em RAM por vez")
	aud_mgr.call("set_era_music", 1, 0.0)

	# SubViewport gating on TitleScreen: both Map and Hangar disabled (0.0 ms GPU)
	t.assert_eq(map_vp.render_target_update_mode, SubViewport.UPDATE_DISABLED, "Na TitleScreen, SubViewport do Mapa deve ficar UPDATE_DISABLED")
	t.assert_false(bool(workshop_tab.call("is_hangar_active")), "Na TitleScreen, Hangar 3D deve ficar desativado")

	# Pre-baked 128 KB binary hit-grid (0 ms CPU pixel scan, 0 MB Image RAM spike!)
	t.assert_true(bool(world_map.call("has_loaded_baked_hitgrid")), "WorldMap25D deve carregar grade binária pré-assada world_hitgrid.bin (< 1 ms)")
	t.assert_eq(int(world_map.call("get_id_grid_byte_size")), 512 * 256, "Grade de clique cartográfico deve ocupar exatamente 128 KB (512x256 bytes)")
	t.assert_eq(str(world_map.call("pick_country_at_pixel", Vector2(727.0, 635.0))), "bra", "Grade compacta 128 KB deve identificar o Brasil com precisão")
	t.assert_eq(str(world_map.call("pick_country_at_pixel", Vector2(1805.0, 326.0))), "jpn", "Grade compacta 128 KB deve identificar o Japão com precisão")

	# TitleScreen Credits & Clean Footer check (v0.7.0 + Alexandre Hackbardt Bolsoni, zero generic technical tagline)
	var title_screen: Control = main.get_node("TitleScreen") as Control
	var title_txt: String = _collect_all_label_text(title_screen)
	t.assert_contains(title_txt, "v1.1.1", "Menu Inicial deve exibir a versão v1.1.1")
	t.assert_contains(title_txt, "Alexandre Hackbardt Bolsoni", "Menu Inicial deve creditar o desenvolvedor Alexandre Hackbardt Bolsoni")
	t.assert_true(title_txt.find("100% OFFLINE") == -1 and title_txt.find("SIMULAÇÃO DETERMINÍSTICA") == -1, "Menu Inicial não deve mais exibir textos técnicos genéricos")

	# Verify baked Blue channel edges in world_id_map.png
	var id_tex: Texture2D = load("res://assets/map/world_id_map.png") as Texture2D
	var id_img: Image = id_tex.get_image()
	if id_img.is_compressed():
		id_img.decompress()
	var blue_edge_hits: int = 0
	for sy: int in range(0, id_img.get_height(), 4):
		for sx: int in range(0, id_img.get_width(), 4):
			var c_px: Color = id_img.get_pixel(sx, sy)
			if c_px.g > 0.5 and c_px.b > 0.5:
				blue_edge_hits += 1
	t.assert_true(blue_edge_hits >= 500, "world_id_map.png deve conter bordas internas pré-gravadas no canal Azul (encontrados %d pontos)" % blue_edge_hits)

	# Enter Campaign on Map Tab
	main.enter_campaign(st_war)
	await tree.process_frame
	var advisor_overlay: Control = main.get_node("AdvisorLayer/AdvisorOverlay") as Control
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	await tree.process_frame

	t.assert_eq(map_vp.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "Na aba Mapa, SubViewport do Mapa deve estar UPDATE_ALWAYS")
	t.assert_false(bool(workshop_tab.call("is_hangar_active")), "Na aba Mapa, Hangar 3D deve permanecer desativado (0.0 ms)")

	# Liquid Glass BackBufferCopy + Borderless Materials
	var bb: Node = main.get_node_or_null("GameShell/LiquidGlassBackBuffer")
	t.assert_true(bb is BackBufferCopy, "GameShell deve possuir BackBufferCopy compartilhado para o Liquid Glass")
	var top_hud: PanelContainer = main.get_node("GameShell/TopHud") as PanelContainer
	var bottom_nav: PanelContainer = main.get_node("GameShell/BottomNav") as PanelContainer
	var map_tab: PanelContainer = main.find_child("MapTab", true, false) as PanelContainer
	t.assert_true(top_hud.material is ShaderMaterial, "TopHud deve aplicar ShaderMaterial Liquid Glass")
	t.assert_true(bottom_nav.material is ShaderMaterial, "BottomNav deve aplicar ShaderMaterial Liquid Glass")
	t.assert_true(map_tab.material is ShaderMaterial, "MapTab deve aplicar ShaderMaterial Liquid Glass")
	var map_sb: StyleBoxFlat = map_tab.get_theme_stylebox("panel") as StyleBoxFlat
	t.assert_eq(map_sb.border_width_left + map_sb.border_width_top + map_sb.border_width_right + map_sb.border_width_bottom, 0, "Cartões Liquid Glass devem ter 0px de borda rígida")

	# Separated Pause (Phosphor Play/Pause SVG icon) and Speed ([1x/5x/10x]) buttons + aligned TopHud metrics!
	var pause_btn: Button = top_hud.find_child("PauseToggleButton", true, false) as Button
	var speed_btn: Button = top_hud.find_child("TimeSpeedButton", true, false) as Button
	t.assert_true(pause_btn != null and speed_btn != null, "TopHud deve separar PauseToggleButton e TimeSpeedButton")
	t.assert_true(pause_btn.icon != null and pause_btn.text.is_empty(), "Botão de Pausa deve usar ícone vetorial Phosphor SVG (sem emoji em texto)")
	speed_btn.pressed.emit() # 1x -> 5x while still paused!
	t.assert_eq(speed_btn.text, "5x", "Botão de Velocidade deve mudar 1x -> 5x independentemente da Pausa")
	t.assert_true(bool(top_hud.call("is_clock_paused")), "Pausa deve permanecer pausada ao trocar velocidade")
	pause_btn.pressed.emit() # Play!
	t.assert_false(bool(top_hud.call("is_clock_paused")), "Tocar em Play deve ativar o relógio preservando 5x")
	t.assert_eq(speed_btn.text, "5x", "Velocidade 5x deve ser mantida após retomar da pausa")
	pause_btn.pressed.emit() # Pause back

	# Verify exact horizontal/vertical alignment of TopHud metric icon + caption row
	for seg_name: String in ["HudSeg_TENSAO", "HudSeg_CAIXA", "HudSeg_APROV", "HudSeg_ESTADO"]:
		var seg_node: Control = top_hud.find_child(seg_name, true, false) as Control
		t.assert_true(seg_node != null, "TopHud deve conter segmento alinhado %s" % seg_name)
		if seg_node != null:
			var ic_r: Control = seg_node.find_child("MetricIcon", true, false) as Control
			var cap_l: Control = seg_node.find_child("CaptionLabel", true, false) as Control
			t.assert_true(ic_r != null and cap_l != null, "%s deve possuir MetricIcon e CaptionLabel alinhados" % seg_name)
			if ic_r != null and cap_l != null:
				var ic_cy: float = ic_r.get_global_rect().get_center().y
				var cap_cy: float = cap_l.get_global_rect().get_center().y
				t.assert_true(absf(ic_cy - cap_cy) <= 3.0, "%s: ícone e legenda devem ficar centralizados no mesmo eixo vertical (diff=%.1f px)" % [seg_name, absf(ic_cy - cap_cy)])

	# Zero-Copy Liquid Glass disables BackBufferCopy completely in Ultra-Leve / Eco modes!
	main.call("_apply_performance_specs", PerformanceManagerScript.get_tier_specs("ultra_light"))
	t.assert_true(HollowayThemeScript.is_liquid_glass_zero_copy(), "Ultra-Leve deve trocar materiais para Liquid Glass Zero-Copy")
	t.assert_eq((bb as BackBufferCopy).copy_mode, BackBufferCopy.COPY_MODE_DISABLED, "Ultra-Leve deve desativar BackBufferCopy completamente (0 tile-flush)")
	main.call("_apply_performance_specs", PerformanceManagerScript.get_tier_specs("balanced"))
	t.assert_false(HollowayThemeScript.is_liquid_glass_zero_copy(), "Equilibrado deve restaurar Liquid Glass refrativo")
	t.assert_eq((bb as BackBufferCopy).copy_mode, BackBufferCopy.COPY_MODE_VIEWPORT, "Equilibrado no Mapa deve reativar BackBufferCopy")

	# Free Vertical Pan & 1:1 3D Camera Anchoring
	var cam2d: Camera2D = world_map.get("_camera_2d") as Camera2D
	var min_z: float = float(cam2d.call("get_dynamic_min_zoom"))
	var v_bounds: Vector2 = cam2d.call("get_vertical_pan_bounds", min_z) as Vector2
	t.assert_true((v_bounds.y - v_bounds.x) >= 120.0, "Navegação vertical deve estar destravada mesmo no zoom mínimo (amplitude %.1f px)" % (v_bounds.y - v_bounds.x))

	var minis_3d: Node3D = world_map.get("_miniatures_3d") as Node3D
	var cam3d: Camera3D = minis_3d.get("camera_3d") as Camera3D
	cam2d.call("focus_pixel", Vector2(1060.0, 260.0), 3.6, true)
	var expected_3d_x: float = (cam2d.position.x - 1024.0) * 0.01
	var expected_3d_z: float = (cam2d.position.y - 512.0) * 0.01
	var vp_eff: Vector2 = cam2d.call("get_effective_viewport_size") as Vector2
	var expected_3d_sz: float = (vp_eff.y / cam2d.zoom.x) * 0.01
	t.assert_near(cam3d.position.x, expected_3d_x, 0.002, "Camera3D X deve ancorar 1:1 com a câmera 2D sem lag")
	t.assert_near(cam3d.position.z, expected_3d_z, 0.002, "Camera3D Z deve ancorar 1:1 com a câmera 2D sem lag")
	t.assert_near(cam3d.size, expected_3d_sz, 0.005, "Camera3D ortho size deve casar 1:1 sem distorção de clamp")

	# Battlefront UI buttons on MapTab ([MÁX] + [⚔ ENVIAR OFENSIVA])
	t.assert_true(map_tab.find_child("FrontMaxBtn_" + fid, true, false) != null, "MapTab deve exibir botão MÁX na frente ativa")
	t.assert_true(map_tab.find_child("LaunchOffensiveBtn_" + fid, true, false) != null, "MapTab deve exibir botão Enviar Ofensiva na frente ativa")

	# Switch to CountryTab -> Map SubViewport freezes (0.0 ms GPU for Liquid Glass!), OilIndustryCard visible!
	main.call("_on_tab_selected", "country")
	await tree.process_frame
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	t.assert_eq(map_vp.render_target_update_mode, SubViewport.UPDATE_DISABLED, "Na aba País, SubViewport do Mapa deve congelar em UPDATE_DISABLED")
	t.assert_false(bool(workshop_tab.call("is_hangar_active")), "Na aba País, Hangar 3D deve ficar desativado")
	var country_tab: Control = main.get_node("GameShell/Stage/CountryTab") as Control
	t.assert_true(country_tab.find_child("OilIndustryCard", true, false) != null, "CountryTab deve exibir o cartão Indústria Petrolífera Nacional")

	# Switch to WorkshopTab -> Map stays frozen, Hangar 3D wakes up!
	main.call("_on_tab_selected", "workshop")
	await tree.process_frame
	if advisor_overlay.visible:
		advisor_overlay.call("_close_overlay")
	t.assert_eq(map_vp.render_target_update_mode, SubViewport.UPDATE_DISABLED, "Na aba Oficina, SubViewport do Mapa deve continuar congelado")
	t.assert_true(bool(workshop_tab.call("is_hangar_active")), "Na aba Oficina, Hangar 3D deve ativar UPDATE_ALWAYS")

	# Complete Glossary Sheet Check (covers $M/$B, MIN, PET, ALI, P&D, CORRIDA, CIBER, Espionagem, Guerra & Petróleo)
	main.call("_open_complete_glossary", "map")
	var help_sheet: Control = main.get_node("HelpLayer/GlobalHelpBottomSheet") as Control
	t.assert_true(help_sheet.visible, "Glossário completo deve abrir no GlobalHelpBottomSheet")
	var glossary_txt: String = _collect_all_label_text(help_sheet)
	for kw: String in ["$ mil", "$ M", "$ B", "MIN", "PET", "ALI", "P&D", "CORRIDA", "CIBER", "Espionagem", "Indústria Petrolífera", "ENVIAR OFENSIVA"]:
		t.assert_contains(glossary_txt, kw, "Glossário completo deve explicar claramente '%s'" % kw)
	help_sheet.call("close_sheet")

	# SettingsModal 6 Performance Presets check (including Ultra-Leve 2 GB RAM)
	var settings_modal: Control = main.get_node("SettingsLayer/SettingsModal") as Control
	settings_modal.call("open_modal", main.get("settings"), null, TEST_SEC_SETTINGS, TEST_SEC_SAVE)
	for preset_id: String in ["auto", "ultra_light", "eco", "balanced", "high", "ultra"]:
		t.assert_true(settings_modal.find_child("PerfPreset_" + preset_id, true, false) != null, "SettingsModal deve exibir botão de performance '%s'" % preset_id)
	settings_modal.call("close_modal")

	for cp: String in [TEST_SEC_SETTINGS, "user://settings.json"]:
		if FileAccess.file_exists(cp):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cp))

	main.queue_free()
	await tree.process_frame


static func _collect_all_label_text(node: Node) -> String:
	var acc: String = ""
	if node is Label:
		acc += (node as Label).text + "\n"
	for ch: Node in node.get_children():
		acc += _collect_all_label_text(ch)
	return acc
