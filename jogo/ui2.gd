# cartões de arma, painel compacto, mochila que fecha com toque fora
extends "res://ui.gd"

const CORES := [Color("ff9d2e"), Color("ff5a5a"), Color("45e0d8")]


func _cartao(r: Rect2, borda := Color(1, 1, 1, 0.18)) -> void:
	painel.draw_style_box(h.caixa(FUNDO, 12, borda), r)


# cartão de cada arma (os três botões de arma)
func _arma(k: int, c: Control) -> void:
	var e = jogo.eu
	var tipo: String = e.armas[k] if e else ""
	var sel: bool = e != null and e.atual == k
	var fundo := Color(0.16, 0.13, 0.08, 0.92) if sel else Color(0.06, 0.09, 0.14, 0.8)
	c.draw_style_box(h.caixa(fundo, 12, h.LARANJA if sel else Color(1, 1, 1, 0.22), 3 if sel else 2), Rect2(Vector2.ZERO, c.size))
	c.draw_rect(Rect2(4, 10, 4, c.size.y - 20), CORES[k])
	if tipo == "":
		_txt(c, Vector2(18, c.size.y * 0.58), ["ARMA 1", "ARMA 2", "PISTOLA"][k], 14, Color(1, 1, 1, 0.4))
		return
	_txt(c, Vector2(14, 19), jogo.ARMAS[tipo].nome, 13, Color("cfd8e8"))
	h.silhueta(c, tipo, Vector2(c.size.x * 0.53, c.size.y * 0.47), c.size.x / 112.0, Color.WHITE)
	_txt(c, Vector2(14, c.size.y - 12), str(e.balas[k]), 24)
	_txt(c, Vector2(48, c.size.y - 12), "/%d" % e.reserva[k], 13, Color("aebbd0"))
	var cheio: float = e.balas[k] / float(jogo.ARMAS[tipo].pente)
	c.draw_rect(Rect2(13, c.size.y - 8, (c.size.x - 22) * cheio, 3), CORES[k])


func _topo() -> Rect2:
	return Rect2(painel.size.x * 0.735 + 77, painel.size.y * 0.255 - 128, 300, 66)


func _mao() -> Rect2:
	var r := _topo()
	return Rect2(r.end.x - 80, r.position.y + 6, 74, 48)


func _up() -> Rect2:
	return Rect2(painel.size.x * 0.52, painel.size.y - 108, 120, 44)


func _painel() -> void:
	var e = jogo.eu
	if e == null or e.estado != "chao":
		return
	var r := _topo()
	_cartao(r)
	if e.atual >= 0:
		var tipo: String = e.armas[e.atual]
		_txt(painel, r.position + Vector2(14, 40), str(e.balas[e.atual]), 36, h.LARANJA)
		_txt(painel, r.position + Vector2(62, 40), "/%d" % e.reserva[e.atual], 16)
		h.silhueta(painel, tipo, r.position + Vector2(160, 27), 1.1, Color.WHITE)
		_txt(painel, r.position + Vector2(14, 58), "Recarregando" if e.recarga > 0 else jogo.ARMAS[tipo].nome, 13, Color("cfd8e8"))
		var cheio: float = e.balas[e.atual] / float(jogo.ARMAS[tipo].pente)
		painel.draw_rect(Rect2(r.position + Vector2(116, 56), Vector2(96 * cheio, 4)), CORES[e.atual])
	else:
		_txt(painel, r.position + Vector2(14, 38), "Mãos livres", 20)
	_cartao(_mao(), h.LARANJA if e.atual < 0 else Color(1, 1, 1, 0.3))
	_txt(painel, _mao().position + Vector2(12, 31), "SOCO", 18)
	for i in mini(lista.size(), 4):
		var q := _quadro(i)
		var t: String = lista[i].tipo
		_cartao(q, Color(1, 0.82, 0.15, 0.8))
		if jogo.ARMAS.has(t):
			h.silhueta(painel, t, q.position + Vector2(55, 28), 0.9, Color.WHITE)
		else:
			_icone(painel, t, q.position + Vector2(55, 28))
		_txt(painel, q.position + Vector2(8, 62), jogo.ARMAS[t].nome if jogo.ARMAS.has(t) else t.capitalize(), 14)
	if int(e.get_meta("up", 0)) > 0:
		_cartao(_up(), Color("4fa0ff"))
		_txt(painel, _up().position + Vector2(10, 30), "⬆ UPAR x%d" % e.get_meta("up", 0), 18)
	# quanto resta do colete (roxo) e do capacete (azul)
	var base := Vector2(painel.size.x * 0.39 - 150, painel.size.y - 98)
	for par in [["Colete", e.colete / 100.0, Color("b45cff"), "colete"], ["Capa", e.capacete / 60.0, Color("4fc8ff"), "capacete"]]:
		if par[1] > 0.0:
			_txt(painel, base + Vector2(0, 10), "%s %d" % [par[0], e.get_meta(par[3], 1)], 13)
			painel.draw_rect(Rect2(base + Vector2(70, 2), Vector2(100 * float(par[1]), 7)), par[2])
		base.y += 16


# desenhos dos itens
func _icone(c: CanvasItem, t: String, p: Vector2) -> void:
	if t == "kit":
		c.draw_style_box(h.caixa(Color("e8f4ff"), 6), Rect2(p + Vector2(-20, -15), Vector2(40, 30)))
		c.draw_rect(Rect2(p + Vector2(-4, -11), Vector2(8, 22)), Color("e0463a"))
		c.draw_rect(Rect2(p + Vector2(-11, -4), Vector2(22, 8)), Color("e0463a"))
	elif t == "gelo":
		for i in 3:
			var topo := -18.0 if i == 1 else -10.0
			c.draw_rect(Rect2(p + Vector2(-21 + i * 15, topo), Vector2(12, 16 - topo)), Color("45e0d8"))
			c.draw_rect(Rect2(p + Vector2(-19 + i * 15, topo + 3), Vector2(3, 10 - topo)), Color(1, 1, 1, 0.7))
	elif t == "upgrade":
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -18), p + Vector2(17, 0), p + Vector2(7, 0), p + Vector2(7, 16), p + Vector2(-7, 16), p + Vector2(-7, 0), p + Vector2(-17, 0)]), Color("4fa0ff"))
	elif t == "colete":
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-17, -17), p + Vector2(-7, -17), p + Vector2(0, -7), p + Vector2(7, -17), p + Vector2(17, -17), p + Vector2(12, 17), p + Vector2(-12, 17)]), Color("b45cff"))
		c.draw_rect(Rect2(p + Vector2(-9, 2), Vector2(18, 4)), Color(1, 1, 1, 0.7))
	elif t == "capacete":
		c.draw_circle(p + Vector2(0, 0), 15, Color("4fc8ff"))
		c.draw_rect(Rect2(p + Vector2(-18, 2), Vector2(36, 8)), Color("4fc8ff"))
		c.draw_rect(Rect2(p + Vector2(-10, 3), Vector2(20, 5)), Color("142033"))
	else:
		c.draw_circle(p, 12, Color.WHITE)


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventScreenTouch and ev.pressed) or not jogo.rodando or not h.raiz.visible or h.editando or not jogo.eu:
		return
	# mochila aberta: qualquer toque fora dela fecha (andar, olhar, atirar...)
	if h.janela.visible:
		if h.janela.get_child_count() > 0 and not h.janela.get_child(0).get_global_rect().has_point(ev.position):
			var botao: Control = h.botoes["mochila"]
			h.fechar_janela()
			if botao.get_global_rect().has_point(ev.position):
				get_viewport().set_input_as_handled()
		return
	if _mao().has_point(ev.position) and jogo.eu.atual >= 0:
		jogo.escolher(jogo.eu.atual)
		return
	if _up().has_point(ev.position):
		jogo.usar_upgrade()
		return
	super._input(ev)


func _nada() -> void:
	pass


var sel_inv := 0


func _caixa_b(pai: Control, r: Rect2, borda: Color, acao: Callable, desenho: Callable) -> Button:
	var b: Button = h.botao(pai, "", Color(0.1, 0.13, 0.18), acao, r.size, 14)
	b.position = r.position
	for est in ["normal", "hover"]:
		b.add_theme_stylebox_override(est, h.caixa(Color(0.09, 0.12, 0.17, 0.96), 8, borda))
	b.add_theme_stylebox_override("pressed", h.caixa(Color(0.2, 0.25, 0.33), 8, borda))
	b.draw.connect(desenho.bind(b))
	return b


func _rot(pai: Control, p: Vector2, t: String, tam: int, cor := Color.WHITE) -> Label:
	var l: Label = h.texto(pai, t, tam, cor)
	l.position = p
	return l


# colunas: proteção | armas | itens, com os dados da arma embaixo
func _mochila() -> void:
	for n in h.janela.get_children():
		h.janela.remove_child(n)
		n.queue_free()
	var e = jogo.eu
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", h.caixa(Color(0.03, 0.05, 0.08, 0.9), 12, Color(1, 1, 1, 0.14)))
	p.position = Vector2(14, 14)
	p.size = Vector2(900, 692)
	p.set_meta("minha", true)
	h.janela.add_child(p)
	_rot(p, Vector2(18, 14), "EQUIPAMENTO", 24, h.LARANJA)
	_rot(p, Vector2(540, 14), "ITENS", 24, h.LARANJA)
	h.botao(p, "✕", Color("7a2c2c"), h.fechar_janela, Vector2(56, 44), 22).position = Vector2(828, 10)

	# proteção
	var pecas := [["colete", "Colete", e.colete / 100.0, e.get_meta("colete", 0), Color("b45cff")],
		["capacete", "Capacete", e.capacete / 60.0, e.get_meta("capacete", 0), Color("4fc8ff")],
		["mochila", "Mochila", 1.0 if e.mochila > 0 else 0.0, e.mochila, Color("ff9d2e")]]
	for i in 3:
		var d: Array = pecas[i]
		_caixa_b(p, Rect2(18, 60 + i * 132, 124, 122), Color(d[4], 0.6), _nada, func(b: Button):
			if d[0] == "mochila":
				b.draw_arc(Vector2(62, 36), 14, PI, TAU, 16, d[4], 5.0, true)
				b.draw_style_box(h.caixa(d[4], 10), Rect2(36, 34, 52, 52))
				b.draw_rect(Rect2(46, 58, 32, 18), Color("142033"))
			else:
				_icone(b, d[0], Vector2(62, 56))
			_txt(b, Vector2(10, 20), "nv %d" % d[3], 14)
			_txt(b, Vector2(10, 108), d[1], 14)
			b.draw_rect(Rect2(10, 112, 104, 4), Color(1, 1, 1, 0.15))
			b.draw_rect(Rect2(10, 112, 104 * clampf(d[2], 0.0, 1.0), 4), d[4]))

	# armas
	if e.atual >= 0 and (sel_inv < 0 or e.armas[sel_inv] == ""):
		sel_inv = e.atual
	var lugares := [Rect2(154, 60, 360, 128), Rect2(154, 198, 360, 128), Rect2(154, 336, 176, 118)]
	for k in 3:
		_caixa_b(p, lugares[k], h.LARANJA if k == sel_inv else Color(1, 1, 1, 0.2), func():
			sel_inv = k
			_mochila(), func(b: Button):
			b.draw_rect(Rect2(5, 10, 4, b.size.y - 20), CORES[k])
			var t: String = e.armas[k]
			if t == "":
				_txt(b, Vector2(18, b.size.y / 2 + 5), ["ARMA 1", "ARMA 2", "PISTOLA"][k], 15, Color(1, 1, 1, 0.4))
				return
			_txt(b, Vector2(18, 22), jogo.ARMAS[t].nome + ("  • na mão" if k == e.atual else ""), 15, h.LARANJA if k == e.atual else Color.WHITE)
			h.silhueta(b, t, b.size / 2 + Vector2(0, 2), 2.3 if k < 2 else 1.35, Color.WHITE)
			_txt(b, Vector2(18, b.size.y - 10), "%d / %d" % [e.balas[k], e.reserva[k]], 18))
	_caixa_b(p, Rect2(338, 336, 176, 118), h.LARANJA if e.atual < 0 else Color(1, 1, 1, 0.2), func():
		if e.atual >= 0:
			jogo.escolher(e.atual)
		_mochila(), func(b: Button):
		b.draw_style_box(h.caixa(Color.WHITE, 8), Rect2(62, 40, 52, 34))
		for d in 4:
			b.draw_style_box(h.caixa(Color.WHITE, 5), Rect2(62 + d * 13, 30, 11, 22))
		_txt(b, Vector2(68, 104), "SOCO", 15))

	# itens
	var balas_total := 0
	for k in 3:
		balas_total += e.reserva[k]
	var coisas := [["kit", "Kit médico", "x%d" % e.kits, Color("e0463a")], ["gelo", "Gelo", "x%d" % e.gelos, Color("45e0d8")],
		["upgrade", "Upgrade", "x%d" % e.get_meta("up", 0), Color("4fa0ff")], ["balas", "Munição", str(balas_total), Color("ffd23f")]]
	for i in coisas.size():
		var d: Array = coisas[i]
		_caixa_b(p, Rect2(540 + (i % 2) * 174, 60 + (i / 2) * 132, 166, 122), Color(d[3], 0.6), func():
			if d[0] == "kit":
				h.fechar_janela()
				jogo.curar()
			elif d[0] == "upgrade":
				jogo.usar_upgrade()
				_mochila(), func(b: Button):
			if d[0] == "balas":
				for n in 3:
					b.draw_rect(Rect2(62 + n * 16, 42, 10, 32), d[3])
					b.draw_circle(Vector2(67 + n * 16, 42), 5, d[3])
			else:
				_icone(b, d[0], Vector2(83, 56))
			_txt(b, Vector2(10, 110), d[1], 15)
			_txt(b, Vector2(120, 22), d[2], 17, Color("ffd23f")))

	# dados da arma escolhida
	p.draw.connect(func():
		p.draw_line(Vector2(18, 470), Vector2(882, 470), Color(1, 1, 1, 0.14), 2.0))
	var tipo: String = e.armas[sel_inv] if sel_inv >= 0 else ""
	if tipo == "":
		_rot(p, Vector2(18, 490), "Toca numa arma para ver os dados", 18, Color("8c96a8"))
		return
	var a: Dictionary = jogo.ARMAS[tipo]
	_rot(p, Vector2(18, 480), a.nome.to_upper(), 24)
	var col := VBoxContainer.new()
	col.position = Vector2(18, 520)
	col.size = Vector2(500, 160)
	col.add_theme_constant_override("separation", 6)
	p.add_child(col)
	h._medidores(col, tipo)
	var k := sel_inv
	h.botao(p, "GUARDAR" if k == e.atual else "EQUIPAR", Color("2e7d3a"), func():
		jogo.escolher(k)
		_mochila(), Vector2(340, 66), 22).position = Vector2(540, 510)
	h.botao(p, "LARGAR NO CHÃO", Color("7a2c2c"), func():
		jogo.soltar_arma(k)
		_mochila(), Vector2(340, 66), 22).position = Vector2(540, 590)


func _process(delta: float) -> void:
	super._process(delta)
	h.aviso.visible = not h.janela.visible
