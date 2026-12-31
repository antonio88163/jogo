# dinheiro, ID da conta e aviso de reconexão (por cima da conta.gd)
extends "res://conta.gd"

var rede_t := 3.0
var faixa: CanvasLayer
var rodava := false
var partidas_antes := 0
var id_t := 5.0


# moedas e ID sobem e descem junto com o perfil
func _retrato() -> String:
	var d: Dictionary = JSON.parse_string(super())
	var jogo = get_tree().current_scene
	if jogo.perfil.has("moedas"):
		d["moedas"] = float(int(jogo.perfil.moedas))
	if jogo.perfil.has("id_conta"):
		d["id_conta"] = str(jogo.perfil.id_conta)
	return JSON.stringify(d)


func _aplicar(doc: Dictionary) -> void:
	var jogo = get_tree().current_scene
	var p = JSON.parse_string(str(doc.get("fields", {}).get("perfil", {}).get("stringValue", "{}")))
	if p is Dictionary:
		for k in ["moedas", "id_conta"]:
			if p.has(k):
				jogo.perfil[k] = p[k]
			else:
				jogo.perfil.erase(k)
	super(doc)


func _encerrar() -> void:
	var jogo = get_tree().current_scene
	jogo.perfil.erase("moedas")
	jogo.perfil.erase("id_conta")
	jogo.salvar_perfil()
	super()


func _process(delta: float) -> void:
	super(delta)
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	# fim de partida: paga as moedas
	if rodava and not jogo.rodando and int(jogo.perfil.partidas) == partidas_antes + 1:
		var ganhou: int = 5 + jogo.abates_partida * 3 + (30 if jogo.eu and jogo.eu.vivo else 0)
		jogo.perfil.moedas = int(jogo.perfil.get("moedas", 0)) + ganhou
		jogo.salvar_perfil()
	rodava = jogo.rodando
	partidas_antes = int(jogo.perfil.partidas)
	rede_t -= delta
	if rede_t <= 0.0:
		rede_t = 1000.0
		_testar_rede()
	id_t -= delta
	if id_t <= 0.0:
		id_t = 20.0
		if pronto and not ocupado and not jogo.rodando and str(sessao.nick) != "" and not jogo.perfil.has("id_conta"):
			_criar_id()
	var tela: Control = jogo.hud.tela
	if tela.visible and tela.has_node("CardPerfil"):
		if not tela.has_node("Carteira"):
			var novo: Label = jogo.hud.texto(tela, "", 20, Color("ffd36b"))
			novo.name = "Carteira"
			novo.position = Vector2(26, 154)
		tela.get_node("Carteira").text = "Moedas: %d     ID: %s" % [int(jogo.perfil.get("moedas", 0)), str(jogo.perfil.get("id_conta", "pendente"))]


# o banco não deixa criar o mesmo documento duas vezes, então o ID não repete
func _criar_id() -> void:
	if not await _renovar():
		return
	var novo := str(randi_range(10000, 99999)) + str(randi_range(100000, 999999))
	var r: Array = await _pedir(HTTPClient.METHOD_POST, BANCO + "/nicks?documentId=_" + novo,
		JSON.stringify({"fields": {"uid": {"stringValue": sessao.uid}}}))
	if r[0] == 200:
		var jogo = get_tree().current_scene
		jogo.perfil.id_conta = novo
		jogo.salvar_perfil()


# a resposta do teste vem vazia: só importa se chegou, sem ler como JSON
func _testar_rede() -> void:
	var req := HTTPRequest.new()
	req.timeout = 15.0
	add_child(req)
	var caiu := true
	if req.request("https://clients3.google.com/generate_204") == OK:
		var r: Array = await req.request_completed
		caiu = r[0] != HTTPRequest.RESULT_SUCCESS
	req.queue_free()
	rede_t = 4.0 if caiu else 10.0
	if caiu and faixa == null:
		faixa = CanvasLayer.new()
		faixa.layer = 70
		add_child(faixa)
		var l := Label.new()
		l.text = "● Reconectando..."
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color("ffd36b"))
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		faixa.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		l.position.y = 4
	elif not caiu and faixa != null:
		faixa.queue_free()
		faixa = null
