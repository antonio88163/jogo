# Personagens, armas, itens, avião e paraquedas
extends RefCounted

static var _mats := {}

static func mat(cor: Color, brilha := false) -> StandardMaterial3D:
	var k := str(cor) + str(brilha)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.75
		if cor.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if brilha:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = 1.6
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
	m.radial_segments = 12
	m.rings = 6
	return _no(pai, m, pos, cor)

static func capsula(pai: Node3D, r: float, alt: float, pos: Vector3, cor: Color) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = alt
	m.radial_segments = 10
	m.rings = 3
	return _no(pai, m, pos, cor)

static func junta(pai: Node3D, nome: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nome
	n.position = pos
	pai.add_child(n)
	return n

# personagem olhando para -Z
static func pessoa(roupa: Color, calca: Color, pele: Color) -> Node3D:
	var p := Node3D.new()
	var corpo := junta(p, "corpo", Vector3.ZERO)
	capsula(corpo, 0.27, 0.78, Vector3(0, 1.17, 0), roupa)
	cubo(corpo, Vector3(0.46, 0.14, 0.32), Vector3(0, 0.83, 0), Color("2b241c"))
	bola(corpo, 0.21, Vector3(0, 1.73, 0), pele)
	bola(corpo, 0.22, Vector3(0, 1.8, 0.03), Color("231a14"))
	cubo(corpo, Vector3(0.3, 0.08, 0.06), Vector3(0, 1.73, -0.19), Color("16181c"))
	var colete := junta(corpo, "colete", Vector3.ZERO)
	cubo(colete, Vector3(0.52, 0.46, 0.42), Vector3(0, 1.22, 0), Color("39452f"))
	colete.visible = false
	cubo(corpo, Vector3(0.36, 0.42, 0.18), Vector3(0, 1.24, 0.3), calca.darkened(0.2))
	for lado in [-1, 1]:
		var perna := junta(p, "perna%d" % (lado + 1), Vector3(0.14 * lado, 0.82, 0))
		capsula(perna, 0.12, 0.8, Vector3(0, -0.4, 0), calca)
		cubo(perna, Vector3(0.2, 0.14, 0.34), Vector3(0, -0.77, -0.05), Color("1b1b1f"))
		var braco := junta(corpo, "braco%d" % (lado + 1), Vector3(0.35 * lado, 1.44, 0))
		capsula(braco, 0.09, 0.62, Vector3(0, -0.28, 0), roupa)
		bola(braco, 0.09, Vector3(0, -0.6, 0), pele)
	junta(corpo, "mao", Vector3(0.2, 1.18, -0.42))
	return p

static func arma(tipo: String) -> Node3D:
	var a := Node3D.new()
	var preto := Color("22252b")
	var madeira := Color("8a5a32")
	match tipo:
		"pistola":
			cubo(a, Vector3(0.08, 0.1, 0.28), Vector3(0, 0, -0.05), preto)
			cubo(a, Vector3(0.07, 0.16, 0.08), Vector3(0, -0.1, 0.05), preto)
		"smg":
			cubo(a, Vector3(0.1, 0.13, 0.46), Vector3(0, 0, -0.08), Color("3a414d"))
			cubo(a, Vector3(0.06, 0.24, 0.08), Vector3(0, -0.16, -0.12), preto)
			cubo(a, Vector3(0.05, 0.05, 0.2), Vector3(0, 0.02, -0.4), preto)
		"rifle":
			cubo(a, Vector3(0.09, 0.13, 0.6), Vector3(0, 0, -0.1), preto)
			cubo(a, Vector3(0.06, 0.22, 0.1), Vector3(0, -0.15, -0.14), madeira)
			cubo(a, Vector3(0.08, 0.14, 0.24), Vector3(0, -0.03, 0.3), madeira)
			cubo(a, Vector3(0.04, 0.04, 0.34), Vector3(0, 0.02, -0.56), preto)
		"escopeta":
			cubo(a, Vector3(0.11, 0.09, 0.8), Vector3(0, 0.02, -0.25), preto)
			cubo(a, Vector3(0.1, 0.09, 0.28), Vector3(0, -0.07, -0.3), madeira)
			cubo(a, Vector3(0.08, 0.15, 0.28), Vector3(0, -0.03, 0.26), madeira)
		"sniper":
			cubo(a, Vector3(0.08, 0.12, 0.75), Vector3(0, 0, -0.15), Color("4a5236"))
			cubo(a, Vector3(0.04, 0.04, 0.55), Vector3(0, 0.01, -0.8), preto)
			cubo(a, Vector3(0.08, 0.08, 0.28), Vector3(0, 0.12, -0.12), preto)
			cubo(a, Vector3(0.08, 0.15, 0.26), Vector3(0, -0.03, 0.3), Color("4a5236"))
	return a

static func item(tipo: String) -> Node3D:
	var n := Node3D.new()
	var cor := Color("ffffff")
	if tipo == "kit":
		cubo(n, Vector3(0.5, 0.3, 0.4), Vector3(0, 0.3, 0), Color("f2f2f2"))
		cubo(n, Vector3(0.3, 0.04, 0.09), Vector3(0, 0.47, 0), Color("d93030"))
		cubo(n, Vector3(0.09, 0.04, 0.3), Vector3(0, 0.47, 0), Color("d93030"))
		cor = Color("ff6060")
	elif tipo == "colete":
		cubo(n, Vector3(0.55, 0.55, 0.25), Vector3(0, 0.45, 0), Color("4c6a3a"))
		cor = Color("60c0ff")
	elif tipo == "municao":
		cubo(n, Vector3(0.4, 0.25, 0.3), Vector3(0, 0.25, 0), Color("b8902c"))
		cor = Color("ffd040")
	else:
		var a := arma(tipo)
		a.position.y = 0.45
		a.scale = Vector3(1.5, 1.5, 1.5)
		a.rotation_degrees = Vector3(0, 90, 0)
		n.add_child(a)
		cor = Color("ffa030")
	cubo(n, Vector3(0.7, 0.04, 0.7), Vector3(0, 0.04, 0), cor, true)
	return n

static func aviao() -> Node3D:
	var a := Node3D.new()
	var c := Color("8a93a3")
	var corpo := capsula(a, 1.6, 13.0, Vector3.ZERO, c)
	corpo.rotation_degrees.x = 90
	cubo(a, Vector3(17, 0.3, 2.6), Vector3(0, 0.4, -0.5), c.darkened(0.15))
	cubo(a, Vector3(6, 0.25, 1.5), Vector3(0, 0.6, 5.4), c.darkened(0.15))
	cubo(a, Vector3(0.25, 3.0, 1.6), Vector3(0, 2.0, 5.4), Color("e0782a"))
	return a

static func paraquedas() -> Node3D:
	var p := Node3D.new()
	for i in 5:
		var x := (i - 2) * 0.8
		cubo(p, Vector3(0.8, 0.1, 1.8), Vector3(x, 4.3 - x * x * 0.14, 0), Color("e8702a") if i % 2 == 0 else Color("f4f4f4"))
	for x in [-1.6, 1.6]:
		var fio := cubo(p, Vector3(0.03, 2.8, 0.03), Vector3(x * 0.55, 2.7, 0), Color("cccccc"))
		fio.rotation.z = -x * 0.3
	return p
