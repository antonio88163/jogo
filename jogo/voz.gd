# call de voz com os amigos da sala, no lobby e na partida (autoload). Vai pelo repasse "jogo" do servidor
extends Node

const TAXA := 8000

var aberto := false
var captura: AudioEffectCapture
var microfone: AudioStreamPlayer
var tocadores := {}   # id -> player
var estados := {}     # id -> {on, quando}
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
	AudioServer.set_bus_mute(i, true)   # não ouve a própria voz
	microfone = AudioStreamPlayer.new()
	microfone.stream = AudioStreamMicrophone.new()
	microfone.bus = "Mic"
	add_child(microfone)
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	botao = Button.new()
	botao.focus_mode = Control.FOCUS_NONE
	botao.position = Vector2(14, 188)
	botao.size = Vector2(170, 52)
	botao.pressed.connect(_alternar)
	camada.add_child(botao)
	lista = Label.new()
	lista.position = Vector2(196, 188)
	lista.add_theme_font_size_override("font_size", 16)
	lista.add_theme_color_override("font_outline_color", Color.BLACK)
	lista.add_theme_constant_override("outline_size", 6)
	camada.add_child(lista)
	get_tree().on_request_permissions_result.connect(func(_p, ok):
		if ok and aberto:
			microfone.stop()
			microfone.play())
	Online.connect("dados_time", _ouvir)


# amigos de verdade que estão na mesma sala (bot não entra)
func _amigos() -> Array:
	var ids: Array = Online.social.get("amigos", []).map(func(a): return str(a.id))
	return Online.sala.filter(func(j): return str(j.id) != Online.meu_id and str(j.id) in ids)


func _alternar() -> void:
	aberto = not aberto
	aviso_on = 0.0
	if aberto:
		if OS.get_name() == "Android":
			OS.request_permission("RECORD_AUDIO")
		captura.clear_buffer()
		microfone.play()
	else:
		microfone.stop()


func _process(delta: float) -> void:
	var amigos := _amigos() if Online.ligado() else []
	botao.visible = not amigos.is_empty()
	lista.visible = botao.visible
	if amigos.is_empty():
		if aberto:
			_alternar()
		return
	botao.text = "MIC LIGADO" if aberto else "MIC DESLIGADO"
	botao.modulate = Color("6dff8f") if aberto else Color("ff8080")
	var texto := ""
	for j in amigos:
		var e: Dictionary = estados.get(str(j.id), {})
		texto += "%s: mic %s\n" % [str(j.nick), "ligado" if e.get("on", false) else "desligado"]
	lista.text = texto
	aviso_on -= delta
	if aviso_on <= 0.0:
		aviso_on = 1.0
		_mandar("")
	envio -= delta
	if not aberto or envio > 0.0:
		return
	envio = 0.1
	var quadros := captura.get_buffer(captura.get_frames_available())
	var passo := AudioServer.get_mix_rate() / TAXA
	var n := mini(int(quadros.size() / passo), 2400)
	var bytes := PackedByteArray()
	bytes.resize(n)
	var pico := 0.0
	for i in n:
		var x: float = quadros[int(i * passo)].x
		pico = maxf(pico, absf(x))
		bytes[i] = clampi(int(signf(x) * sqrt(absf(x)) * 127.0) + 128, 0, 255)
	if pico > 0.02:   # silêncio não gasta internet
		_mandar(Marshalls.raw_to_base64(bytes))


func _mandar(som: String) -> void:
	Online.mandar({"t": "jogo", "d": {"voz": som, "on": aberto}})


func _ouvir(de: String, d: Dictionary) -> void:
	if not d.has("voz") or not _amigos().any(func(j): return str(j.id) == de):
		return
	estados[de] = {"on": bool(d.get("on", false))}
	var bytes := Marshalls.base64_to_raw(str(d.voz)) if str(d.voz) != "" else PackedByteArray()
	if bytes.is_empty():
		return
	if not tocadores.has(de):
		var p := AudioStreamPlayer.new()
		var g := AudioStreamGenerator.new()
		g.mix_rate = TAXA
		g.buffer_length = 0.6
		p.stream = g
		add_child(p)
		p.play()
		tocadores[de] = p
	var saida: AudioStreamGeneratorPlayback = tocadores[de].get_stream_playback()
	var quadros := PackedVector2Array()
	for b in bytes:
		var v := (b - 128) / 127.0
		var x := v * absf(v)
		quadros.append(Vector2(x, x))
	if saida.can_push_buffer(quadros.size()):
		saida.push_buffer(quadros)
