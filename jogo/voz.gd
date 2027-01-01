# call de voz com os amigos da sala, no lobby e na partida (autoload). Vai pelo repasse "jogo" do servidor
extends Node

const TAXA := 16000

var aberto := false
var captura: AudioEffectCapture
var microfone: AudioStreamPlayer
var tocadores := {}   # id -> player
var fim := {}         # id -> quando acaba o que já está na fila (ms)
var estados := {}     # id -> {on}
var sobra := PackedVector2Array()
var falando := 0
var envio := 0.0
var aviso_on := 0.0
var botao: Button
var lista: Label


func _ready() -> void:
	var i := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(i, "Mic")
	captura = AudioEffectCapture.new()
	AudioServer.add_bus_effect(i, captura)
	AudioServer.set_bus_mute(i, true)
	microfone = AudioStreamPlayer.new()
	microfone.stream = AudioStreamMicrophone.new()
	microfone.bus = "Mic"
	add_child(microfone)
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	botao = Button.new()
	botao.focus_mode = Control.FOCUS_NONE
	botao.size = Vector2(76, 76)
	botao.flat = true
	# sem o quadrado do tema: só o círculo desenhado
	for estilo in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		botao.add_theme_stylebox_override(estilo, StyleBoxEmpty.new())
	botao.draw.connect(_desenhar)
	botao.pressed.connect(_alternar)
	camada.add_child(botao)
	lista = Label.new()
	lista.add_theme_font_size_override("font_size", 16)
	lista.add_theme_color_override("font_outline_color", Color.BLACK)
	lista.add_theme_constant_override("outline_size", 6)
	camada.add_child(lista)
	get_tree().on_request_permissions_result.connect(func(_p, ok):
		if ok and aberto:
			microfone.stop()
			microfone.play())
	Online.connect("dados_time", _ouvir)


func _amigos() -> Array:
	var ids: Array = Online.social.get("amigos", []).map(func(a): return str(a.id))
	return Online.sala.filter(func(j): return str(j.id) != Online.meu_id and str(j.id) in ids)


# botão redondo com microfone; desligado, um risco vermelho atravessa o desenho
func _desenhar() -> void:
	var c := botao.size / 2.0
	var cor := Color("6dff8f") if aberto else Color.WHITE
	botao.draw_circle(c, 37.0, Color(0, 0, 0, 0.45))
	botao.draw_arc(c, 37.0, 0.0, TAU, 48, Color("6dff8f") if aberto else Color(1, 1, 1, 0.6), 3.0, true)
	botao.draw_line(c + Vector2(0, -13), c + Vector2(0, -1), cor, 14.0)
	botao.draw_circle(c + Vector2(0, -13), 7.0, cor)
	botao.draw_circle(c + Vector2(0, -1), 7.0, cor)
	botao.draw_arc(c + Vector2(0, -1), 13.0, 0.0, PI, 24, cor, 3.5, true)
	botao.draw_line(c + Vector2(0, 12), c + Vector2(0, 20), cor, 3.5)
	botao.draw_line(c + Vector2(-8, 20), c + Vector2(8, 20), cor, 3.5)
	if not aberto:
		botao.draw_line(c + Vector2(-20, -22), c + Vector2(20, 22), Color(0, 0, 0, 0.8), 9.0, true)
		botao.draw_line(c + Vector2(-20, -22), c + Vector2(20, 22), Color("ff4d4d"), 5.0, true)


func _alternar() -> void:
	aberto = not aberto
	aviso_on = 0.0
	sobra.clear()
	if aberto:
		if OS.get_name() == "Android":
			OS.request_permission("RECORD_AUDIO")
		captura.clear_buffer()
		microfone.play()
	else:
		microfone.stop()


# do lado do minimapa na partida; no lobby, embaixo dos botões
func _lugar() -> void:
	var pos := Vector2(14, 188)
	var jogo = get_tree().current_scene
	if jogo and jogo.get("hud") != null and jogo.hud.raiz.visible:
		var mapa: Control = jogo.hud.botoes["mapa"]
		if mapa.visible:
			pos = mapa.position + Vector2(mapa.size.x + 10, 0)
			if pos.x + botao.size.x > get_viewport().get_visible_rect().size.x:
				pos.x = mapa.position.x - botao.size.x - 10
	botao.position = pos
	lista.position = pos + Vector2(0, botao.size.y + 4)


func _process(delta: float) -> void:
	var amigos := _amigos() if Online.ligado() else []
	botao.visible = not amigos.is_empty()
	lista.visible = botao.visible
	if amigos.is_empty():
		if aberto:
			_alternar()
		return
	_lugar()
	botao.queue_redraw()
	var texto := ""
	for j in amigos:
		var e: Dictionary = estados.get(str(j.id), {})
		texto += "%s: mic %s\n" % [str(j.nick), "ligado" if e.get("on", false) else "desligado"]
	lista.text = texto
	aviso_on -= delta
	if aviso_on <= 0.0:
		aviso_on = 1.0
		_mandar("")
	if not aberto:
		return
	envio -= delta
	if envio > 0.0:
		return
	envio = 0.1
	sobra.append_array(captura.get_buffer(captura.get_frames_available()))
	var passo := AudioServer.get_mix_rate() / TAXA
	var n := mini(int(sobra.size() / passo), 2600)
	var bytes := PackedByteArray()
	bytes.resize(n)
	var pico := 0.0
	for i in n:
		# média do trecho: tira o chiado de pular amostras
		var a := int(i * passo)
		var b := maxi(a + 1, int((i + 1) * passo))
		var x := 0.0
		for k in range(a, b):
			x += sobra[k].x
		x /= b - a
		pico = maxf(pico, absf(x))
		var y := signf(x) * log(1.0 + 255.0 * minf(absf(x), 1.0)) / log(256.0)
		bytes[i] = clampi(roundi(y * 127.0) + 128, 0, 255)
	sobra = sobra.slice(int(n * passo))
	# porta de ruído: segura um pouco para não cortar o fim da fala
	falando = 4 if pico > 0.03 else falando - 1
	if falando > 0 and n > 0:
		_mandar(Marshalls.raw_to_base64(bytes))


func _mandar(som: String) -> void:
	Online.mandar({"t": "jogo", "d": {"voz": som, "on": aberto}})


func _ouvir(de: String, d: Dictionary) -> void:
	if not d.has("voz") or not _amigos().any(func(j): return str(j.id) == de):
		return
	estados[de] = {"on": bool(d.get("on", false))}
	if str(d.voz) == "":
		return
	var bytes := Marshalls.base64_to_raw(str(d.voz))
	if not tocadores.has(de):
		var p := AudioStreamPlayer.new()
		var g := AudioStreamGenerator.new()
		g.mix_rate = TAXA
		g.buffer_length = 1.0
		p.stream = g
		add_child(p)
		p.play()
		tocadores[de] = p
	var saida: AudioStreamGeneratorPlayback = tocadores[de].get_stream_playback()
	var quadros := PackedVector2Array()
	var agora := Time.get_ticks_msec()
	if agora > int(fim.get(de, 0)):
		# fila vazia: folga de 0,18 s para a fala não picotar
		quadros.resize(int(TAXA * 0.18))
		fim[de] = agora
		fim[de] += 180
	for b in bytes:
		var y := (b - 128) / 127.0
		var x := signf(y) * (pow(256.0, absf(y)) - 1.0) / 255.0
		quadros.append(Vector2(x, x))
	if saida.can_push_buffer(quadros.size()):
		saida.push_buffer(quadros)
		fim[de] += int(bytes.size() * 1000.0 / TAXA)
