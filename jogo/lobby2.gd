# teleporte no treino, foto do celular no perfil e acabamento nas telas (autoload)
extends Node

const FOTO := "user://foto.png"
const LUGARES := [
	["Entrada", 0.0, -15.0], ["Armas", 0.0, -30.0], ["Alvo", 0.0, -40.0],
	["Casa da esquerda", -15.0, -41.0], ["Casa da direita", 15.0, -41.0]]

var camada: CanvasLayer
var botao_tp: Button
var lugar := 0
var textura: Texture2D


func _ready() -> void:
	process_priority = 220
	camada = CanvasLayer.new()
	camada.layer = 5
	add_child(camada)
	botao_tp = Button.new()
	botao_tp.custom_minimum_size = Vector2(280, 60)
	botao_tp.add_theme_font_size_override("font_size", 20)
	botao_tp.focus_mode = Control.FOCUS_NONE
	botao_tp.pressed.connect(_teleportar)
	camada.add_child(botao_tp)
	botao_tp.hide()
	_nome_botao()
	if FileAccess.file_exists(FOTO):
		var img := Image.load_from_file(FOTO)
		if img != null:
			textura = ImageTexture.create_from_image(img)


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("palco") == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	var treinando: bool = jogo.treino and jogo.rodando and jogo.eu != null and not jogo.palco.visible
	botao_tp.visible = treinando
	if treinando:
		var w: float = get_viewport().get_visible_rect().size.x
		botao_tp.position = Vector2(w / 2.0 - 140.0, 84.0)
		return
	var tela: Control = jogo.hud.tela
	for c in tela.get_children():
		if c.is_queued_for_deletion():
			continue
		if c.name == "CardPerfil":
			_por_foto(c)
		elif c.name == "Perfil":
			_perfil_grande(jogo, c)
		elif c is Button and (c.text.begins_with("BATTLE ROYALE") or c.text.begins_with("CS 4x4") or c.text.begins_with("GLADIADORES") or c.text.begins_with("TREINAMENTO")):
			_enfeitar(c)


func _nome_botao() -> void:
	botao_tp.text = "TELEPORTE: %s" % LUGARES[lugar][0]


func _teleportar() -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.eu == null:
		return
	var p: Array = LUGARES[lugar]
	var x: float = p[1]
	var z: float = p[2]
	var y: float = jogo.ilha.altura(x, z)
	jogo.eu.pos = Vector3(x, y, z)
	lugar = (lugar + 1) % LUGARES.size()
	_nome_botao()


# borda dourada e sombra nos cartões de modo
func _enfeitar(b: Button) -> void:
	if b.has_meta("enfeitado"):
		return
	b.set_meta("enfeitado", true)
	for e in ["normal", "hover", "pressed", "disabled"]:
		var velho = b.get_theme_stylebox(e)
		if velho is StyleBoxFlat:
			var s: StyleBoxFlat = velho.duplicate()
			s.set_border_width_all(3)
			s.border_width_bottom = 8
			s.border_color = Color("5a6478") if e == "disabled" else Color("ffd36b")
			s.shadow_color = Color(0, 0, 0, 0.5)
			s.shadow_size = 12
			b.add_theme_stylebox_override(e, s)


func _perfil_grande(jogo, caixa: Control) -> void:
	_por_foto(caixa)
	if caixa.has_meta("enfeitado"):
		return
	caixa.set_meta("enfeitado", true)
	var velho = caixa.get_theme_stylebox("panel")
	if velho is StyleBoxFlat:
		var s: StyleBoxFlat = velho.duplicate()
		s.set_border_width_all(3)
		s.border_color = Color("ff9d2e")
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 16
		caixa.add_theme_stylebox_override("panel", s)
	# botões pequenos no alto, embaixo do nome, sem cobrir a tabela de patentes
	var enviar: Button = jogo.hud.botao(caixa, "GALERIA", Color("1f6a4a"), _escolher, Vector2(104, 40), 16)
	enviar.position = Vector2(406, 86)
	var tirar: Button = jogo.hud.botao(caixa, "REMOVER", Color("6a2a35"), _remover, Vector2(104, 40), 16)
	tirar.position = Vector2(518, 86)


# a foto entra dentro da moldura, por baixo do selo de nível
func _por_foto(pai: Control) -> void:
	for c in pai.get_children():
		if c is Panel and c.get_child_count() > 0 and c.get_child(0) is Panel:
			var fundo: Control = c.get_child(0)
			var atual = fundo.get_node_or_null("FotoCelular")
			if atual == null and textura != null:
				var t := TextureRect.new()
				t.name = "FotoCelular"
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				t.mouse_filter = Control.MOUSE_FILTER_IGNORE
				t.texture = textura
				t.size = fundo.size
				fundo.add_child(t)
			elif atual != null:
				atual.visible = textura != null
				if textura != null:
					atual.texture = textura
			return


func _escolher() -> void:
	if OS.get_name() == "Android":
		OS.request_permissions()
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		_aviso("Este celular não deixou abrir a galeria")
		return
	DisplayServer.file_dialog_show("Escolhe a foto", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Imagens"]), _escolhida)


func _escolhida(ok: bool, caminhos: PackedStringArray, _filtro: int) -> void:
	if ok and not caminhos.is_empty():
		_salvar.call_deferred(caminhos[0])


func _salvar(caminho: String) -> void:
	var dados := FileAccess.get_file_as_bytes(caminho)
	var img := Image.new()
	var erro := ERR_FILE_CANT_READ
	if dados.size() > 12:
		if dados[0] == 0x89 and dados[1] == 0x50:
			erro = img.load_png_from_buffer(dados)
		elif dados[0] == 0xFF and dados[1] == 0xD8:
			erro = img.load_jpg_from_buffer(dados)
		elif dados[0] == 0x52 and dados[8] == 0x57:
			erro = img.load_webp_from_buffer(dados)
	if erro != OK:
		_aviso("Não consegui abrir essa foto")
		return
	var lado := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - lado) / 2, (img.get_height() - lado) / 2, lado, lado))
	img.resize(256, 256)
	img.save_png(FOTO)
	textura = ImageTexture.create_from_image(img)


func _remover() -> void:
	if FileAccess.file_exists(FOTO):
		DirAccess.remove_absolute(FOTO)
	textura = null


func _aviso(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.position = Vector2(40, 660)
	camada.add_child(l)
	get_tree().create_timer(3.0).timeout.connect(l.queue_free)
