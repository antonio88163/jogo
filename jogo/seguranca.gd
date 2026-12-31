# um aparelho por conta, volta para a partida e tela de segurança (autoload, depois de Conta)
extends Node

const J = preload("res://main.gd")
const B = preload("res://boneco.gd")
const M = preload("res://modelos.gd")
const ARQUIVO := "user://aparelho.cfg"
const INTERVALO := 5.0   # de quanto em quanto confere se outro aparelho entrou

var dono := ""        # uid que este aparelho assumiu
var codigo := ""      # marca deste login
var limpar := false   # partida acabou: apagar da nuvem
var retomar := true
var esperar := false  # login novo: dá tempo do outro aparelho salvar
var sem_rede := false # nuvem não respondeu: não prende o jogador na espera
var jogava := false
var gravar := false   # chegou um momento-chave: salvar a partida
var marco := ""
var ocupado := false
var relogio := 0.0
var visto := -100000  # última vez que a nuvem confirmou este aparelho
var botao_t := 0.0
var tela: CanvasLayer
var aviso: Label
var campo: LineEdit


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(ARQUIVO) == OK:
		dono = str(c.get_value("a", "dono", ""))
		codigo = str(c.get_value("a", "codigo", ""))
		limpar = bool(c.get_value("a", "limpar", false))


func _guardar() -> void:
	var c := ConfigFile.new()
	c.set_value("a", "dono", dono)
	c.set_value("a", "codigo", codigo)
	c.set_value("a", "limpar", limpar)
	c.save(ARQUIVO)


func _esquecer() -> void:
	dono = ""
	codigo = ""
	limpar = false
	jogava = false
	gravar = false
	marco = ""
	retomar = true
	sem_rede = false
	DirAccess.remove_absolute(ARQUIVO)


func _process(delta: float) -> void:
	var jogo := get_tree().current_scene
	if jogo == null or ocupado:
		return
	if str(Conta.sessao.uid) == "":
		if dono != "":
			_esquecer()
		return
	botao_t -= delta
	if botao_t <= 0.0:
		botao_t = 0.3
		_por_botao(jogo)
	# antes de saber se há partida em andamento, não deixa começar outra
	if retomar and not limpar and not sem_rede and not jogo.rodando and Conta.camada == null and not is_instance_valid(tela):
		_abrir("Conectando...")
		relogio = 0.0
	var em_partida: bool = jogo.rodando and not jogo.treino
	if jogava and not em_partida:   # morreu, venceu ou saiu: não volta
		limpar = true
		gravar = false
		marco = ""
		relogio = 0.0
		_guardar()
	jogava = em_partida
	# momentos-chave: início, sair do chão ou pousar, e cada fase da zona
	if em_partida and jogo.eu:
		var agora := "%s|%d" % [jogo.eu.estado == "chao", jogo.fase]
		if agora != marco:
			marco = agora
			gravar = true
			relogio = 0.0
	relogio -= delta
	if relogio <= 0.0:
		_ciclo()


func _url(colecao: String) -> String:
	return Conta.BANCO + "/" + colecao + "/" + str(Conta.sessao.uid)


func _escrever(colecao: String, chave: String, valor: String) -> bool:
	var r: Array = await Conta._pedir(HTTPClient.METHOD_PATCH, _url(colecao), JSON.stringify({"fields": {chave: {"stringValue": valor}}}))
	return r[0] == 200


func _ler(r: Array, chave: String) -> String:
	return str(r[1].get("fields", {}).get(chave, {}).get("stringValue", ""))


# não deu para falar com a nuvem: solta a tela de espera
func _desistir() -> void:
	if retomar:
		sem_rede = true
		_fechar()


func _ciclo() -> void:
	ocupado = true
	relogio = INTERVALO
	if await Conta._renovar():
		# quem morreu apaga na hora, mesmo que outro aparelho já tenha entrado
		if limpar and await _escrever("partidas", "dados", ""):
			limpar = false
			_guardar()
		var meu := false
		if dono != str(Conta.sessao.uid):   # acabou de entrar: assume a conta
			var novo := "%d-%d" % [Time.get_unix_time_from_system(), randi()]
			if await _escrever("sessoes", "codigo", novo):
				codigo = novo
				dono = str(Conta.sessao.uid)
				limpar = false
				retomar = true
				esperar = true
				meu = true
				_guardar()
		else:
			var r: Array = await Conta._pedir(HTTPClient.METHOD_GET, _url("sessoes"))
			if r[0] == 200 and _ler(r, "codigo") != codigo:
				await _expulsar()
				ocupado = false
				return
			elif r[0] == 200:
				meu = true
			elif r[0] == 404:
				meu = await _escrever("sessoes", "codigo", codigo)
		if meu:
			visto = Time.get_ticks_msec()
			var jogo := get_tree().current_scene
			if retomar and not limpar:
				if Conta.camada == null:
					await _retomar()
				else:
					relogio = 1.0
			elif gravar and jogo.rodando and not jogo.treino:
				if await _escrever("partidas", "dados", _foto(jogo)):
					gravar = false
		else:
			_desistir()
	else:
		_desistir()
	ocupado = false


# outro aparelho entrou: salva a partida (se vivo), tira daqui e pede login
func _expulsar() -> void:
	var jogo := get_tree().current_scene
	jogava = false
	# aparelho que ficou parado em segundo plano tem partida velha: não grava por cima
	if jogo.rodando and not jogo.treino and Time.get_ticks_msec() - visto < int(INTERVALO * 1000) + 7000:
		var dados := _foto(jogo)
		jogo.rodando = false
		await _escrever("partidas", "dados", dados)
	_fechar()
	jogo.treino = false
	jogo.lobby()
	for k in ["conjunto", "pele", "cabelo", "partidas", "vitorias", "abates", "xp"]:
		jogo.perfil[k] = 0
	jogo.perfil.nome = "Jogador"
	jogo.perfil.hud = {}
	jogo.salvar_perfil()
	Conta._encerrar()
	_esquecer()
	if Conta.camada != null:
		Conta._fechar()
	jogo.vestir()
	jogo.hud.mostrar_lobby()
	Conta._login()
	Conta._avisar("Tua conta entrou em outro celular")


# ---------- partida na nuvem ----------

func _v(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


func _p(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _foto(jogo) -> String:
	var gente := []
	for l in jogo.lutadores:
		gente.append({"nome": l.nome, "pos": _v(l.pos), "giro": l.giro, "vy": l.vy, "vida": l.vida,
			"colete": l.colete, "capacete": l.capacete, "mochila": l.mochila, "vivo": l.vivo, "estado": l.estado,
			"armas": l.armas, "balas": l.balas, "reserva": l.reserva, "atual": l.atual, "kits": l.kits,
			"gelos": l.gelos, "salta_em": l.salta_em, "destino": _v(l.destino), "agacha": l.agacha, "deitado": l.deitado})
	var coisas := []
	for i in jogo.itens:
		coisas.append([i.tipo, _v(i.pos), i.balas])
	var muros := []
	for b in jogo.barreiras:
		muros.append([_v(b.caixa.position), _v(b.caixa.size), _v(b.no.position), b.no.rotation.y, b.vida])
	var d := {"semente": jogo.ilha.rng.seed, "gente": gente, "itens": coisas, "muros": muros,
		"fase": jogo.fase, "fase_t": jogo.fase_t, "fechando": jogo.fechando,
		"centros": [[jogo.centro.x, jogo.centro.y], [jogo.centro_novo.x, jogo.centro_novo.y], [jogo.centro_velho.x, jogo.centro_velho.y]],
		"raios": [jogo.raio, jogo.raio_novo, jogo.raio_velho],
		"abates": jogo.abates_partida, "dano": jogo.dano_partida, "cam": [jogo.cam_giro, jogo.cam_alto]}
	if jogo.aviao:
		d["aviao"] = [_v(jogo.aviao_de), _v(jogo.aviao_ate), jogo.aviao_t]
	return JSON.stringify(d)


func _retomar() -> void:
	var jogo := get_tree().current_scene
	if jogo.rodando:
		retomar = false
		_fechar()
		return
	_abrir("Conectando...")
	var r: Array = await Conta._pedir(HTTPClient.METHOD_GET, _url("partidas"))
	# tem partida em andamento: espera o outro aparelho salvar e lê de novo
	if esperar and r[0] == 200 and _ler(r, "dados") != "":
		aviso.text = "Reconectando na tua partida..."
		await get_tree().create_timer(INTERVALO + 3.0).timeout
		r = await Conta._pedir(HTTPClient.METHOD_GET, _url("partidas"))
	if r[0] == 200 or r[0] == 404:
		retomar = false
		esperar = false
		sem_rede = false
		var d = JSON.parse_string(_ler(r, "dados")) if r[0] == 200 and _ler(r, "dados") != "" else null
		if d is Dictionary:
			_montar(jogo, d)
	else:
		relogio = 2.0
		sem_rede = true
	_fechar()


func _montar(jogo, d: Dictionary) -> void:
	jogo.treino = false
	jogo._limpar()
	jogo.ilha.criar(int(d.semente))
	jogo.palco.visible = false
	jogo.ambiente.fog_enabled = true
	jogo.camera.fov = 70.0
	jogo.mirando = false
	jogo.correndo_travado = false
	jogo.curando = 0.0
	jogo.fase = int(d.fase)
	jogo.fase_t = d.fase_t
	jogo.fechando = d.fechando
	jogo.centro = Vector2(d.centros[0][0], d.centros[0][1])
	jogo.centro_novo = Vector2(d.centros[1][0], d.centros[1][1])
	jogo.centro_velho = Vector2(d.centros[2][0], d.centros[2][1])
	jogo.raio = d.raios[0]
	jogo.raio_novo = d.raios[1]
	jogo.raio_velho = d.raios[2]
	jogo.abates_partida = int(d.abates)
	jogo.dano_partida = d.dano
	jogo.cam_giro = d.cam[0]
	jogo.cam_alto = d.cam[1]
	jogo.rodando = true
	jogo.hud.mostrar_jogo()
	for i in d.itens:
		jogo._soltar_item(str(i[0]), _p(i[1]), int(i[2]))
	for m in d.muros:
		var caixa := AABB(_p(m[0]), _p(m[1]))
		var no := M.barreira()
		jogo.add_child(no)
		no.position = _p(m[2])
		no.rotation.y = m[3]
		jogo.ilha.por_caixa(caixa)
		jogo.barreiras.append({"no": no, "caixa": caixa, "vida": m[4]})
	if d.has("aviao"):
		jogo.aviao_de = _p(d.aviao[0])
		jogo.aviao_ate = _p(d.aviao[1])
		jogo.aviao_t = d.aviao[2]
		jogo.aviao = M.aviao()
		jogo.add_child(jogo.aviao)
		jogo.aviao.position = jogo.aviao_de.lerp(jogo.aviao_ate, jogo.aviao_t)
		jogo.aviao.look_at(jogo.aviao_ate)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = int(d.semente)
	for n in d.gente.size():
		var g: Dictionary = d.gente[n]
		var l = J.Lutador.new()
		var visual: Dictionary = jogo.visual_meu() if n == 0 else {"conjunto": sorte.randi() % B.CONJUNTOS.size(),
			"pele": J.PELES[sorte.randi() % J.PELES.size()], "cabelo": J.CABELOS[sorte.randi() % J.CABELOS.size()],
			"penteado": sorte.randi() % B.PENTEADOS.size()}
		l.no = B.pessoa(visual)
		jogo.add_child(l.no)
		for k in ["nome", "giro", "vy", "vida", "colete", "capacete", "vivo", "estado", "salta_em", "agacha", "deitado"]:
			l.set(k, g[k])
		for k in ["mochila", "atual", "kits", "gelos"]:
			l.set(k, int(g[k]))
		l.armas = g.armas.duplicate()
		l.balas = [int(g.balas[0]), int(g.balas[1]), int(g.balas[2])]
		l.reserva = [int(g.reserva[0]), int(g.reserva[1]), int(g.reserva[2])]
		l.pos = _p(g.pos)
		l.antes = l.pos
		l.destino = _p(g.destino)
		l.no.position = l.pos
		l.no.visible = l.vivo and l.estado != "aviao"
		B.parte(l.no, "colete").visible = l.colete > 0.0
		B.parte(l.no, "capacete").visible = l.capacete > 0.0
		if l.mochila > 0:
			var mochila: Node3D = B.parte(l.no, "mochila")
			mochila.visible = true
			mochila.scale = Vector3.ONE * (0.85 + l.mochila * 0.2)
		if l.estado == "paraquedas" and l.vivo:
			l.paraq = M.paraquedas()
			l.no.add_child(l.paraq)
		jogo.lutadores.append(l)
		jogo._empunhar(l)
	jogo.eu = jogo.lutadores[0]
	jogo.hud.avisar("Voltaste para a partida")


# ---------- telas ----------

func _abrir(titulo: String) -> VBoxContainer:
	_fechar()
	tela = CanvasLayer.new()
	tela.layer = 50
	add_child(tela)
	var fundo := ColorRect.new()
	fundo.color = Color(0.04, 0.1, 0.16, 0.97)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.add_child(fundo)
	var col := VBoxContainer.new()
	fundo.add_child(col)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.offset_left = -280
	col.offset_right = 280
	col.offset_top = 20
	col.add_theme_constant_override("separation", 12)
	aviso = Label.new()
	aviso.text = titulo
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD
	aviso.add_theme_font_size_override("font_size", 28)
	col.add_child(aviso)
	return col


func _fechar() -> void:
	if is_instance_valid(tela):
		tela.queue_free()
	tela = null


func _botao(col: VBoxContainer, texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(560, 62)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(acao)
	col.add_child(b)


func _por_botao(jogo) -> void:
	if jogo.hud == null:
		return
	var sair: Node = jogo.hud.find_child("SairConta", true, false)
	if sair and not sair.get_parent().has_node("Seguranca"):
		var b: Button = jogo.hud.botao(sair.get_parent(), "SEGURANÇA DA CONTA", Color("24587a"), _seguranca, Vector2(560, 62), 22)
		b.name = "Seguranca"


func _seguranca() -> void:
	var col := _abrir(str(Conta.sessao.email))
	campo = LineEdit.new()
	campo.placeholder_text = "E-mail novo (só para trocar)"
	campo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	campo.custom_minimum_size = Vector2(560, 62)
	col.add_child(campo)
	_botao(col, "TROCAR E-MAIL", _pedir_email.bind("VERIFY_AND_CHANGE_EMAIL"))
	_botao(col, "TROCAR SENHA", _pedir_email.bind("PASSWORD_RESET"))
	_botao(col, "VERIFICAR MEU E-MAIL", _pedir_email.bind("VERIFY_EMAIL"))
	_botao(col, "VOLTAR", _fechar)


func _pedir_email(tipo: String) -> void:
	var corpo := {"requestType": tipo}
	if tipo == "PASSWORD_RESET":
		corpo["email"] = str(Conta.sessao.email)
	else:
		if not await Conta._renovar():
			aviso.text = "Sem internet"
			return
		corpo["idToken"] = Conta.token
	if tipo == "VERIFY_AND_CHANGE_EMAIL":
		var novo := campo.text.strip_edges().to_lower()
		if not novo.contains("@"):
			aviso.text = "Escreve o e-mail novo"
			return
		corpo["newEmail"] = novo
	aviso.text = "Aguarde..."
	var r: Array = await Conta._pedir(HTTPClient.METHOD_POST, Conta.ACESSO + "sendOobCode?key=" + Conta.CHAVE, JSON.stringify(corpo))
	if not is_instance_valid(aviso):
		return
	if r[0] == 200:
		aviso.text = "Mandamos um link no e-mail. Olha também o spam."
	else:
		aviso.text = Conta._traduzir(r[0], r[1])
