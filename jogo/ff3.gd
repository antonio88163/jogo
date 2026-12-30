# gelo protege, nível de colete/capa, bala sai da arma e área de espera com gente andando
extends "res://ff2.gd"

const UI2 = preload("res://ui2.gd")
const PRACA := Vector2(0, -34)

var em_espera := false


# nada de tiro atravessando o gelo: o dano vai na barreira
func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if de:
		var ini: Vector3 = de.pos + Vector3(0, 1.4, 0)
		var fim: Vector3 = l.pos + Vector3(0, _altura_corpo(l) * 0.7, 0)
		for b in barreiras:
			if b.caixa.intersects_segment(ini, fim):
				_ferir_barreira(b.caixa.get_center(), dano)
				return
	super.ferir(l, dano, de)


func _rastro(de: Vector3, ate: Vector3) -> void:
	for l in lutadores:
		var boca: Vector3 = l.pos + Vector3(0, 1.25 if not l.deitado else 0.4, 0) + Basis(Vector3.UP, l.giro) * Vector3(0.12, 0, -1.0)
		if boca.distance_to(de) < 0.05:
			var mao: Node3D = B.parte(l.no, "mao")
			de = mao.global_position + (ate - mao.global_position).normalized() * 0.6
			break
	super._rastro(de, ate)


func _soltar_item(tipo: String, p: Vector3, balas := -1) -> void:
	if tipo != "upgrade":
		super._soltar_item(tipo, p, balas)
		return
	var no := Node3D.new()
	add_child(no)
	no.position = p
	var g := Node3D.new()
	no.add_child(g)
	M.cubo(g, Vector3(0.45, 0.45, 0.14), Vector3.ZERO, Color("2f6fd6"), true)
	M.cubo(g, Vector3(0.1, 0.28, 0.16), Vector3(0, -0.04, 0), Color.WHITE, true)
	M.cubo(g, Vector3(0.28, 0.1, 0.16), Vector3(0, 0.08, 0), Color.WHITE, true)
	no.set_meta("giro", g)
	itens.append({"tipo": tipo, "pos": p, "no": no, "balas": balas})


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	if i.tipo == "upgrade":
		var n: int = l.get_meta("up", 0)
		if n >= 3:
			return false
		l.set_meta("up", n + 1)
		_tirar_item(i)
		return true
	var ok := super._pegar(l, i, trocar)
	B.parte(l.no, "capacete").visible = false
	return ok


# sobe um nível do colete e do capacete e conserta os dois
func usar_upgrade() -> void:
	var n: int = eu.get_meta("up", 0)
	if n <= 0 or (eu.colete <= 0.0 and eu.capacete <= 0.0):
		return
	if eu.colete > 0.0:
		eu.set_meta("colete", mini(int(eu.get_meta("colete", 1)) + 1, 3))
		eu.colete = 100.0
	if eu.capacete > 0.0:
		eu.set_meta("capacete", mini(int(eu.get_meta("capacete", 1)) + 1, 3))
		eu.capacete = 60.0
	eu.set_meta("up", n - 1)
	tocar_som("pegar")


func comecar() -> void:
	em_espera = not treino and foto == ""
	super.comecar()
	if em_espera:
		esperando = 20.0


func _montar_treino(nomes: Array) -> void:
	if not em_espera:
		super._montar_treino(nomes)
		return
	for i in TOTAL:
		var l := _novo_lutador(i, nomes)
		l.estado = "chao"
		var p := PRACA + Vector2.from_angle(randf() * TAU) * randf_range(3, 16)
		if i == 0:
			p = PRACA + Vector2(0, 10)
		l.pos = Vector3(p.x, ilha.altura(p.x, p.y), p.y)
		l.destino = l.pos
		l.giro = randf() * TAU
	eu = lutadores[0]
	cam_giro = 0.0
	cam_alto = -0.15


func _bot(l: Lutador, delta: float) -> void:
	if not em_espera or l.estado != "chao":
		super._bot(l, delta)
		return
	var v := Vector3(l.destino.x - l.pos.x, 0, l.destino.z - l.pos.z)
	if v.length() < 1.0 or randf() < 0.005:
		var p := PRACA + Vector2.from_angle(randf() * TAU) * randf_range(2, 17)
		l.destino = Vector3(p.x, 0, p.y)
		return
	v = v.normalized()
	l.giro = lerp_angle(l.giro, atan2(-v.x, -v.z), delta * 8.0)
	_mover(l, v * 2.4 * delta, delta)


func _jogador(delta: float) -> void:
	# agachado ou deitado não corre
	if eu.agacha or eu.deitado:
		correndo_travado = false
	super._jogador(delta)
	# usando o kit dá para andar normal
	if curando > 0.0 and eu.vivo and eu.estado == "chao" and not eu.agacha and not eu.deitado:
		var mov := Basis(Vector3.UP, cam_giro) * Vector3(hud.direcao.x, 0, hud.direcao.y)
		_mover(eu, mov * 1.8 * delta, 0.0)


func _process(delta: float) -> void:
	if ui == null and visual != null:
		ui = UI2.new()
		add_child(ui)
		ui.instalar(self)
	super._process(delta)
	# a partida começou: espalha os itens de upgrade pelo mapa
	if em_espera and esperando <= 0.0 and not treino:
		em_espera = false
		var lugares: Array = ilha.lugares_loot.duplicate()
		lugares.shuffle()
		for i in mini(18, lugares.size()):
			_soltar_item("upgrade", lugares[i] + Vector3(0.8, 0, 0.8))
