# visual novo da partida: botões, barra de vida, armas e mira colorida
extends Node

var jogo
var h


func instalar(j) -> void:
	jogo = j
	h = j.hud
	for id in h.PADRAO:
		if id == "mapa" or id == "joy":
			continue
		var c: Control = h.botoes[id]
		_soltar_desenhos(c)
		if id == "vida":
			c.draw.connect(_vida.bind(c))
		else:
			c.draw.connect(_fundo.bind(id, c))
			c.draw.connect(h._desenhar.bind(id))
			c.draw.connect(_frente.bind(id, c))
		c.queue_redraw()
	_soltar_desenhos(h.mira)
	h.mira.draw.connect(_mira)


func _soltar_desenhos(c: Control) -> void:
	for liga in c.draw.get_connections():
		c.draw.disconnect(liga.callable)


func _cor(id: String) -> Color:
	if id.begins_with("fogo"):
		return Color(1.0, 0.72, 0.18)
	if id == "gelo":
		return Color(0.35, 0.9, 1.0)
	if id == "kit":
		return Color(0.45, 1.0, 0.55)
	return Color(0.82, 0.9, 1.0)


func _fundo(id: String, c: Control) -> void:
	if id.begins_with("arma"):
		return
	var m := c.size / 2
	var r := c.size.x / 2
	c.draw_circle(m + Vector2(0, 4), r + 3.0, Color(0, 0, 0, 0.28))
	c.draw_circle(m, r, Color(0.04, 0.06, 0.1, 0.4))
	c.draw_circle(m - Vector2(0, r * 0.12), r * 0.78, Color(1, 1, 1, 0.07))


func _frente(id: String, c: Control) -> void:
	if id.begins_with("arma"):
		var k := int(id.substr(4))
		var sel: bool = jogo.eu != null and jogo.eu.atual == k
		h._rotulo(c, Vector2(14, 13), str(k + 1), 15, h.LARANJA if sel else Color(1, 1, 1, 0.7), 24.0)
		if sel:
			c.draw_rect(Rect2(0, c.size.y - 5, c.size.x, 5), h.LARANJA)
		return
	var m := c.size / 2
	var r := c.size.x / 2
	var cor := _cor(id)
	c.draw_arc(m, r + 1.0, 0, TAU, 64, Color(cor, 0.9), 3.0, true)
	c.draw_arc(m, r - 6.0, PI * 1.15, PI * 1.85, 32, Color(1, 1, 1, 0.4), 2.5, true)
	if id == "fogo":
		for i in 4:
			c.draw_arc(m, r + 8.0, i * PI / 2 + 0.25, i * PI / 2 + 0.9, 12, Color(cor, 0.75), 3.0, true)


func _vida(c: Control) -> void:
	var e = jogo.eu
	var vida: float = e.vida if e else 100.0
	var colete: float = e.colete if e else 0.0
	var alt := c.size.y
	var x := alt + 6.0
	var larg := c.size.x - x - 6.0
	c.draw_style_box(h.caixa(Color(0.04, 0.06, 0.1, 0.78), 12, Color(1, 1, 1, 0.22)), Rect2(Vector2.ZERO, c.size))
	c.draw_rect(Rect2(alt * 0.38, alt * 0.18, alt * 0.24, alt * 0.64), Color("ff5a4d"))
	c.draw_rect(Rect2(alt * 0.18, alt * 0.38, alt * 0.64, alt * 0.24), Color("ff5a4d"))
	c.draw_rect(Rect2(x, alt * 0.16, larg, alt * 0.14), Color(1, 1, 1, 0.14))
	c.draw_rect(Rect2(x, alt * 0.16, larg * clampf(colete / 100.0, 0.0, 1.0), alt * 0.14), h.CIANO)
	var cor := Color("62e06a") if vida > 60 else (Color("ffc23d") if vida > 30 else Color("ff5a4d"))
	c.draw_rect(Rect2(x, alt * 0.38, larg, alt * 0.48), Color(1, 1, 1, 0.12))
	c.draw_rect(Rect2(x, alt * 0.38, larg * clampf(vida / 100.0, 0.0, 1.0), alt * 0.48), cor)
	for i in range(1, 10):
		c.draw_line(Vector2(x + larg * i / 10.0, alt * 0.38), Vector2(x + larg * i / 10.0, alt * 0.86), Color(0, 0, 0, 0.3), 2)
	h._rotulo(c, Vector2(x + larg / 2, alt * 0.62), "%d / 100" % ceili(vida), int(alt * 0.36))


# branca-azulada solta; vermelha grudada no peito; dourada na cabeça (capa)
func _mira() -> void:
	var e = jogo.eu
	if h.editando or not e or e.estado != "chao" or not e.vivo:
		return
	var tela: Control = h.mira
	var c := tela.size / 2
	var preso: bool = jogo.travado != null
	var cabeca: bool = preso and h.puxada > 30.0
	var cor := Color(0.35, 1.0, 0.9)
	if preso:
		cor = Color(1.0, 0.82, 0.1) if cabeca else Color(1.0, 0.22, 0.18)
	if jogo.luneta():
		var r := tela.size.y * 0.36
		tela.draw_arc(c, r, 0, TAU, 96, Color(cor, 0.85), 4.0, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			tela.draw_line(c + d * 22.0, c + d * (r - 8.0), Color(cor, 0.55), 1.5, true)
	elif e.atual >= 0:
		var a := 9.0 if jogo.mirando or preso else 16.0
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			tela.draw_line(c + d * a, c + d * (a + 12.0), Color(0, 0, 0, 0.6), 6.0, true)
			tela.draw_line(c + d * a, c + d * (a + 12.0), cor, 3.0, true)
		if preso:
			tela.draw_arc(c, 27.0, 0, TAU, 48, cor, 2.5, true)
	tela.draw_circle(c, 3.0, cor)
	if h.marca > 0.0:
		var cm := Color(1.0, 0.82, 0.1) if h.marca_cabeca else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			tela.draw_line(c + d * 11.0, c + d * 23.0, cm, 4.0, true)
