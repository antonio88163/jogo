# carregamento, conta no Firebase (e-mail, senha, nick, progresso), engrenagem e sair (autoload)
extends Node

const B = preload("res://boneco.gd")
const M = preload("res://modelos.gd")
const ARQUIVO := "user://conta.cfg"
const LARANJA := Color("ff9d2e")
const DURA := 3.5
const CHAVE := "AIzaSyBSa4aWea8mNjsubYJiG8OdRzo9pF7OCR4"
const BANCO := "https://firestore.googleapis.com/v1/projects/ilha-final-32cf9/databases/(default)/documents"
const ACESSO := "https://identitytoolkit.googleapis.com/v1/accounts:"
# o que acompanha a conta (gráficos ficam de fora, dependem do aparelho)
const CAMPOS := ["nome", "conjunto", "pele", "cabelo", "penteado", "partidas", "vitorias", "abates", "xp",
	"dificuldade", "sens", "sens_mira", "volume", "hud", "hud_v3"]

var camada: CanvasLayer
var boneco: Node3D
var barra: ProgressBar
var tempo := 0.0
var carregando := false
var emote := ""

var sessao := {"refresh": "", "uid": "", "email": "", "nick": "", "enviado": ""}
var token := ""
var validade := 0
var pronto := false      # já sincronizou com a nuvem nesta abertura
var ocupado := false
var relogio := 0.0

var campo_email: LineEdit
var campo_senha: LineEdit
var campo_nick: LineEdit
var aviso: Label


func _ready() -> void:
	var c := ConfigFile.new()
	if c.load(ARQUIVO) == OK:
		for k in sessao:
			sessao[k] = str(c.get_value("conta", k, ""))
	_carregamento()


func _guardar() -> void:
	var c := ConfigFile.new()
	for k in sessao:
		c.set_value("conta", k, sessao[k])
	c.save(ARQUIVO)


func _process(delta: float) -> void:
	tempo += delta
	if is_instance_valid(boneco):
		B.posar(boneco, {"tempo": tempo, "pose": "paraquedas" if carregando else "pe", "emote": emote}, delta)
	if carregando:
		barra.value = minf(100.0, tempo / DURA * 100.0)
		if tempo >= DURA:
			carregando = false
			if sessao.refresh == "":
				_login()
			else:
				_fechar()
	_lobby()
	relogio -= delta
	var jogo := get_tree().current_scene
	if relogio > 0.0 or ocupado or camada != null or sessao.refresh == "" or jogo == null or jogo.rodando:
		return
	relogio = 5.0
	if not pronto:
		_sincronizar()
	elif _retrato() != sessao.enviado:
		_subir()


# ---------- internet ----------

func _pedir(metodo: int, url: String, corpo := "", tipo := "application/json") -> Array:
	var cab := PackedStringArray(["Content-Type: " + tipo])
	if token != "" and url.begins_with(BANCO):
		cab.append("Authorization: Bearer " + token)
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	if req.request(url, cab, metodo, corpo) != OK:
		req.queue_free()
		return [0, {}]
	var r: Array = await req.request_completed
	req.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return [0, {}]
	var d = JSON.parse_string(r[3].get_string_from_utf8())
	return [r[1], d if d is Dictionary else {}]


func _renovar() -> bool:
	if token != "" and Time.get_ticks_msec() < validade:
		return true
	var r: Array = await _pedir(HTTPClient.METHOD_POST, "https://securetoken.googleapis.com/v1/token?key=" + CHAVE,
		"grant_type=refresh_token&refresh_token=" + str(sessao.refresh).uri_encode(), "application/x-www-form-urlencoded")
	if r[0] == 400:   # sessão não vale mais: entra de novo
		_encerrar()
		_login()
		return false
	if r[0] != 200:
		return false
	token = str(r[1].get("id_token", ""))
	sessao.refresh = str(r[1].get("refresh_token", sessao.refresh))
	validade = Time.get_ticks_msec() + 3000000
	_guardar()
	return true


func _retrato() -> String:
	var jogo := get_tree().current_scene
	if sessao.nick != "":
		jogo.perfil.nome = sessao.nick
	var d := {}
	for k in CAMPOS:
		if jogo.perfil.has(k):
			d[k] = jogo.perfil[k]
	# ida e volta para os números ficarem sempre escritos do mesmo jeito
	return JSON.stringify(JSON.parse_string(JSON.stringify(d)))


func _enviar() -> bool:
	if sessao.nick == "" or not await _renovar():
		return false
	var retrato := _retrato()
	var r: Array = await _pedir(HTTPClient.METHOD_PATCH, BANCO + "/users/" + sessao.uid,
		JSON.stringify({"fields": {"nick": {"stringValue": sessao.nick}, "perfil": {"stringValue": retrato}}}))
	if r[0] != 200:
		return false
	sessao.enviado = retrato
	_guardar()
	return true


func _subir() -> void:
	ocupado = true
	await _enviar()
	ocupado = false


func _sincronizar() -> void:
	ocupado = true
	if await _renovar():
		# jogou sem internet: o que está no aparelho é mais novo
		if sessao.nick != "" and sessao.enviado != "" and _retrato() != sessao.enviado:
			pronto = await _enviar()
		else:
			var r: Array = await _pedir(HTTPClient.METHOD_GET, BANCO + "/users/" + sessao.uid)
			var jogo := get_tree().current_scene
			if r[0] == 200 and not jogo.rodando:
				_aplicar(r[1])
				pronto = true
			elif r[0] == 404:
				if sessao.nick == "":
					_tela_nick()
				else:
					pronto = await _enviar()
	ocupado = false


func _aplicar(doc: Dictionary) -> void:
	var jogo := get_tree().current_scene
	var campos: Dictionary = doc.get("fields", {})
	sessao.nick = str(campos.get("nick", {}).get("stringValue", ""))
	var p = JSON.parse_string(str(campos.get("perfil", {}).get("stringValue", "{}")))
	if p is Dictionary:
		for k in CAMPOS:
			if p.has(k):
				jogo.perfil[k] = p[k]
	sessao.enviado = _retrato()
	jogo.salvar_perfil()
	_guardar()
	_atualizar_lobby()


func _atualizar_lobby() -> void:
	var jogo := get_tree().current_scene
	if jogo.palco.visible:
		jogo.vestir()
		jogo.hud.mostrar_lobby()


func _encerrar() -> void:
	for k in sessao:
		sessao[k] = ""
	token = ""
	pronto = false
	DirAccess.remove_absolute(ARQUIVO)


# ---------- entrar e criar conta ----------

func _avisar(t: String) -> void:
	if is_instance_valid(aviso):
		aviso.text = t


func _traduzir(codigo: int, d: Dictionary) -> String:
	if codigo == 0:
		return "Sem internet"
	var m := str(d.get("error", {}).get("message", ""))
	for par in [["EMAIL_EXISTS", "Esse e-mail já tem conta: toca em ENTRAR"],
			["INVALID_LOGIN", "E-mail ou senha errados"], ["INVALID_PASSWORD", "E-mail ou senha errados"],
			["EMAIL_NOT_FOUND", "E-mail ou senha errados"], ["WEAK_PASSWORD", "A senha precisa de 6 ou mais"],
			["INVALID_EMAIL", "E-mail inválido"], ["TOO_MANY", "Muitas tentativas, espera um pouco"],
			["OPERATION_NOT_ALLOWED", "Falta ativar E-mail/senha no Firebase"],
			["CONFIGURATION_NOT_FOUND", "Falta ativar o Authentication no Firebase"]]:
		if m.contains(par[0]):
			return par[1]
	return "Erro %d %s" % [codigo, m]


func _entrar(criar: bool) -> void:
	if ocupado:
		return
	var e := campo_email.text.strip_edges().to_lower()
	var s := campo_senha.text
	if not e.contains("@") or s.length() < 6:
		_avisar("Bota o e-mail e uma senha de 6 ou mais")
		return
	ocupado = true
	_avisar("Aguarde...")
	var r: Array = await _pedir(HTTPClient.METHOD_POST, ACESSO + ("signUp" if criar else "signInWithPassword") + "?key=" + CHAVE,
		JSON.stringify({"email": e, "password": s, "returnSecureToken": true}))
	if r[0] != 200:
		_avisar(_traduzir(r[0], r[1]))
		ocupado = false
		return
	token = str(r[1].idToken)
	validade = Time.get_ticks_msec() + 3000000
	sessao = {"refresh": str(r[1].refreshToken), "uid": str(r[1].localId), "email": e, "nick": "", "enviado": ""}
	_guardar()
	DisplayServer.virtual_keyboard_hide()
	var doc: Array = await _pedir(HTTPClient.METHOD_GET, BANCO + "/users/" + sessao.uid)
	if doc[0] == 200:
		_fechar()
		_aplicar(doc[1])
		pronto = true
	elif doc[0] == 404:
		_tela_nick()
	else:
		_fechar()    # sem banco agora: tenta de novo sozinho
	ocupado = false


func _esqueci() -> void:
	var e := campo_email.text.strip_edges().to_lower()
	if not e.contains("@"):
		_avisar("Escreve teu e-mail primeiro")
		return
	var r: Array = await _pedir(HTTPClient.METHOD_POST, ACESSO + "sendOobCode?key=" + CHAVE,
		JSON.stringify({"requestType": "PASSWORD_RESET", "email": e}))
	_avisar("Se a conta existe, o link foi para teu e-mail" if r[0] == 200 else _traduzir(r[0], r[1]))


func _confirmar_nick() -> void:
	if ocupado:
		return
	var n := campo_nick.text.strip_edges()
	if RegEx.create_from_string("^[A-Za-z0-9_]{3,12}$").search(n) == null:
		_avisar("3 a 12 letras sem acento, números ou _")
		return
	ocupado = true
	_avisar("Aguarde...")
	if not await _renovar():
		_avisar("Sem internet")
		ocupado = false
		return
	# o nome do documento é o nick: o banco não deixa criar dois iguais
	var id := n.to_lower()
	var r: Array = await _pedir(HTTPClient.METHOD_POST, BANCO + "/nicks?documentId=" + id,
		JSON.stringify({"fields": {"uid": {"stringValue": sessao.uid}}}))
	var meu: bool = r[0] == 200
	if r[0] == 409:
		var dono: Array = await _pedir(HTTPClient.METHOD_GET, BANCO + "/nicks/" + id)
		meu = str(dono[1].get("fields", {}).get("uid", {}).get("stringValue", "")) == sessao.uid
	if not meu:
		_avisar("Esse nick já tem dono" if r[0] == 409 else ("Banco recusou: faltam as regras" if r[0] == 403 else "Banco não respondeu (%d)" % r[0]))
		ocupado = false
		return
	sessao.nick = n
	_guardar()
	pronto = await _enviar()
	get_tree().current_scene.salvar_perfil()
	DisplayServer.virtual_keyboard_hide()
	_fechar()
	_atualizar_lobby()
	ocupado = false


# manda o progresso, zera o aparelho e volta para o login
func _sair() -> void:
	if ocupado:
		return
	ocupado = true
	var jogo := get_tree().current_scene
	if sessao.nick != "":
		if not await _enviar():
			ocupado = false
			if sessao.refresh != "":
				jogo.hud.mostrar_lobby()
				OS.alert("Sem internet: conecta para salvar teu progresso antes de sair.", "Ilha Final")
			return
		for k in ["conjunto", "pele", "cabelo", "partidas", "vitorias", "abates", "xp"]:
			jogo.perfil[k] = 0
		jogo.perfil.nome = "Jogador"
		jogo.perfil.hud = {}
		jogo.salvar_perfil()
	_encerrar()
	jogo.vestir()
	jogo.hud.mostrar_lobby()
	_login()
	ocupado = false


# ---------- telas ----------

func _fechar() -> void:
	if is_instance_valid(camada):
		camada.queue_free()
	camada = null
	boneco = null


func _fundo(cima: Color, baixo: Color) -> Control:
	_fechar()
	camada = CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([cima, baixo])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	var f := TextureRect.new()
	f.texture = tex
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	camada.add_child(f)
	return f


# desenha o boneco em 3D dentro de um pedaço da tela
func _cena(pai: Control, de: float, ate: float, paraquedas: bool) -> void:
	var quadro := SubViewportContainer.new()
	quadro.stretch = true
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(quadro)
	quadro.anchor_left = de
	quadro.anchor_right = ate
	quadro.anchor_bottom = 1.0
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	quadro.add_child(vp)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35, 30, 0)
	vp.add_child(sol)
	var luz := OmniLight3D.new()
	luz.position = Vector3(-2, 2, 3)
	luz.omni_range = 12.0
	vp.add_child(luz)
	boneco = B.pessoa({"conjunto": 1, "pele": "c98d68", "cabelo": "d8d8dc", "penteado": 1})
	boneco.rotation.y = PI
	vp.add_child(boneco)
	var nov := get_node_or_null("/root/Novidades")
	if nov and nov._malha:
		nov._vestir(boneco)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 40.0
	var alto := 2.2
	var meio := 1.0
	if paraquedas:
		var p: Node3D = M.paraquedas()
		boneco.add_child(p)
		var topo := _topo(p, Transform3D.IDENTITY)
		alto = maxf(topo, 2.2) + 0.6
		meio = alto / 2.0 - 0.2
	cam.position = Vector3(0, meio, alto / 2.0 / tan(deg_to_rad(20.0)) * 1.15)
	cam.current = true


func _topo(n: Node, antes: Transform3D) -> float:
	var t := antes
	if n is Node3D:
		t = antes * n.transform
	var y := 0.0
	if n is MeshInstance3D and n.mesh:
		var caixa: AABB = t * n.get_aabb()
		y = caixa.end.y
	for c in n.get_children():
		y = maxf(y, _topo(c, t))
	return y


func _texto(pai: Control, t: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pai.add_child(l)
	return l


func _prender(c: Control, a: Vector2, p: Vector2, tam: Vector2) -> void:
	c.anchor_left = a.x
	c.anchor_right = a.x
	c.anchor_top = a.y
	c.anchor_bottom = a.y
	c.offset_left = p.x
	c.offset_top = p.y
	c.offset_right = p.x + tam.x
	c.offset_bottom = p.y + tam.y


# caixa de texto e botão das telas de conta, na coluna da esquerda
func _campo(f: Control, dica: String, x: float, y: float, largura: float) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = dica
	c.alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size", 27)
	f.add_child(c)
	_prender(c, Vector2(0.28, 0), Vector2(x, y), Vector2(largura, 62))
	return c


func _botao(f: Control, t: String, cor: Color, acao: Callable, x: float, y: float, largura: float) -> void:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(10)
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)
	b.pressed.connect(acao)
	f.add_child(b)
	_prender(b, Vector2(0.28, 0), Vector2(x, y), Vector2(largura, 62))


func _carregamento() -> void:
	var f := _fundo(Color("1c5fb8"), Color("9fd6f5"))
	emote = ""
	carregando = true
	tempo = 0.0
	_cena(f, 0.2, 0.8, true)
	_prender(_texto(f, "ILHA FINAL", 64, Color.WHITE), Vector2(0, 0), Vector2(30, 20), Vector2(440, 80))
	_prender(_texto(f, "Carregando...", 24, Color.WHITE), Vector2(0.5, 1), Vector2(-200, -84), Vector2(400, 34))
	barra = ProgressBar.new()
	barra.show_percentage = false
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = LARANJA
	cheio.set_corner_radius_all(6)
	barra.add_theme_stylebox_override("fill", cheio)
	f.add_child(barra)
	_prender(barra, Vector2(0.5, 1), Vector2(-300, -44), Vector2(600, 16))


func _login() -> void:
	var f := _fundo(Color("2b1b4e"), Color("f08a3c"))
	emote = "Dance"
	_cena(f, 0.55, 1.0, false)
	# o formulário fica em cima para o teclado do celular não tapar
	_prender(_texto(f, "ILHA FINAL", 50, Color.WHITE), Vector2(0.28, 0), Vector2(-280, 18), Vector2(560, 64))
	campo_email = _campo(f, "seuemail@gmail.com", -240, 92, 480)
	campo_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	campo_senha = _campo(f, "Senha (6 ou mais)", -240, 164, 480)
	campo_senha.secret = true
	_botao(f, "ENTRAR", Color("e07f14"), _entrar.bind(false), -240, 238, 232)
	_botao(f, "CRIAR CONTA", Color("2e7d3a"), _entrar.bind(true), 8, 238, 232)
	_botao(f, "Esqueci a senha", Color(0, 0, 0, 0.35), _esqueci, -130, 312, 260)
	aviso = _texto(f, "", 21, Color("ffe0d8"))
	_prender(aviso, Vector2(0.28, 0), Vector2(-280, 390), Vector2(560, 30))


func _tela_nick() -> void:
	var f := _fundo(Color("0d2b3e"), Color("2aa79b"))
	emote = ""
	_cena(f, 0.55, 1.0, false)
	_prender(_texto(f, "Escolhe teu nick", 48, Color.WHITE), Vector2(0.28, 0), Vector2(-280, 45), Vector2(560, 62))
	_prender(_texto(f, "De 3 a 12 letras, números ou _", 22, Color("ffd36b")), Vector2(0.28, 0), Vector2(-280, 118), Vector2(560, 32))
	campo_nick = _campo(f, "Teu nick", -220, 165, 440)
	campo_nick.max_length = 12
	_botao(f, "CONFIRMAR", Color("e07f14"), _confirmar_nick, -220, 245, 440)
	aviso = _texto(f, "", 21, Color("ffe0d8"))
	_prender(aviso, Vector2(0.28, 0), Vector2(-280, 325), Vector2(560, 30))


# ---------- lobby e configurações ----------

func _lobby() -> void:
	var jogo := get_tree().current_scene
	if jogo == null:
		return
	var hud = jogo.get("hud")
	if hud == null or hud.tela == null or not hud.tela.visible:
		return
	var tela: Control = hud.tela
	var no_lobby := false
	for c in tela.get_children():
		if c is Button and c.text == "JOGAR":
			no_lobby = true
		if c is PanelContainer and c.get_child_count() > 0:
			_config(hud, c.get_child(0))
	if not no_lobby or tela.has_node("Engrenagem"):
		return
	for c in tela.get_children():
		if c is Button and c.text == "CONFIGURAÇÕES":
			c.visible = false
		# abre espaço para a engrenagem no canto
		if c is Label and c.text in ["ILHA FINAL", "24 caem na ilha, só 1 sai"]:
			c.offset_left -= 96
			c.offset_right -= 96
	var g: Button = hud.botao(tela, "", Color(0.09, 0.13, 0.19, 0.9), hud.mostrar_config, Vector2(76, 76))
	g.name = "Engrenagem"
	_prender(g, Vector2(1, 0), Vector2(-98, 18), Vector2(76, 76))
	g.draw.connect(func():
		var m := g.size / 2
		for i in 8:
			var d := Vector2.UP.rotated(i * TAU / 8.0)
			g.draw_line(m + d * 16.0, m + d * 27.0, Color.WHITE, 10.0, true)
		g.draw_arc(m, 15.0, 0, TAU, 48, Color.WHITE, 10.0, true))


func _config(hud, col: Node) -> void:
	if col.get_child_count() == 0:
		return
	var titulo := col.get_child(0)
	if not titulo is Label:
		return
	# o nick é da conta: na tela do personagem ele não muda
	if titulo.text == "PERSONAGEM" and sessao.nick != "":
		for c in col.get_children():
			if c is LineEdit:
				c.editable = false
	if titulo.text != "CONFIGURAÇÕES" or col.has_node("SairConta"):
		return
	var b: Button = hud.botao(col, "SAIR DA CONTA", Color("7a2c2c"), _sair, Vector2(560, 62), 22)
	b.name = "SairConta"
