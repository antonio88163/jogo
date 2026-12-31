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
	c.draw_style_box(h.caixa(fundo, 10, h.LARANJA if sel else Color(1, 1, 1, 0.22), 3 if sel else 2), Rect2(Vector2.ZERO, c.size))
	c.draw_rect(Rect2(4, 8, 4, c.size.y - 16), CORES[k])
	if tipo == "":
		_txt(c, Vector2(16, c.size.y * 0.6), ["ARMA 1", "ARMA 2", "PISTOLA"][k], 13, Color(1, 1, 1, 0.4))
		return
	h.silhueta(c, tipo, Vector2(c.size.x * 0.64, c.size.y * 0.42), c.size.x / 175.0, h.LARANJA if sel else Color.WHITE)
	_txt(c, Vector2(13, 15), jogo.ARMAS[tipo].nome, 11, Color("cfd8e8"))
	_txt(c, Vector2(13, c.size.y - 10), str(e.balas[k]), 20)
	_txt(c, Vector2(42, c.size.y - 10), "/%d" % e.reserva[k], 11, Color("aebbd0"))
	var cheio: float = e.balas[k] / float(jogo.ARMAS[tipo].pente)
	c.draw_rect(Rect2(13, c.size.y - 6, (c.size.x - 22) * cheio, 3), CORES[k])


func _topo() -> Rect2:
	return Rect2(painel.size.x * 0.735 + 77, painel.size.y * 0.255 - 100, 300, 60)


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
		_txt(painel, r.position + Vector2(64, 40), "/ %d" % e.reserva[e.atual], 18)
		_txt(painel, r.position + Vector2(116, 35), "Recarregando" if e.recarga > 0 else jogo.ARMAS[tipo].nome, 15, Color("cfd8e8"))
		var cheio: float = e.balas[e.atual] / float(jogo.ARMAS[tipo].pente)
		painel.draw_rect(Rect2(r.position + Vector2(14, 48), Vector2(190 * cheio, 4)), CORES[e.atual])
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


func _quadrado(grade: GridContainer, titulo: String, sub: String, tipo: String, cor: Color, acao: Callable) -> void:
	var b: Button = h.botao(grade, "", Color(0.1, 0.14, 0.21), acao, Vector2(116, 92), 14)
	b.draw.connect(func():
		b.draw_rect(Rect2(8, 4, b.size.x - 16, 3), cor)
		if jogo.ARMAS.has(tipo):
			h.silhueta(b, tipo, Vector2(b.size.x / 2, 33), 0.85, Color.WHITE)
		else:
			_icone(b, tipo, Vector2(b.size.x / 2, 33))
		_txt(b, Vector2(8, 68), titulo, 13)
		_txt(b, Vector2(8, 85), sub, 12, Color("ffd23f")))


func _mochila() -> void:
	for n in h.janela.get_children():
		h.janela.remove_child(n)
		n.queue_free()
	var e = jogo.eu
	var col: VBoxContainer = h._painel(h.janela, Vector2(392, 300), Vector2(0.5, 0), Vector2(-196, 70))
	col.get_parent().set_meta("minha", true)
	var topo := HBoxContainer.new()
	col.add_child(topo)
	h.texto(topo, "MOCHILA  •  nível %d" % e.mochila, 22, h.LARANJA).custom_minimum_size = Vector2(304, 0)
	h.botao(topo, "✕", Color("7a2c2c"), h.fechar_janela, Vector2(56, 44), 22)
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	col.add_child(grade)
	for k in 3:
		if e.armas[k] != "":
			_quadrado(grade, jogo.ARMAS[e.armas[k]].nome, "toque p/ largar", e.armas[k], CORES[k], func():
				jogo.soltar_arma(k)
				_mochila())
	_quadrado(grade, "Kit médico", "x%d" % e.kits, "kit", Color("e0463a"), _nada)
	_quadrado(grade, "Gelo", "x%d" % e.gelos, "gelo", Color("45e0d8"), _nada)
	_quadrado(grade, "Upgrade", "x%d" % e.get_meta("up", 0), "upgrade", Color("4fa0ff"), _nada)
	_quadrado(grade, "Colete", "nível %d" % e.get_meta("colete", 0), "colete", Color("b45cff"), _nada)
	_quadrado(grade, "Capacete", "nível %d" % e.get_meta("capacete", 0), "capacete", Color("4fc8ff"), _nada)
