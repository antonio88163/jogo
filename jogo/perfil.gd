# lobby compacto, perfil grande, escolha de modo e boneco que gira (autoload)
extends Node

const AVATARES := ["3a5a8c", "8c3a4a", "2e7d5a", "6a4a9a", "b0661f", "2b2f3a"]

var giro := 0.0


func _ready() -> void:
	process_priority = 100


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenDrag:
		var jogo = get_tree().current_scene
		if jogo and jogo.palco.visible and (jogo.hud.tela.has_node("CardPerfil") or jogo.hud.tela.has_node("Perfil")):
			giro += ev.relative.x * 0.01


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	if jogo.palco.visible and is_instance_valid(jogo.boneco_lobby):
		jogo.boneco_lobby.rotation.y = PI + giro
	var tela: Control = jogo.hud.tela
	if tela.has_node("Carteira"):
		tela.get_node("Carteira").hide()
	if tela.has_node("Engrenagem"):
		_estilo(tela.get_node("Engrenagem"), Color("1b2a41"))
	if not tela.visible or tela.has_node("CardPerfil"):
		return
	var velho: Control = null
	var jogar: Button = null
	for c in tela.get_children():
		if c is PanelContainer and velho == null:
			velho = c
		if c is Button and c.text == "JOGAR":
			jogar = c
	if jogar == null or velho == null:
		return
	velho.hide()
	var y := -70
	for c in tela.get_children():
		if c is Label and (c.text == "ILHA FINAL" or c.text.begins_with("24 caem")):
			c.hide()
		if c is Button and (c.text.begins_with("SOLO") or c.text == "TREINO"):
			c.hide()
		elif c is Button and (c.text == "PERSONAGEM" or c.text == "ARSENAL"):
			c.size = Vector2(210, 58)
			jogo.hud._em(c, Vector2(0, 0.5), Vector2(14, y))
			_estilo(c, Color("1b2a41"))
			y += 68
	jogar.size = Vector2(290, 84)
	jogo.hud._em(jogar, Vector2(1, 1), Vector2(-306, -100))
	_estilo(jogar, Color("f08a12"))
	var nome: String = "BR RANQUEADA" if jogo.nivel() >= 8 else "BR CASUAL"
	var modo: Button = _botao(jogo, "MODO: %s  ▲" % nome, Color("1b2a41"), _modos.bind(jogo), Vector2(290, 54), 19)
	jogo.hud._em(modo, Vector2(1, 1), Vector2(-306, -164))
	var card: Button = _botao(jogo, "", Color("111c30"), _abrir.bind(jogo), Vector2(250, 80), 20)
	card.name = "CardPerfil"
	card.position = Vector2(12, 10)
	_foto(jogo, card, Vector2(8, 7), 66.0, int(jogo.perfil.get("avatar", 0)))
	_texto(jogo, card, _nick(jogo), 21, Color.WHITE, Vector2(84, 14))
	_barra(jogo, card, Vector2(84, 54), 150.0)


func _estilo(b: Button, cor: Color) -> void:
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = cor.lightened(0.2) if e == "pressed" else cor
		s.set_corner_radius_all(16)
		s.border_color = cor.lightened(0.35)
		s.border_width_bottom = 5
		b.add_theme_stylebox_override(e, s)


func _botao(jogo, t: String, cor: Color, acao: Callable, tam: Vector2, fonte: int) -> Button:
	var b: Button = jogo.hud.botao(jogo.hud.tela, t, cor, acao, tam, fonte)
	_estilo(b, cor)
	return b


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


func _foto(jogo, pai: Control, p: Vector2, lado: float, avatar: int) -> void:
	var borda := _quadro(pai, p, Vector2(lado, lado), Color("ff9d2e"), 10)
	var fundo := _quadro(borda, Vector2(3, 3), Vector2(lado - 6, lado - 6), Color(str(AVATARES[avatar % 6])), 8)
	_quadro(fundo, Vector2(lado * 0.29, lado * 0.14), Vector2(lado * 0.35, lado * 0.35), Color("dfe8f5"), int(lado))
	_quadro(fundo, Vector2(lado * 0.17, lado * 0.54), Vector2(lado * 0.6, lado * 0.33), Color("dfe8f5"), int(lado * 0.16))
	var selo := _quadro(borda, Vector2(lado - 30, lado - 22), Vector2(30, 22), Color(0.05, 0.07, 0.11, 0.95), 6)
	_texto(jogo, selo, str(jogo.nivel()), 15, Color("ffd36b"), Vector2(6, 0))


func _barra(jogo, pai: Control, p: Vector2, largura: float) -> void:
	var d: Array = jogo.nivel_de(int(jogo.perfil.xp))
	var dentro: float = d[1]
	var pede: float = d[2]
	_quadro(pai, p, Vector2(largura, 8), Color(1, 1, 1, 0.14), 4)
	_quadro(pai, p, Vector2(largura * dentro / pede, 8), Color("ff9d2e"), 4)


# perfil grande à direita, boneco à mostra no meio
func _abrir(jogo) -> void:
	jogo.hud._limpar_tela()
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var w: float = get_viewport().get_visible_rect().size.x
	var caixa := _quadro(jogo.hud.tela, Vector2(w - 660, 20), Vector2(640, 680), Color(0.06, 0.1, 0.17, 0.95), 18)
	caixa.name = "Perfil"
	var atual: int = int(jogo.perfil.get("avatar", 0))
	_foto(jogo, caixa, Vector2(24, 24), 130.0, atual)
	_texto(jogo, caixa, _nick(jogo), 36, Color.WHITE, Vector2(176, 28))
	_texto(jogo, caixa, "ID: %s" % str(jogo.perfil.get("id_conta", "pendente")), 20, Color("9fb0c8"), Vector2(176, 80))
	var d: Array = jogo.nivel_de(int(jogo.perfil.xp))
	_texto(jogo, caixa, "Nível %d   •   %d / %d XP" % d, 19, Color("ffd36b"), Vector2(176, 110))
	_barra(jogo, caixa, Vector2(176, 142), 430.0)
	_texto(jogo, caixa, "Foto:", 18, Color.WHITE, Vector2(24, 182))
	for i in 6:
		var b: Button = jogo.hud.botao(caixa, "✓" if i == atual else "", Color(str(AVATARES[i])), func():
			jogo.perfil.avatar = i
			jogo.salvar_perfil()
			_abrir(jogo), Vector2(70, 48), 22)
		b.position = Vector2(100 + i * 86, 172)
	var rank = get_node("/root/Rank")
	var p: Array = rank.patente(int(jogo.perfil.get("pontos", 0)))
	var linha: String = "%d / %d pontos" % [p[3], p[4]] if jogo.nivel() >= 8 else "Ranqueada libera no nível 8"
	var cartao: Control = rank.cartao(caixa, p, linha)
	cartao.position = Vector2(135, 244)
	_texto(jogo, caixa, "Patente máxima do jogo: Lenda", 18, Color("ff4d5e"), Vector2(180, 370))
	var dados := [["Partidas", "partidas"], ["Vitórias", "vitorias"], ["Abates", "abates"], ["Moedas", "moedas"]]
	for i in 4:
		var q := _quadro(caixa, Vector2(24 + i * 150, 430), Vector2(140, 110), Color(1, 1, 1, 0.07), 12)
		_texto(jogo, q, str(int(jogo.perfil.get(dados[i][1], 0))), 34, Color("45e0d8"), Vector2(16, 18))
		_texto(jogo, q, str(dados[i][0]), 18, Color("cfd8e8"), Vector2(16, 72))


func _modos(jogo) -> void:
	jogo.hud._limpar_tela(Color(0.03, 0.05, 0.1, 0.96))
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var w: float = get_viewport().get_visible_rect().size.x
	_texto(jogo, jogo.hud.tela, "ESCOLHE O MODO", 40, Color.WHITE, Vector2(w / 2 - 160, 40))
	var br: String = "BATTLE ROYALE\nRanqueada" if jogo.nivel() >= 8 else "BATTLE ROYALE\nCasual (ranqueada no nível 8)"
	var lista := [[br, "b8620f", jogo.hud.mostrar_lobby], ["CS 4x4\nEm breve", "24456e", Callable()],
		["GLADIADORES 1x1 e 2x2\nEm breve", "5a2a5e", Callable()], ["TREINAMENTO\nTestar as armas", "1f6a4a", jogo.hud._treinar]]
	for i in 4:
		var acao: Callable = lista[i][2]
		var b: Button = _botao(jogo, str(lista[i][0]), Color(str(lista[i][1])), acao if acao.is_valid() else func(): pass, Vector2(470, 220), 28)
		b.position = Vector2(w / 2 - 480 + (i % 2) * 490, 130 + (i / 2) * 240)
		b.disabled = not acao.is_valid()
