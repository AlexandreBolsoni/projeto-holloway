class_name FreeText
extends RefCounted
## Deixa em português corrido as mensagens que o Modo Livre guarda com siglas e maiúsculas.

const EraKitScript = preload("res://scenes/ui/kit/era_kit.gd")

const SWAPS: Array = [
	["(\\d+)\\s*PET/T\\b", "$1 de petróleo por turno"], ["(\\d+)\\s*PET\\b", "$1 de petróleo"], ["(\\d+)\\s*MIN\\b", "$1 de minério"],
	["(\\d+)\\s*ALI\\b", "$1 de alimentos"], ["(\\d+)\\s*DIV\\b", "$1 divisões"], ["(\\d+)T\\b", "$1 turnos"], ["\\bLegit\\.", "Legitimidade"],
	["divisão\\(ões\\)", "divisões"], [">=\\s*(\\d+)", "de $1 ou mais"], ["([A-ZÀ-Ü][a-zà-ü]+) A↔B", "$1"], [" ?A↔B", " entre os dois"]
]
const KEEP: Array[String] = ["ONU", "OTAN", "EUA", "PIB", "BRICS", "2026"]
## Depois destas palavras costuma vir o nome de um país.
const BEFORE_NAME: Array[String] = ["em", "contra", "com"]
const TREATIES: Dictionary = {"non_aggression": "Pacto de não agressão", "trade_resources": "Acordo de comércio", "alliance": "Aliança"}

static var _cache: Dictionary = {}


static func tidy(text: String) -> String:
	var t: String = text
	for s: Array in SWAPS:
		t = _re(str(s[0])).sub(t, str(s[1]), true)
	t = t.replace(" · ", ", ").replace(" & ", " e ").replace("!!", "!")
	return _calm(t)


## Trechos gritados viram frase normal: "OFENSIVA EM VENEZUELA: Brasil" passa a "Ofensiva em Venezuela: Brasil".
static func _calm(text: String) -> String:
	var words: PackedStringArray = text.split(" ")
	var after_shout: bool = false
	var prev: String = ""
	for i: int in range(words.size()):
		var w: String = words[i]
		var bare: String = w.lstrip("([\"'").rstrip(".,:;!?)]\"'")
		var shout: bool = bare.length() > 3 and bare == bare.to_upper() and bare != bare.to_lower() and not KEEP.has(bare)
		var small: bool = after_shout and bare.length() <= 3 and bare == bare.to_upper() and bare != bare.to_lower() and not KEEP.has(bare)
		if shout:
			var starts: bool = not after_shout or BEFORE_NAME.has(prev)
			words[i] = w.replace(bare, bare.substr(0, 1) + bare.substr(1).to_lower() if starts else bare.to_lower())
			after_shout = true
		elif small:
			words[i] = w.replace(bare, bare.to_lower())
		elif w != "e":
			after_shout = false
		if w.ends_with(":") or w.ends_with(".") or w.ends_with("!"):
			after_shout = false
		prev = words[i].to_lower()
	return " ".join(words)


## "[2026 T1] texto" vira [data por extenso, texto].
static func dated(line: String) -> Array:
	var m: RegExMatch = _re("^\\[(\\d{4}) T(\\d)\\]\\s*(.*)$").search(line)
	if m == null:
		return ["", tidy(line)]
	return ["%sº trimestre de %s" % [m.get_string(2), m.get_string(1)], tidy(m.get_string(3))]


static func treaty_name(t: Dictionary) -> String:
	return str(TREATIES.get(str(t.get("type", "")), tidy(str(t.get("label", "Tratado")))))


static func turns(n: int) -> String:
	return "%d turno%s" % [n, "" if n == 1 else "s"]


static func names(list: Array) -> String:
	if list.size() < 2:
		return str(list[0]) if list.size() == 1 else ""
	return "%s e %s" % [", ".join(PackedStringArray(list.slice(0, list.size() - 1))), str(list[-1])]


static func _re(pattern: String) -> RegEx:
	if not _cache.has(pattern):
		_cache[pattern] = RegEx.create_from_string(pattern)
	return _cache[pattern] as RegEx
