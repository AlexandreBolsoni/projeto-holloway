class_name NationSelectView
extends "res://scenes/ui/kit/era_modal.gd"
## Novo jogo do Modo História: o país escolhido ocupa a tela; as setas trocam de país.

signal nation_chosen(country_id: String)
signal quick_start_chosen(country_id: String)
signal back_to_title_requested()
signal help_requested(title: String, items: Array)

const DifficultyConfigScript = preload("res://core/difficulty_config.gd")
const LegacyProfileManagerScript = preload("res://core/legacy_profile_manager.gd")
const SceneBackdropScript = preload("res://scenes/ui/kit/scene_backdrop.gd")

const MAP_PATH: String = "res://assets/menu/map/historia_%s.webp"
## Trecho da imagem que contém o país inteiro, em unidades do desenho.
const MAP_BOX_TOP: float = 80.0
const MAP_BOX_BOTTOM: float = 452.0
const DIFFICULTIES: Array = [
	["easy", "Fácil", "Mais dinheiro, rivais calmos e avisos com 3 turnos."],
	["medium", "Normal", "Rivais atentos e avisos de crise com 2 turnos."],
	["hard", "Difícil", "Menos dinheiro, rivais agressivos e só 1 turno de aviso."]
]
const TIMELINES: Array = [
	["historical", "História real", "O mundo começa como era em 1938."],
	["divergent", "História alternativa", "Uma ou duas reviravoltas mudam o mundo antes de você começar."]
]

var selected_difficulty_mode: String = "medium"
var selected_timeline_mode: String = "historical"
var selected_mastery_level: int = 0
var selected_legacy_dossier_id: String = ""

var _highest_mastery_unlocked: int = 0
var _unlocked_dossier_ids: Array[String] = []
var _catalog_ref: RefCounted
var _expanded_country_id: String = "bra"
var _scene: TextureRect


func _ready() -> void:
	super._ready()
	_scene = SceneBackdropScript.new()
	_scene.name = "CountryBackdrop"
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scene.call("param", "base_color", kit.base)
	add_child(_scene)
	move_child(_scene, _bg.get_index() + 1)
	foot_gap = 26.0
	resized.connect(_place_scene)
	footer.item_rect_changed.connect(_place_scene)
	visibility_changed.connect(_sync_scene)


func get_selected_difficulty() -> String:
	return selected_difficulty_mode


func get_selected_timeline() -> String:
	return selected_timeline_mode


func get_selected_mastery() -> int:
	return clampi(selected_mastery_level, 0, _highest_mastery_unlocked)


func get_selected_legacy_dossier() -> String:
	return selected_legacy_dossier_id


func populate(catalog: RefCounted, _has_existing_save: bool, audio_mgr: RefCounted = null, legacy_profile: Dictionary = {}) -> void:
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_highest_mastery_unlocked = clampi(int(legacy_profile.get("highest_mastery_unlocked", 0)), 0, DifficultyConfigScript.MAX_MASTERY_LEVEL)
	selected_mastery_level = clampi(selected_mastery_level, 0, _highest_mastery_unlocked)
	_unlocked_dossier_ids.clear()
	var raw: Variant = legacy_profile.get("declassified_dossiers", [])
	if typeof(raw) == TYPE_ARRAY:
		for dk_v: Variant in (raw as Array):
			var dk: String = str(dk_v)
			if not LegacyProfileManagerScript.get_dossier_by_id(dk).is_empty() and not _unlocked_dossier_ids.has(dk):
				_unlocked_dossier_ids.append(dk)
	_unlocked_dossier_ids.sort()
	if not _unlocked_dossier_ids.has(selected_legacy_dossier_id):
		selected_legacy_dossier_id = ""
	page = ""
	_rebuild()


func select_country(country_id: String) -> void:
	_expanded_country_id = country_id
	_rebuild()


func _step_country(step: int) -> void:
	var ids: Array[String] = []
	for c_v: Variant in _catalog_ref.countries:
		ids.append(str((c_v as Dictionary).get("id", "")))
	select_country(ids[posmod(ids.find(_expanded_country_id) + step, ids.size())])


func _rebuild() -> void:
	if _catalog_ref == null:
		return
	fit_safe_area()
	begin(1)
	if page == "setup":
		_build_setup()
	else:
		_build_country()
	finish()
	_sync_scene()
	_place_scene.call_deferred()


func _build_country() -> void:
	var c: Dictionary = _catalog_ref.get_country(_expanded_country_id)
	var cid: String = _expanded_country_id
	var stats: Dictionary = c.get("starting_stats", {}) as Dictionary
	var top: HBoxContainer = kit.hbox(0.0)
	top.add_child(kit.icon_btn("NationSelectBackButton", "voltar", "Voltar", func() -> void: back_to_title_requested.emit()))
	var t: Label = kit.head("Novo jogo", 24.0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(t)
	var h: Button = kit.link("NationSelectHelpButton", "Ajuda", func() -> void: help_requested.emit("", []), kit.muted)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(h)
	body.add_child(top)

	var names: HBoxContainer = kit.hbox(0.0)
	names.name = "CountryNameRow"
	var n: Label = kit.head(str(c.get("name", "")), _name_units(str(c.get("name", ""))))
	n.name = "CountryName"
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(n)
	names.add_child(kit.icon_btn("PreviousNationButton", "voltar", "País anterior", func() -> void: _step_country(-1)))
	names.add_child(kit.icon_btn("NextNationButton", "seguir", "Próximo país", func() -> void: _step_country(1)))
	footer.add_child(names)
	footer.add_child(kit.note(str(c.get("description", "")), 15.0))
	footer.add_child(kit.gap(10.0))
	var mult: float = float(DifficultyConfigScript.get_params(selected_difficulty_mode).get("starting_treasury_mult", 1.0))
	footer.add_child(kit.stats([
		[money(roundf(float(stats.get("treasury", 0.0)) * mult * 10.0) / 10.0), "em caixa"],
		["%.0f" % float(stats.get("industry", 0.0)), "indústria"],
		["%.0f" % float(stats.get("research", 0.0)), "pesquisa"],
		[str(int(stats.get("divisions", 0))), "divisões"]
	], 22.0))
	footer.add_child(kit.gap(6.0))
	footer.add_child(kit.rule())
	footer.add_child(kit.row("GameSetupButton", "Dificuldade", "", _setup_text(), func() -> void: open_page("setup")))
	footer.add_child(kit.gap(10.0))
	footer.add_child(kit.main_btn("StartPrologue_%s" % cid, "Começar em 1938", func() -> void: nation_chosen.emit(cid)))
	var quick: Button = kit.link("QuickTurn1_%s" % cid, "Pular a eleição", func() -> void: quick_start_chosen.emit(cid))
	quick.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.add_child(quick)


func _setup_text() -> String:
	var out: String = ""
	for d: Array in DIFFICULTIES:
		if str(d[0]) == selected_difficulty_mode:
			out = str(d[1])
	if selected_mastery_level > 0:
		out += ", maestria %d" % selected_mastery_level
	if selected_timeline_mode == "divergent":
		out += ", alternativa"
	return out


## Nome longo diminui até caber ao lado das setas.
func _name_units(text: String) -> float:
	var units: float = 54.0
	while units > 30.0 and kit.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, Kit.px(units)).x > float(Kit.px(246.0)):
		units -= 2.0
	return units


func _build_setup() -> void:
	header("Novo jogo", "", func() -> void: open_page(""))
	body.add_child(kit.section("Dificuldade", "", 12.0))
	for d: Array in DIFFICULTIES:
		var d_id: String = str(d[0])
		body.add_child(kit.pick_row("DifficultyBtn_%s" % d_id, str(d[1]), str(d[2]), "", d_id == selected_difficulty_mode, func() -> void:
			selected_difficulty_mode = d_id
			_rebuild()
		))
	body.add_child(kit.section("História"))
	for tl: Array in TIMELINES:
		var t_id: String = str(tl[0])
		body.add_child(kit.pick_row("TimelineBtn_%s" % t_id, str(tl[1]), str(tl[2]), "", t_id == selected_timeline_mode, func() -> void:
			selected_timeline_mode = t_id
			_rebuild()
		))
	if _highest_mastery_unlocked > 0:
		var box: VBoxContainer = kit.vbox()
		box.name = "MasterySelectorBox"
		body.add_child(box)
		box.add_child(kit.section("Maestria", "até %d" % _highest_mastery_unlocked))
		var r: HBoxContainer = kit.hbox(6.0)
		var info: Dictionary = DifficultyConfigScript.get_mastery_tier_info(selected_mastery_level)
		var txt: Label = kit.body("Sem maestria" if selected_mastery_level == 0 else plain(str(info.get("summary", ""))))
		txt.name = "MasteryTierLabel"
		txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(txt)
		r.add_child(_step_btn("MasteryMinusBtn", "menos", selected_mastery_level > 0, -1))
		var num: Label = kit.head(str(selected_mastery_level), 26.0)
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(num)
		r.add_child(_step_btn("MasteryPlusBtn", "mais", selected_mastery_level < _highest_mastery_unlocked, 1))
		box.add_child(r)
		box.add_child(kit.rule())
	if not _unlocked_dossier_ids.is_empty():
		var dos: VBoxContainer = kit.vbox()
		dos.name = "LegacyDossierBox"
		body.add_child(dos)
		dos.add_child(kit.section("Vantagem de legado"))
		dos.add_child(_dossier_row("", "Nenhuma", ""))
		for did: String in _unlocked_dossier_ids:
			var def: Dictionary = LegacyProfileManagerScript.get_dossier_by_id(did)
			dos.add_child(_dossier_row(did, str(def.get("title", did)), plain(str(def.get("bonus_summary", "")))))
	footer.add_child(kit.main_btn("SetupDoneButton", "Pronto", func() -> void: open_page("")))


func _step_btn(node_name: String, icon_name: String, enabled: bool, step: int) -> Button:
	var b: Button = kit.icon_btn(node_name, icon_name, "Mudar a maestria", func() -> void:
		selected_mastery_level = clampi(selected_mastery_level + step, 0, _highest_mastery_unlocked)
		_rebuild()
	)
	b.disabled = not enabled
	b.modulate.a = 1.0 if enabled else 0.35
	return b


func _dossier_row(did: String, title: String, detail: String) -> Button:
	return kit.pick_row("LegacyDossier_%s" % (did if not did.is_empty() else "none"), title, detail, "", did == selected_legacy_dossier_id, func() -> void:
		selected_legacy_dossier_id = did
		_rebuild()
	)


## A imagem só fica na memória enquanto a tela está à vista.
func _sync_scene() -> void:
	if _scene == null:
		return
	_scene.visible = page.is_empty()
	if is_visible_in_tree() and page.is_empty() and _catalog_ref != null:
		var path: String = MAP_PATH % _expanded_country_id
		_scene.call("set_image", path if ResourceLoader.exists(path) else MAP_PATH % "bra")
		_place_scene()
	else:
		_scene.call("release")


## O país inteiro cabe entre o cabeçalho e o nome, em qualquer altura de tela.
func _place_scene() -> void:
	if _scene == null or size.x <= 0.0:
		return
	var h: float = size.y / Kit.U
	var top: float = _col.offset_top / Kit.U + 58.0
	var text_top: float = (footer.get_global_rect().position.y - global_position.y) / Kit.U - 6.0
	if text_top < top + 60.0 or text_top > h:
		return
	var fit: float = clampf((text_top - top) / (MAP_BOX_BOTTOM - MAP_BOX_TOP), 0.4, 1.0)
	_scene.call("place_image", Rect2((390.0 - 390.0 * fit) * 0.5, text_top - MAP_BOX_BOTTOM * fit, 390.0 * fit, 844.0 * fit), 0.0 if fit >= 0.999 else 0.16)
	_scene.call("fades", kit.base, top - 30.0, top + 26.0, text_top - 70.0, text_top + 26.0)
