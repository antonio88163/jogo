# mira sem alvo invisível, corpo que acompanha o passo, soco, avião, gelo curvo e botão do paraquedas
extends "res://ff7.gd"

const AJUDA := {"pistola": 22.0, "smg": 35.0, "rifle": 65.0, "escopeta": 30.0, "sniper": 30.0}
var _botao_pq: Button


# boneco escondido não leva tiro nem puxa a mira
func _acerta(de: Vector3, dir: Vector3, l: Lutador) -> float:
	if l != eu and not l.no.visible:
		return -1.0
	return super._acerta(de, dir, l)


func _alvo_da_mira(de: Vector3, dir: Vector3) -> Lutador:
	var o := super._alvo_da_mira(de, dir)
	return o if o != null and o.no.visible else null


func _alcance_da_ajuda() -> float:
	if eu == null or eu.atual < 0:
		return 0.0
	var arma: String = eu.armas[eu.atual]
	return 70.0 if arma == "sniper" and mirando else float(AJUDA[arma])


# gruda no peito na hora; arrastando o tiro para cima sobe para a cabeça
func _puxar_mira(de: Vector3, o: Lutador, delta: float) -> Vector3:
	var k: float = clampf(hud.puxada / 45.0, 0.0, 1.0)
	var ponto: Vector3 = o.pos + Vector3(0, _altura_corpo(o) * lerpf(0.68, 0.93, k), 0)
	var v: Vector3 = ponto - camera.global_position
	var f: float = 1.0 - exp(-delta * 18.0)
	cam_giro = lerp_angle(cam_giro, atan2(-v.x, -v.z), f)
	cam_alto = lerpf(cam_alto, atan2(v.y, Vector2(v.x, v.z).length()), f)
	eu.giro = cam_giro
	return (ponto - de).normalized()


func _ombro(j: Dictionary, lado: String) -> Vector3:
	var sk: Skeleton3D = j.sk
	return sk.get_bone_global_pose(j["DEF-upper_arm." + lado]).origin


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	var antes: Vector3 = l.no.get_meta("p_antes", l.pos)
	l.no.set_meta("p_antes", l.pos)
	if delta <= 0.0 or not l.vivo or not l.no.visible or l.estado != "chao" or l.deitado:
		return
	var j: Dictionary = l.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	var local: Vector3 = Basis(Vector3.UP, l.giro).inverse() * ((l.pos - antes) / delta)
	local.y = 0.0
	var vel := minf(local.length(), 8.0)
	var macio: float = 1.0 - exp(-delta * 8.0)
	var frente: float = lerpf(l.no.get_meta("frente", 0.0), clampf(-local.z * 0.04, -0.1, 0.24), macio)
	var lado: float = lerpf(l.no.get_meta("lado", 0.0), clampf(-local.x * 0.03, -0.12, 0.12), macio)
	var fase_p: float = fmod(float(l.no.get_meta("fase", 0.0)) + vel * delta * 2.0, TAU)
	l.no.set_meta("frente", frente)
	l.no.set_meta("lado", lado)
	l.no.set_meta("fase", fase_p)
	var peso := clampf(vel / 4.0, 0.0, 1.0)
	var ombro := _ombro(j, "R")
	# tronco inclina na corrida e nas curvas, gira com a passada e respira parado
	var respira: float = sin(tempo * 1.9) * 0.025 * (1.0 - peso)
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, frente + respira))
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.BACK, lado))
	B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, sin(fase_p) * 0.11 * peso))
	B._girar(sk, j["DEF-neck"], Quaternion(Vector3.RIGHT, -frente * 0.7))
	var r: Node3D = j.r
	r.position.y += absf(sin(fase_p)) * 0.045 * peso
	if l.atual >= 0 and l.recarga <= 0.0:
		# a arma e as mãos acompanham o ombro
		var mao: Node3D = j.suporte
		mao.position += _ombro(j, "R") - ombro
		var aponta: Basis = mao.transform.basis.orthonormalized()
		var apoio := Vector3(0.04, -0.07, 0.11) if ARMAS[l.armas[l.atual]].tipo == "longa" else Vector3(0.045, -0.11, -0.13)
		B._braco(j, "R", mao.position + aponta * Vector3(-0.035, -0.07, -0.15), Vector3(-0.7, -1.0, -0.2))
		B._braco(j, "L", mao.position + aponta * apoio, Vector3(0.7, -1.0, 0.0))
		return
	# soco: guarda alta, gira o tronco e estica o braço
	var guarda: float = maxf(0.0, float(l.no.get_meta("guarda", 0.0)) - delta)
	if l.soco > 0.0:
		guarda = 0.8
	l.no.set_meta("guarda", guarda)
	if guarda <= 0.0 or vel > 5.0:
		return
	var golpe: float = sin(clampf(l.soco / 0.35, 0.0, 1.0) * PI)
	var s: float = -1.0 if l.soco_lado > 0 else 1.0
	B._girar(sk, j["DEF-spine.002"], Quaternion(Vector3.UP, -s * 0.5 * golpe))
	B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.18 * golpe))
	for par in [["L", 1.0], ["R", -1.0]]:
		var x: float = par[1]
		var estica: float = golpe if x == s else 0.0
		var alvo: Vector3 = _ombro(j, par[0]) + Vector3(-x * (0.07 + 0.1 * estica), 0.02 + 0.04 * estica, 0.2 + 0.34 * estica)
		B._braco(j, par[0], alvo, Vector3(x, -1.0, -0.2))
	if vel < 0.3 and not l.agacha:
		_perna(j, "L", Vector3(0.16, -1.0, 0.35), Vector3(0.08, -1.0, 0.0), 1.0)
		_perna(j, "R", Vector3(-0.18, -1.0, -0.2), Vector3(-0.1, -1.0, -0.35), 1.0)


func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(aviao) and not aviao.has_meta("novo"):
		_aviao_novo()
	for b in barreiras:
		if not b.no.has_meta("quadrada"):
			_gelo_curvo(b.no)
	var extra: Node = get_node_or_null("/root/Melhorias")
	if _botao_pq == null and extra and extra.botao:
		_botao_redondo(extra.botao)


func _botao_redondo(b: Button) -> void:
	_botao_pq = b
	b.text = ""
	for n in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(n, StyleBoxEmpty.new())
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -290
	b.offset_right = -110
	b.offset_top = -270
	b.offset_bottom = -90
	b.draw.connect(_desenhar_pq)


func _desenhar_pq() -> void:
	var c := _botao_pq.size / 2
	var r := _botao_pq.size.x / 2
	_botao_pq.draw_circle(c, r - 3.0, Color(0.05, 0.1, 0.18, 0.82))
	_botao_pq.draw_arc(c, r - 3.0, 0, TAU, 72, Color("ff9a2a"), 6.0, true)
	_botao_pq.draw_arc(c, r - 12.0, 0, TAU, 72, Color(1, 1, 1, 0.35), 2.0, true)
	var topo := c + Vector2(0, -0.08) * r
	var lona := PackedVector2Array()
	for i in 13:
		lona.append(topo + Vector2.from_angle(PI + i * PI / 12.0) * r * 0.52)
	_botao_pq.draw_colored_polygon(lona, Color("ff9a2a"))
	var pessoa := c + Vector2(0, 0.3) * r
	for x in [-0.52, -0.18, 0.18, 0.52]:
		_botao_pq.draw_line(topo + Vector2(x, 0) * r, pessoa, Color.WHITE, 2.0, true)
	_botao_pq.draw_circle(pessoa, r * 0.09, Color.WHITE)
	_botao_pq.draw_string(ThemeDB.fallback_font, c + Vector2(-0.8, 0.66) * r, "ABRIR", HORIZONTAL_ALIGNMENT_CENTER, r * 1.6, int(r * 0.2), Color.WHITE)


# cargueiro militar: nariz em -Z, asa alta, quatro motores e rampa
func _aviao_novo() -> void:
	aviao.set_meta("novo", true)
	for c in aviao.get_children():
		c.visible = false
	var g := Node3D.new()
	var casco := Color("7d8792")
	var claro := Color("98a2ad")
	var escuro := Color("2b323b")
	M.tubo(g, 1.25, 1.25, 8.0, Vector3.ZERO, casco).rotation.x = -PI / 2
	M.tubo(g, 0.7, 1.25, 1.6, Vector3(0, 0, -4.8), casco).rotation.x = -PI / 2
	M.bola(g, 0.7, Vector3(0, 0, -5.6), escuro)
	var cauda := M.tubo(g, 0.35, 1.25, 4.2, Vector3(0, 0.38, 6.0), casco)
	cauda.rotation.x = PI / 2 - 0.18
	for x in [-0.5, 0.0, 0.5]:
		M.cubo(g, Vector3(0.42, 0.34, 0.5), Vector3(x, 0.78, -4.75 + absf(x) * 0.3), Color("16324a"))
	for s in [-1.0, 1.0]:
		var asa := M.cubo(g, Vector3(8.2, 0.22, 2.1), Vector3(4.6 * s, 1.2, -0.3), claro)
		asa.rotation.y = -0.06 * s
		M.cubo(g, Vector3(3.4, 0.16, 1.3), Vector3(2.0 * s, 1.0, 7.3), claro)
		M.cubo(g, Vector3(0.5, 0.7, 3.4), Vector3(1.2 * s, -0.75, 0.2), escuro)
		for i in 7:
			M.bola(g, 0.17, Vector3(1.2 * s, 0.35, -3.0 + i * 0.9), Color("16324a")).scale.x = 0.4
	M.cubo(g, Vector3(0.22, 3.1, 1.8), Vector3(0, 2.4, 7.2), casco).rotation.x = 0.35
	M.cubo(g, Vector3(0.26, 0.5, 1.3), Vector3(0, 3.7, 7.75), Color("c4463a"))
	M.cubo(g, Vector3(1.5, 0.12, 2.2), Vector3(0, -1.25, 4.9), escuro).rotation.x = 0.3
	var helices := []
	for x in [-5.6, -3.0, 3.0, 5.6]:
		M.tubo(g, 0.42, 0.34, 2.2, Vector3(x, 0.95, -1.0), casco).rotation.x = -PI / 2
		M.bola(g, 0.22, Vector3(x, 0.95, -2.2), escuro)
		var h := Node3D.new()
		aviao.add_child(h)
		h.position = Vector3(x, 0.95, -2.25)
		for k in 3:
			M.cubo(h, Vector3(0.14, 2.3, 0.05), Vector3.ZERO, escuro).rotation.z = k * PI / 3
		helices.append(h)
	aviao.add_child(M.fundir(g))
	aviao.set_meta("helices", helices)


# parede de gelo curva, com topo irregular e cristais
func _gelo_curvo(no: MeshInstance3D) -> void:
	no.set_meta("quadrada", true)
	var g := Node3D.new()
	var alturas := [1.25, 1.5, 1.62, 1.82, 1.7, 1.86, 1.6, 1.46, 1.2]
	for i in 9:
		var x: float = (i - 4) * 0.32
		var z: float = x * x * 0.16 - 0.12
		var h: float = alturas[i]
		var giro: float = -atan(0.32 * x)
		var cor := Color("9fdcf7") if i % 2 == 0 else Color("c3ebfc")
		M.cubo(g, Vector3(0.36, h - 0.2, 0.3), Vector3(x, (h - 0.2) / 2.0, z), cor).rotation.y = giro
		M.tubo(g, 0.03, 0.22, 0.36, Vector3(x, h - 0.06, z), Color("e8f9ff")).rotation.z = 0.12 if i % 2 == 0 else -0.14
		var risco := M.cubo(g, Vector3(0.035, h * 0.5, 0.33), Vector3(x + 0.06, h * 0.42, z), Color("f4fcff"), true)
		risco.rotation = Vector3(0, giro, 0.3 if i % 3 == 0 else -0.22)
		M.bola(g, 0.22, Vector3(x, 0.08, z), Color("e8f9ff")).scale = Vector3(1.1, 0.7, 1.3)
	var pronta := M.fundir(g, "gelo_curvo")
	no.mesh = pronta.mesh
	pronta.free()
