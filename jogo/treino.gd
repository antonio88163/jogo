# treino: balas infinitas, um bot parado e um andando (autoload)
extends Node

var tempo := 0.0


func _ready() -> void:
	process_priority = 210


func _process(delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("palco") == null:
		return
	tempo += delta
	if jogo.treino and jogo.rodando and jogo.eu:
		_treinar(jogo)


func _treinar(jogo) -> void:
	# sobram só o jogador e dois bots
	while jogo.lutadores.size() > 3:
		var sobra = jogo.lutadores.pop_back()
		sobra.no.queue_free()
	var eu = jogo.eu
	for k in 3:
		if eu.armas[k] != "":
			eu.balas[k] = jogo.ARMAS[eu.armas[k]].pente
			eu.reserva[k] = 999
	if jogo.lutadores.size() > 2:
		var bot = jogo.lutadores[2]
		if bot.vivo:
			var x := 3.0 + sin(tempo * 0.9) * 6.0
			bot.pos = Vector3(x, jogo.ilha.altura(x, -44.0), -44.0)
