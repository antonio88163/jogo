# Personagem, bichos e ferramentas com formas arredondadas
extends RefCounted

static var _mats := {}

static func mat(cor: Color, brilha := false) -> StandardMaterial3D:
	var k := str(cor) + str(brilha)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.75
		m.rim_enabled = true
		m.rim = 0.25
		if cor.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if brilha:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = 2.0
		_mats[k] = m
	return _mats[k]

static func _no(pai: Node3D, malha: Mesh, pos: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = malha
	p.material_override = mat(cor, brilha)
	p.position = pos
	pai.add_child(p)
	return p

static func bola(pai: Node3D, r: float, pos: Vector3, cor: Color, escala := Vector3.ONE, brilha := false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 14
	m.rings = 8
	var p := _no(pai, m, pos, cor, brilha)
	p.scale = escala
	return p

static func capsula(pai: Node3D, r: float, alt: float, pos: Vector3, cor: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = alt
	m.radial_segments = 12
	m.rings = 4
	var p := _no(pai, m, pos, cor)
	p.rotation_degrees = rot
	return p

static func cone(pai: Node3D, baixo: float, cima: float, alt: float, pos: Vector3, cor: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = baixo
	m.top_radius = cima
	m.height = alt
	m.radial_segments = 10
	var p := _no(pai, m, pos, cor)
	p.rotation_degrees = rot
	return p

static func bloco(pai: Node3D, t: Vector3, pos: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = t
	return _no(pai, m, pos, cor, brilha)

static func _junta(pai: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	return n

static func pessoa() -> Node3D:
	var n := Node3D.new()
	var pele := Color("e2ab80")
	var cabelo := Color("3a2113")
	var camisa := Color("d5502e")
	var calca := Color("2f4578")
	var bota := Color("3b2717")
	capsula(n, 0.27, 0.74, Vector3(0, 1.08, 0), camisa)
	cone(n, 0.27, 0.27, 0.1, Vector3(0, 0.8, 0), bota)
	bola(n, 0.3, Vector3(0, 1.66, 0), pele)
	bola(n, 0.32, Vector3(0, 1.74, -0.04), cabelo, Vector3(1.02, 0.85, 1.02))
	bola(n, 0.13, Vector3(0.05, 1.9, 0.18), cabelo, Vector3(1.7, 0.6, 1))
	for x in [-0.11, 0.11]:
		bola(n, 0.06, Vector3(x, 1.68, 0.265), Color.WHITE)
		bola(n, 0.033, Vector3(x, 1.68, 0.318), Color("27407a"))
		bloco(n, Vector3(0.12, 0.03, 0.03), Vector3(x, 1.77, 0.29), cabelo)
		bola(n, 0.06, Vector3(x * 2.75, 1.64, 0), pele)
	bola(n, 0.04, Vector3(0, 1.6, 0.3), pele.darkened(0.08))
	bloco(n, Vector3(0.12, 0.025, 0.02), Vector3(0, 1.52, 0.28), Color("8c4a3c"))
	capsula(n, 0.19, 0.55, Vector3(0, 1.14, -0.3), Color("62713a"))
	bola(n, 0.12, Vector3(0, 0.98, -0.46), Color("7d8c4c"), Vector3(1.3, 1, 0.7))
	var pernas := []
	var joelhos := []
	for x in [-0.14, 0.14]:
		var q := _junta(n, Vector3(x, 0.8, 0))
		capsula(q, 0.12, 0.46, Vector3(0, -0.19, 0), calca)
		var j := _junta(q, Vector3(0, -0.39, 0))
		capsula(j, 0.105, 0.4, Vector3(0, -0.15, 0), calca)
		capsula(j, 0.11, 0.3, Vector3(0, -0.34, 0.05), bota, Vector3(90, 0, 0))
		pernas.append(q)
		joelhos.append(j)
	var bracos := []
	var cotovelos := []
	for x in [-0.35, 0.35]:
		var o := _junta(n, Vector3(x, 1.34, 0))
		bola(o, 0.13, Vector3.ZERO, camisa)
		capsula(o, 0.09, 0.36, Vector3(0, -0.15, 0), camisa)
		var c := _junta(o, Vector3(0, -0.32, 0))
		capsula(c, 0.08, 0.34, Vector3(0, -0.13, 0), pele)
		bola(c, 0.095, Vector3(0, -0.3, 0), pele)
		bracos.append(o)
		cotovelos.append(c)
	var mao := _junta(cotovelos[1], Vector3(0, -0.3, 0.02))
	n.set_meta("pernas", pernas)
	n.set_meta("joelhos", joelhos)
	n.set_meta("bracos", bracos)
	n.set_meta("cotovelos", cotovelos)
	n.set_meta("mao", mao)
	return n

const METAL := {"madeira": Color("b9895a"), "pedra": Color("8d949e"), "ferro": Color("e6eef7"), "cristal": Color("5fe8e4")}

# o que vai na mão: ferramenta ou o próprio item
static func na_mao(item: String) -> Node3D:
	var n := Node3D.new()
	var p := item.split("_")
	var cabo := Color("6f4a28")
	if p.size() == 2 and METAL.has(p[1]):
		var cor: Color = METAL[p[1]]
		var brilha: bool = p[1] == "cristal"
		match p[0]:
			"espada":
				cone(n, 0.035, 0.035, 0.24, Vector3(0, 0, 0.02), cabo, Vector3(90, 0, 0))
				bola(n, 0.055, Vector3(0, 0, -0.12), Color("e0b030"))
				bloco(n, Vector3(0.08, 0.32, 0.06), Vector3(0, 0, 0.17), Color("e0b030"))
				bloco(n, Vector3(0.035, 0.13, 0.68), Vector3(0, 0, 0.54), cor, brilha)
				cone(n, 0.065, 0.0, 0.2, Vector3(0, 0, 0.98), cor, Vector3(90, 0, 0)).scale = Vector3(0.3, 1, 1)
			"picareta":
				cone(n, 0.035, 0.035, 0.8, Vector3(0, 0, 0.26), cabo, Vector3(90, 0, 0))
				for s in [1, -1]:
					bloco(n, Vector3(0.09, 0.26, 0.11), Vector3(0, 0.12 * s, 0.63), cor, brilha)
					cone(n, 0.055, 0.0, 0.24, Vector3(0, 0.34 * s, 0.57), cor, Vector3(-20 * s + (180 if s < 0 else 0), 0, 0))
			"machado":
				cone(n, 0.035, 0.035, 0.8, Vector3(0, 0, 0.26), cabo, Vector3(90, 0, 0))
				bloco(n, Vector3(0.09, 0.22, 0.2), Vector3(0, 0.13, 0.6), cor, brilha)
				bloco(n, Vector3(0.05, 0.14, 0.34), Vector3(0, 0.3, 0.6), cor, brilha)
	elif item == "tocha":
		cone(n, 0.035, 0.035, 0.45, Vector3(0, 0, 0.14), cabo, Vector3(90, 0, 0))
		bola(n, 0.09, Vector3(0, 0, 0.42), Color("ffb020"), Vector3.ONE, true)
	elif item == "fruta":
		bola(n, 0.12, Vector3(0, 0, 0.08), Color("e42c48"))
	elif item == "carne":
		capsula(n, 0.09, 0.3, Vector3(0, 0, 0.12), Color("b4403c"), Vector3(90, 0, 0))
	elif item != "":
		var cores := {"grama": Color("5c9c3a"), "terra": Color("80593a"), "pedra": Color("868a92"), "areia": Color("dac88e"),
			"madeira": Color("684a30"), "folha": Color("3e8234"), "tabua": Color("b88c56"), "tijolo": Color("b05640"), "vidro": Color(0.7, 0.9, 1, 0.45)}
		bloco(n, Vector3(0.24, 0.24, 0.24), Vector3(0, 0, 0.1), cores.get(item, Color("8a8a8a")))
	return n

# geleia que pula
static func gosma() -> Node3D:
	var n := Node3D.new()
	var corpo := _junta(n, Vector3.ZERO)
	bola(corpo, 0.5, Vector3(0, 0.4, 0), Color(0.45, 0.85, 0.3, 0.72), Vector3(1, 0.82, 1))
	bola(corpo, 0.22, Vector3(0, 0.34, -0.05), Color("2f7a1e"))
	for x in [-0.17, 0.17]:
		bola(corpo, 0.11, Vector3(x, 0.52, 0.4), Color.WHITE)
		bola(corpo, 0.055, Vector3(x, 0.52, 0.5), Color("14240e"))
	n.set_meta("corpo", corpo)
	return n

# criatura da noite, flutua
static func sombra() -> Node3D:
	var n := Node3D.new()
	var corpo := _junta(n, Vector3.ZERO)
	var c := Color(0.09, 0.05, 0.16, 0.9)
	bola(corpo, 0.36, Vector3(0, 1.35, 0), c)
	cone(corpo, 0.04, 0.34, 1.0, Vector3(0, 0.82, 0), c)
	for x in [-0.13, 0.13]:
		bola(corpo, 0.06, Vector3(x, 1.4, 0.32), Color("d060ff"), Vector3.ONE, true)
		cone(corpo, 0.09, 0.0, 0.42, Vector3(x * 2.1, 1.72, -0.02), c, Vector3(0, 0, -x * 220))
		capsula(corpo, 0.07, 0.7, Vector3(x * 3.3, 0.95, 0.18), c, Vector3(-35, 0, x * 130))
	n.set_meta("corpo", corpo)
	return n

static func javali() -> Node3D:
	var n := Node3D.new()
	var pelo := Color("7a5236")
	capsula(n, 0.36, 1.05, Vector3(0, 0.66, -0.05), pelo, Vector3(90, 0, 0))
	capsula(n, 0.1, 0.9, Vector3(0, 1.0, -0.1), Color("3c2718"), Vector3(90, 0, 0))
	bola(n, 0.29, Vector3(0, 0.72, 0.55), pelo.lightened(0.08))
	cone(n, 0.17, 0.11, 0.28, Vector3(0, 0.66, 0.84), Color("b8836a"), Vector3(90, 0, 0))
	for x in [-0.13, 0.13]:
		bola(n, 0.045, Vector3(x, 0.82, 0.79), Color("140c08"))
		cone(n, 0.09, 0.0, 0.2, Vector3(x * 1.5, 1.02, 0.5), pelo.darkened(0.2))
		cone(n, 0.035, 0.0, 0.2, Vector3(x * 1.2, 0.62, 0.9), Color("f2ead8"), Vector3(-30, 0, -x * 200))
	var pernas := []
	for p in [Vector3(-0.21, 0.45, 0.35), Vector3(0.21, 0.45, -0.42), Vector3(0.21, 0.45, 0.35), Vector3(-0.21, 0.45, -0.42)]:
		var j := _junta(n, p)
		capsula(j, 0.09, 0.46, Vector3(0, -0.21, 0), pelo.darkened(0.3))
		pernas.append(j)
	n.set_meta("pernas", pernas)
	return n

static func passaro() -> Node3D:
	var n := Node3D.new()
	var cor: Color = [Color("e8e8f0"), Color("e0503c"), Color("3c78d8")].pick_random()
	bola(n, 0.14, Vector3.ZERO, cor, Vector3(1, 0.8, 1.6))
	cone(n, 0.05, 0.0, 0.14, Vector3(0, 0, 0.28), Color("f0b020"), Vector3(90, 0, 0))
	var asas := []
	for x in [-1, 1]:
		var j := _junta(n, Vector3(0.1 * x, 0.04, 0))
		bloco(j, Vector3(0.36, 0.03, 0.18), Vector3(0.18 * x, 0, 0), cor.darkened(0.15))
		asas.append(j)
	n.set_meta("asas", asas)
	return n
