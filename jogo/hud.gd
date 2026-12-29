# Interface: menus, mochila, barra de itens e toques
extends CanvasLayer

const Versao = preload("res://versao.gd")
const I = preload("res://itens.gd")
const ESPACOS := 6

var jogo
var raiz: Control
var menu: Control
var col: VBoxContainer
var mochila: Control
var grade: GridContainer
var receitas: VBoxContainer
var barra_vida: ProgressBar
var barra_fome: ProgressBar
var rotulo_dia: Label
var aviso: Label
var dano: ColorRect
var botoes := {}
var rotulo_usar: Label
var slots := []
var base_joy: Panel
var bola_joy: Panel
var direcao := Vector2.ZERO
var centro_joy := Vector2.ZERO
var dedo_joy := -1
var dedos := {}      # dedo -> {tipo, ini, pos, tempo, andou}
var usando := false
var _tw: Tween

func caixa(cor: Color, raio := 14, borda := Color(0, 0, 0, 0), larg := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.border_color = borda
	s.set_border_width_all(larg if borda.a > 0 else 0)
	return s

const OURO := Color("d9ad5a")

func texto(pai: Node, t: String, tam: int, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(l)
	return l

func figura(pai: Node, item: String, pos: Vector2, tam: float) -> TextureRect:
	var i := TextureRect.new()
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	i.position = pos
	i.size = Vector2(tam, tam)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item != "":
		i.texture = load("res://img/i_%s.png" % item)
	pai.add_child(i)
	return i

func _painel(pai: Node, pos: Vector2, tam: Vector2, cor := Color(0.07, 0.08, 0.1, 0.72)) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = tam
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa(cor, 14, Color(1, 1, 1, 0.18), 2))
	pai.add_child(p)
	return p

func _barra(y: float, cor: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.position = Vector2(66, y)
	b.size = Vector2(270, 18)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", caixa(Color(0, 0, 0, 0.6), 9))
	b.add_theme_stylebox_override("fill", caixa(cor, 9))
	raiz.add_child(b)
	return b

func _redondo(nome: String, icone: String, legenda: String, tam: float, canto: Vector2) -> void:
	var p := Panel.new()
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.offset_left = -canto.x - tam / 2
	p.offset_right = -canto.x + tam / 2
	p.offset_top = -canto.y - tam / 2
	p.offset_bottom = -canto.y + tam / 2
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", caixa(Color(0.07, 0.08, 0.1, 0.6), int(tam / 2), Color(1, 1, 1, 0.45), 3))
	raiz.add_child(p)
	figura(p, icone, Vector2(tam * 0.22, tam * 0.16), tam * 0.56)
	var l := texto(p, legenda, 16)
	l.position = Vector2(-20, tam * 0.68)
	l.size = Vector2(tam + 40, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botoes[nome] = p
	if nome == "usar":
		rotulo_usar = l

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
	_painel(raiz, Vector2(20, 18), Vector2(330, 70))
	texto(raiz, "❤", 22, Color("ff5468")).position = Vector2(32, 21)
	figura(raiz, "fruta", Vector2(30, 54), 26)
	barra_vida = _barra(28, Color("e0405a"))
	barra_fome = _barra(58, Color("eda02c"))
	rotulo_dia = texto(raiz, "", 24, Color("ffe6ae"))
	rotulo_dia.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rotulo_dia.offset_top = 16
	rotulo_dia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso = texto(raiz, "", 28)
	aviso.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	aviso.offset_top = 62
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_redondo("usar", "picareta_madeira", "USAR", 170, Vector2(130, 190))
	_redondo("pular", "pular", "PULAR", 120, Vector2(135, 370))
	_redondo("mochila", "mochila", "MOCHILA", 100, Vector2(80, 650))
	_redondo("pausa", "", "❚❚", 70, Vector2(190, 660))

	var barra := HBoxContainer.new()
	barra.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	barra.offset_left = -ESPACOS * 46 + 4
	barra.offset_right = ESPACOS * 46
	barra.offset_top = -100
	barra.offset_bottom = -12
	barra.add_theme_constant_override("separation", 4)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(barra)
	for k in ESPACOS:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(88, 88)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barra.add_child(p)
		var fig := figura(p, "", Vector2(12, 10), 64)
		var q := texto(p, "", 22)
		q.position = Vector2(40, 56)
		q.size = Vector2(44, 28)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slots.append({"painel": p, "figura": fig, "quantos": q})

	base_joy = Panel.new()
	base_joy.size = Vector2(220, 220)
	base_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_joy.add_theme_stylebox_override("panel", caixa(Color(0, 0, 0, 0.18), 110, Color(1, 1, 1, 0.35), 3))
	raiz.add_child(base_joy)
	bola_joy = Panel.new()
	bola_joy.size = Vector2(90, 90)
	bola_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bola_joy.add_theme_stylebox_override("panel", caixa(Color(1, 1, 1, 0.6), 45))
	raiz.add_child(bola_joy)
	_montar_menu()
	_montar_mochila()
	soltar()

# ---------- menus ----------

func _montar_menu() -> void:
	menu = ColorRect.new()
	menu.color = Color(0.02, 0.05, 0.1, 0.4)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(centro)
	var quadro := PanelContainer.new()
	var e := caixa(Color(0.06, 0.08, 0.11, 0.9), 26, OURO, 3)
	e.set_content_margin_all(28)
	quadro.add_theme_stylebox_override("panel", e)
	centro.add_child(quadro)
	col = VBoxContainer.new()
	col.custom_minimum_size = Vector2(520, 0)
	col.add_theme_constant_override("separation", 12)
	quadro.add_child(col)

func botao(pai: Node, t: String, cor: Color, acao: Callable, tam := Vector2(500, 66)) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_stylebox_override("normal", caixa(cor, 14, cor.lightened(0.35), 3))
	b.add_theme_stylebox_override("hover", caixa(cor, 14, cor.lightened(0.35), 3))
	b.add_theme_stylebox_override("pressed", caixa(cor.lightened(0.2), 14, Color.WHITE, 3))
	b.add_theme_stylebox_override("disabled", caixa(Color(0.2, 0.2, 0.22), 14))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b

func limpar_menu(titulo: String, sub := "") -> VBoxContainer:
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	var t := texto(col, titulo, 52, Color("ffd874"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if sub != "":
		texto(col, sub, 22, Color("cfd8e6")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.visible = true
	raiz.visible = false
	mochila.visible = false
	soltar()
	return col

func rodape() -> void:
	if jogo.link_novo != "":
		botao(col, "BAIXAR VERSÃO NOVA", Color("a8741a"), func(): OS.shell_open(jogo.link_novo))
	texto(col, "versão %d" % Versao.CODIGO, 16, Color("8c96a8")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func fechar_menu() -> void:
	menu.visible = false
	mochila.visible = false
	raiz.visible = true
	soltar()

# ---------- mochila e oficina ----------

func _montar_mochila() -> void:
	mochila = ColorRect.new()
	mochila.color = Color(0.02, 0.04, 0.08, 0.6)
	mochila.set_anchors_preset(Control.PRESET_FULL_RECT)
	mochila.visible = false
	add_child(mochila)
	var margem := MarginContainer.new()
	margem.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 30)
	mochila.add_child(margem)
	var quadro := PanelContainer.new()
	var e := caixa(Color(0.06, 0.08, 0.11, 0.96), 24, OURO, 3)
	e.set_content_margin_all(20)
	quadro.add_theme_stylebox_override("panel", e)
	margem.add_child(quadro)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 24)
	quadro.add_child(linha)
	for dados in [["MOCHILA  •  toca pra pôr na mão", 1.0], ["OFICINA  •  toca pra criar", 1.0]]:
		var lado := VBoxContainer.new()
		lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(lado)
		texto(lado, dados[0], 24, Color("ffd874"))
		var rolo := ScrollContainer.new()
		rolo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		lado.add_child(rolo)
		if grade == null:
			grade = GridContainer.new()
			grade.columns = 5
			grade.add_theme_constant_override("h_separation", 8)
			grade.add_theme_constant_override("v_separation", 8)
			rolo.add_child(grade)
		else:
			receitas = VBoxContainer.new()
			receitas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			receitas.add_theme_constant_override("separation", 8)
			rolo.add_child(receitas)
			botao(lado, "FECHAR", Color("8a3030"), fechar_menu, Vector2(200, 60))

func abrir_mochila() -> void:
	mochila.visible = true
	raiz.visible = false
	soltar()
	encher_mochila()

func encher_mochila() -> void:
	for c in grade.get_children():
		grade.remove_child(c)
		c.queue_free()
	for c in receitas.get_children():
		receitas.remove_child(c)
		c.queue_free()
	for item in jogo.inv:
		var b := botao(grade, "", Color("232a38"), jogo.equipar_item.bind(item), Vector2(108, 108))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		figura(b, item, Vector2(22, 10), 64)
		var n := texto(b, I.NOMES[item], 13, Color("cfd8e6"))
		n.position = Vector2(2, 82)
		n.size = Vector2(104, 20)
		n.clip_text = true
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if jogo.inv[item] > 1:
			texto(b, str(jogo.inv[item]), 22).position = Vector2(8, 4)
	if jogo.inv.is_empty():
		texto(grade, "Vazia. Quebra blocos pra juntar.", 20, Color("8c96a8"))
	for r in I.RECEITAS:
		var pode: bool = jogo.pode_criar(r)
		var partes := []
		for k in r[2]:
			partes.append("%s %d/%d" % [I.NOMES[k], jogo.inv.get(k, 0), r[2][k]])
		var b := botao(receitas, "", Color("2c5a34") if pode else Color("232a38"), jogo.criar.bind(r), Vector2(400, 76))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		figura(b, r[0], Vector2(10, 8), 58)
		texto(b, I.NOMES[r[0]] + ("  x%d" % r[1] if r[1] > 1 else ""), 22).position = Vector2(80, 8)
		texto(b, ", ".join(partes), 16, Color("b8f0b0") if pode else Color("8c96a8")).position = Vector2(80, 42)

# ---------- durante o jogo ----------

func atualizar_barra() -> void:
	for k in ESPACOS:
		var s: Dictionary = slots[k]
		var item: String = jogo.barra[k]
		var n: int = jogo.inv.get(item, 0)
		s.figura.texture = load("res://img/i_%s.png" % item) if item != "" else null
		s.quantos.text = str(n) if n > 1 else ""
		var sel: bool = k == jogo.selecionado
		s.painel.add_theme_stylebox_override("panel", caixa(Color(0.07, 0.08, 0.1, 0.75 if sel else 0.55), 12, OURO if sel else Color(1, 1, 1, 0.25), 5 if sel else 2))

func avisar(t: String) -> void:
	aviso.text = t
	aviso.modulate.a = 1.0
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_interval(2.2)
	_tw.tween_property(aviso, "modulate:a", 0.0, 0.6)

func piscar_dano() -> void:
	dano.color.a = 0.4
	create_tween().tween_property(dano, "color:a", 0.0, 0.35)

func soltar() -> void:
	dedo_joy = -1
	dedos.clear()
	usando = false
	direcao = Vector2.ZERO
	var tela := get_viewport().get_visible_rect().size
	centro_joy = Vector2(180, tela.y - 180)

# ponto da tela onde um dedo está parado em cima do mundo (para quebrar)
func dedo_segurando() -> Variant:
	for d in dedos.values():
		if d.tipo == "mundo" and not d.andou and d.tempo > 0.25:
			return d.pos
	return null

func _process(delta: float) -> void:
	if not base_joy:
		return
	for d in dedos.values():
		d.tempo += delta
	base_joy.position = centro_joy - base_joy.size / 2
	bola_joy.position = centro_joy + direcao * 80.0 - bola_joy.size / 2

func _cameras() -> Array:
	return dedos.keys().filter(func(k): return dedos[k].tipo == "mundo")

func _input(e: InputEvent) -> void:
	if not jogo.rodando or not raiz.visible:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_apertou(e.index, e.position)
		else:
			_soltou(e.index)
	elif e is InputEventScreenDrag:
		if e.index == dedo_joy:
			direcao = ((e.position - centro_joy) / 90.0).limit_length(1.0)
		elif dedos.has(e.index) and dedos[e.index].tipo == "mundo":
			var cams := _cameras()
			var d: Dictionary = dedos[e.index]
			if cams.size() >= 2:  # dois dedos: zoom
				var outro: Dictionary = dedos[cams[0] if cams[1] == e.index else cams[1]]
				jogo.zoom(d.pos.distance_to(outro.pos) - e.position.distance_to(outro.pos))
				d.andou = true
				outro.andou = true
			else:
				if e.position.distance_to(d.ini) > 18:
					d.andou = true
				if d.andou:
					jogo.girar(e.relative)
			d.pos = e.position
	elif e is InputEventKey:
		if e.keycode == KEY_F:
			usando = e.pressed
			if e.pressed and not e.echo:
				jogo.usar()
		elif e.pressed and not e.echo:
			if e.keycode >= KEY_1 and e.keycode <= KEY_6:
				jogo.escolher(e.keycode - KEY_1)
			elif e.keycode == KEY_I:
				abrir_mochila()

func _apertou(dedo: int, pos: Vector2) -> void:
	for nome in botoes:
		var p: Control = botoes[nome]
		if p.get_global_rect().has_point(pos):
			p.pivot_offset = p.size / 2
			p.scale = Vector2(0.9, 0.9)
			create_tween().tween_property(p, "scale", Vector2.ONE, 0.15)
			dedos[dedo] = {"tipo": nome, "tempo": 0.0, "andou": false, "ini": pos, "pos": pos}
			match nome:
				"usar":
					usando = true
					jogo.usar()
				"pular": jogo.pular()
				"mochila": abrir_mochila()
				"pausa": jogo.pausar()
			return
	for k in ESPACOS:
		if slots[k].painel.get_global_rect().has_point(pos):
			jogo.escolher(k)
			return
	if pos.x < get_viewport().get_visible_rect().size.x * 0.33 and dedo_joy == -1:
		dedo_joy = dedo
		centro_joy = pos
	else:
		dedos[dedo] = {"tipo": "mundo", "tempo": 0.0, "andou": false, "ini": pos, "pos": pos}

func _soltou(dedo: int) -> void:
	if dedo == dedo_joy:
		dedo_joy = -1
		direcao = Vector2.ZERO
		centro_joy = Vector2(180, get_viewport().get_visible_rect().size.y - 180)
	elif dedos.has(dedo):
		var d: Dictionary = dedos[dedo]
		if d.tipo == "usar":
			usando = false
		elif d.tipo == "mundo" and not d.andou and d.tempo <= 0.25:
			jogo.tocar(d.pos)
		dedos.erase(dedo)
