# calça inteira, ícones das peças, efeito no lobby, ajustes, mochila e treino
extends "res://guarda.gd"

var corrigidas := {}
var fx: Node3D
var aneis := []


# a calça também cobre o joelho (antes parecia meião)
func _pintar(jogo, p: Node3D, roupa: int, cabelo: int, pele: int) -> void:
	super(jogo, p, roupa, cabelo, pele)
	var chave: String = str(p.get_meta("roupa", ""))
	var calca: Array = PECAS.calcao[_v(jogo, "calcao") % 8]
	if calca[2] != "longa" or not malhas.has(chave):
		return
	if not corrigidas.has(chave):
		var base: ArrayMesh = Novidades._malha
		var originais: PackedColorArray = base.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var d: Array = malhas[chave].surface_get_arrays(0)
		var pos: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
		var cores: PackedColorArray = d[Mesh.ARRAY_COLOR]
		var caixa: AABB = base.get_aabb()
		for i in cores.size():
			var c: Color = originais[i]
			var h: float = (pos[i].y - caixa.position.y) / caixa.size.y
			if h >= 0.09 and h < 0.43 and absf(pos[i].x - caixa.get_center().x) < caixa.size.x * 0.25:
				var luz: float = maxf(c.v, 0.85)
				var alvo := Color(str(calca[1]))
				cores[i] = Color(alvo.r * luz, alvo.g * luz, alvo.b * luz)
		d[Mesh.ARRAY_COLOR] = cores
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
		malhas[chave] = m
		corrigidas[chave] = true
	var j: Dictionary = p.get_meta("j")
	j.mi.mesh = malhas[chave]


func _forma(q: Control, pontos: Array, cor: Color) -> void:
	var v := PackedVector2Array()
	for i in range(0, pontos.size(), 2):
		v.append(Vector2(pontos[i], pontos[i + 1]))
	q.draw_colored_polygon(v, cor)
	v.append(v[0])
	q.draw_polyline(v, Color(1, 1, 1, 0.55), 2.5, true)


# só a peça, sem o boneco
func _foto_peca(jogo, pai: Control, chave: String, i: int) -> void:
	if not PECAS.has(chave):
		super(jogo, pai, chave, i)
		return
	var item: Array = PECAS[chave][i]
	var q := Control.new()
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(q)
	q.draw.connect(func():
		var pele := Color("d99a6c")
		var tipo: String = item[2]
		var cor: Color = pele if str(item[1]) == "" else Color(str(item[1]))
		if chave == "camisa":
			if tipo == "longa":
				_forma(q, [62, 30, 108, 30, 148, 60, 154, 150, 132, 150, 124, 82, 124, 160, 46, 160, 46, 82, 38, 150, 16, 150, 22, 60], cor)
				q.draw_arc(Vector2(85, 34), 24, 0, PI, 20, cor.lightened(0.3), 8.0)
			elif tipo == "sem":
				_forma(q, [60, 30, 110, 30, 150, 60, 140, 110, 122, 92, 116, 160, 54, 160, 48, 92, 30, 110, 20, 60], cor)
				for x in [68, 102]:
					q.draw_arc(Vector2(x, 62), 19, 0.2, PI - 0.2, 16, cor.darkened(0.35), 3.0)
				q.draw_line(Vector2(85, 86), Vector2(85, 140), cor.darkened(0.35), 3.0)
				for y in [98, 116, 132]:
					q.draw_line(Vector2(68, y), Vector2(102, y), cor.darkened(0.3), 3.0)
			else:
				_forma(q, [60, 30, 72, 30, 85, 44, 98, 30, 110, 30, 150, 58, 132, 88, 120, 80, 120, 160, 50, 160, 50, 80, 38, 88, 20, 58], cor)
		elif chave == "calcao":
			if tipo == "cueca":
				_forma(q, [40, 62, 130, 62, 130, 90, 98, 130, 85, 112, 72, 130, 40, 90], cor)
			else:
				var fim: float = 168.0 if tipo == "longa" else 120.0
				_forma(q, [48, 24, 122, 24, 134, fim, 98, fim, 85, 74, 72, fim, 36, fim], cor)
			q.draw_line(Vector2(48, 36 if tipo != "cueca" else 74), Vector2(122, 36 if tipo != "cueca" else 74), Color(0, 0, 0, 0.5), 7.0)
		elif tipo == "sandalia":
			_forma(q, [18, 112, 150, 112, 158, 124, 150, 136, 18, 136, 12, 124], cor)
			for x in [52, 100]:
				q.draw_arc(Vector2(x, 112), 24, PI, TAU, 20, cor.lightened(0.2), 10.0)
		elif tipo == "sem":
			_forma(q, [56, 40, 92, 40, 96, 96, 140, 112, 146, 134, 52, 138, 44, 116], cor)
		else:
			_forma(q, [24, 70, 66, 62, 82, 90, 142, 104, 156, 122, 152, 134, 24, 134], cor)
			q.draw_rect(Rect2(22, 134, 134, 12), Color("eeeeee"))
			for x in [78, 92, 106]:
				q.draw_line(Vector2(x, 88), Vector2(x - 8, 108), Color(1, 1, 1, 0.8), 3.0))


func _process(delta: float) -> void:
	super(delta)
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	if jogo.treino and jogo.rodando and jogo.eu:
		for k in 3:
			if jogo.eu.armas[k] != "":
				jogo.eu.reserva[k] = 999
		jogo.eu.kits = 2
		jogo.eu.gelos = 2
	for id in ["arma0", "arma1", "arma2"]:
		if not jogo.perfil.hud.has(id):
			var d: Array = jogo.hud.PADRAO[id].duplicate()
			d[2] = 112
			jogo.perfil.hud[id] = d
	for c in jogo.hud.janela.get_children():
		if c is PanelContainer and c.scale.x == 1.0:
			if c.anchor_left > 0.5:
				c.pivot_offset = Vector2(c.size.x, 0)
			c.scale = Vector2(0.7, 0.7)
	_ajustes(jogo)
	if jogo.palco.visible:
		_efeito(jogo)


# configurações: tudo dentro da tela e sempre na mesma ordem
func _ajustes(jogo) -> void:
	for c in jogo.hud.tela.get_children():
		if not (c is PanelContainer and c.get_child_count() > 0):
			continue
		var col: Node = c.get_child(0)
		if col.get_child_count() == 0 or not col.get_child(0) is Label or col.get_child(0).text != "CONFIGURAÇÕES":
			continue
		for nome in ["Gráficos", "AJUSTAR", "CAIXA", "SEGURANÇA", "SAIR"]:
			for b in col.get_children():
				if b is Button and b.text.begins_with(nome):
					b.custom_minimum_size = Vector2(560, 52)
					b.add_theme_font_size_override("font_size", 21)
					col.move_child(b, -1)
		c.offset_top = -340
		c.offset_bottom = -340 + c.get_combined_minimum_size().y


# lobby: fundo escuro, anéis de neon girando e faíscas subindo
func _brilho(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = cor
	return m


func _efeito(jogo) -> void:
	if is_instance_valid(cena):
		cena.hide()
	if not is_instance_valid(fx):
		fx = Node3D.new()
		jogo.palco.add_child(fx)
		M.cubo(fx, Vector3(10.5, 9, 0.2), Vector3(0, 3.6, -9.4), Color("0b1020"))
		aneis = []
		for i in 3:
			var t := TorusMesh.new()
			t.inner_radius = 1.5 + i * 0.75
			t.outer_radius = t.inner_radius + 0.07
			t.rings = 6 if i == 1 else 48
			t.material = _brilho(Color(["ff9d2e", "45e0d8", "ff4d5e"][i]))
			var a := MeshInstance3D.new()
			a.mesh = t
			a.position = Vector3(0, 1.4, -4.0 - i * 0.3)
			a.rotation.x = PI / 2
			fx.add_child(a)
			aneis.append(a)
		var faisca := BoxMesh.new()
		faisca.size = Vector3(0.035, 0.09, 0.035)
		faisca.material = _brilho(Color("ffb347"))
		var p := CPUParticles3D.new()
		p.mesh = faisca
		p.amount = 90
		p.lifetime = 4.0
		p.preprocess = 4.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(5, 0.1, 3)
		p.position = Vector3(0, -0.2, -3)
		p.direction = Vector3.UP
		p.spread = 12.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.2
		fx.add_child(p)
	for i in aneis.size():
		aneis[i].rotation.z = tempo * (0.3 + i * 0.2) * (1 if i % 2 == 0 else -1)
		aneis[i].scale = Vector3.ONE * (1.0 + sin(tempo * 2.0 + i) * 0.03)
