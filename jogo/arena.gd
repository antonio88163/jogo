# lobby de espera: arena redonda no meio do mar, sem casas, com parede invisível
extends "res://ilha.gd"

const RAIO := 22.0
const PISO := 3.0


func altura(_x: float, _z: float) -> float:
	return PISO


func bloqueado(p: Vector3, r: float) -> bool:
	return Vector2(p.x, p.z).length() > RAIO - r or super.bloqueado(p, r)


func criar(_semente: int) -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color("1d5678"))
	mapa = ImageTexture.create_from_image(img)
	_mar()
	# piso em anéis
	_disco(RAIO + 1.2, RAIO - 1.0, 4.0, Vector3(0, PISO - 2.02, 0), Color("6d6a63"))
	_disco(RAIO + 0.6, RAIO + 0.6, 0.1, Vector3(0, PISO - 0.06, 0), Color("c9c2b0"))
	_disco(17.0, 17.0, 0.1, Vector3(0, PISO - 0.05, 0), Color("3f4a5c"))
	_disco(16.4, 16.4, 0.1, Vector3(0, PISO - 0.04, 0), Color("b9b2a0"))
	_disco(8.0, 8.0, 0.1, Vector3(0, PISO - 0.03, 0), Color("e0892a"))
	_disco(7.5, 7.5, 0.1, Vector3(0, PISO - 0.02, 0), Color("4a5568"))
	_anel(RAIO, 0.12, PISO + 0.9, Color("45e0d8"))
	_anel(RAIO, 0.07, PISO + 0.45, Color("45e0d8"))
	# postes com luz na borda
	for i in 24:
		var a := i * TAU / 24.0
		var p := Vector3(cos(a) * RAIO, PISO, sin(a) * RAIO)
		_disco(0.16, 0.22, 1.1, p + Vector3(0, 0.55, 0), Color("2d333c"))
		_bola(0.2, p + Vector3(0, 1.3, 0), Color("ffd86b"), true)
	# troféu no centro, em cima de uma fonte
	_disco(3.4, 3.6, 0.7, Vector3(0, PISO + 0.35, 0), Color("d8d2c2"))
	_disco(3.0, 3.0, 0.05, Vector3(0, PISO + 0.73, 0), Color("3fb4e0"))
	_disco(0.9, 1.2, 1.6, Vector3(0, PISO + 1.5, 0), Color("3f4a5c"))
	_disco(0.25, 0.6, 0.8, Vector3(0, PISO + 2.7, 0), Color("ffc23d"), true)
	_disco(1.15, 0.35, 1.3, Vector3(0, PISO + 3.75, 0), Color("ffc23d"), true)
	for s in [-1.0, 1.0]:
		var asa := _anel(0.5, 0.08, PISO + 3.8, Color("ffc23d"))
		asa.position.x = 1.1 * s
		asa.rotation.x = PI / 2
	_bola(0.35, Vector3(0, PISO + 5.0, 0), Color("fff1a8"), true)
	por_caixa(AABB(Vector3(-2.6, PISO, -2.6), Vector3(5.2, 1.4, 5.2)))
	# vasos com palmeiras
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		var p := Vector3(cos(a) * 19.5, PISO, sin(a) * 19.5)
		_disco(0.9, 0.65, 0.8, p + Vector3(0, 0.4, 0), Color("a8553a"))
		_disco(0.14, 0.24, 3.6, p + Vector3(0, 2.4, 0), Color("7a5433"))
		for k in 7:
			var g := Basis(Vector3.UP, k * TAU / 7.0) * Basis(Vector3.RIGHT, 0.4)
			_bloco(Vector3(0.5, 0.07, 2.2), p + Vector3(0, 4.3, 0) + g * Vector3(0, 0, 1.0), Color("3f8a35")).basis = g
		por_caixa(AABB(p + Vector3(-0.7, 0, -0.7), Vector3(1.4, 1.2, 1.4)))
	# ilhotas lá longe, só de paisagem
	for i in 7:
		var a := i * TAU / 7.0
		var p := Vector3(cos(a), 0, sin(a)) * (90.0 + (i % 3) * 30.0)
		_disco(4.0, 11.0, 3.0, p + Vector3(0, 0.8, 0), Color("cdb783"))
		_disco(0.0, 6.0, 9.0, p + Vector3(0, 6.5, 0), Color("356b35"))


func _mar() -> void:
	var p := PlaneMesh.new()
	p.size = Vector2(1600, 1600)
	_peca_solta(p, Vector3(0, 0.3, 0), Color("155a82")).material_override.roughness = 0.1


func _peca_solta(malha: Mesh, p: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 0.8
	if brilha:
		m.emission_enabled = true
		m.emission = cor
		m.emission_energy_multiplier = 0.7
	no.material_override = m
	no.position = p
	add_child(no)
	return no


func _disco(topo: float, base: float, alto: float, p: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = topo
	c.bottom_radius = base
	c.height = alto
	c.radial_segments = 48 if base > 2.0 else 10
	c.rings = 0
	return _peca_solta(c, p, cor, brilha)


func _anel(raio: float, grosso: float, y: float, cor: Color) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = raio - grosso
	t.outer_radius = raio + grosso
	t.rings = 64
	t.ring_segments = 6
	return _peca_solta(t, Vector3(0, y, 0), cor, true)


func _bola(raio: float, p: Vector3, cor: Color, brilha := false) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = raio
	s.height = raio * 2.0
	s.radial_segments = 10
	s.rings = 5
	return _peca_solta(s, p, cor, brilha)


func _bloco(tam: Vector3, p: Vector3, cor: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = tam
	return _peca_solta(b, p, cor)
