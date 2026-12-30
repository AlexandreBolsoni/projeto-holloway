class_name TestSoundAndLanguage
extends RefCounted
## Som por época e no Modo Livre, e textos em português corretos na tela.

const AudioManagerScript = preload("res://core/audio_manager.gd")
const SettingsManagerScript = preload("res://core/settings_manager.gd")
const CountryGrammarScript = preload("res://core/country_grammar.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const GameStateScript = preload("res://core/game_state.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const TurnReportModalScript = preload("res://scenes/ui/turn_report_modal.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")
const Kit = preload("res://scenes/ui/kit/layout_kit.gd")


static func run(t: RefCounted) -> void:
	_files(t)
	_sets(t)
	_touches(t)
	_settings(t)
	_language(t)


static func _files(t: RefCounted) -> void:
	var missing: Array[String] = []
	for s: String in AudioManagerScript.SETS:
		var paths: Array[String] = [str(AudioManagerScript.MUSIC_PATHS[s]), AudioManagerScript.START_PATH % s, AudioManagerScript.BED_PATH % s, AudioManagerScript.RADIO_PATH % s]
		for kind: String in AudioManagerScript.PASSES[s]:
			paths.append(AudioManagerScript.PASS_PATH % [s, kind])
		for snd: String in AudioManagerScript.UI_SOUNDS:
			paths.append(AudioManagerScript.UI_PATH % [s, snd])
		for p: String in paths:
			if not ResourceLoader.exists(p):
				missing.append(p)
	t.assert_true(missing.is_empty(), "Todo conjunto de som está completo (faltam: %s)" % ", ".join(PackedStringArray(missing)))
	t.assert_true(ResourceLoader.exists("res://assets/music/opening.ogg"), "A abertura tem som próprio")


static func _sets(t: RefCounted) -> void:
	var host: Node = Node.new()
	var au: RefCounted = AudioManagerScript.new()
	au.attach(host)
	var tracks: Array = []
	for era: int in [1, 2, 3]:
		t.assert_true(au.set_era_music(era, 0.0), "Música da era %d existe" % era)
		tracks.append(au.current_track_path)
	au.start_match(3, true)
	tracks.append(au.current_track_path)
	t.assert_eq(au.current_set, "free", "O Modo Livre usa o conjunto dele")
	var unique: Dictionary = {}
	for p: Variant in tracks:
		unique[p] = true
	t.assert_eq(unique.size(), 4, "São quatro músicas diferentes: três eras e o Modo Livre")
	t.assert_true(au.get_loaded_era_music_count() <= 1, "Só a música em uso fica na memória")
	t.assert_true(au.is_in_match(), "Na partida, as passagens ficam ligadas")
	var repeated: bool = false
	for _i: int in range(40):
		var before: String = au.last_pass
		au.play_pass(au.pick_pass())
		repeated = repeated or au.last_pass == before
	t.assert_false(repeated, "A mesma passagem não toca duas vezes seguidas")
	au.end_match()
	t.assert_false(au.is_in_match(), "No menu, as passagens param")
	host.free()


static func _touches(t: RefCounted) -> void:
	var au: RefCounted = AudioManagerScript.new()
	au.play_sfx("confirm")
	au.play_sfx("denied")
	t.assert_eq(au.last_sfx, "denied", "A recusa substitui o som do botão")
	au.play_sfx("click")
	t.assert_eq(au.last_sfx, "denied", "O clique do mesmo toque não cobre a recusa")
	var back: Button = Button.new()
	back.name = "PageBackButton"
	t.assert_eq(UIFxScript.sound_for(back, "click"), "back", "Botão de voltar tem som de voltar")
	t.assert_eq(UIFxScript.sound_for(back, "confirm"), "confirm", "Som pedido pela tela vale mais que o nome")
	back.free()


static func _settings(t: RefCounted) -> void:
	var s: RefCounted = SettingsManagerScript.new()
	s.apply_dict({})
	t.assert_near(s.ambience_volume, 0.60, 0.001, "Ajustes antigos recebem o volume de ambiente padrão")
	s.ambience_volume = 0.25
	var again: RefCounted = SettingsManagerScript.new()
	again.apply_dict(s.to_dict())
	t.assert_near(again.ambience_volume, 0.25, 0.001, "O volume de ambiente é guardado")


static func _language(t: RefCounted) -> void:
	var cases: Dictionary = {
		"Fábricas em Japão": "Fábricas no Japão",
		"Proposta de Estados Unidos": "Proposta dos Estados Unidos",
		"Bloqueada por Alemanha.": "Bloqueada pela Alemanha.",
		"De Coreia do Sul, em Coreia do Norte": "Da Coreia do Sul, na Coreia do Norte",
		"Apoio declarado a Brasil!": "Apoio declarado ao Brasil!",
		"Tratado com Israel, de Angola": "Tratado com Israel, de Angola",
		"Em Irãn e em São Paulo": "Em Irãn e em São Paulo"
	}
	for raw: String in cases:
		t.assert_eq(CountryGrammarScript.fix(raw), str(cases[raw]), "Artigo do país: %s" % raw)
	var l: Label = Kit.label("Paz em Brasil", 14.0, Color.WHITE)
	t.assert_eq(l.text, "Paz no Brasil", "Os textos da tela passam pela correção")
	l.free()
	t.assert_eq(CurrencyFormatterScript.dec(2.5, true), "+2,5", "Decimal com vírgula e sinal")

	var modal: Object = TurnReportModalScript.new()
	var news: Array = modal.call("_news", {"completed_tanks": [{"name": "Osório", "vehicle_type": "tank", "status": "delivered"}, "Tigre"]}, {}, GameStateScript.new())
	t.assert_eq(str(news[0]), "Entrou em serviço: Osório.", "O relatório mostra o nome do modelo, não os dados internos")
	t.assert_eq(str(news[1]), "Entrou em serviço: Tigre.", "Nome simples continua valendo")
	modal.free()

	var catalog: RefCounted = CatalogLoaderScript.new()
	catalog.load_all()
	var st: RefCounted = GameStateScript.create_new("bra", catalog)
	st.unlocked_part_ids.clear()
	var res: Dictionary = WeaponDesignerScript.create_vehicle_blueprint(st, catalog, "ship", "Teste", {"hull": "sh_corvette_hull"})
	t.assert_false(str(res.get("message", "")).contains("sh_corvette_hull"), "Peça não pesquisada aparece pelo nome")
