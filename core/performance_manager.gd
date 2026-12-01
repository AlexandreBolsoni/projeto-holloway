class_name PerformanceManager
extends RefCounted
## Motor de Otimização Mobile Extrema (Piso 2 GB RAM até Flagships 120 Hz):
## - 5 perfis efetivos ("ultra_light", "eco", "balanced", "high", "ultra") + "auto".
## - Detecção real de RAM física (OS.get_memory_info), GPU (RenderingServer) e núcleos de CPU.
## - Em "ultra_light" (≤ 2,5 GB) e "eco" (3–4 GB): Liquid Glass Analítico Zero-Copy (0 BackBufferCopy),
##   3D em meia-resolução (stretch_shrink=2, -75% pixels), sem grão fullscreen e renderização sob demanda.
## - Governador dinâmico anti-travamento: desce suavemente 1 degrau (até "ultra_light") se o frame
##   médio ultrapassar 22 ms (< 45 FPS) por 2,5 s contínuos.

const PRESET_AUTO: String = "auto"
const PRESET_ULTRA_LIGHT: String = "ultra_light"
const PRESET_ECO: String = "eco"
const PRESET_BALANCED: String = "balanced"
const PRESET_HIGH: String = "high"
const PRESET_ULTRA: String = "ultra"

const TIER_ORDER: Array[String] = [
	PRESET_ULTRA_LIGHT,
	PRESET_ECO,
	PRESET_BALANCED,
	PRESET_HIGH,
	PRESET_ULTRA
]
const VALID_SETTINGS: Array[String] = [
	PRESET_AUTO,
	PRESET_ULTRA_LIGHT,
	PRESET_ECO,
	PRESET_BALANCED,
	PRESET_HIGH,
	PRESET_ULTRA
]

const ULTRA_LIGHT_GPU_TOKENS: Array[String] = [
	"mali-4", "mali-t", "mali-g31", "powervr ge8100", "powervr ge8300", "powervr ge8320",
	"adreno 3", "adreno 4", "adreno 504", "adreno 505", "adreno 506",
	"vivante", "tegra 3", "tegra 4", "swiftshader", "llvmpipe", "lavapipe",
	"android emulator", "goldfish", "ranchu", "virgl", "software"
]

const LOW_END_GPU_TOKENS: Array[String] = [
	"mali-g51", "mali-g52", "mali-g57", "mali-g68",
	"powervr", "adreno 5", "adreno 610", "adreno 612", "adreno 616", "adreno 618", "adreno 619"
]

const HIGH_END_GPU_TOKENS: Array[String] = [
	"rtx", "gtx", "radeon rx", "apple m", "adreno 7", "adreno 8",
	"immortalis", "mali-g715", "mali-g720", "xclipse"
]

const RAM_ULTRA_LIGHT_THRESHOLD_MB: int = 2800 # Dispositivos de 2 GB RAM (físico reportado ~1800–2500 MB)
const RAM_ECO_THRESHOLD_MB: int = 4600         # Dispositivos de 3–4 GB RAM (físico reportado ~2800–4100 MB)
const RAM_HIGH_MIN_MB: int = 6000              # Mínimo de 6 GB+ RAM para auto-promover a High

const FRAME_BUDGET_MS: float = 22.0 # < ~45 FPS
const DOWNGRADE_HOLD_SEC: float = 2.5
const HITCH_SPIKE_SEC: float = 0.14        # Engasgo perceptível (>= 140 ms)
const SEVERE_FREEZE_SEC: float = 0.45      # Travamento severo (>= 450 ms, conta como 2 engasgos)
const HITCH_DOWNGRADE_THRESHOLD: int = 3   # 3 engasgos acumulados -> reduz 1 nível gráfico progressivamente
const HITCH_DECAY_WINDOW_SEC: float = 8.0

var active_tier: String = PRESET_BALANCED
var _avg_frame_ms: float = 16.6
var _slow_accum_sec: float = 0.0
var _hitch_count: int = 0
var _hitch_calm_sec: float = 0.0
var _governor_downgrades: int = 0


static func normalize_setting(raw_mode: String) -> String:
	var low: String = raw_mode.strip_edges().to_lower()
	if low == "standard":
		return PRESET_BALANCED
	if VALID_SETTINGS.has(low):
		return low
	return PRESET_AUTO


static func detect_system_ram_mb() -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	var mem_info: Dictionary = OS.get_memory_info()
	var phys_bytes: float = float(mem_info.get("physical", 0.0))
	if phys_bytes <= 0.0:
		return 0
	return int(roundf(phys_bytes / (1024.0 * 1024.0)))


static func detect_hardware_tier(
	gpu_name_override: String = "",
	cpu_cores_override: int = -1,
	ram_mb_override: int = -1
) -> String:
	var gpu_name: String = gpu_name_override
	if gpu_name.is_empty():
		if DisplayServer.get_name() == "headless":
			gpu_name = "headless"
		else:
			gpu_name = RenderingServer.get_video_adapter_name()
	var gpu_low: String = gpu_name.to_lower()
	var cores: int = cpu_cores_override if cpu_cores_override > 0 else OS.get_processor_count()
	var ram_mb: int = ram_mb_override if ram_mb_override >= 0 else detect_system_ram_mb()
	var is_mobile: bool = OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

	# 1. Piso absoluto de memória RAM (2 GB -> Ultra-Leve imediato para evitar kill do Android LMK)
	if ram_mb > 0 and ram_mb <= RAM_ULTRA_LIGHT_THRESHOLD_MB:
		return PRESET_ULTRA_LIGHT

	# 2. Dispositivos de entrada (3–4 GB RAM -> Econômico Zero-Copy)
	if ram_mb > 0 and ram_mb <= RAM_ECO_THRESHOLD_MB:
		return PRESET_ECO

	# 3. GPUs mobile de entrada/legado (mesmo se RAM não puder ser lida)
	for utok: String in ULTRA_LIGHT_GPU_TOKENS:
		if gpu_low.find(utok) != -1:
			return PRESET_ECO if (ram_mb <= 0 and not is_mobile) else PRESET_ULTRA_LIGHT

	for tok: String in LOW_END_GPU_TOKENS:
		if gpu_low.find(tok) != -1:
			return PRESET_ECO

	if cores > 0 and cores <= 4 and is_mobile:
		return PRESET_ULTRA_LIGHT if (ram_mb > 0 and ram_mb <= 3200) else PRESET_ECO

	# 4. Flagships / Desktop com GPU dedicada e RAM confortável
	if ram_mb <= 0 or ram_mb >= RAM_HIGH_MIN_MB:
		for htok: String in HIGH_END_GPU_TOKENS:
			if gpu_low.find(htok) != -1:
				return PRESET_HIGH

	return PRESET_BALANCED


static func get_tier_specs(tier: String) -> Dictionary:
	match tier:
		PRESET_ULTRA_LIGHT:
			return {
				"tier": PRESET_ULTRA_LIGHT,
				"scale": 0.60,
				"msaa": 0,
				"glass_quality": 0,
				"glass_zero_copy": true,
				"glass_blur_radius": 0.0,
				"secondary_shadows": false,
				"grain_enabled": false,
				"disable_ui_tweens": true,
				"disable_title_pan": true,
				"skip_shader_warmup": true,
				"mini_stretch_shrink": 2,
				"mini_fps_cap": 15,
				"low_processor_idle": true,
				"hangar_segments": 10,
				"max_fps": 30,
				"ram_budget_mb": 145,
				"label": "Ultra-Leve (2 GB RAM · Zero-Copy)"
			}
		PRESET_ECO:
			return {
				"tier": PRESET_ECO,
				"scale": 0.75,
				"msaa": 0,
				"glass_quality": 0,
				"glass_zero_copy": true,
				"glass_blur_radius": 0.0,
				"secondary_shadows": false,
				"grain_enabled": false,
				"disable_ui_tweens": false,
				"disable_title_pan": true,
				"skip_shader_warmup": true,
				"mini_stretch_shrink": 2,
				"mini_fps_cap": 30,
				"low_processor_idle": true,
				"hangar_segments": 16,
				"max_fps": 60,
				"ram_budget_mb": 220,
				"label": "Econômico (3–4 GB RAM · 60 FPS)"
			}
		PRESET_HIGH:
			return {
				"tier": PRESET_HIGH,
				"scale": 1.25,
				"msaa": 1,
				"glass_quality": 2,
				"glass_zero_copy": false,
				"glass_blur_radius": 2.4,
				"secondary_shadows": true,
				"grain_enabled": true,
				"disable_ui_tweens": false,
				"disable_title_pan": false,
				"skip_shader_warmup": false,
				"mini_stretch_shrink": 1,
				"mini_fps_cap": 60,
				"low_processor_idle": false,
				"hangar_segments": 48,
				"max_fps": 60,
				"ram_budget_mb": 380,
				"label": "Alta (1.25× + MSAA 2×)"
			}
		PRESET_ULTRA:
			return {
				"tier": PRESET_ULTRA,
				"scale": 1.50,
				"msaa": 2,
				"glass_quality": 2,
				"glass_zero_copy": false,
				"glass_blur_radius": 3.0,
				"secondary_shadows": true,
				"grain_enabled": true,
				"disable_ui_tweens": false,
				"disable_title_pan": false,
				"skip_shader_warmup": false,
				"mini_stretch_shrink": 1,
				"mini_fps_cap": 120,
				"low_processor_idle": false,
				"hangar_segments": 48,
				"max_fps": 120,
				"ram_budget_mb": 420,
				"label": "Ultra (1.50× + MSAA 4×)"
			}
		_:
			return {
				"tier": PRESET_BALANCED,
				"scale": 1.0,
				"msaa": 0,
				"glass_quality": 1,
				"glass_zero_copy": false,
				"glass_blur_radius": 1.6,
				"secondary_shadows": true,
				"grain_enabled": true,
				"disable_ui_tweens": false,
				"disable_title_pan": false,
				"skip_shader_warmup": false,
				"mini_stretch_shrink": 1,
				"mini_fps_cap": 60,
				"low_processor_idle": false,
				"hangar_segments": 32,
				"max_fps": 60,
				"ram_budget_mb": 300,
				"label": "Equilibrado (1.0× · 60 FPS)"
			}


static func resolve_specs(
	setting_mode: String,
	gpu_name_override: String = "",
	cpu_cores_override: int = -1,
	ram_mb_override: int = -1
) -> Dictionary:
	var norm: String = normalize_setting(setting_mode)
	var eff_tier: String = detect_hardware_tier(gpu_name_override, cpu_cores_override, ram_mb_override) if norm == PRESET_AUTO else norm
	var specs: Dictionary = get_tier_specs(eff_tier)
	specs["requested_mode"] = norm
	return specs


static func get_hardware_summary() -> Dictionary:
	var ram_mb: int = detect_system_ram_mb()
	var gpu_name: String = "Headless" if DisplayServer.get_name() == "headless" else RenderingServer.get_video_adapter_name()
	var cores: int = OS.get_processor_count()
	return {
		"ram_mb": ram_mb,
		"ram_gb_label": ("%.1f GB" % (float(ram_mb) / 1024.0)) if ram_mb > 0 else "N/D",
		"gpu_name": gpu_name,
		"cpu_cores": cores
	}


func configure_from_setting(
	setting_mode: String,
	gpu_name_override: String = "",
	cpu_cores_override: int = -1,
	ram_mb_override: int = -1
) -> Dictionary:
	var specs: Dictionary = resolve_specs(setting_mode, gpu_name_override, cpu_cores_override, ram_mb_override)
	active_tier = str(specs.get("tier", PRESET_BALANCED))
	_avg_frame_ms = 16.6
	_slow_accum_sec = 0.0
	_hitch_count = 0
	_hitch_calm_sec = 0.0
	_governor_downgrades = 0
	return specs


func get_active_specs() -> Dictionary:
	return get_tier_specs(active_tier)


func get_average_frame_ms() -> float:
	return _avg_frame_ms


func get_downgrade_count() -> int:
	return _governor_downgrades


## Reporta lentidão direta em transições de tela/aba (>= 220 ms) para degradação progressiva imediata!
func record_transition_duration_ms(elapsed_ms: float) -> Dictionary:
	if elapsed_ms < 220.0:
		return {}
	_hitch_count += 2 if elapsed_ms >= 500.0 else 1
	_hitch_calm_sec = 0.0
	if _hitch_count >= HITCH_DOWNGRADE_THRESHOLD:
		return _step_down_tier()
	return {}


## Atualiza média móvel de tempo de quadro + detector de travamentos/engasgos (inclusive freezes > 1s!).
## Retorna um dicionário de novas specs caso o governador decida baixar 1 nível; caso contrário {}.
func record_frame_delta(delta_sec: float) -> Dictionary:
	if delta_sec <= 0.0 or delta_sec > 6.0:
		return {}

	# 1. Detector progressivo de engasgos e congelamentos (até 6s; antes >1s era descartado!)
	if delta_sec >= HITCH_SPIKE_SEC:
		_hitch_count += 2 if delta_sec >= SEVERE_FREEZE_SEC else 1
		_hitch_calm_sec = 0.0
		if _hitch_count >= HITCH_DOWNGRADE_THRESHOLD:
			return _step_down_tier()
	else:
		_hitch_calm_sec += delta_sec
		if _hitch_calm_sec >= HITCH_DECAY_WINDOW_SEC:
			_hitch_calm_sec = 0.0
			_hitch_count = maxi(0, _hitch_count - 1)

	# 2. Média móvel sustentada (< 45 FPS contínuos por 2,5 s)
	var clamped_delta: float = minf(delta_sec, 0.25)
	var frame_ms: float = clamped_delta * 1000.0
	_avg_frame_ms = lerpf(_avg_frame_ms, frame_ms, 0.12)

	if _avg_frame_ms > FRAME_BUDGET_MS:
		_slow_accum_sec += clamped_delta
		if _slow_accum_sec >= DOWNGRADE_HOLD_SEC:
			return _step_down_tier()
	else:
		_slow_accum_sec = maxf(0.0, _slow_accum_sec - clamped_delta * 0.5)
	return {}


func _step_down_tier() -> Dictionary:
	_slow_accum_sec = 0.0
	_hitch_count = 0
	_hitch_calm_sec = 0.0
	var idx: int = TIER_ORDER.find(active_tier)
	if idx > 0:
		active_tier = TIER_ORDER[idx - 1]
		_governor_downgrades += 1
		_avg_frame_ms = 16.6
		return get_tier_specs(active_tier)
	return {}
