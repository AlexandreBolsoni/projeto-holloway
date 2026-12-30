class_name SettingsModal
extends "res://scenes/ui/kit/era_modal.gd"
## Ajustes: som, imagem, conselheiro e partida salva. Mesma tela no menu e dentro do jogo.

signal settings_changed()
signal advisor_tips_reset_requested()
signal save_deleted()
signal about_licenses_requested()
signal save_and_exit_to_menu_requested()
signal modal_closed()

const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const ConfirmSheetScript = preload("res://scenes/ui/kit/confirm_sheet.gd")

const QUALITY: Array = [["auto", "Automática"], ["eco", "Leve"], ["balanced", "Média"], ["high", "Alta"]]
const QUALITY_NOTES: Dictionary = {
	"ultra_light": "Para aparelhos com 2 GB de memória. Desliga os efeitos.",
	"eco": "Para aparelhos com 3 ou 4 GB de memória.",
	"balanced": "Boa imagem sem gastar muita bateria.",
	"high": "Mapa e modelos mais nítidos.",
	"ultra": "Tudo no máximo. Gasta mais bateria."
}
const QUALITY_NAMES: Dictionary = {"ultra_light": "muito leve", "eco": "leve", "balanced": "média", "high": "alta", "ultra": "máxima"}

var _confirm: ColorRect
var _settings: RefCounted
var _settings_path: String = "user://settings.json"
var _save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
var _in_active_campaign: bool = false


func _ready() -> void:
	super._ready()
	_confirm = ConfirmSheetScript.new({"card": "ConfirmDeleteBox", "title": "ConfirmDeletePopupTitle", "body": "ConfirmDeletePopupBody", "accept": "ConfirmDeleteSaveButton", "cancel": "CancelDeleteSaveButton"})
	_confirm.name = "ConfirmDeletePopupOverlay"
	add_child(_confirm)


func open_modal(
	settings: RefCounted,
	audio_mgr: RefCounted = null,
	settings_path: String = "user://settings.json",
	save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH,
	in_active_campaign: bool = false
) -> void:
	_settings = settings
	_audio_mgr = audio_mgr
	_settings_path = settings_path
	_save_path = save_path
	_in_active_campaign = in_active_campaign
	_message = ""
	_confirm.visible = false
	_scroll.scroll_vertical = 0
	_rebuild()
	show_page()


func close_modal() -> void:
	_confirm.visible = false
	_save()
	hide_page()
	modal_closed.emit()


func close_confirm_delete_popup() -> bool:
	var was_open: bool = _confirm.visible
	_confirm.visible = false
	return was_open


func _save() -> void:
	if _settings != null:
		_settings.call("save_settings", _settings_path)


func _era() -> int:
	return clampi(int(_audio_mgr.get("current_era")), 1, 3) if _audio_mgr != null else 1


func _rebuild() -> void:
	if _settings == null:
		return
	begin(_era(), _audio_mgr)
	header("Ajustes")
	_build_sound()
	_build_image()
	_build_rest()
	footer.add_child(kit.main_btn("CloseSettingsButton", "Voltar ao jogo" if _in_active_campaign else "Voltar", close_modal))
	if _in_active_campaign:
		var out: Button = kit.link("SaveAndExitToMenuButton", "Salvar e sair", func() -> void:
			_save()
			hide_page()
			save_and_exit_to_menu_requested.emit()
		)
		out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		footer.add_child(out)
	finish()


func _build_sound() -> void:
	var muted_all: bool = bool(_settings.get("master_muted"))
	body.add_child(kit.gap(8.0))
	body.add_child(kit.check_row("MasterMuteToggleButton", "Som", "Desligado" if muted_all else "Ligado", not muted_all, func(on: bool) -> void:
		_settings.set("master_muted", not on)
		_apply_audio()
		_rebuild()
	))
	if muted_all:
		return
	for it: Array in [["music_volume", "Música"], ["ambience_volume", "Ambiente"], ["sfx_volume", "Efeitos"], ["voice_volume", "Vozes"]]:
		var key: String = str(it[0])
		body.add_child(kit.slider_row("Slider_%s" % key, str(it[1]), float(_settings.get(key)), func(v: float) -> void:
			_settings.set(key, v)
			_apply_audio()
		))


func _build_image() -> void:
	var cur: String = str(_settings.get("graphics_quality"))
	var shown: String = str({"ultra_light": "eco", "ultra": "high"}.get(cur, cur))
	body.add_child(kit.gap(14.0))
	body.add_child(kit.head("Imagem", 20.0))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.segments(QUALITY, shown, _set_quality, "PerfPreset_"))
	body.add_child(kit.gap(8.0))
	var tier: String = str(PerformanceManagerScript.detect_hardware_tier())
	var text: String = str(QUALITY_NOTES.get(cur, ""))
	if cur == "auto":
		text = "Neste aparelho, a automática usa a %s." % str(QUALITY_NAMES[tier]) if QUALITY_NAMES.has(tier) else "O jogo escolhe sozinho pelo aparelho."
	body.add_child(kit.note(text))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.rule())
	if shown == "eco":
		body.add_child(kit.check_row("PerfPreset_ultra_light", "Aparelho com pouca memória", "Desliga os efeitos para não travar", cur == "ultra_light", func(on: bool) -> void: _set_quality("ultra_light" if on else "eco")))
	elif shown == "high":
		body.add_child(kit.check_row("PerfPreset_ultra", "Tudo no máximo", "Só para aparelhos fortes", cur == "ultra", func(on: bool) -> void: _set_quality("ultra" if on else "high")))


func _set_quality(id: String) -> void:
	_settings.set("graphics_quality", id)
	_save()
	settings_changed.emit()
	_rebuild()


func _build_rest() -> void:
	body.add_child(kit.check_row("AdvisorToggleButton", "Dicas do conselheiro", "", bool(_settings.get("advisor_enabled")), func(on: bool) -> void:
		_settings.set("advisor_enabled", on)
		_save()
		settings_changed.emit()
		_rebuild()
	))
	body.add_child(kit.row("ResetAdvisorTipsButton", "Rever as dicas", "", "", func() -> void:
		_settings.call("reset_advisor_tips", _settings_path)
		set_message("As dicas vão aparecer de novo.")
		advisor_tips_reset_requested.emit()
		_rebuild()
	))
	body.add_child(kit.row("OpenAboutLicensesButton", "Sobre e privacidade", "", "", func() -> void: about_licenses_requested.emit()))
	var has_save: bool = SaveManagerScript.has_save(_save_path)
	var del: Button = kit.row("DeleteSaveButton", "Apagar a partida salva", "Modo História" if has_save else "Nenhuma partida para apagar", "", _ask_delete, kit.danger if has_save else kit.muted)
	del.disabled = not has_save
	body.add_child(del)


func _ask_delete() -> void:
	_confirm.call("open", _era(), _audio_mgr, "Apagar a partida salva?", "A partida do Modo História some deste aparelho e não dá para recuperar.", "Apagar", "Manter", _delete_save, true)


func _delete_save() -> void:
	SaveManagerScript.delete_save(_save_path)
	if _settings != null:
		_settings.call("reset_for_new_career", _settings_path)
	_confirm.visible = false
	set_message("Partida apagada.")
	save_deleted.emit()
	_rebuild()


func _apply_audio() -> void:
	if _audio_mgr != null:
		_audio_mgr.call("apply_settings", _settings)
	_save()
	settings_changed.emit()
