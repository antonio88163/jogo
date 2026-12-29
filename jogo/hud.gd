# Lobby, controles na tela, minimapa e telas de fim
extends CanvasLayer

const Versao = preload("res://versao.gd")
const OURO := Color("ffb52e")

var jogo
var tela: Control      # lobby, pausa e fim
var raiz: Control      # controles da partida
var mira: Control
var mapinha: Control
var barra_vida: ProgressBar
var barra_colete: ProgressBar
var rotulo_topo: Label
var rotulo_zona: Label
var aviso: Label
var feed: Label
var dano: ColorRect
var botoes := {}
var slots := []
var base_joy: Panel
var bola_joy: Panel
var direcao := Vector2.ZERO
var centro_joy := Vector2.ZERO
var dedo_joy := -1
var dedos := {}        # dedo -> nome do botão ou "olhar"
var atirando := false
var pulou := false
var marca := 0.0
var marca_cabeca := false
var linhas := []
var _tw: Tween


func caixa(cor: Color, raio := 14, borda := Color(0, 0, 0, 0), larg := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.border_color = borda
	s.set_border_width_all(larg if borda.a > 0 else 0)
	return s


func texto(pai: Node, t: String, tam: int, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	pai.add_child(l)
	return l


func botao(pai: Node, t: String, cor: Color, acao: Callable, tam := Vector2(300, 64), fonte := 26) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = tam
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fonte)
	for e in ["normal", "hover"]:
		b.add_theme_stylebox_override(e, caixa(cor, 12, cor.lightened(0.35), 3))
	b.add_theme_stylebox_override("pressed", caixa(cor.lightened(0.2), 12, Color.WHITE, 3))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b


func _cheio() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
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


func _redondo(nome: String, t: String, tam: float, a: Vector2, p: Vector2, cor := Color(0, 0, 0, 0.35)) -> void:
	var b := Panel.new()
	b.size = Vector2(tam, tam)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("panel", caixa(cor, int(tam / 2), Color(1, 1, 1, 0.55), 3))
	raiz.add_child(b)
	_em(b, a, p)
	var l := texto(b, t, int(clampf(tam * 0.17, 16, 26)))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	botoes[nome] = b


func _barra(cor: Color, tam: Vector2, p: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.size = tam
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", caixa(Color(0, 0, 0, 0.55), 6, Color(1, 1, 1, 0.3), 2))
	b.add_theme_stylebox_override("fill", caixa(cor, 6))
	raiz.add_child(b)
	_em(b, Vector2(0.5, 1), p)
	return b


func montar() -> void:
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
	mapinha = Control.new()
	mapinha.size = Vector2(190, 190)
	mapinha.clip_contents = true
	mapinha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mapinha.draw.connect(_desenhar_mapa)
	raiz.add_child(mapinha)
	_em(mapinha, Vector2(0, 0), Vector2(18, 18))
	rotulo_zona = texto(raiz, "", 20, Color("9fd0ff"))
	_em(rotulo_zona, Vector2(0, 0), Vector2(18, 212))
	rotulo_topo = texto(raiz, "", 28, Color("ffe2a8"))
	rotulo_topo.size = Vector2(500, 40)
	rotulo_topo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_em(rotulo_topo, Vector2(0.5, 0), Vector2(-250, 14))
	aviso = texto(raiz, "", 28)
	aviso.size = Vector2(800, 40)
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_em(aviso, Vector2(0.5, 0), Vector2(-400, 110))
	feed = texto(raiz, "", 19, Color("e8e8e8"))
	feed.size = Vector2(340, 110)
	feed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_em(feed, Vector2(1, 0), Vector2(-470, 18))
	barra_colete = _barra(Color("5fb4ff"), Vector2(360, 12), Vector2(-180, -52))
	barra_vida = _barra(Color("5ed16a"), Vector2(360, 22), Vector2(-180, -36))
	for k in 2:
		var b := botao(raiz, "", Color(0.08, 0.1, 0.14, 0.75), jogo.escolher.bind(k), Vector2(178, 66), 20)
		_em(b, Vector2(0.5, 1), Vector2(-182 + k * 186, -128))
		slots.append(b)
	_redondo("fogo", "ATIRAR", 150, Vector2(1, 1), Vector2(-200, -240), Color(0.8, 0.25, 0.1, 0.55))
	_redondo("fogo2", "ATIRAR", 96, Vector2(0, 0.5), Vector2(24, -90), Color(0.8, 0.25, 0.1, 0.45))
	_redondo("mira", "MIRA", 96, Vector2(1, 1), Vector2(-180, -360))
	_redondo("pular", "PULAR", 96, Vector2(1, 1), Vector2(-320, -130))
	_redondo("agachar", "AGACHAR", 96, Vector2(1, 1), Vector2(-430, -120))
	_redondo("recarga", "RECARGA", 90, Vector2(1, 1), Vector2(-330, -250))
	_redondo("kit", "KIT", 90, Vector2(0.5, 1), Vector2(-300, -130), Color(0.1, 0.45, 0.25, 0.55))
	_redondo("saltar", "SALTAR", 160, Vector2(1, 1), Vector2(-220, -240), Color(0.9, 0.55, 0.1, 0.7))
	var tr := botao(raiz, "", Color(0.75, 0.5, 0.1, 0.85), jogo.trocar_arma_chao, Vector2(300, 60), 22)
	_em(tr, Vector2(0.5, 0.5), Vector2(70, 60))
	botoes["trocar"] = tr
	var pa := botao(raiz, "II", Color(0, 0, 0, 0.4), pausar, Vector2(70, 56))
	_em(pa, Vector2(1, 0), Vector2(-96, 18))
	base_joy = Panel.new()
	base_joy.size = Vector2(210, 210)
	base_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_joy.add_theme_stylebox_override("panel", caixa(Color(0, 0, 0, 0.18), 105, Color(1, 1, 1, 0.35), 3))
	raiz.add_child(base_joy)
	bola_joy = Panel.new()
	bola_joy.size = Vector2(86, 86)
	bola_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bola_joy.add_theme_stylebox_override("panel", caixa(Color(1, 1, 1, 0.6), 43))
	raiz.add_child(bola_joy)
	tela = _cheio()
	soltar()


# ---------- telas ----------

func _limpar_tela(fundo := Color(0, 0, 0, 0)) -> void:
	for c in tela.get_children():
		tela.remove_child(c)
		c.queue_free()
	tela.visible = true
	raiz.visible = false
	soltar()
	if fundo.a > 0:
		var f := ColorRect.new()
		f.color = fundo
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
		tela.add_child(f)


func mostrar_lobby() -> void:
	_limpar_tela()
	var p: Dictionary = jogo.perfil
	var cartao := Panel.new()
	cartao.size = Vector2(390, 110)
	cartao.add_theme_stylebox_override("panel", caixa(Color(0.04, 0.06, 0.1, 0.82), 16, OURO, 2))
	tela.add_child(cartao)
	_em(cartao, Vector2(0, 0), Vector2(24, 22))
	texto(cartao, "VOCÊ", 30, OURO).position = Vector2(20, 10)
	texto(cartao, "Partidas %d   Vitórias %d   Abates %d" % [p.partidas, p.vitorias, p.abates], 19).position = Vector2(20, 62)
	var titulo := texto(tela, "ILHA FINAL", 66, OURO)
	titulo.size = Vector2(440, 90)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_em(titulo, Vector2(1, 0), Vector2(-470, 20))
	var sub := texto(tela, "Battle royale  •  24 na ilha, só 1 sai", 21, Color("cfe0ff"))
	sub.size = Vector2(440, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_em(sub, Vector2(1, 0), Vector2(-470, 104))
	var v := botao(tela, "TROCAR VISUAL", Color("2c3a58"), jogo.trocar_visual, Vector2(260, 60), 22)
	_em(v, Vector2(0, 1), Vector2(24, -150))
	var d := botao(tela, "BOTS: " + ["FÁCIL", "MÉDIO", "DIFÍCIL"][int(p.dificuldade)], Color("2c3a58"), jogo.trocar_dificuldade, Vector2(260, 60), 22)
	_em(d, Vector2(0, 1), Vector2(24, -80))
	var c := botao(tela, "COMEÇAR", Color("e8901a"), jogo.comecar, Vector2(360, 110), 46)
	_em(c, Vector2(1, 1), Vector2(-390, -140))
	if jogo.link_novo != "":
		var n := botao(tela, "BAIXAR VERSÃO NOVA", Color("1f7a44"), func(): OS.shell_open(jogo.link_novo), Vector2(360, 60), 22)
		_em(n, Vector2(1, 1), Vector2(-390, -215))
	var ver := texto(tela, "versão %d" % Versao.CODIGO, 15, Color("8c96a8"))
	_em(ver, Vector2(0.5, 1), Vector2(-40, -28))


func _quadro(titulo: String, sub: String) -> VBoxContainer:
	_limpar_tela(Color(0.02, 0.04, 0.09, 0.62))
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.add_child(centro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	centro.add_child(col)
	texto(col, titulo, 60, OURO).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto(col, sub, 28).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return col


func mostrar_jogo() -> void:
	linhas.clear()
	feed.text = ""
	jogo.abates_partida = 0
	tela.visible = false
	raiz.visible = true
	soltar()


func mostrar_fim(lugar: int, abates: int) -> void:
	var col := _quadro("VITÓRIA!" if lugar == 1 else "ELIMINADO", "%dº lugar de %d   •   %d abates" % [lugar, jogo.TOTAL, abates])
	botao(col, "JOGAR DE NOVO", Color("e8901a"), jogo.comecar, Vector2(420, 72))
	botao(col, "VOLTAR AO LOBBY", Color("2c3a58"), jogo.lobby, Vector2(420, 64))


func pausar() -> void:
	if not jogo.rodando:
		return
	get_tree().paused = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	var col := _quadro("PAUSA", "A partida está parada")
	botao(col, "CONTINUAR", Color("2e7d3a"), func():
		get_tree().paused = false
		tela.visible = false
		raiz.visible = true, Vector2(420, 72))
	botao(col, "SAIR DA PARTIDA", Color("7a2c2c"), func():
		get_tree().paused = false
		jogo.lobby(), Vector2(420, 64))


# ---------- avisos ----------

func avisar(t: String) -> void:
	if aviso.text == t and aviso.modulate.a > 0.5:
		return
	aviso.text = t
	aviso.modulate.a = 1.0
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(aviso, "modulate:a", 0.0, 0.8).set_delay(2.0)


func abate(t: String) -> void:
	linhas.append(t)
	if linhas.size() > 4:
		linhas.pop_front()
	feed.text = "\n".join(linhas)


func piscar() -> void:
	dano.color.a = 0.3


func acerto(cabeca: bool) -> void:
	marca = 0.18
	marca_cabeca = cabeca


# ---------- desenho ----------

func _desenhar_mira() -> void:
	if not jogo.eu or jogo.eu.estado != "chao":
		return
	var c := mira.size / 2
	var a := 8.0 if jogo.mirando else 14.0
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		mira.draw_line(c + d * a, c + d * (a + 11), Color(1, 1, 1, 0.9), 3.0)
	mira.draw_circle(c, 2.0, Color(1, 0.4, 0.3))
	if marca > 0.0:
		var cor := Color(1, 0.2, 0.15) if marca_cabeca else Color(1, 1, 1)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			mira.draw_line(c + d * 8, c + d * 20, cor, 4.0)


func _ponto_mapa(p: Vector2) -> Vector2:
	return (p / jogo.ilha.LADO + Vector2(0.5, 0.5)) * mapinha.size


func _desenhar_mapa() -> void:
	if not jogo.eu:
		return
	mapinha.draw_texture_rect(jogo.ilha.mapa, Rect2(Vector2.ZERO, mapinha.size), false)
	var k: float = mapinha.size.x / jogo.ilha.LADO
	mapinha.draw_arc(_ponto_mapa(jogo.centro), jogo.raio * k, 0, TAU, 64, Color(0.3, 0.6, 1.0), 3.0)
	mapinha.draw_arc(_ponto_mapa(jogo.centro_novo), jogo.raio_novo * k, 0, TAU, 48, Color.WHITE, 1.5)
	if jogo.aviao:
		mapinha.draw_line(_ponto_mapa(Vector2(jogo.aviao_de.x, jogo.aviao_de.z)), _ponto_mapa(Vector2(jogo.aviao_ate.x, jogo.aviao_ate.z)), Color(1, 1, 1, 0.5), 1.5)
	var pos: Vector3 = jogo.aviao.position if jogo.eu.estado == "aviao" else jogo.eu.pos
	var p := _ponto_mapa(Vector2(pos.x, pos.z))
	var f := Vector2(0, -1).rotated(-jogo.cam_giro)
	mapinha.draw_colored_polygon(PackedVector2Array([p + f * 10, p + f.rotated(2.5) * 7, p + f.rotated(-2.5) * 7]), Color(1, 0.85, 0.2))
	mapinha.draw_rect(Rect2(Vector2.ZERO, mapinha.size), OURO, false, 3.0)


func _process(delta: float) -> void:
	marca -= delta
	dano.color.a = maxf(0.0, dano.color.a - delta)
	if not raiz.visible or not jogo.eu:
		return
	var e = jogo.eu
	var no_chao: bool = e.estado == "chao"
	barra_vida.value = e.vida
	barra_colete.value = e.colete
	rotulo_topo.text = "VIVOS %d    ABATES %d" % [jogo.vivos(), jogo.abates_partida]
	var fora: bool = no_chao and jogo._fora_da_zona(e.pos)
	rotulo_zona.text = "FORA DA ZONA!" if fora else ("" if jogo.fase >= jogo.FASES.size() else "%s %ds" % ["Fechando" if jogo.fechando else "Zona fecha em", ceili(jogo.fase_t)])
	rotulo_zona.modulate = Color(1, 0.4, 0.35) if fora else Color.WHITE
	for k in 2:
		var a: String = e.armas[k]
		slots[k].text = "— vazio —" if a == "" else "%s\n%d / %d" % [jogo.ARMAS[a].nome, e.balas[k], e.reserva[k]]
		slots[k].modulate = Color(1, 0.8, 0.35) if k == e.atual else Color.WHITE
		slots[k].visible = no_chao
	for n in ["fogo", "fogo2", "mira", "pular", "agachar", "recarga", "kit"]:
		botoes[n].visible = no_chao
	botoes.saltar.visible = e.estado == "aviao"
	botoes.kit.get_child(0).text = "KIT %d" % e.kits
	botoes.recarga.get_child(0).text = "..." if e.recarga > 0 else "RECARGA"
	var tem: bool = not jogo.perto.is_empty()
	botoes.trocar.visible = tem
	if tem:
		botoes.trocar.text = "PEGAR " + jogo.ARMAS[jogo.perto.tipo].nome.to_upper()
	mira.queue_redraw()
	mapinha.queue_redraw()


# ---------- toques ----------

func soltar() -> void:
	direcao = Vector2.ZERO
	dedo_joy = -1
	dedos.clear()
	atirando = false
	_joy_parado()


func _joy_parado() -> void:
	if base_joy:
		var tam := raiz.get_viewport_rect().size
		centro_joy = Vector2(230, tam.y - 190)
		base_joy.position = centro_joy - base_joy.size / 2
		bola_joy.position = centro_joy - bola_joy.size / 2


func _em_botao(p: Vector2) -> String:
	for n in botoes:
		if n != "trocar" and botoes[n].visible and botoes[n].get_global_rect().has_point(p):
			return n
	return ""


func _input(ev: InputEvent) -> void:
	if not raiz.visible or not jogo.rodando:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			var b := _em_botao(ev.position)
			if b != "":
				dedos[ev.index] = b
				match b:
					"fogo", "fogo2": atirando = true
					"mira": jogo.mirando = not jogo.mirando
					"pular": pulou = true
					"agachar": jogo.agachado = not jogo.agachado
					"recarga": jogo.recarregar(jogo.eu)
					"kit": jogo.curar()
					"saltar": jogo.saltar(jogo.eu)
			elif ev.position.x < raiz.size.x * 0.4 and ev.position.y > 250 and dedo_joy < 0:
				dedo_joy = ev.index
				centro_joy = ev.position
				base_joy.position = centro_joy - base_joy.size / 2
				bola_joy.position = centro_joy - bola_joy.size / 2
			else:
				dedos[ev.index] = "olhar"
		else:
			if ev.index == dedo_joy:
				dedo_joy = -1
				direcao = Vector2.ZERO
				_joy_parado()
			elif dedos.get(ev.index, "") in ["fogo", "fogo2"]:
				atirando = false
			dedos.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if ev.index == dedo_joy:
			var v: Vector2 = (ev.position - centro_joy).limit_length(90)
			bola_joy.position = centro_joy + v - bola_joy.size / 2
			direcao = v / 90.0
		# arrastar o dedo gira a câmera, inclusive enquanto atira
		elif dedos.get(ev.index, "") in ["olhar", "fogo", "fogo2"]:
			jogo.olhar(ev.relative)
