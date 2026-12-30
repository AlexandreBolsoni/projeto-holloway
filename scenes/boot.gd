extends Control
## Primeira tela: a animação de abertura começa na hora e o jogo é lido atrás dela.

const OpeningSequenceScript = preload("res://scenes/ui/opening_sequence.gd")
const MAIN: String = "res://scenes/main.tscn"
## A leitura vai até aqui; o resto da barra é a montagem das telas.
const READ_SHARE: float = 0.88

var _opening: Control
var _layer: CanvasLayer
var _progress: Array = []
var _started: int = 0


func _ready() -> void:
	set_process(false)
	_layer = CanvasLayer.new()
	_layer.name = "OpeningLayer"
	_layer.layer = 90
	add_child(_layer)
	_opening = OpeningSequenceScript.new()
	_opening.name = "OpeningSequence"
	_opening.set("game_ready", false)
	_layer.add_child(_opening)
	# Espera a primeira cena aparecer antes de começar a parte pesada.
	await get_tree().process_frame
	await get_tree().process_frame
	_started = Time.get_ticks_msec()
	ResourceLoader.load_threaded_request(MAIN)
	set_process(true)


func _process(_delta: float) -> void:
	match ResourceLoader.load_threaded_get_status(MAIN, _progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var p: float = float(_progress[0]) if not _progress.is_empty() else 0.0
			# Os scripts contam como um bloco só, então a barra também anda com o tempo.
			var by_time: float = 1.0 - exp(-float(Time.get_ticks_msec() - _started) / 2600.0)
			_opening.set("load_ratio", maxf(p, by_time) * READ_SHARE)
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_enter(ResourceLoader.load_threaded_get(MAIN) as PackedScene)
		_:
			set_process(false)
			_retry()


## Se a leitura atrás da animação falhar, lê de novo do jeito direto; a animação para por um instante.
func _retry() -> void:
	await get_tree().process_frame
	var packed: PackedScene = ResourceLoader.load(MAIN, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as PackedScene
	if packed == null:
		_opening.call("show_problem", "Não foi possível abrir o jogo. Feche e abra de novo.")
		return
	_enter(packed)


func _enter(packed: PackedScene) -> void:
	var main: Node = packed.instantiate()
	main.set_meta("behind_boot", true)
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	if not bool(main.get("is_shell_ready")):
		await Signal(main, "shell_ready")
	_opening.set("load_ratio", 1.0)
	await get_tree().process_frame
	main.call("adopt_opening", _layer, _opening)
	_opening.set("game_ready", true)
	queue_free()
