class_name VehicleNamer
extends RefCounted
## Gerador Cultural de Designações Militares por Nação, Classe e Configuração:
## - Substitui nomes genéricos ("Blindado Mk.I") por designações inspiradas na tradição militar
##   de cada potência (ex.: Brasil -> Cascavel, Osório, Tamoyo, Tucano, Bandeirante, Tamandaré, Riachuelo).
## - Respeita edição manual do jogador e evita repetir nomes já registrados na Oficina.

const NAMES_BY_COUNTRY: Dictionary = {
	"bra": {
		"tank": {
			"light": ["EE-9 Cascavel", "EE-11 Urutu", "VBTP Guarani", "EE-17 Sucuri", "X1A Carcará", "M3A1 Xingu"],
			"medium": ["MB-3 Tamoyo", "Bernardini Pampa", "EE-T4 Ogum", "Charrua Blindado", "Tupã M-42", "Bandeirante VB"],
			"heavy": ["EE-T1 Osório", "EE-T2 Osório", "Tamoyo III", "Vanguarda Pesado", "Duque de Caxias", "Ipiranga MB"],
			"advanced": ["Osório Ciber-X", "Guarani Autônomo", "Tupã Vetorial", "Sertão Furtivo", "Sentinela Sul"]
		},
		"aircraft": {
			"light": ["EMB-312 Tucano", "AT-26 Xavante", "EMB-110 Bandeirante", "T-25 Universal", "Uirapuru T-23"],
			"medium": ["A-29 Super Tucano", "AMX A-1 Falcão", "F-5EM Tigre", "Gavião-Real", "Pampa Interceptador"],
			"heavy": ["KC-390 Millennium", "Carcará Estratégico", "Condor Atlântico", "R-99 Guardião", "Albatroz BR"],
			"advanced": ["F-39E Gripen BR", "Arara Furtivo", "Saci Drone-X", "Harpia Orbital", "Cruzeiro do Sul UCAV"]
		},
		"ship": {
			"light": ["Corveta Inhaúma", "Corveta Barroso", "NPaOc Amazonas", "Submarino Tupi", "NPa Macaé"],
			"medium": ["Fragata Niterói", "Fragata Tamandaré", "Submarino Riachuelo", "Submarino Humaitá", "Fragata Liberal"],
			"heavy": ["Cruzador Barroso", "Encouraçado Minas Gerais", "NAM Atlântico", "NAe São Paulo", "Cruzador Bahia"],
			"advanced": ["SN-BR Álvaro Alberto", "Trimarã Tamandaré-X", "Fragata Aegis Brasil", "Submarino Tonelero-N"]
		}
	},
	"usa": {
		"tank": {
			"light": ["M3 Stuart", "M24 Chaffee", "M41 Walker Bulldog", "M551 Sheridan"],
			"medium": ["M4 Sherman", "M26 Pershing", "M48 Patton", "M60A3 Patton"],
			"heavy": ["M103 Heavy", "M1 Abrams", "M1A2 SepV3", "T29 Super Heavy"],
			"advanced": ["AbramsX Híbrido", "Ripsaw UGV-X", "Vanguard Autônomo", "M1E3 Sentinela"]
		},
		"aircraft": {
			"light": ["P-40 Warhawk", "P-51 Mustang", "F-86 Sabre", "A-10 Thunderbolt"],
			"medium": ["F4U Corsair", "F-4 Phantom II", "F-16 Fighting Falcon", "F/A-18 Hornet"],
			"heavy": ["B-17 Flying Fortress", "B-29 Superfortress", "B-52 Stratofortress", "F-15 Eagle"],
			"advanced": ["F-22 Raptor", "F-35 Lightning II", "B-21 Raider", "MQ-28 Loyal Wingman"]
		},
		"ship": {
			"light": ["USS Fletcher", "USS Oliver Hazard Perry", "USS Freedom", "USS Gato"],
			"medium": ["USS Baltimore", "USS Arleigh Burke", "USS Ticonderoga", "USS Los Angeles"],
			"heavy": ["USS Iowa", "USS Enterprise", "USS Midway", "USS Nimitz"],
			"advanced": ["USS Zumwalt", "USS Gerald R. Ford", "USS Columbia-X", "Trimarã Aegis Liberty"]
		}
	},
	"deu": {
		"tank": {
			"light": ["Panzer II Luchs", "Sd.Kfz. 234 Puma", "Wiesel AWC", "Spähpanzer Luchs"],
			"medium": ["Panzer IV Ausf. H", "Panzer V Panther", "Leopard 1A5", "Marder IFV"],
			"heavy": ["Panzer VI Tiger", "Königstiger", "Leopard 2A7", "Jagdtiger"],
			"advanced": ["KF51 Panther Evo", "Leopard 2A8 Ciber", "EMBT Furtivo", "Keiler Autônomo"]
		},
		"aircraft": {
			"light": ["Bf 109 Gustav", "Fw 190 Würger", "Alpha Jet", "Me 262 Schwalbe"],
			"medium": ["Ju 87 Stuka", "Panavia Tornado", "F-104G Starfighter", "Ta 152 Höhenjäger"],
			"heavy": ["He 111 Greif", "Ju 88 Schnellbomber", "Eurofighter Typhoon", "A400M Atlas"],
			"advanced": ["FCAS Tempest-D", "Barracuda UCAV", "Taifun Furtivo", "Walküre Vetorial"]
		},
		"ship": {
			"light": ["Tipo VII U-Boot", "Corveta Braunschweig", "Tipo 212A", "Torpedeiro Möwe"],
			"medium": ["Admiral Hipper", "Fragata Sachsen", "Fragata Brandenburg", "Scharnhorst"],
			"heavy": ["Bismarck", "Tirpitz", "Graf Spee", "Graf Zeppelin"],
			"advanced": ["F126 Baden-X", "U-212CD Furtivo", "Trimarã Nordsee Aegis", "Hansa Orbital"]
		}
	},
	"ussr": {
		"tank": {
			"light": ["BT-7 Rápido", "PT-76 Anfíbio", "BMP-2", "BMD-4"],
			"medium": ["T-34/85", "T-54/55", "T-62M", "T-72B3"],
			"heavy": ["KV-1 Kliment", "IS-2 Guardião", "IS-3", "T-80U", "T-90M Proryv"],
			"advanced": ["T-14 Armata", "Uran-9 Autônomo", "T-95 Chernyy Oryol", "Vanguard-X"]
		},
		"aircraft": {
			"light": ["Yak-3", "La-7", "MiG-15 Bis", "MiG-21 Fishbed"],
			"medium": ["Il-2 Sturmovik", "MiG-29 Fulcrum", "Su-25 Frogfoot", "MiG-25 Foxbat"],
			"heavy": ["Tu-2", "Tu-95 Bear", "Su-27 Flanker", "Tu-160 Blackjack"],
			"advanced": ["Su-57 Felon", "S-70 Okhotnik", "Su-75 Checkmate", "MiG-41 Interceptador"]
		},
		"ship": {
			"light": ["Projeto 7 Gnevny", "Corveta Steregushchiy", "Submarino Kilo", "Projeto 1124 Grisha"],
			"medium": ["Cruzador Kirov", "Projeto 956 Sovremenny", "Fragata Gorshkov", "Submarino Akula"],
			"heavy": ["Sovetsky Soyuz", "Cruzador Ladoga", "Kuznetsov", "Submarino Typhoon"],
			"advanced": ["Lider Nuclear-X", "Borei-A Furtivo", "Trimarã Ártico Aegis", "Kirov Ciber"]
		}
	},
	"gbr": {
		"tank": {
			"light": ["Crusader Mk.III", "FV101 Scorpion", "Scimitar", "Ajax Recon"],
			"medium": ["Cromwell Mk.IV", "Comet I", "Centurion Mk.10", "Chieftain"],
			"heavy": ["Churchill VII", "Conqueror", "Challenger 1", "Challenger 2"],
			"advanced": ["Challenger 3 Digital", "Black Night APS", "Tempest UGV", "Sovereign-X"]
		},
		"aircraft": {
			"light": ["Spitfire Mk.IX", "Hurricane Mk.II", "Gloster Meteor", "Harrier Jump Jet"],
			"medium": ["De Havilland Mosquito", "Hawker Hunter", "SEPECAT Jaguar", "Lightning F.6"],
			"heavy": ["Avro Lancaster", "Avro Vulcan", "Tornado GR4", "Eurofighter Typhoon"],
			"advanced": ["BAE Tempest", "Taranis UCAV", "F-35B Royal", "Valkyrie Stealth"]
		},
		"ship": {
			"light": ["HMS Tribal", "HMS River", "HMS Astute", "HMS Flower"],
			"medium": ["HMS Belfast", "HMS Sheffield", "HMS Daring Type 45", "HMS Type 26"],
			"heavy": ["HMS Hood", "HMS King George V", "HMS Ark Royal", "HMS Queen Elizabeth"],
			"advanced": ["HMS Dreadnought-X", "HMS Vanguard Ciber", "Type 83 Aegis", "HMS Albion Stealth"]
		}
	},
	"jpn": {
		"tank": {
			"light": ["Tipo 95 Ha-Go", "Tipo 16 MCV", "Tipo 89 IFV", "Ke-Ni Leve"],
			"medium": ["Tipo 97 Chi-Ha", "Tipo 61", "Tipo 74 Nana-Yon", "Tipo 3 Chi-Nu"],
			"heavy": ["Tipo 90 Kyu-Maru", "Tipo 10 Hitomaru", "O-I Pesado", "Tipo 5 Chi-Ri"],
			"advanced": ["Hitomaru Evo-X", "Shinden UGV", "Raijin Autônomo", "Kagero Furtivo"]
		},
		"aircraft": {
			"light": ["A6M Zero", "Ki-43 Hayabusa", "F-1 Apoio", "T-4 Impulso"],
			"medium": ["Ki-84 Hayate", "N1K2 Shiden-Kai", "F-2 Viper Zero", "F-15J Kai"],
			"heavy": ["G4M Betty", "P-1 Patrulha", "C-2 Estratégico", "G8N Renzan"],
			"advanced": ["X-2 Shinshin", "F-X Shinden-II", "Hayabusa UCAV", "Amaterasu Vetorial"]
		},
		"ship": {
			"light": ["Shimakaze", "Yukikaze", "Submarino Soryu", "Fragata Mogami"],
			"medium": ["Takao", "Atago Aegis", "Maya", "Kongo DDG"],
			"heavy": ["Yamato", "Musashi", "Akagi", "Izumo"],
			"advanced": ["Taigei Furtivo", "DDX Kongo-Neo", "Trimarã Pacífico Aegis", "Yamato-X Rail"]
		}
	},
	"che": {
		"tank": {
			"light": ["Mowag Piranha", "Panzerjäger G13", "Mowag Eagle", "SPz 2000"],
			"medium": ["Panzer 58", "Panzer 61", "Panzer 68", "Piranha V"],
			"heavy": ["Panzer 87 Leo-CH", "Centurion Helvético", "Alpenwall Pesado", "Gotthard MBT"],
			"advanced": ["Piranha Ciber-X", "Helvetia UGV", "Alpenfestung Autônomo", "Tell Vetorial"]
		},
		"aircraft": {
			"light": ["Morane D-3801", "Pilatus PC-9", "Pilatus PC-21", "C-3603 Alpino"],
			"medium": ["FFA P-16", "Mirage III S", "F-5E Patrouille", "F/A-18C Alpino"],
			"heavy": ["Alpenadler", "Gletscher Patrulha", "Helvetia Intercep.", "St. Bernard Cargo"],
			"advanced": ["F-35A Helvetia", "Pilatus UCAV-X", "Alpenfalke Furtivo", "Matterhorn Drone"]
		},
		"ship": {
			"light": ["Patrulha Genebra", "Lancha Zurique", "Guarda Constança"],
			"medium": ["Monitor Helvético", "Escolta Leman"],
			"heavy": ["Cruzador Alpino"],
			"advanced": ["Trimarã Helvetia-X"]
		}
	},
	"bol": {
		"tank": {
			"light": ["SK-105 Kürassier-BO", "EE-9 Andino", "Vickers Altiplano", "Mowag Chaco"],
			"medium": ["Chaco Blindado", "Illimani Médio", "Potosí M-44", "Bolívar MBT"],
			"heavy": ["Cóndor dos Andes", "Tiahuanaco Pesado", "Cordilheira MB", "Sucre Blindado"],
			"advanced": ["Altiplano Ciber-X", "Inti Autônomo", "Cóndor Vetorial", "Andes Furtivo"]
		},
		"aircraft": {
			"light": ["Curtiss Hawk Andino", "T-33 Altiplano", "K-8W Karakorum", "Pilatus Boliviano"],
			"medium": ["Cóndor Real", "Illampu Caça", "Pampa Andino", "Sajama Interceptador"],
			"heavy": ["Cordilheira Pesado", "Titicaca Patrulha", "Chaco Estratégico"],
			"advanced": ["Inti UCAV", "Cóndor Furtivo-X", "Andes Vetorial", "Salar Orbital"]
		},
		"ship": {
			"light": ["Patrulha Titicaca", "Canhoneira Beni", "Lancha Mamoré"],
			"medium": ["Corveta Andina", "Escolta Altiplano"],
			"heavy": ["Cruzador Bolívar"],
			"advanced": ["Trimarã Titicaca-X"]
		}
	},
	"irn": {
		"tank": {
			"light": ["Tosan Leve", "Boragh IFV", "Sayyad Recon", "BMT-2 Persa"],
			"medium": ["Samsam", "Zulfiqar-1", "Zulfiqar-3", "Sabalan"],
			"heavy": ["Karrar MBT", "Ciro Pesado", "Persépolis MB", "Alborz Pesado"],
			"advanced": ["Karrar Ciber-X", "Heidar Autônomo", "Simurgh Furtivo", "Zagros Vetorial"]
		},
		"aircraft": {
			"light": ["Azarakhsh", "Kowsar", "Saeqeh", "Simorgh Leve"],
			"medium": ["HESA Shafaq", "F-14AM Persa", "Qaher Caça", "Alvand Interceptador"],
			"heavy": ["Persépolis Estratégico", "Damavand Patrulha", "Hormuz Pesado"],
			"advanced": ["Qaher-313 Furtivo", "Simorgh-191 UCAV", "Karrar Drone-X", "Simurgh Vetorial"]
		},
		"ship": {
			"light": ["Sina Corveta", "Submarino Ghadir", "Paykan", "Fateh"],
			"medium": ["Fragata Jamaran", "Fragata Sahand", "Fragata Dena", "Alvand"],
			"heavy": ["Makran Base", "Khalij Fars", "Ciro Grande", "Hormuz Cruzador"],
			"advanced": ["Persépolis Trimarã", "Dena Aegis-X", "Fateh Furtivo", "Persia Orbital"]
		}
	}
}


## Designações de helicópteros, no mesmo formato de papéis dos demais veículos.
const HELICOPTER_NAMES: Dictionary = {
	"bra": {
		"light": ["HB-315 Beija-Flor", "H-13 Bem-Te-Vi", "Esquilo HB-350"],
		"medium": ["UH-1H Sapão", "HM-1 Pantera", "Super Lynx Marinha"],
		"heavy": ["HM-4 Jaguar", "H-36 Caracal", "AH-2 Sabre"],
		"advanced": ["Harpia Rotativa", "Boitatá Furtivo", "Gavião Coaxial-X"]
	},
	"usa": {
		"light": ["R-4 Hoverfly", "H-13 Sioux", "OH-6 Cayuse"],
		"medium": ["UH-1 Iroquois", "AH-1 Cobra", "UH-60 Black Hawk"],
		"heavy": ["CH-47 Chinook", "CH-53 Sea Stallion", "CH-54 Tarhe"],
		"advanced": ["AH-64E Guardian", "RAH-66 Comanche", "S-97 Raider"]
	},
	"deu": {
		"light": ["Fl 282 Kolibri", "Fa 223 Drache", "Bo 105"],
		"medium": ["Bo 105 PAH-1", "BK 117", "NH90 Heer"],
		"heavy": ["CH-53G Stallion", "CH-53K Hansa"],
		"advanced": ["Tiger UHT", "H145M Luchs-X", "Walküre Rotor"]
	},
	"ussr": {
		"light": ["Ka-10", "Mi-1 Moskvich", "Mi-2"],
		"medium": ["Mi-4", "Mi-8 Hip", "Ka-27 Helix"],
		"heavy": ["Mi-6 Hook", "Mi-24 Hind", "Mi-26 Halo"],
		"advanced": ["Ka-52 Alligator", "Mi-28NM", "Ka-92 Vysota"]
	},
	"gbr": {
		"light": ["Bristol Sycamore", "Westland Dragonfly", "Westland Scout"],
		"medium": ["Westland Wessex", "Westland Lynx", "Westland Puma"],
		"heavy": ["Bristol Belvedere", "Sea King", "Merlin HM2"],
		"advanced": ["Apache AH Mk.2", "Wildcat-X", "Tempest Rotor"]
	},
	"jpn": {
		"light": ["Kayaba Ka-Go", "Kawasaki KH-4", "OH-1 Ninja"],
		"medium": ["UH-1J Hiyodori", "UH-60JA", "SH-60K"],
		"heavy": ["CH-47JA", "MCH-101"],
		"advanced": ["AH-64D Raijin", "OH-X Kagero", "Tsubame Coaxial"]
	},
	"che": {
		"light": ["Alouette II", "Alouette III", "EC635"],
		"medium": ["Super Puma TH89", "Cougar TH98"],
		"heavy": ["Gotthard Cargo"],
		"advanced": ["Alpenfalke Rotor", "Matterhorn-X"]
	},
	"bol": {
		"light": ["Hiller Altiplano", "SA-315 Lama"],
		"medium": ["UH-1H Andino", "H-145 Illimani"],
		"heavy": ["Super Puma Sucre"],
		"advanced": ["Cóndor Rotor-X", "Inti Furtivo"]
	},
	"irn": {
		"light": ["HESA Zafar", "Bell 206 Ranger"],
		"medium": ["Panha 2061", "Panha Shabaviz"],
		"heavy": ["CH-47C Alborz", "RH-53D Hormuz"],
		"advanced": ["Toufan-2", "Saba-248", "Simurgh Rotor"]
	}
}


static func suggest_name(
	country_id: String,
	vehicle_type: String,
	era: int,
	slot_parts: Dictionary,
	catalog: RefCounted,
	existing_blueprints: Array = [],
	variant_offset: int = 0
) -> String:
	var c_key: String = country_id if NAMES_BY_COUNTRY.has(country_id) else "bra"
	var by_country: Dictionary = NAMES_BY_COUNTRY[c_key] as Dictionary
	var v_key: String = vehicle_type if by_country.has(vehicle_type) else "tank"
	var by_role: Dictionary = (HELICOPTER_NAMES[c_key] if vehicle_type == "helicopter" else by_country[v_key]) as Dictionary

	var role: String = _infer_role(vehicle_type, era, slot_parts, catalog)
	var pool: Array = by_role.get(role, by_role.get("medium", ["Modelo Nacional"])) as Array
	if pool.is_empty():
		pool = ["Modelo Nacional"]

	# Deterministic index influenced by chosen parts + variant_offset
	var hash_acc: int = variant_offset * 3 + era * 7
	for k: String in slot_parts.keys():
		var pid: String = str(slot_parts[k])
		for i: int in range(pid.length()):
			hash_acc += pid.unicode_at(i)

	var used_names: Dictionary = {}
	for bp_v: Variant in existing_blueprints:
		var bp: Dictionary = bp_v as Dictionary
		used_names[str(bp.get("name", "")).to_lower()] = true

	var pool_size: int = pool.size()
	for attempt: int in range(pool_size):
		var idx: int = posmod(hash_acc + attempt, pool_size)
		var candidate: String = str(pool[idx])
		if not used_names.has(candidate.to_lower()):
			return candidate

	# All base names used -> append clean Era/series suffix ("Mk.II", "Mod.3", etc.)
	var base: String = str(pool[posmod(hash_acc, pool_size)])
	var roman: Array[String] = ["II", "III", "IV", "V", "VI", "VII"]
	for r_str: String in roman:
		var numbered: String = "%s %s" % [base, r_str]
		if not used_names.has(numbered.to_lower()):
			return numbered
	return "%s E%d" % [base, era]


static func _infer_role(vehicle_type: String, era: int, slot_parts: Dictionary, catalog: RefCounted) -> String:
	var total_weight: int = 0
	var max_part_era: int = 1
	var cyber_or_stealth: int = 0
	if catalog != null:
		for k: String in slot_parts.keys():
			var p: Dictionary = catalog.get_part(str(slot_parts[k]))
			total_weight += int(p.get("weight", 0))
			max_part_era = maxi(max_part_era, int(p.get("era_unlocked", 1)))
			cyber_or_stealth += int(p.get("cyber_bonus", 0)) + int(p.get("stealth", 0))

	if era >= 3 or max_part_era >= 3 or cyber_or_stealth >= 20:
		return "advanced"
	if vehicle_type == "tank":
		if total_weight <= 34:
			return "light"
		if total_weight >= 54:
			return "heavy"
		return "medium"
	if vehicle_type == "aircraft":
		if total_weight <= 24:
			return "light"
		if total_weight >= 38:
			return "heavy"
		return "medium"
	if vehicle_type == "helicopter":
		if total_weight <= 24:
			return "light"
		if total_weight >= 40:
			return "heavy"
		return "medium"
	# ship
	if total_weight <= 56:
		return "light"
	if total_weight >= 84:
		return "heavy"
	return "medium"
