# ligação com o servidor online: amigos, convite e sala (autoload)
extends Node

const B = preload("res://boneco.gd")
const PECAS := ["camisa", "calcao", "sapato", "cabelo", "pele"]
# onde cada amigo fica no lobby, em volta do seu boneco
const LUGARES := [Vector3(-1.25, 0, -0.3), Vector3(1.25, 0, -0.3), Vector3(-2.4, 0, -0.8)]

# endereço do servidor no Cloudflare (wss://...). Vazio = online desligado
const SERVIDOR := "wss://ilha-final.contestancont.workers.dev"

signal mudou

var social := {"amigos": [], "recebidos": [], "enviados": []}
var sala: Array = []
var convite := {}
var aviso := ""
var ws: WebSocketPeer
var entrou := false
var espera := 2.0
var meu_id := ""
var visual_enviado := ""
var bonecos := {}   # id -> boneco do amigo no lobby
var janela: CanvasLayer
var tempo := 0.0


func _ready() -> void:
	process_priority = 230


func ligado() -> bool:
	return entrou and ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func mandar(m: Dictionary) -> void:
	if ligado():
		ws.send_text(JSON.stringify(m))


func _visual(jogo) -> Dictionary:
	var v := {}
	for k in PECAS:
		v[k] = int(jogo.perfil.get(k, 0))
	return v


func _no_lobby(jogo) -> bool:
	return jogo.palco.visible and jogo.hud.tela != null and jogo.hud.tela.visible \
		and jogo.hud.tela.has_node("CardPerfil") and Conta.camada == null


# os bonecos do time, lado a lado no lobby
func _time(jogo, delta: float) -> void:
	tempo += delta
	var mostrar := _no_lobby(jogo)
	var vivos := []
	for dado in sala:
		var id := str(dado.get("id", ""))
		if id == meu_id or vivos.size() >= LUGARES.size():
			continue
		var v: Dictionary = dado.get("v", {}) if dado.get("v") is Dictionary else {}
		var marca := JSON.stringify(v)
		var p = bonecos.get(id)
		if not is_instance_valid(p) or str(p.get_meta("marca", "")) != marca:
			if is_instance_valid(p):
				p.queue_free()
			p = B.pessoa(jogo.visual_meu())
			jogo.palco.add_child(p)
			Novidades._vestir(p)
			Telas.prova = v
			Telas._pintar(jogo, p, 0, 0, 0)
			Telas.prova = {}
			p.set_meta("marca", marca)
			var nome := Label3D.new()
			nome.text = str(dado.get("nick", ""))
			nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			nome.font_size = 40
			nome.outline_size = 10
			nome.pixel_size = 0.004
			nome.position = Vector3(0, 2.05, 0)
			p.add_child(nome)
			bonecos[id] = p
		p.position = LUGARES[vivos.size()]
		p.rotation.y = PI
		p.visible = mostrar
		if mostrar:
			B.posar(p, {"tempo": tempo + vivos.size(), "pose": "pe"}, delta)
		vivos.append(id)
	for id in bonecos.keys():
		if not id in vivos:
			if is_instance_valid(bonecos[id]):
				bonecos[id].queue_free()
			bonecos.erase(id)


# o convite aparece na tela, sem precisar abrir a lista de amigos
func _janela_convite(jogo) -> void:
	var mostrar := not convite.is_empty() and _no_lobby(jogo)
	if not mostrar:
		if janela != null:
			janela.queue_free()
			janela = null
		return
	if janela != null:
		return
	janela = CanvasLayer.new()
	janela.layer = 6
	add_child(janela)
	var caixa := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.09, 0.16, 0.97)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(16)
	s.set_border_width_all(3)
	s.border_color = Color("ff9d2e")
	caixa.add_theme_stylebox_override("panel", s)
	janela.add_child(caixa)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	caixa.add_child(col)
	var t := Label.new()
	t.text = "%s te chamou pro time" % str(convite.get("nick", ""))
	t.add_theme_font_size_override("font_size", 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	col.add_child(linha)
	linha.add_child(Amigos._botao("Aceitar", Color("1f6a4a"), _aceitar, Vector2(180, 56)))
	linha.add_child(Amigos._botao("Recusar", Color("6a2a35"), _recusar, Vector2(180, 56)))
	caixa.position = Vector2((get_viewport().get_visible_rect().size.x - 404.0) / 2.0, 110)


func _aceitar() -> void:
	mandar({"t": "aceitar", "id": str(convite.get("id", ""))})
	if Amigos.painel != null:
		Amigos._fechar()
	_recusar()


func _recusar() -> void:
	convite = {}
	mudou.emit()


func _process(delta: float) -> void:
	if SERVIDOR == "":
		return
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("perfil") == null:
		return
	if jogo.get("palco") != null and jogo.get("hud") != null:
		_time(jogo, delta)
		_janela_convite(jogo)
	if ws == null:
		espera -= delta
		if espera <= 0.0 and Conta.pronto and jogo.perfil.has("id_conta"):
			espera = 5.0
			ws = WebSocketPeer.new()
			if ws.connect_to_url(SERVIDOR) != OK:
				ws = null
		return
	ws.poll()
	var estado := ws.get_ready_state()
	if estado == WebSocketPeer.STATE_OPEN:
		if not entrou:
			entrou = true
			_entrar(jogo)
		var v := JSON.stringify(_visual(jogo))
		if v != visual_enviado and meu_id != "":
			visual_enviado = v
			mandar({"t": "visual", "v": _visual(jogo)})
		while ws.get_available_packet_count() > 0:
			_receber(ws.get_packet().get_string_from_utf8())
	elif estado == WebSocketPeer.STATE_CLOSED:
		# outro aparelho entrou na conta: não fica brigando pela ligação
		espera = 600.0 if ws.get_close_code() == 4000 else 5.0
		ws = null
		entrou = false
		meu_id = ""
		sala = []
		convite = {}
		mudou.emit()


func _entrar(jogo) -> void:
	if not await Conta._renovar():
		ws.close()
		return
	meu_id = str(jogo.perfil.id_conta)
	visual_enviado = JSON.stringify(_visual(jogo))
	mandar({"t": "entrar", "token": Conta.token, "id": meu_id, "nick": str(Conta.sessao.nick), "v": _visual(jogo)})


func _receber(texto: String) -> void:
	var m = JSON.parse_string(texto)
	if not m is Dictionary:
		return
	match str(m.get("t", "")):
		"social":
			social = m
		"sala":
			sala = m.get("jogadores", [])
		"convite":
			convite = m
		"aviso":
			aviso = str(m.get("texto", ""))
	mudou.emit()
