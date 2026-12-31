# mochila nova, detalhes nos bonecos, animações e botão de gelo
extends "res://ff3.gd"

var _dobra := 0.0


func _novo_lutador(i: int, nomes: Array) -> Lutador:
	var l := super._novo_lutador(i, nomes)
	_mochila_nova(B.parte(l.no, "mochila"))
	_detalhes(l.no)
	if i == 0:
		var bt: Control = hud.botoes.get("gelo")
		if bt and not bt.draw.is_connected(_icone_gelo):
			bt.draw.connect(_icone_gelo)
	return l


func _mochila_nova(no: Node3D) -> void:
	for c in no.get_children():
		c.queue_free()
	var g := Node3D.new()
	var lona := Color("2f3a2a")
	var escuro := Color("1b2019")
	var friso := Color("e0892a")
	# corpo com topo e fundo arredondados
	M.cubo(g, Vector3(0.25, 0.27, 0.13), Vector3(0, 0, -0.02), lona)
	for y in [0.135, -0.135]:
		M.tubo(g, 0.065, 0.065, 0.25, Vector3(0, y, -0.02), lona).rotation.z = PI / 2
	# bolso da frente com zíper e fivelas
	M.cubo(g, Vector3(0.19, 0.14, 0.05), Vector3(0, -0.06, -0.105), escuro)
	M.cubo(g, Vector3(0.17, 0.012, 0.055), Vector3(0, -0.01, -0.108), friso)
	for s in [-1.0, 1.0]:
		M.cubo(g, Vector3(0.028, 0.2, 0.012), Vector3(0.065 * s, 0.07, -0.09), escuro)
		M.cubo(g, Vector3(0.04, 0.03, 0.02), Vector3(0.065 * s, 0.035, -0.095), Color("9aa0a8"))
		# bolsos do lado e alças
		M.tubo(g, 0.042, 0.042, 0.16, Vector3(0.155 * s, -0.06, -0.02), escuro)
		M.cubo(g, Vector3(0.04, 0.3, 0.016), Vector3(0.1 * s, 0.05, 0.33), escuro)
	# saco de dormir enrolado em cima
	M.tubo(g, 0.052, 0.052, 0.3, Vector3(0, 0.235, -0.02), Color("8a7650")).rotation.z = PI / 2
	for s in [-1.0, 1.0]:
		M.tubo(g, 0.056, 0.056, 0.025, Vector3(0.085 * s, 0.235, -0.02), escuro).rotation.z = PI / 2
	no.add_child(M.fundir(g))


# cinto, bolsas, ombreiras, gola, joelheiras, cotoveleiras e botas
func _detalhes(no: Node3D) -> void:
	var sk: Skeleton3D = no.get_meta("j").sk
	var escuro := Color("23272e")
	var couro := Color("4a3626")
	var friso := Color("c9a14a")
	var pecas := {}
	for osso in ["hips", "spine.003", "upper_arm.L", "upper_arm.R", "forearm.L", "forearm.R", "shin.L", "shin.R"]:
		pecas[osso] = Node3D.new()
	var q: Node3D = pecas["hips"]
	M.tubo(q, 0.155, 0.155, 0.055, Vector3(0, 1.0, 0), couro).scale.z = 0.75
	M.cubo(q, Vector3(0.06, 0.045, 0.02), Vector3(0, 1.0, 0.12), friso)
	var peito: Node3D = pecas["spine.003"]
	M.tubo(peito, 0.062, 0.085, 0.05, Vector3(0, 1.49, 0), escuro)
	M.cubo(peito, Vector3(0.05, 0.035, 0.012), Vector3(0.08, 1.37, 0.14), friso)
	for par in [["L", 1.0], ["R", -1.0]]:
		var s: float = par[1]
		var lado: String = par[0]
		M.cubo(q, Vector3(0.07, 0.085, 0.05), Vector3(0.11 * s, 0.96, 0.1), escuro)
		M.cubo(q, Vector3(0.072, 0.022, 0.054), Vector3(0.11 * s, 0.998, 0.102), couro)
		M.bola(pecas["upper_arm." + lado], 0.072, Vector3(0.2 * s, 1.43, -0.01), escuro).scale = Vector3(1.0, 0.8, 1.05)
		var cotovelo: Vector3 = sk.get_bone_global_rest(sk.find_bone("DEF-forearm." + lado)).origin
		M.bola(pecas["forearm." + lado], 0.048, cotovelo, escuro)
		var joelho: Vector3 = sk.get_bone_global_rest(sk.find_bone("DEF-shin." + lado)).origin
		var pe: Vector3 = sk.get_bone_global_rest(sk.find_bone("DEF-foot." + lado)).origin
		M.bola(pecas["shin." + lado], 0.07, joelho + Vector3(0, -0.01, 0.045), escuro).scale = Vector3(1.0, 1.25, 0.6)
		M.tubo(pecas["shin." + lado], 0.072, 0.078, 0.16, pe + Vector3(0, 0.08, 0), couro)
		M.tubo(pecas["shin." + lado], 0.08, 0.08, 0.022, pe + Vector3(0, 0.165, 0), friso)
	for osso in pecas:
		var malha: MeshInstance3D = M.fundir(pecas[osso])
		malha.visibility_range_end = 45.0
		B._preso(sk, "DEF-" + osso).add_child(malha)


func _icone_gelo() -> void:
	var c: Control = hud.botoes.gelo
	var m := c.size / 2
	var r := c.size.x / 2
	c.draw_circle(m, r - 4.0, Color("0d2f4a"))
	# parede de gelo em blocos
	for y in 3:
		for x in 3:
			var q := Rect2(m + Vector2(-0.57 + x * 0.39, -0.55 + y * 0.3) * r, Vector2(0.36, 0.27) * r)
			c.draw_rect(q, Color("8fdcff") if (x + y) % 2 == 0 else Color("5cbcf0"))
			c.draw_line(q.position + Vector2(3, 3), q.position + Vector2(q.size.x * 0.6, 3), Color.WHITE, 2.5)
			c.draw_rect(q, Color("e4f8ff"), false, 1.5)
	var n := str(eu.gelos) if eu else "0"
	c.draw_string(ThemeDB.fallback_font, m + Vector2(-0.5, 0.76) * r, n, HORIZONTAL_ALIGNMENT_CENTER, r, int(r * 0.42), Color.WHITE)


func _perna(j: Dictionary, lado: String, coxa: Vector3, canela: Vector3, peso: float) -> void:
	B._apontar(j.sk, j["DEF-thigh." + lado], coxa, peso)
	B._apontar(j.sk, j["DEF-shin." + lado], canela, peso)


func _altura_osso(l: Lutador, sk: Skeleton3D, osso: String) -> float:
	var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(osso)).origin
	return (l.no.global_transform.affine_inverse() * p).y


# mãos presas na arma, com os cotovelos dobrados (a arma em si não muda)
func _segurar(j: Dictionary) -> void:
	var mao: Node3D = j.suporte
	mao.position += Vector3(0.05, 0, -0.05)
	var aponta: Basis = mao.transform.basis.orthonormalized()
	B._braco(j, "R", mao.position + aponta * Vector3(-0.035, -0.07, -0.15), Vector3(-0.7, -1.0, -0.2))
	B._braco(j, "L", mao.position + aponta * Vector3(0.04, -0.07, 0.11), Vector3(0.7, -1.0, 0.0))
	B._apontar(j.sk, j["DEF-hand.R"], aponta * Vector3(0.18, 0.12, 1.0))
	B._apontar(j.sk, j["DEF-hand.L"], aponta * Vector3(-0.55, 0.15, 0.8))


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	if not l.vivo:
		return
	var j: Dictionary = l.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	var antes: String = l.no.get_meta("antes", "chao")
	l.no.set_meta("antes", l.estado)
	var pouso: float = l.no.get_meta("pouso", 0.0)
	var salto: float = l.no.get_meta("salto", 0.0)
	if antes == "paraquedas" and l.estado == "chao":
		pouso = 0.55
	salto = salto + delta if l.estado == "queda" else 0.0
	pouso = maxf(0.0, pouso - delta)
	l.no.set_meta("pouso", pouso)
	l.no.set_meta("salto", salto)

	if l.estado == "queda":
		# sai do avião encolhido e vai abrindo braços e pernas
		var abre := clampf(salto / 0.8, 0.0, 1.0)
		var vento := sin(tempo * 9.0) * 0.05
		for par in [["L", 1.0], ["R", -1.0]]:
			var s: float = par[1]
			B._apontar(sk, j["DEF-upper_arm." + par[0]], Vector3(s * abre, -0.6 + abre * 0.75 + vento, 0.5 - abre * 0.4))
			B._apontar(sk, j["DEF-forearm." + par[0]], Vector3(0.2 * s, 0.3 + abre * 0.6, 0.6 - abre * 0.35))
			_perna(j, par[0], Vector3(0.28 * s * abre, -1.0, 0.8 * (1.0 - abre) - 0.1), Vector3(0.12 * s, -0.6, -0.75 - vento), 1.0)
		return
	if l.estado == "paraquedas":
		# mãos nos batoques, ao lado da cabeça, e pernas juntas balançando
		var balanco := sin(tempo * 1.8) * 0.1
		for par in [["L", 1.0], ["R", -1.0]]:
			var s: float = par[1]
			B._apontar(sk, j["DEF-upper_arm." + par[0]], Vector3(0.75 * s, 0.25, 0.2))
			B._apontar(sk, j["DEF-forearm." + par[0]], Vector3(-0.15 * s, 1.0, 0.2))
			_perna(j, par[0], Vector3(0.07 * s, -1.0, 0.3 + balanco), Vector3(0.03 * s, -1.0, -0.15 + balanco), 1.0)
		return
	if l.estado != "chao" or l.deitado:
		return

	var armado: bool = l.atual >= 0 and ARMAS[l.armas[l.atual]].tipo == "longa"
	var vel: float = hud.direcao.length() if l == eu else 0.0
	if l.agacha and l == eu and vel < 0.15:
		# agachado firme: pé esquerdo à frente e joelho direito no chão
		_perna(j, "L", Vector3(0.14, -0.2, 1.0), Vector3(0.03, -1.0, 0.0), 1.0)
		_perna(j, "R", Vector3(-0.14, -1.0, 0.12), Vector3(-0.05, -0.1, -1.0), 1.0)
		var baixo := minf(_altura_osso(l, sk, "DEF-foot.L"), _altura_osso(l, sk, "DEF-shin.R"))
		var r: Node3D = j.r
		r.position.y += 0.09 - baixo
	elif pouso > 0.0 and not l.agacha:
		# dobra os joelhos para amortecer a chegada
		var f := sin(pouso / 0.55 * PI)
		var de_pe := _altura_osso(l, sk, "DEF-foot.L")
		for par in [["L", 1.0], ["R", -1.0]]:
			_perna(j, par[0], Vector3(0.15 * par[1], -0.55, 0.85), Vector3(0.05 * par[1], -0.7, -0.7), f)
		B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.45 * f))
		var r: Node3D = j.r
		r.position.y += de_pe - _altura_osso(l, sk, "DEF-foot.L")
	if armado and l.recarga <= 0.0 and (l.agacha or (l == eu and (mirando or hud.atirando))):
		_segurar(j)

	if l != eu:
		return
	var no_ar: bool = l.pos.y > maxf(ilha.altura(l.pos.x, l.pos.z), -0.5) + 0.25
	_dobra = move_toward(_dobra, 1.0 if no_ar else 0.0, delta * 6.0)
	if _dobra > 0.0:
		_perna(j, "L", Vector3(0.1, -0.5, 0.85), Vector3(0.05, -0.85, -0.5), _dobra)
		_perna(j, "R", Vector3(-0.1, -1.0, 0.15), Vector3(-0.05, -0.45, -0.9), _dobra)
	elif l.atual < 0 and not l.agacha and not mirando and (correndo_travado or hud.direcao.y < -0.9):
		B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.22))
