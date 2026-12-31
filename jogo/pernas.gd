# Pernas retas parado e corrida arrumada (autoload)
extends Node

const B = preload("res://boneco.gd")


func _ready() -> void:
	# roda depois do jogo ter animado os bonecos
	process_priority = 100
	_fechar_maos()


func _process(delta: float) -> void:
	var jogo := get_tree().current_scene
	if jogo == null:
		return
	var lobby = jogo.get("boneco_lobby")
	if is_instance_valid(lobby):
		_alinhar(lobby, delta)
		_correr(lobby, delta, false)
	var lutadores = jogo.get("lutadores")
	if lutadores is Array:
		for l in lutadores:
			if is_instance_valid(l.no):
				_alinhar(l.no, delta)
				var curando = jogo.get("curando")
				var curo: bool = l == jogo.get("eu") and curando != null and curando > 0.0
				_correr(l.no, delta, l.soco > 0.0 or curo)


func _alinhar(p: Node3D, delta: float) -> void:
	if not p.has_meta("j"):
		return
	var j: Dictionary = p.get_meta("j")
	var sk: Skeleton3D = j.sk
	# só o "Idle" normal: queda e paraquedas tocam o Idle mais devagar e têm pose própria
	var parado: bool = p.get_meta("anim") == "Idle" and is_equal_approx(j.ap.speed_scale, 1.0)
	if not parado:
		p.set_meta("reto", 0.0)
		return
	# entra aos poucos, para não dar tranco ao parar
	var peso := minf(1.0, float(p.get_meta("reto", 0.0)) + delta * 6.0)
	p.set_meta("reto", peso)
	for s in [["L", 1.0], ["R", -1.0]]:
		var pe := sk.find_bone("DEF-foot." + s[0])
		var antes := sk.get_bone_global_pose(pe).basis.get_rotation_quaternion()
		B._apontar(sk, j["DEF-thigh." + s[0]], Vector3(0.05 * s[1], -1.0, 0.0), peso)
		B._apontar(sk, j["DEF-shin." + s[0]], Vector3(0.03 * s[1], -1.0, 0.0), peso)
		# o pé continua plantado como na animação
		var agora := sk.get_bone_global_pose(pe).basis.get_rotation_quaternion()
		B._girar(sk, pe, antes * agora.inverse())
	B._fora_do_chao(j.r, sk)


# ciclo de corrida: pernas, tronco, quique e braços no mesmo passo
func _correr(p: Node3D, delta: float, braco_ocupado: bool) -> void:
	if not p.has_meta("j"):
		return
	var anim: String = p.get_meta("anim")
	if anim != "Sprint" and anim != "Jog_Fwd":
		p.set_meta("corre", 0.0)
		return
	var j: Dictionary = p.get_meta("j")
	var sk: Skeleton3D = j.sk
	# só mexe quando o jogo animou de novo, senão os giros se somam
	var tempo: float = j.ap.current_animation_position
	if is_equal_approx(float(p.get_meta("tempo_corrida", -1.0)), tempo):
		return
	p.set_meta("tempo_corrida", tempo)
	var peso := minf(1.0, float(p.get_meta("corre", 0.0)) + delta * 8.0)
	p.set_meta("corre", peso)
	var forte := 1.0 if anim == "Sprint" else 0.7
	var fase: float = tempo / j.ap.current_animation_length * TAU
	# sem arma na mão (a arma empunhada fica por conta do jogo)
	var livre: bool = not braco_ocupado and j.suporte.transform.basis.is_equal_approx(Basis.IDENTITY)

	# corpo sobe quando as pernas abrem e desce quando elas se cruzam
	j.r.position.y += (0.06 * pow(sin(fase), 2.0) - 0.02) * forte * peso
	if livre:
		# tronco inclinado para a frente e torcendo junto com os braços
		B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.22 * forte), peso)
		B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, 0.14 * forte * sin(fase)), peso)
		# cabeça continua olhando para a frente
		B._girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, -0.15 * forte), peso)

	for s in [["L", 1.0, 0.0], ["R", -1.0, PI]]:
		var lado: float = s[1]
		var f: float = fase + s[2]
		# joelho sobe na frente e o calcanhar dobra atrás quando a perna volta
		var coxa := 0.18 + 0.7 * forte * sin(f)
		var volta := maxf(0.0, cos(f))
		var canela := coxa - 0.25 - 1.6 * forte * volta * volta
		B._apontar(sk, j["DEF-thigh." + s[0]], Vector3(0.03 * lado, -cos(coxa), sin(coxa)), peso)
		B._apontar(sk, j["DEF-shin." + s[0]], Vector3(0.01 * lado, -cos(canela), sin(canela)), peso)
		if livre:
			# braço contrário à perna, cotovelo dobrado, fecha mais quando vai à frente
			var ombro := -0.15 - 0.75 * forte * sin(f)
			var cotovelo := ombro + 1.5 - 0.3 * sin(f)
			var frente := Vector3(-0.1 * lado, -cos(cotovelo), sin(cotovelo))
			B._apontar(sk, j["DEF-upper_arm." + s[0]], Vector3(0.2 * lado, -cos(ombro), sin(ombro)), peso)
			B._apontar(sk, j["DEF-forearm." + s[0]], frente, peso)
			B._apontar(sk, j["DEF-hand." + s[0]], frente, peso)


# dobra os dedos do personagem novo para dentro da palma (punho meio fechado)
func _fechar_maos() -> void:
	var nov := get_node_or_null("/root/Novidades")
	if nov == null or nov._malha == null:
		return
	var a: Array = nov._malha.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var raio := 0.036
	for i in pos.size():
		var p := pos[i]
		# na pose de descanso os braços estão abertos: os dedos passam de x = 0.81
		var s := absf(p.x) - 0.81
		if s <= 0.0 or p.y < 1.2:
			continue
		var lado := signf(p.x)
		var ang := minf(s / raio, 2.7)
		var fora := p.y - 1.44 + raio
		var resto := maxf(0.0, s - 2.7 * raio)
		pos[i] = Vector3(lado * (0.81 + fora * sin(ang) + resto * cos(ang)),
			1.44 - raio + fora * cos(ang) - resto * sin(ang), p.z)
		nor[i] = nor[i].rotated(Vector3.BACK, -lado * ang)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	nov._malha = malha
