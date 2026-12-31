# abatido: agacha com a vida vermelha descendo; time de 3 ou 4 tem coração (2 min) e loja (300 moedas)
extends "res://junto.gd"

const SANGRAR := 45.0   # segundos até morrer caído
const LEVANTAR := 5.0   # segundos do amigo do lado
const PERTO := 2.5
const CORACAO := 120.0
const PRECO := 300

var camada_ab: CanvasLayer
var barra_ab: ProgressBar
var texto_ab: Label
var loja: Button


func _abatido(l) -> bool:
	return l != null and l.has_meta("abatido")


func _tamanho_time() -> int:
	return lutadores.filter(func(l): return _aliado(l)).size()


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
	super(l, de)


func _cuidar_abatidos(delta: float) -> void:
	for l in lutadores:
		if not rodando:
			return
		if not _abatido(l) or l.has_meta("remoto"):
			continue
		l.agacha = true
		l.deitado = false
		var ajuda := lutadores.any(func(o): return o != l and _aliado(o) and o.vivo and not _abatido(o) and o.estado == "chao" and o.pos.distance_to(l.pos) < PERTO)
		var sobe: float = l.get_meta("sobe")
		sobe = sobe + delta if ajuda else 0.0
		l.set_meta("sobe", sobe)
		if sobe >= LEVANTAR:
			l.remove_meta("abatido")
			l.agacha = false
			l.vida = 40.0
			hud.avisar("%s foi salvo!" % l.nome)
			continue
		if not ajuda:
			l.vida -= 100.0 / SANGRAR * delta
		if l.vida <= 0.0 or not _tem_de_pe(l):
			_morrer(l, null)


# caído só anda: não atira, não soca, não pega item, não cura, não faz gelo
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


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	if _abatido(l):
		return false
	return super(l, i, trocar)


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


# companheiro sem inimigo à vista corre para levantar o caído
func _bot_decide(l: Lutador) -> void:
	super(l)
	if not _aliado(l) or l.alvo != null:
		return
	for o in lutadores:
		if o != l and _abatido(o) and o.vivo:
			l.destino = o.pos
			return


# coração só em time de 3 ou 4, leva 2 minutos, e caído não enche
func _cuidar_coracoes(delta: float) -> void:
	if _tamanho_time() < 3:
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
	for l in lutadores:
		if _aliado(l) and l != eu and not l.vivo:
			return l
	return null


func _comprar() -> void:
	var l := _morto_do_time()
	if l == null or not eu.vivo or _abatido(eu):
		return
	if int(perfil.get("moedas", PRECO)) < PRECO:
		hud.avisar("Faltam moedas: precisa de %d" % PRECO)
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
	perfil.moedas = int(perfil.get("moedas", PRECO)) - PRECO
	salvar_perfil()
	hud.avisar("Comprou a volta de %s" % l.nome)


# ganha moedas quando a partida acaba de verdade
func _fim(lugar: int) -> void:
	var acabou: bool = caido or eu == null or eu.vivo or _vivos_do_time().is_empty()
	if acabou and glad == 0 and not treino:
		perfil.moedas = int(perfil.get("moedas", PRECO)) + 50 + abates_partida * 25
	super(lugar)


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
	loja = Button.new()
	loja.focus_mode = Control.FOCUS_NONE
	loja.position = Vector2(w / 2 - 200, 130)
	loja.size = Vector2(400, 64)
	loja.add_theme_font_size_override("font_size", 22)
	loja.pressed.connect(_comprar)
	camada_ab.add_child(loja)


func _process(delta: float) -> void:
	super(delta)
	if camada_ab == null:
		_tela_abatido()
	_t_reviveu -= delta
	if _t_reviveu <= 0.0:
		_reviveu = ""
	if rodando and eu != null:
		_cuidar_abatidos(minf(delta, 0.05))
		# amigo pagou a tua volta na loja dele
		for d in _rede.values():
			if not eu.vivo and str(d.get("r", "")) == str(Online.meu_id) and str(Online.meu_id) != "":
				_salvar(eu, coracoes[eu].pos if coracoes.has(eu) else eu.pos)
	var valendo: bool = rodando and eu != null and not treino and glad == 0
	barra_ab.visible = valendo and eu.vivo and _abatido(eu)
	texto_ab.visible = barra_ab.visible
	if barra_ab.visible:
		barra_ab.value = eu.vida
		var sobe: float = eu.get_meta("sobe")
		texto_ab.text = "Sendo salvo... %d%%" % int(100.0 * sobe / LEVANTAR) if sobe > 0.0 else "ABATIDO: chega perto de um amigo"
	var morto: Lutador = _morto_do_time() if valendo else null
	loja.visible = morto != null and eu.vivo and not _abatido(eu) and _tamanho_time() >= 3
	if loja.visible:
		loja.text = "LOJA: reviver %s (%d)  •  tens %d" % [morto.nome, PRECO, int(perfil.get("moedas", PRECO))]
