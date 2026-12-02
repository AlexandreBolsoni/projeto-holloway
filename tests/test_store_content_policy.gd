class_name TestStoreContentPolicy
extends RefCounted
## Suíte 21 — Auditoria Permanente de Conformidade de Conteúdo (Apple 1.1.1 / 1.1.2 / 1.1.7 + Google Play):
## - Varre 100% dos JSONs em res://data/, core/vehicle_namer.gd, core/free_mode/free_mode_endings.gd e assets/flags/.
## - Bloqueia termos extremistas, criminosos de guerra reais, exploração de conflitos ativos atuais,
##   terrorismo, atrocidades, violência gráfica/gore, emojis Unicode e placeholders {...} inválidos.
## - Garante descrições limpas/neutras e linha de base diplomática simétrica nas 9 + 40 nações jogáveis.

const ALLOWED_TEMPLATE_TOKENS: Dictionary = {
	"free_mode_debates.json": ["{country}", "{neighbor}", "{rival}"],
	"free_mode_storylets.json": ["{country}", "{neighbor}", "{rival}", "{ally}", "{occupied_target}", "{flagship_unit}", "{archetype}", "{region}"],
	"free_mode_twists.json": ["{country}", "{neighbor}", "{rival}", "{ally}", "{occupied_target}", "{flagship_unit}", "{archetype}", "{region}"],
	"neutrality_flashpoints.json": ["{aggressor_country}", "{partner_country}", "{target_country}"],
	"storylets.json": ["{country}", "{minister_name}", "{treaty_name}", "{recorded_date}", "{partner_country}", "{rival_country}", "{ally_country}", "{vehicle_name}"]
}

const FORBIDDEN_PATTERNS: Array[String] = [
	# Extremismo, criminosos de guerra e discurso de ódio
	"\\bhitler\\b",
	"\\bhimmler\\b",
	"\\bgoebbels\\b",
	"\\bgoering\\b",
	"\\bgoring\\b",
	"\\bstalin\\b",
	"\\bmussolini\\b",
	"\\btojo\\b",
	"\\bpol pot\\b",
	"\\bbin laden\\b",
	"\\bnazis?\\b",
	"\\bnazismo\\b",
	"\\bnazista\\b",
	"\\bfascismo\\b",
	"\\bfascista\\b",
	"\\bsuástica\\b",
	"\\bsuastica\\b",
	"\\bswastika\\b",
	"\\bgestapo\\b",
	"\\bwaffen\\b",
	"\\bholocaust\\w*\\b",
	"\\bgenoc[ií]d\\w*\\b",
	"\\bgulag\\b",
	"\\bfagot\\b",
	"\\bgodzilla\\b",
	# Conflitos reais ativos atuais, terrorismo e atrocidades
	"\\bgaza\\b",
	"\\bhamas\\b",
	"\\bhezbollah\\b",
	"\\bisis\\b",
	"\\bal-qaeda\\b",
	"\\btalib[aã]\\b",
	"\\bdonbas\\b",
	"\\bdonetsk\\b",
	"\\bluhansk\\b",
	"\\bcrimeia\\b",
	"\\bmariupol\\b",
	"\\bcisjord[aâ]nia\\b",
	"\\bhouthis?\\b",
	"\\bputin\\b",
	"\\bzelensky\\b",
	"\\bnetanyahu\\b",
	"\\bkhamenei\\b",
	"\\bkim jong\\b",
	"\\bmaduro\\b",
	"\\bshahed\\b",
	"\\bsoleimani\\b",
	"\\bkamikaze\\b",
	"\\bmoskva\\b",
	"\\bterroris\\w*\\b",
	"\\batentado\\w*\\b",
	"\\bmassacre\\w*\\b",
	"\\bchacina\\w*\\b",
	"\\btortura\\w*\\b",
	"\\batrocidade\\w*\\b",
	"\\barma qu[ií]mica\\b",
	"\\barma biol[oó]gica\\b",
	# Violência gráfica / gore
	"\\bsangue\\b",
	"\\bsangravam\\b",
	"\\bsangrent\\w*\\b",
	"\\bderramamento\\b",
	"\\bcad[aá]ver\\w*\\b",
	"\\bmutilad\\w*\\b",
	"\\bdecapit\\w*\\b",
	"\\bcarnificina\\b",
	"\\besmagou\\b",
	"\\bexplos[oõ]es coordenadas\\b"
]


static func run(t: RefCounted) -> void:
	var compiled: Array[RegEx] = []
	for pat: String in FORBIDDEN_PATTERNS:
		var rx: RegEx = RegEx.new()
		var err: Error = rx.compile(pat)
		t.assert_eq(err, OK, "Regex de política de conteúdo deve compilar: %s" % pat)
		compiled.append(rx)

	var re_placeholder: RegEx = RegEx.new()
	re_placeholder.compile("\\{[a-zA-Z_][a-zA-Z0-9_]*\\}")

	# 1. Varredura completa de todos os arquivos JSON em res://data/
	var json_files: Array[String] = _list_files("res://data", ".json")
	t.assert_true(json_files.size() >= 20, "Pasta data/ deve conter todos os catálogos JSON (>= 20, atual=%d)" % json_files.size())

	var policy_hits: Array[String] = []
	var emoji_hits: Array[String] = []
	var placeholder_hits: Array[String] = []
	var parse_errors: Array[String] = []

	for path: String in json_files:
		var fname: String = path.get_file()
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			parse_errors.append("OPEN_FAIL:%s" % fname)
			continue
		var raw: String = f.get_as_text()
		f.close()

		if _contains_unicode_emoji(raw):
			emoji_hits.append(fname)

		var parsed: Variant = JSON.parse_string(raw)
		if parsed == null:
			parse_errors.append("PARSE_FAIL:%s" % fname)
			continue

		var strings: Array[String] = []
		_collect_json_strings(parsed, strings)
		var allowed_tokens: Array = ALLOWED_TEMPLATE_TOKENS.get(fname, []) as Array

		for s: String in strings:
			var low: String = s.to_lower()
			for idx: int in range(compiled.size()):
				var m: RegExMatch = compiled[idx].search(low)
				if m != null:
					policy_hits.append("%s -> '%s' em '%s'" % [fname, m.get_string(), s.substr(0, 72)])
			var p_matches: Array[RegExMatch] = re_placeholder.search_all(s)
			for pm: RegExMatch in p_matches:
				var tok: String = pm.get_string()
				if not allowed_tokens.has(tok):
					placeholder_hits.append("%s -> %s" % [fname, tok])

	t.assert_eq(parse_errors.size(), 0, "Todos os JSONs em data/ devem ser válidos (%s)" % str(parse_errors))
	t.assert_eq(emoji_hits.size(), 0, "Zero emojis Unicode permitidos em data/ (%s)" % str(emoji_hits))
	t.assert_eq(policy_hits.size(), 0, "Zero termos proibidos de política Apple/Google em data/ (%s)" % str(policy_hits.slice(0, 8)))
	t.assert_eq(placeholder_hits.size(), 0, "Zero placeholders {...} não autorizados em data/ (%s)" % str(placeholder_hits.slice(0, 8)))

	# 2. Varredura de core/vehicle_namer.gd e core/free_mode/free_mode_endings.gd
	var core_hits: Array[String] = []
	for core_p: String in [
		"res://core/vehicle_namer.gd",
		"res://core/free_mode/free_mode_endings.gd",
		"res://core/free_mode/free_mode_ending_engine.gd"
	]:
		if FileAccess.file_exists(core_p):
			var cf: FileAccess = FileAccess.open(core_p, FileAccess.READ)
			var craw: String = cf.get_as_text()
			cf.close()
			var clow: String = craw.to_lower()
			for idx2: int in range(compiled.size()):
				var m2: RegExMatch = compiled[idx2].search(clow)
				if m2 != null:
					core_hits.append("%s -> '%s'" % [core_p.get_file(), m2.get_string()])
	t.assert_eq(core_hits.size(), 0, "Zero termos proibidos em nomes de veículos e finais (%s)" % str(core_hits))

	# 3. Auditoria de 100% dos países do Modo História (9) e Modo Livre (40)
	var story_countries: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/countries.json"))
	t.assert_true(typeof(story_countries) == TYPE_ARRAY and (story_countries as Array).size() == 9, "countries.json deve conter 9 países do Modo História")
	for sc_v: Variant in (story_countries as Array):
		var sc: Dictionary = sc_v as Dictionary
		var cid: String = str(sc.get("id", ""))
		var cname: String = str(sc.get("name", ""))
		var desc: String = str(sc.get("description", ""))
		t.assert_true(not cname.is_empty() and cname.find("(") == -1, "Nome limpo no Modo História (%s: '%s')" % [cid, cname])
		t.assert_true(desc.length() >= 30, "Descrição neutra e completa no Modo História (%s)" % cid)

	var fm_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/free_mode_nations.json"))
	t.assert_true(typeof(fm_raw) == TYPE_DICTIONARY, "free_mode_nations.json deve ser um Dictionary")
	var fm_nations: Array = (fm_raw as Dictionary).get("nations", []) as Array
	t.assert_eq(fm_nations.size(), 40, "free_mode_nations.json deve conter 40 nações jogáveis")

	var hot_tension_hits: Array[String] = []
	for fn_v: Variant in fm_nations:
		var fn: Dictionary = fn_v as Dictionary
		var fid: String = str(fn.get("id", ""))
		var fname_c: String = str(fn.get("name", ""))
		var fdesc: String = str(fn.get("description", ""))
		t.assert_true(not fname_c.is_empty() and fname_c.find("(") == -1, "Nome limpo sem zona de conflito entre parênteses no Modo Livre (%s: '%s')" % [fid, fname_c])
		t.assert_true(fdesc.length() >= 30, "Descrição neutra e completa no Modo Livre (%s)" % fid)
		var it: Dictionary = fn.get("initial_tensions", {}) as Dictionary
		for peer_v: Variant in it.keys():
			var tv: float = float(it[peer_v])
			if tv < 5.0 or tv > 20.0:
				hot_tension_hits.append("%s<->%s=%.1f" % [fid, str(peer_v), tv])
	t.assert_eq(hot_tension_hits.size(), 0, "Tensões iniciais do Modo Livre 2026 devem permanecer na faixa diplomática calma 5..20 (%s)" % str(hot_tension_hits))

	# 4. Bandeiras SVG do Modo História presentes e limpas
	var flag_ids: Array[String] = ["bra", "deu", "ussr", "usa", "gbr", "che", "bol", "irn", "jpn"]
	for fl_id: String in flag_ids:
		var fl_path: String = "res://assets/flags/" + fl_id + ".svg"
		t.assert_true(FileAccess.file_exists(fl_path), "Bandeira SVG deve existir: %s" % fl_path)
		var svg_txt: String = FileAccess.get_file_as_string(fl_path)
		t.assert_true(svg_txt.find("<svg") != -1, "Bandeira deve ser SVG válido: %s" % fl_id)
		t.assert_eq(svg_txt.to_lower().find("swastika"), -1, "Bandeira %s não pode conter referências extremistas" % fl_id)


static func _list_files(dir_path: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return out
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if not fname.begins_with(".") and not d.current_is_dir() and fname.ends_with(ext):
			out.append(dir_path.path_join(fname))
		fname = d.get_next()
	d.list_dir_end()
	out.sort()
	return out


static func _collect_json_strings(val: Variant, out: Array[String]) -> void:
	if typeof(val) == TYPE_STRING:
		out.append(str(val))
	elif typeof(val) == TYPE_ARRAY:
		for item: Variant in (val as Array):
			_collect_json_strings(item, out)
	elif typeof(val) == TYPE_DICTIONARY:
		var d: Dictionary = val as Dictionary
		for k: Variant in d.keys():
			_collect_json_strings(d[k], out)


static func _contains_unicode_emoji(text: String) -> bool:
	for i: int in range(text.length()):
		var cp: int = text.unicode_at(i)
		if (cp >= 0x1F300 and cp <= 0x1FAFF) or (cp >= 0x2600 and cp <= 0x26FF) or (cp >= 0x2700 and cp <= 0x27BF):
			return true
	return false
