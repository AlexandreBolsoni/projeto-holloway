extends SceneTree
## Harness de Benchmark Gráfico Real GLES3 & Captura A/B (OS-0 · Pacote A v1.2)
## IMPORTANTE: Executar SEM --headless (exige superfície/GPU real GLES3!).
## Uso:
##   godot --path projeto-holloway --script res://tools/benchmark_graphics_ab.gd -- --tag=M0_H0 --tier=balanced --frames=1800
##   godot --path projeto-holloway --script res://tools/benchmark_graphics_ab.gd -- --tag=H1 --tier=ultra --hangar-test=H1 --quick

const MainScene = preload("res://scenes/main.tscn")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const FreeModeStateScript = preload("res://core/free_mode/free_mode_state.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")

const DEFAULT_OUT_DIR: String = "C:/Users/Usuario/.gemini/antigravity/brain/6529a841-c5ae-4900-b939-89d85d94a0d7/scratch/gfx_ab"


func _parse_args() -> Dictionary:
	var cfg: Dictionary = {
		"tag": "M0_H0",
		"tier": "balanced",
		"frames": 1800,
		"warmup": 90,
		"quick": false,
		"hangar_only": false,
		"hangar_test": "AUTO",
		"out_dir": DEFAULT_OUT_DIR
	}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			cfg["tag"] = arg.substr(6)
		elif arg.begins_with("--tier="):
			cfg["tier"] = arg.substr(7)
		elif arg.begins_with("--frames="):
			cfg["frames"] = maxi(60, int(arg.substr(9)))
		elif arg.begins_with("--warmup="):
			cfg["warmup"] = maxi(15, int(arg.substr(9)))
		elif arg == "--quick":
			cfg["quick"] = true
			cfg["frames"] = 180
			cfg["warmup"] = 30
		elif arg == "--hangar-only":
			cfg["hangar_only"] = true
		elif arg.begins_with("--hangar-test="):
			cfg["hangar_test"] = arg.substr(14)
		elif arg.begins_with("--out-dir="):
			cfg["out_dir"] = arg.substr(10)
	return cfg


func _init() -> void:
	call_deferred("_run_benchmark")


func _run_benchmark() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("BENCHMARK_ABORTED: --headless NAO pode ser usado para benchmark grafico ou capturas A/B reais (exige GPU/GLES3).")
		quit(2)
		return

	var cfg: Dictionary = _parse_args()
	var tag: String = str(cfg["tag"])
	var tier: String = PerformanceManagerScript.normalize_setting(str(cfg["tier"]))
	if tier == PerformanceManagerScript.PRESET_AUTO:
		tier = PerformanceManagerScript.PRESET_BALANCED
	var sample_frames: int = int(cfg["frames"])
	var warmup_frames: int = int(cfg["warmup"])
	var out_dir: String = str(cfg["out_dir"]).rstrip("/") + "/" + tag
	DirAccess.make_dir_recursive_absolute(out_dir)

	var win: Window = root
	win.size = Vector2i(540, 960)
	await process_frame
	await process_frame

	var main: Control = MainScene.instantiate() as Control
	root.add_child(main)
	await process_frame
	await process_frame

	var settings_ref: RefCounted = main.get("settings") as RefCounted
	if settings_ref != null:
		settings_ref.set("advisor_enabled", false)
		settings_ref.set("graphics_quality", tier)
	var specs: Dictionary = PerformanceManagerScript.get_tier_specs(tier)
	if main.has_method("_apply_performance_specs"):
		main.call("_apply_performance_specs", specs)
	await process_frame
	await process_frame

	var cat: RefCounted = CatalogLoaderScript.new()
	cat.load_all()

	var report: Dictionary = {
		"tag": tag,
		"tier": tier,
		"hangar_test": str(cfg["hangar_test"]),
		"sample_mode": "smoke_only_not_for_percentiles" if bool(cfg["quick"]) else "full_percentile_run",
		"warmup_frames": warmup_frames,
		"sampled_frames_per_scenario": sample_frames,
		"environment": {
			"godot_version": Engine.get_version_info().get("string", ""),
			"build_type": "debug" if OS.is_debug_build() else "release",
			"os": OS.get_name(),
			"gpu_adapter": RenderingServer.get_video_adapter_name(),
			"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
			"rendering_method": ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"),
			"window_size": [win.size.x, win.size.y],
			"viewport_size": [int(root.get_visible_rect().size.x), int(root.get_visible_rect().size.y)],
			"render_scale": float(specs.get("scale", 1.0)),
			"msaa_3d": int(specs.get("msaa", 0)),
			"map_fx_quality": int(specs.get("map_fx_quality", 0)),
			"fps_cap": int(specs.get("max_fps", 60)),
			"screen_refresh_rate": DisplayServer.screen_get_refresh_rate(),
			"external_gpu_profiler": "unavailable_in_desktop_script",
			"notes": [
				"engine_process_ms usa Performance.TIME_PROCESS (tempo de frame do motor, NAO tempo exclusivo de GPU).",
				"render_mem_mb e contadores de draw calls sao estimativas reportadas pela Godot (podem atualizar a cada ~1s e retornar 0 em release)."
			]
		},
		"scenarios": {}
	}

	var story_st: RefCounted = GameStateScript.create_new("bra", cat, 193801)
	story_st.era = 1
	main.call("enter_campaign", story_st)
	await process_frame
	await process_frame
	var adv: Control = main.get("_advisor_overlay") as Control
	if adv != null:
		adv.call("_close_overlay")

	if not bool(cfg["hangar_only"]):
		# Cenário 1: Mapa História (Era I - Europa/Atlântico)
		var wm: Node = main.get("_world_map") as Node
		if wm != null and wm.has_method("focus_on_country"):
			wm.call("focus_on_country", "deu", true)
		var s_map_story: Dictionary = await _measure_and_capture("story_map_era1", out_dir + "/M_story_era1.png", warmup_frames, sample_frames)
		report["scenarios"]["story_map_era1"] = s_map_story

		# Cenário 2: Mapa Modo Livre (40 Nações, Brasil/América do Sul & Atlântico)
		var fm_st: RefCounted = FreeModeStateScript.create_new("bra", 202612)
		if fm_st.has_method("ensure_valid_cabinet"):
			fm_st.call("ensure_valid_cabinet")
		main.call("_enter_free_mode", fm_st)
		await process_frame
		await process_frame
		if adv != null:
			adv.call("_close_overlay")
		var fm_shell: Control = main.get("_free_mode_shell") as Control
		if fm_shell != null and fm_shell.has_method("_focus_territory"):
			fm_shell.call("_focus_territory", "deu", true)
		var s_map_free: Dictionary = await _measure_and_capture("free_mode_map", out_dir + "/M_free_mode.png", warmup_frames, sample_frames)
		report["scenarios"]["free_mode_map"] = s_map_free

		# Volta para Story Mode para medir Hangar 3D
		main.call("enter_campaign", story_st)
		await process_frame
		await process_frame
		if adv != null:
			adv.call("_close_overlay")

	# Cenários 3-5: Hangar 3D (Tanque, Avião, Navio) com gate isolado H0..H5
	main.call("_on_tab_selected", "workshop")
	await process_frame
	await process_frame
	if adv != null:
		adv.call("_close_overlay")

	var wtab: Control = main.get("_workshop_tab") as Control
	var hangar: Node3D = wtab.get("_hangar_3d") as Node3D if wtab != null else null
	var h_gate: String = str(cfg["hangar_test"]).strip_edges().to_upper()
	if hangar != null and h_gate != "AUTO" and hangar.has_method("apply_experiment_gate"):
		hangar.call("apply_experiment_gate", h_gate)
		await process_frame
		await process_frame

	for vtype: String in ["tank", "aircraft", "ship"]:
		if wtab != null and wtab.has_method("_select_vehicle"):
			wtab.call("_select_vehicle", vtype)
		await process_frame
		await process_frame
		if hangar != null:
			# Posição fixa reprodutível da câmera orbital para comparação A/B exata
			hangar.set("_yaw", 0.58)
			hangar.set("_pitch", 0.34)
			hangar.set("_idle_time", 0.0)
			if hangar.has_method("_update_camera_orbit"):
				hangar.call("_update_camera_orbit")
		var h_metrics: Dictionary = await _measure_and_capture("hangar_" + vtype, out_dir + "/H_" + vtype + ".png", warmup_frames, sample_frames)
		if hangar != null and hangar.has_method("get_render_stats"):
			h_metrics["hangar_render_stats"] = hangar.call("get_render_stats")
		report["scenarios"]["hangar_" + vtype] = h_metrics

	var json_path: String = out_dir + "/benchmark_report.json"
	var f: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()

	print("BENCHMARK_SAVED: %s" % json_path)
	for sk: Variant in (report["scenarios"] as Dictionary).keys():
		var sc: Dictionary = (report["scenarios"] as Dictionary)[sk] as Dictionary
		print("  [%s] avg=%.2fms p95=%.2fms p99=%.2fms worst=%.2fms draw_calls=%d video_mem=%.1fMB" % [
			str(sk),
			float(sc.get("frame_delta_avg_ms", 0.0)),
			float(sc.get("frame_delta_p95_ms", 0.0)),
			float(sc.get("frame_delta_p99_ms", 0.0)),
			float(sc.get("frame_delta_worst_ms", 0.0)),
			int(sc.get("godot_draw_calls", 0)),
			float(sc.get("godot_video_mem_mb", 0.0))
		])

	root.remove_child(main)
	main.queue_free()
	await process_frame
	quit(0)


func _measure_and_capture(label: String, png_path: String, warmup: int, frames: int) -> Dictionary:
	for _w: int in range(warmup):
		await process_frame

	var deltas_ms: Array[float] = []
	var proc_ms: Array[float] = []
	deltas_ms.resize(frames)
	proc_ms.resize(frames)

	var prev_us: int = Time.get_ticks_usec()
	for i: int in range(frames):
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		deltas_ms[i] = float(now_us - prev_us) / 1000.0
		prev_us = now_us
		proc_ms[i] = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0

	var img: Image = root.get_texture().get_image()
	var save_err: int = -1
	if img != null:
		save_err = img.save_png(png_path)

	var sorted_d: Array[float] = deltas_ms.duplicate()
	sorted_d.sort()
	var sum_d: float = 0.0
	var sum_p: float = 0.0
	for i: int in range(frames):
		sum_d += deltas_ms[i]
		sum_p += proc_ms[i]
	var avg_d: float = sum_d / float(maxi(1, frames))
	var avg_p: float = sum_p / float(maxi(1, frames))
	var p95: float = sorted_d[clampi(int(floorf(float(frames) * 0.95)), 0, frames - 1)]
	var p99: float = sorted_d[clampi(int(floorf(float(frames) * 0.99)), 0, frames - 1)]
	var worst: float = sorted_d[frames - 1]
	var fps_1pct_low: float = 1000.0 / maxf(0.1, p99)

	return {
		"label": label,
		"screenshot": png_path,
		"screenshot_err": save_err,
		"frame_delta_avg_ms": roundf(avg_d * 100.0) / 100.0,
		"frame_delta_p95_ms": roundf(p95 * 100.0) / 100.0,
		"frame_delta_p99_ms": roundf(p99 * 100.0) / 100.0,
		"frame_delta_worst_ms": roundf(worst * 100.0) / 100.0,
		"fps_avg": roundf((1000.0 / maxf(0.1, avg_d)) * 10.0) / 10.0,
		"fps_1pct_low": roundf(fps_1pct_low * 10.0) / 10.0,
		"engine_process_avg_ms": roundf(avg_p * 100.0) / 100.0,
		"godot_draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"godot_video_mem_mb": roundf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0) * 100.0) / 100.0,
		"godot_texture_mem_mb": roundf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / (1024.0 * 1024.0) * 100.0) / 100.0,
		"godot_buffer_mem_mb": roundf(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / (1024.0 * 1024.0) * 100.0) / 100.0
	}
