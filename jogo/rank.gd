# ranqueada (libera no nível 8): patentes, pontos, bots, resultado e botões do lobby (autoload)
extends Node

const LIBERA := 8
const NOMES := ["Bronze", "Prata", "Ouro", "Platina", "Diamante", "Mestre", "Lenda"]
const CORES := ["b87333", "c3ccd6", "f2c14e", "45d6c4", "5aa9ff", "b06cff", "ff4d5e"]

var rodava := false
var valia := false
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
	if rodava and not jogo.rodando and valia:
		if int(jogo.perfil.partidas) == partidas + 1:
			_resultado(jogo)
		else:
			_somar(jogo, -20)   # saiu no meio da partida
	if jogo.rodando and not rodava:
		valia = not jogo.treino and jogo.nivel() >= LIBERA
		partidas = int(jogo.perfil.partidas)
	rodava = jogo.rodando
	var tela: Control = jogo.hud.tela
	if not tela.visible or not tela.has_node("CardPerfil"):
		return
	var livre: bool = jogo.nivel() >= LIBERA
	var p: Array = patente(int(jogo.perfil.get("pontos", 0)))
	jogo.perfil.dificuldade = 0 if not livre or p[0] < 6 else (1 if p[0] < 12 else 2)
	for c in tela.get_children():
		if c is Button and c.text == "JOGAR":
			c.disabled = Conta.faixa != null   # precisa de internet
	if tela.has_node("Patente"):
		return
	var menu := ["PERSONAGEM", "ARSENAL", "TREINO"]
	for c in tela.get_children():
		if not c is Button:
			continue
		if c.text.begins_with("SOLO"):
			c.text = "BR RANQUEADA" if livre else "BR CASUAL  •  ranqueada no nível %d" % LIBERA
			c.disabled = true
			_estilo(c, Color("1b2a41"))
		elif c.text == "JOGAR":
			_estilo(c, Color("f08a12"))
		elif c.text in menu:
			_estilo(c, Color("1b2a41"))
			c.offset_top = -130 + menu.find(c.text) * 92
			c.offset_bottom = c.offset_top + 76
			c.offset_right = c.offset_left + 290
	var cs: Button = jogo.hud.botao(tela, "CS 4x4  •  EM BREVE", Color("1b2a41"), func(): pass, Vector2(290, 76), 22)
	_estilo(cs, Color("1b2a41"))
	cs.disabled = true
	jogo.hud._em(cs, Vector2(0, 0.5), Vector2(22, 146))
	var q := _cartao(tela, p, "%d / %d pontos" % [p[3], p[4]] if livre else "Libera no nível %d" % LIBERA)
	q.position = Vector2(get_viewport().get_visible_rect().size.x - 392, 110)


# botão arredondado, com "degrau" embaixo
func _estilo(b: Button, cor: Color) -> void:
	for e in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = cor.lightened(0.2) if e == "pressed" else cor
		s.set_corner_radius_all(18)
		s.border_color = cor.lightened(0.35)
		s.border_width_bottom = 2 if e == "pressed" else 6
		b.add_theme_stylebox_override(e, s)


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
