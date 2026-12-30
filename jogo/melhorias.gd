# avião balançando, prancha, paraquedas e HUD novo
extends Node

const M = preload("res://modelos.gd")
const B = preload("res://boneco.gd")

# id: [x, y (fração da tela), tamanho, opacidade]
const HUD_NOVO := {
	"mapa": [0.095, 0.19, 180, 0.95],
	"arma0": [0.70, 0.15, 125, 0.9], "arma1": [0.80, 0.15, 125, 0.9], "arma2": [0.90, 0.15, 125, 0.9],
	"joy": [0.14, 0.76, 190, 0.9], "correr": [0.14, 0.52, 66, 0.85], "fogo2": [0.05, 0.43, 80, 0.75],
	"mochila": [0.045, 0.61, 76, 0.9], "kit": [0.36, 0.87, 78, 0.9], "vida": [0.50, 0.945, 360, 0.95],
	"fogo": [0.78, 0.74, 140, 1.0], "mira": [0.93, 0.43, 82, 0.9], "pular": [0.93, 0.64, 86, 0.9],
	"recarga": [0.70, 0.88, 76, 0.9], "gelo": [0.66, 0.69, 78, 0.9],
	"agachar": [0.865, 0.89, 80, 0.9], "deitar": [0.945, 0.88, 80, 0.9],
}

var prancha: Node3D
var botao: Button
var t := 0.0
var inclina := Vector2.ZERO
var no_ar: Node3D
var hud_pronto: Node


func _ready() -> void:
	process_priority = 100    # roda depois do jogo, para a pose valer
	var c = CanvasLayer.new()
	c.layer = 20
	add_child(c)
	botao = Button.new()
	botao.text = "ABRIR PARAQUEDAS"
	botao.focus_mode = Control.FOCUS_NONE
	botao.add_theme_font_size_override("font_size", 30)
	var s = StyleBoxFlat.new()
	s.bg_color = Color(0.93, 0.56, 0.12, 0.92)
	s.set_corner_radius_all(24)
	for n in ["normal", "hover", "pressed"]:
		botao.add_theme_stylebox_override(n, s)
	c.add_child(botao)
	botao.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	botao.offset_left = -200
	botao.offset_right = 200
	botao.offset_top = -230
	botao.offset_bottom = -130
	botao.visible = false
	botao.pressed.connect(_abrir)


# funciona mesmo com outro dedo no controle de andar
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and botao.visible and botao.get_global_rect().has_point(e.position):
		_abrir()


func _abrir() -> void:
	var jg = get_tree().current_scene
	if jg == null or jg.eu == null or jg.eu.estado != "queda":
		return
	var eu = jg.eu
	eu.estado = "paraquedas"
	eu.paraq = M.paraquedas()
	eu.no.add_child(eu.paraq)
	eu.paraq.scale = Vector3(0.1, 0.4, 0.1)
	jg.create_tween().tween_property(eu.paraq, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	botao.visible = false


func _hud(jg) -> void:
	var h = jg.hud
	if h == null or not h.botoes.has("pausa"):
		return
	# aplica o HUD novo uma vez (o antigo fica guardado) e quando apertar PADRÃO
	if not jg.perfil.has("hud_v2") or jg.perfil.hud.is_empty():
		if not jg.perfil.has("hud_v2"):
			jg.perfil["hud_antigo"] = jg.perfil.hud.duplicate(true)
		jg.perfil["hud_v2"] = true
		jg.perfil.hud = HUD_NOVO.duplicate(true)
		jg.salvar_perfil()
		h.aplicar_layout()
	if hud_pronto == h:
		return
	hud_pronto = h
	h.rotulo_topo.position = Vector2(250, 14)
	h.rotulo_zona.position = Vector2(250, 48)
	h.feed.position = Vector2(250, 82)
	h._em(h.botoes.pausa, Vector2(1, 0), Vector2(-76, 14))
	var fogo: Control = h.botoes.fogo
	fogo.draw.connect(func():
		fogo.draw_arc(fogo.size / 2, fogo.size.x / 2 + 3.0, 0, TAU, 64, Color(1.0, 0.8, 0.25, 0.9), 4.0, true))
	fogo.queue_redraw()


# corpo de lado, agachado, braços abertos para equilibrar
func _surfar(no: Node3D) -> void:
	var meta: Dictionary = no.get_meta("j")
	var sk: Skeleton3D = meta.sk
	var r: Node3D = meta.r
	r.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.2, 0))
	sk.reset_bone_poses()
	B._girar(sk, meta["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.3))
	for par in [["L", 1.0], ["R", -1.0]]:
		var lado: float = par[1]
		var mexe: float = sin(t * 3.0 + lado) * 0.08
		B._apontar(sk, meta["DEF-thigh." + par[0]], Vector3(0.38 * lado, -0.75, 0.52))
		B._apontar(sk, meta["DEF-shin." + par[0]], Vector3(0.08 * lado, -0.8, -0.58))
		B._apontar(sk, meta["DEF-upper_arm." + par[0]], Vector3(0.9 * lado, -0.3 + mexe, 0.15))
		B._apontar(sk, meta["DEF-forearm." + par[0]], Vector3(0.75 * lado, 0.0 + mexe, 0.55))
	# olha para onde a prancha vai
	B._girar(sk, meta["DEF-neck"], Quaternion(Vector3.UP, -0.5))
	B._girar(sk, meta["DEF-head"], Quaternion(Vector3.UP, -0.45))


func _process(delta: float) -> void:
	t += delta
	var jg = get_tree().current_scene
	if jg == null or not ("aviao" in jg):
		return
	_hud(jg)
	if is_instance_valid(jg.aviao):
		jg.aviao.rotation.z = sin(t * 1.7) * 0.14
	var eu = jg.eu
	var caindo: bool = jg.rodando and eu != null and eu.estado == "queda"
	var planando: bool = jg.rodando and eu != null and eu.estado == "paraquedas"

	if caindo and not is_instance_valid(prancha):
		prancha = Node3D.new()
		M.cubo(prancha, Vector3(0.6, 0.08, 1.7), Vector3(0, -0.08, 0), Color("20252e"))
		M.cubo(prancha, Vector3(0.16, 0.1, 1.72), Vector3(0, -0.08, 0), Color("e8902a"), true)
		eu.no.add_child(prancha)
		prancha.rotation.y = -PI / 2    # o corpo vira de lado, a prancha continua reta
	elif not caindo and is_instance_valid(prancha):
		prancha.queue_free()
		prancha = null

	if caindo or planando:
		# inclina o corpo (e o paraquedas junto) para onde o direcional aponta
		var dir: Vector2 = jg.hud.direcao
		inclina = inclina.lerp(dir, minf(1.0, delta * 5.0))
		var yaw: float = eu.giro + (PI / 2 if caindo else 0.0)
		var base := Basis(Vector3.UP, yaw)
		var rumo: Vector3 = Basis(Vector3.UP, float(jg.cam_giro)) * Vector3(inclina.x, 0, inclina.y)
		if rumo.length() > 0.02:
			base = Basis(Vector3.UP.cross(rumo).normalized(), minf(rumo.length(), 1.0) * 0.38) * base
		eu.no.basis = base
		no_ar = eu.no
		if caindo:
			_surfar(eu.no)
	elif is_instance_valid(no_ar):
		# pousou: volta a ficar reto
		no_ar.rotation = Vector3(0, no_ar.rotation.y, 0)
		if eu != null and no_ar == eu.no:
			no_ar.rotation.y = eu.giro
		no_ar = null
		inclina = Vector2.ZERO

	botao.visible = caindo and eu.pos.y - maxf(jg.ilha.altura(eu.pos.x, eu.pos.z), 0.0) < 85.0
