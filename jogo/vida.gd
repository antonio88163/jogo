# caído: assiste o time até ser salvo e volta de paraquedas; sair da partida tira pontos e XP
extends "res://equipe.gd"

const SALVAR := 6.0      # segundos do companheiro no lugar da queda
const ALCANCE := 4.0     # distância do coração para encher
const PERDE_PONTOS := 30
const PERDE_XP := 100

var caido := false
var lugar_caido := 1
var queda_pos := Vector3.ZERO
var coracoes := {}       # quem caiu -> {pos, t, no, cheio}
var imagem_coracao: ImageTexture
var vendo: Lutador
var painel_caido: CanvasLayer
var texto_caido: Label
var alerta: Label
var sair_ate := 0


func _vivos_do_time() -> Array:
	return lutadores.filter(func(l): return l != eu and _aliado(l) and l.vivo)


func _fim(lugar: int) -> void:
	# no 1x1 não tem quem salve; no 2x2 dá para assistir, mas não volta
	if not caido and not treino and eu != null and not eu.vivo and not _vivos_do_time().is_empty():
		_cair_no_time(lugar)
		return
	_fechar_caido()
	perfil.na_partida = false
	super(lugar)
	salvar_perfil()


func _cair_no_time(lugar: int) -> void:
	caido = true
	lugar_caido = lugar
	queda_pos = eu.pos
	mirando = false
	curando = 0.0
	vendo = _vivos_do_time()[0]
	painel_caido = CanvasLayer.new()
	painel_caido.layer = 20
	add_child(painel_caido)
	var w: float = get_viewport().get_visible_rect().size.x
	texto_caido = Label.new()
	texto_caido.position = Vector2(w / 2 - 260, 90)
	texto_caido.custom_minimum_size = Vector2(520, 0)
	texto_caido.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_caido.add_theme_font_size_override("font_size", 24)
	texto_caido.add_theme_color_override("font_outline_color", Color.BLACK)
	texto_caido.add_theme_constant_override("outline_size", 8)
	painel_caido.add_child(texto_caido)
	for par in [["◀", -1, w / 2 - 230], ["▶", 1, w / 2 + 110]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 34)
		b.position = Vector2(par[2], 610)
		b.size = Vector2(120, 80)
		b.pressed.connect(_trocar_visao.bind(par[1]))
		painel_caido.add_child(b)


func _trocar_visao(passo: int) -> void:
	var time := _vivos_do_time()
	if not time.is_empty():
		vendo = time[posmod(time.find(vendo) + passo, time.size())]


func _fechar_caido() -> void:
	caido = false
	if is_instance_valid(painel_caido):
		painel_caido.queue_free()


func _jogador(delta: float) -> void:
	if not caido:
		super(delta)


func _camera(k: float) -> void:
	if not caido or vendo == null:
		super(k)
		return
	eu.no.visible = false
	var olho := vendo.pos + Vector3(0, 1.8, 0)
	var v := Basis(Vector3.UP, vendo.giro) * Vector3(0.7, 0.6, 3.6)
	var d := v.length()
	var livre: float = ilha.alcance(olho, v / d, d)
	camera.position = camera.position.lerp(olho + v / d * (d if livre >= d else maxf(livre - 0.3, 0.3)), k)
	camera.look_at(olho + Basis(Vector3.UP, vendo.giro) * Vector3(0, 0, -4.0))


func _bot_decide(l: Lutador) -> void:
	super(l)
	if glad > 0 or not _aliado(l) or l.alvo != null:
		return
	# sem inimigo à vista, vai encher o coração mais perto
	var menor := INF
	for quem in coracoes:
		var d: float = l.pos.distance_to(coracoes[quem].pos)
		if d < menor:
			menor = d
			l.destino = coracoes[quem].pos


func _salvar(l: Lutador, pos: Vector3) -> void:
	if l == eu:
		_fechar_caido()
		hud.avisar("Teu time te salvou! Cai de paraquedas")
	l.vivo = true
	l.vida = 100.0
	l.morto_t = 0.0
	l.alvo = null
	l.estado = "queda"
	l.pos = pos + Vector3(0, 60.0, 0)
	l.destino = pos
	l.antes = l.pos
	l.no.position = l.pos
	l.no.visible = true


func _desenho_coracao() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for i in 64:
		for j in 64:
			var x := (i - 32) / 26.0
			var y := (28 - j) / 26.0
			if pow(x * x + y * y - 1.0, 3) - x * x * y * y * y <= 0.0:
				img.set_pixel(i, j, Color.WHITE)
	return ImageTexture.create_from_image(img)


func _sprite(cor: Color, ordem: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = imagem_coracao
	s.modulate = cor
	s.pixel_size = 0.028
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.render_priority = ordem
	return s


func _novo_coracao(l: Lutador) -> void:
	if imagem_coracao == null:
		imagem_coracao = _desenho_coracao()
	var no := Node3D.new()
	add_child(no)
	no.position = l.pos + Vector3(0, 1.6, 0)
	no.add_child(_sprite(Color(0.15, 0.15, 0.18, 0.75), 1))
	var cheio := _sprite(Color("ff2d4a"), 2)
	cheio.region_enabled = true
	cheio.visible = false
	no.add_child(cheio)
	coracoes[l] = {"pos": l.pos, "t": 0.0, "no": no, "cheio": cheio}


func _apagar_coracao(l) -> void:
	if is_instance_valid(coracoes[l].no):
		coracoes[l].no.queue_free()
	coracoes.erase(l)


func _cuidar_coracoes(delta: float) -> void:
	var valendo: bool = rodando and glad == 0 and not treino and eu != null and _aliado(eu)
	if not valendo:
		for l in coracoes.keys():
			_apagar_coracao(l)
		return
	var mapa = hud.botoes.get("mapa")
	if mapa and not mapa.draw.is_connected(_mapa_coracoes):
		mapa.draw.connect(_mapa_coracoes)
	for l in lutadores:
		if _aliado(l) and not l.vivo and not coracoes.has(l):
			_novo_coracao(l)
	for l in coracoes.keys():
		if not l in lutadores or l.vivo:
			_apagar_coracao(l)
			continue
		var c: Dictionary = coracoes[l]
		var ajudando := lutadores.any(func(o): return _aliado(o) and o.vivo and o.estado == "chao" and (o == eu or o.alvo == null) and Vector2(o.pos.x - c.pos.x, o.pos.z - c.pos.z).length() < ALCANCE)
		c.t = c.t + delta if ajudando else maxf(0.0, c.t - delta * 0.5)
		var alto := int(64 * clampf(c.t / SALVAR, 0.0, 1.0))
		c.cheio.visible = alto > 0
		c.cheio.region_rect = Rect2(0, 64 - alto, 64, alto)
		c.cheio.offset = Vector2(0, (alto - 64) / 2.0)
		if c.t >= SALVAR:
			var onde: Vector3 = c.pos
			_apagar_coracao(l)
			_salvar(l, onde)


func _mapa_coracoes() -> void:
	var c: Control = hud.botoes["mapa"]
	for l in coracoes:
		var p: Vector3 = coracoes[l].pos
		var onde: Vector2 = (Vector2(p.x, p.z) / ilha.LADO + Vector2(0.5, 0.5)) * c.size
		c.draw_texture_rect(imagem_coracao, Rect2(onde - Vector2(13, 13), Vector2(26, 26)), false, Color("ff2d4a"))


func _process(delta: float) -> void:
	super(delta)
	_partida_valendo()
	_cuidar_coracoes(delta)
	if not caido:
		return
	if not rodando or eu == null:
		_fechar_caido()
		return
	var time := _vivos_do_time()
	if lutadores.all(func(l): return _aliado(l) or not l.vivo):
		_fim(1)
		return
	if time.is_empty():
		_fim(lugar_caido)
		return
	if not vendo in time:
		vendo = time[0]
	texto_caido.text = "Assistindo %s  •  vida %d" % [vendo.nome, int(vendo.vida)]
	if coracoes.has(eu):
		texto_caido.text += "\nTeu coração: %d%%" % int(100.0 * coracoes[eu].t / SALVAR)


func _partida_valendo() -> void:
	var valendo: bool = rodando and not treino and not em_espera and glad == 0 and foto == "" and eu != null
	get_tree().quit_on_go_back = not valendo
	if valendo and not perfil.get("na_partida", false):
		perfil.na_partida = true
		salvar_perfil()
		_alertar("Se sair da partida: -%d pontos e -%d XP" % [PERDE_PONTOS, PERDE_XP])


func lobby() -> void:
	if perfil.get("na_partida", false):
		# com a partida rodando pede um segundo toque; app fechado no meio já cobra direto
		if rodando and Time.get_ticks_msec() > sair_ate:
			sair_ate = Time.get_ticks_msec() + 5000
			_alertar("Sair agora tira %d pontos e %d XP. Toca de novo para sair." % [PERDE_PONTOS, PERDE_XP])
			return
		perfil.na_partida = false
		perfil.pontos = maxi(0, int(perfil.get("pontos", 0)) - PERDE_PONTOS)
		perfil.xp = maxi(ZERO, int(perfil.xp) - PERDE_XP)
		salvar_perfil()
		_alertar("Saiu da partida: -%d pontos e -%d XP" % [PERDE_PONTOS, PERDE_XP])
	_fechar_caido()
	super()


func _alertar(t: String) -> void:
	if alerta == null:
		var camada := CanvasLayer.new()
		camada.layer = 60
		add_child(camada)
		alerta = Label.new()
		alerta.position = Vector2(40, 180)
		alerta.add_theme_font_size_override("font_size", 24)
		alerta.add_theme_color_override("font_color", Color("ffd36b"))
		alerta.add_theme_color_override("font_outline_color", Color.BLACK)
		alerta.add_theme_constant_override("outline_size", 8)
		camada.add_child(alerta)
	alerta.text = t
	alerta.show()
	var minha := t
	get_tree().create_timer(4.0).timeout.connect(func():
		if alerta.text == minha:
			alerta.hide())
