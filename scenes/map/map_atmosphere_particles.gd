class_name MapAtmosphereParticles
extends Node2D
## Fumaça e faíscas das frentes de guerra no mapa (as nuvens ficam em map_clouds.gdshaderinc):
## - Emissores GPUParticles2D discretos de fumaça/faísca tática sobre frentes de conflito ativas.
## - Cap estrito respeitando PerformanceManager (0 em ultra_light/eco, 8 balanced, 18 high, 24 ultra).
## - Congelamento total no sleep / troca de aba (0 custo CPU/GPU quando inativo).

static var _shared_smoke_alpha_tex: ImageTexture = null

var _particles_cap: int = 0
var _rendering_active: bool = true
var _war_emitters: Array[GPUParticles2D] = []
var _conflict_points: Array[Vector2] = []


func _ready() -> void:
	z_index = 3
	_ensure_alpha_textures()
	_rebuild_pool()


static func _ensure_alpha_textures() -> void:
	if _shared_smoke_alpha_tex == null:
		var sz2: int = 32
		var img2: Image = Image.create(sz2, sz2, false, Image.FORMAT_RGBA8)
		for y: int in range(sz2):
			for x: int in range(sz2):
				var u: float = (float(x) / float(sz2 - 1)) * 2.0 - 1.0
				var v: float = (float(y) / float(sz2 - 1)) * 2.0 - 1.0
				var d: float = Vector2(u, v).length()
				var a: float = clampf(1.0 - smoothstep(0.10, 0.95, d), 0.0, 1.0)
				img2.set_pixel(x, y, Color(1.0, 0.86, 0.68, a * a))
		_shared_smoke_alpha_tex = ImageTexture.create_from_image(img2)


func set_particles_cap(cap: int) -> void:
	var clamped: int = clampi(cap, 0, 24)
	if clamped == _particles_cap:
		_sync_active_state()
		return
	_particles_cap = clamped
	_rebuild_pool()


func set_rendering_active(active: bool) -> void:
	_rendering_active = active
	_sync_active_state()


func set_conflict_points(points: Array[Vector2]) -> void:
	_conflict_points = points.duplicate()
	_sync_war_emitters()


func get_stats() -> Dictionary:
	var active_war: int = 0
	for em: GPUParticles2D in _war_emitters:
		if is_instance_valid(em) and em.emitting:
			active_war += 1
	return {
		"cap": _particles_cap,
		"war_emitter_count": _war_emitters.size(),
		"active_war_emitters": active_war,
		"is_active": (_rendering_active and _particles_cap > 0),
		"has_alpha_textures": _shared_smoke_alpha_tex != null
	}


func _rebuild_pool() -> void:
	for em: GPUParticles2D in _war_emitters:
		if is_instance_valid(em):
			em.queue_free()
	_war_emitters.clear()

	if _particles_cap <= 0:
		_sync_active_state()
		return

	_ensure_alpha_textures()

	# Só os níveis alto e ultra têm orçamento para fumaça: o cap começa em 18
	var war_budget: int = maxi(0, _particles_cap - 14)
	# GPU Particles2D for active war fronts (only when cap allows, e.g. high/ultra)
	if war_budget >= 4 and DisplayServer.get_name() != "headless":
		var emitter_cnt: int = mini(3, war_budget / 3)
		var per_em: int = clampi(war_budget / maxi(1, emitter_cnt), 2, 4)
		for wi: int in range(emitter_cnt):
			var gp: GPUParticles2D = GPUParticles2D.new()
			gp.name = "WarFrontGPU_%d" % wi
			gp.texture = _shared_smoke_alpha_tex
			gp.amount = per_em
			gp.lifetime = 2.4
			gp.preprocess = 0.5
			gp.one_shot = false
			gp.emitting = false
			gp.visible = false
			var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 12.0
			pm.direction = Vector3(0.25, -1.0, 0.0)
			pm.spread = 32.0
			pm.gravity = Vector3(4.0, -8.0, 0.0)
			pm.initial_velocity_min = 4.0
			pm.initial_velocity_max = 11.0
			pm.scale_min = 0.55
			pm.scale_max = 1.25
			pm.color = Color(1.0, 0.58, 0.32, 0.42)
			gp.process_material = pm
			add_child(gp)
			_war_emitters.append(gp)

	_sync_war_emitters()
	_sync_active_state()


func _sync_war_emitters() -> void:
	var live: bool = (_rendering_active and _particles_cap > 0)
	for i: int in range(_war_emitters.size()):
		var em: GPUParticles2D = _war_emitters[i]
		if not is_instance_valid(em):
			continue
		if i < _conflict_points.size() and live:
			em.position = _conflict_points[i]
			em.visible = true
			em.emitting = true
		else:
			em.emitting = false
			em.visible = false


func _sync_active_state() -> void:
	var live: bool = (_rendering_active and _particles_cap > 0)
	visible = live
	_sync_war_emitters()
