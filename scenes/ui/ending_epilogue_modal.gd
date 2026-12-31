class_name EndingEpilogueModal
extends "res://scenes/ui/kit/era_modal.gd"
## Fim da campanha: o desfecho, os números, o caminho até aqui e o que a partida abriu para a próxima.

signal return_to_title_requested()
signal inspect_map_requested()
signal continue_endgame_infinite_requested()
signal export_empire_summary_requested()

const ResourceCacheScript = preload("res://core/resource_cache.gd")
const ART_H: float = 250.0
const SEAL_W: float = 116.0

var _export_status: Label


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func show_ending(record: Dictionary, era: int = 3, legacy_result: Dictionary = {}) -> void:
	if record.is_empty():
		return
	_scroll.scroll_vertical = 0
	var e: int = clampi(era, 1, 3)
	begin(e)
	var won: bool = bool(record.get("is_victory", true))
	var weekly: bool = bool(record.get("is_weekly_challenge", false))
	var kicker: Label = Kit.label(EraKitScript.pretty(str(record.get("badge", "")).get_slice(" · ", 0)), 15.0, kit.accent if won else kit.danger, kit.bold)
	kicker.name = "EndingBadge"
	body.add_child(kit.gap(20.0))
	body.add_child(kicker)
	var t: Label = kit.head(str(record.get("title", "Desfecho")), 46.0)
	t.name = "EndingTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(t)
	if won:
		body.add_child(_art(e))
	else:
		body.add_child(kit.gap(12.0))
	body.add_child(kit.body(plain(str(record.get("narrative", ""))), 16.0))
	body.add_child(kit.gap(16.0))
	body.add_child(kit.rule())
	body.add_child(kit.gap(14.0))
	body.add_child(kit.stats([["%.0f" % float(record.get("final_score", 0.0)), "pontos", kit.accent], ["%dº" % int(record.get("player_rank", 1)), "do mundo"], [str(int(record.get("total_turns", 0))), "turnos"]], 34.0))
	body.add_child(kit.gap(10.0))
	body.add_child(kit.note("Veículo mais marcante: %s" % str(record.get("iconic_vehicle", "nenhum"))))
	_build_legacy(record, legacy_result)
	var path: Array = record.get("timeline_highlights", []) as Array
	if not path.is_empty():
		body.add_child(kit.section("O caminho até aqui"))
		for hl_v: Variant in path:
			body.add_child(kit.gap(10.0))
			body.add_child(kit.body(plain(str(hl_v))))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	if won:
		body.add_child(kit.row("InspectWorldBtn", "Ver o mapa final", "", "", func() -> void:
			hide_page()
			inspect_map_requested.emit()
		))
	body.add_child(kit.row("ExportEmpireSummaryBtn", "Salvar o resumo da partida", "", "", func() -> void: export_empire_summary_requested.emit()))
	_export_status = kit.note("")
	_export_status.name = "ExportStatusLabel"
	_export_status.visible = false
	body.add_child(_export_status)
	var leave: Callable = func() -> void:
		hide_page()
		return_to_title_requested.emit()
	if won and not weekly:
		footer.add_child(kit.main_btn("ContinueEndgameInfiniteBtn", "Continuar jogando", func() -> void:
			hide_page()
			continue_endgame_infinite_requested.emit()
		, 20.0, 54.0, "turn_advance"))
		var b: Button = kit.link("ReturnToMenuBtn", "Voltar ao menu", leave)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		footer.add_child(b)
	else:
		footer.add_child(kit.main_btn("ReturnToMenuBtn", "Voltar ao menu", leave))
	finish()
	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance" if won else "crisis_alert")
	show_page()


## Imagem da era, com as bordas sumindo no fundo da tela e o selo da nação na frente.
func _art(e: int, look: int = 0) -> Control:
	var box: Control = Control.new()
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size.y = float(Kit.px(ART_H))
	var tex: TextureRect = TextureRect.new()
	tex.texture = ResourceCacheScript.get_texture("res://assets/menu/boot/aircraft%d.webp" % e)
	tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tex)
	for side: int in range(4):
		var g: Gradient = Gradient.new()
		g.colors = PackedColorArray([kit.base, Color(kit.base, 0.0)])
		var gt: GradientTexture2D = GradientTexture2D.new()
		gt.gradient = g
		gt.width = 64
		gt.height = 64
		gt.fill_from = [Vector2(0, 0), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)][side]
		gt.fill_to = [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 0)][side]
		var f: TextureRect = TextureRect.new()
		f.texture = gt
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.anchor_right = 1.0
		f.anchor_bottom = 1.0
		match side:
			0:
				f.anchor_bottom = 0.3
			1:
				f.anchor_top = 0.7
			2:
				f.anchor_right = 0.2
			3:
				f.anchor_left = 0.8
		box.add_child(f)
	var side_px: float = SEAL_W * Kit.U
	var seal: TextureRect = BrandMarkScript.seal(look if look > 0 else e, SEAL_W)
	seal.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	seal.offset_left = -side_px
	seal.offset_right = 0.0
	seal.offset_top = -side_px * 1.04
	seal.offset_bottom = -side_px * 0.04
	box.add_child(seal)
	return box


func _build_legacy(record: Dictionary, legacy: Dictionary) -> void:
	var rows: Array[Control] = []
	var dos: Variant = legacy.get("newly_unlocked_dossier", null)
	if typeof(dos) == TYPE_DICTIONARY and not (dos as Dictionary).is_empty():
		rows.append(kit.row("UnlockedDossierBanner", "Dossiê aberto: %s" % str((dos as Dictionary).get("title", "")), plain(str((dos as Dictionary).get("bonus_summary", ""))), ""))
	var mastery: int = int(legacy.get("newly_unlocked_mastery", 0))
	if mastery > 0:
		rows.append(kit.row("UnlockedMasteryBanner", "Maestria %d de 10 liberada" % mastery, "Escolha ao começar um novo jogo", ""))
	var cf: Variant = legacy.get("counterfactual_suggestion", null)
	if typeof(cf) == TYPE_DICTIONARY and not str((cf as Dictionary).get("counterfactual_hint", "")).is_empty():
		rows.append(kit.row("CounterfactualSuggestionLabel", "Outro final possível", plain(str((cf as Dictionary).get("counterfactual_hint", ""))), ""))
	var code: String = str(record.get("weekly_share_code", ""))
	if not code.is_empty():
		rows.append(kit.row("CopyEndingWeeklyCodeBtn", "Copiar código do desafio", code, "", func() -> void:
			if DisplayServer.get_name() != "headless":
				DisplayServer.clipboard_set(code)
			show_export_feedback("Código copiado.")
		))
	if rows.is_empty():
		return
	var box: VBoxContainer = kit.vbox()
	box.name = "EndingLegacyRetentionBox"
	body.add_child(box)
	box.add_child(kit.section("Para a próxima partida"))
	for r: Control in rows:
		box.add_child(r)


func show_export_feedback(msg: String) -> void:
	if _export_status == null or not is_instance_valid(_export_status):
		return
	_export_status.text = msg
	_export_status.visible = not msg.is_empty()
