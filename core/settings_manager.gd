class_name SettingsManager
extends RefCounted

const PerformanceManagerScript = preload("res://core/performance_manager.gd")

const DEFAULT_SETTINGS_PATH: String = "user://settings.json"
const ALL_ADVISOR_SCREENS: Array[String] = [
	"candidacy",
	"map",
	"cabinet",
	"country",
	"workshop",
	"free_mode_select",
	"free_candidacy",
	"free_map",
	"free_cabinet",
	"free_country",
	"free_workshop"
]

var graphics_quality: String = "auto" # "auto" | "eco" | "balanced" | "high" | "ultra"
var music_volume: float = 0.65
var ambience_volume: float = 0.60
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var master_muted: bool = false
var advisor_enabled: bool = true
var seen_advisor_screens: Array[String] = []


static func is_safe_user_path(path: String) -> bool:
	if path.is_empty():
		return false
	if not path.begins_with("user://"):
		return false
	if path.find("..") != -1 or path.find("\\") != -1:
		return false
	for i: int in range(path.length()):
		if path.unicode_at(i) < 32:
			return false
	return true


func to_dict() -> Dictionary:
	var seen_copy: Array = []
	for s: String in seen_advisor_screens:
		seen_copy.append(s)
	return {
		"graphics_quality": PerformanceManagerScript.normalize_setting(graphics_quality),
		"music_volume": roundf(clampf(music_volume, 0.0, 1.0) * 100.0) / 100.0,
		"ambience_volume": roundf(clampf(ambience_volume, 0.0, 1.0) * 100.0) / 100.0,
		"sfx_volume": roundf(clampf(sfx_volume, 0.0, 1.0) * 100.0) / 100.0,
		"voice_volume": roundf(clampf(voice_volume, 0.0, 1.0) * 100.0) / 100.0,
		"master_muted": master_muted,
		"advisor_enabled": advisor_enabled,
		"seen_advisor_screens": seen_copy
	}


func apply_dict(data: Dictionary) -> void:
	graphics_quality = PerformanceManagerScript.normalize_setting(str(data.get("graphics_quality", "auto")))
	var mv: float = float(data.get("music_volume", 0.65))
	var av: float = float(data.get("ambience_volume", 0.60))
	var sv: float = float(data.get("sfx_volume", 0.85))
	var vv: float = float(data.get("voice_volume", 0.90))
	music_volume = clampf(mv if is_finite(mv) else 0.65, 0.0, 1.0)
	ambience_volume = clampf(av if is_finite(av) else 0.60, 0.0, 1.0)
	sfx_volume = clampf(sv if is_finite(sv) else 0.85, 0.0, 1.0)
	voice_volume = clampf(vv if is_finite(vv) else 0.90, 0.0, 1.0)
	master_muted = bool(data.get("master_muted", false))
	advisor_enabled = bool(data.get("advisor_enabled", true))
	seen_advisor_screens.clear()
	var raw_seen: Variant = data.get("seen_advisor_screens", [])
	if typeof(raw_seen) == TYPE_ARRAY:
		for item: Variant in (raw_seen as Array):
			var sid: String = str(item).strip_edges()
			if not sid.is_empty() and sid.length() <= 32 and not seen_advisor_screens.has(sid):
				seen_advisor_screens.append(sid)


func load_settings(path: String = DEFAULT_SETTINGS_PATH) -> Dictionary:
	if not is_safe_user_path(path):
		return {"ok": false, "message": "Caminho de configurações bloqueado por segurança: %s" % path}
	if not FileAccess.file_exists(path):
		return {"ok": true, "existed": false}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "message": "Falha ao ler configurações em %s" % path}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "message": "JSON inválido em %s" % path}
	apply_dict(parsed as Dictionary)
	return {"ok": true, "existed": true}


func save_settings(path: String = DEFAULT_SETTINGS_PATH) -> Dictionary:
	if not is_safe_user_path(path):
		return {"ok": false, "message": "Caminho de configurações bloqueado por segurança: %s" % path}
	var base_dir: String = path.get_base_dir()
	if not base_dir.is_empty() and base_dir != "user:":
		var abs_dir: String = ProjectSettings.globalize_path(base_dir)
		DirAccess.make_dir_recursive_absolute(abs_dir)

	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Falha ao salvar configurações em %s" % path}
	var serialized: String = JSON.stringify(to_dict())
	f.store_string(serialized)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_dst)
	var ren_err: int = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if ren_err != OK:
		var direct_f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if direct_f == null:
			return {"ok": false, "message": "Falha ao promover arquivo temporário de configurações."}
		direct_f.store_string(serialized)
		direct_f.flush()
		direct_f.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
	return {"ok": true, "path": path}


func get_graphics_specs(gpu_name_override: String = "", cpu_cores_override: int = -1, ram_mb_override: int = -1) -> Dictionary:
	return PerformanceManagerScript.resolve_specs(graphics_quality, gpu_name_override, cpu_cores_override, ram_mb_override)


func should_show_advisor(screen_id: String) -> bool:
	return advisor_enabled and not seen_advisor_screens.has(screen_id)


func mark_advisor_seen(screen_id: String, path: String = DEFAULT_SETTINGS_PATH) -> void:
	if screen_id.is_empty():
		return
	if not seen_advisor_screens.has(screen_id):
		seen_advisor_screens.append(screen_id)
		save_settings(path)


func skip_all_advisor_tips(path: String = DEFAULT_SETTINGS_PATH) -> void:
	for sid: String in ALL_ADVISOR_SCREENS:
		if not seen_advisor_screens.has(sid):
			seen_advisor_screens.append(sid)
	save_settings(path)


func reset_advisor_tips(path: String = DEFAULT_SETTINGS_PATH) -> void:
	seen_advisor_screens.clear()
	advisor_enabled = true
	save_settings(path)


func reset_for_new_career(path: String = DEFAULT_SETTINGS_PATH) -> void:
	seen_advisor_screens.clear()
	advisor_enabled = true
	save_settings(path)
