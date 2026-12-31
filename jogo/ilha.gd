# A ilha: relevo, ruas, cidades, galpões, contêineres, natureza e colisões
extends Node3D

const LADO := 420.0
const N := 105
# centro, raio plano, altura, nome, tipo
const VILAS := [
	[Vector2(0, -10), 34.0, 3.0, "Praça Central", "cidade"],
	[Vector2(-105, -65), 34.0, 3.0, "Porto Ferro", "porto"],
	[Vector2(105, -70), 32.0, 3.0, "Fábrica Norte", "fabrica"],
	[Vector2(-85, 95), 30.0, 2.4, "Vila da Praia", "praia"],
	[Vector2(100, 85), 32.0, 3.0, "Base Aérea", "base"],
	[Vector2(8, 90), 18.0, 13.0, "Morro do Farol", "farol"],
	[Vector2(-128, 16), 30.0, 3.0, "Fazenda Girassol", "fazenda"],
	[Vector2(6, -122), 28.0, 3.0, "Posto Sul", "posto"],
]
const RUAS := [[0, 1], [0, 2], [0, 3], [0, 4], [1, 6], [6, 3], [2, 4], [0, 7], [1, 7], [7, 2]]
const CEL := 12.0       # grade de colisão
const BLOCO := 105.0    # pedaços do mapa: só o que está na tela é desenhado

var ruido := FastNoiseLite.new()
var caixas: Array[AABB] = []
var troncos := []                # Vector3(x, z, raio)
var lugares_loot: Array[Vector3] = []
var alturas := PackedFloat32Array()
var mapa: ImageTexture
var rng := RandomNumberGenerator.new()
var _lotes := {}                 # [pedaço, textura] -> vértices juntados
var _grade := {}                 # célula -> caixas
var _grade_t := {}               # célula -> troncos
var _bases := {}
var _mats := {}
var _tex := {}


func _plano(x: float, z: float) -> float:  # 0 dentro de vila, 1 longe
	var menor := 1.0
	for v in VILAS:
		menor = minf(menor, clampf((Vector2(x, z).distance_to(v[0]) - v[1]) / 20.0, 0.0, 1.0))
	return menor


func _bruta(x: float, z: float) -> float:
	var d := Vector2(x, z).length() / (LADO * 0.5)
	var h := 3.2 + ruido.get_noise_2d(x, z) * 9.0
	for v in VILAS:
		var k := clampf((Vector2(x, z).distance_to(v[0]) - v[1]) / 20.0, 0.0, 1.0)
		h = lerpf(v[2], h, smoothstep(0.0, 1.0, k))
	for r in RUAS:  # rua passa num terreno suave
		var dr := Geometry2D.get_closest_point_to_segment(Vector2(x, z), VILAS[r[0]][0], VILAS[r[1]][0]).distance_to(Vector2(x, z))
		h = lerpf(3.0, h, smoothstep(0.0, 1.0, clampf((dr - 5.0) / 14.0, 0.0, 1.0)))
	return lerpf(h, -5.0, smoothstep(0.82, 1.02, d))


func na_rua(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for r in RUAS:
		if Geometry2D.get_closest_point_to_segment(q, VILAS[r[0]][0], VILAS[r[1]][0]).distance_to(q) < 4.6:
			return true
	return false


func altura(x: float, z: float) -> float:
	var passo := LADO / N
	var fx := clampf((x + LADO / 2) / passo, 0.0, N - 0.001)
	var fz := clampf((z + LADO / 2) / passo, 0.0, N - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var a := alturas[j * (N + 1) + i]
	var b := alturas[j * (N + 1) + i + 1]
	var c := alturas[(j + 1) * (N + 1) + i]
	var d := alturas[(j + 1) * (N + 1) + i + 1]
	if u + v <= 1.0:
		return a + (b - a) * u + (c - a) * v
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func criar(semente: int) -> void:
	for f in get_children():
		f.queue_free()
	caixas.clear()
	troncos.clear()
	_grade.clear()
	_grade_t.clear()
	lugares_loot.clear()
	_lotes.clear()
	rng.seed = semente
	ruido.seed = 4   # o relevo e as cidades são sempre os mesmos, como um mapa de verdade
	ruido.frequency = 0.011
	alturas.resize((N + 1) * (N + 1))
	for j in N + 1:
		for i in N + 1:
			alturas[j * (N + 1) + i] = _bruta(i * LADO / N - LADO / 2, j * LADO / N - LADO / 2)
	if _tex.is_empty():
		_texturas()
	_relevo()
	_agua()
	_ruas()
	for v in VILAS:
		_praca(v)
		call("_" + v[4], v[0])
	_beira_das_ruas()
	_natureza()
	_desenhar_lotes()
	_mapa()
	while lugares_loot.size() > 170:
		lugares_loot.remove_at(rng.randi() % lugares_loot.size())


# ---------- texturas desenhadas no código ----------

func _textura(nome: String, f: Callable) -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v: float = f.call(x, y)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_tex[nome] = ImageTexture.create_from_image(img)


func _texturas() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var n := FastNoiseLite.new()
	n.frequency = 0.09
	_textura("liso", func(x, y): return 0.93 + n.get_noise_2d(x, y) * 0.09)
	_textura("tijolo", func(x, y):
		if y % 16 < 2 or (x + (16 if int(y / 16.0) % 2 else 0)) % 32 < 2:
			return 0.62
		return 0.93 + r.randf_range(-0.07, 0.07))
	_textura("madeira", func(x, y):
		if x % 16 < 2:
			return 0.6
		return 0.9 + n.get_noise_2d(x * 5.0, y * 0.6) * 0.14)
	_textura("chapa", func(x, _y): return 0.82 + sin(x * TAU / 10.0) * 0.16)
	_textura("chao", func(x, y): return 0.9 + n.get_noise_2d(x * 2.0, y * 2.0) * 0.1 + r.randf_range(-0.05, 0.05))


func _material(tex: String, cor: Color, escala := 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.albedo_texture = _tex[tex]
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(escala, escala, escala)
	m.roughness = 0.88
	return m


# ---------- chão ----------

func _cor_chao(h: float, x: float, z: float) -> Color:
	if h < 1.3:
		return Color("cdb783")
	if h > 9.0:
		return Color("7f7d72")
	var k := ruido.get_noise_2d(x * 4.0, z * 4.0)
	var mato := Color("46702f").lerp(Color("779446"), clampf(k * 1.4 + 0.5, 0.0, 1.0))
	for v in VILAS:
		var d: float = Vector2(x, z).distance_to(v[0])
		if d < v[1]:
			var base := Color("8d8a80") if v[4] in ["porto", "fabrica", "base"] else Color("8c8262")
			return base.lerp(mato, clampf(k * 2.0, 0.0, 0.5))
	return mato


func _relevo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passo := LADO / N
	for j in N + 1:
		for i in N + 1:
			var p := Vector3(i * passo - LADO / 2, alturas[j * (N + 1) + i], j * passo - LADO / 2)
			st.set_color(_cor_chao(p.y, p.x, p.z))
			st.add_vertex(p)
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for k in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(k)
	st.generate_normals()
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	var m := _material("chao", Color.WHITE, 0.25)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	no.material_override = m
	add_child(no)


func _agua() -> void:
	var no := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(1600, 1600)
	no.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.34, 0.5, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.2
	no.material_override = m
	no.position.y = 0.3
	add_child(no)


func _ruas() -> void:
	var asfalto := SurfaceTool.new()
	var faixa := SurfaceTool.new()
	var calcada := SurfaceTool.new()
	for st in [asfalto, faixa, calcada]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alto := 0.07
	for r in RUAS:
		var a: Vector2 = VILAS[r[0]][0]
		var b: Vector2 = VILAS[r[1]][0]
		var n := int(a.distance_to(b) / 3.0)
		var lado := (b - a).normalized().orthogonal()
		alto += 0.003   # cruzamentos sem piscar
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			_fita(asfalto, p, q, lado * 3.4, alto)
			for k in [-1.0, 1.0]:
				_fita(calcada, p + lado * 4.0 * k, q + lado * 4.0 * k, lado * 0.6, 0.05)
				_fita(faixa, p + lado * 3.0 * k, q + lado * 3.0 * k, lado * 0.09, alto + 0.04)
			if i % 3 == 0:
				_fita(faixa, p, q, lado * 0.12, alto + 0.04)
	for par in [[asfalto, "3d3f45"], [faixa, "e8c04a"], [calcada, "b9b5aa"]]:
		par[0].generate_normals()
		var no := MeshInstance3D.new()
		no.mesh = par[0].commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(par[1])
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		no.material_override = m
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(no)


func _fita(st: SurfaceTool, p: Vector2, q: Vector2, l: Vector2, sobe: float) -> void:
	var v := []
	for c in [p - l, p + l, q + l, q - l]:
		v.append(Vector3(c.x, altura(c.x, c.y) + sobe, c.y))
	for k in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(v[k])


# ---------- peças ----------

func _base_malha(tipo: String) -> Array:
	if not _bases.has(tipo):
		var m: PrimitiveMesh
		match tipo:
			"caixa": m = BoxMesh.new()
			"telhado": m = PrismMesh.new()
			"cilindro":
				var c := CylinderMesh.new()
				c.top_radius = 0.5
				c.bottom_radius = 0.5
				c.height = 1.0
				c.radial_segments = 10
				c.rings = 0
				m = c
			"cone":
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = 0.5
				c.height = 1.0
				c.radial_segments = 8
				c.rings = 0
				m = c
		_bases[tipo] = m.surface_get_arrays(0)
	return _bases[tipo]


# acrescenta uma peça à malha do pedaço onde ela está
func _peca(tipo: String, t: Transform3D, cor: Color, tex: String) -> void:
	var chave := [Vector2i(floori(t.origin.x / BLOCO), floori(t.origin.z / BLOCO)), tex]
	if not _lotes.has(chave):
		_lotes[chave] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
	var l: Array = _lotes[chave]
	var a := _base_malha(tipo)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var pos: PackedVector3Array = l[0]
	var nor: PackedVector3Array = l[1]
	var cores: PackedColorArray = l[2]
	var uvs: PackedVector2Array = l[3]
	var ind: PackedInt32Array = l[4]
	var base := pos.size()
	var giro := t.basis.inverse().transposed()
	var escala := 0.6 if tex == "tijolo" else 0.35
	for i in vs.size():
		var p := t * vs[i]
		var n := (giro * ns[i]).normalized()
		pos.append(p)
		nor.append(n)
		cores.append(cor)
		var an := n.abs()
		if an.y >= an.x and an.y >= an.z:
			uvs.append(Vector2(p.x, p.z) * escala)
		elif an.x >= an.z:
			uvs.append(Vector2(p.z, -p.y) * escala)
		else:
			uvs.append(Vector2(p.x, -p.y) * escala)
	for i in a[Mesh.ARRAY_INDEX]:
		ind.append(base + i)
	_lotes[chave] = [pos, nor, cores, uvs, ind]


func por_caixa(b: AABB) -> void:
	caixas.append(b)
	for x in range(floori(b.position.x / CEL), floori(b.end.x / CEL) + 1):
		for z in range(floori(b.position.z / CEL), floori(b.end.z / CEL) + 1):
			var c := Vector2i(x, z)
			if not _grade.has(c):
				_grade[c] = []
			_grade[c].append(b)


func tirar_caixa(b: AABB) -> void:
	caixas.erase(b)
	for x in range(floori(b.position.x / CEL), floori(b.end.x / CEL) + 1):
		for z in range(floori(b.position.z / CEL), floori(b.end.z / CEL) + 1):
			var c := Vector2i(x, z)
			if _grade.has(c):
				_grade[c].erase(b)


func _tronco(x: float, z: float, r: float) -> void:
	var t := Vector3(x, z, r)
	troncos.append(t)
	var c := Vector2i(floori(x / CEL), floori(z / CEL))
	if not _grade_t.has(c):
		_grade_t[c] = []
	_grade_t[c].append(t)


func _caixa(centro: Vector3, tam: Vector3, cor: Color, tex := "liso", solida := true) -> void:
	_peca("caixa", Transform3D(Basis.from_scale(tam), centro), cor, tex)
	if solida:
		por_caixa(AABB(centro - tam / 2, tam))


func _cil(centro: Vector3, diam: float, alto: float, cor: Color, tex := "liso", giro := Basis.IDENTITY, tipo := "cilindro") -> void:
	_peca(tipo, Transform3D(giro * Basis.from_scale(Vector3(diam, alto, diam)), centro), cor, tex)


# parede ao longo de um eixo, com porta e janelas emolduradas
func _parede(meio: Vector3, comp: float, ao_x: bool, alto: float, cor: Color, tex: String, vaos: Array) -> void:
	var trechos := []
	var ini := -comp / 2
	for v in vaos:  # [posição, largura, de, até]
		trechos.append([ini, v[0] - v[1] / 2, 0.0, alto])
		if v[2] > 0.0:
			trechos.append([v[0] - v[1] / 2, v[0] + v[1] / 2, 0.0, v[2]])
		if v[3] < alto:
			trechos.append([v[0] - v[1] / 2, v[0] + v[1] / 2, v[3], alto])
		ini = v[0] + v[1] / 2
		var moldura := Color("3c2b22")
		for s in [-1.0, 1.0]:
			var o: float = v[0] + s * v[1] / 2
			_caixa(meio + Vector3(o if ao_x else 0.0, (v[2] + v[3]) / 2, 0.0 if ao_x else o), Vector3(0.14 if ao_x else 0.4, v[3] - v[2], 0.4 if ao_x else 0.14), moldura, "liso", false)
		_caixa(meio + Vector3(v[0] if ao_x else 0.0, v[3], 0.0 if ao_x else v[0]), Vector3(v[1] + 0.14 if ao_x else 0.4, 0.14, 0.4 if ao_x else v[1] + 0.14), moldura, "liso", false)
	trechos.append([ini, comp / 2, 0.0, alto])
	for t in trechos:
		var l: float = t[1] - t[0]
		if l <= 0.05:
			continue
		var c: float = (t[0] + t[1]) / 2
		_caixa(meio + Vector3(c if ao_x else 0.0, (t[2] + t[3]) / 2, 0.0 if ao_x else c), Vector3(l if ao_x else 0.3, t[3] - t[2], 0.3 if ao_x else l), cor, tex)


func _casa(p: Vector2, lx: float, lz: float, cor: Color, porta: int, tex := "liso", andares := 1) -> void:
	var y := altura(p.x, p.y)
	var h := 3.2
	_caixa(Vector3(p.x, y + 0.04, p.y), Vector3(lx, 0.1, lz), Color("75604a"), "madeira", false)
	for a in andares:
		for lado in 4:
			var ao_x := lado < 2
			var comp := lx if ao_x else lz
			var desl := (lz if ao_x else lx) / 2 * (1 if lado % 2 == 0 else -1)
			var vaos := [[0.0, 1.9, 0.0, 2.4]] if lado == porta and a == 0 else [[-comp / 4, 1.3, 1.1, 2.3], [comp / 4, 1.3, 1.1, 2.3]]
			_parede(Vector3(p.x + (0.0 if ao_x else desl), y + a * h, p.y + (desl if ao_x else 0.0)), comp, ao_x, h, cor, tex, vaos)
		_caixa(Vector3(p.x, y + (a + 1) * h + 0.05, p.y), Vector3(lx + 0.5, 0.2, lz + 0.5), cor.darkened(0.35))
	_caixa(Vector3(p.x, y + 0.25, p.y - lz / 2 - 0.2), Vector3(lx + 0.4, 0.5, 0.1), cor.darkened(0.45), "tijolo", false)
	var topo := y + andares * h + 0.15
	var telhado := [Color("8d3f32"), Color("43505c"), Color("7a5a3a")][rng.randi() % 3] as Color
	_peca("telhado", Transform3D(Basis.from_scale(Vector3(lx + 1.0, 1.7, lz + 1.0)), Vector3(p.x, topo + 0.85, p.y)), telhado, "tijolo")
	# chaminé, toldo na porta e rodapé
	_caixa(Vector3(p.x + lx * 0.25, topo + 1.4, p.y), Vector3(0.55, 1.3, 0.55), Color("8a5446"), "tijolo", false)
	var frente: Vector2 = [Vector2(0, lz / 2), Vector2(0, -lz / 2), Vector2(lx / 2, 0), Vector2(-lx / 2, 0)][porta]
	var fora := frente.normalized()
	var larga := Vector3(2.8, 0.12, 1.3) if porta < 2 else Vector3(1.3, 0.12, 2.8)
	_caixa(Vector3(p.x + frente.x + fora.x * 0.65, y + 2.75, p.y + frente.y + fora.y * 0.65), larga, [Color("c4463a"), Color("2f7d8c"), Color("d9a02a")][rng.randi() % 3], "chapa", false)
	_caixa(Vector3(p.x + frente.x + fora.x * 0.5, y + 0.08, p.y + frente.y + fora.y * 0.5), Vector3(2.2, 0.12, 1.0) if porta < 2 else Vector3(1.0, 0.12, 2.2), Color("8f8b82"), "chao", false)
	for k in 1 + andares:
		lugares_loot.append(Vector3(p.x + rng.randf_range(-lx, lx) * 0.3, y + 0.1, p.y + rng.randf_range(-lz, lz) * 0.3))


func _galpao(p: Vector2, lx: float, lz: float, cor: Color) -> void:
	var y := altura(p.x, p.y)
	_caixa(Vector3(p.x, y + 0.04, p.y), Vector3(lx, 0.1, lz), Color("77787c"), "chao", false)
	for s in [-1.0, 1.0]:
		_parede(Vector3(p.x, y, p.y + s * lz / 2), lx, true, 6.0, cor, "chapa", [[0.0, 4.2, 0.0, 4.2]])
		_parede(Vector3(p.x + s * lx / 2, y, p.y), lz, false, 6.0, cor, "chapa", [[-lz / 4, 1.8, 1.2, 2.8], [lz / 4, 1.8, 0.0, 2.6]])
		_caixa(Vector3(p.x + s * lx / 2, y + 5.2, p.y), Vector3(0.45, 0.5, lz + 0.3), Color("d88a2c"), "liso", false)
	_caixa(Vector3(p.x, y + 6.15, p.y), Vector3(lx + 0.8, 0.3, lz + 0.8), Color("55606a"), "chapa")
	for k in 4:
		var q := Vector2(p.x + rng.randf_range(-lx, lx) * 0.32, p.y + rng.randf_range(-lz, lz) * 0.32)
		_caixa(Vector3(q.x, y + 0.6, q.y), Vector3(1.2, 1.2, 1.2), Color("9a7440"), "madeira")
		lugares_loot.append(Vector3(q.x + 1.1, y + 0.1, q.y))


func _conteiner(p: Vector2, ao_x: bool, pilha: int) -> void:
	var cores := [Color("b4452f"), Color("2e6fa3"), Color("3d7d55"), Color("c99a2e"), Color("8a8f98")]
	var y := altura(p.x, p.y)
	for k in pilha:
		var cor: Color = cores[rng.randi() % cores.size()]
		_caixa(Vector3(p.x, y + 1.3 + k * 2.6, p.y), Vector3(6.0 if ao_x else 2.4, 2.55, 2.4 if ao_x else 6.0), cor, "chapa")
		for s in [-1.0, 1.0]:
			_caixa(Vector3(p.x + (s * 3.0 if ao_x else 0.0), y + 1.3 + k * 2.6, p.y + (0.0 if ao_x else s * 3.0)), Vector3(0.12 if ao_x else 2.5, 2.65, 2.5 if ao_x else 0.12), cor.darkened(0.4), "liso", false)
	lugares_loot.append(Vector3(p.x + (0.0 if ao_x else 2.2), y + 0.1, p.y + (2.2 if ao_x else 0.0)))


func _enfeites(c: Vector2, r: float, quantos: int) -> void:
	for k in quantos:
		var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, r)
		var y := altura(p.x, p.y)
		if dentro_de_parede(Vector3(p.x, y, p.y), 1.4):
			continue
		match rng.randi() % 3:
			0: _caixa(Vector3(p.x, y + 0.55, p.y), Vector3(1.1, 1.1, 1.1), Color("9a7440"), "madeira")
			1: _caixa(Vector3(p.x, y + 0.6, p.y), Vector3(0.7, 1.2, 0.7), [Color("a8432f"), Color("2f5f86")][rng.randi() % 2], "chapa")
			2:  # sacos de areia
				_caixa(Vector3(p.x, y + 0.4, p.y), Vector3(2.4, 0.8, 0.7), Color("b3a278"), "tijolo")


# ---------- enfeites ----------

func _praca(v: Array) -> void:
	var c: Vector2 = v[0]
	var y := altura(c.x, c.y)
	if v[4] in ["cidade", "posto"]:
		_caixa(Vector3(c.x, y + 0.02, c.y), Vector3(v[1] * 1.5, 0.06, v[1] * 1.2), Color("a8a296"), "tijolo", false)
	elif v[4] in ["porto", "fabrica", "base"]:
		_caixa(Vector3(c.x, y + 0.02, c.y), Vector3(v[1] * 1.55, 0.06, v[1] * 1.45), Color("8b8c8e"), "chao", false)


func _carro(p: Vector2, ao_x: bool, cor: Color) -> void:
	var y := altura(p.x, p.y)
	var giro := Basis.IDENTITY if ao_x else Basis(Vector3.UP, PI / 2)
	var o := Vector3(p.x, y, p.y)
	var tam := Vector3(4.0, 0.7, 1.9)
	_peca("caixa", Transform3D(giro * Basis.from_scale(tam), o + Vector3(0, 0.75, 0)), cor, "liso")
	_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(2.1, 0.65, 1.8)), o + giro * Vector3(-0.25, 1.4, 0)), Color("23303f"), "liso")
	_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(1.7, 0.1, 1.86)), o + giro * Vector3(-0.25, 1.76, 0)), cor, "liso")
	for lx in [-1.3, 1.3]:
		for lz in [-0.95, 0.95]:
			_cil(o + giro * Vector3(lx, 0.42, lz), 0.84, 0.3, Color("17181b"), "liso", giro * Basis(Vector3.RIGHT, PI / 2))
			_cil(o + giro * Vector3(lx, 0.42, lz * 1.02), 0.36, 0.34, Color("b8bcc4"), "liso", giro * Basis(Vector3.RIGHT, PI / 2))
	for lz in [-0.6, 0.6]:
		_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(0.08, 0.18, 0.4)), o + giro * Vector3(2.01, 0.85, lz)), Color("fff1b0"), "liso")
		_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(0.08, 0.18, 0.35)), o + giro * Vector3(-2.01, 0.85, lz)), Color("d8342c"), "liso")
	var meia := Vector3(2.0, 0.9, 0.95) if ao_x else Vector3(0.95, 0.9, 2.0)
	por_caixa(AABB(o + Vector3(0, 0.9, 0) - meia, meia * 2.0))


func _poste(p: Vector2, para: Vector2) -> void:
	var y := altura(p.x, p.y)
	_cil(Vector3(p.x, y + 2.4, p.y), 0.18, 4.8, Color("2d333c"))
	var d := Vector3(para.x, 0, para.y)
	_caixa(Vector3(p.x, y + 4.75, p.y) + d * 0.55, Vector3(0.1 + absf(d.x) * 1.1, 0.1, 0.1 + absf(d.z) * 1.1), Color("2d333c"), "liso", false)
	_caixa(Vector3(p.x, y + 4.62, p.y) + d * 1.1, Vector3(0.42, 0.16, 0.42), Color("ffeaa0"), "liso", false)
	_tronco(p.x, p.y, 0.14)


func _banco(p: Vector2, ao_x: bool) -> void:
	var y := altura(p.x, p.y)
	var madeira := Color("8a5a32")
	_caixa(Vector3(p.x, y + 0.45, p.y), Vector3(2.0, 0.1, 0.55) if ao_x else Vector3(0.55, 0.1, 2.0), madeira, "madeira", false)
	_caixa(Vector3(p.x, y + 0.85, p.y) + (Vector3(0, 0, 0.26) if ao_x else Vector3(0.26, 0, 0)), Vector3(2.0, 0.45, 0.08) if ao_x else Vector3(0.08, 0.45, 2.0), madeira, "madeira", false)
	for k in [-0.85, 0.85]:
		_caixa(Vector3(p.x, y + 0.22, p.y) + (Vector3(k, 0, 0) if ao_x else Vector3(0, 0, k)), Vector3(0.12, 0.44, 0.5) if ao_x else Vector3(0.5, 0.44, 0.12), Color("2d333c"), "liso", false)


func _cerca(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(a.distance_to(b) / 1.6))
	var ao_x := absf(a.x - b.x) > absf(a.y - b.y)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_caixa(Vector3(p.x, altura(p.x, p.y) + 0.5, p.y), Vector3(0.14, 1.0, 0.14), Color("e7e0cf"), "madeira", false)
	var m := (a + b) / 2.0
	for h in [0.42, 0.78]:
		_caixa(Vector3(m.x, altura(m.x, m.y) + h, m.y), Vector3(a.distance_to(b) if ao_x else 0.07, 0.1, 0.07 if ao_x else a.distance_to(b)), Color("e7e0cf"), "madeira", false)


func _barraca(p: Vector2, cor: Color) -> void:
	var y := altura(p.x, p.y)
	_caixa(Vector3(p.x, y + 0.5, p.y), Vector3(2.6, 1.0, 1.2), Color("8a6a3c"), "madeira")
	for sx in [-1.25, 1.25]:
		for sz in [-0.55, 0.55]:
			_caixa(Vector3(p.x + sx, y + 1.45, p.y + sz), Vector3(0.1, 1.9, 0.1), Color("5a4128"), "madeira", false)
	for k in 6:
		_caixa(Vector3(p.x - 1.25 + k * 0.5, y + 2.45, p.y), Vector3(0.5, 0.12, 1.9), cor if k % 2 == 0 else Color("f3efe4"), "liso", false)
	for k in 5:
		_cil(Vector3(p.x - 0.9 + k * 0.45, y + 1.12, p.y), 0.26, 0.24, [Color("e0682a"), Color("c93a32"), Color("7aa83a")][k % 3])
	lugares_loot.append(Vector3(p.x, y + 0.1, p.y + 1.6))


func _canteiro(p: Vector2, r: float) -> void:
	var y := altura(p.x, p.y)
	_caixa(Vector3(p.x, y + 0.2, p.y), Vector3(r, 0.4, r), Color("b9b4a8"), "tijolo")
	_caixa(Vector3(p.x, y + 0.43, p.y), Vector3(r - 0.3, 0.08, r - 0.3), Color("5a3d28"), "chao", false)
	_cil(Vector3(p.x, y + 1.5, p.y), 0.35, 2.2, Color("6b4a30"), "madeira")
	_cil(Vector3(p.x, y + 3.2, p.y), r * 1.1, 1.9, Color("3f7f35"), "chao", Basis.IDENTITY, "cone")
	_cil(Vector3(p.x, y + 4.1, p.y), r * 0.8, 1.5, Color("4f9440"), "chao", Basis.IDENTITY, "cone")
	for k in 8:
		var q := p + Vector2.from_angle(k * TAU / 8.0) * (r * 0.32)
		_caixa(Vector3(q.x, y + 0.58, q.y), Vector3(0.14, 0.14, 0.14), [Color("ff5d73"), Color("ffd23f"), Color("f4f4f4")][k % 3], "liso", false)


func _caixa_dagua(p: Vector2) -> void:
	var y := altura(p.x, p.y)
	for sx in [-1.4, 1.4]:
		for sz in [-1.4, 1.4]:
			_caixa(Vector3(p.x + sx, y + 3.5, p.y + sz), Vector3(0.28, 7.0, 0.28), Color("565d66"))
	_cil(Vector3(p.x, y + 8.2, p.y), 4.2, 2.6, Color("2f7d9c"), "chapa")
	_cil(Vector3(p.x, y + 10.1, p.y), 4.5, 1.2, Color("d9d4c6"), "chapa", Basis.IDENTITY, "cone")


func _torre(p: Vector2) -> void:
	var y := altura(p.x, p.y)
	for sx in [-1.3, 1.3]:
		for sz in [-1.3, 1.3]:
			_caixa(Vector3(p.x + sx, y + 3.0, p.y + sz), Vector3(0.25, 6.0, 0.25), Color("5b4630"), "madeira")
	_caixa(Vector3(p.x, y + 6.05, p.y), Vector3(3.4, 0.2, 3.4), Color("7a5c3a"), "madeira")
	for s in [-1.6, 1.6]:
		_caixa(Vector3(p.x + s, y + 6.6, p.y), Vector3(0.12, 0.9, 3.3), Color("68735a"), "chapa", false)
		_caixa(Vector3(p.x, y + 6.6, p.y + s), Vector3(3.3, 0.9, 0.12), Color("68735a"), "chapa", false)
	_peca("telhado", Transform3D(Basis.from_scale(Vector3(4.0, 1.2, 4.0)), Vector3(p.x, y + 8.7, p.y)), Color("43505c"), "chapa")
	for sx in [-1.55, 1.55]:
		_caixa(Vector3(p.x + sx, y + 7.6, p.y), Vector3(0.12, 1.2, 0.12), Color("5b4630"), "madeira", false)


func _beira_das_ruas() -> void:
	for r in RUAS:
		var a: Vector2 = VILAS[r[0]][0]
		var b: Vector2 = VILAS[r[1]][0]
		var lado := (b - a).normalized().orthogonal()
		var d: float = VILAS[r[0]][1] + 6.0
		var fim: float = a.distance_to(b) - VILAS[r[1]][1] - 4.0
		var k := 0
		while d < fim:
			var k2 := 1.0 if k % 2 == 0 else -1.0
			var p := a + (b - a).normalized() * d + lado * 4.9 * k2
			if not dentro_de_parede(Vector3(p.x, altura(p.x, p.y), p.y), 0.8):
				_poste(p, -lado * k2)
			if k % 5 == 3:
				var q := a + (b - a).normalized() * (d + 8.0) - lado * 1.6 * k2
				_carro(q, absf(b.x - a.x) > absf(b.y - a.y), [Color("c4463a"), Color("2e6fa3"), Color("d9a02a"), Color("e8e8e8"), Color("3d7d55")][rng.randi() % 5])
			d += 17.0
			k += 1


# ---------- lugares ----------

func _cidade(c: Vector2) -> void:
	var cores := [Color("e0c597"), Color("c2664c"), Color("77a3bb"), Color("e6e0d0"), Color("9dad76"), Color("d99a55")]
	for i in [-2, -1, 1, 2]:
		for s in [-1, 1]:
			var p := c + Vector2(i * 11.5, s * 15.0)
			_casa(p, 8.0, 8.0, cores[rng.randi() % 6], 1 if s < 0 else 0, ["liso", "tijolo"][absi(i) % 2], 2 if absi(i) == 1 else 1)
	# chafariz
	var y := altura(c.x, c.y)
	_cil(Vector3(c.x, y + 0.4, c.y), 6.0, 0.8, Color("c5bfb0"), "tijolo")
	_cil(Vector3(c.x, y + 0.82, c.y), 5.2, 0.06, Color("3fb4e0"))
	_cil(Vector3(c.x, y + 1.6, c.y), 0.8, 1.9, Color("d8d2c2"), "tijolo")
	_cil(Vector3(c.x, y + 2.6, c.y), 2.2, 0.3, Color("c5bfb0"), "tijolo")
	_cil(Vector3(c.x, y + 3.0, c.y), 0.35, 0.8, Color("9fe0ff"), "liso", Basis.IDENTITY, "cone")
	por_caixa(AABB(Vector3(c.x - 2.6, y, c.y - 2.6), Vector3(5.2, 1.1, 5.2)))
	for s in [-1.0, 1.0]:
		_banco(c + Vector2(s * 6.0, 0), false)
		_banco(c + Vector2(0, s * 5.5), true)
		_canteiro(c + Vector2(s * 11.0, 0), 2.6)
		_canteiro(c + Vector2(s * 23.0, 0), 2.6)
		for k in [-1.0, 1.0]:
			_poste(c + Vector2(s * 6.5, k * 6.5), Vector2(-s, 0))
		_barraca(c + Vector2(s * 17.0, -3.0), Color("c4463a") if s < 0 else Color("2f7d8c"))
		_carro(c + Vector2(s * 17.0, 4.5), true, Color("d9a02a") if s < 0 else Color("2e6fa3"))
	_caixa_dagua(c + Vector2(31, -6))
	_enfeites(c, 30.0, 8)


func _fazenda(c: Vector2) -> void:
	# celeiro vermelho, silo, plantação em fileiras e cercado
	_galpao(c + Vector2(-12, -10), 13.0, 11.0, Color("a83a30"))
	var y := altura(c.x - 12, c.y - 10)
	_peca("telhado", Transform3D(Basis.from_scale(Vector3(14.5, 3.0, 12.5)), Vector3(c.x - 12, y + 7.8, c.y - 10)), Color("e9e2d0"), "chapa")
	_cil(Vector3(c.x + 2, y + 4.5, c.y - 17), 5.0, 9.0, Color("c9ced4"), "chapa")
	_cil(Vector3(c.x + 2, y + 10.0, c.y - 17), 5.2, 2.0, Color("a83a30"), "chapa", Basis.IDENTITY, "cone")
	por_caixa(AABB(Vector3(c.x - 0.3, y, c.y - 19.3), Vector3(4.6, 9.0, 4.6)))
	_casa(c + Vector2(15, -8), 9.0, 8.0, Color("e6e0d0"), 0, "madeira")
	for fila in 7:
		var z := c.y + 5.0 + fila * 2.6
		_caixa(Vector3(c.x - 4, altura(c.x - 4, z) + 0.05, z), Vector3(30.0, 0.1, 1.2), Color("6e4a2c"), "chao", false)
		for k in 20:
			var x := c.x - 18.0 + k * 1.5
			var chao := altura(x, z)
			_cil(Vector3(x, chao + 0.55, z), 0.1, 0.9, Color("5f8a2f"))
			_cil(Vector3(x, chao + 1.1, z), 0.55, 0.14, Color("f2c42b"), "liso", Basis(Vector3.RIGHT, 1.1))
	_cerca(c + Vector2(-21, 3), c + Vector2(13, 3))
	_cerca(c + Vector2(-21, 23), c + Vector2(13, 23))
	_cerca(c + Vector2(-21, 3), c + Vector2(-21, 23))
	for k in 5:  # fardos de feno
		var p := c + Vector2(17 + (k % 2) * 2.4, 6 + k * 2.8)
		_cil(Vector3(p.x, altura(p.x, p.y) + 0.8, p.y), 1.6, 1.8, Color("d9b654"), "chao", Basis(Vector3.RIGHT, PI / 2))
		por_caixa(AABB(Vector3(p.x - 0.75, altura(p.x, p.y), p.y - 0.85), Vector3(1.5, 1.5, 1.7)))
	_carro(c + Vector2(6, -3), true, Color("3d7d55"))
	_caixa_dagua(c + Vector2(22, -20))
	_enfeites(c, 26.0, 8)


func _posto(c: Vector2) -> void:
	var y := altura(c.x, c.y)
	# cobertura das bombas
	for sx in [-6.0, 6.0]:
		for sz in [-2.5, 2.5]:
			_caixa(Vector3(c.x + sx, y + 2.4, c.y + sz), Vector3(0.45, 4.8, 0.45), Color("d9d9de"))
	_caixa(Vector3(c.x, y + 5.0, c.y), Vector3(15.0, 0.55, 8.0), Color("e8e8ec"), "chapa")
	_caixa(Vector3(c.x, y + 5.0, c.y), Vector3(15.2, 0.22, 8.2), Color("1f9e8a"), "liso", false)
	for sx in [-3.0, 3.0]:
		_caixa(Vector3(c.x + sx, y + 0.9, c.y), Vector3(0.9, 1.8, 0.6), Color("1f9e8a"), "chapa")
		_caixa(Vector3(c.x + sx, y + 1.45, c.y + 0.32), Vector3(0.6, 0.4, 0.05), Color("151a22"), "liso", false)
	_carro(c + Vector2(-3, 2.6), true, Color("c4463a"))
	_casa(c + Vector2(0, -14), 14.0, 9.0, Color("e6e0d0"), 0, "tijolo")
	_casa(c + Vector2(-17, 8), 8.0, 8.0, Color("77a3bb"), 2)
	_casa(c + Vector2(17, 8), 8.0, 8.0, Color("d99a55"), 3, "tijolo", 2)
	_torre(c + Vector2(18, -15))
	_barraca(c + Vector2(-16, -10), Color("d9a02a"))
	for s in [-1.0, 1.0]:
		_poste(c + Vector2(s * 11.0, 8), Vector2(-s, 0))
		_canteiro(c + Vector2(s * 6.0, 14), 2.4)
	_enfeites(c, 26.0, 12)


func _porto(c: Vector2) -> void:
	for i in 4:
		for j in 3:
			if rng.randf() < 0.8:
				_conteiner(c + Vector2(-22 + i * 9.0, -20 + j * 9.0), (i + j) % 2 == 0, 1 + int(rng.randf() < 0.35))
	_galpao(c + Vector2(17, 14), 14.0, 16.0, Color("8d99a6"))
	_casa(c + Vector2(-16, 18), 9.0, 7.0, Color("a9b4bd"), 1, "chapa")
	# guindaste amarelo
	var y := altura(c.x, c.y)
	for sx in [-27.0, -21.0]:
		_caixa(Vector3(c.x + sx, y + 7.0, c.y - 27), Vector3(0.7, 14.0, 0.7), Color("e8b020"), "chapa")
	_caixa(Vector3(c.x - 16, y + 14.4, c.y - 27), Vector3(24.0, 0.8, 0.9), Color("e8b020"), "chapa", false)
	_caixa(Vector3(c.x - 24, y + 13.2, c.y - 27), Vector3(3.0, 1.8, 2.0), Color("2d333c"), "chapa", false)
	_caixa(Vector3(c.x - 8, y + 10.0, c.y - 27), Vector3(0.1, 8.0, 0.1), Color("20232a"), "liso", false)
	_caixa(Vector3(c.x - 8, y + 5.6, c.y - 27), Vector3(3.0, 1.2, 1.4), Color("b4452f"), "chapa", false)
	_carro(c + Vector2(-24, 4), false, Color("e8e8e8"))
	_enfeites(c, 30.0, 14)


func _fabrica(c: Vector2) -> void:
	_galpao(c + Vector2(-13, -8), 16.0, 20.0, Color("9a8f7e"))
	_galpao(c + Vector2(13, 6), 14.0, 18.0, Color("76848f"))
	for k in 2:  # chaminés
		var p := c + Vector2(8 + k * 7, -18)
		var y := altura(p.x, p.y)
		for a in 8:
			_caixa(Vector3(p.x, y + 1.0 + a * 2.0, p.y), Vector3(2.4 - a * 0.1, 2.0, 2.4 - a * 0.1), Color("e3e0d8") if a % 2 == 0 else Color("b5412f"), "tijolo")
	_conteiner(c + Vector2(-14, 18), true, 1)
	_conteiner(c + Vector2(2, 24), true, 2)
	var yf := altura(c.x, c.y)
	for k in 3:  # tanques e canos
		var q := c + Vector2(24, -8 + k * 8)
		_cil(Vector3(q.x, yf + 2.2, q.y), 5.0, 4.4, Color("b9c2c9"), "chapa")
		_cil(Vector3(q.x, yf + 4.9, q.y), 5.2, 1.0, Color("8a939c"), "chapa", Basis.IDENTITY, "cone")
		por_caixa(AABB(Vector3(q.x - 2.2, yf, q.y - 2.2), Vector3(4.4, 4.4, 4.4)))
	_cil(Vector3(c.x + 21, yf + 3.4, c.y), 0.55, 18.0, Color("d9a02a"), "liso", Basis(Vector3.RIGHT, PI / 2))
	_carro(c + Vector2(-2, 14), true, Color("d9a02a"))
	_enfeites(c, 28.0, 16)


func _praia(c: Vector2) -> void:
	var cores := [Color("9c7552"), Color("7fa39c"), Color("c4a374"), Color("8c6a8a")]
	for k in 7:
		var p := c + Vector2.from_angle(k * TAU / 7.0) * 19.0
		_casa(p, 7.0, 6.5, cores[k % 4], 0 if p.y < c.y else 1, "madeira")
	# píer, barcos e guarda-sóis
	var fora := c.normalized()
	var mar := c
	while altura(mar.x, mar.y) > 0.4 and mar.length() < 200.0:
		mar += fora * 2.0
	var giro := Basis(Vector3.UP, atan2(fora.x, fora.y))
	for k in 12:
		var q := mar + fora * (k * 1.9 - 6.0)
		_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(3.0, 0.2, 1.75)), Vector3(q.x, 0.95, q.y)), Color("9a7048"), "madeira")
		if k % 3 == 0:
			for s in [-1.4, 1.4]:
				var e: Vector3 = Vector3(q.x, 0.2, q.y) + giro * Vector3(s, 0, 0)
				_cil(e, 0.3, 2.4, Color("5b4028"), "madeira")
	for s in [-1.0, 1.0]:
		var b: Vector3 = Vector3(mar.x, 0.45, mar.y) + giro * Vector3(s * 5.0, 0, 8.0)
		_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(2.0, 0.7, 4.6)), b), Color("c4463a") if s < 0 else Color("2e6fa3"), "madeira")
		_peca("caixa", Transform3D(giro * Basis.from_scale(Vector3(1.5, 0.2, 4.0)), b + Vector3(0, 0.42, 0)), Color("e6e0d0"), "madeira")
	for k in 4:
		var g := c + fora.rotated(k * 0.45 - 0.7) * 27.0
		var yg := altura(g.x, g.y)
		_cil(Vector3(g.x, yg + 1.6, g.y), 0.1, 3.2, Color("e8e8e8"))
		_cil(Vector3(g.x, yg + 3.3, g.y), 2.4, 0.5, [Color("ff5d73"), Color("2fb8c9"), Color("ffd23f")][k % 3], "liso", Basis.IDENTITY, "cone")
	_barraca(c, Color("2fb8c9"))
	for x in range(-8, 9, 4):
		_caixa(Vector3(c.x + x, altura(c.x + x, c.y + 4) + 0.6, c.y + 4), Vector3(0.25, 1.2, 0.25), Color("6b4d33"), "madeira", false)
	_enfeites(c, 26.0, 10)


func _base(c: Vector2) -> void:
	_galpao(c + Vector2(-15, -12), 15.0, 14.0, Color("68735a"))
	_galpao(c + Vector2(15, -12), 15.0, 14.0, Color("68735a"))
	_casa(c + Vector2(-16, 14), 10.0, 8.0, Color("87896f"), 1, "tijolo", 2)
	for k in 5:
		_caixa(Vector3(c.x - 8 + k * 6, altura(c.x, c.y + 6) + 0.09, c.y + 6), Vector3(3.5, 0.04, 0.5), Color("e6e6e6"), "liso", false)
	_conteiner(c + Vector2(14, 14), false, 2)
	_conteiner(c + Vector2(20, 14), false, 1)
	_torre(c + Vector2(-27, -2))
	_torre(c + Vector2(27, -2))
	_cerca(c + Vector2(-28, 24), c + Vector2(28, 24))
	_cerca(c + Vector2(-28, -24), c + Vector2(28, -24))
	# avião parado no pátio
	var yb := altura(c.x + 2, c.y + 1)
	var av := Vector3(c.x + 2, yb + 1.9, c.y + 1)
	_cil(av, 2.2, 11.0, Color("7f8a76"), "chapa", Basis(Vector3.BACK, PI / 2))
	_cil(av + Vector3(6.3, 0, 0), 2.2, 1.6, Color("d9d4c6"), "chapa", Basis(Vector3.BACK, -PI / 2), "cone")
	_caixa(av + Vector3(0.5, 0.5, 0), Vector3(2.4, 0.22, 13.0), Color("6b7563"), "chapa", false)
	_caixa(av + Vector3(-5.2, 1.6, 0), Vector3(1.4, 2.4, 0.22), Color("e8902a"), "chapa", false)
	_caixa(av + Vector3(-5.2, 0.6, 0), Vector3(1.2, 0.18, 4.6), Color("6b7563"), "chapa", false)
	for o in [Vector3(3.5, -1.4, 0), Vector3(-0.5, -1.4, 1.4), Vector3(-0.5, -1.4, -1.4)]:
		_cil(av + o, 1.0, 0.4, Color("17181b"), "liso", Basis(Vector3.RIGHT, PI / 2))
	por_caixa(AABB(av - Vector3(5.5, 1.9, 1.1), Vector3(11.0, 3.0, 2.2)))
	_enfeites(c, 28.0, 16)


func _farol(c: Vector2) -> void:
	var y := altura(c.x, c.y)
	for a in 9:
		var l := 4.2 - a * 0.22
		_caixa(Vector3(c.x, y + 1.1 + a * 2.2, c.y), Vector3(l, 2.2, l), Color("e8e4da") if a % 2 == 0 else Color("b8402f"), "tijolo")
	_caixa(Vector3(c.x, y + 20.6, c.y), Vector3(3.2, 0.4, 3.2), Color("30343c"))
	_caixa(Vector3(c.x, y + 21.6, c.y), Vector3(1.4, 1.6, 1.4), Color("ffe27a"), "liso", false)
	_casa(c + Vector2(-9, 4), 7.0, 7.0, Color("d5d0c2"), 0)
	_casa(c + Vector2(9, -4), 7.0, 7.0, Color("d5d0c2"), 1)
	_enfeites(c, 16.0, 8)


# ---------- natureza ----------

func _natureza() -> void:
	var pinheiros := []
	var palmeiras := []
	var pedras := []
	var mato := []
	var flores := []
	for k in 2600:
		var x := rng.randf_range(-LADO / 2, LADO / 2)
		var z := rng.randf_range(-LADO / 2, LADO / 2)
		var h := altura(x, z)
		if h < 0.9 or _plano(x, z) < 0.15 or dentro_de_parede(Vector3(x, h, z), 1.6):
			continue
		var rua := false
		for r in RUAS:
			rua = rua or Geometry2D.get_closest_point_to_segment(Vector2(x, z), VILAS[r[0]][0], VILAS[r[1]][0]).distance_to(Vector2(x, z)) < 6.0
		if rua:
			continue
		var e := rng.randf_range(0.8, 1.35)
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(e, e, e)), Vector3(x, h, z))
		if h < 2.0 and palmeiras.size() < 130:
			palmeiras.append(t)
			_tronco(x, z, 0.25 * e)
		elif k % 3 == 0 and h < 9.0 and pinheiros.size() < 330 and ruido.get_noise_2d(x * 2.0, z * 2.0) > -0.1:
			pinheiros.append(t)
			_tronco(x, z, 0.35 * e)
		elif k % 17 == 0 and pedras.size() < 100:
			var s := Vector3(rng.randf_range(1.2, 3.0), rng.randf_range(0.9, 2.0), rng.randf_range(1.2, 3.0))
			pedras.append(Transform3D(Basis.from_scale(s), Vector3(x, h + s.y * 0.25, z)))
			por_caixa(AABB(Vector3(x, h + s.y * 0.25, z) - s * 0.42, s * 0.84))
		elif h < 9.0 and h > 1.5:
			mato.append(t)
			for q in 3:  # moitas de capim e flores em volta
				var ox := x + rng.randf_range(-2.5, 2.5)
				var oz := z + rng.randf_range(-2.5, 2.5)
				var tq := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(ox, altura(ox, oz), oz))
				(flores if rng.randf() < 0.12 else mato).append(tq)
		if k % 31 == 0 and h < 9.0 and h > 1.3:
			lugares_loot.append(Vector3(x + 1.6, altura(x + 1.6, z) + 0.1, z))
	var casca := _material("madeira", Color("6b4a30"), 1.0)
	_multi(_cilindro(0.32, 0.18, 3.4, 8), casca, pinheiros, Vector3(0, 1.7, 0))
	for c in [[2.1, 2.3, 3.3, "2c5a2e"], [1.6, 2.1, 4.5, "356b35"], [1.0, 1.8, 5.6, "417c3c"]]:
		_multi(_cilindro(c[0], 0.0, c[1], 9), _material("chao", Color(c[3]), 0.8), pinheiros, Vector3(0, c[2], 0))
	_multi(_cilindro(0.26, 0.14, 5.6, 7), casca, palmeiras, Vector3(0, 2.8, 0))
	for a in 6:
		var folha := BoxMesh.new()
		folha.size = Vector3(0.55, 0.06, 2.7)
		var gira := Basis(Vector3.UP, a * TAU / 6.0) * Basis(Vector3.RIGHT, 0.38)
		var lista := []
		for t in palmeiras:
			lista.append(t * Transform3D(gira, Vector3(0, 5.5, 0) + gira * Vector3(0, 0, 1.25)))
		_multi(folha, _material("chao", Color("3f8a35"), 1.0), lista, Vector3.ZERO)
	var pedra := SphereMesh.new()
	pedra.radius = 0.55
	pedra.height = 1.1
	pedra.radial_segments = 8
	pedra.rings = 4
	_multi(pedra, _material("chao", Color("77797d"), 0.6), pedras, Vector3.ZERO)
	var tufo := _cilindro(0.3, 0.0, 0.45, 5)
	_multi(tufo, _material("chao", Color("5d8a37"), 1.0), mato, Vector3(0, 0.2, 0), 55.0)
	_multi(_cilindro(0.02, 0.16, 0.14, 6), _material("liso", Color("ffd23f"), 1.0), flores, Vector3(0, 0.42, 0), 45.0)


func _cilindro(base: float, topo: float, h: float, lados: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = base
	c.top_radius = topo
	c.height = h
	c.radial_segments = lados
	c.rings = 1
	return c


func _multi(malha: Mesh, material: Material, lista: Array, sobe: Vector3, ate_onde := 0.0) -> void:
	var blocos := {}
	var lado := BLOCO / 2.0 if ate_onde > 0.0 else BLOCO
	for t in lista:
		var c := Vector2i(floori(t.origin.x / lado), floori(t.origin.z / lado))
		if not blocos.has(c):
			blocos[c] = []
		blocos[c].append(t)
	for c in blocos:
		var meio := Vector3((c.x + 0.5) * lado, 0, (c.y + 0.5) * lado)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = malha
		m.instance_count = blocos[c].size()
		for i in blocos[c].size():
			var t: Transform3D = blocos[c][i]
			t.origin += t.basis * sobe - meio
			m.set_instance_transform(i, t)
		var no := MultiMeshInstance3D.new()
		no.multimesh = m
		no.material_override = material
		no.position = meio
		if ate_onde > 0.0:
			no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			no.visibility_range_end = ate_onde + lado * 0.7
		add_child(no)


func _desenhar_lotes() -> void:
	for chave in _lotes:
		var l: Array = _lotes[chave]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = l[0]
		a[Mesh.ARRAY_NORMAL] = l[1]
		a[Mesh.ARRAY_COLOR] = l[2]
		a[Mesh.ARRAY_TEX_UV] = l[3]
		a[Mesh.ARRAY_INDEX] = l[4]
		var malha := ArrayMesh.new()
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var no := MeshInstance3D.new()
		no.mesh = malha
		no.material_override = _material_cor(chave[1])
		add_child(no)
	_lotes.clear()


func _material_cor(tex: String) -> StandardMaterial3D:
	if not _mats.has(tex):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _tex[tex]
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.85
		_mats[tex] = m
	return _mats[tex]


func _mapa() -> void:
	var img := Image.create(160, 160, false, Image.FORMAT_RGB8)
	for j in 160:
		for i in 160:
			var x := (i + 0.5) / 160.0 * LADO - LADO / 2
			var z := (j + 0.5) / 160.0 * LADO - LADO / 2
			var h := altura(x, z)
			var cor := Color("1d5678") if h < 0.3 else _cor_chao(h, x, z)
			for r in RUAS:
				if Geometry2D.get_closest_point_to_segment(Vector2(x, z), VILAS[r[0]][0], VILAS[r[1]][0]).distance_to(Vector2(x, z)) < 3.0:
					cor = Color("55565c")
			img.set_pixel(i, j, cor)
	for b in caixas:
		if b.size.y > 1.5 and (b.size.x > 2.0 or b.size.z > 2.0):
			var a := (Vector2(b.position.x, b.position.z) / LADO + Vector2(0.5, 0.5)) * 160.0
			var t := (Vector2(b.size.x, b.size.z) / LADO * 160.0).ceil()
			img.fill_rect(Rect2i(Vector2i(a), Vector2i(t)), Color("d8cfc0"))
	mapa = ImageTexture.create_from_image(img)


func nome_do_lugar(p: Vector3) -> String:
	for v in VILAS:
		if Vector2(p.x, p.z).distance_to(v[0]) < v[1] + 6.0:
			return v[3]
	return ""


# ---------- colisão ----------

func dentro_de_parede(p: Vector3, r: float) -> bool:
	var corpo := AABB(p + Vector3(-r, 0.35, -r), Vector3(r * 2, 1.3, r * 2))
	for x in range(floori((p.x - r) / CEL), floori((p.x + r) / CEL) + 1):
		for z in range(floori((p.z - r) / CEL), floori((p.z + r) / CEL) + 1):
			for b in _grade.get(Vector2i(x, z), []):
				if b.intersects(corpo):
					return true
	return false


func bloqueado(p: Vector3, r: float) -> bool:
	for x in range(floori((p.x - r - 0.6) / CEL), floori((p.x + r + 0.6) / CEL) + 1):
		for z in range(floori((p.z - r - 0.6) / CEL), floori((p.z + r + 0.6) / CEL) + 1):
			for t in _grade_t.get(Vector2i(x, z), []):
				var dx: float = p.x - t.x
				var dz: float = p.z - t.y
				if dx * dx + dz * dz < (r + t.z) * (r + t.z):
					return true
	return dentro_de_parede(p, r)


func alcance(de: Vector3, dir: Vector3, maximo: float) -> float:
	var melhor := maximo
	var fim := de + dir * maximo
	# anda só pelas células da grade que a linha atravessa
	var c := Vector2i(floori(de.x / CEL), floori(de.z / CEL))
	var passo := Vector2i(1 if dir.x > 0 else -1, 1 if dir.z > 0 else -1)
	var dx := CEL / maxf(absf(dir.x), 0.00001)
	var dz := CEL / maxf(absf(dir.z), 0.00001)
	var tx := ((c.x + (1 if dir.x > 0 else 0)) * CEL - de.x) / (dir.x if absf(dir.x) > 0.00001 else 0.00001)
	var tz := ((c.y + (1 if dir.z > 0 else 0)) * CEL - de.z) / (dir.z if absf(dir.z) > 0.00001 else 0.00001)
	tx = absf(tx)
	tz = absf(tz)
	var entrou := 0.0
	while entrou <= melhor:
		for b in _grade.get(c, []):
			var h = b.intersects_segment(de, fim)
			if h != null:
				melhor = minf(melhor, de.distance_to(h))
		if tx < tz:
			entrou = tx
			tx += dx
			c.x += passo.x
		else:
			entrou = tz
			tz += dz
			c.y += passo.y
	var t := 1.0
	while t < melhor:
		var p := de + dir * t
		if p.y < altura(p.x, p.z):
			return t
		t += 1.5
	return melhor
