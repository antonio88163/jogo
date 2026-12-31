# carregamento, login por e-mail, engrenagem do lobby e sair da conta (autoload)
extends Node

const B = preload("res://boneco.gd")
const M = preload("res://modelos.gd")
const ARQUIVO := "user://conta.cfg"
const LARANJA := Color("ff9d2e")
const DURA := 3.5

var camada: CanvasLayer
var boneco: Node3D
var barra: ProgressBar
var tempo := 0.0
var carregando := false
var emote := ""


func _ready() -> void:
	_carregamento()


func email() -> String:
	var c := ConfigFile.new()
	if c.load(ARQUIVO) != OK:
		return ""
	return str(c.get_value("conta", "email", ""))


func _process(delta: float) -> void:
	tempo += delta
	if is_instance_valid(boneco):
		B.posar(boneco, {"tempo": tempo, "pose": "paraquedas" if carregando else "pe", "emote": emote}, delta)
	if carregando:
		barra.value = minf(100.0, tempo / DURA * 100.0)
		if tempo >= DURA:
			carregando = false
			if email() == "":
				_login()
			else:
				_fechar()
	_lobby()


# ---------- telas ----------

func _fechar() -> void:
	if is_instance_valid(camada):
		camada.queue_free()
	camada = null
	boneco = null


func _fundo(cima: Color, baixo: Color) -> Control:
	_fechar()
	camada = CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([cima, baixo])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	var f := TextureRect.new()
	f.texture = tex
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	camada.add_child(f)
	return f


# desenha o boneco em 3D dentro de um pedaço da tela
func _cena(pai: Control, de: float, ate: float, paraquedas: bool) -> void:
	var quadro := SubViewportContainer.new()
	quadro.stretch = true
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(quadro)
	quadro.anchor_left = de
	quadro.anchor_right = ate
	quadro.anchor_bottom = 1.0
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	quadro.add_child(vp)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35, 30, 0)
	vp.add_child(sol)
	var luz := OmniLight3D.new()
	luz.position = Vector3(-2, 2, 3)
	luz.omni_range = 12.0
	vp.add_child(luz)
	boneco = B.pessoa({"conjunto": 1, "pele": "c98d68", "cabelo": "d8d8dc", "penteado": 1})
	boneco.rotation.y = PI
	vp.add_child(boneco)
	var nov := get_node_or_null("/root/Novidades")
	if nov and nov._malha:
		nov._vestir(boneco)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 40.0
	var alto := 2.2
	var meio := 1.0
	if paraquedas:
		var p: Node3D = M.paraquedas()
		boneco.add_child(p)
		var topo := _topo(p, Transform3D.IDENTITY)
		alto = maxf(topo, 2.2) + 0.6
		meio = alto / 2.0 - 0.2
	cam.position = Vector3(0, meio, alto / 2.0 / tan(deg_to_rad(20.0)) * 1.15)
	cam.current = true


func _topo(n: Node, antes: Transform3D) -> float:
	var t := antes
	if n is Node3D:
		t = antes * n.transform
	var y := 0.0
	if n is MeshInstance3D and n.mesh:
		var caixa: AABB = t * n.get_aabb()
		y = caixa.end.y
	for c in n.get_children():
		y = maxf(y, _topo(c, t))
	return y


func _texto(pai: Control, t: String, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pai.add_child(l)
	return l


func _prender(c: Control, a: Vector2, p: Vector2, tam: Vector2) -> void:
	c.anchor_left = a.x
	c.anchor_right = a.x
	c.anchor_top = a.y
	c.anchor_bottom = a.y
	c.offset_left = p.x
	c.offset_top = p.y
	c.offset_right = p.x + tam.x
	c.offset_bottom = p.y + tam.y


func _carregamento() -> void:
	var f := _fundo(Color("1c5fb8"), Color("9fd6f5"))
	emote = ""
	carregando = true
	tempo = 0.0
	_cena(f, 0.2, 0.8, true)
	_prender(_texto(f, "ILHA FINAL", 64, Color.WHITE), Vector2(0, 0), Vector2(30, 20), Vector2(440, 80))
	_prender(_texto(f, "Carregando...", 24, Color.WHITE), Vector2(0.5, 1), Vector2(-200, -84), Vector2(400, 34))
	barra = ProgressBar.new()
	barra.show_percentage = false
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = LARANJA
	cheio.set_corner_radius_all(6)
	barra.add_theme_stylebox_override("fill", cheio)
	f.add_child(barra)
	_prender(barra, Vector2(0.5, 1), Vector2(-300, -44), Vector2(600, 16))


func _login() -> void:
	var f := _fundo(Color("2b1b4e"), Color("f08a3c"))
	emote = "Dance"
	_cena(f, 0.55, 1.0, false)
	# o formulário fica em cima para o teclado do celular não tapar
	_prender(_texto(f, "ILHA FINAL", 56, Color.WHITE), Vector2(0.28, 0), Vector2(-280, 30), Vector2(560, 70))
	_prender(_texto(f, "Entra com teu e-mail", 26, LARANJA), Vector2(0.28, 0), Vector2(-280, 110), Vector2(560, 36))
	var campo := LineEdit.new()
	campo.placeholder_text = "seuemail@gmail.com"
	campo.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 28)
	f.add_child(campo)
	_prender(campo, Vector2(0.28, 0), Vector2(-240, 165), Vector2(480, 68))
	var erro := _texto(f, "", 20, Color("ffd0c8"))
	_prender(erro, Vector2(0.28, 0), Vector2(-240, 330), Vector2(480, 30))
	var entrar := func():
		var e := campo.text.strip_edges().to_lower()
		if RegEx.create_from_string("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$").search(e) == null:
			erro.text = "Escreve um e-mail válido"
			return
		var c := ConfigFile.new()
		c.set_value("conta", "email", e)
		if c.save(ARQUIVO) != OK:
			erro.text = "Não deu para salvar, tenta de novo"
			return
		DisplayServer.virtual_keyboard_hide()
		_fechar()
	campo.text_submitted.connect(func(_t): entrar.call())
	var b := Button.new()
	b.text = "CRIAR CONTA / ENTRAR"
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 26)
	var s := StyleBoxFlat.new()
	s.bg_color = Color("e07f14")
	s.set_corner_radius_all(10)
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, s)
	b.pressed.connect(entrar)
	f.add_child(b)
	_prender(b, Vector2(0.28, 0), Vector2(-240, 248), Vector2(480, 72))


func _sair() -> void:
	DirAccess.remove_absolute(ARQUIVO)
	var jogo := get_tree().current_scene
	jogo.hud.mostrar_lobby()
	_login()


# ---------- lobby e configurações ----------

func _lobby() -> void:
	var jogo := get_tree().current_scene
	if jogo == null:
		return
	var hud = jogo.get("hud")
	if hud == null or hud.tela == null or not hud.tela.visible:
		return
	var tela: Control = hud.tela
	var no_lobby := false
	for c in tela.get_children():
		if c is Button and c.text == "JOGAR":
			no_lobby = true
		if c is PanelContainer and c.get_child_count() > 0:
			_config(hud, c.get_child(0))
	if not no_lobby or tela.has_node("Engrenagem"):
		return
	for c in tela.get_children():
		if c is Button and c.text == "CONFIGURAÇÕES":
			c.visible = false
		# abre espaço para a engrenagem no canto
		if c is Label and c.text in ["ILHA FINAL", "24 caem na ilha, só 1 sai"]:
			c.offset_left -= 96
			c.offset_right -= 96
	var g: Button = hud.botao(tela, "", Color(0.09, 0.13, 0.19, 0.9), hud.mostrar_config, Vector2(76, 76))
	g.name = "Engrenagem"
	_prender(g, Vector2(1, 0), Vector2(-98, 18), Vector2(76, 76))
	g.draw.connect(func():
		var m := g.size / 2
		for i in 8:
			var d := Vector2.UP.rotated(i * TAU / 8.0)
			g.draw_line(m + d * 16.0, m + d * 27.0, Color.WHITE, 10.0, true)
		g.draw_arc(m, 15.0, 0, TAU, 48, Color.WHITE, 10.0, true))


func _config(hud, col: Node) -> void:
	if col.has_node("SairConta") or col.get_child_count() == 0:
		return
	var titulo := col.get_child(0)
	if not titulo is Label or titulo.text != "CONFIGURAÇÕES":
		return
	var b: Button = hud.botao(col, "SAIR DA CONTA", Color("7a2c2c"), _sair, Vector2(560, 62), 22)
	b.name = "SairConta"
