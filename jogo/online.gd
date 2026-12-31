# ligação com o servidor online: amigos, convite e sala (autoload)
extends Node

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


func ligado() -> bool:
	return entrou and ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func mandar(m: Dictionary) -> void:
	if ligado():
		ws.send_text(JSON.stringify(m))


func _process(delta: float) -> void:
	if SERVIDOR == "":
		return
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("perfil") == null:
		return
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
		while ws.get_available_packet_count() > 0:
			_receber(ws.get_packet().get_string_from_utf8())
	elif estado == WebSocketPeer.STATE_CLOSED:
		# outro aparelho entrou na conta: não fica brigando pela ligação
		espera = 600.0 if ws.get_close_code() == 4000 else 5.0
		ws = null
		entrou = false
		sala = []
		convite = {}
		mudou.emit()


func _entrar(jogo) -> void:
	if not await Conta._renovar():
		ws.close()
		return
	mandar({"t": "entrar", "token": Conta.token, "id": str(jogo.perfil.id_conta), "nick": str(Conta.sessao.nick)})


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
