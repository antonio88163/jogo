# abatido, botão de salvar, loja com moeda da partida, mais loot e painel do time
extends "res://junto.gd"

const SANGRAR := 45.0
const LEVANTAR := 5.0
const PERTO := 2.5
const CORACAO := 120.0
const PRECO := 300
const CORES := ["f2c12e", "3ddc6a", "3aa0ff", "ff7a3a"]

var camada_ab: CanvasLayer
var barra_ab: ProgressBar
var texto_ab: Label
var loja: Button
var botao_salvar: Button
var painel: Control
var salvando: Lutador
var moedas := 0
var _aviao_feito := 0


func _abatido(l) -> bool:
	return l != null and l.has_meta("abatido")


func _time() -> Array:
	return lutadores.filter(func(l): return _aliado(l))


func _tem_loja() -> bool:
	var social: Dictionary = perfil.get("social", {})
	return glad == 0 and not treino and int(social.get("equipe", 1)) >= 3


func _tem_de_pe(menos: Lutador) -> bool:
	return lutadores.any(func(o): return o != menos and _aliado(o) and o.vivo and not _abatido(o))


func _morrer(l: Lutador, de: Lutador) -> void:
	if glad == 0 and not treino and _aliado(l) and not l.has_meta("remoto") and not _abatido(l) and l.estado == "chao" and _tem_de_pe(l):
		l.set_meta("abatido", true)
		l.set_meta("sobe", 0.0)
		l.vida = 100.0
		l.agacha = true
		l.deitado = false
		l.alvo = null
		if l == eu:
			mirando = false
			curando = 0.0
		hud.avisar("%s foi abatido!" % l.nome)
		return
	if _abatido(l):
		l.remove_meta("abatido")
		l.agacha = false
	var inimigo := not _aliado(l)
	var onde := l.pos
	super(l, de)
	if inimigo and rodando and _tem_loja():
		_soltar_item("moeda", onde + Vector3(-0.8, 0.05, 0), 100)


# quem o amigo está salvando: eu (botão), bot do lado ou amigo online
func _ajudado(l: Lutador) -> bool:
	for o in lutadores:
		if o == l or not _aliado(o) or not o.vivo or _abatido(o) or o.estado != "chao" or o.pos.distance_to(l.pos) >= PERTO:
			continue
		if o == eu:
			if salvando == l:
				return true
		elif not o.has_meta("remoto"):
			return true
		elif str(_rede.get(o.get_meta("remoto"), {}).get("r", "")) == "s:" + str(Online.meu_id):
			return true
	return false


func _cuidar_abatidos(delta: float) -> void:
	for l in lutadores:
		if not rodando:
			return
		if not _abatido(l) or l.has_meta("remoto"):
			continue
		l.agacha = true
		l.deitado = false
		var ajuda := _ajudado(l)
		var sobe: float = l.get_meta("sobe")
		sobe = sobe + delta if ajuda else 0.0
		l.set_meta("sobe", sobe)
		if sobe >= LEVANTAR:
			# levanta com tudo que tinha
			l.remove_meta("abatido")
			l.agacha = false
			l.vida = 100.0
			hud.avisar("%s foi salvo!" % l.nome)
			continue
		if not ajuda:
			l.vida -= 100.0 / SANGRAR * delta
		if l.vida <= 0.0 or not _tem_de_pe(l):
			_morrer(l, null)


# quem morreu volta zerado
func _salvar(l: Lutador, pos: Vector3) -> void:
	l.armas = ["", "", ""]
	l.balas = [0, 0, 0]
	l.reserva = [0, 0, 0]
	l.atual = -1
	l.kits = 0
	l.gelos = 1
	l.colete = 0.0
	l.capacete = 0.0
	l.mochila = 0
	for n in ["colete", "capacete", "mochila"]:
		B.parte(l.no, n).visible = false
	_empunhar(l)
	super(l, pos)


func _jogador(delta: float) -> void:
	if _abatido(eu):
		hud.atirando = false
		hud.pulou = false
		mirando = false
		curando = 0.0
		gatilho = 0.0
		eu.agacha = true
		eu.deitado = false
		if eu.atual >= 0:
			eu.atual = -1
			_empunhar(eu)
	super(delta)


func escolher(k: int) -> void:
	if not _abatido(eu):
		super(k)


func curar() -> void:
	if not _abatido(eu):
		super()


func barrar(l: Lutador, giro: float) -> void:
	if not _abatido(l):
		super(l, giro)


func _soltar_item(tipo: String, p: Vector3, balas := -1) -> void:
	if tipo != "moeda":
		super(tipo, p, balas)
		return
	var no := Node3D.new()
	var giro := Node3D.new()
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.28
	c.bottom_radius = 0.28
	c.height = 0.07
	m.mesh = c
	m.material_override = M.mat(Color("ffd23a"), true)
	m.rotation.x = PI / 2
	giro.add_child(m)
	no.add_child(giro)
	no.set_meta("giro", giro)
	add_child(no)
	no.position = p
	itens.append({"tipo": tipo, "pos": p, "no": no, "balas": balas})


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	if _abatido(l):
		return false
	if i.tipo == "moeda":
		if l != eu:
			return false
		moedas += i.balas
		_tirar_item(i)
		hud.avisar("+%d moedas (%d)" % [i.balas, moedas])
		return true
	return super(l, i, trocar)


# loot extra, com muita bala. O sorteio sai da rota do avião: igual em todos os celulares
func _mais_loot() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(aviao_de)
	moedas = 0
	for p in ilha.lugares_loot:
		var lado := Vector3(rng.randf_range(0.6, 1.2), 0, rng.randf_range(-0.8, 0.8))
		var tipo := "municao"
		if rng.randf() > 0.55:
			tipo = ["smg", "rifle", "escopeta", "sniper", "kit", "kit", "colete", "capacete", "mochila"][rng.randi() % 9]
		_soltar_item(tipo, p + lado)
		if _tem_loja() and rng.randf() < 0.35:
			_soltar_item("moeda", p - lado, 50)


func _bot(l: Lutador, delta: float) -> void:
	if not _abatido(l) or l.has_meta("remoto"):
		super(l, delta)
		return
	var andar := Vector3.ZERO
	if eu and eu.vivo:
		var v := Vector3(eu.pos.x - l.pos.x, 0, eu.pos.z - l.pos.z)
		if v.length() > 1.5:
			andar = v.normalized()
			l.giro = atan2(-andar.x, -andar.z)
	_mover(l, andar * 1.5 * delta, delta)


func _bot_decide(l: Lutador) -> void:
	# bot não liga para moeda
	var guardadas := itens.filter(func(i): return i.tipo == "moeda")
	for i in guardadas:
		itens.erase(i)
	super(l)
	itens.append_array(guardadas)
	if not _aliado(l) or l.alvo != null:
		return
	for o in lutadores:
		if o != l and _abatido(o) and o.vivo:
			l.destino = o.pos
			return


func _cuidar_coracoes(delta: float) -> void:
	if _time().size() < 3:
		for l in coracoes.keys():
			_apagar_coracao(l)
		return
	var caidos := lutadores.filter(func(l): return _abatido(l) and l.estado == "chao")
	for l in caidos:
		l.estado = "abatido"
	super(delta * SALVAR / CORACAO)
	for l in caidos:
		if l.estado == "abatido":
			l.estado = "chao"


func _morto_do_time() -> Lutador:
	for l in _time():
		if l != eu and not l.vivo:
			return l
	return null


func _comprar() -> void:
	var l := _morto_do_time()
	if l == null or not eu.vivo or _abatido(eu):
		return
	if moedas < PRECO:
		hud.avisar("Faltam moedas: %d de %d" % [moedas, PRECO])
		return
	if l.has_meta("remoto"):
		if _t_reviveu > 0.0:
			return
		_reviveu = str(l.get_meta("remoto"))
		_t_reviveu = 3.0
	else:
		var onde: Vector3 = coracoes[l].pos if coracoes.has(l) else eu.pos
		if coracoes.has(l):
			_apagar_coracao(l)
		_salvar(l, onde)
	moedas -= PRECO
	hud.avisar("Comprou a volta de %s" % l.nome)


# time todo caiu: mostra o fim e volta sozinho para o lobby
func _fim(lugar: int) -> void:
	var acabou: bool = caido or eu == null or eu.vivo or _vivos_do_time().is_empty()
	var em_time := _time().size() > 1
	super(lugar)
	if acabou and em_time and lugar != 1 and glad == 0 and not treino:
		get_tree().create_timer(4.0).timeout.connect(func():
			if not rodando and not palco.visible:
				lobby())


func _botao_de(pai: Node, tam: Vector2, raio_canto: int, cor: Color) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = tam
	b.add_theme_font_size_override("font_size", 20)
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio_canto)
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)
	pai.add_child(b)
	return b


func _tela_abatido() -> void:
	camada_ab = CanvasLayer.new()
	camada_ab.layer = 25
	add_child(camada_ab)
	var w: float = get_viewport().get_visible_rect().size.x
	barra_ab = ProgressBar.new()
	barra_ab.show_percentage = false
	barra_ab.position = Vector2(w / 2 - 200, 520)
	barra_ab.size = Vector2(400, 22)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("e0202a")
	barra_ab.add_theme_stylebox_override("fill", s)
	camada_ab.add_child(barra_ab)
	texto_ab = Label.new()
	texto_ab.position = Vector2(w / 2 - 200, 485)
	texto_ab.add_theme_font_size_override("font_size", 22)
	texto_ab.add_theme_color_override("font_outline_color", Color.BLACK)
	texto_ab.add_theme_constant_override("outline_size", 7)
	camada_ab.add_child(texto_ab)
	loja = _botao_de(camada_ab, Vector2(400, 64), 10, Color("b8620f"))
	loja.position = Vector2(w / 2 - 200, 130)
	loja.pressed.connect(_comprar)
	botao_salvar = _botao_de(camada_ab, Vector2(104, 104), 52, Color("2e9d4a"))
	botao_salvar.text = "✚\nSALVAR"
	botao_salvar.pressed.connect(func():
		for o in _time():
			if o != eu and _abatido(o) and o.pos.distance_to(eu.pos) < PERTO:
				salvando = o)
	painel = Control.new()
	painel.position = Vector2(14, 250)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.draw.connect(_desenhar_time)
	camada_ab.add_child(painel)


# número, nick e barra de vida de cada um, um embaixo do outro
func _desenhar_time() -> void:
	var fonte := ThemeDB.fallback_font
	var i := 0
	for l in _time():
		var y := i * 46.0
		painel.draw_circle(Vector2(16, y + 18), 15, Color(CORES[i % 4]))
		painel.draw_string(fonte, Vector2(11, y + 25), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.BLACK)
		painel.draw_string_outline(fonte, Vector2(38, y + 17), str(l.nome), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color.BLACK)
		painel.draw_string(fonte, Vector2(38, y + 17), str(l.nome), HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		painel.draw_rect(Rect2(38, y + 23, 150, 8), Color(0, 0, 0, 0.6))
		var cor := Color("e0202a") if _abatido(l) else Color("eeeeee")
		painel.draw_rect(Rect2(38, y + 23, 1.5 * clampf(l.vida, 0.0, 100.0), 8), cor)
		i += 1


func _process(delta: float) -> void:
	super(delta)
	if camada_ab == null:
		_tela_abatido()
	if rodando and eu != null and aviao != null and not em_espera and glad == 0 and _aviao_feito != aviao.get_instance_id():
		_aviao_feito = aviao.get_instance_id()
		_mais_loot()
	# salvar um amigo
	if salvando != null and (not rodando or eu == null or not eu.vivo or _abatido(eu) or not _abatido(salvando) or eu.pos.distance_to(salvando.pos) >= PERTO):
		salvando = null
	_t_reviveu -= delta
	if salvando != null and salvando.has_meta("remoto"):
		_reviveu = "s:" + str(salvando.get_meta("remoto"))
		_t_reviveu = 0.0
	elif _t_reviveu <= 0.0:
		_reviveu = ""
	if rodando and eu != null:
		_cuidar_abatidos(minf(delta, 0.05))
		for d in _rede.values():
			if not eu.vivo and str(Online.meu_id) != "" and str(d.get("r", "")) == str(Online.meu_id):
				_salvar(eu, coracoes[eu].pos if coracoes.has(eu) else eu.pos)
	var valendo: bool = rodando and eu != null and not treino and not em_espera and glad == 0
	barra_ab.visible = valendo and eu.vivo and _abatido(eu)
	texto_ab.visible = barra_ab.visible
	if barra_ab.visible:
		barra_ab.value = eu.vida
		var sobe: float = eu.get_meta("sobe")
		texto_ab.text = "Sendo salvo... %d%%" % int(100.0 * sobe / LEVANTAR) if sobe > 0.0 else "ABATIDO: chega perto de um amigo"
	botao_salvar.visible = valendo and eu.vivo and not _abatido(eu) and _time().any(func(o): return o != eu and _abatido(o) and o.pos.distance_to(eu.pos) < PERTO)
	if botao_salvar.visible:
		var c = hud.botoes.get("curar")
		botao_salvar.position = c.global_position + Vector2(-118, -10) if c else Vector2(get_viewport().get_visible_rect().size.x * 0.62, 470)
		botao_salvar.text = "SALVANDO" if salvando != null else "✚\nSALVAR"
	var morto: Lutador = _morto_do_time() if valendo else null
	loja.visible = morto != null and eu.vivo and not _abatido(eu) and _time().size() >= 3
	if loja.visible:
		loja.text = "LOJA: reviver %s (%d)  •  tens %d" % [morto.nome, PRECO, moedas]
	# painel do time no lugar do antigo, e o nick certo em cima do amigo
	painel.visible = valendo and _time().size() > 1
	if painel.visible:
		quadro_time.visible = false
		painel.queue_redraw()
		for l in _time():
			for n in l.no.get_children():
				if n is Label3D and n.text.begins_with("▼"):
					n.text = "▼ " + str(l.nome)
