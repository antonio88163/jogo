# Pernas retas parado, corrida arrumada e arma na mão (autoload)
extends Node

const B = preload("res://boneco.gd")
const ANDANDO := ["Idle", "Walk", "Jog_Fwd", "Sprint"]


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
		_arma(lobby, delta, false)
		_correr(lobby, delta, false)
	var lutadores = jogo.get("lutadores")
	if lutadores is Array:
		for l in lutadores:
			if is_instance_valid(l.no):
				_alinhar(l.no, delta)
				var curando = jogo.get("curando")
				var curo: bool = l == jogo.get("eu") and curando != null and curando > 0.0
				_arma(l.no, delta, l.soco > 0.0 or curo)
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


# arma na mão: tronco menos torcido, arma junto do corpo e movimento suave ao puxar
func _arma(p: Node3D, delta: float, braco_ocupado: bool) -> void:
	if not p.has_meta("j"):
		return
	var j: Dictionary = p.get_meta("j")
	var sk: Skeleton3D = j.sk
	var mao: Node3D = j.suporte
	var anim: String = p.get_meta("anim")
	var armado: bool = not mao.transform.basis.is_equal_approx(Basis.IDENTITY)
	if not armado or braco_ocupado or not anim in ANDANDO or (anim == "Idle" and not is_equal_approx(j.ap.speed_scale, 1.0)):
		p.remove_meta("arma_pos")
		return
	# só mexe quando o jogo animou de novo, senão os giros se somam
	var tempo: float = j.ap.current_animation_position
	if is_equal_approx(float(p.get_meta("tempo_arma", -1.0)), tempo):
		return
	p.set_meta("tempo_arma", tempo)

	var aponta: Basis = mao.transform.basis.orthonormalized()
	var frente := aponta.z
	# o jogo vira a arma para um lado quando corre e para o outro quando só carrega
	var correndo := frente.x > 0.3
	var carregando := frente.x < -0.05
	# arma longa: a mão esquerda fica à frente do cabo
	var esq_osso: int = j["DEF-hand.L"]
	var mao_esq: Vector3 = mao.transform.affine_inverse() * sk.get_bone_global_pose(esq_osso).origin
	var longa := mao_esq.z > 0.03

	if carregando:
		B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, 0.35))
		B._girar(sk, j["DEF-neck"], Quaternion(Vector3.UP, -0.25))
	if correndo:
		B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.16))

	var direito := sk.get_bone_global_pose(j["DEF-upper_arm.R"]).origin
	var esquerdo := sk.get_bone_global_pose(j["DEF-upper_arm.L"]).origin
	# posição da arma contada a partir do ombro, para não atrasar quando o boneco anda
	var alvo: Vector3 = mao.transform.origin - direito
	if correndo:
		var fase: float = tempo / j.ap.current_animation_length * TAU
		alvo = (direito + esquerdo) / 2.0 + Vector3(-0.03, -0.2 + 0.022 * sin(fase * 2.0), 0.25) - direito
		aponta = Basis(Vector3.UP, 0.75) * Basis(Vector3.RIGHT, -0.35)
	elif carregando:
		var mira := asin(clampf(frente.y, -1.0, 1.0)) - 0.16
		alvo = Vector3(0.07, -0.21, 0.25)
		aponta = Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.1 - mira)

	var giro: Quaternion = aponta.get_rotation_quaternion()
	# ao puxar, a arma começa embaixo e sobe
	var pos_antes: Vector3 = p.get_meta("arma_pos", Vector3(-0.02, -0.42, 0.12))
	var giro_antes: Quaternion = p.get_meta("arma_giro", Quaternion(Vector3.RIGHT, 1.0)) if p.has_meta("arma_pos") else Quaternion(Vector3.RIGHT, 1.0)
	var k := 1.0 - exp(-delta * 14.0)
	var pos := pos_antes.lerp(alvo, k)
	giro = giro_antes.slerp(giro, k)
	p.set_meta("arma_pos", pos)
	p.set_meta("arma_giro", giro)

	var b := Basis(giro)
	var onde := direito + pos
	mao.transform = Transform3D(b * Basis.from_scale(Vector3.ONE * 0.92), onde)
	var punho := onde + b * Vector3(-0.035, -0.07, -0.15)
	var apoio := onde + b * (Vector3(0.05, -0.075, 0.2) if longa else Vector3(0.045, -0.11, -0.13))
	B._braco(j, "R", punho, Vector3(-0.8, -0.7, -0.2))
	B._braco(j, "L", apoio, Vector3(0.6, -1.0, -0.1))
	B._apontar(sk, j["DEF-hand.R"], b * Vector3(0.18, 0.12, 1.0))
	B._apontar(sk, j["DEF-hand.L"], b * Vector3(-0.55, 0.15, 0.8))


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
	# sem arma na mão (a arma empunhada é tratada em _arma)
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
