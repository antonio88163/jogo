# aba de amigos e equipe (autoload). Sem servidor: os pedidos ficam guardados no celular
extends Node

const NOMES := ["SOLO", "DUO", "TRIO", "SQUAD"]

var camada: CanvasLayer
var icone: Button
var botao_equipe: Button
var opcoes: PanelContainer
var painel: PanelContainer
var lista: VBoxContainer
var campo: LineEdit
var aviso: Label
var dono := ""       # id de quem chamou o time
var pendente := ""   # id de quem me convidou


func _ready() -> void:
	camada = CanvasLayer.new()
	camada.layer = 4
	add_child(camada)
	icone = _botao("👥", Color("1b2a41"), _alternar, Vector2(66, 62))
	camada.add_child(icone)
	icone.hide()
	botao_equipe = _botao("EQUIPE", Color("1b2a41"), _abrir_opcoes, Vector2(184, 48))
	camada.add_child(botao_equipe)
	botao_equipe.hide()
	Online.mudou.connect(_atualizar)


func _atualizar() -> void:
	_ver_dono()
	if painel == null:
		return
	if Online.aviso != "":
		aviso.text = Online.aviso
		Online.aviso = ""
	_listar()


func _ver_dono() -> void:
	if not Online.convite.is_empty():
		pendente = str(Online.convite.get("id", ""))
	var ids := []
	for j in Online.sala:
		ids.append(str(j.id))
	if ids.size() <= 1:
		dono = ""
		return
	if not ids.has(dono):
		dono = pendente if ids.has(pendente) else Online.meu_id
	pendente = ""


func _process(_d: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	var no_lobby: bool = jogo.palco.visible and jogo.hud.tela.visible and jogo.hud.tela.has_node("CardPerfil") and Conta.camada == null
	var tela := get_viewport().get_visible_rect().size
	icone.visible = no_lobby
	icone.position = Vector2(tela.x - 190, 20)
	botao_equipe.visible = no_lobby
	botao_equipe.position = Vector2(tela.x - 502, tela.y - 163)
	if no_lobby:
		botao_equipe.text = "EQUIPE: %s ▲" % NOMES[clampi(int(_dados().equipe), 1, 4) - 1]
		return
	if painel != null:
		_fechar()
	_fechar_opcoes()


func _abrir_opcoes() -> void:
	if opcoes != null:
		_fechar_opcoes()
		return
	if painel != null:
		_fechar()
	opcoes = PanelContainer.new()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	opcoes.add_child(col)
	for n in [1, 2, 3, 4]:
		var cor := Color("b8620f") if int(_dados().equipe) == n else Color("24456e")
		col.add_child(_botao("%s (%d)" % [NOMES[n - 1], n], cor, _equipe.bind(n), Vector2(184, 48)))
	camada.add_child(opcoes)
	opcoes.position = botao_equipe.position - Vector2(0, 232)


func _fechar_opcoes() -> void:
	if opcoes != null:
		opcoes.queue_free()
		opcoes = null


func _botao(t: String, cor: Color, acao: Callable, tam: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = tam
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(12)
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, s)
	b.pressed.connect(acao)
	return b


func _texto(pai: Node, t: String, tam := 18, cor := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pai.add_child(l)
	return l


func _dados() -> Dictionary:
	var perfil: Dictionary = get_tree().current_scene.perfil
	if not perfil.has("social"):
		perfil.social = {"enviados": [], "recebidos": [], "amigos": [], "equipe": 1}
	return perfil.social


func _alternar() -> void:
	if painel != null:
		_fechar()
		return
	_fechar_opcoes()
	var jogo = get_tree().current_scene
	painel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.09, 0.16, 0.98)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(14)
	s.border_color = Color("ff9d2e")
	s.set_border_width_all(3)
	painel.add_theme_stylebox_override("panel", s)
	painel.position = Vector2(get_viewport().get_visible_rect().size.x - 430, 94)
	painel.custom_minimum_size = Vector2(414, 440)
	camada.add_child(painel)
	var col := VBoxContainer.new()
	painel.add_child(col)
	_texto(col, "AMIGOS  •  Seu ID: %s" % str(jogo.perfil.get("id_conta", "pendente")), 18, Color("ffd36b"))
	var linha := HBoxContainer.new()
	col.add_child(linha)
	campo = LineEdit.new()
	campo.placeholder_text = "Pesquisar pelo ID"
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo.add_theme_font_size_override("font_size", 18)
	linha.add_child(campo)
	linha.add_child(_botao("+ Adicionar", Color("1f6a4a"), _adicionar, Vector2(126, 44)))
	aviso = _texto(col, "Conectado." if Online.ligado() else "Sem ligação com o servidor online.", 15, Color("9fb0c8"))
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rolagem)
	lista = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)
	_listar()


func _fechar() -> void:
	painel.queue_free()
	painel = null


func _listar() -> void:
	for c in lista.get_children():
		c.queue_free()
	if Online.ligado():
		_listar_online()
		return
	var d := _dados()
	_texto(lista, "Pedidos recebidos (%d)" % d.recebidos.size(), 17, Color("45e0d8"))
	for id in d.recebidos:
		var h := _linha(str(id))
		h.add_child(_botao("Aceitar", Color("1f6a4a"), _responder.bind(id, true), Vector2(100, 44)))
		h.add_child(_botao("Recusar", Color("6a2a35"), _responder.bind(id, false), Vector2(100, 44)))
	_texto(lista, "Amigos (%d)" % d.amigos.size(), 17, Color("45e0d8"))
	for id in d.amigos:
		var h := _linha(str(id))
		h.add_child(_botao("Excluir", Color("6a2a35"), _tirar.bind("amigos", id), Vector2(100, 44)))
	_texto(lista, "Pedidos enviados (%d)" % d.enviados.size(), 17, Color("45e0d8"))
	for id in d.enviados:
		var h := _linha(str(id) + "  (aguardando)")
		h.add_child(_botao("Cancelar", Color("6a2a35"), _tirar.bind("enviados", id), Vector2(100, 44)))


func _linha(id: String) -> HBoxContainer:
	return _linha_online("👤 ID " + id)


func _listar_online() -> void:
	var no_time := []
	if Online.sala.size() > 1:
		_texto(lista, "Seu time", 17, Color("ffd36b"))
		for j in Online.sala:
			no_time.append(str(j.id))
			_linha_online(("👑 " if str(j.id) == dono else "👤 ") + str(j.nick))
		lista.add_child(_botao("Sair do time", Color("6a2a35"), Online.mandar.bind({"t": "sair"}), Vector2(160, 44)))
	var s: Dictionary = Online.social
	if s.recebidos.size() > 0:
		_texto(lista, "Pedidos recebidos", 17, Color("45e0d8"))
		for a in s.recebidos:
			var h := _linha_online(str(a.nick))
			h.add_child(_botao("Aceitar", Color("1f6a4a"), Online.mandar.bind({"t": "responder", "id": a.id, "ok": true}), Vector2(100, 44)))
			h.add_child(_botao("Recusar", Color("6a2a35"), Online.mandar.bind({"t": "responder", "id": a.id, "ok": false}), Vector2(100, 44)))
	_texto(lista, "Amigos (%d)" % s.amigos.size(), 17, Color("45e0d8"))
	for a in s.amigos:
		var h := _linha_online("%s %s" % ["🟢" if a.online else "⚪", a.nick])
		if no_time.has(str(a.id)):
			_texto(h, "No seu time", 16, Color("ffd36b"))
		elif a.online:
			h.add_child(_botao("Convidar", Color("1f6a4a"), _convidar.bind(a.id), Vector2(110, 42)))
		h.add_child(_botao("✕", Color("6a2a35"), Online.mandar.bind({"t": "excluir", "id": a.id}), Vector2(44, 42)))
	if s.enviados.size() > 0:
		_texto(lista, "Pedidos enviados", 17, Color("45e0d8"))
		for a in s.enviados:
			var h := _linha_online(str(a.nick) + "  (aguardando)")
			h.add_child(_botao("Cancelar", Color("6a2a35"), Online.mandar.bind({"t": "excluir", "id": a.id}), Vector2(100, 44)))


func _linha_online(t: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	lista.add_child(h)
	_texto(h, t)
	return h


func _convidar(id) -> void:
	pendente = ""
	Online.mandar({"t": "convidar", "id": id})


func _adicionar() -> void:
	var id := campo.text.strip_edges()
	if Online.ligado():
		Online.mandar({"t": "adicionar", "id": id})
		campo.text = ""
		return
	var d := _dados()
	if id == "" or id == str(get_tree().current_scene.perfil.get("id_conta", "")):
		aviso.text = "Digite o ID de outra pessoa."
		return
	if id in d.enviados or id in d.amigos:
		aviso.text = "Esse ID já está na lista."
		return
	d.enviados.append(id)
	campo.text = ""
	aviso.text = "Pedido guardado. Ele só chega quando o jogo estiver online."
	_salvar()


func _responder(id, aceitar: bool) -> void:
	var d := _dados()
	d.recebidos.erase(id)
	if aceitar:
		d.amigos.append(id)
	_salvar()


func _tirar(onde: String, id) -> void:
	_dados()[onde].erase(id)
	_salvar()


func _equipe(n: int) -> void:
	_dados().equipe = n
	get_tree().current_scene.salvar_perfil()
	_fechar_opcoes()


func _salvar() -> void:
	get_tree().current_scene.salvar_perfil()
	_listar()
