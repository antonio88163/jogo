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
]
const RUAS := [[0, 1], [0, 2], [0, 3], [0, 4], [1, 3], [2, 4]]

var ruido := FastNoiseLite.new()
var caixas: Array[AABB] = []
var troncos := []                # Vector3(x, z, raio)
var lugares_loot: Array[Vector3] = []
var alturas := PackedFloat32Array()
var mapa: ImageTexture
var rng := RandomNumberGenerator.new()
var _lotes := {}                 # [textura, cor] -> transformações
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
		call("_" + v[4], v[0])
	_natureza()
	_desenhar_lotes()
	_mapa()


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
	for r in RUAS:
		var a: Vector2 = VILAS[r[0]][0]
		var b: Vector2 = VILAS[r[1]][0]
		var st := SurfaceTool.new()
		var faixa := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		faixa.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := int(a.distance_to(b) / 3.0)
		var lado := (b - a).normalized().orthogonal()
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			_fita(st, p, q, lado * 3.2, 0.07)
			if i % 3 == 0:
				_fita(faixa, p, q, lado * 0.12, 0.1)
		for par in [[st, _material("chao", Color("45464b"))], [faixa, _material("liso", Color("d9b13c"))]]:
			par[0].generate_normals()
			var no := MeshInstance3D.new()
			no.mesh = par[0].commit()
			par[1].cull_mode = BaseMaterial3D.CULL_DISABLED
			no.material_override = par[1]
			add_child(no)


func _fita(st: SurfaceTool, p: Vector2, q: Vector2, l: Vector2, sobe: float) -> void:
	var v := []
	for c in [p - l, p + l, q + l, q - l]:
		v.append(Vector3(c.x, altura(c.x, c.y) + sobe, c.y))
	for k in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(v[k])


# ---------- peças ----------

func _caixa(centro: Vector3, tam: Vector3, cor: Color, tex := "liso", solida := true) -> void:
	var chave := [tex, cor]
	if not _lotes.has(chave):
		_lotes[chave] = []
	_lotes[chave].append(Transform3D(Basis.from_scale(tam), centro))
	if solida:
		caixas.append(AABB(centro - tam / 2, tam))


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
	var chave := ["telhado", telhado]
	if not _lotes.has(chave):
		_lotes[chave] = []
	_lotes[chave].append(Transform3D(Basis.from_scale(Vector3(lx + 1.0, 1.6, lz + 1.0)), Vector3(p.x, topo + 0.8, p.y)))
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
		match rng.randi() % 4:
			0: _caixa(Vector3(p.x, y + 0.55, p.y), Vector3(1.1, 1.1, 1.1), Color("9a7440"), "madeira")
			1: _caixa(Vector3(p.x, y + 0.6, p.y), Vector3(0.7, 1.2, 0.7), [Color("a8432f"), Color("2f5f86")][rng.randi() % 2], "chapa")
			2:  # sacos de areia
				_caixa(Vector3(p.x, y + 0.4, p.y), Vector3(2.4, 0.8, 0.7), Color("b3a278"), "tijolo")
			3:  # poste
				_caixa(Vector3(p.x, y + 2.3, p.y), Vector3(0.18, 4.6, 0.18), Color("333941"))
				_caixa(Vector3(p.x + 0.4, y + 4.55, p.y), Vector3(1.0, 0.14, 0.3), Color("333941"), "liso", false)


# ---------- lugares ----------

func _cidade(c: Vector2) -> void:
	var cores := [Color("cdb58c"), Color("b05a43"), Color("6f93a8"), Color("d5d0c2"), Color("8f9d6c")]
	for i in [-2, -1, 1, 2]:
		for s in [-1, 1]:
			_casa(c + Vector2(i * 11.0, s * 13.0), 8.0, 8.0, cores[rng.randi() % 5], 1 if s < 0 else 0, ["liso", "tijolo"][absi(i) % 2], 2 if absi(i) == 1 else 1)
	# chafariz no meio da praça
	var y := altura(c.x, c.y)
	_caixa(Vector3(c.x, y + 0.45, c.y), Vector3(5.0, 0.9, 5.0), Color("b9b4a8"), "tijolo")
	_caixa(Vector3(c.x, y + 2.0, c.y), Vector3(0.9, 2.4, 0.9), Color("cfcabd"), "tijolo")
	_enfeites(c, 30.0, 18)


func _porto(c: Vector2) -> void:
	for i in 4:
		for j in 3:
			if rng.randf() < 0.8:
				_conteiner(c + Vector2(-22 + i * 9.0, -20 + j * 9.0), (i + j) % 2 == 0, 1 + int(rng.randf() < 0.35))
	_galpao(c + Vector2(17, 14), 14.0, 16.0, Color("8d99a6"))
	_casa(c + Vector2(-16, 18), 9.0, 7.0, Color("a9b4bd"), 1, "chapa")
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
	_enfeites(c, 28.0, 16)


func _praia(c: Vector2) -> void:
	var cores := [Color("9c7552"), Color("7fa39c"), Color("c4a374"), Color("8c6a8a")]
	for k in 7:
		var p := c + Vector2.from_angle(k * TAU / 7.0) * 19.0
		_casa(p, 7.0, 6.5, cores[k % 4], 0 if p.y < c.y else 1, "madeira")
	for x in range(-8, 9, 4):
		_caixa(Vector3(c.x + x, altura(c.x + x, c.y) + 0.6, c.y), Vector3(0.25, 1.2, 0.25), Color("6b4d33"), "madeira", false)
	_enfeites(c, 26.0, 10)


func _base(c: Vector2) -> void:
	_galpao(c + Vector2(-15, -12), 15.0, 14.0, Color("68735a"))
	_galpao(c + Vector2(15, -12), 15.0, 14.0, Color("68735a"))
	_casa(c + Vector2(-16, 14), 10.0, 8.0, Color("87896f"), 1, "tijolo", 2)
	for k in 5:
		_caixa(Vector3(c.x - 8 + k * 6, altura(c.x, c.y + 6) + 0.09, c.y + 6), Vector3(3.5, 0.04, 0.5), Color("e6e6e6"), "liso", false)
	_conteiner(c + Vector2(14, 14), false, 2)
	_conteiner(c + Vector2(20, 14), false, 1)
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
	for k in 2600:
		var x := rng.randf_range(-LADO / 2, LADO / 2)
		var z := rng.randf_range(-LADO / 2, LADO / 2)
		var h := altura(x, z)
		if h < 0.9 or _plano(x, z) < 0.15:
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
			troncos.append(Vector3(x, z, 0.25 * e))
		elif k % 3 == 0 and h < 9.0 and pinheiros.size() < 330 and ruido.get_noise_2d(x * 2.0, z * 2.0) > -0.1:
			pinheiros.append(t)
			troncos.append(Vector3(x, z, 0.35 * e))
		elif k % 17 == 0 and pedras.size() < 100:
			var s := Vector3(rng.randf_range(1.2, 3.0), rng.randf_range(0.9, 2.0), rng.randf_range(1.2, 3.0))
			pedras.append(Transform3D(Basis.from_scale(s), Vector3(x, h + s.y * 0.25, z)))
			caixas.append(AABB(Vector3(x, h + s.y * 0.25, z) - s * 0.42, s * 0.84))
		elif h < 9.0 and h > 1.5:
			mato.append(t)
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
	_multi(tufo, _material("chao", Color("5d8a37"), 1.0), mato, Vector3(0, 0.2, 0), 70.0)


func _cilindro(base: float, topo: float, h: float, lados: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = base
	c.top_radius = topo
	c.height = h
	c.radial_segments = lados
	c.rings = 1
	return c


func _multi(malha: Mesh, material: Material, lista: Array, sobe: Vector3, ate_onde := 0.0) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = malha
	m.instance_count = lista.size()
	for i in lista.size():
		var t: Transform3D = lista[i]
		if sobe != Vector3.ZERO:
			t.origin += t.basis * sobe
		m.set_instance_transform(i, t)
	var no := MultiMeshInstance3D.new()
	no.multimesh = m
	no.material_override = material
	if ate_onde > 0.0:
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(no)


func _desenhar_lotes() -> void:
	var cubo := BoxMesh.new()
	var telhado := PrismMesh.new()
	for chave in _lotes:
		if chave[0] == "telhado":
			_multi(telhado, _material("tijolo", chave[1], 0.6), _lotes[chave], Vector3.ZERO)
		else:
			_multi(cubo, _material(chave[0], chave[1]), _lotes[chave], Vector3.ZERO)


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
	for b in caixas:
		if b.intersects(corpo):
			return true
	return false


func bloqueado(p: Vector3, r: float) -> bool:
	for t in troncos:
		var dx: float = p.x - t.x
		var dz: float = p.z - t.y
		if dx * dx + dz * dz < (r + t.z) * (r + t.z):
			return true
	return dentro_de_parede(p, r)


func alcance(de: Vector3, dir: Vector3, maximo: float) -> float:
	var melhor := maximo
	var fim := de + dir * maximo
	for b in caixas:
		var h = b.intersects_segment(de, fim)
		if h != null:
			melhor = minf(melhor, de.distance_to(h))
	var t := 1.0
	while t < melhor:
		var p := de + dir * t
		if p.y < altura(p.x, p.z):
			return t
		t += 1.5
	return melhor
