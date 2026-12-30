# ajustes por cima do main.gd: mira, corrida, recarga, avião, queda, gelo e placar
extends "res://main.gd"

const ESPERA_AVIAO := 15.0
const VOO := 26.0    # duração do voo usada no main.gd

var grude_t := 0.0
var puxada_antes := 0.0
var frente_t := 0.0
var placar: Label
var faixa: Label
var abates_vistos := 0


func _ready() -> void:
	super._ready()
	var c := CanvasLayer.new()
	c.layer = 15
	add_child(c)
	placar = _letreiro(c, 8.0, 34, Color.WHITE)
	faixa = _letreiro(c, 140.0, 46, Color("ffd23f"))
	faixa.modulate.a = 0.0


func _letreiro(pai: Node, y: float, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 9)
	pai.add_child(l)
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.offset_bottom = y + tam * 1.5
	return l


func travar() -> void:
	grude_t = 0.0
	puxada_antes = 0.0
	super.travar()


# gruda só um instante; puxando o dedo para cima (capa) continua grudado
func _alvo_da_mira(de: Vector3, dir: Vector3) -> Lutador:
	if grude_t > 0.22:
		return null
	var quem: Lutador = super._alvo_da_mira(de, dir)
	if quem and dir.angle_to(quem.pos + Vector3(0, _altura_corpo(quem) * 0.66, 0) - de) > 0.1:
		return null
	return quem


func _puxar_mira(de: Vector3, o: Lutador, delta: float) -> Vector3:
	var k: float = hud.puxada / 55.0
	var alto: float = lerpf(0.66, 0.93, minf(k, 1.0)) + maxf(0.0, k - 3.0) * 0.12
	var ponto: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * alto, 0)
	var v: Vector3 = ponto - camera.global_position
	var f: float = 1.0 - exp(-delta * 10.0)
	cam_giro = lerp_angle(cam_giro, atan2(-v.x, -v.z), f)
	cam_alto = lerpf(cam_alto, atan2(v.y, Vector2(v.x, v.z).length()), f)
	eu.giro = cam_giro
	return (ponto - de).normalized()


func _jogador(delta: float) -> void:
	if eu.estado == "aviao":
		var resta: float = ESPERA_AVIAO - aviao_t * VOO
		hud.saltar_b.text = "SALTAR  %d" % maxi(0, ceili(resta))
		if resta <= 0.0:
			saltar(eu)
		return
	if hud.atirando:
		grude_t += delta
		if hud.puxada > puxada_antes + 2.0:
			grude_t = minf(grude_t, 0.08)
		puxada_antes = hud.puxada
	else:
		grude_t = 0.0
		puxada_antes = 0.0
	# direcional todo para a frente por meio segundo: passa a correr sozinho
	if hud.dedo_joy >= 0 and hud.direcao.y < -0.92:
		frente_t += delta
		if frente_t > 0.5:
			correndo_travado = true
	else:
		frente_t = 0.0
	super._jogador(delta)
	if eu.vivo and eu.estado == "chao" and eu.atual >= 0 and eu.balas[eu.atual] <= 0:
		recarregar(eu)


# cai 30% mais devagar, na prancha e no paraquedas
func _cair(l: Lutador, para: Vector3, delta: float) -> void:
	super._cair(l, para, delta)
	if l.estado != "chao":
		l.pos.y -= l.vy * delta * 0.3


func _ferir_barreira(p: Vector3, dano: float) -> void:
	var alvo := {}
	for b in barreiras:
		if b.caixa.grow(0.1).has_point(p):
			alvo = b
			break
	super._ferir_barreira(p, dano)
	if alvo.is_empty():
		return
	var quebrou: bool = not (alvo in barreiras)
	var meio: Vector3 = alvo.caixa.get_center()
	for i in (18 if quebrou else 3):
		var caco := Node3D.new()
		add_child(caco)
		var lado: float = randf_range(0.14, 0.34) if quebrou else 0.09
		M.cubo(caco, Vector3(lado, lado, lado * 0.5), Vector3.ZERO, Color("a8e4ff"), true)
		caco.position = meio + Vector3(randf_range(-1.2, 1.2), randf_range(-0.7, 0.7), 0) if quebrou else p
		var fim: Vector3 = caco.position + Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0))
		fim.y = ilha.altura(fim.x, fim.z) + 0.05
		var tw := create_tween()
		tw.tween_property(caco, "position", fim, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(caco.queue_free)
	if quebrou:
		tocar_som("golpe")


func _botoes_maiores() -> void:
	# só aumenta o layout padrão; quem ajustou os botões fica como está
	var h: Dictionary = perfil.hud
	if not h.has("fogo") or int(h["fogo"][2]) != 164:
		return
	for id in ["fogo", "fogo2", "mira", "pular", "recarga", "gelo", "kit", "mochila", "agachar", "deitar"]:
		if h.has(id):
			h[id][2] = h[id][2] * 1.14
	salvar_perfil()
	hud.aplicar_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if hud == null or placar == null:
		return
	_botoes_maiores()
	var jogando: bool = rodando and eu != null and hud.raiz.visible and not hud.editando
	placar.visible = jogando
	faixa.visible = jogando
	if not jogando:
		abates_vistos = abates_partida
		return
	hud.rotulo_topo.visible = false
	placar.text = "VIVOS  %d     |     ABATES  %d" % [vivos(), abates_partida]
	if abates_partida > abates_vistos:
		faixa.text = "ELIMINOU!  %d" % abates_partida
		faixa.modulate.a = 1.0
		tocar_som("vitoria", -6.0)
	abates_vistos = abates_partida
	faixa.modulate.a = maxf(0.0, faixa.modulate.a - delta * 0.6)
