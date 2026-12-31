# postura reta, corrida solta, cura com círculo, prancha nova, janela e gelo liso
extends "res://ff8.gd"

var _anel_cura: Control
var _poeira: CPUParticles3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	var n := Node.new()
	n.set_script(load("res://depois.gd"))
	add_child(n)
	var camada := CanvasLayer.new()
	camada.layer = 15
	add_child(camada)
	_anel_cura = Control.new()
	_anel_cura.set_anchors_preset(Control.PRESET_FULL_RECT)
	_anel_cura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anel_cura.draw.connect(_desenhar_cura)
	camada.add_child(_anel_cura)
	_poeira = _particulas(Color(0.82, 0.76, 0.64, 0.7), 0.16, 14, 0.45)
	_poeira.direction = Vector3.UP
	_poeira.gravity = Vector3(0, 0.6, 0)
	add_child(_poeira)


func _particulas(cor: Color, tam: float, quantas: int, vida: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var malha := SphereMesh.new()
	malha.radius = tam / 2.0
	malha.height = tam
	malha.radial_segments = 6
	malha.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = cor
	malha.material = mat
	p.mesh = malha
	p.amount = quantas
	p.lifetime = vida
	p.local_coords = false
	p.spread = 40.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.emitting = false
	return p


# tira as bolas e peças pretas presas nos braços e pernas
func _novo_lutador(i: int, nomes: Array) -> Lutador:
	var l := super._novo_lutador(i, nomes)
	var sk: Skeleton3D = l.no.get_meta("j").sk
	for a in sk.get_children():
		if a is BoneAttachment3D and ("arm" in a.bone_name or "shin" in a.bone_name):
			for malha in a.find_children("*", "MeshInstance3D", true, false):
				if is_equal_approx(malha.visibility_range_end, 45.0):
					malha.visible = false
	return l


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	if not l.vivo or not l.no.visible or l.estado != "chao" or l.deitado:
		return
	var j: Dictionary = l.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	var mao: Node3D = j.suporte
	var curo: bool = l == eu and curando > 0.0
	mao.visible = not curo
	if curo:
		_pose_cura(l, j, sk)
		return
	var armado: bool = l.atual >= 0
	var correndo: bool = l == eu and hud.direcao.length() > 0.6 and not l.agacha
	# endireita as costas, que as animações somadas deixavam corcundas
	var volta: float = float(l.no.get_meta("frente", 0.0)) * 0.85
	var anim: String = l.no.get_meta("anim", "")
	if l == eu and not armado and not l.agacha and not mirando and (correndo_travado or hud.direcao.y < -0.9):
		volta += 0.22
	if anim == "Sprint":
		volta += 0.2
	elif anim.begins_with("Crouch"):
		volta += 0.28
	var ombro := _ombro(j, "R")
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, -volta))
	B._girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, volta * 0.5))
	if armado:
		if l.recarga <= 0.0:
			mao.position += _ombro(j, "R") - ombro
			var aponta: Basis = mao.transform.basis.orthonormalized()
			var apoio := Vector3(0.04, -0.07, 0.11) if ARMAS[l.armas[l.atual]].tipo == "longa" else Vector3(0.045, -0.11, -0.13)
			B._braco(j, "R", mao.position + aponta * Vector3(-0.035, -0.07, -0.15), Vector3(-0.7, -1.0, -0.2))
			B._braco(j, "L", mao.position + aponta * apoio, Vector3(0.7, -1.0, 0.0))
	elif correndo and l.soco <= 0.0:
		# braços soltos, um para a frente e outro para trás
		var passada: float = sin(float(l.no.get_meta("fase", 0.0)))
		for par in [["L", 1.0], ["R", -1.0]]:
			var x: float = par[1]
			var vai: float = passada * x
			B._apontar(sk, j["DEF-upper_arm." + par[0]], Vector3(0.2 * x, -1.0, vai * 0.8))
			B._apontar(sk, j["DEF-forearm." + par[0]], Vector3(0.04 * x, -0.25 + vai * 0.45, 0.9))


# ajoelhado, fazendo o curativo no peito
func _pose_cura(l: Lutador, j: Dictionary, sk: Skeleton3D) -> void:
	sk.reset_bone_poses()
	_perna(j, "L", Vector3(0.14, -0.2, 1.0), Vector3(0.03, -1.0, 0.0), 1.0)
	_perna(j, "R", Vector3(-0.14, -1.0, 0.12), Vector3(-0.05, -0.1, -1.0), 1.0)
	var mexe: float = sin(tempo * 9.0) * 0.06
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.12))
	B._girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, 0.35))
	B._braco(j, "R", _ombro(j, "R") + Vector3(0.13 + mexe, -0.2 + mexe, 0.24), Vector3(-1.0, -0.6, -0.2))
	B._braco(j, "L", _ombro(j, "L") + Vector3(-0.13 + mexe, -0.22 - mexe, 0.25), Vector3(1.0, -0.6, -0.2))
	var r: Node3D = j.r
	r.position.y += 0.09 - minf(_altura_osso(l, sk, "DEF-foot.L"), _altura_osso(l, sk, "DEF-shin.R"))


func _desenhar_cura() -> void:
	if eu == null or curando <= 0.0 or not rodando:
		return
	var c := Vector2(_anel_cura.size.x * 0.5, _anel_cura.size.y * 0.66)
	var parte: float = clampf(1.0 - curando / 3.0, 0.0, 1.0)
	var verde := Color(0.3, 1.0, 0.55)
	_anel_cura.draw_circle(c, 56.0, Color(0.03, 0.08, 0.1, 0.75))
	_anel_cura.draw_arc(c, 50.0, 0, TAU, 72, Color(1, 1, 1, 0.18), 9.0, true)
	_anel_cura.draw_arc(c, 50.0, -PI / 2, -PI / 2 + TAU * parte, 72, verde, 9.0, true)
	_anel_cura.draw_circle(c + Vector2.from_angle(-PI / 2 + TAU * parte) * 50.0, 7.0, Color.WHITE)
	_anel_cura.draw_rect(Rect2(c + Vector2(-6, -28), Vector2(12, 34)), verde)
	_anel_cura.draw_rect(Rect2(c + Vector2(-17, -17), Vector2(34, 12)), verde)
	_anel_cura.draw_string(ThemeDB.fallback_font, c + Vector2(-50, 30), "%d%%" % int(parte * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 20, Color.WHITE)


func depois(delta: float) -> void:
	_t += delta
	_anel_cura.queue_redraw()
	_poeira.emitting = false
	var m: Node = get_node_or_null("/root/Melhorias")
	if eu == null or not rodando or not eu.vivo or m == null:
		return
	var j: Dictionary = eu.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	if eu.estado == "chao":
		_poeira.position = eu.pos + Vector3(0, 0.08, 0)
		_poeira.emitting = hud.direcao.length() > 0.85 and not eu.agacha and not eu.deitado
	if eu.estado == "queda":
		if is_instance_valid(m.prancha):
			if not m.prancha.has_meta("nova"):
				_prancha_nova(m.prancha)
			_pose_prancha(j, sk)
	elif eu.estado == "chao" and m.salto < 1.0:
		_pose_janela(float(m.salto), j, sk)


func _prancha_nova(p: Node3D) -> void:
	p.set_meta("nova", true)
	for c in p.get_children():
		c.visible = false
	var g := Node3D.new()
	var azul := Color("1b2a4a")
	var neon := Color("35e6ff")
	M.cubo(g, Vector3(0.52, 0.07, 1.3), Vector3(0, -0.08, 0), azul)
	for z in [-0.65, 0.65]:
		M.tubo(g, 0.26, 0.26, 0.07, Vector3(0, -0.08, z), azul).scale.z = 1.35
	for x in [-0.24, 0.24]:
		M.cubo(g, Vector3(0.035, 0.085, 1.4), Vector3(x, -0.08, 0), neon, true)
	M.cubo(g, Vector3(0.12, 0.012, 1.7), Vector3(0, -0.04, 0), Color("ff8a2a"), true)
	for x in [-0.17, 0.17]:
		M.tubo(g, 0.085, 0.11, 0.24, Vector3(x, -0.13, 0.85), Color("8b95a5")).rotation.x = PI / 2
		M.bola(g, 0.07, Vector3(x, -0.13, 0.99), neon)
	p.add_child(M.fundir(g))
	for x in [-0.17, 0.17]:
		var rastro := _particulas(Color(0.3, 0.9, 1.0, 0.65), 0.14, 40, 0.5)
		rastro.position = Vector3(x, -0.13, 1.05)
		rastro.direction = Vector3(0, 0.4, 1)
		rastro.spread = 8.0
		rastro.gravity = Vector3(0, 22.0, 0)
		rastro.emitting = true
		p.add_child(rastro)


# em pé e solto na prancha, joelhos amortecendo e braços ondulando
func _pose_prancha(j: Dictionary, sk: Skeleton3D) -> void:
	var onda: float = sin(_t * 3.1)
	var curva: float = hud.direcao.x
	sk.reset_bone_poses()
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.08 + onda * 0.05))
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.BACK, curva * 0.2 + sin(_t * 1.7) * 0.07))
	B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, sin(_t * 2.2) * 0.18))
	_perna(j, "L", Vector3(0.42, -0.85, 0.3 + onda * 0.07), Vector3(0.12, -1.0, -0.3), 1.0)
	_perna(j, "R", Vector3(-0.42, -0.85, 0.24 - onda * 0.07), Vector3(-0.12, -1.0, -0.34), 1.0)
	for par in [["L", 1.0], ["R", -1.0]]:
		var x: float = par[1]
		var voa: float = sin(_t * 3.6 + x * 1.3)
		B._apontar(sk, j["DEF-upper_arm." + par[0]], Vector3(0.9 * x, -0.25 + voa * 0.25 - curva * x * 0.35, 0.1 + 0.25 * x))
		B._apontar(sk, j["DEF-forearm." + par[0]], Vector3(0.8 * x, 0.05 + voa * 0.45, 0.35 + 0.2 * x))
	B._girar(sk, j["DEF-neck"], Quaternion(Vector3.UP, -0.55))
	var r: Node3D = j.r
	r.position.y += 0.06 - minf(_altura_osso(eu, sk, "DEF-foot.L"), _altura_osso(eu, sk, "DEF-foot.R"))


# apoia a mão no parapeito e passa as pernas de lado
func _pose_janela(s: float, j: Dictionary, sk: Skeleton3D) -> void:
	var f: float = sin(s * PI)
	var mao: Node3D = j.suporte
	mao.visible = false
	eu.no.rotation = Vector3(0, eu.giro, f * 0.55)
	sk.reset_bone_poses()
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.18 * f))
	_perna(j, "L", Vector3(0.1 - 0.7 * f, -1.0 + 0.8 * f, 0.7 * f), Vector3(-0.3 * f, -1.0 + 0.5 * f, -0.2 * f), 1.0)
	_perna(j, "R", Vector3(-0.1 - 0.8 * f, -1.0 + 0.7 * f, 0.35 * f), Vector3(-0.3 * f, -1.0 + 0.4 * f, -0.5 * f), 1.0)
	B._apontar(sk, j["DEF-upper_arm.L"], Vector3(0.5, -0.85, 0.3))
	B._apontar(sk, j["DEF-forearm.L"], Vector3(0.2, -1.0, 0.15))
	B._apontar(sk, j["DEF-upper_arm.R"], Vector3(-0.8, -0.2 + 0.6 * f, 0.2))
	B._apontar(sk, j["DEF-forearm.R"], Vector3(-0.6, 0.3, 0.6))


# escudo de gelo liso e arredondado, sem riscos
func _gelo_curvo(no: MeshInstance3D) -> void:
	no.set_meta("quadrada", true)
	var g := Node3D.new()
	var alturas := [1.05, 1.34, 1.54, 1.66, 1.7, 1.66, 1.54, 1.34, 1.05]
	for i in 9:
		var x: float = (i - 4) * 0.31
		var z: float = x * x * 0.18 - 0.14
		var h: float = alturas[i]
		var giro: float = -atan(0.36 * x)
		M.cubo(g, Vector3(0.35, h, 0.24), Vector3(x, h / 2.0, z), Color("a9e2fa")).rotation.y = giro
		M.bola(g, 0.19, Vector3(x, h, z), Color("d4f2fd")).scale = Vector3(1.0, 0.75, 0.68)
		M.cubo(g, Vector3(0.36, 0.09, 0.31), Vector3(x, h * 0.55, z), Color("7fcdf2")).rotation.y = giro
		M.bola(g, 0.24, Vector3(x, 0.06, z), Color("e8f9ff")).scale = Vector3(1.0, 0.6, 1.1)
	var pronta := M.fundir(g, "gelo_liso")
	no.mesh = pronta.mesh
	pronta.free()
