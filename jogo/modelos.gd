# Formas simples: armas, itens, avião, paraquedas e barreira (o personagem fica em boneco.gd)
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

static func aro(pai: Node3D, dentro: float, fora: float, pos: Vector3, cor: Color) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = dentro
	m.outer_radius = fora
	m.rings = 18
	m.ring_segments = 8
	return _no(pai, m, pos, cor)

# peça com o formato desenhado de lado: pontos (z, y); z negativo é a frente
static func lado(pai: Node3D, pontos: Array, larg: float, cor: Color, x := 0.0) -> MeshInstance3D:
	var p2 := PackedVector2Array(pontos)
	var tris := Geometry2D.triangulate_polygon(p2)
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var ind := PackedInt32Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, n: Vector3):
		var base := pos.size()
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b
			b = c
			c = t
		for v in [a, b, c]:
			pos.append(v)
			nor.append(n)
		for i in 3:
			ind.append(base + i)
	var meio := larg / 2.0
	for i in range(0, tris.size(), 3):
		for s in [-1.0, 1.0]:
			var q := []
			for k in 3:
				var v: Vector2 = p2[tris[i + k]]
				q.append(Vector3(x + meio * s, v.y, v.x))
			tri.call(q[0], q[1], q[2], Vector3(s, 0, 0))
	var area := 0.0
	for i in p2.size():
		area += p2[i].cross(p2[(i + 1) % p2.size()])
	for i in p2.size():
		var a: Vector2 = p2[i]
		var b: Vector2 = p2[(i + 1) % p2.size()]
		var d := (b - a).normalized()
		var fora := Vector2(d.y, -d.x) if area > 0.0 else Vector2(-d.y, d.x)
		var n := Vector3(0, fora.y, fora.x)
		var a0 := Vector3(x - meio, a.y, a.x)
		var a1 := Vector3(x + meio, a.y, a.x)
		var b0 := Vector3(x - meio, b.y, b.x)
		var b1 := Vector3(x + meio, b.y, b.x)
		tri.call(a0, a1, b1, n)
		tri.call(a0, b1, b0, n)
	var dados := []
	dados.resize(Mesh.ARRAY_MAX)
	dados[Mesh.ARRAY_VERTEX] = pos
	dados[Mesh.ARRAY_NORMAL] = nor
	dados[Mesh.ARRAY_INDEX] = ind
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	return _no(pai, malha, Vector3.ZERO, cor)

static func _cano(a: Node3D, r: float, de: float, ate: float, y: float, cor: Color) -> void:
	tubo(a, r, r, de - ate, Vector3(0, y, (de + ate) / 2.0), cor).rotation.x = PI / 2

static func junta(pai: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	return n


static var _mat_cor: Array = []
static var _prontas := {}

static func _materiais_cor() -> Array:
	if _mat_cor.is_empty():
		for i in 3:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.roughness = 0.75
			if i == 1:
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if i == 2:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mat_cor.append(m)
	return _mat_cor


# junta todas as peças de um modelo numa malha só (um desenho em vez de dezenas)
static func fundir(n: Node3D, chave := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if chave != "" and _prontas.has(chave):
		mi.mesh = _prontas[chave]
		n.free()
		return mi
	var grupos := [null, null, null]
	_juntar(n, Transform3D.IDENTITY, grupos)
	var malha := ArrayMesh.new()
	for i in 3:
		if grupos[i] == null:
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = grupos[i][0]
		a[Mesh.ARRAY_NORMAL] = grupos[i][1]
		a[Mesh.ARRAY_COLOR] = grupos[i][2]
		a[Mesh.ARRAY_INDEX] = grupos[i][3]
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		malha.surface_set_material(malha.get_surface_count() - 1, _materiais_cor()[i])
	mi.mesh = malha
	if chave != "":
		_prontas[chave] = malha
	n.free()
	return mi


static func _juntar(n: Node, t: Transform3D, grupos: Array) -> void:
	for f in n.get_children():
		if not f is Node3D:
			continue
		var tf: Transform3D = t * f.transform
		if f is MeshInstance3D:
			var m: StandardMaterial3D = f.material_override
			for s in f.mesh.get_surface_count():
				# m vazio = peça que já tinha sido juntada: usa as cores dos vértices
				var mm: StandardMaterial3D = m if m else f.mesh.surface_get_material(s)
				var g := _materiais_cor().find(mm)
				if g < 0:
					g = 1 if mm.emission_enabled else (2 if mm.albedo_color.a < 1.0 else 0)
				if grupos[g] == null:
					grupos[g] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
				var a: Array = f.mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var prontas = a[Mesh.ARRAY_COLOR] if _materiais_cor().has(mm) else null
				var base: int = grupos[g][0].size()
				var giro := tf.basis.inverse().transposed()
				for i in vs.size():
					grupos[g][0].append(tf * vs[i])
					grupos[g][1].append((giro * ns[i]).normalized())
					grupos[g][2].append(prontas[i] if prontas != null else mm.albedo_color)
				for i in a[Mesh.ARRAY_INDEX]:
					grupos[g][3].append(base + i)
		_juntar(f, tf, grupos)


static func arma(tipo: String) -> Node3D:
	if _prontas.has("arma_" + tipo):
		return fundir(Node3D.new(), "arma_" + tipo)
	var a := Node3D.new()
	var V := func(z: float, y: float) -> Vector2: return Vector2(z, y)
	var preto := Color("1b1e24")
	var chumbo := Color("3a404a")
	var aco := Color("7c8490")
	var claro := Color("b9c0ca")
	match tipo:
		"pistola":
			var ouro := Color("d9a02a")
			lado(a, [V.call(0.09, 0.055), V.call(-0.17, 0.055), V.call(-0.185, 0.035), V.call(-0.185, 0.0), V.call(0.09, 0.0)], 0.052, claro)
			lado(a, [V.call(0.085, 0.0), V.call(-0.17, 0.0), V.call(-0.16, -0.028), V.call(0.0, -0.032), V.call(0.085, -0.02)], 0.048, preto)
			lado(a, [V.call(0.02, -0.025), V.call(0.085, -0.015), V.call(0.135, -0.16), V.call(0.068, -0.175)], 0.046, preto)
			lado(a, [V.call(0.04, -0.05), V.call(0.078, -0.045), V.call(0.11, -0.14), V.call(0.074, -0.148)], 0.052, chumbo)
			lado(a, [V.call(-0.058, -0.03), V.call(-0.045, -0.078), V.call(0.028, -0.082), V.call(0.03, -0.068), V.call(-0.034, -0.064), V.call(-0.044, -0.03)], 0.018, preto)
			lado(a, [V.call(-0.004, -0.03), V.call(0.01, -0.03), V.call(-0.004, -0.062)], 0.012, ouro)
			for k in 4:
				cubo(a, Vector3(0.056, 0.038, 0.007), Vector3(0, 0.028, 0.03 + k * 0.015), chumbo)
			cubo(a, Vector3(0.014, 0.018, 0.014), Vector3(0, 0.063, -0.165), preto)
			cubo(a, Vector3(0.03, 0.018, 0.016), Vector3(0, 0.063, 0.07), preto)
			cubo(a, Vector3(0.054, 0.008, 0.12), Vector3(0, 0.012, -0.09), ouro)
			_cano(a, 0.014, -0.17, -0.2, 0.028, preto)
		"smg":
			var roxo := Color("5b3fa8")
			var ciano := Color("2fd9d0")
			lado(a, [V.call(0.13, 0.065), V.call(-0.24, 0.065), V.call(-0.27, 0.035), V.call(-0.27, -0.035), V.call(-0.05, -0.045), V.call(0.13, -0.03)], 0.066, chumbo)
			lado(a, [V.call(0.1, 0.045), V.call(-0.2, 0.05), V.call(-0.245, 0.01), V.call(-0.16, -0.02), V.call(0.06, -0.012)], 0.072, roxo)
			lado(a, [V.call(0.04, -0.03), V.call(0.105, -0.025), V.call(0.14, -0.165), V.call(0.078, -0.172)], 0.042, preto)
			lado(a, [V.call(-0.115, -0.04), V.call(-0.06, -0.04), V.call(-0.075, -0.27), V.call(-0.13, -0.265)], 0.038, preto)
			lado(a, [V.call(-0.078, -0.255), V.call(-0.135, -0.25), V.call(-0.137, -0.285), V.call(-0.076, -0.29)], 0.048, roxo)
			lado(a, [V.call(-0.04, -0.045), V.call(-0.028, -0.09), V.call(0.05, -0.095), V.call(0.052, -0.08), V.call(-0.018, -0.076), V.call(-0.026, -0.045)], 0.016, preto)
			_cano(a, 0.032, -0.27, -0.4, 0.015, preto)
			for k in 4:
				aro(a, 0.028, 0.037, Vector3(0, 0.015, -0.29 - k * 0.028), aco).rotation.x = PI / 2
			_cano(a, 0.018, -0.4, -0.45, 0.015, chumbo)
			lado(a, [V.call(0.12, 0.05), V.call(0.36, 0.045), V.call(0.375, -0.1), V.call(0.345, -0.1), V.call(0.33, 0.005), V.call(0.12, 0.012)], 0.028, preto)
			cubo(a, Vector3(0.05, 0.012, 0.28), Vector3(0, 0.072, -0.06), preto)
			cubo(a, Vector3(0.04, 0.05, 0.06), Vector3(0, 0.1, -0.02), preto)
			cubo(a, Vector3(0.03, 0.03, 0.062), Vector3(0, 0.103, -0.02), ciano, true)
			cubo(a, Vector3(0.076, 0.012, 0.16), Vector3(0, 0.018, -0.05), ciano, true)
		"rifle":
			var onca := Color("e8931f")
			var mancha := Color("2a1a0e")
			lado(a, [V.call(0.14, 0.062), V.call(-0.17, 0.062), V.call(-0.19, 0.04), V.call(-0.19, -0.04), V.call(-0.03, -0.055), V.call(0.14, -0.04)], 0.064, chumbo)
			lado(a, [V.call(-0.19, 0.052), V.call(-0.43, 0.048), V.call(-0.45, 0.02), V.call(-0.44, -0.03), V.call(-0.19, -0.038)], 0.07, onca)
			for k in 5:
				cubo(a, Vector3(0.074, 0.018, 0.022), Vector3(0, -0.004 + (k % 2) * 0.02, -0.23 - k * 0.042), mancha).rotation.x = 0.6
			lado(a, [V.call(0.13, 0.05), V.call(0.24, 0.042), V.call(0.42, 0.04), V.call(0.425, -0.105), V.call(0.385, -0.115), V.call(0.29, -0.04), V.call(0.13, -0.022)], 0.052, onca)
			lado(a, [V.call(0.285, 0.012), V.call(0.385, 0.012), V.call(0.39, -0.072), V.call(0.33, -0.03)], 0.056, preto)
			lado(a, [V.call(0.418, 0.045), V.call(0.445, 0.04), V.call(0.45, -0.11), V.call(0.42, -0.112)], 0.058, preto)
			lado(a, [V.call(0.045, -0.04), V.call(0.11, -0.035), V.call(0.15, -0.17), V.call(0.088, -0.178)], 0.042, preto)
			lado(a, [V.call(-0.11, -0.05), V.call(-0.035, -0.05), V.call(-0.06, -0.15), V.call(-0.11, -0.23), V.call(-0.175, -0.2), V.call(-0.125, -0.13)], 0.04, preto)
			for k in 3:
				cubo(a, Vector3(0.044, 0.008, 0.06), Vector3(0, -0.09 - k * 0.042, -0.085 - k * 0.022), aco).rotation.x = -0.45
			lado(a, [V.call(-0.03, -0.05), V.call(-0.018, -0.092), V.call(0.058, -0.098), V.call(0.06, -0.083), V.call(-0.008, -0.078), V.call(-0.016, -0.05)], 0.016, preto)
			_cano(a, 0.017, -0.45, -0.66, 0.018, preto)
			_cano(a, 0.013, -0.2, -0.54, 0.062, preto)
			_cano(a, 0.028, -0.66, -0.73, 0.018, chumbo)
			cubo(a, Vector3(0.06, 0.01, 0.024), Vector3(0, 0.018, -0.695), preto)
			lado(a, [V.call(-0.53, 0.02), V.call(-0.56, 0.11), V.call(-0.575, 0.11), V.call(-0.585, 0.02)], 0.018, preto)
			cubo(a, Vector3(0.048, 0.014, 0.3), Vector3(0, 0.072, -0.03), preto)
			for k in 8:
				cubo(a, Vector3(0.05, 0.008, 0.012), Vector3(0, 0.082, -0.165 + k * 0.038), preto)
			for s in [-1.0, 1.0]:
				cubo(a, Vector3(0.01, 0.05, 0.02), Vector3(0.018 * s, 0.105, 0.085), preto)
				cubo(a, Vector3(0.006, 0.022, 0.09), Vector3(0.034 * s, 0.015, -0.04), claro)
		"escopeta":
			var vermelho := Color("b02a2a")
			var madeira := Color("7a4526")
			lado(a, [V.call(0.12, 0.062), V.call(-0.13, 0.062), V.call(-0.15, 0.04), V.call(-0.15, -0.05), V.call(0.12, -0.035)], 0.072, vermelho)
			_cano(a, 0.026, -0.15, -0.66, 0.035, chumbo)
			_cano(a, 0.02, -0.15, -0.55, -0.02, preto)
			lado(a, [V.call(-0.22, -0.0), V.call(-0.41, -0.0), V.call(-0.42, -0.055), V.call(-0.23, -0.062)], 0.064, madeira)
			for k in 5:
				cubo(a, Vector3(0.068, 0.04, 0.01), Vector3(0, -0.032, -0.255 - k * 0.033), preto)
			lado(a, [V.call(0.11, 0.045), V.call(0.22, 0.02), V.call(0.43, 0.02), V.call(0.435, -0.12), V.call(0.39, -0.125), V.call(0.21, -0.065), V.call(0.11, -0.03)], 0.056, madeira)
			lado(a, [V.call(0.43, 0.025), V.call(0.455, 0.02), V.call(0.46, -0.125), V.call(0.432, -0.128)], 0.062, preto)
			lado(a, [V.call(0.035, -0.035), V.call(0.1, -0.03), V.call(0.14, -0.14), V.call(0.08, -0.15)], 0.046, preto)
			lado(a, [V.call(-0.035, -0.045), V.call(-0.022, -0.09), V.call(0.05, -0.095), V.call(0.052, -0.08), V.call(-0.012, -0.075), V.call(-0.02, -0.045)], 0.016, preto)
			for k in 4:
				tubo(a, 0.013, 0.013, 0.055, Vector3(0.043, 0.008, -0.085 + k * 0.042), Color("e04a30"))
				tubo(a, 0.014, 0.014, 0.014, Vector3(0.043, -0.025, -0.085 + k * 0.042), Color("e0b040"))
			cubo(a, Vector3(0.012, 0.018, 0.012), Vector3(0, 0.068, -0.64), Color("e0b040"))
			aro(a, 0.022, 0.033, Vector3(0, 0.035, -0.655), aco).rotation.x = PI / 2
		"sniper":
			var verde := Color("4d5b38")
			var areia := Color("a8935f")
			lado(a, [V.call(0.13, 0.055), V.call(-0.3, 0.055), V.call(-0.34, 0.02), V.call(-0.32, -0.04), V.call(0.13, -0.05)], 0.066, verde)
			lado(a, [V.call(0.12, 0.05), V.call(0.45, 0.045), V.call(0.465, -0.12), V.call(0.4, -0.125), V.call(0.33, -0.06), V.call(0.2, -0.075), V.call(0.12, -0.04)], 0.054, verde)
			lado(a, [V.call(0.2, 0.02), V.call(0.33, 0.015), V.call(0.33, -0.028), V.call(0.21, -0.038)], 0.058, preto)
			lado(a, [V.call(0.24, 0.045), V.call(0.4, 0.045), V.call(0.39, 0.085), V.call(0.26, 0.082)], 0.048, areia)
			lado(a, [V.call(0.458, 0.048), V.call(0.485, 0.045), V.call(0.49, -0.122), V.call(0.462, -0.124)], 0.06, preto)
			lado(a, [V.call(0.045, -0.045), V.call(0.11, -0.04), V.call(0.15, -0.165), V.call(0.088, -0.172)], 0.042, preto)
			lado(a, [V.call(-0.11, -0.04), V.call(-0.035, -0.04), V.call(-0.045, -0.145), V.call(-0.115, -0.14)], 0.042, areia)
			lado(a, [V.call(-0.028, -0.048), V.call(-0.016, -0.09), V.call(0.058, -0.096), V.call(0.06, -0.082), V.call(-0.006, -0.076), V.call(-0.014, -0.048)], 0.016, preto)
			_cano(a, 0.02, -0.33, -0.86, 0.02, preto)
			_cano(a, 0.03, -0.86, -0.95, 0.02, chumbo)
			for k in 3:
				aro(a, 0.026, 0.035, Vector3(0, 0.02, -0.4 - k * 0.05), areia).rotation.x = PI / 2
			_cano(a, 0.033, 0.07, -0.2, 0.135, preto)
			_cano(a, 0.048, -0.2, -0.3, 0.135, preto)
			_cano(a, 0.042, 0.13, 0.07, 0.135, preto)
			_cano(a, 0.042, -0.296, -0.304, 0.135, Color("7fd0ff"))
			tubo(a, 0.018, 0.018, 0.04, Vector3(0, 0.175, -0.05), chumbo)
			for z in [-0.13, 0.03]:
				cubo(a, Vector3(0.03, 0.06, 0.03), Vector3(0, 0.08, z), preto)
			tubo(a, 0.009, 0.009, 0.08, Vector3(0.06, 0.02, 0.06), claro).rotation.z = PI / 2
			bola(a, 0.018, Vector3(0.1, 0.015, 0.06), claro)
			for s in [-1.0, 1.0]:
				tubo(a, 0.009, 0.009, 0.26, Vector3(0.028 * s, -0.035, -0.43), chumbo).rotation.x = PI / 2
	return fundir(a, "arma_" + tipo)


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
	var junto := fundir(giro.duplicate())
	for c in giro.get_children():
		c.free()
	giro.add_child(junto)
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
	return fundir(b, "barreira")


# avião de salto; o nariz aponta para -Z. As hélices ficam soltas para girar (meta "helices")
static func aviao() -> Node3D:
	var a := Node3D.new()
	var casco := Color("e9edf2")
	var faixa := Color("e8802a")
	var azul := Color("1f3a66")
	var escuro := Color("22252c")
	_cano(a, 1.7, 5.0, -5.0, 0.0, casco)
	bola(a, 1.7, Vector3(0, 0, -5.0), casco).scale.z = 1.5
	bola(a, 0.55, Vector3(0, -0.15, -7.35), escuro)
	tubo(a, 1.7, 0.45, 4.8, Vector3(0, 0.38, 7.4), casco).rotation.x = -PI / 2
	_cano(a, 1.72, 4.0, -4.6, -0.02, casco)
	for s in [-1.0, 1.0]:
		cubo(a, Vector3(0.06, 0.32, 10.2), Vector3(1.71 * s, -0.25, 0.0), faixa)
		cubo(a, Vector3(0.06, 0.14, 10.2), Vector3(1.69 * s, -0.55, 0.0), azul)
		for k in 7:
			cubo(a, Vector3(0.1, 0.5, 0.55), Vector3(1.66 * s, 0.4, -3.6 + k * 1.05), Color("2b4866"))
		cubo(a, Vector3(0.1, 1.7, 1.2), Vector3(1.66 * s, -0.15, 4.0), escuro)
	# cabine
	for s in [-1.0, 1.0]:
		cubo(a, Vector3(0.82, 0.55, 0.5), Vector3(0.48 * s, 0.95, -6.3), Color("7fc8ee")).rotation = Vector3(-0.6, -0.3 * s, 0)
	# asas altas e cauda (formas vistas de cima: pontos (z, envergadura))
	var asa := func(pontos: Array, pos: Vector3, grossura: float, cor: Color):
		var m := lado(a, pontos, grossura, cor)
		m.rotation.z = PI / 2
		m.position = pos
	var P := func(z: float, x: float) -> Vector2: return Vector2(z, x)
	asa.call([P.call(-2.2, 0.0), P.call(-0.9, 11.6), P.call(0.3, 11.6), P.call(1.0, 3.0), P.call(1.0, -3.0), P.call(0.3, -11.6), P.call(-0.9, -11.6)], Vector3(0, 1.65, 0), 0.32, casco)
	for s in [-1.0, 1.0]:
		cubo(a, Vector3(1.3, 0.36, 1.25), Vector3(10.9 * s, 1.65, -0.28), faixa)
	asa.call([P.call(-0.9, 0.0), P.call(0.3, 4.6), P.call(1.3, 4.6), P.call(1.2, -4.6), P.call(0.3, -4.6)], Vector3(0, 0.9, 8.3), 0.2, casco)
	lado(a, [Vector2(6.0, 0.9), Vector2(8.5, 4.9), Vector2(9.7, 4.9), Vector2(9.5, 0.9)], 0.24, azul)
	lado(a, [Vector2(8.0, 4.0), Vector2(8.5, 4.95), Vector2(9.72, 4.95), Vector2(9.66, 4.0)], 0.28, faixa)
	# quatro motores
	var helices: Array[Node3D] = []
	for x in [-7.2, -3.9, 3.9, 7.2]:
		tubo(a, 0.5, 0.62, 2.4, Vector3(x, 1.35, -1.6), casco).rotation.x = -PI / 2
		aro(a, 0.42, 0.6, Vector3(x, 1.35, -2.8), faixa).rotation.x = PI / 2
		tubo(a, 0.0, 0.3, 0.55, Vector3(x, 1.35, -3.15), escuro).rotation.x = -PI / 2
		var h := Node3D.new()
		for k in 4:
			var pa := cubo(h, Vector3(0.22, 1.35, 0.05), Vector3.ZERO, escuro)
			pa.rotation.z = k * PI / 2
			pa.position = pa.basis.y * 0.82
			var ponta := cubo(h, Vector3(0.23, 0.2, 0.055), Vector3.ZERO, Color("f2c22b"))
			ponta.rotation.z = k * PI / 2
			ponta.position = ponta.basis.y * 1.42
		var junto := fundir(h, "helice")
		junto.position = Vector3(x, 1.35, -3.0)
		helices.append(junto)
	var corpo := fundir(a, "aviao")
	var tudo := Node3D.new()
	tudo.add_child(corpo)
	for h in helices:
		tudo.add_child(h)
	tudo.set_meta("helices", helices)
	return tudo


# velame em gomos, como paraquedas esportivo
static func paraquedas() -> Node3D:
	var p := Node3D.new()
	var cores := [Color("e8602a"), Color("f6f3ea"), Color("1f3a66")]
	for i in 11:
		var k := i - 5
		var ang := k * 0.135
		var x := sin(ang) * 3.7
		var y := 1.2 + cos(ang) * 3.5
		var cor: Color = cores[0] if absi(k) == 5 or k == 0 else (cores[1] if absi(k) % 2 == 1 else cores[2])
		var gomo := lado(p, [Vector2(-0.95, -0.04), Vector2(-0.8, 0.14), Vector2(-0.3, 0.2), Vector2(1.0, 0.02), Vector2(0.95, -0.02), Vector2(-0.3, 0.02)], 0.49, cor)
		gomo.position = Vector3(x, y, 0)
		gomo.rotation.z = -ang
		if i % 2 == 0:
			for z in [-0.6, 0.6]:
				var alvo := Vector3(x, y - 0.02, z)
				var de := Vector3(signf(x) * 0.28 if k != 0 else 0.0, 1.85, 0)
				var d := alvo - de
				var fio := cubo(p, Vector3(0.016, d.length(), 0.016), (alvo + de) / 2.0, Color("d8d8d8"))
				fio.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	return fundir(p, "paraquedas")
