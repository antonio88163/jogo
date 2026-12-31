# card de perfil, tela de perfil e boneco que gira com o dedo (autoload)
extends Node

var giro := 0.0


func _ready() -> void:
	process_priority = 100   # roda depois do jogo, para o giro valer


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenDrag:
		var jogo = get_tree().current_scene
		if jogo and jogo.palco.visible and jogo.hud.tela.has_node("CardPerfil"):
			giro += ev.relative.x * 0.01


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or not ("hud" in jogo) or jogo.hud == null:
		return
	if jogo.palco.visible and is_instance_valid(jogo.boneco_lobby):
		jogo.boneco_lobby.rotation.y = PI + giro
	var tela = jogo.hud.tela
	if not is_instance_valid(tela) or not tela.visible or tela.has_node("CardPerfil"):
		return
	var velho: Control = null
	var lobby := false
	for c in tela.get_children():
		if c is PanelContainer and velho == null:
			velho = c
		if c is Button and c.text == "JOGAR":
			lobby = true
	if not lobby or velho == null:
		return
	velho.visible = false
	for c in tela.get_children():
		if c is Label and (c.text == "ILHA FINAL" or c.text.begins_with("24 caem")):
			c.visible = false
	var b: Button = jogo.hud.botao(tela, "", Color(0.07, 0.11, 0.18, 0.92), _abrir.bind(jogo), Vector2(440, 128), 20)
	b.name = "CardPerfil"
	b.position = Vector2(22, 18)
	_foto(jogo, b, Vector2(8, 8), 112.0)
	_texto(jogo, b, _nick(jogo), 30, Color.WHITE, Vector2(136, 18))
	_texto(jogo, b, "Toca pra ver teu perfil", 16, Color("9fb0c8"), Vector2(136, 62))
	_barra(jogo, b, Vector2(136, 98), 290.0)


func _nick(jogo) -> String:
	var n := str(Conta.sessao.nick)
	return n if n != "" else str(jogo.perfil.nome)


func _texto(jogo, pai: Control, t: String, tam: int, cor: Color, p: Vector2) -> void:
	var l: Label = jogo.hud.texto(pai, t, tam, cor)
	l.position = p


func _quadro(pai: Control, p: Vector2, tam: Vector2, cor: Color, raio: int) -> Panel:
	var q := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	q.add_theme_stylebox_override("panel", s)
	q.position = p
	q.size = tam
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(q)
	return q


# foto provisória (desenhada) com o nível no canto
func _foto(jogo, pai: Control, p: Vector2, lado: float) -> void:
	var borda := _quadro(pai, p, Vector2(lado, lado), Color("ff9d2e"), 10)
	var fundo := _quadro(borda, Vector2(4, 4), Vector2(lado - 8, lado - 8), Color("3a5a8c"), 7)
	_quadro(fundo, Vector2(lado * 0.29, lado * 0.14), Vector2(lado * 0.35, lado * 0.35), Color("dfe8f5"), int(lado))
	_quadro(fundo, Vector2(lado * 0.17, lado * 0.54), Vector2(lado * 0.59, lado * 0.33), Color("dfe8f5"), int(lado * 0.16))
	var selo := _quadro(borda, Vector2(lado - 48, lado - 32), Vector2(48, 32), Color(0.05, 0.07, 0.11, 0.95), 7)
	var l: Label = jogo.hud.texto(selo, str(jogo.nivel()), 20, Color("ffd36b"))
	l.size = Vector2(48, 32)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _barra(jogo, pai: Control, p: Vector2, largura: float) -> void:
	var d: Array = jogo.nivel_de(int(jogo.perfil.xp))
	_quadro(pai, p, Vector2(largura, 10), Color(1, 1, 1, 0.14), 4)
	_quadro(pai, p, Vector2(largura * float(d[1]) / float(d[2]), 10), Color("ff9d2e"), 4)


func _abrir(jogo) -> void:
	jogo.hud._limpar_tela(Color(0.02, 0.04, 0.08, 0.8))
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var tela: Control = jogo.hud.tela
	var caixa := _quadro(tela, Vector2.ZERO, Vector2(640, 420), Color(0.07, 0.11, 0.18, 0.96), 14)
	caixa.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_foto(jogo, caixa, Vector2(30, 30), 160.0)
	_texto(jogo, caixa, _nick(jogo), 40, Color.WHITE, Vector2(220, 46))
	var d: Array = jogo.nivel_de(int(jogo.perfil.xp))
	var t := "Nível 100 (máximo)" if d[0] >= 100 else "Nível %d   •   %d / %d XP" % d
	_texto(jogo, caixa, t, 20, Color("ffd36b"), Vector2(220, 112))
	_barra(jogo, caixa, Vector2(220, 154), 390.0)
	var dados := [["Partidas", int(jogo.perfil.partidas)], ["Vitórias", int(jogo.perfil.vitorias)], ["Abates", int(jogo.perfil.abates)]]
	for i in 3:
		var q := _quadro(caixa, Vector2(30 + i * 200, 240), Vector2(180, 140), Color(1, 1, 1, 0.07), 10)
		_texto(jogo, q, str(dados[i][1]), 46, Color("45e0d8"), Vector2(24, 24))
		_texto(jogo, q, str(dados[i][0]), 20, Color("cfd8e8"), Vector2(24, 92))
