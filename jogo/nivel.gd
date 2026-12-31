# nível da conta (1 a 100), procura de partida, gelo automático e mochila 1 a 3
extends "res://ff10.gd"

# XP da temporada nova é guardado acima desta marca: o XP antigo passa a valer zero,
# inclusive o que já está salvo na nuvem
const ZERO := 100000000
const GELO_MAX := 50
const GELO_TEMPO := 20.0

var procurando := 0
var pedidos := 0
var gelo_t := 0.0


func _process(delta: float) -> void:
	super(delta)
	if not rodando or eu == null:
		gelo_t = 0.0
		return
	gelo_t += delta
	if gelo_t >= GELO_TEMPO:
		gelo_t -= GELO_TEMPO
		for l in lutadores:
			if l.vivo and l.estado == "chao" and l.gelos < GELO_MAX:
				l.gelos += 1


# limite de kits (e de gelo pego no chão): cada nível de mochila leva mais
func maximo(l: Lutador) -> int:
	return 3 + l.mochila * 2


func _pegar(l: Lutador, i: Dictionary, trocar := false) -> bool:
	if i.tipo == "mochila" and l.mochila == 2:
		l.mochila = 3
		var m: Node3D = B.parte(l.no, "mochila")
		m.visible = true
		m.scale = Vector3.ONE * 1.3
		_tirar_item(i)
		return true
	return super(l, i, trocar)


# [nível, XP dentro do nível, XP que o nível pede]
func nivel_de(xp: int) -> Array:
	var n := 1
	var resto := maxi(0, xp - ZERO)
	while n < 100 and resto >= 300 + 50 * (n - 1):
		resto -= 300 + 50 * (n - 1)
		n += 1
	var pede := 300 + 50 * (n - 1)
	return [n, pede if n >= 100 else resto, pede]


func nivel() -> int:
	return nivel_de(int(perfil.xp))[0]


func _fim(lugar: int) -> void:
	var xp_antes := maxi(int(perfil.xp), ZERO)
	super(lugar)
	if treino:
		return
	var ganhou := 10 + abates_partida * 5 + (TOTAL - lugar) + (40 if lugar == 1 else 0)
	if nivel_de(xp_antes)[0] >= 100:
		ganhou = 0
	perfil.xp = xp_antes + ganhou
	salvar_perfil()
	hud.mostrar_fim(lugar, abates_partida, int(dano_partida), ganhou)


# aviso no alto com a contagem antes da partida; tocar nele cancela
func comecar() -> void:
	if treino or foto != "":
		procurando = 0
		super()
		return
	if procurando != 0:
		return
	pedidos += 1
	var meu := pedidos
	procurando = meu
	var b: Button = hud.botao(hud, "", Color(0.07, 0.11, 0.18, 0.95), func(): procurando = 0, Vector2(520, 56), 22)
	b.position = Vector2((get_viewport().get_visible_rect().size.x - 520) / 2, 12)
	var espera := randi_range(4, 9)
	for s in espera:
		b.text = "Achando partida... começa em %ds   ✕" % (espera - s)
		await get_tree().create_timer(1.0).timeout
		# saiu da conta ou foi para o treino no meio da procura: para de contar
		if procurando != meu or treino or Conta.camada != null:
			break
	b.queue_free()
	if procurando != meu:
		return
	procurando = 0
	if not treino and Conta.camada == null:
		super()
