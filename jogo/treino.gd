# treino (balas infinitas, um bot parado e um andando) e efeito do lobby (autoload)
extends Node

var tempo := 0.0
var aros: Array[MeshInstance3D] = []


func _ready() -> void:
	process_priority = 110


func _process(delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("palco") == null:
		return
	tempo += delta
	if not jogo.palco.has_meta("efeito"):
		_efeito(jogo.palco)
	for i in aros.size():
		if is_instance_valid(aros[i]):
			aros[i].rotate_object_local(Vector3.UP, delta * (0.6 if i % 2 == 0 else -0.4))
	if jogo.treino and jogo.rodando and jogo.eu:
		_treinar(jogo)


func _treinar(jogo) -> void:
	# sobram só o jogador e dois bots
	while jogo.lutadores.size() > 3:
		var sobra = jogo.lutadores.pop_back()
		sobra.no.queue_free()
	var eu = jogo.eu
	for k in 3:
		if eu.armas[k] != "":
			eu.balas[k] = jogo.ARMAS[eu.armas[k]].pente
			eu.reserva[k] = 999
	eu.gelos = jogo.maximo(eu)
	eu.kits = jogo.maximo(eu)
	if jogo.lutadores.size() > 2:
		var bot = jogo.lutadores[2]
		if bot.vivo:
			var x := 3.0 + sin(tempo * 0.9) * 6.0
			bot.pos = Vector3(x, jogo.ilha.altura(x, -44.0), -44.0)


func _brilho(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = cor
	return m


# portal girando e faíscas subindo atrás do boneco
func _efeito(palco: Node3D) -> void:
	palco.set_meta("efeito", true)
	aros.clear()
	var cores := [Color(1.0, 0.55, 0.1, 0.8), Color(0.2, 0.8, 1.0, 0.6), Color(0.7, 0.3, 1.0, 0.45)]
	for i in cores.size():
		var malha := TorusMesh.new()
		malha.inner_radius = 0.85 + i * 0.22
		malha.outer_radius = malha.inner_radius + 0.05
		malha.rings = 7 + i * 2
		var aro := MeshInstance3D.new()
		aro.mesh = malha
		aro.material_override = _brilho(cores[i])
		aro.position = Vector3(0, 1.15, -1.2 - i * 0.05)
		aro.rotation.x = PI / 2
		palco.add_child(aro)
		aros.append(aro)
	var faisca := QuadMesh.new()
	faisca.size = Vector2(0.05, 0.05)
	var mf := _brilho(Color(1.0, 0.7, 0.25, 0.9))
	mf.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	faisca.material = mf
	var p := CPUParticles3D.new()
	p.mesh = faisca
	p.amount = 60
	p.lifetime = 2.8
	p.preprocess = 2.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.6, 0.1, 0.4)
	p.direction = Vector3.UP
	p.spread = 8.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.1
	p.position = Vector3(0, 0.0, -0.9)
	palco.add_child(p)
