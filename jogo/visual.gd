# HUD: botões redondos, placar, bússola, vida, mira e animações de pulo
extends Node

const ESCURO := Color(0.05, 0.06, 0.08, 0.45)
# bonecos dos botões: cabeça e traços, em frações do raio
const FIGURAS := {
	"correr": [[0.15, -0.5], [[0.05, -0.3], [-0.15, 0.1], [0.2, 0.25], [0.1, 0.58]], [[-0.15, 0.1], [-0.35, 0.35], [-0.6, 0.35]], [[-0.3, -0.1], [0.0, -0.22], [0.45, -0.1]]],
	"pular": [[0.1, -0.5], [[0.05, -0.32], [-0.08, 0.05], [0.3, 0.1], [0.25, 0.42]], [[-0.08, 0.05], [-0.25, 0.3], [-0.5, 0.25]], [[-0.4, -0.15], [0.05, -0.2], [0.5, -0.3]]],
	"agachar": [[0.0, -0.45], [[-0.05, -0.27], [-0.2, 0.15], [0.25, 0.1], [0.25, 0.48]], [[-0.2, 0.15], [-0.05, 0.45], [-0.45, 0.48]], [[-0.1, -0.12], [0.55, -0.12]]],
	"deitar": [[0.3, -0.12], [[0.15, 0.08], [-0.2, 0.18], [-0.62, 0.22]], [[0.15, 0.08], [0.35, 0.22], [0.62, 0.05]]],
}

var jogo
var h
var topo: Control
var salto_t := 0.0
var estava := ""
var inclinado := false


func instalar(j) -> void:
	process_priority = 200
	jogo = j
	h = j.hud
	for id in h.PADRAO:
		if id == "mapa" or id == "joy":
			continue
		var c: Control = h.botoes[id]
		_soltar_desenhos(c)
		if id == "vida":
			c.draw.connect(_vida.bind(c))
		elif FIGURAS.has(id) or id.begins_with("fogo"):
			c.draw.connect(_botao.bind(id, c))
		else:
			c.draw.connect(h._desenhar.bind(id))
		c.queue_redraw()
	_soltar_desenhos(h.mira)
	h.mira.draw.connect(_mira)
	topo = Control.new()
	topo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topo.set_anchors_preset(Control.PRESET_FULL_RECT)
	topo.draw.connect(_topo)
	h.raiz.add_child(topo)


func _soltar_desenhos(c: Control) -> void:
	for liga in c.draw.get_connections():
		c.draw.disconnect(liga.callable)


func _botao(id: String, c: Control) -> void:
	var m := c.size / 2
	var r := c.size.x / 2
	var e = jogo.eu
	var ativo: bool = e != null and ((id == "agachar" and e.agacha) or (id == "deitar" and e.deitado) or (id == "correr" and jogo.correndo_travado))
	var cor := Color(1.0, 0.82, 0.15) if ativo else Color.WHITE
	c.draw_circle(m, r, ESCURO)
	c.draw_arc(m, r - 1.0, 0, TAU, 64, Color(1, 1, 1, 0.25), 2.0, true)
	if id.begins_with("fogo"):
		var d := Vector2(-0.7, -0.7)
		c.draw_line(m - d * r * 0.34, m + d * r * 0.18, cor, r * 0.26, true)
		c.draw_circle(m + d * r * 0.2, r * 0.13, cor)
		for a in [0.3, 0.8, 1.3]:
			var v := Vector2.from_angle(a)
			c.draw_line(m + v * r * 0.38, m + v * r * 0.62, cor, r * 0.07, true)
		return
	var f: Array = FIGURAS[id]
	c.draw_circle(m + Vector2(f[0][0], f[0][1]) * r, r * 0.14, cor)
	for i in range(1, f.size()):
		var pontos := PackedVector2Array()
		for p in f[i]:
			pontos.append(m + Vector2(p[0], p[1]) * r)
		c.draw_polyline(pontos, cor, r * 0.14, true)


func _vida(c: Control) -> void:
	var e = jogo.eu
	var vida: float = e.vida if e else 100.0
	var colete: float = e.colete if e else 0.0
	var w := c.size.x
	var a := c.size.y
	c.draw_rect(Rect2(Vector2.ZERO, c.size), ESCURO)
	c.draw_rect(Rect2(0, 0, w * colete / 100.0, a * 0.25), Color("a020f0"))
	c.draw_rect(Rect2(0, a * 0.68, w * clampf(vida / 100.0, 0.0, 1.0), a * 0.3), Color.WHITE if vida > 35 else Color("ff5a4d"))
	h._rotulo(c, Vector2(w / 2, a * 0.45), "HP %d/100" % ceili(vida), int(a * 0.45), Color.WHITE, w)


func _topo() -> void:
	var w := topo.size.x
	var f := ThemeDB.fallback_font
	topo.draw_rect(Rect2(w - 320, 16, 110, 36), Color(0.1, 0.65, 0.65, 0.85))
	topo.draw_rect(Rect2(w - 210, 16, 110, 36), Color(0.7, 0.12, 0.14, 0.85))
	topo.draw_string(f, Vector2(w - 306, 42), "♟ %d" % jogo.vivos(), HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	topo.draw_string(f, Vector2(w - 196, 42), "☠ %d" % jogo.abates_partida, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	# bússola
	var graus := fposmod(-rad_to_deg(jogo.cam_giro), 360.0)
	for i in range(-4, 5):
		var g := int(roundf(graus / 15.0) + i) * 15
		var x := w / 2 + (g - graus) * 3.2
		topo.draw_string_outline(f, Vector2(x - 20, 32), str(posmod(g, 360)), HORIZONTAL_ALIGNMENT_CENTER, 40, 15, 4, Color.BLACK)
		topo.draw_string(f, Vector2(x - 20, 32), str(posmod(g, 360)), HORIZONTAL_ALIGNMENT_CENTER, 40, 15)
	topo.draw_line(Vector2(w / 2, 36), Vector2(w / 2, 46), Color.WHITE, 3.0)


# branca: sem inimigo. Vermelha: em cima do inimigo, pode puxar capa
func _mira() -> void:
	var e = jogo.eu
	if h.editando or not e or e.estado != "chao" or not e.vivo:
		return
	var tela: Control = h.mira
	var c := tela.size / 2
	var cor := Color(1.0, 0.18, 0.15) if jogo.na_mira else Color.WHITE
	if jogo.luneta():
		tela.draw_arc(c, tela.size.y * 0.36, 0, TAU, 96, cor, 4.0, true)
	if e.atual >= 0:
		for i in 4:
			tela.draw_arc(c, 17.0, i * PI / 2 + 0.25, i * PI / 2 + 1.32, 10, cor, 2.5, true)
	tela.draw_circle(c, 2.5, cor)
	if h.marca > 0.0:
		var cm := Color(1.0, 0.82, 0.1) if h.marca_cabeca else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			tela.draw_line(c + d * 11.0, c + d * 22.0, cm, 3.5, true)


# roda depois do melhorias.gd: mortal ao pular do avião e mergulho na janela
func _process(delta: float) -> void:
	topo.queue_redraw()
	var e = jogo.eu
	if e == null or not jogo.rodando:
		estava = ""
		return
	if estava == "aviao" and e.estado == "queda":
		salto_t = 0.9
	estava = e.estado
	if salto_t > 0.0 and e.estado == "queda":
		salto_t -= delta
		e.no.basis = e.no.basis * Basis(Vector3.RIGHT, -TAU * smoothstep(0.0, 1.0, 1.0 - maxf(salto_t, 0.0) / 0.9))
	var alto: float = e.pos.y - maxf(jogo.ilha.altura(e.pos.x, e.pos.z), -0.5)
	if e.estado == "chao" and e.vy == 0.0 and alto > 0.15:
		e.no.rotation.x = -0.75 * clampf(alto, 0.0, 1.0)
		inclinado = true
	elif inclinado:
		e.no.rotation.x = 0.0
		inclinado = false
