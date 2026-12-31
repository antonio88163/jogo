# painel de armas e loot, vida 200, lunetas 2x/4x e mochila de um lado só
extends Node

const FUNDO := Color(0.05, 0.08, 0.11, 0.72)

var jogo
var h
var painel: Control
var lista := []


func instalar(j) -> void:
	process_priority = 210
	jogo = j
	h = j.hud
	for id in ["arma0", "arma1", "arma2", "vida"]:
		var c: Control = h.botoes[id]
		_soltar(c)
		c.draw.connect(_vida.bind(c) if id == "vida" else _arma.bind(int(id.substr(4)), c))
	_soltar(h.mira)
	h.mira.draw.connect(_mira)
	painel = Control.new()
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.set_anchors_preset(Control.PRESET_FULL_RECT)
	painel.draw.connect(_painel)
	h.raiz.add_child(painel)


func _soltar(c: Control) -> void:
	for liga in c.draw.get_connections():
		c.draw.disconnect(liga.callable)


func _txt(c: Control, p: Vector2, t: String, tam: int, cor := Color.WHITE) -> void:
	c.draw_string_outline(ThemeDB.fallback_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color.BLACK)
	c.draw_string(ThemeDB.fallback_font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _arma(k: int, c: Control) -> void:
	var e = jogo.eu
	var tipo: String = e.armas[k] if e else ""
	c.draw_rect(Rect2(Vector2.ZERO, c.size), FUNDO)
	if e and e.atual == k:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), h.LARANJA, false, 3.0)
	if tipo == "":
		return
	h.silhueta(c, tipo, Vector2(c.size.x * 0.56, c.size.y * 0.38), c.size.x / 170.0, Color.WHITE)
	_txt(c, Vector2(8, c.size.y - 12), str(e.balas[k] + e.reserva[k]), 22)
	c.draw_rect(Rect2(8, c.size.y - 8, (c.size.x - 16) * e.balas[k] / float(jogo.ARMAS[tipo].pente), 3), Color.WHITE)


func _quadro(i: int) -> Rect2:
	return Rect2(painel.size.x * 0.735 - 74 + i * 115, painel.size.y * 0.255 + 60, 110, 72)


# arma na mão em cima; loot nos quadrados de baixo
func _painel() -> void:
	var e = jogo.eu
	if e == null or e.estado != "chao":
		return
	var r := Rect2(painel.size.x * 0.735 - 74, painel.size.y * 0.255 - 130, 451, 92)
	painel.draw_rect(r, FUNDO)
	if e.atual >= 0:
		var tipo: String = e.armas[e.atual]
		_txt(painel, r.position + Vector2(14, 52), str(e.balas[e.atual]), 46)
		_txt(painel, r.position + Vector2(78, 52), "/%d" % e.reserva[e.atual], 24)
		_txt(painel, r.position + Vector2(14, 76), "Recarregando" if e.recarga > 0 else jogo.ARMAS[tipo].nome, 18)
		h.silhueta(painel, tipo, r.position + Vector2(320, 40), 1.7, Color.WHITE)
		painel.draw_rect(Rect2(r.position + Vector2(12, 83), Vector2((r.size.x - 24) * e.balas[e.atual] / float(jogo.ARMAS[tipo].pente), 4)), Color.WHITE)
	else:
		_txt(painel, r.position + Vector2(14, 55), "∞  Mãos", 30)
	for i in mini(lista.size(), 4):
		var q := _quadro(i)
		var t: String = lista[i].tipo
		painel.draw_rect(q, FUNDO)
		painel.draw_rect(q, Color(1, 0.82, 0.15, 0.8), false, 2.0)
		if jogo.ARMAS.has(t):
			h.silhueta(painel, t, q.position + Vector2(55, 28), 0.9, Color.WHITE)
			_txt(painel, q.position + Vector2(6, 64), jogo.ARMAS[t].nome, 14)
		else:
			_txt(painel, q.position + Vector2(8, 44), t.capitalize(), 18)


func _vida(c: Control) -> void:
	var e = jogo.eu
	var vida: float = e.vida if e else 100.0
	var a := c.size.y
	c.draw_rect(Rect2(Vector2.ZERO, c.size), FUNDO)
	_txt(c, Vector2(8, a * 0.55), "HP %d/200" % ceili(vida * 2.0), int(a * 0.45))
	c.draw_rect(Rect2(4, a * 0.68, (c.size.x - 8) * clampf(vida / 100.0, 0.0, 1.0), a * 0.24), Color.WHITE if vida > 35 else Color("ff5a4d"))
	if e == null:
		return
	var pecas := [["colete", e.colete, "C"], ["capacete", e.capacete, "K"]]
	for i in 2:
		var p := Vector2(c.size.x - 66 + i * 34, -30)
		var tem: bool = pecas[i][1] > 0.0
		c.draw_rect(Rect2(p, Vector2(30, 26)), Color("e0a81c") if tem else FUNDO)
		if i == 0:
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(6, 4), p + Vector2(12, 4), p + Vector2(15, 9), p + Vector2(18, 4), p + Vector2(24, 4), p + Vector2(21, 22), p + Vector2(9, 22)]), Color.WHITE)
		else:
			c.draw_circle(p + Vector2(15, 14), 9, Color.WHITE)
			c.draw_rect(Rect2(p + Vector2(5, 15), Vector2(20, 6)), Color.WHITE)
		if tem:
			_txt(c, p + Vector2(20, 26), str(e.get_meta(pecas[i][0], 1)), 15)


func _mira() -> void:
	var e = jogo.eu
	if h.editando or not e or e.estado != "chao" or not e.vivo:
		return
	var tela: Control = h.mira
	var c := tela.size / 2
	var cor := Color(1.0, 0.18, 0.15) if jogo.na_mira else Color.WHITE
	if jogo.luneta():
		var quatro: bool = e.armas[e.atual] == "sniper"
		var r := tela.size.y * (0.34 if quatro else 0.27)
		var w := tela.size.x
		if quatro:
			tela.draw_arc(c, r + w / 2, 0, TAU, 96, Color(0, 0, 0, 0.92), w)
		tela.draw_arc(c, r, 0, TAU, 96, Color("14171b"), 22.0, true)
		tela.draw_arc(c, r - 12, 0, TAU, 96, Color(0.5, 0.8, 1.0, 0.35), 2.0, true)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			tela.draw_line(c + d * 30.0, c + d * (r - 14.0), Color(0, 0, 0, 0.75), 3.0)
		_txt(tela, c + Vector2(-14, r + 40), "4x" if quatro else "2x", 24)
	elif e.atual >= 0:
		for i in 4:
			tela.draw_arc(c, 17.0, i * PI / 2 + 0.25, i * PI / 2 + 1.32, 10, cor, 3.0, true)
	tela.draw_circle(c, 3.0, cor)
	if h.marca > 0.0:
		var cm := Color(1.0, 0.82, 0.1) if h.marca_cabeca else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			tela.draw_line(c + d * 11.0, c + d * 22.0, cm, 3.5, true)


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed and jogo.rodando and h.raiz.visible and not h.janela.visible and not h.editando:
		for i in mini(lista.size(), 4):
			if _quadro(i).has_point(ev.position):
				jogo.pegar_loot(lista[i])
				lista = jogo.loot_perto()
				return


func _botao(pai: Node, t: String, acao: Callable) -> void:
	h.botao(pai, t, Color(0.16, 0.2, 0.27), acao, Vector2(330, 46), 18)


# troca a mochila grande por uma coluna só, na esquerda
func _mochila() -> void:
	for n in h.janela.get_children():
		h.janela.remove_child(n)
		n.queue_free()
	var e = jogo.eu
	var col: VBoxContainer = h._painel(h.janela, Vector2(360, 600), Vector2(0, 0), Vector2(14, 14))
	col.get_parent().set_meta("minha", true)
	h.texto(col, "MOCHILA %d" % e.mochila, 24, h.LARANJA)
	h.texto(col, "Colete nv %d    Capacete nv %d" % [e.get_meta("colete", 0), e.get_meta("capacete", 0)], 17)
	h.texto(col, "Kits %d    Gelo %d" % [e.kits, e.gelos], 17)
	for k in 3:
		if e.armas[k] != "":
			_botao(col, "Largar %s  (%d)" % [jogo.ARMAS[e.armas[k]].nome, e.balas[k] + e.reserva[k]], func():
				jogo.soltar_arma(k)
				_mochila())
	_botao(col, "Fechar", h.fechar_janela)


func _process(_delta: float) -> void:
	lista = jogo.loot_perto() if jogo.rodando else []
	painel.queue_redraw()
	if h.janela.visible and h.janela.get_child_count() > 0 and not h.janela.get_child(0).has_meta("minha"):
		_mochila()
	# esconde o clarão grande de tiro do melhorias.gd
	if jogo.get_child_count() > 0:
		var u: Node = jogo.get_child(jogo.get_child_count() - 1)
		if u.get_class() == "Node3D" and u.get_script() == null and u.get_child_count() == 3:
			u.visible = false
