# painel de armas compacto, mão livre, upgrade e mochila em quadradinhos
extends "res://ui.gd"


func _cartao(r: Rect2, borda := Color(1, 1, 1, 0.18)) -> void:
	painel.draw_style_box(h.caixa(FUNDO, 8, borda), r)


func _topo() -> Rect2:
	return Rect2(painel.size.x * 0.735 - 74, painel.size.y * 0.255 - 108, 451, 68)


func _mao() -> Rect2:
	var r := _topo()
	return Rect2(r.end.x - 86, r.position.y + 4, 82, 60)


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
		_txt(painel, r.position + Vector2(12, 44), str(e.balas[e.atual]), 40)
		_txt(painel, r.position + Vector2(66, 44), "/%d" % e.reserva[e.atual], 20)
		_txt(painel, r.position + Vector2(12, 62), "Recarregando" if e.recarga > 0 else jogo.ARMAS[tipo].nome, 14)
		h.silhueta(painel, tipo, r.position + Vector2(240, 32), 1.4, Color.WHITE)
	_cartao(_mao(), h.LARANJA if e.atual < 0 else Color(1, 1, 1, 0.18))
	_txt(painel, _mao().position + Vector2(14, 38), "SOCO", 20)
	for i in mini(lista.size(), 4):
		var q := _quadro(i)
		var t: String = lista[i].tipo
		_cartao(q, Color(1, 0.82, 0.15, 0.8))
		if jogo.ARMAS.has(t):
			h.silhueta(painel, t, q.position + Vector2(55, 28), 0.9, Color.WHITE)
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


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed and jogo.rodando and h.raiz.visible and not h.janela.visible and not h.editando and jogo.eu:
		if _mao().has_point(ev.position) and jogo.eu.atual >= 0:
			jogo.escolher(jogo.eu.atual)
			return
		if _up().has_point(ev.position):
			jogo.usar_upgrade()
			return
	super._input(ev)


func _quadrado(grade: GridContainer, titulo: String, sub: String, tipo := "", acao := Callable()) -> void:
	var b: Button = h.botao(grade, "", Color(0.14, 0.18, 0.24), acao if acao.is_valid() else func(): pass, Vector2(104, 92), 14)
	b.draw.connect(func():
		if tipo != "":
			h.silhueta(b, tipo, Vector2(52, 30), 0.85, Color.WHITE)
		_txt(b, Vector2(8, 34 if tipo == "" else 62), titulo, 15)
		_txt(b, Vector2(8, 82), sub, 13, Color("ffd23f")))


func _mochila() -> void:
	for n in h.janela.get_children():
		h.janela.remove_child(n)
		n.queue_free()
	var e = jogo.eu
	var col: VBoxContainer = h._painel(h.janela, Vector2(350, 470), Vector2(0, 0), Vector2(14, 14))
	col.get_parent().set_meta("minha", true)
	h.texto(col, "MOCHILA  nv %d" % e.mochila, 22, h.LARANJA)
	var grade := GridContainer.new()
	grade.columns = 3
	col.add_child(grade)
	for k in 3:
		if e.armas[k] != "":
			_quadrado(grade, jogo.ARMAS[e.armas[k]].nome, "LARGAR", e.armas[k], func():
				jogo.soltar_arma(k)
				_mochila())
	_quadrado(grade, "Kit médico", "x%d" % e.kits)
	_quadrado(grade, "Gelo", "x%d" % e.gelos)
	_quadrado(grade, "Upgrade", "x%d" % e.get_meta("up", 0))
	_quadrado(grade, "Colete", "nv %d" % e.get_meta("colete", 0))
	_quadrado(grade, "Capacete", "nv %d" % e.get_meta("capacete", 0))
	h.botao(col, "FECHAR", Color("7a2c2c"), h.fechar_janela, Vector2(322, 44), 18)
