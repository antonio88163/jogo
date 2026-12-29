# A ilha: relevo, casas, árvores, pedras e as colisões
extends Node3D

const LADO := 360.0          # tamanho do mapa
const N := 90                # divisões do relevo
const VILAS := [[Vector2(0, 0), 8, "Centro"], [Vector2(-90, -70), 5, "Porto"], [Vector2(95, -60), 5, "Serraria"],
	[Vector2(-70, 90), 5, "Fazenda"], [Vector2(85, 80), 5, "Base"]]

var ruido := FastNoiseLite.new()
var caixas: Array[AABB] = []     # paredes e caixotes (bala não passa)
var troncos := []                # Vector3(x, z, raio)
var lugares_loot: Array[Vector3] = []
var alturas := PackedFloat32Array()
var mapa: ImageTexture
var _lotes := {}                 # cor -> [transformações] de caixas
var rng := RandomNumberGenerator.new()


func _bruta(x: float, z: float) -> float:
	var d := Vector2(x, z).length() / (LADO * 0.5)
	var h := 3.0 + ruido.get_noise_2d(x, z) * 11.0
	for v in VILAS:  # terreno plano onde tem vila
		var k := clampf((Vector2(x, z).distance_to(v[0]) - 22.0) / 18.0, 0.0, 1.0)
		h = lerpf(3.0, h, k)
	return lerpf(h, -5.0, smoothstep(0.78, 1.0, d))


# altura do chão (a mesma da malha desenhada)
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
	ruido.seed = semente
	ruido.frequency = 0.012
	alturas.resize((N + 1) * (N + 1))
	for j in N + 1:
		for i in N + 1:
			alturas[j * (N + 1) + i] = _bruta(i * LADO / N - LADO / 2, j * LADO / N - LADO / 2)
	_relevo()
	_agua()
	for v in VILAS:
		_vila(v[0], v[1])
	_natureza()
	_desenhar_lotes()
	_mapa()


func _cor_chao(h: float, x: float, z: float) -> Color:
	if h < 1.2:
		return Color("d9c58c")
	if h > 8.0:
		return Color("8d8a80")
	for v in VILAS:
		if Vector2(x, z).distance_to(v[0]) < 24.0:
			return Color("9a8c66")
	var k := ruido.get_noise_2d(x * 4.0, z * 4.0)
	return Color("4f8a3a").lerp(Color("7aa844"), clampf(k + 0.5, 0.0, 1.0))


func _relevo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var passo := LADO / N
	for j in N:
		for i in N:
			var p := []
			for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				p.append(Vector3((i + q.x) * passo - LADO / 2, alturas[(j + q.y) * (N + 1) + i + q.x], (j + q.y) * passo - LADO / 2))
			for t in [[0, 1, 3], [1, 2, 3]]:
				var m: Vector3 = (p[t[0]] + p[t[1]] + p[t[2]]) / 3.0
				st.set_color(_cor_chao(m.y, m.x, m.z))
				for k in t:
					st.add_vertex(p[k])
	st.generate_normals()
	var no := MeshInstance3D.new()
	no.mesh = st.commit()
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.vertex_color_is_srgb = true
	mm.roughness = 1.0
	no.material_override = mm
	add_child(no)


func _agua() -> void:
	var no := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(1400, 1400)
	no.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.42, 0.66, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	no.material_override = m
	no.position.y = 0.3
	add_child(no)


func _caixa(centro: Vector3, tam: Vector3, cor: Color, solida := true) -> void:
	if not _lotes.has(cor):
		_lotes[cor] = []
	_lotes[cor].append(Transform3D(Basis.from_scale(tam), centro))
	if solida:
		caixas.append(AABB(centro - tam / 2, tam))


func _vila(c: Vector2, quantas: int) -> void:
	var cores := [Color("c9b08a"), Color("a8553f"), Color("6d8ca0"), Color("d8d2c4"), Color("8a9a6a")]
	var vagas := [Vector2(0, 0), Vector2(14, 0), Vector2(-14, 0), Vector2(0, 14), Vector2(0, -14), Vector2(14, 14), Vector2(-14, -14), Vector2(14, -14)]
	for k in quantas:
		_casa(c + vagas[k], rng.randf_range(7.0, 9.5), rng.randf_range(7.0, 9.5), cores[rng.randi() % cores.size()], rng.randi() % 4)
	for k in quantas * 2:
		var p := c + Vector2(rng.randf_range(-21, 21), rng.randf_range(-21, 21))
		if not dentro_de_parede(Vector3(p.x, altura(p.x, p.y), p.y), 1.2):
			_caixa(Vector3(p.x, altura(p.x, p.y) + 0.55, p.y), Vector3(1.1, 1.1, 1.1), Color("a57b45"))


# casa oca: quatro paredes, porta num lado, janelas e telhado
func _casa(p: Vector2, lx: float, lz: float, cor: Color, porta: int) -> void:
	var y := altura(p.x, p.y)
	_caixa(Vector3(p.x, y + 0.03, p.y), Vector3(lx, 0.1, lz), Color("6e5640"), false)
	for lado in 4:
		var ao_x := lado < 2
		var comp := lx if ao_x else lz
		var desl := (lz if ao_x else lx) / 2 * (1 if lado % 2 == 0 else -1)
		var pedacos := [[-comp / 2, comp / 2, 0.0, 3.2]]
		if lado == porta:
			pedacos = [[-comp / 2, -0.9, 0.0, 3.2], [0.9, comp / 2, 0.0, 3.2], [-0.9, 0.9, 2.3, 3.2]]
		else:
			pedacos = [[-comp / 2, -0.8, 0.0, 3.2], [0.8, comp / 2, 0.0, 3.2], [-0.8, 0.8, 0.0, 1.1], [-0.8, 0.8, 2.2, 3.2]]
		for q in pedacos:
			var meio: float = (q[0] + q[1]) / 2
			var largura: float = q[1] - q[0]
			var alto: float = q[3] - q[2]
			var centro := Vector3(p.x + (meio if ao_x else desl), y + q[2] + alto / 2, p.y + (desl if ao_x else meio))
			_caixa(centro, Vector3(largura if ao_x else 0.3, alto, 0.3 if ao_x else largura), cor)
	_caixa(Vector3(p.x, y + 3.35, p.y), Vector3(lx + 0.8, 0.3, lz + 0.8), Color("7c3b30"))
	_caixa(Vector3(p.x, y + 3.7, p.y), Vector3(lx * 0.6, 0.4, lz * 0.6), Color("8f4636"), false)
	for k in 2:
		lugares_loot.append(Vector3(p.x + rng.randf_range(-lx, lx) * 0.3, y + 0.1, p.y + rng.randf_range(-lz, lz) * 0.3))


func _natureza() -> void:
	var arvores := []
	var pedras := []
	for k in 1100:
		var x := rng.randf_range(-LADO / 2, LADO / 2)
		var z := rng.randf_range(-LADO / 2, LADO / 2)
		var h := altura(x, z)
		var perto := false
		for v in VILAS:
			perto = perto or Vector2(x, z).distance_to(v[0]) < 26.0
		if perto or h < 1.4:
			continue
		if rng.randf() < 0.82 and arvores.size() < 420 and h < 8.0:
			var e := rng.randf_range(0.8, 1.35)
			arvores.append(Transform3D(Basis.from_scale(Vector3(e, e, e)), Vector3(x, h, z)))
			troncos.append(Vector3(x, z, 0.35 * e))
		elif pedras.size() < 110:
			var t := Vector3(rng.randf_range(1.2, 2.8), rng.randf_range(0.9, 1.9), rng.randf_range(1.2, 2.8))
			pedras.append(Transform3D(Basis.from_scale(t), Vector3(x, h + t.y * 0.25, z)))
			caixas.append(AABB(Vector3(x, h + t.y * 0.25, z) - t * 0.42, t * 0.84))
		if k % 9 == 0 and h < 8.0:
			lugares_loot.append(Vector3(x + 1.6, altura(x + 1.6, z) + 0.1, z))
	var tronco := CylinderMesh.new()
	tronco.bottom_radius = 0.32
	tronco.top_radius = 0.2
	tronco.height = 3.2
	tronco.radial_segments = 7
	tronco.rings = 1
	_multi(tronco, Color("6b4a2e"), arvores, Vector3(0, 1.6, 0))
	for c in [[2.0, 2.6, 3.6, Color("2f6b33")], [1.4, 2.2, 5.0, Color("3d8540")]]:
		var copa := CylinderMesh.new()
		copa.bottom_radius = c[0]
		copa.top_radius = 0.0
		copa.height = c[1]
		copa.radial_segments = 8
		copa.rings = 1
		_multi(copa, c[3], arvores, Vector3(0, c[2], 0))
	var pedra := SphereMesh.new()
	pedra.radius = 0.55
	pedra.height = 1.1
	pedra.radial_segments = 7
	pedra.rings = 4
	_multi(pedra, Color("7d7f84"), pedras, Vector3.ZERO)


func _multi(malha: Mesh, cor: Color, lista: Array, sobe: Vector3) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = malha
	m.instance_count = lista.size()
	for i in lista.size():
		var t: Transform3D = lista[i]
		t.origin += t.basis * sobe if sobe != Vector3.ZERO else Vector3.ZERO
		m.set_instance_transform(i, t)
	var no := MultiMeshInstance3D.new()
	no.multimesh = m
	var mm := StandardMaterial3D.new()
	mm.albedo_color = cor
	mm.roughness = 0.9
	no.material_override = mm
	add_child(no)


func _desenhar_lotes() -> void:
	var cubo := BoxMesh.new()
	for cor in _lotes:
		_multi(cubo, cor, _lotes[cor], Vector3.ZERO)


func _mapa() -> void:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for j in 128:
		for i in 128:
			var x := (i + 0.5) / 128.0 * LADO - LADO / 2
			var z := (j + 0.5) / 128.0 * LADO - LADO / 2
			var h := altura(x, z)
			img.set_pixel(i, j, Color("1f5f8c") if h < 0.3 else _cor_chao(h, x, z))
	for b in caixas:
		if b.size.y < 0.5:
			var a := (Vector2(b.position.x, b.position.z) / LADO + Vector2(0.5, 0.5)) * 128.0
			img.fill_rect(Rect2i(Vector2i(a), Vector2i(3, 3)), Color("8f4636"))
	mapa = ImageTexture.create_from_image(img)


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


# distância até o primeiro obstáculo na direção do tiro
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
