# Modelos em blocos, com texturas pixeladas geradas por código
extends RefCounted

static var _mats := {}
static var _cubos := {}

# textura 16x16 com manchinhas; "pintas" = minério
static func _textura(tipo: String) -> ImageTexture:
	var cores := {"grama": Color("539038"), "terra": Color("8a5a34"), "casca": Color("6b4a2c"), "folha": Color("3d8a38"),
		"folha2": Color("2f7040"), "pedra": Color("8b9099"), "ferro": Color("8b9099"), "tabua": Color("b8884c"),
		"telha": Color("a8432f"), "areia": Color("d8c48a")}
	var base: Color = cores[tipo]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = hash(tipo)
	for y in 16:
		for x in 16:
			var c := base.darkened(r.randf() * 0.18) if r.randf() < 0.6 else base.lightened(r.randf() * 0.12)
			if tipo == "casca" and x % 4 == 0:
				c = c.darkened(0.25)
			if (tipo == "tabua" and y % 4 == 3) or (tipo == "telha" and (y % 4 == 3 or (x + (y / 4) * 3) % 8 == 0)):
				c = base.darkened(0.45)
			img.set_pixel(x, y, c)
	if tipo == "ferro":
		for i in 9:
			var p := Vector2i(r.randi_range(1, 13), r.randi_range(1, 13))
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				img.set_pixelv(p + d, Color("e59a64"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func tex(tipo: String) -> StandardMaterial3D:
	if not _mats.has(tipo):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _textura(tipo)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE
		m.uv1_offset = Vector3(0.5, 0.5, 0.5)
		if tipo == "grama" or tipo == "areia" or tipo == "terra":
			m.uv1_world_triplanar = true
		m.roughness = 1.0
		_mats[tipo] = m
	return _mats[tipo]

static func mat(cor: Color, brilha := false) -> StandardMaterial3D:
	var chave := str(cor) + str(brilha)
	if not _mats.has(chave):
		var m := StandardMaterial3D.new()
		m.albedo_color = cor
		m.roughness = 0.95
		if cor.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if brilha:
			m.emission_enabled = true
			m.emission = cor
			m.emission_energy_multiplier = 1.6
		_mats[chave] = m
	return _mats[chave]

static func caixa(t: Vector3) -> BoxMesh:
	if not _cubos.has(t):
		var m := BoxMesh.new()
		m.size = t
		_cubos[t] = m
	return _cubos[t]

# bloco: cor (Color) ou textura (String)
static func b(pai: Node3D, t: Vector3, pos: Vector3, aparencia: Variant, brilha := false) -> MeshInstance3D:
	var p := MeshInstance3D.new()
	p.mesh = caixa(t)
	p.material_override = tex(aparencia) if aparencia is String else mat(aparencia, brilha)
	p.position = pos
	pai.add_child(p)
	return p

static func membro(pai: Node3D, pos: Vector3, tam: Vector3, cor: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	b(n, tam, Vector3(0, -tam.y / 2, 0), cor)
	return n

# arma: 0 machado de madeira, 1 espada de pedra, 2 espada de ferro
static func arma(nivel: int) -> Node3D:
	var n := Node3D.new()
	if nivel == 0:
		b(n, Vector3(0.08, 0.08, 0.85), Vector3(0, 0, 0.3), Color("7a5230"))
		b(n, Vector3(0.1, 0.34, 0.24), Vector3(0, 0.1, 0.66), Color("b08550"))
	else:
		var lamina := Color("9aa0a8") if nivel == 1 else Color("e9f0f7")
		b(n, Vector3(0.09, 0.09, 0.3), Vector3(0, 0, 0.02), Color("5a3b22"))
		b(n, Vector3(0.1, 0.4, 0.09), Vector3(0, 0, 0.2), Color("d9a520"))
		b(n, Vector3(0.06, 0.16, 0.85), Vector3(0, 0, 0.66), lamina)
		b(n, Vector3(0.05, 0.08, 0.12), Vector3(0, 0, 1.14), lamina)
	return n

static func pessoa() -> Node3D:
	var n := Node3D.new()
	var pele := Color("e0ac7e")
	var cabelo := Color("3b2416")
	var camisa := Color("d8502f")
	var calca := Color("34487a")
	b(n, Vector3(0.62, 0.74, 0.36), Vector3(0, 1.14, 0), camisa)
	b(n, Vector3(0.64, 0.1, 0.38), Vector3(0, 0.82, 0), Color("4a2f1b"))
	b(n, Vector3(0.12, 0.08, 0.02), Vector3(0, 0.82, 0.2), Color("e8c040"))
	b(n, Vector3(0.56, 0.54, 0.52), Vector3(0, 1.79, 0), pele)
	b(n, Vector3(0.6, 0.16, 0.56), Vector3(0, 2.1, 0), cabelo)
	b(n, Vector3(0.6, 0.42, 0.14), Vector3(0, 1.88, -0.23), cabelo)
	for x in [-0.14, 0.14]:
		b(n, Vector3(0.13, 0.09, 0.02), Vector3(x, 1.84, 0.262), Color.WHITE)
		b(n, Vector3(0.06, 0.09, 0.02), Vector3(x, 1.84, 0.272), Color("2a4a8a"))
	b(n, Vector3(0.18, 0.05, 0.02), Vector3(0, 1.66, 0.262), Color("8a4a3a"))
	b(n, Vector3(0.46, 0.56, 0.2), Vector3(0, 1.18, -0.27), Color("6b7a38"))
	b(n, Vector3(0.36, 0.16, 0.06), Vector3(0, 1.08, -0.38), Color("8a9a48"))
	var pernas := []
	for x in [-0.17, 0.17]:
		var perna := membro(n, Vector3(x, 0.78, 0), Vector3(0.27, 0.78, 0.3), calca)
		b(perna, Vector3(0.29, 0.18, 0.36), Vector3(0, -0.69, 0.03), Color("2b1d12"))
		pernas.append(perna)
	var bracos := []
	for x in [-0.43, 0.43]:
		var braco := membro(n, Vector3(x, 1.46, 0), Vector3(0.22, 0.7, 0.26), pele)
		b(braco, Vector3(0.24, 0.3, 0.28), Vector3(0, -0.13, 0), camisa)
		bracos.append(braco)
	var mao := Node3D.new()
	mao.position = Vector3(0, -0.64, 0.05)
	bracos[1].add_child(mao)
	n.set_meta("pernas", pernas)
	n.set_meta("bracos", bracos)
	n.set_meta("mao", mao)
	return n

static func lobo() -> Node3D:
	var n := Node3D.new()
	var pelo := Color("80828c")
	b(n, Vector3(0.52, 0.52, 1.1), Vector3(0, 0.76, -0.05), pelo)
	b(n, Vector3(0.64, 0.6, 0.4), Vector3(0, 0.82, 0.34), pelo.lightened(0.08))
	b(n, Vector3(0.5, 0.46, 0.44), Vector3(0, 1.04, 0.72), pelo.lightened(0.15))
	b(n, Vector3(0.26, 0.22, 0.34), Vector3(0, 0.94, 1.08), Color("b9bac0"))
	b(n, Vector3(0.14, 0.1, 0.06), Vector3(0, 1.02, 1.27), Color("1a1a1a"))
	for x in [-0.16, 0.16]:
		b(n, Vector3(0.14, 0.22, 0.1), Vector3(x, 1.36, 0.68), pelo.darkened(0.3))
		b(n, Vector3(0.1, 0.07, 0.02), Vector3(x * 0.9, 1.1, 0.945), Color("ff2a18"), true)
	b(n, Vector3(0.16, 0.16, 0.6), Vector3(0, 0.98, -0.82), pelo.darkened(0.15)).rotation_degrees.x = 28
	var pernas := []
	for p in [Vector3(-0.19, 0.55, 0.36), Vector3(0.19, 0.55, -0.45), Vector3(0.19, 0.55, 0.36), Vector3(-0.19, 0.55, -0.45)]:
		pernas.append(membro(n, p, Vector3(0.17, 0.55, 0.19), pelo.darkened(0.25)))
	n.set_meta("pernas", pernas)
	return n

static func aranha() -> Node3D:
	var n := Node3D.new()
	var cor := Color("2e2238")
	b(n, Vector3(0.8, 0.6, 0.85), Vector3(0, 0.68, -0.4), cor)
	b(n, Vector3(0.36, 0.1, 0.4), Vector3(0, 1.0, -0.44), Color("c01830"))
	b(n, Vector3(0.52, 0.42, 0.48), Vector3(0, 0.6, 0.28), cor.lightened(0.1))
	for x in [-0.16, -0.05, 0.05, 0.16]:
		b(n, Vector3(0.07, 0.07, 0.02), Vector3(x, 0.66 + absf(x) * 0.3, 0.53), Color("ff3030"), true)
	var patas := []
	for lado in [-1, 1]:
		for i in 4:
			var raiz := Node3D.new()
			raiz.position = Vector3(0.24 * lado, 0.6, 0.34 - i * 0.22)
			n.add_child(raiz)
			b(raiz, Vector3(0.6, 0.09, 0.09), Vector3(0.28 * lado, 0.12, 0), cor).rotation_degrees.z = 25 * lado
			b(raiz, Vector3(0.09, 0.76, 0.09), Vector3(0.62 * lado, -0.12, 0), cor).rotation_degrees.z = 16 * lado
			patas.append(raiz)
	n.set_meta("patas", patas)
	return n

static func zumbi() -> Node3D:
	var n := Node3D.new()
	var pele := Color("74a256")
	b(n, Vector3(0.66, 0.76, 0.38), Vector3(0, 1.15, 0), Color("3f8a8a"))
	b(n, Vector3(0.2, 0.22, 0.02), Vector3(0.14, 1.0, 0.195), pele)
	b(n, Vector3(0.56, 0.54, 0.52), Vector3(0, 1.8, 0.04), pele)
	for x in [-0.13, 0.13]:
		b(n, Vector3(0.12, 0.08, 0.02), Vector3(x, 1.84, 0.305), Color("101810"))
		b(n, Vector3(0.05, 0.04, 0.02), Vector3(x, 1.84, 0.315), Color("ffd020"), true)
	b(n, Vector3(0.2, 0.06, 0.02), Vector3(0, 1.66, 0.305), Color("3a1a1a"))
	var pernas := []
	for x in [-0.18, 0.18]:
		pernas.append(membro(n, Vector3(x, 0.78, 0), Vector3(0.27, 0.78, 0.3), Color("43355e")))
	n.set_meta("pernas", pernas)
	for x in [-0.45, 0.45]:
		var br := membro(n, Vector3(x, 1.46, 0), Vector3(0.22, 0.74, 0.24), pele)
		br.rotation_degrees.x = -88
	return n

static func arvore(r: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	if r.randf() < 0.55:
		var alt := r.randf_range(2.2, 3.0)
		b(n, Vector3(0.6, alt, 0.6), Vector3(0, alt / 2, 0), "casca")
		b(n, Vector3(2.6, 1.0, 2.6), Vector3(0, alt + 0.3, 0), "folha")
		b(n, Vector3(1.8, 0.8, 1.8), Vector3(0, alt + 1.2, 0), "folha")
		b(n, Vector3(0.9, 0.6, 0.9), Vector3(0, alt + 1.9, 0), "folha")
	else:
		b(n, Vector3(0.5, 2.0, 0.5), Vector3(0, 1.0, 0), "casca")
		for i in 4:
			var l := 2.4 - i * 0.55
			b(n, Vector3(l, 0.55, l), Vector3(0, 1.7 + i * 0.72, 0), "folha2")
		b(n, Vector3(0.3, 0.5, 0.3), Vector3(0, 4.55, 0), "folha2")
	return n

static func rocha(r: RandomNumberGenerator, tipo: String) -> Node3D:
	var n := Node3D.new()
	b(n, Vector3(1.3, 0.9, 1.2), Vector3(0, 0.45, 0), tipo)
	b(n, Vector3(0.7, 0.6, 0.7), Vector3(r.randf_range(-0.2, 0.2), 1.15, r.randf_range(-0.2, 0.2)), tipo)
	b(n, Vector3(0.6, 0.45, 0.6), Vector3(0.65, 0.22, 0.35), tipo)
	n.rotation.y = r.randf() * TAU
	return n

static func arbusto() -> Node3D:
	var n := Node3D.new()
	b(n, Vector3(0.9, 0.7, 0.9), Vector3(0, 0.35, 0), "folha")
	b(n, Vector3(0.6, 0.35, 0.6), Vector3(0, 0.85, 0), "folha")
	var frutas := Node3D.new()
	n.add_child(frutas)
	for p in [Vector3(0.2, 1.05, 0.1), Vector3(-0.46, 0.5, 0.2), Vector3(0.46, 0.35, -0.15), Vector3(0.05, 0.55, 0.46), Vector3(-0.15, 0.4, -0.46)]:
		b(frutas, Vector3(0.16, 0.16, 0.16), p, Color("ea2440"))
	n.set_meta("frutas", frutas)
	return n

static func fogueira() -> Node3D:
	var n := Node3D.new()
	for i in 3:
		b(n, Vector3(1.0, 0.18, 0.18), Vector3(0, 0.14 + i * 0.03, 0), "casca").rotation_degrees.y = i * 60
	for i in 8:
		var a := i * TAU / 8
		b(n, Vector3(0.26, 0.2, 0.26), Vector3(cos(a) * 0.7, 0.1, sin(a) * 0.7), "pedra")
	var chama := Node3D.new()
	n.add_child(chama)
	b(chama, Vector3(0.42, 0.42, 0.42), Vector3(0, 0.42, 0), Color("ff6a10"), true)
	b(chama, Vector3(0.26, 0.34, 0.26), Vector3(0.03, 0.75, 0), Color("ffa020"), true)
	b(chama, Vector3(0.12, 0.22, 0.12), Vector3(-0.02, 1.02, 0), Color("ffe040"), true)
	var luz := OmniLight3D.new()
	luz.position.y = 1.4
	luz.light_color = Color("ffa040")
	luz.light_energy = 2.2
	luz.omni_range = 10.0
	n.add_child(luz)
	n.set_meta("chama", chama)
	return n

# peças da casa: cada quadrado tem 2x2 metros
static func peca(tipo: String) -> Node3D:
	var n := Node3D.new()
	match tipo:
		"piso":
			b(n, Vector3(2.0, 0.1, 2.0), Vector3(0, 0.05, 0), "tabua")
		"parede":
			b(n, Vector3(2.0, 2.6, 0.24), Vector3(0, 1.3, 0), "tabua")
			for x in [-0.94, 0.94]:
				b(n, Vector3(0.18, 2.62, 0.3), Vector3(x, 1.31, 0), "casca")
		"janela":
			b(n, Vector3(2.0, 1.0, 0.24), Vector3(0, 0.5, 0), "tabua")
			b(n, Vector3(2.0, 0.6, 0.24), Vector3(0, 2.3, 0), "tabua")
			for x in [-0.75, 0.75]:
				b(n, Vector3(0.5, 1.0, 0.24), Vector3(x, 1.5, 0), "tabua")
			b(n, Vector3(1.0, 1.0, 0.04), Vector3(0, 1.5, 0), Color(0.6, 0.85, 1.0, 0.35))
			b(n, Vector3(1.0, 0.07, 0.1), Vector3(0, 1.5, 0), "casca")
			b(n, Vector3(0.07, 1.0, 0.1), Vector3(0, 1.5, 0), "casca")
		"porta":
			for x in [-0.82, 0.82]:
				b(n, Vector3(0.36, 2.6, 0.26), Vector3(x, 1.3, 0), "casca")
			b(n, Vector3(1.28, 0.4, 0.26), Vector3(0, 2.4, 0), "casca")
			var folha := Node3D.new()
			folha.position = Vector3(-0.64, 0, 0)
			n.add_child(folha)
			b(folha, Vector3(1.26, 2.18, 0.1), Vector3(0.64, 1.1, 0), "tabua")
			b(folha, Vector3(0.1, 0.1, 0.18), Vector3(1.1, 1.1, 0), Color("e8c040"))
			n.set_meta("folha", folha)
		"telhado":
			b(n, Vector3(2.12, 0.24, 2.12), Vector3(0, 2.72, 0), "telha")
			b(n, Vector3(1.3, 0.2, 1.3), Vector3(0, 2.94, 0), "telha")
		"cama":
			b(n, Vector3(1.0, 0.35, 1.8), Vector3(0, 0.25, 0), "casca")
			b(n, Vector3(0.94, 0.18, 1.2), Vector3(0, 0.5, 0.25), Color("c0303c"))
			b(n, Vector3(0.94, 0.18, 0.5), Vector3(0, 0.5, -0.6), Color("eeeeee"))
	return n
