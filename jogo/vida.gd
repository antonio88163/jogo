# caído: assiste o time até ser salvo e volta de paraquedas; sair da partida tira pontos e XP
extends "res://equipe.gd"

const SALVAR := 6.0      # segundos do companheiro no lugar da queda
const LIMITE := 45.0     # depois disso o time salva de qualquer jeito
const PERDE_PONTOS := 30
const PERDE_XP := 100

var caido := false
var lugar_caido := 1
var queda_pos := Vector3.ZERO
var salvar_t := 0.0
var caido_t := 0.0
var vendo: Lutador
var painel_caido: CanvasLayer
var texto_caido: Label
var alerta: Label
var sair_ate := 0


func _vivos_do_time() -> Array:
	return lutadores.filter(func(l): return l != eu and _aliado(l) and l.vivo)


func _fim(lugar: int) -> void:
	# no 1x1 não tem quem salve; no 2x2 dá para assistir, mas não volta
	if not caido and not treino and eu != null and not eu.vivo and not _vivos_do_time().is_empty():
		_cair_no_time(lugar)
		return
	_fechar_caido()
	perfil.na_partida = false
	super(lugar)
	salvar_perfil()


func _cair_no_time(lugar: int) -> void:
	caido = true
	lugar_caido = lugar
	queda_pos = eu.pos
	salvar_t = 0.0
	caido_t = 0.0
	mirando = false
	curando = 0.0
	vendo = _vivos_do_time()[0]
	painel_caido = CanvasLayer.new()
	painel_caido.layer = 20
	add_child(painel_caido)
	var w: float = get_viewport().get_visible_rect().size.x
	texto_caido = Label.new()
	texto_caido.position = Vector2(w / 2 - 260, 90)
	texto_caido.custom_minimum_size = Vector2(520, 0)
	texto_caido.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_caido.add_theme_font_size_override("font_size", 24)
	texto_caido.add_theme_color_override("font_outline_color", Color.BLACK)
	texto_caido.add_theme_constant_override("outline_size", 8)
	painel_caido.add_child(texto_caido)
	for par in [["◀", -1, w / 2 - 230], ["▶", 1, w / 2 + 110]]:
		var b := Button.new()
		b.text = par[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 34)
		b.position = Vector2(par[2], 610)
		b.size = Vector2(120, 80)
		b.pressed.connect(_trocar_visao.bind(par[1]))
		painel_caido.add_child(b)


func _trocar_visao(passo: int) -> void:
	var time := _vivos_do_time()
	if not time.is_empty():
		vendo = time[posmod(time.find(vendo) + passo, time.size())]


func _fechar_caido() -> void:
	caido = false
	if is_instance_valid(painel_caido):
		painel_caido.queue_free()


func _jogador(delta: float) -> void:
	if not caido:
		super(delta)


func _camera(k: float) -> void:
	if not caido or vendo == null:
		super(k)
		return
	eu.no.visible = false
	var olho := vendo.pos + Vector3(0, 1.8, 0)
	var v := Basis(Vector3.UP, vendo.giro) * Vector3(0.7, 0.6, 3.6)
	var d := v.length()
	var livre: float = ilha.alcance(olho, v / d, d)
	camera.position = camera.position.lerp(olho + v / d * (d if livre >= d else maxf(livre - 0.3, 0.3)), k)
	camera.look_at(olho + Basis(Vector3.UP, vendo.giro) * Vector3(0, 0, -4.0))


func _bot_decide(l: Lutador) -> void:
	super(l)
	if caido and glad == 0 and _aliado(l) and l.alvo == null:
		l.destino = queda_pos


func _salvar_caido() -> void:
	var perto_de: Lutador = vendo
	_fechar_caido()
	eu.vivo = true
	eu.vida = 100.0
	eu.morto_t = 0.0
	eu.estado = "queda"
	eu.pos = perto_de.pos + Vector3(2.0, 60.0, 2.0)
	eu.antes = eu.pos
	eu.no.position = eu.pos
	eu.no.visible = true
	hud.avisar("Teu time te salvou! Cai de paraquedas")


func _process(delta: float) -> void:
	super(delta)
	_partida_valendo()
	if not caido:
		return
	if not rodando or eu == null:
		_fechar_caido()
		return
	var time := _vivos_do_time()
	if lutadores.all(func(l): return _aliado(l) or not l.vivo):
		_fim(1)
		return
	if time.is_empty():
		_fim(lugar_caido)
		return
	if not vendo in time:
		vendo = time[0]
	if glad > 0:
		texto_caido.text = "Assistindo %s" % vendo.nome
		return
	caido_t += delta
	var ajudando := time.any(func(l): return l.estado == "chao" and l.alvo == null and l.pos.distance_to(queda_pos) < 5.0)
	salvar_t = salvar_t + delta if ajudando else 0.0
	var falta := ceili(minf(SALVAR - salvar_t if ajudando else LIMITE, LIMITE - caido_t))
	texto_caido.text = "Assistindo %s  •  vida %d\n%s %ds" % [vendo.nome, int(vendo.vida), "Te salvando..." if ajudando else "Espera o time te salvar:", maxi(falta, 0)]
	if salvar_t >= SALVAR or caido_t >= LIMITE:
		_salvar_caido()


func _partida_valendo() -> void:
	var valendo: bool = rodando and not treino and not em_espera and glad == 0 and foto == "" and eu != null
	get_tree().quit_on_go_back = not valendo
	if valendo and not perfil.get("na_partida", false):
		perfil.na_partida = true
		salvar_perfil()
		_alertar("Se sair da partida: -%d pontos e -%d XP" % [PERDE_PONTOS, PERDE_XP])


func lobby() -> void:
	if perfil.get("na_partida", false):
		# com a partida rodando pede um segundo toque; app fechado no meio já cobra direto
		if rodando and Time.get_ticks_msec() > sair_ate:
			sair_ate = Time.get_ticks_msec() + 5000
			_alertar("Sair agora tira %d pontos e %d XP. Toca de novo para sair." % [PERDE_PONTOS, PERDE_XP])
			return
		perfil.na_partida = false
		perfil.pontos = maxi(0, int(perfil.get("pontos", 0)) - PERDE_PONTOS)
		perfil.xp = maxi(ZERO, int(perfil.xp) - PERDE_XP)
		salvar_perfil()
		_alertar("Saiu da partida: -%d pontos e -%d XP" % [PERDE_PONTOS, PERDE_XP])
	_fechar_caido()
	super()


func _alertar(t: String) -> void:
	if alerta == null:
		var camada := CanvasLayer.new()
		camada.layer = 60
		add_child(camada)
		alerta = Label.new()
		alerta.position = Vector2(40, 180)
		alerta.add_theme_font_size_override("font_size", 24)
		alerta.add_theme_color_override("font_color", Color("ffd36b"))
		alerta.add_theme_color_override("font_outline_color", Color.BLACK)
		alerta.add_theme_constant_override("outline_size", 8)
		camada.add_child(alerta)
	alerta.text = t
	alerta.show()
	var minha := t
	get_tree().create_timer(4.0).timeout.connect(func():
		if alerta.text == minha:
			alerta.hide())
