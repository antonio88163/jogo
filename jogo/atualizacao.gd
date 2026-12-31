# Aviso de versão nova: baixa o APK dentro do jogo e abre o instalador do Android
extends Control

const Versao = preload("res://versao.gd")
const APK := "user://atualizacao.apk"

var h                    # o HUD
var dados := {}
var recusado := false
var req: HTTPRequest
var estado: Label
var barra: ProgressBar
var instalar_b: Button
var recusar_b: Button
var pronto := false


func montar() -> void:
	var marca := FileAccess.open("user://versao_exigida.txt", FileAccess.WRITE)
	if marca:
		marca.store_string(str(int(dados.versionCode)))
		marca.close()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# APK que sobrou de uma atualização anterior
	DirAccess.remove_absolute(APK)
	var escuro := ColorRect.new()
	escuro.color = Color(0, 0, 0, 0.7)
	escuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(escuro)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", h.caixa(Color(0.06, 0.09, 0.14, 0.98), 12, h.LARANJA))
	centro.add_child(painel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	painel.add_child(col)
	h.texto(col, "ATUALIZAÇÃO OBRIGATÓRIA", 26, h.LARANJA)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 18)
	col.add_child(linha)
	var foto := TextureRect.new()
	foto.texture = load("res://icone.png")
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	foto.custom_minimum_size = Vector2(130, 130)
	linha.add_child(foto)
	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(390, 0)
	linha.add_child(info)
	h.texto(info, "Ilha Final", 34)
	h.texto(info, "Versão %d  (a sua é a %d)" % [int(dados.versionCode), Versao.CODIGO], 20, Color("cfd8e8"))
	if int(dados.get("tamanho", 0)) > 0:
		h.texto(info, "Tamanho: %d MB" % ceili(int(dados.tamanho) / 1048576.0), 18, Color("aebbd0"))
	if str(dados.get("novidades", "")) != "":
		var n: Label = h.texto(info, "Novidades: " + str(dados.novidades), 18, Color("aebbd0"))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	barra = ProgressBar.new()
	barra.custom_minimum_size = Vector2(0, 22)
	barra.visible = false
	barra.add_theme_stylebox_override("background", h.caixa(Color(1, 1, 1, 0.12), 3))
	barra.add_theme_stylebox_override("fill", h.caixa(Color("1f7a44"), 3))
	col.add_child(barra)
	estado = h.texto(col, "", 17, Color("cfd8e8"))
	estado.custom_minimum_size = Vector2(540, 0)
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var botoes := HBoxContainer.new()
	botoes.add_theme_constant_override("separation", 14)
	botoes.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(botoes)
	recusar_b = h.botao(botoes, "SAIR", Color(0.2, 0.24, 0.32), _sair, Vector2(200, 66), 22)
	instalar_b = h.botao(botoes, "INSTALAR", Color("1f7a44"), _instalar, Vector2(250, 66), 26)


func abrir() -> void:
	recusado = false
	show()
	move_to_front()


# sem atualizar não joga: fecha, e o aviso volta na próxima abertura
func _sair() -> void:
	get_tree().quit()


func _instalar() -> void:
	if pronto:
		_abrir_instalador()
		return
	req = HTTPRequest.new()
	req.download_file = APK
	add_child(req)
	req.request_completed.connect(_baixou)
	if req.request(str(dados.url)) != OK:
		_falhou()
		return
	instalar_b.disabled = true
	barra.visible = true
	barra.value = 0
	estado.text = "Baixando..."


func _baixou(res: int, codigo: int, _h: PackedStringArray, _corpo: PackedByteArray) -> void:
	req.queue_free()
	req = null
	if res != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		_falhou()
		return
	pronto = true
	barra.value = 100
	instalar_b.disabled = false
	_abrir_instalador()


func _falhou() -> void:
	if req:
		req.queue_free()
		req = null
	DirAccess.remove_absolute(APK)
	barra.visible = false
	instalar_b.disabled = false
	estado.text = "Não deu pra baixar. Veja a internet e toque em INSTALAR de novo."


func _abrir_instalador() -> void:
	if OS.shell_open(ProjectSettings.globalize_path(APK)) == OK:
		estado.text = "Confirme no Android. Se ele pedir permissão, libere o Ilha Final, volte e toque em INSTALAR."
	else:
		# plano B: baixa pelo navegador
		OS.shell_open(str(dados.url))


func _process(_delta: float) -> void:
	if req and req.get_body_size() > 0:
		barra.value = 100.0 * req.get_downloaded_bytes() / req.get_body_size()
