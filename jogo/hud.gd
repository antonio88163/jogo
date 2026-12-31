# Telas do lobby e controles da partida (HUD editável)
extends CanvasLayer

const B = preload("res://boneco.gd")
const Versao = preload("res://versao.gd")
const LARANJA := Color("ff9d2e")
const CIANO := Color("45e0d8")
const FUNDO := Color(0.05, 0.08, 0.12, 0.86)

# id: [x, y (fração da tela), tamanho, opacidade]
const PADRAO := {
	"joy": [0.14, 0.73, 190, 1.0], "correr": [0.14, 0.45, 68, 0.9], "fogo": [0.855, 0.64, 132, 1.0], "fogo2": [0.065, 0.42, 90, 0.8],
	"mira": [0.94, 0.45, 86, 1.0], "pular": [0.945, 0.67, 88, 1.0], "agachar": [0.865, 0.885, 84, 1.0], "deitar": [0.945, 0.87, 84, 1.0],
	"recarga": [0.775, 0.81, 80, 1.0], "gelo": [0.755, 0.58, 82, 1.0], "kit": [0.29, 0.87, 80, 1.0], "mochila": [0.045, 0.91, 80, 1.0],
	"arma0": [0.40, 0.835, 148, 0.9], "arma1": [0.50, 0.835, 148, 0.9], "arma2": [0.60, 0.835, 148, 0.9],
	"vida": [0.50, 0.945, 370, 1.0], "mapa": [0.925, 0.17, 180, 0.95],
}
const NOMES_HUD := {"joy": "Direcional", "correr": "Correr", "fogo": "Atirar", "fogo2": "Atirar (esquerda)", "mira": "Mira", "pular": "Pular",
	"agachar": "Agachar", "deitar": "Deitar", "recarga": "Recarregar", "gelo": "Barreira", "kit": "Curar", "mochila": "Mochila",
	"arma0": "Arma 1", "arma1": "Arma 2", "arma2": "Pistola", "vida": "Barra de vida", "mapa": "Minimapa"}
const PROPORCAO := {"arma0": 0.72, "arma1": 0.72, "arma2": 0.72, "vida": 0.12}

var jogo
var _fotos := {}
var tela: Control      # menus
var raiz: Control      # controles da partida
var janela: Control    # mochila aberta
var mira: Control
var botoes := {}
var trocar: Button
var saltar_b: Button
var rotulo_topo: Label
var rotulo_zona: Label
var aviso: Label
var feed: Label
var dano: ColorRect
var direcao := Vector2.ZERO
var centro_joy := Vector2.ZERO
var bola := Vector2.ZERO
var dedo_joy := -1
var dedos := {}        # dedo -> id do botão ou "olhar"
var atirando := false
var puxada := 0.0      # quanto o dedo subiu desde que apertou atirar (puxar capa)
var pulou := false
var marca := 0.0
var marca_cabeca := false
var linhas := []
var editando := false
var escolhido := "fogo"
var voltar_editor: Callable
var _tw: Tween


func caixa(cor: Color, raio := 10, borda := Color(0, 0, 0, 0), larg := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.border_color = borda
	s.set_border_width_all(larg if borda.a > 0 else 0)
	s.set_content_margin_all(14)
	return s


func texto(pai: Node, t: String, tam: int, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	pai.add_child(l)
	return l


func botao(pai: Node, t: String, cor: Color, acao: Callable, tam := Vector2(300, 64), fonte := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = tam
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fonte)
	for e in ["normal", "hover"]:
		b.add_theme_stylebox_override(e, _estilo(cor))
	b.add_theme_stylebox_override("pressed", _estilo(cor.lightened(0.2)))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b


func _estilo(cor: Color) -> StyleBoxFlat:
	var s := caixa(cor, 6)
	s.border_color = cor.lightened(0.45)
	s.border_width_left = 6
	s.border_width_bottom = 2
	s.set_content_margin_all(4)
	return s


func _cheio() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


# prende num canto: a = âncora (0..1), p = deslocamento
func _em(c: Control, a: Vector2, p: Vector2) -> Control:
	var tam := c.size  # guarda antes: mexer nas âncoras muda o tamanho
	c.anchor_left = a.x
	c.anchor_right = a.x
	c.anchor_top = a.y
	c.anchor_bottom = a.y
	c.offset_left = p.x
	c.offset_top = p.y
	c.offset_right = p.x + tam.x
	c.offset_bottom = p.y + tam.y
	return c


func tamanho_tela() -> Vector2:
	return raiz.get_viewport_rect().size


# ---------- montagem ----------

func montar() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	raiz = _cheio()
	dano = ColorRect.new()
	dano.color = Color(0.8, 0.05, 0.0, 0.0)
	dano.set_anchors_preset(Control.PRESET_FULL_RECT)
	dano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(dano)
	mira = Control.new()
	mira.set_anchors_preset(Control.PRESET_FULL_RECT)
	mira.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mira.draw.connect(_desenhar_mira)
	raiz.add_child(mira)
	for id in PADRAO:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.clip_contents = id == "mapa"
		c.draw.connect(_desenhar.bind(id))
		raiz.add_child(c)
		botoes[id] = c
	rotulo_topo = texto(raiz, "", 24, Color("ffffff"))
	rotulo_topo.position = Vector2(22, 14)
	rotulo_zona = texto(raiz, "", 20, Color("9fd0ff"))
	rotulo_zona.position = Vector2(22, 48)
	feed = texto(raiz, "", 17, Color("e8e8e8"))
	feed.position = Vector2(22, 82)
	aviso = texto(raiz, "", 25)
	aviso.size = Vector2(900, 36)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_em(aviso, Vector2(0.5, 0), Vector2(-450, 92))
	saltar_b = botao(raiz, "SALTAR", Color("d9791a"), func(): pass, Vector2(230, 110), 36)
	saltar_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_em(saltar_b, Vector2(1, 1), Vector2(-290, -220))
	trocar = botao(raiz, "", Color(0.72, 0.42, 0.08, 0.92), jogo.trocar_arma_chao, Vector2(290, 58), 21)
	_em(trocar, Vector2(0.5, 0.5), Vector2(90, 40))
	var pa := botao(raiz, "II", Color(0.1, 0.12, 0.16, 0.7), pausar, Vector2(62, 50))
	_em(pa, Vector2(1, 0), Vector2(-304, 16))
	botoes["pausa"] = pa
	tela = _cheio()
	janela = _cheio()
	aplicar_layout()
	soltar()


func _dados(id: String) -> Array:
	var d = jogo.perfil.hud.get(id)
	return d if d is Array and d.size() == 4 else PADRAO[id]


func aplicar_layout() -> void:
	var t := tamanho_tela()
	for id in PADRAO:
		var d := _dados(id)
		var c: Control = botoes[id]
		c.size = Vector2(d[2], d[2] * PROPORCAO.get(id, 1.0))
		c.position = Vector2(d[0] * t.x, d[1] * t.y) - c.size / 2
		c.modulate.a = d[3]    # invisível continua aceitando toque
		c.queue_redraw()
	_joy_parado()


# ---------- desenho dos botões (ícones próprios) ----------

func _rotulo(c: Control, p: Vector2, t: String, tam: int, cor := Color.WHITE, largura := 200.0) -> void:
	var f := ThemeDB.fallback_font
	var o := p - Vector2(largura / 2, -tam * 0.36)
	c.draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_CENTER, largura, tam, 5, Color(0, 0, 0, 0.8))
	c.draw_string(f, o, t, HORIZONTAL_ALIGNMENT_CENTER, largura, tam, cor)


func silhueta(c: CanvasItem, tipo: String, o: Vector2, k: float, cor: Color) -> void:
	var foto := "res://icones/%s.png" % tipo
	if not _fotos.has(tipo) and ResourceLoader.exists(foto):
		_fotos[tipo] = load(foto)    # guardada: sem isso a imagem some e fica um quadrado branco
	if _fotos.has(tipo):
		var tam := Vector2(100, 40) * k
		c.draw_texture_rect(_fotos[tipo], Rect2(o - tam / 2, tam), false, Color(1, 1, 1, cor.a))
		return
	# desenho da arma numa grade de 100 x 40, centrada em o
	var partes := {
		"pistola": [[30, 8, 40, 10], [34, 18, 12, 18], [46, 18, 10, 4]],
		"smg": [[20, 10, 52, 12], [72, 13, 14, 5], [30, 22, 10, 14], [52, 22, 9, 17], [8, 12, 12, 6]],
		"rifle": [[24, 12, 46, 11], [70, 14, 28, 5], [4, 13, 20, 14], [34, 23, 9, 13], [52, 23, 11, 16], [36, 7, 26, 4]],
		"escopeta": [[22, 12, 36, 12], [58, 13, 40, 6], [60, 21, 24, 5], [2, 15, 20, 13], [32, 24, 9, 12]],
		"sniper": [[24, 15, 40, 9], [64, 17, 36, 4], [2, 16, 22, 14], [30, 4, 36, 7], [38, 11, 4, 4], [54, 11, 4, 4], [44, 24, 9, 10]],
	}
	for r in partes.get(tipo, []):
		c.draw_rect(Rect2(o + Vector2(r[0] - 50, r[1] - 20) * k, Vector2(r[2], r[3]) * k), cor)


func _desenhar(id: String) -> void:
	var c: Control = botoes[id]
	var m := c.size / 2
	var r := c.size.x / 2
	var e = jogo.eu
	if id == "mapa":
		_desenhar_mapa(c)
		return
	if id == "vida":
		var vida: float = e.vida if e else 100.0
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0, 0, 0, 0.55))
		var cor := Color("e8f4ff") if vida > 60 else (Color("ffd36b") if vida > 30 else Color("ff6a55"))
		c.draw_rect(Rect2(Vector2(3, 3), Vector2((c.size.x - 6) * vida / 100.0, c.size.y - 6)), cor)
		for i in range(1, 4):
			c.draw_line(Vector2(c.size.x * i / 4.0, 0), Vector2(c.size.x * i / 4.0, c.size.y), Color(0, 0, 0, 0.35), 2)
		_rotulo(c, m, str(ceili(vida)), int(c.size.y * 0.62), Color("101820") if vida > 55 else Color.WHITE)
		return
	if id.begins_with("arma"):
		var k := int(id.substr(4))
		var tipo: String = e.armas[k] if e else ["rifle", "sniper", "pistola"][k]
		var sel: bool = e != null and k == e.atual
		c.draw_style_box(caixa(Color(0.06, 0.09, 0.13, 0.72), 6, LARANJA if sel else Color(1, 1, 1, 0.28), 3 if sel else 2), Rect2(Vector2.ZERO, c.size))
		if tipo == "":
			_rotulo(c, m, "vazio", 16, Color(1, 1, 1, 0.45))
			return
		silhueta(c, tipo, Vector2(m.x, c.size.y * 0.4), c.size.x / 145.0, LARANJA if sel else Color(0.9, 0.93, 0.97))
		var muni := "%d / %d" % [e.balas[k], e.reserva[k]] if e else "30 / 60"
		if sel and e.recarga > 0:
			muni = "recarregando"
		_rotulo(c, Vector2(m.x, c.size.y * 0.8), muni, int(c.size.y * 0.24))
		return
	if id == "joy":
		c.draw_circle(m, r, Color(0, 0, 0, 0.16))
		c.draw_arc(m, r - 2, 0, TAU, 64, Color(1, 1, 1, 0.4), 3)
		for i in 4:
			var d := Vector2.UP.rotated(i * PI / 2)
			c.draw_colored_polygon(PackedVector2Array([m + d * r * 0.86, m + d.rotated(0.14) * r * 0.72, m + d.rotated(-0.14) * r * 0.72]), Color(1, 1, 1, 0.55))
		c.draw_circle(m + bola, r * 0.4, Color(1, 1, 1, 0.55))
		return
	var ativo := false
	if e:
		ativo = (id == "agachar" and e.agacha) or (id == "deitar" and e.deitado) or (id == "correr" and jogo.correndo_travado) or (id == "mira" and jogo.mirando) or (id.begins_with("fogo") and atirando)
	c.draw_circle(m, r, Color(0.05, 0.08, 0.12, 0.45))
	c.draw_arc(m, r - 2, 0, TAU, 48, LARANJA if ativo else Color(1, 1, 1, 0.6), 3)
	if id.begins_with("fogo"):
		c.draw_circle(m, r * 0.82, Color(1.0, 0.45, 0.1, 0.55 if ativo else 0.3))
	var w := maxf(3.0, r * 0.09)
	var br := Color(1, 1, 1, 0.95)
	var l := func(a: Vector2, b: Vector2): c.draw_line(m + a * r, m + b * r, br, w, true)
	var cab := func(a: Vector2): c.draw_circle(m + a * r, r * 0.12, br)
	match id:
		"fogo", "fogo2":
			if e and e.atual < 0:    # sem arma: punho fechado
				for k in 4:    # nós dos dedos
					c.draw_style_box(caixa(br, int(r * 0.09)), Rect2(m + Vector2(-0.42 + k * 0.2, -0.36) * r, Vector2(0.18, 0.4) * r))
				c.draw_style_box(caixa(br, int(r * 0.14)), Rect2(m + Vector2(-0.42, 0.07) * r, Vector2(0.78, 0.27) * r))
				c.draw_style_box(caixa(br, int(r * 0.08)), Rect2(m + Vector2(-0.24, 0.36) * r, Vector2(0.46, 0.18) * r))
				c.draw_line(m + Vector2(-0.36, 0.12) * r, m + Vector2(0.16, 0.12) * r, Color(0.5, 0.22, 0.05), w * 0.7)
			else:
				for i in 3:
					var x := (i - 1) * 0.3
					c.draw_rect(Rect2(m + Vector2(x - 0.09, -0.18) * r, Vector2(0.18, 0.55) * r), br)
					c.draw_circle(m + Vector2(x, -0.18) * r, r * 0.09, br)
		"mira":
			c.draw_arc(m, r * 0.42, 0, TAU, 32, br, w)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				l.call(d * 0.22, d * 0.6)
		"pular":
			for y in [-0.3, 0.1]:
				l.call(Vector2(-0.38, y + 0.25), Vector2(0, y - 0.1))
				l.call(Vector2(0, y - 0.1), Vector2(0.38, y + 0.25))
		"correr":
			for x in [-0.25, 0.2]:
				l.call(Vector2(x - 0.2, 0.3), Vector2(x + 0.15, 0))
				l.call(Vector2(x + 0.15, 0), Vector2(x - 0.2, -0.3))
		"agachar":
			cab.call(Vector2(0.05, -0.42))
			l.call(Vector2(0, -0.28), Vector2(-0.18, 0.12))
			l.call(Vector2(-0.18, 0.12), Vector2(0.28, 0.12))
			l.call(Vector2(0.28, 0.12), Vector2(0.18, 0.48))
			l.call(Vector2(-0.18, 0.12), Vector2(-0.38, 0.48))
		"deitar":
			cab.call(Vector2(0.45, 0.02))
			l.call(Vector2(0.3, 0.12), Vector2(-0.15, 0.2))
			l.call(Vector2(-0.15, 0.2), Vector2(-0.55, 0.22))
			l.call(Vector2(-0.6, 0.38), Vector2(0.6, 0.38))
		"recarga":
			c.draw_arc(m, r * 0.42, 0.5, TAU - 0.3, 32, br, w)
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(0.62, -0.1) * r, m + Vector2(0.22, -0.1) * r, m + Vector2(0.42, 0.2) * r]), br)
		"gelo":
			for i in 3:
				var x := -0.42 + i * 0.3
				var topo := -0.38 if i == 1 else -0.2
				c.draw_colored_polygon(PackedVector2Array([m + Vector2(x, 0.3) * r, m + Vector2(x, topo) * r, m + Vector2(x + 0.12, topo - 0.14) * r, m + Vector2(x + 0.24, topo) * r, m + Vector2(x + 0.24, 0.3) * r]), CIANO)
			_rotulo(c, m + Vector2(0.4, 0.55) * r, str(e.gelos) if e else "1", int(r * 0.45))
		"kit":
			c.draw_style_box(caixa(Color("e8f4ff"), int(r * 0.12)), Rect2(m + Vector2(-0.45, -0.34) * r, Vector2(0.9, 0.7) * r))
			c.draw_rect(Rect2(m + Vector2(-0.09, -0.24) * r, Vector2(0.18, 0.5) * r), Color("e0463a"))
			c.draw_rect(Rect2(m + Vector2(-0.25, -0.08) * r, Vector2(0.5, 0.18) * r), Color("e0463a"))
			_rotulo(c, m + Vector2(0.45, 0.6) * r, str(e.kits) if e else "1", int(r * 0.45))
		"mochila":
			c.draw_arc(m + Vector2(0, -0.28) * r, r * 0.2, PI, TAU, 16, br, w)
			c.draw_style_box(caixa(br, int(r * 0.2)), Rect2(m + Vector2(-0.36, -0.3) * r, Vector2(0.72, 0.8) * r))
			c.draw_rect(Rect2(m + Vector2(-0.22, 0.08) * r, Vector2(0.44, 0.26) * r), Color(0.1, 0.14, 0.2))


func _desenhar_mira() -> void:
	var e = jogo.eu
	if editando or not e or e.estado != "chao" or not e.vivo:
		return
	var c := mira.size / 2
	if jogo.luneta():
		var r := mira.size.y * 0.4
		var w := mira.size.x
		mira.draw_arc(c, r + w, 0, TAU, 128, Color(0.01, 0.015, 0.02, 0.97), w * 2)
		mira.draw_arc(c, r, 0, TAU, 96, Color("12161c"), 16)
		mira.draw_arc(c, r - 11, 0, TAU, 96, Color(CIANO, 0.6), 2)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			mira.draw_line(c + d * 26, c + d * (r - 12), Color(0, 0, 0, 0.8), 2)
		mira.draw_circle(c, 3, Color(1, 0.3, 0.2))
	elif e.atual >= 0:
		var a := 7.0 if jogo.mirando else 13.0
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			mira.draw_line(c + d * a, c + d * (a + 10), Color(1, 0.22, 0.15) if jogo.travado else Color(1, 1, 1, 0.9), 2.5)
		mira.draw_circle(c, 2.0, Color(1, 0.4, 0.3))
	else:
		mira.draw_circle(c, 3.0, Color(1, 1, 1, 0.7))
	if marca > 0.0:
		var cor := Color(1, 0.2, 0.15) if marca_cabeca else Color(1, 1, 1)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			mira.draw_line(c + d * 8, c + d * 19, cor, 3.5)


func _desenhar_mapa(c: Control) -> void:
	c.draw_texture_rect(jogo.ilha.mapa, Rect2(Vector2.ZERO, c.size), false)
	if jogo.eu:
		var lado: float = jogo.ilha.LADO
		var k: float = c.size.x / lado
		var ponto := func(p: Vector2) -> Vector2: return (p / lado + Vector2(0.5, 0.5)) * c.size
		if not jogo.treino:
			c.draw_arc(ponto.call(jogo.centro), jogo.raio * k, 0, TAU, 64, Color(0.3, 0.6, 1.0), 3.0)
			c.draw_arc(ponto.call(jogo.centro_novo), jogo.raio_novo * k, 0, TAU, 48, Color.WHITE, 1.5)
		if jogo.aviao:
			c.draw_line(ponto.call(Vector2(jogo.aviao_de.x, jogo.aviao_de.z)), ponto.call(Vector2(jogo.aviao_ate.x, jogo.aviao_ate.z)), Color(1, 1, 1, 0.6), 1.5)
		var pos: Vector3 = jogo.aviao.position if jogo.eu.estado == "aviao" and jogo.aviao else jogo.eu.pos
		var p: Vector2 = ponto.call(Vector2(pos.x, pos.z))
		var f := Vector2(0, -1).rotated(-jogo.cam_giro)
		c.draw_colored_polygon(PackedVector2Array([p + f * 10, p + f.rotated(2.5) * 7, p + f.rotated(-2.5) * 7]), Color(1, 0.85, 0.2))
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(1, 1, 1, 0.7), false, 2.0)


# ---------- telas ----------

func _limpar(no: Control) -> void:
	for c in no.get_children():
		no.remove_child(c)
		c.queue_free()


func _limpar_tela(fundo := Color(0, 0, 0, 0)) -> void:
	_limpar(tela)
	_limpar(janela)
	janela.visible = false
	tela.visible = true
	raiz.visible = false
	editando = false
	soltar()
	if fundo.a > 0:
		var f := ColorRect.new()
		f.color = fundo
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
		tela.add_child(f)


func _painel(pai: Control, tam: Vector2, a: Vector2, p: Vector2) -> VBoxContainer:
	var painel := PanelContainer.new()
	painel.size = tam
	painel.add_theme_stylebox_override("panel", caixa(FUNDO, 10, Color(1, 1, 1, 0.16)))
	pai.add_child(painel)
	_em(painel, a, p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	painel.add_child(col)
	return col


func _medidor(pai: Node, nome: String, v: float) -> void:
	var lin := HBoxContainer.new()
	pai.add_child(lin)
	texto(lin, nome, 17, Color("aebbd0")).custom_minimum_size = Vector2(130, 0)
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(190, 12)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.show_percentage = false
	b.value = clampf(v, 4, 100)
	b.add_theme_stylebox_override("background", caixa(Color(1, 1, 1, 0.12), 3))
	b.add_theme_stylebox_override("fill", caixa(CIANO, 3))
	lin.add_child(b)


func _medidores(pai: Node, tipo: String) -> void:
	var a: Dictionary = jogo.ARMAS[tipo]
	_medidor(pai, "Dano", a.dano * a.n * 1.15)
	_medidor(pai, "Cadência", 100.0 - a.cad * 66.0)
	_medidor(pai, "Alcance", a.alc / 2.2)
	_medidor(pai, "Precisão", 100.0 - a.esp * 1400.0)


func mostrar_lobby() -> void:
	_limpar_tela()
	jogo.mostrar_arma("")
	var p: Dictionary = jogo.perfil
	var cartao := _painel(tela, Vector2(360, 112), Vector2(0, 0), Vector2(22, 18))
	texto(cartao, "%s   •   nível %d" % [p.nome, jogo.nivel()], 27, LARANJA)
	var xp := ProgressBar.new()
	xp.custom_minimum_size = Vector2(320, 8)
	xp.show_percentage = false
	xp.max_value = 300
	xp.value = int(p.xp) % 300
	xp.add_theme_stylebox_override("background", caixa(Color(1, 1, 1, 0.12), 3))
	xp.add_theme_stylebox_override("fill", caixa(LARANJA, 3))
	cartao.add_child(xp)
	texto(cartao, "Partidas %d   Vitórias %d   Abates %d" % [p.partidas, p.vitorias, p.abates], 17, Color("cfd8e8"))
	var itens_menu := [["PERSONAGEM", mostrar_visual], ["ARSENAL", mostrar_arsenal], ["TREINO", _treinar], ["CONFIGURAÇÕES", mostrar_config]]
	for i in itens_menu.size():
		var b := botao(tela, itens_menu[i][0], Color(0.09, 0.13, 0.19, 0.88), itens_menu[i][1], Vector2(250, 66), 22)
		_em(b, Vector2(0, 0.5), Vector2(22, -120 + i * 78))
	var titulo := texto(tela, "ILHA FINAL", 56, Color.WHITE)
	titulo.size = Vector2(440, 70)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_em(titulo, Vector2(1, 0), Vector2(-466, 14))
	var sub := texto(tela, "24 caem na ilha, só 1 sai", 20, LARANJA)
	sub.size = Vector2(440, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_em(sub, Vector2(1, 0), Vector2(-466, 86))
	var d := botao(tela, "SOLO contra bots  •  " + ["FÁCIL", "MÉDIO", "DIFÍCIL"][int(p.dificuldade)], Color(0.09, 0.13, 0.19, 0.88), func():
		p.dificuldade = (int(p.dificuldade) + 1) % 3
		jogo.salvar_perfil()
		mostrar_lobby(), Vector2(370, 60), 20)
	_em(d, Vector2(1, 1), Vector2(-392, -200))
	var c := botao(tela, "JOGAR", Color("e07f14"), func():
		jogo.treino = false
		jogo.comecar(), Vector2(370, 108), 48)
	_em(c, Vector2(1, 1), Vector2(-392, -130))
	if jogo.link_novo != "":
		var n := botao(tela, "ATUALIZAR O JOGO", Color("1f7a44"), jogo.atualizacao.abrir, Vector2(370, 54), 20)
		_em(n, Vector2(1, 1), Vector2(-392, -264))
		if not jogo.atualizacao.recusado:
			jogo.atualizacao.abrir()
	var ver := texto(tela, "versão %d" % Versao.CODIGO, 14, Color("8c96a8"))
	_em(ver, Vector2(0, 1), Vector2(24, -28))


func _treinar() -> void:
	jogo.treino = true
	jogo.comecar()


func _voltar(acao: Callable) -> void:
	var b := botao(tela, "‹  VOLTAR", Color(0.09, 0.13, 0.19, 0.92), acao, Vector2(180, 58), 22)
	_em(b, Vector2(0, 0), Vector2(22, 18))


func mostrar_visual() -> void:
	_limpar_tela()
	_voltar(mostrar_lobby)
	var p: Dictionary = jogo.perfil
	var col := _painel(tela, Vector2(430, 560), Vector2(1, 0.5), Vector2(-452, -280))
	texto(col, "PERSONAGEM", 30, LARANJA)
	var nome := LineEdit.new()
	nome.text = p.nome
	nome.max_length = 12
	nome.placeholder_text = "Teu nome"
	nome.custom_minimum_size = Vector2(390, 52)
	nome.add_theme_font_size_override("font_size", 24)
	nome.text_changed.connect(func(t: String):
		p.nome = t if t.strip_edges() != "" else "Jogador"
		jogo.salvar_perfil())
	col.add_child(nome)
	var total: int = B.CONJUNTOS.size()
	var atual := int(p.conjunto) % total
	texto(col, "Roupa %d de %d" % [atual + 1, total], 18, Color("cfd8e8"))
	var linha := HBoxContainer.new()
	col.add_child(linha)
	var trocar_roupa := func(d: int):
		p.conjunto = posmod(atual + d, total)
		jogo.salvar_perfil()
		jogo.vestir()
		mostrar_visual()
	botao(linha, "‹", Color(0.13, 0.18, 0.26), trocar_roupa.bind(-1), Vector2(70, 70), 40)
	var rotulo := texto(linha, B.CONJUNTOS[atual].nome, 26, LARANJA)
	rotulo.custom_minimum_size = Vector2(238, 70)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	botao(linha, "›", Color(0.13, 0.18, 0.26), trocar_roupa.bind(1), Vector2(70, 70), 40)
	for op in [["penteado", "Cabelo", B.PENTEADOS.size()], ["cabelo", "Cor do cabelo", 5], ["pele", "Pele", 4]]:
		var chave: String = op[0]
		var n := int(p[chave]) % int(op[2])
		var valor := str(n + 1)
		if chave == "penteado":
			valor = B.PENTEADOS[n]
		botao(col, "%s:  %s   ›" % [op[1], valor], Color(0.13, 0.18, 0.26), func():
			p[chave] = (n + 1) % int(op[2])
			jogo.salvar_perfil()
			jogo.vestir()
			mostrar_visual(), Vector2(390, 58), 21)


func mostrar_arsenal(tipo := "rifle") -> void:
	_limpar_tela()
	jogo.mostrar_arma(tipo)
	_voltar(mostrar_lobby)
	var i := 0
	for t in jogo.ARMAS:
		var b := botao(tela, jogo.ARMAS[t].nome, Color("e07f14") if t == tipo else Color(0.09, 0.13, 0.19, 0.92), mostrar_arsenal.bind(t), Vector2(260, 66), 22)
		_em(b, Vector2(0, 0), Vector2(22, 100 + i * 78))
		i += 1
	var col := _painel(tela, Vector2(380, 230), Vector2(1, 1), Vector2(-404, -260))
	texto(col, jogo.ARMAS[tipo].nome, 28, LARANJA)
	texto(col, "Pente de %d balas" % jogo.ARMAS[tipo].pente, 17, Color("cfd8e8"))
	_medidores(col, tipo)


func _deslizante(pai: Node, nome: String, de: float, ate: float, v: float, mudou: Callable) -> HSlider:
	var lin := HBoxContainer.new()
	pai.add_child(lin)
	texto(lin, nome, 20).custom_minimum_size = Vector2(230, 0)
	var s := HSlider.new()
	s.min_value = de
	s.max_value = ate
	s.step = 0.05 if ate <= 3.0 else 1.0
	s.value = v
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(300, 46)
	for g in ["grabber", "grabber_highlight", "grabber_disabled"]:
		var img := GradientTexture2D.new()
		img.width = 34
		img.height = 34
		img.fill = GradientTexture2D.FILL_RADIAL
		img.fill_from = Vector2(0.5, 0.5)
		img.fill_to = Vector2(1.0, 0.5)
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.85, 0.95])
		grad.colors = PackedColorArray([LARANJA, LARANJA, Color(0, 0, 0, 0)])
		img.gradient = grad
		s.add_theme_icon_override(g, img)
	var trilho := caixa(Color(1, 1, 1, 0.2), 4)
	trilho.set_content_margin_all(4)
	s.add_theme_stylebox_override("slider", trilho)
	s.value_changed.connect(mudou)
	lin.add_child(s)
	return s


func mostrar_config() -> void:
	_limpar_tela(Color(0.02, 0.04, 0.08, 0.6))
	_voltar(mostrar_lobby)
	var p: Dictionary = jogo.perfil
	var col := _painel(tela, Vector2(600, 400), Vector2(0.5, 0.5), Vector2(-300, -200))
	texto(col, "CONFIGURAÇÕES", 30, LARANJA)
	for op in [["sens", "Sensibilidade", 0.3, 2.5], ["sens_mira", "Sensibilidade na mira", 0.2, 2.0], ["volume", "Volume", 0.0, 1.0]]:
		var chave: String = op[0]
		_deslizante(col, op[1], op[2], op[3], p[chave], func(v: float):
			p[chave] = v
			jogo.salvar_perfil())
	botao(col, "Gráficos:  %s   ›" % ["BAIXO", "MÉDIO", "ALTO"][int(p.graficos)], Color(0.13, 0.18, 0.26), func():
		p.auto = false
		p.graficos = (int(p.graficos) + 1) % 3
		jogo.salvar_perfil()
		jogo.aplicar_graficos()
		mostrar_config(), Vector2(560, 62), 22)
	botao(col, "AJUSTAR OS BOTÕES (HUD)", Color("e07f14"), editar_hud, Vector2(560, 72), 26)


# ---------- editor do HUD ----------

var _s_tam: HSlider
var _s_op: HSlider
var _nome_ed: Label


func editar_hud(voltar := Callable()) -> void:
	voltar_editor = voltar if voltar.is_valid() else mostrar_config
	_limpar_tela(Color(0.12, 0.2, 0.28, 0.75))
	editando = true
	raiz.visible = true
	_mostrar_controles(true)
	for n in [saltar_b, trocar, botoes.pausa, rotulo_topo, rotulo_zona, aviso, feed]:
		n.visible = false
	aplicar_layout()
	var col := _painel(tela, Vector2(640, 230), Vector2(0.5, 0), Vector2(-320, 10))
	_nome_ed = texto(col, "", 22, LARANJA)
	_s_tam = _deslizante(col, "Tamanho", 40, 420, 100, func(v: float): _mudar(2, v))
	_s_op = _deslizante(col, "Visibilidade", 0.0, 1.0, 1.0, func(v: float): _mudar(3, v))
	var lin := HBoxContainer.new()
	lin.add_theme_constant_override("separation", 10)
	col.add_child(lin)
	botao(lin, "SALVAR", Color("2e7d3a"), func():
		jogo.salvar_perfil()
		editando = false
		voltar_editor.call(), Vector2(190, 52), 20)
	botao(lin, "PADRÃO", Color("7a2c2c"), func():
		jogo.perfil.hud = {}
		aplicar_layout()
		_escolher_ed(escolhido), Vector2(150, 52), 20)
	for s in [["◀", Vector2(-1, 0)], ["▲", Vector2(0, -1)], ["▼", Vector2(0, 1)], ["▶", Vector2(1, 0)]]:
		botao(lin, s[0], Color(0.13, 0.18, 0.26), _empurrar.bind(s[1]), Vector2(56, 52), 20)
	_escolher_ed(escolhido)


func _escolher_ed(id: String) -> void:
	escolhido = id
	var d := _dados(id)
	_nome_ed.text = "%s   (arrasta para mover)" % NOMES_HUD[id]
	_s_tam.set_value_no_signal(d[2])
	_s_op.set_value_no_signal(d[3])


func _mudar(i: int, v: float) -> void:
	var d := _dados(escolhido).duplicate()
	d[i] = v
	jogo.perfil.hud[escolhido] = d
	aplicar_layout()


func _empurrar(dir: Vector2) -> void:
	_mover_ed(botoes[escolhido].position + botoes[escolhido].size / 2 + dir * 8.0)


func _mover_ed(p: Vector2) -> void:
	var t := tamanho_tela()
	var d := _dados(escolhido).duplicate()
	d[0] = clampf(p.x / t.x, 0.02, 0.98)
	d[1] = clampf(p.y / t.y, 0.03, 0.97)
	jogo.perfil.hud[escolhido] = d
	aplicar_layout()


# ---------- mochila ----------

func abrir_mochila() -> void:
	var e = jogo.eu
	if not e:
		return
	soltar()
	_limpar(janela)
	janela.visible = true
	var col := _painel(janela, Vector2(430, 690), Vector2(0, 0), Vector2(14, 14))
	var topo := HBoxContainer.new()
	col.add_child(topo)
	texto(topo, "MOCHILA  •  nível %d" % e.mochila, 26, LARANJA).custom_minimum_size = Vector2(320, 0)
	botao(topo, "✕", Color("7a2c2c"), fechar_janela, Vector2(68, 52), 24)
	_medidor(col, "Colete  %d" % e.colete, e.colete)
	_medidor(col, "Capacete  %d" % e.capacete, e.capacete / 0.6)
	texto(col, "Kits de cura: %d de %d" % [e.kits, jogo.maximo(e)], 19)
	texto(col, "Barreiras de gelo: %d de %d" % [e.gelos, jogo.maximo(e)], 19)
	texto(col, "Toca num item da direita para ver a arma", 14, Color("8c96a8"))
	var armas := _painel(janela, Vector2(430, 690), Vector2(1, 0), Vector2(-444, 14))
	var tem := false
	for k in 3:
		var t: String = e.armas[k]
		if t == "":
			continue
		tem = true
		texto(armas, "%s   %d / %d%s" % [jogo.ARMAS[t].nome, e.balas[k], e.reserva[k], "   (na mão)" if k == e.atual else ""], 21, LARANJA if k == e.atual else Color.WHITE)
		if k == e.atual or (e.atual < 0 and not armas.has_meta("mostrou")):
			_medidores(armas, t)
			armas.set_meta("mostrou", true)
		var lin := HBoxContainer.new()
		lin.add_theme_constant_override("separation", 10)
		armas.add_child(lin)
		botao(lin, "GUARDAR" if k == e.atual else "EQUIPAR", Color("2e7d3a"), func():
			jogo.escolher(k)
			abrir_mochila(), Vector2(190, 50), 19)
		botao(lin, "LARGAR", Color("7a2c2c"), func():
			jogo.soltar_arma(k)
			abrir_mochila(), Vector2(190, 50), 19)
	if not tem:
		texto(armas, "Nenhuma arma ainda", 22, Color("aebbd0"))


func fechar_janela() -> void:
	janela.visible = false
	_limpar(janela)


# ---------- partida ----------

func _mostrar_controles(sim: bool) -> void:
	for id in PADRAO:
		botoes[id].visible = sim
		botoes[id].queue_redraw()


func mostrar_jogo() -> void:
	_limpar(tela)
	_limpar(janela)
	janela.visible = false
	editando = false
	linhas.clear()
	feed.text = ""
	tela.visible = false
	raiz.visible = true
	for n in [botoes.pausa, rotulo_topo, rotulo_zona, aviso, feed]:
		n.visible = true
	aplicar_layout()
	soltar()


func mostrar_fim(lugar: int, abates: int, causado: int, xp: int) -> void:
	_limpar_tela(Color(0.02, 0.04, 0.08, 0.55))
	var col := _painel(tela, Vector2(520, 340), Vector2(0.5, 0.5), Vector2(-260, -170))
	var titulo := "VITÓRIA!" if lugar == 1 else "ELIMINADO"
	if jogo.treino:
		titulo = "FIM DO TREINO"
	texto(col, titulo, 54, LARANJA if lugar == 1 else Color.WHITE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var resumo := "%dº lugar de %d" % [lugar, jogo.TOTAL] if not jogo.treino else "Treino não conta nas estatísticas"
	texto(col, resumo, 26).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto(col, "Abates %d    Dano %d    +%d XP" % [abates, causado, xp], 23, CIANO).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botao(col, "JOGAR DE NOVO", Color("e07f14"), jogo.comecar, Vector2(480, 76), 28)
	botao(col, "VOLTAR AO LOBBY", Color(0.13, 0.18, 0.26), jogo.lobby, Vector2(480, 66))


func pausar() -> void:
	if not jogo.rodando or editando:
		return
	get_tree().paused = true
	jogo.process_mode = Node.PROCESS_MODE_PAUSABLE
	_limpar_tela(Color(0.02, 0.04, 0.09, 0.66))
	var col := _painel(tela, Vector2(460, 330), Vector2(0.5, 0.5), Vector2(-230, -165))
	texto(col, "PAUSA", 44, LARANJA).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botao(col, "CONTINUAR", Color("2e7d3a"), _continuar, Vector2(420, 70))
	botao(col, "AJUSTAR OS BOTÕES", Color(0.13, 0.18, 0.26), func(): editar_hud(_continuar), Vector2(420, 62))
	botao(col, "SAIR DA PARTIDA", Color("7a2c2c"), func():
		get_tree().paused = false
		jogo.lobby(), Vector2(420, 62))


func _continuar() -> void:
	get_tree().paused = false
	_limpar(tela)
	tela.visible = false
	raiz.visible = true
	editando = false
	for n in [botoes.pausa, rotulo_topo, rotulo_zona, aviso, feed]:
		n.visible = true
	aplicar_layout()


# ---------- avisos ----------

func avisar(t: String) -> void:
	if aviso.text == t and aviso.modulate.a > 0.5:
		return
	aviso.text = t
	aviso.modulate.a = 1.0
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(aviso, "modulate:a", 0.0, 0.8).set_delay(2.6)


func abate(t: String, meu := false) -> void:
	linhas.append(("▶ " if meu else "") + t)
	if linhas.size() > 4:
		linhas.pop_front()
	feed.text = "\n".join(linhas)


func piscar() -> void:
	dano.color.a = 0.28


func acerto(cabeca: bool) -> void:
	marca = 0.18
	marca_cabeca = cabeca


func _process(delta: float) -> void:
	marca -= delta
	dano.color.a = maxf(0.0, dano.color.a - delta)
	if editando or not raiz.visible or not jogo.eu:
		return
	var e = jogo.eu
	var no_chao: bool = e.estado == "chao" and e.vivo
	rotulo_topo.text = "TREINO    ABATES %d" % jogo.abates_partida if jogo.treino else "VIVOS %d    ABATES %d" % [jogo.vivos(), jogo.abates_partida]
	rotulo_topo.text += "    %d FPS" % Engine.get_frames_per_second()
	var fora: bool = no_chao and jogo._fora_da_zona(e.pos)
	rotulo_zona.text = "FORA DA ZONA!" if fora else ("" if jogo.treino or jogo.fase >= jogo.FASES.size() else "%s %ds" % ["Fechando" if jogo.fechando else "Zona fecha em", ceili(jogo.fase_t)])
	rotulo_zona.modulate = Color(1, 0.4, 0.35) if fora else Color.WHITE
	for id in PADRAO:
		botoes[id].visible = (no_chao and (id != "mira" or jogo.tem_mira())) or id == "mapa" or (id == "joy" and e.estado != "aviao")
		botoes[id].queue_redraw()
	if jogo.mirando and not jogo.tem_mira():
		jogo.mirando = false
	saltar_b.visible = e.estado == "aviao"
	trocar.visible = no_chao and not jogo.perto.is_empty()
	if trocar.visible:
		trocar.text = "TROCAR POR " + jogo.ARMAS[jogo.perto.tipo].nome.to_upper()
	mira.queue_redraw()


# ---------- toques ----------

func soltar() -> void:
	direcao = Vector2.ZERO
	bola = Vector2.ZERO
	dedo_joy = -1
	dedos.clear()
	atirando = false
	_joy_parado()


func _joy_parado() -> void:
	if botoes.has("joy"):
		var d := _dados("joy")
		var t := tamanho_tela()
		centro_joy = Vector2(d[0] * t.x, d[1] * t.y)
		botoes.joy.position = centro_joy - botoes.joy.size / 2


func _em_botao(p: Vector2) -> String:
	var achou := ""
	var melhor := 1e9
	for id in PADRAO:
		var c: Control = botoes[id]
		if id == "joy" or id == "mapa" or id == "vida" or not c.visible:
			continue
		var m := c.position + c.size / 2
		var dentro := c.get_rect().has_point(p) if id.begins_with("arma") else m.distance_to(p) <= c.size.x / 2 + 8
		if dentro and m.distance_to(p) < melhor:
			melhor = m.distance_to(p)
			achou = id
	return achou


func _apertar(id: String) -> void:
	var e = jogo.eu
	match id:
		"fogo", "fogo2":
			atirando = true
			puxada = 0.0
			jogo.curando = 0.0
			jogo.travar()
		"mira":
			if e.atual >= 0:
				jogo.mirando = not jogo.mirando
		"pular": pulou = true
		"correr": jogo.correndo_travado = not jogo.correndo_travado
		"agachar":
			e.deitado = false
			e.agacha = not e.agacha
		"deitar":
			e.agacha = false
			e.deitado = not e.deitado
		"recarga": jogo.recarregar(e)
		"kit": jogo.curar()
		"gelo": jogo.barrar(e, jogo.cam_giro)
		"mochila": abrir_mochila()
		"arma0", "arma1", "arma2": jogo.escolher(int(id.substr(4)))


func _input(ev: InputEvent) -> void:
	if editando:
		_editar_toque(ev)
		return
	if not raiz.visible or not jogo.rodando or not jogo.eu or janela.visible:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if saltar_b.visible and saltar_b.get_global_rect().has_point(ev.position):
				jogo.saltar(jogo.eu)
				return
			var b := _em_botao(ev.position)
			var t := tamanho_tela()
			var no_joy: bool = botoes.joy.visible and ev.position.distance_to(botoes.joy.position + botoes.joy.size / 2) < botoes.joy.size.x / 2
			if b != "":
				dedos[ev.index] = b
				_apertar(b)
			elif dedo_joy < 0 and (no_joy or (ev.position.x < t.x * 0.4 and ev.position.y > t.y * 0.4)):
				dedo_joy = ev.index
				jogo.correndo_travado = false
				centro_joy = ev.position
				botoes.joy.position = centro_joy - botoes.joy.size / 2
			elif not (trocar.visible and trocar.get_global_rect().has_point(ev.position)):
				dedos[ev.index] = "olhar"
		else:
			if ev.index == dedo_joy:
				dedo_joy = -1
				direcao = Vector2.ZERO
				bola = Vector2.ZERO
				_joy_parado()
			elif dedos.get(ev.index, "") in ["fogo", "fogo2"]:
				atirando = false
			dedos.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if ev.index == dedo_joy:
			var r: float = botoes.joy.size.x * 0.45
			bola = (ev.position - centro_joy).limit_length(r)
			direcao = bola / r
		# arrastar o dedo gira a câmera, inclusive enquanto atira
		elif dedos.get(ev.index, "") in ["olhar", "fogo", "fogo2"]:
			if dedos[ev.index] != "olhar":
				puxada = clampf(puxada - ev.relative.y, 0.0, 260.0)
			jogo.olhar(ev.relative)


func _editar_toque(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if ev.position.y < 250 and absf(ev.position.x - tamanho_tela().x / 2) < 330:
				return
			var melhor := 1e9
			var achou := ""
			for id in PADRAO:
				var c: Control = botoes[id]
				var d := (c.position + c.size / 2).distance_to(ev.position)
				if d < maxf(c.size.x / 2, 30) and d < melhor:
					melhor = d
					achou = id
			if achou != "":
				dedos[ev.index] = achou
				_escolher_ed(achou)
		else:
			dedos.erase(ev.index)
	elif ev is InputEventScreenDrag and dedos.has(ev.index):
		_mover_ed(ev.position)
