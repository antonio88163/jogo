# avião, prancha, paraquedas, HUD, mira, sons, gelo, janela e volta ao lobby
extends Node

const M = preload("res://modelos.gd")
const B = preload("res://boneco.gd")

# id: [x, y (fração da tela), tamanho, opacidade]
const HUD_NOVO := {
	"mapa": [0.095, 0.20, 200, 0.95],
	"arma0": [0.69, 0.15, 138, 0.95], "arma1": [0.80, 0.15, 138, 0.95], "arma2": [0.91, 0.15, 138, 0.95],
	"joy": [0.145, 0.75, 215, 0.9], "correr": [0.145, 0.49, 76, 0.85], "fogo2": [0.05, 0.42, 94, 0.8],
	"mochila": [0.045, 0.60, 86, 0.95], "kit": [0.36, 0.86, 90, 0.95], "vida": [0.50, 0.945, 400, 0.95],
	"fogo": [0.775, 0.72, 164, 1.0], "mira": [0.93, 0.41, 96, 0.95], "pular": [0.935, 0.63, 102, 0.95],
	"recarga": [0.69, 0.88, 90, 0.95], "gelo": [0.65, 0.67, 96, 0.95],
	"agachar": [0.85, 0.89, 90, 0.95], "deitar": [0.945, 0.87, 90, 0.95],
}

# arma: [duração, grave inicial (Hz), grave final, chiado, queda, volume]
const SONS := {
	"pistola": [0.18, 520.0, 160.0, 0.45, 24.0, 0.8],
	"smg": [0.09, 900.0, 320.0, 0.55, 40.0, 0.6],
	"rifle": [0.24, 260.0, 70.0, 0.6, 18.0, 0.9],
	"escopeta": [0.5, 130.0, 35.0, 0.8, 9.0, 1.0],
	"sniper": [0.75, 1400.0, 45.0, 0.35, 6.0, 1.0],
}

var prancha: Node3D
var botao: Button
var t := 0.0
var inclina := Vector2.ZERO
var no_ar: Node3D
var hud_pronto: Node
var sons_prontos := false
var coice := 0.0
var balas_antes := 0
var arma_antes := -1
var vy_antes := 0.0
var salto := 1.0
var salto_de := Vector3.ZERO
var salto_ate := Vector3.ZERO
var morte := 0.0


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
	if not jg.perfil.has("hud_v3") or jg.perfil.hud.is_empty():
		if not jg.perfil.has("hud_antigo"):
			jg.perfil["hud_antigo"] = jg.perfil.hud.duplicate(true)
		jg.perfil["hud_v3"] = true
		jg.perfil.hud = HUD_NOVO.duplicate(true)
		jg.salvar_perfil()
		h.aplicar_layout()
	if hud_pronto == h:
		return
	hud_pronto = h
	h.rotulo_topo.position = Vector2(280, 14)
	h.rotulo_zona.position = Vector2(280, 48)
	h.feed.position = Vector2(280, 82)
	h._em(h.botoes.pausa, Vector2(1, 0), Vector2(-76, 14))
	for id in ["fogo", "fogo2", "mira", "pular", "recarga", "gelo", "kit", "mochila", "agachar", "deitar", "correr"]:
		var cor := Color(0.75, 0.88, 1.0)
		if id.begins_with("fogo"):
			cor = Color(1.0, 0.76, 0.2)
		elif id == "gelo":
			cor = Color(0.35, 0.9, 1.0)
		elif id == "kit":
			cor = Color(0.45, 1.0, 0.55)
		var bt: Control = h.botoes[id]
		bt.draw.connect(_enfeitar.bind(bt, cor))
		bt.queue_redraw()
	if h.mira.draw.is_connected(h._desenhar_mira):
		h.mira.draw.disconnect(h._desenhar_mira)
		h.mira.draw.connect(_mira.bind(h))


func _enfeitar(bt: Control, cor: Color) -> void:
	var m := bt.size / 2
	var r := bt.size.x / 2
	bt.draw_arc(m, r + 2.0, 0, TAU, 64, Color(0, 0, 0, 0.35), 7.0, true)
	bt.draw_arc(m, r + 2.0, 0, TAU, 64, cor, 3.5, true)
	bt.draw_arc(m, r - 6.0, PI * 1.15, PI * 1.85, 32, Color(1, 1, 1, 0.35), 3.0, true)


# mira fina; a luneta não tapa mais a tela de preto
func _mira(h) -> void:
	var jg = h.jogo
	var e = jg.eu
	if h.editando or not e or e.estado != "chao" or not e.vivo:
		return
	var tela: Control = h.mira
	var c := tela.size / 2
	var verde := Color(0.3, 1.0, 0.85)
	var cor := Color(1.0, 0.3, 0.2) if jg.travado else Color.WHITE
	if jg.luneta():
		var r := tela.size.y * 0.36
		tela.draw_arc(c, r, 0, TAU, 96, Color(verde, 0.8), 4.0, true)
		tela.draw_arc(c, r + 14.0, 0, TAU, 96, Color(1, 1, 1, 0.2), 2.0, true)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			tela.draw_line(c + d * 22.0, c + d * (r - 8.0), Color(verde, 0.55), 1.5, true)
		tela.draw_circle(c, 3.0, Color(1.0, 0.3, 0.2))
	elif e.atual >= 0:
		var a: float = (9.0 if jg.mirando else 16.0) + coice * 16.0
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			tela.draw_line(c + d * a, c + d * (a + 11.0), cor, 3.0, true)
		tela.draw_circle(c, 2.5, verde)
	else:
		tela.draw_circle(c, 3.0, Color(1, 1, 1, 0.8))
	if h.marca > 0.0:
		var cm := Color(1, 0.25, 0.2) if h.marca_cabeca else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			tela.draw_line(c + d * 9.0, c + d * 20.0, cm, 3.5, true)


func _som(p: Array) -> AudioStreamWAV:
	var taxa := 22050
	var n := int(taxa * float(p[0]))
	var dados := PackedByteArray()
	dados.resize(n * 2)
	var fase := 0.0
	var chiado := 0.0
	for i in n:
		var s := float(i) / taxa
		var k := float(i) / n
		fase += TAU * lerpf(p[1], p[2], sqrt(k)) / taxa
		chiado = lerpf(chiado, randf_range(-1.0, 1.0), 0.6)
		var v: float = (sin(fase) * (1.0 - float(p[3])) + chiado * float(p[3])) * exp(-s * float(p[4])) * (1.0 - k) * float(p[5])
		dados.encode_s16(i * 2, int(clampf(v * 1.6, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = taxa
	w.data = dados
	return w


# coice nos braços e clarão na ponta da arma
func _tiro(jg, eu, delta: float) -> void:
	coice = maxf(0.0, coice - delta * 7.0)
	if eu.atual >= 0:
		if eu.atual == arma_antes and eu.balas[eu.atual] < balas_antes:
			coice = 1.0
			var frente := Basis(Vector3.UP, eu.giro)
			var boca: Vector3 = eu.pos + Vector3(0, 0.4 if eu.deitado else 1.25, 0) + frente * Vector3(0.12, 0, -1.05)
			var fogo := Node3D.new()
			jg.add_child(fogo)
			fogo.position = boca
			fogo.rotation = Vector3(0, eu.giro, randf() * TAU)
			M.cubo(fogo, Vector3(0.34, 0.05, 0.05), Vector3.ZERO, Color("ffd25a"), true)
			M.cubo(fogo, Vector3(0.05, 0.34, 0.05), Vector3.ZERO, Color("ff9a2a"), true)
			M.cubo(fogo, Vector3(0.08, 0.08, 0.4), Vector3(0, 0, -0.18), Color("fff2b0"), true)
			get_tree().create_timer(0.05).timeout.connect(fogo.queue_free)
		balas_antes = eu.balas[eu.atual]
	arma_antes = eu.atual
	if coice > 0.0 and eu.estado == "chao":
		var meta: Dictionary = eu.no.get_meta("j")
		var sk: Skeleton3D = meta.sk
		B._girar(sk, meta["DEF-spine.001"], Quaternion(Vector3.RIGHT, -0.09 * coice))
		for lado in ["L", "R"]:
			B._girar(sk, meta["DEF-upper_arm." + lado], Quaternion(Vector3.RIGHT, -0.16 * coice))


# parede de gelo quadrada, em blocos com bordas claras
func _gelo(jg) -> void:
	for b in jg.barreiras:
		var no: MeshInstance3D = b.no
		if no.has_meta("quadrada"):
			continue
		no.set_meta("quadrada", true)
		var raiz := Node3D.new()
		M.cubo(raiz, Vector3(2.9, 1.8, 0.3), Vector3(0, 0.9, 0), Color("5fb4ea"))
		for x in 4:
			for y in 3:
				var p := Vector3(-1.05 + x * 0.7, 0.32 + y * 0.58, 0)
				M.cubo(raiz, Vector3(0.6, 0.48, 0.4), p, Color("8fd4fa") if (x + y) % 2 == 0 else Color("74c2f2"))
				M.cubo(raiz, Vector3(0.22, 0.05, 0.43), p + Vector3(-0.12, 0.13, 0), Color("eafaff"), true)
		for x in [-1.45, 1.45]:
			M.cubo(raiz, Vector3(0.14, 1.9, 0.46), Vector3(x, 0.95, 0), Color("d8f4ff"))
		for y in [0.06, 1.84]:
			M.cubo(raiz, Vector3(3.04, 0.14, 0.46), Vector3(0, y, 0), Color("d8f4ff"))
		var pronta: MeshInstance3D = M.fundir(raiz, "gelo_quadrado")
		no.mesh = pronta.mesh
		pronta.free()


func _bate(jg, p: Vector3, base: float, alto: float) -> bool:
	var corpo := AABB(p + Vector3(-0.25, base, -0.25), Vector3(0.5, alto, 0.5))
	for c in jg.ilha.caixas:
		if c.intersects(corpo):
			return true
	return false


# apertou pular de frente para uma janela: passa por ela
func _janela(jg, eu) -> void:
	var frente: Vector3 = Basis(Vector3.UP, eu.giro) * Vector3(0, 0, -1)
	var pe: Vector3 = eu.pos
	pe.y = maxf(jg.ilha.altura(pe.x, pe.z), -0.5)
	var parede := false
	for i in range(1, 25):
		var p: Vector3 = pe + frente * (i * 0.1)
		if _bate(jg, p, 1.2, 0.9):
			return    # parede cheia, não é janela
		if _bate(jg, p, 0.35, 0.7):
			parede = true
		elif parede and not jg.ilha.bloqueado(p, 0.32):
			salto = 0.0
			salto_de = pe
			salto_ate = p + frente * 0.15
			return


func _pular(jg, eu, delta: float) -> void:
	if salto >= 1.0:
		if eu.vy > 5.0 and vy_antes <= 5.0:
			_janela(jg, eu)
		vy_antes = eu.vy
		return
	salto = minf(1.0, salto + delta / 0.55)
	eu.pos = salto_de.lerp(salto_ate, salto)
	eu.pos.y += sin(salto * PI) * 1.0
	eu.vy = 0.0
	eu.no.position = eu.pos
	var meta: Dictionary = eu.no.get_meta("j")
	var sk: Skeleton3D = meta.sk
	var dobra := sin(salto * PI)
	sk.reset_bone_poses()
	B._girar(sk, meta["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.55 * dobra))
	for lado in ["L", "R"]:
		var s := 1.0 if lado == "L" else -1.0
		B._apontar(sk, meta["DEF-thigh." + lado], Vector3(0.2 * s, -1.0 + dobra, 0.8 * dobra))
		B._apontar(sk, meta["DEF-shin." + lado], Vector3(0.1 * s, -1.0, -0.7 * dobra))
		B._apontar(sk, meta["DEF-upper_arm." + lado], Vector3(0.7 * s, -0.5, 0.5 * dobra))


# de lado na prancha, com o corpo balançando para equilibrar
func _surfar(no: Node3D) -> void:
	var meta: Dictionary = no.get_meta("j")
	var sk: Skeleton3D = meta.sk
	var r: Node3D = meta.r
	var onda := sin(t * 4.2)
	r.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.2 + onda * 0.06, 0))
	sk.reset_bone_poses()
	B._girar(sk, meta["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.34 + onda * 0.1))
	B._girar(sk, meta["DEF-spine.001"], Quaternion(Vector3.FORWARD, sin(t * 2.3) * 0.16))
	for par in [["L", 1.0], ["R", -1.0]]:
		var lado: float = par[1]
		var mexe: float = sin(t * 5.0 + lado * 1.6) * 0.3
		var perna: float = sin(t * 4.2 + lado) * 0.1
		B._apontar(sk, meta["DEF-thigh." + par[0]], Vector3(0.38 * lado, -0.75, 0.52 + perna))
		B._apontar(sk, meta["DEF-shin." + par[0]], Vector3(0.08 * lado, -0.8, -0.58 - perna))
		B._apontar(sk, meta["DEF-upper_arm." + par[0]], Vector3(0.9 * lado, -0.2 + mexe, 0.15 - mexe * 0.5))
		B._apontar(sk, meta["DEF-forearm." + par[0]], Vector3(0.75 * lado, 0.1 + mexe * 1.4, 0.55))
	# olha para onde a prancha vai
	B._girar(sk, meta["DEF-neck"], Quaternion(Vector3.UP, -0.5))
	B._girar(sk, meta["DEF-head"], Quaternion(Vector3.UP, -0.45))


func _process(delta: float) -> void:
	t += delta
	var jg = get_tree().current_scene
	if jg == null or not ("aviao" in jg):
		return
	_hud(jg)
	if not sons_prontos and jg.sons.has("t_pistola"):
		sons_prontos = true
		for arma in SONS:
			jg.sons["t_" + arma] = _som(SONS[arma])
	_gelo(jg)
	if is_instance_valid(jg.aviao):
		jg.aviao.rotation.z = sin(t * 1.7) * 0.14
	var eu = jg.eu
	var caindo: bool = jg.rodando and eu != null and eu.estado == "queda"
	var planando: bool = jg.rodando and eu != null and eu.estado == "paraquedas"

	# morreu: mostra o resultado e volta sozinho para o lobby
	if eu != null and not eu.vivo and not jg.rodando:
		morte += delta
		if morte > 3.5:
			morte = 0.0
			jg.lobby()
			return
	else:
		morte = 0.0
	if jg.rodando and eu != null and eu.vivo:
		if eu.estado == "chao":
			_pular(jg, eu, delta)
		if salto >= 1.0:
			_tiro(jg, eu, delta)
	else:
		salto = 1.0
		coice = 0.0

	if caindo and not is_instance_valid(prancha):
		prancha = Node3D.new()
		M.cubo(prancha, Vector3(0.6, 0.08, 1.7), Vector3(0, -0.08, 0), Color("20252e"))
		M.cubo(prancha, Vector3(0.16, 0.1, 1.72), Vector3(0, -0.08, 0), Color("e8902a"), true)
		# riscos de vento atrás da prancha
		for x in [-0.35, 0.0, 0.35]:
			M.cubo(prancha, Vector3(0.025, 0.025, 0.9), Vector3(x, 0.05, 1.5), Color("dff4ff"), true)
		eu.no.add_child(prancha)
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
			base = Basis(Vector3.UP.cross(rumo).normalized(), minf(rumo.length(), 1.0) * 0.45) * base
		# balanço do vento
		base = base * Basis(Vector3.FORWARD, sin(t * 2.6) * 0.09) * Basis(Vector3.RIGHT, sin(t * 1.9) * 0.07)
		eu.no.basis = base
		no_ar = eu.no
		if caindo:
			prancha.rotation = Vector3(sin(t * 5.3) * 0.05, -PI / 2, sin(t * 3.7) * 0.12)
			_surfar(eu.no)
	elif is_instance_valid(no_ar):
		# pousou: volta a ficar reto
		no_ar.rotation = Vector3(0, no_ar.rotation.y, 0)
		if eu != null and no_ar == eu.no:
			no_ar.rotation.y = eu.giro
		no_ar = null
		inclina = Vector2.ZERO

	botao.visible = caindo and eu.pos.y - maxf(jg.ilha.altura(eu.pos.x, eu.pos.z), 0.0) < 85.0
