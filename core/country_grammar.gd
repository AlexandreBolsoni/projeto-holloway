class_name CountryGrammar
extends RefCounted
## Junta a preposição ao artigo do país, como se fala em português:
## "em Japão" vira "no Japão", "de Estados Unidos" vira "dos Estados Unidos".
## Os textos do jogo são montados com o nome solto; a correção acontece na hora de mostrar.

## "o", "a", "os" ou vazio (países que não levam artigo).
const ARTICLES: Dictionary = {
	"Brasil": "o", "Estados Unidos": "os", "Canadá": "o", "México": "o", "Argentina": "a", "Colômbia": "a",
	"Bolívia": "a", "Venezuela": "a", "Espanha": "a", "França": "a", "Alemanha": "a", "Reino Unido": "o",
	"Itália": "a", "Polônia": "a", "Suíça": "a", "Ucrânia": "a", "Rússia": "a", "União Soviética": "a",
	"Turquia": "a", "Senegal": "o", "Egito": "o", "Nigéria": "a", "África do Sul": "a", "Etiópia": "a",
	"Irã": "o", "Iraque": "o", "Arábia Saudita": "a", "Palestina": "a", "Cazaquistão": "o", "China": "a",
	"Índia": "a", "Japão": "o", "Coreia do Sul": "a", "Coreia do Norte": "a", "Indonésia": "a",
	"Vietnã": "o", "Paquistão": "o", "Austrália": "a"
}
const JOINED: Dictionary = {
	"de": {"o": "do", "a": "da", "os": "dos"},
	"em": {"o": "no", "a": "na", "os": "nos"},
	"por": {"o": "pelo", "a": "pela", "os": "pelos"},
	"a": {"o": "ao", "os": "aos"}
}

static var _joiner: RegEx = null


static func fix(text: String) -> String:
	if text.length() < 6 or text.find(" ") == -1:
		return text
	if _joiner == null:
		var names: Array = ARTICLES.keys()
		names.sort_custom(func(x: String, y: String) -> bool: return x.length() > y.length())
		_joiner = RegEx.new()
		_joiner.compile("(?<![\\p{L}\\d])([Dd]e|[Ee]m|[Pp]or|a) (%s)(?![\\p{L}])" % "|".join(PackedStringArray(names)))
	var hits: Array[RegExMatch] = _joiner.search_all(text)
	if hits.is_empty():
		return text
	var out: String = ""
	var last: int = 0
	for hit: RegExMatch in hits:
		var word: String = hit.get_string(1)
		var joined: String = str((JOINED[word.to_lower()] as Dictionary).get(str(ARTICLES[hit.get_string(2)]), word))
		if word.substr(0, 1) != word.substr(0, 1).to_lower():
			joined = joined.substr(0, 1).to_upper() + joined.substr(1)
		out += text.substr(last, hit.get_start() - last) + joined + " " + hit.get_string(2)
		last = hit.get_end()
	return out + text.substr(last)
