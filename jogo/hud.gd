# Interface e toques
extends CanvasLayer

const Versao = preload("res://versao.gd")

var jogo  # main.gd
var raiz: Control
var menu: Control
var titulo: Label
var texto: Label
var botoes_menu: VBoxContainer
var bt_atualizar: Button
var barra_vida: ProgressBar
var barra_fome: ProgressBar
var rotulo_dia: Label
var itens := {}
var aviso: Label
var acoes := {}       # nome -> Control redondo
var rotulos := {}
var base_joy: Panel
var bola_joy: Panel
var dedo_joy := -1
var dedo_camera := -1
var dedo_bater := -1
var centro_joy := Vector2.ZERO
var direcao := Vector2.ZERO
var dano: ColorRect
var _tween_aviso: Tween

func caixa(cor: Color, raio := 14, borda := Color(0, 0, 0, 0), larg := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.border_color = borda
	s.set_border_width_all(larg if borda.a > 0 else 0)
	return s

func _texto(pai: Node, t: String, tam: int, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	return l

func _figura(pai: Node, nome: String, pos: Vector2, tam: float) -> TextureRect:
	var i := TextureRect.new()
	i.texture = load("res://img/%s.png" % nome)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	i.position = pos
	i.size = Vector2(tam, tam)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(i)
	return i

func _painel(pai: Node, pos: Vector2, tam: Vector2) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa(Color(0.09, 0.07, 0.05, 0.72), 14, Color("8a6a3a")))
	pai.add_child(p)
	return p

func _barra(pai: Node, y: float, cor: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.position = Vector2(62, y)
	b.size = Vector2(300, 26)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", caixa(Color(0, 0, 0, 0.6), 6))
	b.add_theme_stylebox_override("fill", caixa(cor, 6, cor.lightened(0.35), 2))
	pai.add_child(b)
	return b

func _redondo(nome: String, icone: String, legenda: String, tam: float, cor: Color, canto: Vector2) -> void:
	var p := Panel.new()
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = -canto.x - tam / 2
	p.offset_right = -canto.x + tam / 2
	p.offset_top = -canto.y - tam / 2
	p.offset_bottom = -canto.y + tam / 2
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa(cor, int(tam / 2), Color(1, 0.93, 0.75, 0.85), 4))
	raiz.add_child(p)
	_figura(p, icone, Vector2(tam * 0.22, tam * 0.12), tam * 0.56)
	var l := _texto(p, legenda, 18)
	l.position = Vector2(-20, tam * 0.66)
	l.size = Vector2(tam + 40, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	acoes[nome] = p
	rotulos[nome] = l

func montar() -> void:
	dano = ColorRect.new()
	dano.color = Color(0.8, 0, 0, 0)
	dano.set_anchors_preset(Control.PRESET_FULL_RECT)
	dano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dano)
	raiz = Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	_painel(raiz, Vector2(24, 20), Vector2(354, 92))
	_texto(raiz, "❤", 26, Color("ff5468")).position = Vector2(32, 24)
	_figura(raiz, "comer", Vector2(30, 66), 32)
	barra_vida = _barra(raiz, 32, Color("d8324a"))
	barra_fome = _barra(raiz, 70, Color("d98a1c"))

	var inv := _painel(raiz, Vector2(24, 122), Vector2(354, 56))
	var x := 10.0
	for nome in ["lenha", "pedra", "ferro", "comer"]:
		_figura(inv, nome, Vector2(x, 10), 36)
		itens[nome] = _texto(inv, "0", 24)
		itens[nome].position = Vector2(x + 40, 11)
		x += 86
	rotulo_dia = _texto(raiz, "", 30, Color("ffe29a"))
	rotulo_dia.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rotulo_dia.offset_top = 22
	rotulo_dia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso = _texto(raiz, "", 30)
	aviso.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	aviso.offset_top = 70
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_redondo("bater", "bater", "BATER", 180, Color(0.55, 0.13, 0.12, 0.85), Vector2(140, 140))
	_redondo("comer", "comer", "COMER", 120, Color(0.16, 0.4, 0.2, 0.85), Vector2(320, 90))
	_redondo("fogo", "fogo", "FOGO 5", 110, Color(0.55, 0.3, 0.05, 0.85), Vector2(300, 235))
	_redondo("construir", "construir", "CASA", 120, Color(0.2, 0.28, 0.48, 0.85), Vector2(140, 320))
	_redondo("trocar", "trocar", "TROCAR", 100, Color(0.3, 0.2, 0.42, 0.9), Vector2(300, 370))
	_redondo("forjar", "ferro", "FORJAR", 100, Color(0.33, 0.33, 0.38, 0.9), Vector2(140, 465))

	base_joy = Panel.new()
	base_joy.size = Vector2(230, 230)
	base_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_joy.add_theme_stylebox_override("panel", caixa(Color(0, 0, 0, 0.22), 115, Color(1, 0.93, 0.75, 0.55), 4))
	raiz.add_child(base_joy)
	bola_joy = Panel.new()
	bola_joy.size = Vector2(100, 100)
	bola_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bola_joy.add_theme_stylebox_override("panel", caixa(Color(1, 0.93, 0.75, 0.75), 50, Color(0, 0, 0, 0.4), 4))
	raiz.add_child(bola_joy)

	menu = ColorRect.new()
	menu.color = Color(0.03, 0.05, 0.08, 0.45)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(centro)
	var quadro := PanelContainer.new()
	var estilo := caixa(Color(0.09, 0.07, 0.05, 0.88), 24, Color("c89b4a"), 5)
	estilo.set_content_margin_all(34)
	quadro.add_theme_stylebox_override("panel", estilo)
	centro.add_child(quadro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	quadro.add_child(col)
	titulo = _texto(col, "", 64, Color("ffd56a"))
	texto = _texto(col, "", 26, Color("e8dcc4"))
	for l in [titulo, texto]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botoes_menu = VBoxContainer.new()
	botoes_menu.add_theme_constant_override("separation", 12)
	col.add_child(botoes_menu)
	bt_atualizar = botao(col, "BAIXAR VERSÃO NOVA", Color("b5801c"), func(): OS.shell_open(jogo.link_novo))
	bt_atualizar.visible = false
	_texto(col, "versão %d" % Versao.CODIGO, 18, Color("a89878")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	soltar()

func botao(pai: Node, t: String, cor: Color, acao: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(440, 76)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", caixa(cor, 14, cor.lightened(0.4), 4))
	b.add_theme_stylebox_override("hover", caixa(cor, 14, cor.lightened(0.4), 4))
	b.add_theme_stylebox_override("pressed", caixa(cor.lightened(0.2), 14, Color.WHITE, 4))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b

# lista: [[texto, cor, ação], ...]
func abrir_menu(t: String, sub: String, lista: Array) -> void:
	titulo.text = t
	texto.text = sub
	for c in botoes_menu.get_children():
		c.queue_free()
	for item in lista:
		botao(botoes_menu, item[0], item[1], item[2])
	menu.visible = true
	raiz.visible = false
	soltar()

func fechar_menu() -> void:
	menu.visible = false
	raiz.visible = true
	soltar()

func soltar() -> void:
	dedo_joy = -1
	dedo_camera = -1
	dedo_bater = -1
	direcao = Vector2.ZERO
	var tela := get_viewport().get_visible_rect().size
	centro_joy = Vector2(200, tela.y - 190)

func avisar(t: String) -> void:
	aviso.text = t
	aviso.modulate.a = 1.0
	if _tween_aviso:
		_tween_aviso.kill()
	_tween_aviso = create_tween()
	_tween_aviso.tween_interval(2.0)
	_tween_aviso.tween_property(aviso, "modulate:a", 0.0, 0.6)

func piscar_dano() -> void:
	dano.color.a = 0.4
	create_tween().tween_property(dano, "color:a", 0.0, 0.35)

func _process(_d: float) -> void:
	if not base_joy:
		return
	base_joy.position = centro_joy - base_joy.size / 2
	bola_joy.position = centro_joy + direcao * 85.0 - bola_joy.size / 2

func _input(e: InputEvent) -> void:
	if not jogo.rodando:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			for nome in acoes:
				var p: Control = acoes[nome]
				if p.visible and p.get_global_rect().has_point(e.position):
					p.pivot_offset = p.size / 2
					p.scale = Vector2(0.9, 0.9)
					create_tween().tween_property(p, "scale", Vector2.ONE, 0.15)
					if nome == "bater":
						dedo_bater = e.index
					jogo.acao(nome)
					return
			if e.position.x < get_viewport().get_visible_rect().size.x * 0.45 and dedo_joy == -1:
				dedo_joy = e.index
				centro_joy = e.position
			elif dedo_camera == -1:
				dedo_camera = e.index
		elif e.index == dedo_joy:
			var cam := dedo_camera
			var bat := dedo_bater
			soltar()
			dedo_camera = cam
			dedo_bater = bat
		elif e.index == dedo_camera:
			dedo_camera = -1
		elif e.index == dedo_bater:
			dedo_bater = -1
	elif e is InputEventScreenDrag:
		if e.index == dedo_joy:
			direcao = ((e.position - centro_joy) / 90.0).limit_length(1.0)
		elif e.index == dedo_camera:
			jogo.girar(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		var teclas := {KEY_SPACE: "bater", KEY_E: "comer", KEY_F: "fogo", KEY_C: "construir", KEY_T: "trocar", KEY_G: "forjar"}
		if teclas.has(e.keycode):
			jogo.acao(teclas[e.keycode])
