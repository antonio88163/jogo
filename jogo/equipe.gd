# equipe com bots, gladiadores 1x1 e 2x2, armas encostadas nas costas e convite
extends "res://nivel.gd"

var glad := 0          # 0 = normal, 1 = 1x1, 2 = 2x2
var quadro_time: Label


func _aliado(l: Lutador) -> bool:
	return l != null and l.has_meta("time")


func _mesmo_time(a: Lutador, b: Lutador) -> bool:
	return _aliado(a) and _aliado(b)


# companheiro não se machuca, não é alvo de bot nem da mira
func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if de and de != l and _mesmo_time(l, de):
		return
	super(l, dano, de)


func _ve(l: Lutador, o: Lutador) -> bool:
	if _mesmo_time(l, o):
		return false
	return super(l, o)


func _alvo_da_mira(de: Vector3, dir: Vector3) -> Lutador:
	var quem: Lutador = super(de, dir)
	return null if _aliado(quem) else quem


func saltar(l: Lutador) -> void:
	super(l)
	if l == eu:
		for o in lutadores:
			if o != eu and _aliado(o) and o.estado == "aviao":
				super.saltar(o)
				o.destino = eu.pos


func _bot_decide(l: Lutador) -> void:
	super(l)
	# sem inimigo à vista, o companheiro te segue
	if _aliado(l) and l.alvo == null and eu and eu.vivo and l.pos.distance_to(eu.pos) > 6.0:
		l.destino = eu.pos + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))


func _marcar(l: Lutador) -> void:
	l.set_meta("time", 1)
	if l == eu:
		return
	var t := Label3D.new()
	t.text = "▼ " + str(l.nome)
	t.modulate = Color("3ddc6a")
	t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	t.no_depth_test = true
	t.font_size = 40
	t.outline_size = 10
	t.pixel_size = 0.006
	t.position = Vector3(0, 2.3, 0)
	l.no.add_child(t)


func comecar() -> void:
	if glad == 0 or foto != "":
		super()
		return
	# monta direto, sem procura nem ilha de espera
	treino = true
	super()
	treino = false
	while lutadores.size() > glad * 2:
		var sobra = lutadores.pop_back()
		sobra.no.queue_free()
	for i in itens.duplicate():
		_tirar_item(i)
	raio = 2000.0
	raio_novo = 2000.0
	fase_t = 99999.0
	for n in lutadores.size():
		var l: Lutador = lutadores[n]
		var meu := n < glad
		var x := (n % glad) * 4.0 - 2.0
		var z := -18.0 if meu else -44.0
		l.pos = Vector3(x, ilha.altura(x, z), z)
		l.destino = Vector3(x, 0, -31.0)
		l.giro = 0.0 if meu else PI
		l.estado = "chao"
		l.vida = 100.0
		l.gelos = 5
		l.kits = 2
		var armas := ["rifle", "smg", "pistola"]
		for k in 3:
			l.armas[k] = armas[k]
			l.balas[k] = ARMAS[armas[k]].pente
			l.reserva[k] = ARMAS[armas[k]].pente * 4
		l.atual = 0
		_empunhar(l)
		if meu:
			_marcar(l)
	cam_giro = 0.0


func lobby() -> void:
	glad = 0
	super()


func _fim(lugar: int) -> void:
	if glad == 0:
		super(lugar)
		return
	# gladiadores não conta ponto nem XP
	rodando = false
	mirando = false
	hud.mostrar_fim(1 if lugar == 1 else 2, abates_partida, int(dano_partida), 0)


func _process(delta: float) -> void:
	super(delta)
	_equipe_na_partida()
	_encostar()
	_botoes()


func _equipe_na_partida() -> void:
	if quadro_time == null:
		var camada := CanvasLayer.new()
		add_child(camada)
		quadro_time = Label.new()
		quadro_time.position = Vector2(14, 250)
		quadro_time.add_theme_font_size_override("font_size", 19)
		quadro_time.add_theme_color_override("font_outline_color", Color.BLACK)
		quadro_time.add_theme_constant_override("outline_size", 7)
		camada.add_child(quadro_time)
	quadro_time.visible = false
	if not rodando or treino or em_espera or eu == null or lutadores.size() < 2:
		return
	var social: Dictionary = perfil.get("social", {})
	var tam: int = glad if glad > 0 else int(social.get("equipe", 1))
	if glad == 0 and tam > 1 and not _aliado(eu):
		for n in mini(tam, lutadores.size()):
			_marcar(lutadores[n])
	if not _aliado(eu):
		return
	var texto := ""
	var quantos := 0
	var inimigos := 0
	for l in lutadores:
		if not _aliado(l):
			if l.vivo:
				inimigos += 1
			continue
		quantos += 1
		texto += "%d  %s  %s\n" % [quantos, "Você" if l == eu else str(l.nome), str(int(l.vida)) if l.vivo else "caído"]
	quadro_time.text = "EQUIPE (%d)\n%s" % [quantos, texto]
	quadro_time.visible = true
	if inimigos == 0 and eu.vivo:
		tocar_som("vitoria")
		_fim(1)


# sem mochila as armas encostam nas costas; com mochila ficam logo atrás dela
func _encostar() -> void:
	var nos := []
	if is_instance_valid(boneco_lobby):
		nos.append(boneco_lobby)
	for l in lutadores:
		if is_instance_valid(l.no):
			nos.append(l.no)
	for p in nos:
		if not p.has_meta("j"):
			continue
		var j: Dictionary = p.get_meta("j")
		var z := -0.17
		if j.mochila.visible:
			var m: Node3D = B.parte(p, "mochila")
			z = -(0.21 + 0.085 * m.scale.z)
		for par in [["costas0", z], ["costas1", z - 0.035]]:
			j[par[0]].position.z = par[1]
			if p.has_meta("mola"):
				p.get_meta("mola").base[par[0]].z = par[1]


func _jogar_glad(n: int) -> void:
	glad = n
	comecar()


func _botoes() -> void:
	if hud == null or hud.tela == null:
		return
	# gladiadores liberado na tela de modos
	for c in hud.tela.get_children():
		if c is Button and c.text.begins_with("GLADIADORES") and c.disabled:
			c.disabled = false
			c.text = "GLADIADORES\n\n"
			for n in [1, 2]:
				var b: Button = hud.botao(c, "%dx%d" % [n, n], Color("b8620f"), _jogar_glad.bind(n), Vector2(180, 70), 28)
				b.position = Vector2(40 + (n - 1) * 210, 130)
	# convidar amigo para a equipe
	if Amigos.painel != null and is_instance_valid(Amigos.lista) and not Online.ligado():
		for h in Amigos.lista.get_children():
			if h is HBoxContainer and not h.has_meta("convite"):
				h.set_meta("convite", true)
				for c in h.get_children():
					if c is Button and c.text == "Excluir":
						h.add_child(Amigos._botao("Convidar", Color("b8620f"), func(): Amigos.aviso.text = "O convite só chega quando o jogo estiver online.", Vector2(100, 44)))
						break
	# tela da mochila: gelo vai até 50
	if hud.janela != null and is_instance_valid(hud.janela) and eu:
		for t in hud.janela.find_children("*", "Label", true, false):
			if t.text.begins_with("Barreiras de gelo:"):
				t.text = "Barreiras de gelo: %d de %d" % [eu.gelos, GELO_MAX]
