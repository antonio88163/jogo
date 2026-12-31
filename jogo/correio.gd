# senha nova com código no e-mail (servidor no Apps Script) e caixa de correio (autoload)
extends Node

const SERVIDOR := "https://script.google.com/macros/s/AKfycbzFdHjs6J5of101ed-0rdwPvtJXsmoRghep0KDzSrUI5-6CcdknrekkBPgs-E3PszWlqg/exec"   # link /exec do Apps Script
const ARQUIVO := "user://correio.json"

var cartas: Array = []
var tela: CanvasLayer
var aviso: Label
var email: LineEdit
var codigo: LineEdit
var senha: LineEdit
var relogio := 0.0
var conta_nova := false
var expulso := false
var ocupado := false


func _ready() -> void:
	if FileAccess.file_exists(ARQUIVO):
		var lido = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO))
		if lido is Array:
			cartas = lido


func guardar_carta(texto: String) -> void:
	var d := Time.get_datetime_dict_from_system()
	cartas.push_front("%02d/%02d %02d:%02d  %s" % [d.day, d.month, d.hour, d.minute, texto])
	if cartas.size() > 8:
		cartas.resize(8)
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(cartas))


func _process(delta: float) -> void:
	relogio -= delta
	if relogio > 0.0:
		return
	relogio = 0.3
	if is_instance_valid(Conta.campo_nick):
		conta_nova = true
	elif conta_nova and str(Conta.sessao.nick) != "":
		conta_nova = false
		_conta_criada()
	var fora: bool = is_instance_valid(Conta.aviso) and Conta.aviso.text == "Tua conta entrou em outro celular"
	if fora and not expulso:
		guardar_carta("Tua conta entrou em outro celular")
	expulso = fora
	if SERVIDOR != "" and is_instance_valid(Conta.campo_senha) and is_instance_valid(Conta.campo_email):
		var f := Conta.campo_email.get_parent()
		if not f.has_meta("codigo"):
			f.set_meta("codigo", true)
			Conta._botao(f, "Senha nova com código no e-mail", Color("24587a"), _tela_codigo, -240, 430, 480)
	var jogo := get_tree().current_scene
	if jogo and jogo.hud:
		var sair: Node = jogo.hud.find_child("SairConta", true, false)
		if sair and not sair.get_parent().has_node("Correio"):
			var b: Button = jogo.hud.botao(sair.get_parent(), "CAIXA DE CORREIO", Color("6a4a9a"), _tela_correio, Vector2(560, 62), 22)
			b.name = "Correio"


func _conta_criada() -> void:
	guardar_carta("Conta criada: " + str(Conta.sessao.email))
	if await Conta._renovar():
		var r: Array = await Conta._pedir(HTTPClient.METHOD_POST, Conta.ACESSO + "sendOobCode?key=" + Conta.CHAVE,
			JSON.stringify({"requestType": "VERIFY_EMAIL", "idToken": Conta.token}))
		if r[0] == 200:
			guardar_carta("Mandamos um e-mail pra verificar tua conta")


# ---------- servidor ----------

# o Apps Script responde com um redirecionamento: a resposta se busca com GET
func _servidor(corpo: Dictionary) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 30.0
	req.max_redirects = 0
	add_child(req)
	var falha := {"ok": false, "msg": "Sem resposta do servidor"}
	if req.request(SERVIDOR, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(corpo)) != OK:
		req.queue_free()
		return falha
	var r: Array = await req.request_completed
	req.queue_free()
	if r[1] == 302:
		for linha in r[2]:
			if linha.to_lower().begins_with("location:"):
				var busca := HTTPRequest.new()
				busca.timeout = 30.0
				add_child(busca)
				if busca.request(linha.substr(9).strip_edges()) != OK:
					busca.queue_free()
					return falha
				r = await busca.request_completed
				busca.queue_free()
				break
	if r[1] != 200:
		return falha
	var d = JSON.parse_string(r[3].get_string_from_utf8())
	return d if d is Dictionary else falha


func _enviar(acao: String) -> void:
	if ocupado:
		return
	ocupado = true
	aviso.text = "Aguarde..."
	var endereco := email.text.strip_edges().to_lower()
	var d: Dictionary = await _servidor({"acao": acao, "email": endereco, "codigo": codigo.text.strip_edges(), "senha": senha.text})
	ocupado = false
	if is_instance_valid(aviso):
		aviso.text = str(d.get("msg", ""))
	if d.get("ok", false) and acao == "trocar":
		guardar_carta("Senha trocada: " + endereco)


# ---------- telas ----------

func _abrir(titulo: String) -> VBoxContainer:
	_fechar()
	tela = CanvasLayer.new()
	tela.layer = 60
	add_child(tela)
	var fundo := ColorRect.new()
	fundo.color = Color(0.04, 0.1, 0.16, 0.98)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.add_child(fundo)
	var col := VBoxContainer.new()
	fundo.add_child(col)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.offset_left = -300
	col.offset_right = 300
	col.offset_top = 16
	col.add_theme_constant_override("separation", 10)
	aviso = Label.new()
	aviso.text = titulo
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD
	aviso.add_theme_font_size_override("font_size", 26)
	col.add_child(aviso)
	return col


func _fechar() -> void:
	if is_instance_valid(tela):
		tela.queue_free()
	tela = null


func _caixa(col: VBoxContainer, dica: String) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = dica
	c.custom_minimum_size = Vector2(600, 56)
	c.add_theme_font_size_override("font_size", 24)
	col.add_child(c)
	return c


func _botao(col: VBoxContainer, texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(600, 56)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(acao)
	col.add_child(b)


func _tela_codigo() -> void:
	var digitado := Conta.campo_email.text if is_instance_valid(Conta.campo_email) else ""
	var col := _abrir("Senha nova")
	email = _caixa(col, "Teu e-mail")
	email.text = digitado
	_botao(col, "MANDAR CÓDIGO", _enviar.bind("codigo"))
	codigo = _caixa(col, "Código de 6 números")
	codigo.max_length = 6
	codigo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	senha = _caixa(col, "Senha nova (6 ou mais)")
	senha.secret = true
	_botao(col, "TROCAR SENHA", _enviar.bind("trocar"))
	_botao(col, "VOLTAR", _fechar)


func _tela_correio() -> void:
	var col := _abrir("Caixa de correio")
	if cartas.is_empty():
		cartas_vazias(col)
	for t in cartas:
		var l := Label.new()
		l.text = str(t)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(600, 0)
		l.add_theme_font_size_override("font_size", 20)
		col.add_child(l)
	_botao(col, "VOLTAR", _fechar)


func cartas_vazias(col: VBoxContainer) -> void:
	var l := Label.new()
	l.text = "Nenhum aviso ainda"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
