# Modelos 3D low-poly montados por código
extends RefCounted

static var _mats := {}

static func mat(cor: Color, brilha := false) -> StandardMaterial3D:
	var chave := str(cor) + str(brilha)
	if not _mats.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.9
		if brilha:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = 2.0
		_mats[chave] = m
	return _mats[chave]

static func peca(pai: Node3D, malha: Mesh, cor: Color, pos: Vector3, rot := Vector3.ZERO, brilha := false) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	p.material_override = mat(cor, brilha)
	p.position = pos
	p.rotation_degrees = rot
	pai.add_child(p)
	return p

static func caixa(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m

static func bola(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 10
	m.rings = 6
	return m

static func cone(baixo: float, cima: float, alt: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = baixo
	m.top_radius = cima
	m.height = alt
	m.radial_segments = 8
	m.rings = 1
	return m

# braço ou perna: gira a partir do ombro/quadril
static func membro(pai: Node3D, pos: Vector3, tam: Vector3, cor: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	peca(n, caixa(tam.x, tam.y, tam.z), cor, Vector3(0, -tam.y / 2, 0))
	return n

static func pessoa() -> Node3D:
	var n := Node3D.new()
	var pele := Color("d9a273")
	var roupa := Color("c8452f")
	peca(n, caixa(0.7, 0.8, 0.42), roupa, Vector3(0, 1.15, 0))
	peca(n, caixa(0.72, 0.12, 0.44), Color("4a2f1b"), Vector3(0, 0.78, 0))
	peca(n, caixa(0.5, 0.48, 0.46), pele, Vector3(0, 1.82, 0))
	peca(n, caixa(0.54, 0.18, 0.5), Color("2b1a10"), Vector3(0, 2.1, 0))
	peca(n, caixa(0.08, 0.08, 0.03), Color("111111"), Vector3(-0.12, 1.85, 0.24))
	peca(n, caixa(0.08, 0.08, 0.03), Color("111111"), Vector3(0.12, 1.85, 0.24))
	peca(n, caixa(0.5, 0.6, 0.22), Color("5d6b32"), Vector3(0, 1.18, -0.32))
	n.set_meta("pernas", [membro(n, Vector3(-0.19, 0.75, 0), Vector3(0.26, 0.75, 0.3), Color("31415e")),
		membro(n, Vector3(0.19, 0.75, 0), Vector3(0.26, 0.75, 0.3), Color("31415e"))])
	var be := membro(n, Vector3(-0.47, 1.5, 0), Vector3(0.22, 0.72, 0.26), pele)
	var bd := membro(n, Vector3(0.47, 1.5, 0), Vector3(0.22, 0.72, 0.26), pele)
	# machado na mão direita
	peca(bd, caixa(0.08, 0.08, 0.9), Color("6b4a2a"), Vector3(0, -0.68, 0.35))
	peca(bd, caixa(0.1, 0.38, 0.26), Color("b9c0c7"), Vector3(0, -0.56, 0.76))
	n.set_meta("bracos", [be, bd])
	return n

static func lobo() -> Node3D:
	var n := Node3D.new()
	var pelo := Color("6e6f76")
	peca(n, caixa(0.55, 0.55, 1.2), pelo, Vector3(0, 0.72, 0))
	peca(n, caixa(0.48, 0.45, 0.46), pelo.lightened(0.1), Vector3(0, 1.02, 0.72))
	peca(n, caixa(0.26, 0.2, 0.34), pelo.darkened(0.2), Vector3(0, 0.93, 1.08))
	for x in [-0.16, 0.16]:
		peca(n, cone(0.11, 0.0, 0.26), pelo.darkened(0.3), Vector3(x, 1.36, 0.66))
		peca(n, bola(0.055), Color("ff3020"), Vector3(x * 0.8, 1.1, 0.96), Vector3.ZERO, true)
	peca(n, caixa(0.16, 0.16, 0.6), pelo.darkened(0.15), Vector3(0, 0.92, -0.82), Vector3(30, 0, 0))
	var pernas := []
	for p in [Vector3(-0.2, 0.55, 0.42), Vector3(0.2, 0.55, -0.42), Vector3(0.2, 0.55, 0.42), Vector3(-0.2, 0.55, -0.42)]:
		pernas.append(membro(n, p, Vector3(0.18, 0.55, 0.2), pelo.darkened(0.25)))
	n.set_meta("pernas", pernas)
	return n

static func aranha() -> Node3D:
	var n := Node3D.new()
	var cor := Color("2a1f33")
	peca(n, bola(0.5), cor, Vector3(0, 0.62, -0.3))
	peca(n, bola(0.3), cor.lightened(0.08), Vector3(0, 0.56, 0.3))
	peca(n, bola(0.16), Color("b0172f"), Vector3(0, 1.02, -0.36))
	for x in [-0.12, 0.12]:
		peca(n, bola(0.07), Color("9dff3a"), Vector3(x, 0.66, 0.56), Vector3.ZERO, true)
	var pernas := []
	for lado in [-1, 1]:
		for i in 4:
			var raiz := Node3D.new()
			raiz.position = Vector3(0.22 * lado, 0.6, 0.35 - i * 0.22)
			n.add_child(raiz)
			peca(raiz, caixa(0.6, 0.09, 0.09), cor, Vector3(0.27 * lado, 0.12, 0), Vector3(0, 0, 25 * lado))
			peca(raiz, caixa(0.09, 0.75, 0.09), cor, Vector3(0.62 * lado, -0.12, 0), Vector3(0, 0, 18 * lado))
			pernas.append(raiz)
	n.set_meta("patas", pernas)
	return n

static func zumbi() -> Node3D:
	var n := Node3D.new()
	var pele := Color("7da05a")
	peca(n, caixa(0.72, 0.85, 0.42), Color("4b4356"), Vector3(0, 1.15, 0))
	peca(n, caixa(0.52, 0.5, 0.48), pele, Vector3(0.04, 1.84, 0.06), Vector3(8, 0, 9))
	for x in [-0.1, 0.16]:
		peca(n, bola(0.06), Color("ffe14a"), Vector3(x, 1.88, 0.31), Vector3.ZERO, true)
	n.set_meta("pernas", [membro(n, Vector3(-0.2, 0.75, 0), Vector3(0.27, 0.75, 0.3), Color("2d2a33")),
		membro(n, Vector3(0.2, 0.75, 0), Vector3(0.27, 0.75, 0.3), Color("2d2a33"))])
	for x in [-0.48, 0.48]:
		var b := membro(n, Vector3(x, 1.5, 0), Vector3(0.22, 0.8, 0.24), pele)
		b.rotation_degrees.x = -85
	return n

static func pinheiro() -> Node3D:
	var n := Node3D.new()
	peca(n, cone(0.28, 0.2, 1.2), Color("5a3b22"), Vector3(0, 0.6, 0))
	var verde := Color("2f6b3a").lightened(randf() * 0.15)
	for i in 3:
		peca(n, cone(1.35 - i * 0.32, 0.0, 1.4), verde.lightened(i * 0.06), Vector3(0, 1.6 + i * 0.75, 0))
	return n

static func arbusto() -> Node3D:
	var n := Node3D.new()
	for p in [Vector3(0, 0.45, 0), Vector3(0.4, 0.3, 0.15), Vector3(-0.38, 0.3, -0.1)]:
		peca(n, bola(0.45), Color("3f8a45"), p)
	var frutas := Node3D.new()
	n.add_child(frutas)
	for p in [Vector3(0.1, 0.9, 0.15), Vector3(-0.35, 0.62, 0.22), Vector3(0.55, 0.6, 0.3), Vector3(-0.05, 0.55, 0.45), Vector3(0.2, 0.8, -0.3)]:
		peca(frutas, bola(0.11), Color("e8263f"), p)
	n.set_meta("frutas", frutas)
	return n

static func pedra() -> Node3D:
	var n := Node3D.new()
	var p := peca(n, bola(0.6), Color("7b7f86"), Vector3(0, 0.25, 0), Vector3(randf() * 20, randf() * 360, 0))
	p.scale = Vector3(1.0 + randf(), 0.6 + randf() * 0.5, 1.0 + randf() * 0.5)
	return n

static func fogueira() -> Node3D:
	var n := Node3D.new()
	for i in 4:
		peca(n, cone(0.11, 0.11, 1.1), Color("4a2f1b"), Vector3(0, 0.14, 0), Vector3(90, i * 45, 0))
	for i in 8:
		var a := i * TAU / 8
		peca(n, bola(0.16), Color("66696e"), Vector3(cos(a) * 0.72, 0.1, sin(a) * 0.72))
	var chama := Node3D.new()
	n.add_child(chama)
	peca(chama, cone(0.34, 0.0, 0.9), Color("ff7a18"), Vector3(0, 0.62, 0), Vector3.ZERO, true)
	peca(chama, cone(0.2, 0.0, 0.62), Color("ffd23a"), Vector3(0.04, 0.55, 0.14), Vector3.ZERO, true)
	var luz := OmniLight3D.new()
	luz.position.y = 1.3
	luz.light_color = Color("ff9a3c")
	luz.light_energy = 3.0
	luz.omni_range = 11.0
	n.add_child(luz)
	n.set_meta("chama", chama)
	return n
