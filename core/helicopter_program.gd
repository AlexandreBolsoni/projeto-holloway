class_name HelicopterProgram
extends RefCounted
## Programa Nacional de Helicópteros: no modo história a oficina abre na Paz I (1946), quando os primeiros
## helicópteros militares entram em produção; no Modo Livre (contemporâneo) está sempre disponível.

const VEHICLE_TYPE: String = "helicopter"
const FIRST_STORY_PHASE: int = 2
const FIRST_STORY_YEAR: int = 1946

## Peças pioneiras gratuitas. Saves criados antes da oficina existir recebem esta mesma lista.
const STARTER_PART_IDS: Array[String] = [
	"hf_e1_open_truss", "hf_e1_fabric_observer",
	"hr_e1_two_blade_wood", "hr_e1_three_blade_fabric",
	"heng_e1_flat_six", "heng_e1_radial_7",
	"hm_e1_observer_radio", "hm_e1_stretchers"
]


static func is_available(state: RefCounted) -> bool:
	if state == null:
		return false
	if "phase_index" in state:
		return int(state.get("phase_index")) >= FIRST_STORY_PHASE
	return true


static func is_part_available(state: RefCounted, part: Dictionary) -> bool:
	return str(part.get("vehicle_type", "")) != VEHICLE_TYPE or is_available(state)


static func locked_message() -> String:
	return "A Oficina de Helicópteros abre em %d, na Paz I, quando os primeiros modelos militares ficam prontos para a produção." % FIRST_STORY_YEAR


static func grant_starter_parts(unlocked_ids: Array) -> void:
	for pid: String in STARTER_PART_IDS:
		if not unlocked_ids.has(pid):
			unlocked_ids.append(pid)
