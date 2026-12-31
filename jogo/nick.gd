# tela para escolher o nick da conta, depois do e-mail (autoload)
extends Node

var espera := 0.0


func _process(delta: float) -> void:
	espera -= delta
	if espera > 0.0:
		return
	espera = 0.1
	var conta := get_node_or_null("/root/Conta")
	if conta == null or conta.carregando or conta.camada != null or conta.email() == "":
		return
	var c := ConfigFile.new()
	c.load(conta.ARQUIVO)
	if str(c.get_value("conta", "nick", "")) == "":
		_tela(conta)


func _tela(conta: Node) -> void:
	var jogo := get_tree().current_scene
	var f: Control = conta._fundo(Color("0d2b3e"), Color("2aa79b"))
	conta.emote = ""
	conta._cena(f, 0.55, 1.0, false)
	conta._prender(conta._texto(f, "Escolhe teu nick", 48, Color.WHITE), Vector2(0.28, 0), Vector2(-280, 45), Vector2(560, 62))
	conta._prender(conta._texto(f, "De 3 a 12 letras, números ou _", 22, Color("ffd36b")), Vector2(0.28, 0), Vector2(-280, 118), Vector2(560, 32))
	var campo := LineEdit.new()
	campo.max_length = 12
	campo.placeholder_text = "Teu nick"
	var atual := str(jogo.perfil.nome)
	if atual != "Jogador":
		campo.text = atual
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 30)
	f.add_child(campo)
	conta._prender(campo, Vector2(0.28, 0), Vector2(-220, 165), Vector2(440, 68))
	var erro: Label = conta._texto(f, "", 20, Color("ffd0c8"))
	conta._prender(erro, Vector2(0.28, 0), Vector2(-240, 330), Vector2(480, 30))
	var pronto := func():
		var n := campo.text.strip_edges()
		if n.length() < 3 or RegEx.create_from_string("^[\\p{L}\\p{N}_]+$").search(n) == null:
			erro.text = "Nick inválido"
			return
		var c := ConfigFile.new()
		c.load(conta.ARQUIVO)
		c.set_value("conta", "nick", n)
		if c.save(conta.ARQUIVO) != OK:
			erro.text = "Não deu para salvar, tenta de novo"
			return
		jogo.perfil.nome = n
		jogo.salvar_perfil()
		DisplayServer.virtual_keyboard_hide()
		conta._fechar()
		jogo.hud.mostrar_lobby()
	campo.text_submitted.connect(func(_t): pronto.call())
	var b := Button.new()
	b.text = "CONFIRMAR"
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 28)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("e07f14")
	s.set_corner_radius_all(10)
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, s)
	b.pressed.connect(pronto)
	f.add_child(b)
	conta._prender(b, Vector2(0.28, 0), Vector2(-220, 248), Vector2(440, 72))
