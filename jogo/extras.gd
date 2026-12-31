# ajustes por cima do main.gd: mira, corrida, recarga, avião, queda, gelo, placar e HUD
extends "res://main.gd"

const Visual = preload("res://visual.gd")
const ESPERA_AVIAO := 16.0
const VOO := 26.0    # duração do voo usada no main.gd
# id: [x, y (fração da tela), tamanho, opacidade]
const LAYOUT := {
	"mapa": [0.075, 0.14, 180, 0.95], "vida": [0.50, 0.945, 430, 1.0],
	"arma0": [0.41, 0.845, 140, 0.95], "arma1": [0.50, 0.845, 140, 0.95], "arma2": [0.59, 0.845, 140, 0.95],
	"joy": [0.125, 0.72, 215, 0.9], "correr": [0.145, 0.49, 74, 0.85], "fogo2": [0.055, 0.52, 92, 0.8],
	"mochila": [0.235, 0.90, 84, 0.95], "kit": [0.31, 0.90, 84, 0.95], "gelo": [0.665, 0.86, 88, 0.95],
	"fogo": [0.815, 0.66, 170, 1.0], "mira": [0.925, 0.42, 96, 0.95], "pular": [0.935, 0.62, 102, 0.95],
	"recarga": [0.735, 0.87, 88, 0.95], "agachar": [0.865, 0.87, 90, 0.95], "deitar": [0.94, 0.86, 90, 0.95],
}

var frente_t := 0.0
var placar: Label
var faixa: Label
var abates_vistos := 0
var visual: Node
var quadros := 0


func _ready() -> void:
	super._ready()
	ambiente.adjustment_saturation = 1.28
	ambiente.adjustment_contrast = 1.1
	var c := CanvasLayer.new()
	c.layer = 15
	add_child(c)
	placar = _letreiro(c, 8.0, 28, Color.WHITE)
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.04, 0.06, 0.1, 0.75)
	fundo.set_corner_radius_all(14)
	fundo.border_color = Color(1.0, 0.62, 0.18)
	fundo.border_width_bottom = 3
	fundo.content_margin_left = 24
	fundo.content_margin_right = 24
	fundo.content_margin_top = 4
	fundo.content_margin_bottom = 4
	placar.add_theme_stylebox_override("normal", fundo)
	placar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	placar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	placar.offset_top = 8.0
	faixa = _letreiro(c, 130.0, 44, Color("ffd23f"))
	faixa.modulate.a = 0.0


func _letreiro(pai: Node, y: float, tam: int, cor: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 7)
	pai.add_child(l)
	l.set_anchors_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = y
	l.offset_bottom = y + tam * 1.5
	return l


# puxando o dedo: sobe do peito para a cabeça e para ali (não passa por cima)
func _puxar_mira(de: Vector3, o: Lutador, delta: float) -> Vector3:
	var k: float = clampf(hud.puxada / 45.0, 0.0, 1.0)
	var ponto: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * lerpf(0.66, 0.92, k), 0)
	var v: Vector3 = ponto - camera.global_position
	var f: float = 1.0 - exp(-delta * 20.0)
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


# aplica o layout organizado (e de novo quando apertar PADRÃO)
func _arrumar_hud() -> void:
	var h: Dictionary = perfil.hud
	var padrao_antigo: bool = h.has("fogo") and int(h["fogo"][2]) == 164
	if perfil.has("hud_v4") and not h.is_empty() and not padrao_antigo:
		return
	perfil["hud_v4"] = true
	perfil.hud = LAYOUT.duplicate(true)
	salvar_perfil()
	hud.aplicar_layout()


func _process(delta: float) -> void:
	super._process(delta)
	if hud == null or placar == null:
		return
	quadros += 1
	# espera o melhorias.gd montar a parte dele antes de trocar o visual
	if quadros < 3:
		return
	_arrumar_hud()
	if visual == null:
		visual = Visual.new()
		add_child(visual)
		visual.instalar(self)
		hud.rotulo_zona.position = Vector2(24, 208)
		hud.feed.position = Vector2(24, 238)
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
