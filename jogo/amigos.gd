# aba de amigos e equipe (autoload). Sem servidor ainda: os pedidos ficam guardados no celular
extends Node

var camada: CanvasLayer
var icone: Button
var painel: PanelContainer
var lista: VBoxContainer
var campo: LineEdit
var aviso: Label


func _ready() -> void:
	camada = CanvasLayer.new()
	camada.layer = 4
	add_child(camada)
	icone = _botao("👥", Color("1b2a41"), _alternar, Vector2(66, 62))
	camada.add_child(icone)
	icone.hide()
	Online.mudou.connect(_atualizar)


func _atualizar() -> void:
	# convite novo abre o painel, se estiver no lobby
	if painel == null:
		if not Online.convite.is_empty() and icone.visible:
			_alternar()
		return
	if Online.aviso != "":
		aviso.text = Online.aviso
		Online.aviso = ""
	_listar()


func _process(_d: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	var no_lobby: bool = jogo.palco.visible and jogo.hud.tela.visible and jogo.hud.tela.has_node("CardPerfil") and Conta.camada == null
	icone.visible = no_lobby
	icone.position = Vector2(get_viewport().get_visible_rect().size.x - 190, 20)
	if not no_lobby and painel != null:
		_fechar()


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
	var jogo = get_tree().current_scene
	painel = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.09, 0.16, 0.98)
	s.set_corner_radius_all(16)
	s.set_content_margin_all(14)
	s.border_color = Color("ff9d2e")
	s.set_border_width_all(3)
	painel.add_theme_stylebox_override("panel", s)
	painel.position = Vector2(get_viewport().get_visible_rect().size.x - 500, 100)
	painel.custom_minimum_size = Vector2(486, 606)
	camada.add_child(painel)
	var col := VBoxContainer.new()
	painel.add_child(col)
	_texto(col, "AMIGOS   •   Seu ID: %s" % str(jogo.perfil.get("id_conta", "pendente")), 22, Color("ffd36b"))
	var linha := HBoxContainer.new()
	col.add_child(linha)
	campo = LineEdit.new()
	campo.placeholder_text = "Pesquisar pelo ID"
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo.add_theme_font_size_override("font_size", 22)
	linha.add_child(campo)
	linha.add_child(_botao("+ Adicionar", Color("1f6a4a"), _adicionar, Vector2(140, 52)))
	aviso = _texto(col, "Conectado." if Online.ligado() else "Sem ligação com o servidor online.", 15, Color("9fb0c8"))
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(rolagem)
	lista = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(lista)
	_texto(col, "Tamanho da equipe", 17)
	var times := HBoxContainer.new()
	col.add_child(times)
	for n in [1, 2, 3, 4]:
		var nome: String = ["SOLO", "DUO", "TRIO", "SQUAD"][n - 1]
		var cor := Color("b8620f") if int(_dados().equipe) == n else Color("24456e")
		times.add_child(_botao("%s (%d)" % [nome, n], cor, _equipe.bind(n), Vector2(108, 48)))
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
	var h := HBoxContainer.new()
	lista.add_child(h)
	_texto(h, "👤 ID " + id)
	return h


func _listar_online() -> void:
	if not Online.convite.is_empty():
		var h := _linha_online("%s te chamou pro time" % Online.convite.nick)
		h.add_child(_botao("Entrar", Color("1f6a4a"), _aceitar_convite, Vector2(100, 44)))
		h.add_child(_botao("Agora não", Color("6a2a35"), _recusar_convite, Vector2(110, 44)))
	if not Online.sala.is_empty():
		_texto(lista, "Seu time", 17, Color("ffd36b"))
		for j in Online.sala:
			_linha_online(str(j.nick))
		lista.add_child(_botao("Sair do time", Color("6a2a35"), Online.mandar.bind({"t": "sair"}), Vector2(160, 44)))
	var s: Dictionary = Online.social
	_texto(lista, "Pedidos recebidos (%d)" % s.recebidos.size(), 17, Color("45e0d8"))
	for a in s.recebidos:
		var h := _linha_online(str(a.nick))
		h.add_child(_botao("Aceitar", Color("1f6a4a"), Online.mandar.bind({"t": "responder", "id": a.id, "ok": true}), Vector2(100, 44)))
		h.add_child(_botao("Recusar", Color("6a2a35"), Online.mandar.bind({"t": "responder", "id": a.id, "ok": false}), Vector2(100, 44)))
	_texto(lista, "Amigos (%d)" % s.amigos.size(), 17, Color("45e0d8"))
	for a in s.amigos:
		var h := _linha_online("%s %s" % ["🟢" if a.online else "⚪", a.nick])
		if a.online:
			h.add_child(_botao("Chamar", Color("1f6a4a"), Online.mandar.bind({"t": "convidar", "id": a.id}), Vector2(100, 44)))
		h.add_child(_botao("Excluir", Color("6a2a35"), Online.mandar.bind({"t": "excluir", "id": a.id}), Vector2(100, 44)))
	_texto(lista, "Pedidos enviados (%d)" % s.enviados.size(), 17, Color("45e0d8"))
	for a in s.enviados:
		var h := _linha_online(str(a.nick) + "  (aguardando)")
		h.add_child(_botao("Cancelar", Color("6a2a35"), Online.mandar.bind({"t": "excluir", "id": a.id}), Vector2(100, 44)))


func _linha_online(t: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	lista.add_child(h)
	_texto(h, t)
	return h


func _aceitar_convite() -> void:
	Online.mandar({"t": "aceitar", "id": Online.convite.id})
	_recusar_convite()


func _recusar_convite() -> void:
	Online.convite = {}
	_listar()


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
	_fechar()
	_alternar()


func _salvar() -> void:
	get_tree().current_scene.salvar_perfil()
	_listar()
