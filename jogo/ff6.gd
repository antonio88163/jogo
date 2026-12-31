# lobby na arena, todo mundo já armado e sem dano até a partida começar
extends "res://ff5.gd"

const Arena = preload("res://arena.gd")

var _ilha_real: Node3D


func _ready() -> void:
	super._ready()
	if "--lobby" in OS.get_cmdline_user_args():
		_testar_lobby()


# usado só pelo teste automático: entra no lobby e abre a mochila
func _testar_lobby() -> void:
	await get_tree().create_timer(1.0).timeout
	treino = false
	comecar()
	await get_tree().create_timer(2.0).timeout
	hud.abrir_mochila()
	await get_tree().create_timer(2.0).timeout
	hud.fechar_janela()


# volta a ilha de verdade sempre que a cena é limpa
func _limpar() -> void:
	super._limpar()
	if _ilha_real:
		ilha.queue_free()
		ilha = _ilha_real
		ilha.visible = true
		_ilha_real = null


func _montar_treino(nomes: Array) -> void:
	if not em_espera:
		super._montar_treino(nomes)
		return
	_ilha_real = ilha
	_ilha_real.visible = false
	var arena := Arena.new()
	add_child(arena)
	arena.criar(0)
	ilha = arena
	for i in TOTAL:
		var l := _novo_lutador(i, nomes)
		l.estado = "chao"
		var p := Vector2(0, 14) if i == 0 else Vector2.from_angle(randf() * TAU) * randf_range(6, 18)
		l.pos = Vector3(p.x, Arena.PISO, p.y)
		l.destino = l.pos
		l.giro = 0.0 if i == 0 else randf() * TAU
		_armar(l)
	eu = lutadores[0]
	cam_giro = 0.0
	cam_alto = -0.12


func _armar(l: Lutador) -> void:
	l.armas = ["rifle", "escopeta", "pistola"]
	for k in 3:
		l.balas[k] = ARMAS[l.armas[k]].pente
		l.reserva[k] = ARMAS[l.armas[k]].pente * 3
	l.atual = 0
	_empunhar(l)


func _bot(l: Lutador, delta: float) -> void:
	if not _ilha_real or l.estado != "chao":
		super._bot(l, delta)
		return
	var v := Vector3(l.destino.x - l.pos.x, 0, l.destino.z - l.pos.z)
	if v.length() < 1.0 or randf() < 0.005:
		var p := Vector2.from_angle(randf() * TAU) * randf_range(5, 18)
		l.destino = Vector3(p.x, 0, p.y)
		return
	v = v.normalized()
	l.giro = lerp_angle(l.giro, atan2(-v.x, -v.z), delta * 8.0)
	_mover(l, v * 2.4 * delta, delta)


func ferir(l: Lutador, dano: float, de: Lutador = null) -> void:
	if _ilha_real:
		return
	super.ferir(l, dano, de)


func _process(delta: float) -> void:
	super._process(delta)
	# o minimapa é da ilha, então some enquanto está no lobby
	if hud and not hud.editando and hud.botoes.has("mapa"):
		hud.botoes["mapa"].modulate.a = 0.0 if _ilha_real else float(hud._dados("mapa")[3])
