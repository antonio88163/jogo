extends Node3D

const M = preload("res://modelos.gd")
const Versao = preload("res://versao.gd")
const REPO := "https://github.com/antonio88163/jogo/"
const MAPA := 45.0
const DIA := 90.0  # segundos de um dia inteiro

var jogador: Node3D
var camera: Camera3D
var sol: DirectionalLight3D
var ambiente: Environment
var bichos := []
var arvores := []
var arbustos := []
var fogueiras := []

var vida := 100.0
var fome := 100.0
var madeira := 0
var comida := 2
var mortos := 0
var tempo := 0.0
var recorde := 0
var golpe := 0.0
var proximo_bicho := 6.0
var passo := 0.0
var rodando := false

var ui: CanvasLayer
var barra_vida: ProgressBar
var barra_fome: ProgressBar
var rotulo: Label
var aviso: Label
var menu: Control
var menu_titulo: Label
var menu_texto: Label
var bt_jogar: Button
var bt_atualizar: Button
var bt_comer: Button
var bt_fogo: Button
var base_joy: Panel
var bola_joy: Panel
var dedo := -1
var centro_joy := Vector2.ZERO
var direcao := Vector2.ZERO
var link_novo := ""
var foto := ""


func _ready() -> void:
	randomize()
	var salvo := ConfigFile.new()
	if salvo.load("user://jogo.cfg") == OK:
		recorde = salvo.get_value("jogo", "recorde", 0)
	_mundo()
	_interface()
	_procurar_atualizacao()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.trim_prefix("--foto=")
	if foto != "":
		_fotografar()


# ---------- mundo ----------

func _mundo() -> void:
	var we := WorldEnvironment.new()
	ambiente = Environment.new()
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_depth_begin = 26.0
	ambiente.fog_depth_end = 55.0
	we.environment = ambiente
	add_child(we)
	sol = DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-52, -35, 0)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 45.0
	add_child(sol)
	var chao := PlaneMesh.new()
	chao.size = Vector2(MAPA * 2 + 60, MAPA * 2 + 60)
	M.peca(self, chao, Color("4f7d3a"), Vector3.ZERO)
	for i in 140:  # manchas e capim no chão
		var c := Color("5c8c42") if i % 2 == 0 else Color("456f33")
		M.peca(self, M.cone(0.5 + randf() * 1.6, 0.5, 0.02), c, _lugar(0.0) + Vector3(0, 0.011 + i * 0.00005, 0))
		M.peca(self, M.cone(0.14, 0.0, 0.4), Color("6fa14c"), _lugar(0.0) + Vector3(0, 0.2, 0))
	camera = Camera3D.new()
	camera.fov = 50.0
	add_child(camera)
	jogador = M.pessoa()
	add_child(jogador)
	_cenario()
	_hora(0.0)
	_seguir(1.0)


func _lugar(longe: float) -> Vector3:
	while true:
		var p := Vector3(randf_range(-MAPA, MAPA), 0, randf_range(-MAPA, MAPA))
		if p.length() >= longe:
			return p
	return Vector3.ZERO


func _cenario() -> void:
	for lista in [arvores, arbustos, fogueiras]:
		for n in lista:
			n.queue_free()
		lista.clear()
	for i in 130:
		arvores.append(_por(M.pinheiro(), _lugar(6.0)))
		arvores[-1].set_meta("golpes", 3)
	for i in 34:
		arbustos.append(_por(M.arbusto(), _lugar(4.0)))
		arbustos[-1].set_meta("volta", 0.0)
	for i in 28:
		arvores.append(_por(M.pedra(), _lugar(5.0)))
		arvores[-1].set_meta("golpes", -1)


func _por(n: Node3D, p: Vector3) -> Node3D:
	n.position = p
	add_child(n)
	return n


# ---------- interface ----------

func _caixa(cor: Color, raio := 18, borda := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(raio)
	s.border_color = borda
	s.set_border_width_all(3 if borda.a > 0 else 0)
	return s


func _texto(pai: Node, t: String, tam: int) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	pai.add_child(l)
	return l


func _botao(pai: Node, t: String, cor: Color, tam: Vector2, acao: Callable, raio := 22) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = tam
	b.size = tam
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_stylebox_override("normal", _caixa(cor, raio, Color(1, 1, 1, 0.35)))
	b.add_theme_stylebox_override("hover", _caixa(cor, raio, Color(1, 1, 1, 0.35)))
	b.add_theme_stylebox_override("pressed", _caixa(cor.lightened(0.25), raio, Color.WHITE))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b


func _canto(n: Control, canto: int, desloc: Vector2) -> void:
	n.set_anchors_preset(canto)
	n.position = Vector2.ZERO
	n.offset_left = desloc.x
	n.offset_top = desloc.y
	n.offset_right = desloc.x + n.custom_minimum_size.x
	n.offset_bottom = desloc.y + n.custom_minimum_size.y


func _barra(y: float, cor: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.position = Vector2(40, y)
	b.size = Vector2(330, 28)
	b.add_theme_stylebox_override("background", _caixa(Color(0, 0, 0, 0.55), 10))
	b.add_theme_stylebox_override("fill", _caixa(cor, 10))
	ui.add_child(b)
	return b


func _interface() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	barra_vida = _barra(30, Color("e23b4e"))
	barra_fome = _barra(68, Color("eaa531"))
	_texto(ui, "VIDA", 18).position = Vector2(50, 31)
	_texto(ui, "FOME", 18).position = Vector2(50, 69)
	rotulo = _texto(ui, "", 26)
	rotulo.position = Vector2(40, 108)
	aviso = _texto(ui, "", 34)
	aviso.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	aviso.offset_top = 170
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var bater := _botao(ui, "BATER", Color(0.72, 0.16, 0.18, 0.85), Vector2(180, 180), _bater, 90)
	_canto(bater, Control.PRESET_BOTTOM_RIGHT, Vector2(-230, -230))
	bt_comer = _botao(ui, "COMER", Color(0.18, 0.5, 0.25, 0.85), Vector2(140, 140), _comer, 70)
	_canto(bt_comer, Control.PRESET_BOTTOM_RIGHT, Vector2(-400, -170))
	bt_fogo = _botao(ui, "FOGUEIRA\n5 lenhas", Color(0.75, 0.4, 0.08, 0.85), Vector2(140, 140), _acender, 70)
	bt_fogo.add_theme_font_size_override("font_size", 22)
	_canto(bt_fogo, Control.PRESET_BOTTOM_RIGHT, Vector2(-210, -400))

	base_joy = Panel.new()
	base_joy.size = Vector2(220, 220)
	base_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_joy.add_theme_stylebox_override("panel", _caixa(Color(1, 1, 1, 0.12), 110, Color(1, 1, 1, 0.35)))
	ui.add_child(base_joy)
	bola_joy = Panel.new()
	bola_joy.size = Vector2(96, 96)
	bola_joy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bola_joy.add_theme_stylebox_override("panel", _caixa(Color(1, 1, 1, 0.55), 48))
	ui.add_child(bola_joy)

	menu = ColorRect.new()
	menu.color = Color(0.03, 0.05, 0.04, 0.72)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(centro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	centro.add_child(col)
	menu_titulo = _texto(col, "SOBREVIVÊNCIA", 76)
	menu_titulo.add_theme_color_override("font_color", Color("ffd56a"))
	menu_texto = _texto(col, "Corta árvore, come fruta, faz fogueira\ne não deixa os bichos te pegarem.", 30)
	for l in [menu_titulo, menu_texto]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bt_jogar = _botao(col, "JOGAR", Color(0.2, 0.55, 0.26), Vector2(420, 90), _comecar)
	bt_atualizar = _botao(col, "BAIXAR VERSÃO NOVA", Color(0.8, 0.55, 0.1), Vector2(420, 80), func(): OS.shell_open(link_novo))
	bt_atualizar.visible = false
	var v := _texto(col, "versão %d" % Versao.CODIGO, 20)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _soltar_joy() -> void:
	dedo = -1
	direcao = Vector2.ZERO
	var tela := get_viewport().get_visible_rect().size
	centro_joy = Vector2(180, tela.y - 180)


func _unhandled_input(e: InputEvent) -> void:
	if not rodando:
		return
	var meio := get_viewport().get_visible_rect().size.x / 2
	if e is InputEventScreenTouch:
		if e.pressed and dedo == -1 and e.position.x < meio:
			dedo = e.index
			centro_joy = e.position
		elif not e.pressed and e.index == dedo:
			_soltar_joy()
	elif e is InputEventScreenDrag and e.index == dedo:
		direcao = ((e.position - centro_joy) / 90.0).limit_length(1.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: _bater()
			KEY_E: _comer()
			KEY_F: _acender()


func _input(e: InputEvent) -> void:
	# com um dedo no controle, o outro ainda precisa conseguir apertar os botões
	if rodando and e is InputEventScreenTouch and e.pressed and e.index > 0:
		for b in ui.get_children():
			if b is Button and b.get_global_rect().has_point(e.position):
				b.pressed.emit()


func _avisar(t: String) -> void:
	aviso.text = t
	aviso.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(aviso, "modulate:a", 0.0, 0.6)


# ---------- partida ----------

func _comecar() -> void:
	for b in bichos:
		b.queue_free()
	bichos.clear()
	_cenario()
	vida = 100.0
	fome = 100.0
	madeira = 0
	comida = 2
	mortos = 0
	tempo = 0.0
	proximo_bicho = 5.0
	jogador.position = Vector3.ZERO
	jogador.rotation = Vector3.ZERO
	menu.visible = false
	rodando = true
	_soltar_joy()
	_avisar("Sobrevive até o amanhecer!")


func _fim() -> void:
	rodando = false
	_soltar_joy()
	var dias := int(tempo / DIA) + 1
	var pontos := int(tempo) + mortos * 10
	if pontos > recorde:
		recorde = pontos
		var salvo := ConfigFile.new()
		salvo.set_value("jogo", "recorde", recorde)
		salvo.save("user://jogo.cfg")
	menu_titulo.text = "TU MORREU"
	menu_texto.text = "Dia %d  •  %d bichos derrotados\nPontos: %d   Recorde: %d" % [dias, mortos, pontos, recorde]
	bt_jogar.text = "JOGAR DE NOVO"
	menu.visible = true


func _noite() -> float:
	# 0 = dia claro, 1 = noite fechada
	var f := fmod(tempo / DIA, 1.0)
	return smoothstep(0.45, 0.6, f) * (1.0 - smoothstep(0.9, 1.0, f))


func _hora(n: float) -> void:
	var ceu := Color("9fd3e8").lerp(Color("0d1430"), n)
	ambiente.background_color = ceu
	ambiente.fog_light_color = ceu
	ambiente.ambient_light_color = Color("b9c9d6").lerp(Color("3a4a80"), n)
	ambiente.ambient_light_energy = lerpf(0.55, 0.45, n)
	sol.light_color = Color("fff1d6").lerp(Color("8ea6ff"), n)
	sol.light_energy = lerpf(1.1, 0.25, n)


func _seguir(k: float) -> void:
	var alvo := jogador.position + Vector3(0, 11.5, 10.5)
	camera.position = camera.position.lerp(alvo, k)
	camera.look_at(camera.position - Vector3(0, 10.5, 10.5))


func _process(delta: float) -> void:
	for f in fogueiras:
		var c: Node3D = f.get_meta("chama")
		c.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.012 + f.position.x) * 0.14)
	base_joy.visible = rodando
	bola_joy.visible = rodando
	base_joy.position = centro_joy - base_joy.size / 2
	bola_joy.position = centro_joy + direcao * 80.0 - bola_joy.size / 2
	if not rodando:
		return

	var dia_antes := int(tempo / DIA)
	var escuro_antes := _noite() > 0.5
	tempo += delta
	var noite := _noite()
	if noite > 0.5 and not escuro_antes:
		_avisar("Anoiteceu... os bichos vêm aí!")
	if int(tempo / DIA) > dia_antes:
		_avisar("Amanheceu! Dia %d" % (int(tempo / DIA) + 1))
	_hora(noite)

	_andar(delta)
	_bichos_agem(delta)

	proximo_bicho -= delta
	if proximo_bicho <= 0 and bichos.size() < 4 + int(noite * 6) + int(tempo / DIA) * 2:
		_nascer(noite)
		proximo_bicho = lerpf(6.0, 2.5, noite)

	for a in arbustos:
		var volta: float = a.get_meta("volta")
		if volta > 0:
			a.set_meta("volta", volta - delta)
			if volta - delta <= 0:
				a.get_meta("frutas").visible = true
		elif a.position.distance_to(jogador.position) < 1.4:
			a.get_meta("frutas").visible = false
			a.set_meta("volta", 40.0)
			comida += 1
			_avisar("+1 fruta")

	golpe = maxf(golpe - delta, 0.0)
	fome = maxf(fome - delta * 0.9, 0.0)
	if fome <= 0:
		vida -= delta * 3.0
	for f in fogueiras:
		if f.position.distance_to(jogador.position) < 4.0 and fome > 0 and vida > 0:
			vida = minf(vida + delta * 4.0, 100.0)
			break
	barra_vida.value = vida
	barra_fome.value = fome
	rotulo.text = "Dia %d  %s    Lenha: %d    Frutas: %d    Bichos: %d" % [int(tempo / DIA) + 1, "(noite)" if noite > 0.5 else "", madeira, comida, mortos]
	bt_comer.modulate.a = 1.0 if comida > 0 else 0.45
	bt_fogo.modulate.a = 1.0 if madeira >= 5 else 0.45
	_seguir(minf(delta * 6.0, 1.0))
	if vida <= 0:
		barra_vida.value = 0
		_fim()


func _desviar(n: Node3D) -> void:
	# não atravessa árvore nem pedra
	for a in arvores:
		var d: Vector3 = n.position - a.position
		d.y = 0
		if d.length_squared() < 0.6 and d.length_squared() > 0.0001:
			n.position = a.position + d.normalized() * 0.775


func _balancar(n: Node3D, fase: float, forca: float) -> void:
	if n.has_meta("pernas"):
		var p: Array = n.get_meta("pernas")
		for i in p.size():
			p[i].rotation.x = sin(fase + i * PI) * forca
	if n.has_meta("patas"):
		var p: Array = n.get_meta("patas")
		for i in p.size():
			p[i].rotation.y = sin(fase * 1.6 + i * 1.7) * forca * 0.5


func _andar(delta: float) -> void:
	var v := direcao
	var teclas := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if teclas != Vector2.ZERO:
		v = teclas.normalized()
	if v.length() > 0.1:
		jogador.position += Vector3(v.x, 0, v.y) * 5.5 * delta
		jogador.position.x = clampf(jogador.position.x, -MAPA, MAPA)
		jogador.position.z = clampf(jogador.position.z, -MAPA, MAPA)
		jogador.rotation.y = lerp_angle(jogador.rotation.y, atan2(v.x, v.y), minf(delta * 14.0, 1.0))
		passo += delta * 11.0 * v.length()
		_balancar(jogador, passo, 0.8 * v.length())
	else:
		_balancar(jogador, 0.0, 0.0)
	_desviar(jogador)
	var bracos: Array = jogador.get_meta("bracos")
	bracos[0].rotation.x = -sin(passo) * 0.6 if v.length() > 0.1 else 0.0
	bracos[1].rotation.x = -2.6 * sin(golpe / 0.4 * PI) if golpe > 0 else sin(passo) * 0.4 * v.length()


func _nascer(noite: float) -> void:
	var tipos := ["lobo", "lobo", "aranha"]
	if noite > 0.5:
		tipos = ["lobo", "aranha", "zumbi", "zumbi"]
	var tipo: String = tipos.pick_random()
	var b: Node3D = M.lobo() if tipo == "lobo" else (M.aranha() if tipo == "aranha" else M.zumbi())
	var dados := {"lobo": [3, 3.6, 9.0], "aranha": [2, 4.0, 6.0], "zumbi": [5, 2.2, 14.0]}
	b.set_meta("vida", dados[tipo][0])
	b.set_meta("rapidez", dados[tipo][1])
	b.set_meta("dano", dados[tipo][2])
	b.set_meta("espera", 0.0)
	b.set_meta("fase", randf() * TAU)
	var a := randf() * TAU
	b.position = jogador.position + Vector3(cos(a), 0, sin(a)) * randf_range(15.0, 20.0)
	add_child(b)
	bichos.append(b)


func _bichos_agem(delta: float) -> void:
	for b in bichos:
		var para: Vector3 = jogador.position - b.position
		var dist := para.length()
		var rumo := para.normalized()
		# bicho tem medo de fogo
		for f in fogueiras:
			var longe: Vector3 = b.position - f.position
			if longe.length() < 4.5:
				rumo = longe.normalized()
				dist = 99.0
		b.rotation.y = lerp_angle(b.rotation.y, atan2(rumo.x, rumo.z), minf(delta * 8.0, 1.0))
		var fase: float = b.get_meta("fase") + delta * 9.0
		b.set_meta("fase", fase)
		if dist > 1.25:
			b.position += rumo * float(b.get_meta("rapidez")) * delta
			_balancar(b, fase, 0.7)
		var espera: float = maxf(b.get_meta("espera") - delta, 0.0)
		if dist <= 1.4 and espera <= 0:
			vida -= b.get_meta("dano")
			espera = 1.2
			_piscar(jogador)
		b.set_meta("espera", espera)
		_desviar(b)


func _piscar(n: Node3D) -> void:
	n.scale = Vector3(1.2, 0.85, 1.2)
	create_tween().tween_property(n, "scale", Vector3.ONE, 0.2)


func _bater() -> void:
	if not rodando or golpe > 0:
		return
	golpe = 0.4
	var alvo: Node3D = null
	var perto := 2.6
	for b in bichos:
		var d: float = b.position.distance_to(jogador.position)
		if d < perto:
			perto = d
			alvo = b
	if alvo:
		var para := alvo.position - jogador.position
		jogador.rotation.y = atan2(para.x, para.z)
		alvo.position += para.normalized() * 0.9
		_piscar(alvo)
		var v: int = alvo.get_meta("vida") - 1
		alvo.set_meta("vida", v)
		if v <= 0:
			bichos.erase(alvo)
			alvo.queue_free()
			mortos += 1
			if randf() < 0.5:
				comida += 1
				_avisar("Bicho derrotado! +1 comida")
		return
	for a in arvores:
		if a.get_meta("golpes") > 0 and a.position.distance_to(jogador.position) < 2.2:
			var para: Vector3 = a.position - jogador.position
			jogador.rotation.y = atan2(para.x, para.z)
			_piscar(a)
			madeira += 1
			a.set_meta("golpes", a.get_meta("golpes") - 1)
			if a.get_meta("golpes") == 0:
				arvores.erase(a)
				a.queue_free()
			_avisar("+1 lenha")
			return


func _comer() -> void:
	if rodando and comida > 0:
		comida -= 1
		fome = minf(fome + 30.0, 100.0)
		vida = minf(vida + 8.0, 100.0)


func _acender() -> void:
	if not rodando:
		return
	if madeira < 5:
		_avisar("Precisa de 5 lenhas. Bate nas árvores!")
		return
	madeira -= 5
	var frente := Vector3(sin(jogador.rotation.y), 0, cos(jogador.rotation.y))
	fogueiras.append(_por(M.fogueira(), jogador.position + frente * 1.6))
	if fogueiras.size() > 3:
		fogueiras.pop_front().queue_free()


# ---------- atualização ----------

func _procurar_atualizacao() -> void:
	if Versao.CODIGO == 0:
		return
	var req := HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	req.request_completed.connect(func(res, codigo, _h, corpo):
		if res != HTTPRequest.RESULT_SUCCESS or codigo != 200:
			return
		var v = JSON.parse_string(corpo.get_string_from_utf8())
		if v is Dictionary and int(v.get("versionCode", 0)) > Versao.CODIGO and str(v.get("url", "")).begins_with(REPO):
			link_novo = v["url"]
			bt_atualizar.visible = true)
	req.request(REPO + "releases/latest/download/version.json")


# ---------- capturas para teste ----------

func _fotografar() -> void:
	DirAccess.make_dir_recursive_absolute(foto)
	var tirar := func(nome: String):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(foto + "/" + nome + ".png")
	await get_tree().create_timer(1.5).timeout
	await tirar.call("1-menu")
	_comecar()
	for tipo in 6:
		_nascer(0.0 if tipo < 3 else 1.0)
	for b in bichos.size():
		bichos[b].position = Vector3(cos(b * 1.05), 0, sin(b * 1.05)) * 5.0
	madeira = 10
	_acender()
	direcao = Vector2(-0.7, 0.3)
	await get_tree().create_timer(0.7).timeout
	direcao = Vector2.ZERO
	await tirar.call("2-dia")
	tempo = DIA * 0.7
	for i in 6:
		_bater()
		await get_tree().create_timer(0.45).timeout
	await tirar.call("3-noite")
	vida = 0
	await get_tree().create_timer(0.5).timeout
	await tirar.call("4-fim")
	print("CAPTURAS OK bichos=%d mortos=%d" % [bichos.size(), mortos])
	get_tree().quit()
