# mochila nova no boneco, pulo com as pernas dobradas e corrida inclinada
extends "res://ff3.gd"

var _dobra := 0.0


func _novo_lutador(i: int, nomes: Array) -> Lutador:
	var l := super._novo_lutador(i, nomes)
	_mochila_nova(B.parte(l.no, "mochila"))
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


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	if l != eu or not l.vivo or l.estado != "chao" or l.deitado:
		_dobra = 0.0 if l == eu else _dobra
		return
	var j: Dictionary = l.no.get_meta("j")
	var sk: Skeleton3D = j.sk
	var no_ar: bool = l.pos.y > maxf(ilha.altura(l.pos.x, l.pos.z), -0.5) + 0.25
	_dobra = move_toward(_dobra, 1.0 if no_ar else 0.0, delta * 6.0)
	if _dobra > 0.0:
		B._apontar(sk, j["DEF-thigh.L"], Vector3(0.1, -0.5, 0.85), _dobra)
		B._apontar(sk, j["DEF-shin.L"], Vector3(0.05, -0.85, -0.5), _dobra)
		B._apontar(sk, j["DEF-thigh.R"], Vector3(-0.1, -1.0, 0.15), _dobra)
		B._apontar(sk, j["DEF-shin.R"], Vector3(-0.05, -0.45, -0.9), _dobra)
	elif l.atual < 0 and not l.agacha and not mirando and (correndo_travado or hud.direcao.y < -0.9):
		B._girar(sk, j["DEF-spine.001"], Quaternion(Vector3.RIGHT, 0.22))
