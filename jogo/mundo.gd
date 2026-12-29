# Mundo infinito feito de blocos, montado em pedaços de 16x16 em segundo plano
extends Node3D

const I = preload("res://itens.gd")
const LADO := 16
const ALTO := 48
const MAR := 15
const P := 18  # lado com a borda dos vizinhos
const FACES := [
	[Vector3i(0, 1, 0), [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 1, 1), Vector3(0, 1, 1)], 1.0, 0],
	[Vector3i(0, -1, 0), [Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, 0)], 0.5, 2],
	[Vector3i(1, 0, 0), [Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)], 0.72, 1],
	[Vector3i(-1, 0, 0), [Vector3(0, 1, 0), Vector3(0, 1, 1), Vector3(0, 0, 1), Vector3(0, 0, 0)], 0.72, 1],
	[Vector3i(0, 0, 1), [Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 0, 1), Vector3(0, 0, 1)], 0.84, 1],
	[Vector3i(0, 0, -1), [Vector3(1, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 0), Vector3(1, 0, 0)], 0.84, 1],
]

var semente := 1
var tipo := 0          # 0 continente, 1 ilhas, 2 montanhas
var raio := 4
var mudancas := {}     # Vector2i(pedaço) -> {Vector3i: bloco}
var pedacos := {}      # Vector2i -> {dados, no}
var pedindo := {}
var prontos := []
var trava := Mutex.new()
var ruido_alt: FastNoiseLite
var ruido_cont: FastNoiseLite
var ruido_cav: FastNoiseLite
var ruido_min: FastNoiseLite
var mat: StandardMaterial3D
var mat_agua: StandardMaterial3D
var luzes := {}        # Vector3i -> nó da tocha
var geracao := 0
var sem_threads := false  # modo seguro: monta um pedaço por quadro

func _ready() -> void:
	mat = StandardMaterial3D.new()
	mat.albedo_texture = load("res://img/atlas.png")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.2
	mat.roughness = 1.0
	mat_agua = StandardMaterial3D.new()
	mat_agua.albedo_color = Color(0.16, 0.45, 0.78, 0.68)
	mat_agua.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_agua.roughness = 0.15
	mat_agua.metallic_specular = 0.7
	mat_agua.cull_mode = BaseMaterial3D.CULL_DISABLED

func _ruido(s: int, freq: float, oitavas: int) -> FastNoiseLite:
	var r := FastNoiseLite.new()
	r.seed = s
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.frequency = freq
	r.fractal_octaves = oitavas
	return r

func novo(s: int, t: int, m: Dictionary) -> void:
	esperar()
	geracao += 1
	for c in pedacos.values():
		if c.no:
			c.no.queue_free()
	for l in luzes.values():
		l.queue_free()
	pedacos.clear()
	luzes.clear()
	pedindo.clear()
	prontos.clear()
	semente = s
	tipo = t
	mudancas = m
	ruido_alt = _ruido(s, 0.018, 4)
	ruido_cont = _ruido(s + 1, 0.006, 2)
	ruido_cav = _ruido(s + 2, 0.06, 2)
	ruido_min = _ruido(s + 3, 0.16, 1)
	for chunk in mudancas.values():
		for pos in chunk:
			if chunk[pos] == I.TOCHA:
				_tocha(pos)

var tarefas := []

func esperar() -> void:
	for t in tarefas:
		WorkerThreadPool.wait_for_task_completion(t)
	tarefas.clear()

func altura(x: int, z: int) -> int:
	var c: float = ruido_cont.get_noise_2d(x, z) + [0.14, -0.2, 0.18][tipo]
	var h := ruido_alt.get_noise_2d(x, z)
	var y: float = MAR + 1.0 + c * 14.0 + h * [6.0, 6.0, 9.0][tipo]
	if tipo == 2 and c > 0.0:
		y += maxf(h, 0.0) * 22.0
	return clampi(int(y), 3, ALTO - 10)

static func _sorte(x: int, z: int, s: int) -> int:
	return absi((x * 73856093) ^ (z * 19349663) ^ (s * 83492791)) % 1000

func _natural(x: int, y: int, z: int, h: int) -> int:
	if y == 0:
		return I.ROCHA
	if y > h:
		return I.AGUA if y <= MAR else I.AR
	# cavernas
	if y < h - 3 or (h > MAR + 3 and y > h - 4):
		var a := ruido_cav.get_noise_3d(x, y * 1.7, z)
		if a > 0.42 and y > 2:
			return I.AR
	if y == h:
		if h <= MAR + 1:
			return I.AREIA
		return I.NEVE if h > 31 else I.GRAMA
	if y > h - 4:
		return I.AREIA if h <= MAR + 1 else I.TERRA
	var m := ruido_min.get_noise_3d(x, y, z)
	if y < 9 and m > 0.62:
		return I.CRISTAL
	if y < h - 6 and m < -0.58:
		return I.FERRO
	if ruido_min.get_noise_3d(x + 500, y, z) > 0.56:
		return I.CARVAO
	return I.ROCHA if y < 6 else I.PEDRA

# gera os blocos de um pedaço (roda em segundo plano)
func _gerar(c: Vector2i, extras: Dictionary) -> PackedByteArray:
	var d := PackedByteArray()
	d.resize(P * ALTO * P)
	var ox := c.x * LADO - 1
	var oz := c.y * LADO - 1
	var alturas := {}
	for x in range(-3, P + 3):
		for z in range(-3, P + 3):
			alturas[Vector2i(x, z)] = altura(ox + x, oz + z)
	for x in P:
		for z in P:
			var h: int = alturas[Vector2i(x, z)]
			for y in range(0, maxi(h, MAR) + 1):
				d[(y * P + z) * P + x] = _natural(ox + x, y, oz + z, h)
	# árvores
	for x in range(-3, P + 3):
		for z in range(-3, P + 3):
			var wx := ox + x
			var wz := oz + z
			var h: int = alturas[Vector2i(x, z)]
			var s := _sorte(wx, wz, semente)
			if h <= MAR or h > 34 or s >= (4 if h <= MAR + 1 else 14):
				continue
			var tronco := 4 + s % 3
			if h <= MAR + 1:  # palmeira na praia
				tronco += 2
				for k in range(1, 4):
					for v in [Vector2i(k, 0), Vector2i(-k, 0), Vector2i(0, k), Vector2i(0, -k)]:
						_por(d, x + v.x, h + tronco - (1 if k == 3 else 0), z + v.y, I.FOLHA)
				_por(d, x, h + tronco + 1, z, I.FOLHA)
			elif s % 2 == 0:  # copa redonda
				for dx in range(-3, 4):
					for dy in range(-2, 3):
						for dz in range(-3, 4):
							if dx * dx + dy * dy * 1.7 + dz * dz <= 7.5 + (s % 3):
								_por(d, x + dx, h + tronco + dy, z + dz, I.FOLHA_FRUTA if _sorte(wx + dx, wz + dz, dy + 7) < 45 else I.FOLHA)
			else:  # pinheiro
				tronco += 1
				for dy in range(2, tronco + 2):
					var r := 2 if (tronco - dy) % 2 == 1 else 1
					if dy > tronco - 1:
						r = 1 if dy == tronco else 0
					for dx in range(-r, r + 1):
						for dz in range(-r, r + 1):
							if absi(dx) + absi(dz) <= r + (r / 2):
								_por(d, x + dx, h + dy, z + dz, I.FOLHA)
			for y in range(1, tronco):
				_por(d, x, h + y, z, I.MADEIRA, true)
	for pos in extras:
		var lx: int = pos.x - ox
		var lz: int = pos.z - oz
		if lx >= 0 and lz >= 0 and lx < P and lz < P:
			d[(pos.y * P + lz) * P + lx] = extras[pos]
	return d

static func _por(d: PackedByteArray, x: int, y: int, z: int, b: int, forca := false) -> void:
	if x >= 0 and z >= 0 and x < P and z < P and y >= 0 and y < ALTO:
		var i := (y * P + z) * P + x
		if forca or d[i] == I.AR:
			d[i] = b

static func _solido_visual(b: int) -> bool:
	return b != I.AR and b != I.AGUA and b != I.VIDRO and b != I.TOCHA

# monta a malha de um pedaço (roda em segundo plano)
func _malha(d: PackedByteArray) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var cor := PackedColorArray()
	var ind := PackedInt32Array()
	var va := PackedVector3Array()
	var na := PackedVector3Array()
	var topo := PackedInt32Array()
	topo.resize(P * P)
	for x in P:
		for z in P:
			for y in range(ALTO - 1, -1, -1):
				var b := d[(y * P + z) * P + x]
				if b != I.AR and b != I.AGUA and b != I.FOLHA and b != I.FOLHA_FRUTA and b != I.MADEIRA:
					topo[z * P + x] = y
					break
	var passos := [P * P, -P * P, 1, -1, P, -P]
	for y in ALTO:
		for z in range(1, P - 1):
			for x in range(1, P - 1):
				var i := (y * P + z) * P + x
				var b := d[i]
				if b == I.AR or b == I.TOCHA:
					continue
				var base := Vector3(x - 1, y, z - 1)
				if b == I.AGUA:
					if y + 1 >= ALTO or d[i + P * P] == I.AR:
						for k in [0, 1, 2, 0, 2, 3]:
							va.append(base + FACES[0][1][k] - Vector3(0, 0.15, 0))
							na.append(Vector3.UP)
					continue
				for f in 6:
					if (f == 1 and y == 0) or (f == 0 and y == ALTO - 1):
						if f == 1:
							continue
					var viz := I.AR if (f == 0 and y == ALTO - 1) else d[i + passos[f]]
					if _solido_visual(viz) or (b == I.VIDRO and viz == I.VIDRO):
						continue
					var face: Array = FACES[f]
					var dir: Vector3i = face[0]
					var tile: int = I.BLOCOS[b][4][face[3]]
					var u0 := Vector2(tile % 8, tile / 8) * Vector2(0.125, 0.25)
					var ax := x + dir.x
					var ay := y + dir.y
					var az := z + dir.z
					# quanto mais fundo, mais escuro
					var fundo: int = topo[az * P + ax] - ay
					var luz: float = face[2]
					if fundo > 0:
						luz *= maxf(1.0 - fundo * 0.16, 0.28)
					if b == I.CRISTAL:
						luz = maxf(luz, 1.0)
					var ini := v.size()
					var quinas: Array = face[1]
					for k in 4:
						var q: Vector3 = quinas[k]
						v.append(base + q)
						n.append(Vector3(dir))
						var t: Vector2 = [Vector2(0.002, 0.004), Vector2(0.123, 0.004), Vector2(0.123, 0.246), Vector2(0.002, 0.246)][k]
						uv.append(u0 + t)
						# sombra nos cantos
						var o := Vector3i(int(q.x) * 2 - 1, int(q.y) * 2 - 1, int(q.z) * 2 - 1)
						var lados := []
						if dir.x == 0: lados.append(Vector3i(o.x, 0, 0))
						if dir.y == 0: lados.append(Vector3i(0, o.y, 0))
						if dir.z == 0: lados.append(Vector3i(0, 0, o.z))
						var ao := 0
						for l in [lados[0], lados[1], lados[0] + lados[1]]:
							var px: int = ax + l.x
							var py: int = ay + l.y
							var pz: int = az + l.z
							if px >= 0 and pz >= 0 and px < P and pz < P and py >= 0 and py < ALTO and _solido_visual(d[(py * P + pz) * P + px]):
								ao += 1
						var e := luz * (1.0 - ao * 0.14)
						cor.append(Color(e, e, e))
					ind.append_array(PackedInt32Array([ini, ini + 1, ini + 2, ini, ini + 2, ini + 3]))
	return [v, n, uv, cor, ind, va, na]

func _aplicar(c: Vector2i, m: Array) -> void:
	var p: Dictionary = pedacos[c]
	if p.no:
		p.no.queue_free()
	var no := MeshInstance3D.new()
	var malha := ArrayMesh.new()
	if m[0].size() > 0:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m[0]
		a[Mesh.ARRAY_NORMAL] = m[1]
		a[Mesh.ARRAY_TEX_UV] = m[2]
		a[Mesh.ARRAY_COLOR] = m[3]
		a[Mesh.ARRAY_INDEX] = m[4]
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		malha.surface_set_material(malha.get_surface_count() - 1, mat)
	if m[5].size() > 0:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = m[5]
		a[Mesh.ARRAY_NORMAL] = m[6]
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		malha.surface_set_material(malha.get_surface_count() - 1, mat_agua)
	no.mesh = malha
	no.position = Vector3(c.x * LADO, 0, c.y * LADO)
	add_child(no)
	p.no = no

func _extras(c: Vector2i) -> Dictionary:
	var e := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			e.merge(mudancas.get(c + Vector2i(dx, dz), {}))
	return e

func _trabalho(c: Vector2i, extras: Dictionary, g: int) -> void:
	var d := _gerar(c, extras)
	var m := _malha(d)
	trava.lock()
	prontos.append([c, d, m, g])
	trava.unlock()

static func pedaco_de(x: int, z: int) -> Vector2i:
	return Vector2i(floori(x / float(LADO)), floori(z / float(LADO)))

# pede os pedaços perto do jogador e solta os distantes
func atualizar(pos: Vector3) -> void:
	trava.lock()
	var feitos := prontos.duplicate()
	prontos.clear()
	trava.unlock()
	for f in feitos:
		if f[3] != geracao:
			continue
		pedindo.erase(f[0])
		pedacos[f[0]] = {"dados": f[1], "no": null}
		_aplicar(f[0], f[2])
	for i in range(tarefas.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(tarefas[i]):
			WorkerThreadPool.wait_for_task_completion(tarefas[i])
			tarefas.remove_at(i)
	var meio := pedaco_de(floori(pos.x), floori(pos.z))
	var faltam := []
	for dx in range(-raio, raio + 1):
		for dz in range(-raio, raio + 1):
			var c := meio + Vector2i(dx, dz)
			if not pedacos.has(c) and not pedindo.has(c):
				faltam.append(c)
	faltam.sort_custom(func(a, b): return (a - meio).length_squared() < (b - meio).length_squared())
	for c in faltam:
		if tarefas.size() >= 3:
			break
		pedindo[c] = true
		if sem_threads:
			_trabalho(c, _extras(c), geracao)
			break
		tarefas.append(WorkerThreadPool.add_task(_trabalho.bind(c, _extras(c), geracao)))
	for c in pedacos.keys():
		if maxi(absi(c.x - meio.x), absi(c.y - meio.y)) > raio + 1:
			pedacos[c].no.queue_free()
			pedacos.erase(c)

func carregado(x: int, z: int) -> bool:
	return pedacos.has(pedaco_de(x, z))

# monta já os pedaços em volta, antes de começar a jogar
func preparar(pos: Vector3) -> void:
	var meio := pedaco_de(floori(pos.x), floori(pos.z))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var c := meio + Vector2i(dx, dz)
			if not pedacos.has(c):
				var d := _gerar(c, _extras(c))
				pedacos[c] = {"dados": d, "no": null}
				_aplicar(c, _malha(d))

func bloco(x: int, y: int, z: int) -> int:
	if y < 0:
		return I.ROCHA
	if y >= ALTO:
		return I.AR
	var c := pedaco_de(x, z)
	if not pedacos.has(c):
		return I.PEDRA
	return pedacos[c].dados[(y * P + (z - c.y * LADO + 1)) * P + (x - c.x * LADO + 1)]

func mudar(pos: Vector3i, b: int) -> void:
	if pos.y < 0 or pos.y >= ALTO:
		return
	var dono := pedaco_de(pos.x, pos.z)
	if not mudancas.has(dono):
		mudancas[dono] = {}
	mudancas[dono][pos] = b
	if luzes.has(pos):
		luzes[pos].queue_free()
		luzes.erase(pos)
	if b == I.TOCHA:
		_tocha(pos)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var c := dono + Vector2i(dx, dz)
			if not pedacos.has(c):
				continue
			var lx := pos.x - c.x * LADO + 1
			var lz := pos.z - c.y * LADO + 1
			if lx >= 0 and lz >= 0 and lx < P and lz < P:
				pedacos[c].dados[(pos.y * P + lz) * P + lx] = b
				_aplicar(c, _malha(pedacos[c].dados))

func _tocha(pos: Vector3i) -> void:
	var n := Node3D.new()
	n.position = Vector3(pos) + Vector3(0.5, 0, 0.5)
	for dados in [[Vector3(0.12, 0.6, 0.12), 0.3, Color("7a5230"), false], [Vector3(0.18, 0.18, 0.18), 0.68, Color("ffb020"), true]]:
		var m := MeshInstance3D.new()
		var cx := BoxMesh.new()
		cx.size = dados[0]
		m.mesh = cx
		var mm := StandardMaterial3D.new()
		mm.albedo_color = dados[2]
		if dados[3]:
			mm.emission_enabled = true
			mm.emission = dados[2]
			mm.emission_energy_multiplier = 2.0
		m.material_override = mm
		m.position.y = dados[1]
		n.add_child(m)
	var l := OmniLight3D.new()
	l.position.y = 1.0
	l.light_color = Color("ffb060")
	l.light_energy = 1.8
	l.omni_range = 9.0
	n.add_child(l)
	add_child(n)
	luzes[pos] = n

# primeiro bloco atingido por um raio: [bloco atingido, casa vazia antes dele]
func raio_blocos(de: Vector3, dir: Vector3, alcance: float) -> Array:
	var antes := Vector3i(de.floor())
	var t := 0.0
	while t < alcance:
		var p := Vector3i((de + dir * t).floor())
		var b := bloco(p.x, p.y, p.z)
		if b != I.AR and b != I.AGUA:
			return [p, antes]
		antes = p
		t += 0.05
	return []
