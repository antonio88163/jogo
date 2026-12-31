# ranqueada: patentes, pontos, dificuldade dos bots e resultado (autoload)
extends Node

const NOMES := ["Bronze", "Prata", "Ouro", "Platina", "Diamante", "Mestre", "Lenda"]
const CORES := ["b87333", "c3ccd6", "f2c14e", "45d6c4", "5aa9ff", "b06cff", "ff4d5e"]

var rodava := false
var era_treino := false
var partidas := 0


func _ready() -> void:
	process_priority = 100


# [passo 0..18, nome, cor, pontos dentro do passo, pontos que o passo pede]
func patente(pontos: int) -> Array:
	var i := 0
	var resto := pontos
	while i < 18 and resto >= 100 + 20 * i:
		resto -= 100 + 20 * i
		i += 1
	var g: int = mini(i / 3, 6)
	var nome: String = NOMES[g]
	if g < 6:
		nome += " %d" % (i % 3 + 1)
	return [i, nome, Color(CORES[g]), resto, 100 + 20 * i]


func _process(_delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	if rodava and not jogo.rodando and not era_treino:
		if int(jogo.perfil.partidas) == partidas + 1:
			_resultado(jogo)
		else:
			_somar(jogo, -20)   # saiu no meio da partida
	rodava = jogo.rodando
	era_treino = jogo.treino
	partidas = int(jogo.perfil.partidas)
	var tela: Control = jogo.hud.tela
	if not tela.visible or not tela.has_node("CardPerfil"):
		return
	var p: Array = patente(int(jogo.perfil.get("pontos", 0)))
	jogo.perfil.dificuldade = 0 if p[0] < 6 else (1 if p[0] < 12 else 2)
	for c in tela.get_children():
		if c is Button and c.text.begins_with("SOLO"):
			c.text = "BATTLE ROYALE RANQUEADA"
			c.disabled = true
		if c is Button and c.text == "JOGAR":
			c.disabled = Conta.faixa != null   # precisa de internet
	if not tela.has_node("Patente"):
		var q := _cartao(tela, p, "%d / %d pontos" % [p[3], p[4]])
		q.position = Vector2(get_viewport().get_visible_rect().size.x - 392, 110)


func _somar(jogo, valor: int) -> void:
	jogo.perfil.pontos = maxi(0, int(jogo.perfil.get("pontos", 0)) + valor)
	jogo.salvar_perfil()


func _resultado(jogo) -> void:
	var lugar: int = 1 if jogo.eu.vivo else jogo.vivos() + 1
	var abates: int = jogo.abates_partida
	var valor := 40 if lugar == 1 else (25 if lugar <= 3 else (12 if lugar <= 8 else (4 if lugar <= 12 else (-8 if lugar <= 18 else -18))))
	var antes: Array = patente(int(jogo.perfil.get("pontos", 0)))
	if valor < 0:
		valor = int(valor * (1.0 + antes[0] / 9.0))   # patente alta perde mais
	valor += mini(abates * 5, 40)
	if jogo.dano_partida < 50.0:
		valor = mini(valor, 3)   # sem fazer dano ganha bem pouco
	_somar(jogo, valor)
	var p: Array = patente(int(jogo.perfil.pontos))
	var aviso := "SUBIU DE PATENTE!  " if p[0] > antes[0] else ("Caiu de patente  " if p[0] < antes[0] else "")
	var q := _cartao(jogo.hud.tela, p, "%s%+d pontos   •   %d abates" % [aviso, valor, abates])
	q.position = Vector2((get_viewport().get_visible_rect().size.x - 370) / 2, 16)


# escudo da patente, nome e barrinha
func _cartao(pai: Control, p: Array, linha: String) -> Control:
	var q := Control.new()
	q.name = "Patente"
	q.size = Vector2(370, 116)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.draw.connect(func():
		var cor: Color = p[2]
		var f := ThemeDB.fallback_font
		q.draw_rect(Rect2(Vector2.ZERO, q.size), Color(0.05, 0.08, 0.13, 0.92))
		var escudo := PackedVector2Array([Vector2(16, 18), Vector2(52, 8), Vector2(88, 18), Vector2(82, 76), Vector2(52, 106), Vector2(22, 76)])
		q.draw_colored_polygon(escudo, cor.darkened(0.35))
		escudo.append(escudo[0])
		q.draw_polyline(escudo, cor.lightened(0.35), 4.0, true)
		for i in (p[0] % 3 + 1 if p[0] < 18 else 3):
			var y := 36.0 + i * 17.0
			q.draw_polyline(PackedVector2Array([Vector2(34, y + 10), Vector2(52, y), Vector2(70, y + 10)]), Color.WHITE, 5.0, true)
		q.draw_string(f, Vector2(104, 38), str(p[1]), HORIZONTAL_ALIGNMENT_LEFT, 260, 28, cor.lightened(0.3))
		q.draw_string(f, Vector2(104, 68), linha, HORIZONTAL_ALIGNMENT_LEFT, 260, 16, Color.WHITE)
		q.draw_rect(Rect2(104, 84, 250, 10), Color(1, 1, 1, 0.15))
		q.draw_rect(Rect2(104, 84, 250.0 * minf(1.0, float(p[3]) / float(p[4])), 10), cor))
	pai.add_child(q)
	return q
