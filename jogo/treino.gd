# treino: arena fechada com casinhas, raridade das armas e dois bots (autoload)
# a reserva infinita fica no extra.gd
extends Node

const M = preload("res://modelos.gd")
const RARIDADE := {
	"pistola": ["COMUM", "c3ccd6"], "smg": ["INCOMUM", "3ddc6a"], "escopeta": ["RARA", "5aa9ff"],
	"rifle": ["ÉPICA", "b06cff"], "sniper": ["LENDÁRIA", "f2c14e"]}

var tempo := 0.0
var arena: Node3D
var caixas: Array[AABB] = []
var dono = null


func _ready() -> void:
	process_priority = 225


func _process(delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("palco") == null:
		return
	tempo += delta
	var espera: bool = jogo.get("em_espera") == true
	# a ilha de espera antes da partida não é treino
	if espera and Lobby2.botao_tp:
		Lobby2.botao_tp.hide()
	var treinando: bool = jogo.treino and not espera and jogo.rodando and jogo.eu != null
	if is_instance_valid(arena) and (not treinando or dono != jogo.eu):
		_desmontar(jogo)
	if not treinando:
		return
	if not is_instance_valid(arena):
		_montar(jogo)
	_treinar(jogo)


# bloco sólido apoiado no chão: ninguém atravessa e a bala para nele
func _bloco(jogo, x: float, z: float, tam: Vector3, cor: Color) -> float:
	var y: float = jogo.ilha.altura(x, z) - 1.0
	var cheio := Vector3(tam.x, tam.y + 1.0, tam.z)
	M.cubo(arena, cheio, Vector3(x, y + cheio.y / 2.0, z), cor)
	var caixa := AABB(Vector3(x - tam.x / 2.0, y, z - tam.z / 2.0), cheio)
	jogo.ilha.por_caixa(caixa)
	caixas.append(caixa)
	return y + cheio.y


func _montar(jogo) -> void:
	arena = Node3D.new()
	jogo.add_child(arena)
	dono = jogo.eu
	# muros: x de -22 a 22, z de -54 a -10
	for i in 11:
		var x := -20.0 + i * 4.0
		_bloco(jogo, x, -54.0, Vector3(4.0, 3.2, 0.6), Color("4a5266"))
		_bloco(jogo, x, -10.0, Vector3(4.0, 3.2, 0.6), Color("4a5266"))
		var z := -52.0 + i * 4.0
		_bloco(jogo, -22.0, z, Vector3(0.6, 3.2, 4.0), Color("3b4252"))
		_bloco(jogo, 22.0, z, Vector3(0.6, 3.2, 4.0), Color("3b4252"))
	# quatro casinhas para se esconder
	for p in [Vector2(-15, -19), Vector2(15, -19), Vector2(-15, -37), Vector2(15, -37)]:
		var topo := _bloco(jogo, p.x, p.y, Vector3(4.0, 2.6, 4.0), Color("c9a472"))
		M.cubo(arena, Vector3(4.6, 0.35, 4.6), Vector3(p.x, topo + 0.17, p.y), Color("a8432f"))
		M.cubo(arena, Vector3(1.0, 1.7, 0.1), Vector3(p.x, topo - 1.75, p.y + 2.03), Color("5a3a22"))
	# nome da raridade em cima de cada arma (todas de graça)
	for item in jogo.itens:
		if RARIDADE.has(item.tipo):
			var t := Label3D.new()
			t.text = RARIDADE[item.tipo][0]
			t.modulate = Color(str(RARIDADE[item.tipo][1]))
			t.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			t.font_size = 48
			t.outline_size = 12
			t.pixel_size = 0.005
			t.position = item.pos + Vector3(0, 1.2, 0)
			arena.add_child(t)


func _desmontar(jogo) -> void:
	for caixa in caixas:
		jogo.ilha.tirar_caixa(caixa)
	caixas.clear()
	arena.queue_free()
	arena = null
	dono = null


func _treinar(jogo) -> void:
	# sobram só o jogador e dois bots
	while jogo.lutadores.size() > 3:
		var sobra = jogo.lutadores.pop_back()
		sobra.no.queue_free()
	var eu = jogo.eu
	for k in 3:
		if eu.armas[k] != "":
			eu.balas[k] = jogo.ARMAS[eu.armas[k]].pente
	if jogo.lutadores.size() > 2:
		var bot = jogo.lutadores[2]
		if bot.vivo:
			var x := 3.0 + sin(tempo * 0.9) * 6.0
			bot.pos = Vector3(x, jogo.ilha.altura(x, -44.0), -44.0)
