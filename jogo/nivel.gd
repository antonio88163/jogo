# nível da conta: começa no 1, vai até 100 e sobe devagar
extends "res://ff10.gd"


# [nível, XP dentro do nível, XP que o nível pede]
func nivel_de(xp: int) -> Array:
	var n := 1
	var resto := xp
	while n < 100 and resto >= 300 + 50 * (n - 1):
		resto -= 300 + 50 * (n - 1)
		n += 1
	var pede := 300 + 50 * (n - 1)
	return [n, pede if n >= 100 else resto, pede]


func nivel() -> int:
	return nivel_de(int(perfil.xp))[0]


func _fim(lugar: int) -> void:
	var xp_antes := int(perfil.xp)
	super(lugar)
	if treino:
		return
	var ganhou := 10 + abates_partida * 5 + (TOTAL - lugar) + (40 if lugar == 1 else 0)
	if nivel_de(xp_antes)[0] >= 100:
		ganhou = 0
	perfil.xp = xp_antes + ganhou
	salvar_perfil()
	hud.mostrar_fim(lugar, abates_partida, int(dano_partida), ganhou)
