# Personagem com juntas e animações, armas, itens, avião, paraquedas e barreira
extends RefCounted

static var _mats := {}

static func mat(cor: Color, brilha := false) -> StandardMaterial3D:
	var k := str(cor) + str(brilha)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.7
		m.rim_enabled = not brilha
		m.rim = 0.25
		if cor.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if brilha:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = 1.4
		_mats[k] = m
	return _mats[k]

static func _no(pai: Node3D, malha: Mesh, pos: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	p.material_override = mat(cor, brilha)
	p.position = pos
	pai.add_child(p)
	return p

static func cubo(pai: Node3D, tam: Vector3, pos: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = tam
	return _no(pai, m, pos, cor, brilha)

static func bola(pai: Node3D, r: float, pos: Vector3, cor: Color) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 14
	m.rings = 8
	return _no(pai, m, pos, cor)

static func tubo(pai: Node3D, r1: float, r2: float, alt: float, pos: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r1
	m.bottom_radius = r2
	m.height = alt
	m.radial_segments = 10
	m.rings = 1
	return _no(pai, m, pos, cor, brilha)

static func junta(pai: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	return n


# v: {roupa, calca, pele, detalhe, cabelo, topo}; olha para -Z
static func pessoa(v: Dictionary) -> Node3D:
	var roupa := Color(v.roupa)
	var calca := Color(v.calca)
	var pele := Color(v.pele)
	var det := Color(v.detalhe)
	var p := Node3D.new()
	var j := {}
	j.q = junta(p, Vector3(0, 0.94, 0))
	tubo(j.q, 0.2, 0.18, 0.18, Vector3.ZERO, calca)
	tubo(j.q, 0.212, 0.212, 0.07, Vector3(0, 0.09, 0), Color("231d18"))
	j.t = junta(j.q, Vector3(0, 0.08, 0))
	tubo(j.t, 0.27, 0.2, 0.5, Vector3(0, 0.27, 0), roupa)
	bola(j.t, 0.265, Vector3(0, 0.45, 0), roupa).scale = Vector3(1.05, 0.55, 0.75)
	cubo(j.t, Vector3(0.05, 0.42, 0.02), Vector3(0, 0.3, -0.245), det)
	tubo(j.t, 0.08, 0.09, 0.1, Vector3(0, 0.6, 0), pele)
	j.c = junta(j.t, Vector3(0, 0.66, 0))
	bola(j.c, 0.17, Vector3(0, 0.12, 0), pele).scale = Vector3(0.95, 1.1, 1.0)
	for s in [-1, 1]:
		cubo(j.c, Vector3(0.04, 0.025, 0.02), Vector3(0.06 * s, 0.15, -0.165), Color("1a1410"))
	bola(j.c, 0.182, Vector3(0, 0.17, 0.025), Color(v.cabelo)).scale = Vector3(1.0, 0.95, 1.0)
	match int(v.topo):
		1:  # boné
			tubo(j.c, 0.15, 0.185, 0.1, Vector3(0, 0.3, 0.01), det)
			cubo(j.c, Vector3(0.22, 0.02, 0.16), Vector3(0, 0.26, -0.2), det)
		2:  # máscara
			cubo(j.c, Vector3(0.26, 0.11, 0.08), Vector3(0, 0.05, -0.13), det)
		3:  # óculos
			cubo(j.c, Vector3(0.3, 0.07, 0.04), Vector3(0, 0.15, -0.17), Color("11161d"))
		4:  # moicano
			cubo(j.c, Vector3(0.05, 0.12, 0.3), Vector3(0, 0.34, 0.02), det)
	j.colete = junta(j.t, Vector3.ZERO)
	cubo(j.colete, Vector3(0.48, 0.38, 0.4), Vector3(0, 0.3, 0), Color("3b4732"))
	for x in [-0.13, 0.0, 0.13]:
		cubo(j.colete, Vector3(0.1, 0.13, 0.05), Vector3(x, 0.2, -0.22), Color("2b3425"))
	j.capacete = junta(j.c, Vector3.ZERO)
	bola(j.capacete, 0.21, Vector3(0, 0.22, 0.015), Color("4a5538")).scale = Vector3(1.05, 0.8, 1.1)
	j.mochila = junta(j.t, Vector3(0, 0.3, 0.3))
	cubo(j.mochila, Vector3(0.34, 0.4, 0.18), Vector3.ZERO, Color("5d5137"))
	cubo(j.mochila, Vector3(0.24, 0.18, 0.06), Vector3(0, -0.08, 0.11), Color("47402c"))
	for i in 2:
		var s: int = [-1, 1][i]
		var coxa := junta(j.q, Vector3(0.11 * s, -0.04, 0))
		tubo(coxa, 0.11, 0.085, 0.42, Vector3(0, -0.21, 0), calca)
		var joelho := junta(coxa, Vector3(0, -0.43, 0))
		bola(joelho, 0.085, Vector3.ZERO, calca)
		tubo(joelho, 0.085, 0.07, 0.4, Vector3(0, -0.21, 0), calca)
		cubo(joelho, Vector3(0.16, 0.13, 0.28), Vector3(0, -0.43, -0.05), Color("1c1b1f"))
		cubo(joelho, Vector3(0.17, 0.035, 0.3), Vector3(0, -0.49, -0.05), Color("39332c"))
		j["p%d" % i] = coxa
		j["j%d" % i] = joelho
		var ombro := junta(j.t, Vector3(0.31 * s, 0.47, 0))
		bola(ombro, 0.1, Vector3.ZERO, roupa)
		tubo(ombro, 0.082, 0.065, 0.29, Vector3(0, -0.15, 0), roupa)
		var cot := junta(ombro, Vector3(0, -0.3, 0))
		bola(cot, 0.064, Vector3.ZERO, pele)
		tubo(cot, 0.062, 0.048, 0.26, Vector3(0, -0.13, 0), pele)
		bola(cot, 0.065, Vector3(0, -0.3, 0), Color("2a2a30"))
		j["b%d" % i] = ombro
		j["e%d" % i] = cot
	j.mao = junta(j.t, Vector3(0.16, 0.3, -0.4))
	j.costas0 = junta(j.t, Vector3(-0.08, 0.3, 0.42))
	j.costas0.rotation = Vector3(PI / 2, 0, 0.7)
	j.costas1 = junta(j.t, Vector3(0.1, 0.3, 0.45))
	j.costas1.rotation = Vector3(PI / 2, 0, -0.7)
	j.coldre = junta(j.q, Vector3(0.23, -0.16, 0))
	j.coldre.rotation.x = -PI / 2
	j.colete.visible = false
	j.capacete.visible = false
	j.mochila.visible = false
	p.set_meta("j", j)
	p.set_meta("fase", 0.0)
	return p


static func parte(p: Node3D, nome: String) -> Node3D:
	return p.get_meta("j")[nome]


# e: {anda: Vector2 (lado, frente) em m/s, pose, arma: ""|"curta"|"longa", soco, recarga, cura, tempo}
static func posar(p: Node3D, e: Dictionary, delta: float) -> void:
	var j: Dictionary = p.get_meta("j")
	var anda: Vector2 = e.get("anda", Vector2.ZERO)
	var vel := anda.length()
	var pose: String = e.get("pose", "pe")
	var arma: String = e.get("arma", "")
	var fase: float = p.get_meta("fase")
	fase += delta * (clampf(vel * 1.9, 0.0, 12.5))
	p.set_meta("fase", fase)
	var t: float = e.get("tempo", 0.0)
	var s := sin(fase)
	var f := clampf(vel / 6.0, 0.0, 1.0)
	var correndo := vel > 4.6
	var a := {}  # alvos de rotação
	var qy := 0.94 + absf(cos(fase)) * 0.06 * f
	var qx := 0.0
	var giro_q := 0.0
	if vel > 0.3:  # quadril vira para onde anda, o tronco continua mirando
		var ang := atan2(anda.x, anda.y)
		var re := 1.0
		if absf(ang) > 1.9:
			ang = wrapf(ang + PI, -PI, PI)
			re = -1.0
		giro_q = -clampf(ang, -1.2, 1.2)
		s *= re
	a.t = Vector3(-0.1 - 0.2 * f if correndo else -0.05 * f, -giro_q * 0.85 + s * 0.08 * f, 0)
	a.c = Vector3(0.1 * f, -giro_q * 0.15, 0)
	for i in 2:
		var lado := 1.0 if i == 0 else -1.0
		var sw := s * lado
		a["p%d" % i] = Vector3(sw * (0.55 + 0.45 * f) * minf(1.0, vel / 1.5), 0, 0.03 * -lado)
		a["j%d" % i] = Vector3(-(maxf(0.0, cos(fase) * lado) * 1.5 * f + 0.08), 0, 0)
		a["b%d" % i] = Vector3(-sw * 0.9 * f, 0, -0.1 * lado)
		a["e%d" % i] = Vector3(0.35 + (0.9 if correndo else 0.0), 0, 0)
	if vel < 0.3:
		a.t.x = sin(t * 2.0) * 0.02
	var mao_pos := Vector3(0.14, 0.32, -0.42)
	var mao_rot := Vector3.ZERO
	match arma:
		"longa":
			a.b0 = Vector3(0.75, 0.0, 0.75)    # mão esquerda na frente da arma
			a.e0 = Vector3(0.95, 0, 0)
			a.b1 = Vector3(0.35, 0.0, -0.05)
			a.e1 = Vector3(1.55, 0, 0)
		"curta":
			a.b0 = Vector3(1.25, 0.0, 0.55)
			a.e0 = Vector3(0.4, 0, 0)
			a.b1 = Vector3(1.35, 0.0, -0.3)
			a.e1 = Vector3(0.2, 0, 0)
			mao_pos = Vector3(0.1, 0.45, -0.55)
	var soco: float = e.get("soco", 0.0)
	if soco > 0.0:
		var k := sin(clampf(soco / 0.35, 0.0, 1.0) * PI)
		var i := 1 if e.get("soco_lado", 1) > 0 else 0
		a["b%d" % i] = Vector3(0.6 + k * 0.95, 0, 0)
		a["e%d" % i] = Vector3(2.0 - k * 1.9, 0, 0)
		a.t = Vector3(-0.15 * k, (0.45 if i == 1 else -0.45) * k, 0)
	if e.get("recarga", false):
		a.b0 = Vector3(0.5, 0, 0.5 + sin(t * 9.0) * 0.25)
		a.e0 = Vector3(1.5 + sin(t * 9.0) * 0.4, 0, 0)
		mao_rot = Vector3(0.35, 0, 0.5)
	if e.get("cura", false):
		a.b0 = Vector3(0.7, 0, 0.6)
		a.b1 = Vector3(0.7 + sin(t * 8.0) * 0.15, 0, -0.6)
		a.e0 = Vector3(1.4, 0, 0)
		a.e1 = Vector3(1.4, 0, 0)
		a.c = Vector3(-0.35, 0, 0)
	match pose:
		"agachado":
			qy = 0.58 + absf(cos(fase)) * 0.03 * f
			a.p0 = Vector3(1.35 + s * 0.4 * f, 0, 0.08)
			a.p1 = Vector3(0.35 - s * 0.4 * f, 0, -0.08)
			a.j0 = Vector3(-1.6, 0, 0)
			a.j1 = Vector3(-1.75, 0, 0)
			a.t.x = -0.22
		"deitado":
			qy = 0.24
			qx = -PI / 2
			giro_q = 0.0
			a.t = Vector3(0.12, 0, 0)
			a.c = Vector3(1.1, 0, 0)
			for i in 2:
				var lado := 1.0 if i == 0 else -1.0
				a["p%d" % i] = Vector3(s * lado * 0.3 * f, 0, -0.18 * lado)
				a["j%d" % i] = Vector3(-0.25 - maxf(0.0, s * lado) * 0.8 * f, 0, 0)
				a["b%d" % i] = Vector3(2.5 + s * lado * 0.35 * f, 0, 0.35 * lado)
				a["e%d" % i] = Vector3(0.5, 0, 0)
			mao_pos = Vector3(0.1, 0.95, -0.12)
			mao_rot = Vector3(PI / 2, 0, 0)
		"ar":
			a.p0 = Vector3(0.9, 0, 0)
			a.j0 = Vector3(-1.4, 0, 0)
			a.p1 = Vector3(0.2, 0, 0)
			a.j1 = Vector3(-0.9, 0, 0)
		"queda":
			qx = -1.25
			a.c = Vector3(0.9, 0, 0)
			for i in 2:
				var lado := 1.0 if i == 0 else -1.0
				a["b%d" % i] = Vector3(0.6, 0, -1.45 * lado)
				a["e%d" % i] = Vector3(0.5 + sin(t * 11.0 + i) * 0.12, 0, 0)
				a["p%d" % i] = Vector3(-0.15, 0, -0.28 * lado)
				a["j%d" % i] = Vector3(-0.7 + sin(t * 9.0 + i * 2) * 0.12, 0, 0)
		"paraquedas":
			for i in 2:
				var lado := 1.0 if i == 0 else -1.0
				a["b%d" % i] = Vector3(0.1, 0, -2.6 * lado)
				a["e%d" % i] = Vector3(0.5, 0, 0)
				a["p%d" % i] = Vector3(0.25 + sin(t * 2.0 + i) * 0.1, 0, 0)
				a["j%d" % i] = Vector3(-0.4, 0, 0)
		"morto":
			qy = 0.2
			qx = PI / 2
			giro_q = 0.0
			a.t = Vector3.ZERO
			a.c = Vector3(0, 0.5, 0)
			for i in 2:
				var lado := 1.0 if i == 0 else -1.0
				a["b%d" % i] = Vector3(0, 0, -1.2 * lado)
				a["e%d" % i] = Vector3(0.3, 0, 0)
				a["p%d" % i] = Vector3(0, 0, -0.2 * lado)
				a["j%d" % i] = Vector3(-0.2 * i, 0, 0)
	var k := 1.0 - exp(-delta * (9.0 if pose == "morto" else 16.0))
	for n in a:
		var no: Node3D = j[n]
		no.quaternion = no.quaternion.slerp(Quaternion.from_euler(a[n]), k)
	j.q.position.y = lerpf(j.q.position.y, qy, k)
	j.q.quaternion = j.q.quaternion.slerp(Quaternion.from_euler(Vector3(qx, giro_q, 0)), k)
	j.mao.position = j.mao.position.lerp(mao_pos, k)
	j.mao.quaternion = j.mao.quaternion.slerp(Quaternion.from_euler(mao_rot), k)


static func arma(tipo: String) -> Node3D:
	var a := Node3D.new()
	var preto := Color("20232a")
	var aco := Color("5b626d")
	var madeira := Color("85532d")
	match tipo:
		"pistola":
			cubo(a, Vector3(0.07, 0.09, 0.27), Vector3(0, 0.01, -0.05), aco)
			cubo(a, Vector3(0.065, 0.16, 0.08), Vector3(0, -0.09, 0.05), preto).rotation.x = 0.2
			cubo(a, Vector3(0.02, 0.03, 0.02), Vector3(0, 0.07, -0.17), preto)
		"smg":
			cubo(a, Vector3(0.09, 0.13, 0.4), Vector3(0, 0, -0.05), Color("39404b"))
			cubo(a, Vector3(0.05, 0.25, 0.08), Vector3(0, -0.17, -0.12), preto).rotation.x = -0.15
			cubo(a, Vector3(0.06, 0.15, 0.07), Vector3(0, -0.12, 0.1), preto)
			tubo(a, 0.03, 0.03, 0.22, Vector3(0, 0.02, -0.36), preto).rotation.x = PI / 2
			cubo(a, Vector3(0.05, 0.1, 0.2), Vector3(0, -0.02, 0.24), aco)
			cubo(a, Vector3(0.03, 0.06, 0.1), Vector3(0, 0.1, -0.05), Color("d9a02a"))
		"rifle":
			cubo(a, Vector3(0.09, 0.13, 0.45), Vector3(0, 0, -0.02), preto)
			cubo(a, Vector3(0.1, 0.1, 0.26), Vector3(0, -0.01, -0.36), madeira)
			cubo(a, Vector3(0.06, 0.24, 0.1), Vector3(0, -0.16, -0.1), aco).rotation.x = -0.3
			cubo(a, Vector3(0.06, 0.15, 0.07), Vector3(0, -0.12, 0.14), preto)
			cubo(a, Vector3(0.08, 0.14, 0.26), Vector3(0, -0.03, 0.33), madeira)
			tubo(a, 0.022, 0.022, 0.32, Vector3(0, 0.01, -0.62), preto).rotation.x = PI / 2
			cubo(a, Vector3(0.02, 0.08, 0.03), Vector3(0, 0.1, -0.5), preto)
			cubo(a, Vector3(0.05, 0.05, 0.14), Vector3(0, 0.09, 0.02), aco)
		"escopeta":
			tubo(a, 0.04, 0.04, 0.72, Vector3(0, 0.04, -0.3), preto).rotation.x = PI / 2
			tubo(a, 0.032, 0.032, 0.6, Vector3(0, -0.04, -0.25), aco).rotation.x = PI / 2
			cubo(a, Vector3(0.1, 0.09, 0.22), Vector3(0, -0.05, -0.32), madeira)
			cubo(a, Vector3(0.09, 0.13, 0.22), Vector3(0, 0, 0.05), preto)
			cubo(a, Vector3(0.08, 0.14, 0.28), Vector3(0, -0.04, 0.28), madeira).rotation.x = 0.15
		"sniper":
			cubo(a, Vector3(0.08, 0.12, 0.62), Vector3(0, 0, -0.05), Color("4a5236"))
			tubo(a, 0.022, 0.022, 0.6, Vector3(0, 0.01, -0.65), preto).rotation.x = PI / 2
			tubo(a, 0.045, 0.045, 0.3, Vector3(0, 0.13, -0.08), preto).rotation.x = PI / 2
			tubo(a, 0.06, 0.06, 0.06, Vector3(0, 0.13, -0.24), aco).rotation.x = PI / 2
			cubo(a, Vector3(0.06, 0.14, 0.08), Vector3(0, -0.11, 0.12), preto)
			cubo(a, Vector3(0.08, 0.16, 0.26), Vector3(0, -0.03, 0.36), Color("4a5236"))
	return a


static func item(tipo: String) -> Node3D:
	var n := Node3D.new()
	var giro := junta(n, Vector3(0, 0.45, 0))
	var cor := Color("ffffff")
	match tipo:
		"kit":
			cubo(giro, Vector3(0.42, 0.3, 0.26), Vector3.ZERO, Color("eceff2"))
			cubo(giro, Vector3(0.24, 0.07, 0.28), Vector3.ZERO, Color("d93030"))
			cubo(giro, Vector3(0.07, 0.22, 0.28), Vector3.ZERO, Color("d93030"))
			cor = Color("ff6060")
		"colete":
			cubo(giro, Vector3(0.44, 0.44, 0.2), Vector3.ZERO, Color("3b4732"))
			cor = Color("60c0ff")
		"capacete":
			bola(giro, 0.22, Vector3.ZERO, Color("4a5538")).scale.y = 0.75
			cor = Color("60c0ff")
		"mochila":
			cubo(giro, Vector3(0.36, 0.42, 0.24), Vector3.ZERO, Color("5d5137"))
			cor = Color("c9a060")
		"municao":
			cubo(giro, Vector3(0.36, 0.22, 0.24), Vector3(0, -0.08, 0), Color("8a6a22"))
			for i in 4:
				tubo(giro, 0.0, 0.035, 0.14, Vector3(-0.11 + i * 0.075, 0.11, 0), Color("e0b040"))
			cor = Color("ffd040")
		"gelo":
			for i in 3:
				tubo(giro, 0.02, 0.11, 0.34 + i % 2 * 0.14, Vector3((i - 1) * 0.15, 0, 0), Color(0.55, 0.85, 1.0, 0.85))
			cor = Color("80e0ff")
		_:
			var a := arma(tipo)
			a.scale = Vector3(1.4, 1.4, 1.4)
			a.rotation.y = PI / 2
			giro.add_child(a)
			cor = Color("ffa030")
	var disco := tubo(n, 0.42, 0.42, 0.02, Vector3(0, 0.03, 0), Color(cor, 0.35))
	disco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("giro", giro)
	return n


# barreira de cristal (cobertura que o jogador coloca); larga em X
static func barreira() -> Node3D:
	var b := Node3D.new()
	var gelo := Color(0.42, 0.74, 0.95, 0.9)
	var claro := Color(0.82, 0.95, 1.0, 0.95)
	var alturas := [1.45, 1.75, 1.6, 1.82, 1.5]
	for i in 5:
		var x := (i - 2) * 0.57
		var h: float = alturas[i]
		cubo(b, Vector3(0.55, h, 0.34), Vector3(x, h / 2.0, 0.06 if i % 2 == 0 else -0.06), gelo)
		var ponta := tubo(b, 0.0, 0.38, 0.32, Vector3(x, h + 0.16, 0.06 if i % 2 == 0 else -0.06), claro)
		ponta.scale.z = 0.55
		var veio := cubo(b, Vector3(0.05, h * 0.7, 0.4), Vector3(x + 0.1, h * 0.45, 0), claro)
		veio.rotation.z = 0.22 if i % 2 == 0 else -0.18
	cubo(b, Vector3(2.95, 0.22, 0.56), Vector3(0, 0.11, 0), claro)
	return b


static func aviao() -> Node3D:
	var a := Node3D.new()
	var c := Color("56606f")
	var det := Color("e8902a")
	var corpo := tubo(a, 1.7, 1.7, 11.0, Vector3.ZERO, c)
	corpo.rotation.x = PI / 2
	bola(a, 1.7, Vector3(0, 0, -5.5), c).scale.z = 1.6
	tubo(a, 1.7, 0.6, 4.0, Vector3(0, 0, 7.4), c).rotation.x = -PI / 2
	cubo(a, Vector3(2.0, 0.6, 0.4), Vector3(0, 0.8, -7.2), Color("9fd8ff"), true)
	cubo(a, Vector3(20, 0.3, 2.8), Vector3(0, 1.5, -0.5), c.darkened(0.2))
	for x in [-7.0, -3.8, 3.8, 7.0]:
		tubo(a, 0.55, 0.55, 2.0, Vector3(x, 1.0, -1.4), det).rotation.x = PI / 2
		cubo(a, Vector3(2.2, 0.08, 0.12), Vector3(x, 1.0, -2.5), Color("22252b"))
	cubo(a, Vector3(7, 0.25, 1.6), Vector3(0, 1.0, 8.4), c.darkened(0.2))
	cubo(a, Vector3(0.25, 3.2, 1.8), Vector3(0, 2.4, 8.4), det)
	return a


static func paraquedas() -> Node3D:
	var p := Node3D.new()
	for i in 7:
		var x := (i - 3) * 0.62
		var gomo := cubo(p, Vector3(0.66, 0.09, 1.9), Vector3(x, 4.5 - x * x * 0.16, 0), Color("e8702a") if i % 2 == 0 else Color("f4f4f4"))
		gomo.rotation.z = -x * 0.3
	for x in [-1.6, -0.6, 0.6, 1.6]:
		var fio := cubo(p, Vector3(0.02, 2.7, 0.02), Vector3(x * 0.55, 3.0, 0), Color("cccccc"))
		fio.rotation.z = -x * 0.3
	return p
