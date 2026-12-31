# gelo bloqueia o tiro, clarão na arma, ou agacha ou deita, capacete escondido
extends "res://ff4.gd"

var _estava_deitado := false


# onde o tiro bate no gelo antes de chegar no alvo (null = caminho livre)
func _bate_no_gelo(l: Lutador, ate: Vector3) -> Variant:
	var ini: Vector3 = l.pos + Vector3(0, _altura_corpo(l) * 0.75, 0)
	var achou: Variant = null
	var menor := INF
	for b in barreiras:
		var bate: Variant = b.caixa.intersects_segment(ini, ate)
		if bate != null and ini.distance_to(bate) < menor:
			menor = ini.distance_to(bate)
			achou = b.caixa.get_center()
	return achou


# arma: [perto (dano cheio), longe, quanto sobra lá longe]
const QUEDA := {"pistola": [10.0, 40.0, 0.4], "smg": [14.0, 45.0, 0.45], "rifle": [35.0, 100.0, 0.65],
	"escopeta": [6.0, 24.0, 0.25], "sniper": [200.0, 220.0, 1.0]}


static func queda_dano(arma: String, d: float) -> float:
	var q: Array = QUEDA[arma]
	return lerpf(1.0, q[2], clampf((d - q[0]) / (q[1] - q[0]), 0.0, 1.0))


func _atirar(l: Lutador, de: Vector3, dir: Vector3, mira: float) -> void:
	var k := l.atual
	if k < 0 or l.espera > 0 or l.recarga > 0:
		return
	if l.balas[k] <= 0:
		recarregar(l)
		return
	var a: Dictionary = ARMAS[l.armas[k]]
	l.balas[k] -= 1
	l.espera = a.cad
	if l == eu:
		curando = 0.0
		cam_alto += 0.006
	var boca: Vector3 = l.pos + Vector3(0, 1.25 if not l.deitado else 0.4, 0) + Basis(Vector3.UP, l.giro) * Vector3(0.12, 0, -1.0)
	var longe: float = 0.0 if l == eu else l.pos.distance_to(eu.pos)
	if longe < 90.0:
		tocar_som("t_" + l.armas[k], -longe * 0.3 - (0.0 if l == eu else 4.0))
	var mao: Node3D = B.parte(l.no, "mao")
	_clarao(mao.global_position + dir * 0.6)
	for n in a.n:
		var d: Vector3 = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * a.esp * mira).normalized()
		var fim: float = ilha.alcance(de, d, a.alc)
		var quem: Lutador = null
		for o in lutadores:
			if o != l and o.vivo and o.estado != "aviao":
				var t := _acerta(de, d, o)
				if t >= 0.0 and t < fim:
					fim = t
					quem = o
		var ponto: Vector3 = de + d * fim
		# com gelo no meio, o tiro só gasta o gelo: nada de dano nem número no inimigo
		var gelo: Variant = _bate_no_gelo(l, ponto) if quem else null
		if n == 0 or n == 3:
			_rastro(boca, ponto)
		if gelo != null:
			_ferir_barreira(gelo, a.dano)
		elif quem:
			var cabeca: bool = not quem.deitado and ponto.y > quem.pos.y + _altura_corpo(quem) - 0.3
			var dano: float = a.dano * (1.7 if cabeca else 1.0) * queda_dano(l.armas[k], l.pos.distance_to(quem.pos))
			if l != eu:
				dano *= [0.35, 0.55, 0.8][int(perfil.dificuldade)]
			if cabeca and quem.capacete > 0.0:
				quem.capacete = maxf(0.0, quem.capacete - dano * 0.6)
				dano *= 0.65
			if l == eu:
				hud.acerto(cabeca)
				dano_partida += dano
				_numero(ponto, int(dano), cabeca)
			ferir(quem, dano, l)
		elif fim < a.alc:
			_ferir_barreira(ponto, a.dano)


# ou agacha ou deita: o último botão tocado vale
func _jogador(delta: float) -> void:
	if eu.agacha and eu.deitado:
		if _estava_deitado:
			eu.deitado = false
		else:
			eu.agacha = false
	_estava_deitado = eu.deitado
	super._jogador(delta)


func _animar(l: Lutador, delta: float) -> void:
	super._animar(l, delta)
	B.parte(l.no, "capacete").visible = false
