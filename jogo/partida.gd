# fim da partida: assiste o bot, sai pro lobby e mostra o resumo lá; botões pequenos (autoload)
extends Node

const TEMPO := 40.0   # depois disso o bot assistido sai da partida

var camada: CanvasLayer
var aviso: Label
var alvo = null
var assistindo := false
var relogio := 0.0
var resumo := ""
var rodava := false
var xp := 0
var pontos := 0


func _ready() -> void:
	process_priority = 230


func _process(delta: float) -> void:
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	if jogo.rodando and not rodava:
		xp = int(jogo.perfil.xp)
		pontos = int(jogo.perfil.get("pontos", 0))
	rodava = jogo.rodando
	if assistindo:
		if jogo.rodando or jogo.palco.visible:
			_fechar()
		else:
			_assistir(jogo, minf(delta, 0.05))
		return
	if jogo.palco.visible:
		_lobby(jogo)
	elif not jogo.treino and jogo.eu and not jogo.rodando:
		for b in jogo.hud.tela.find_children("*", "Button", true, false):
			if b.text == "JOGAR DE NOVO":
				_acabou(jogo)
				return


func _acabou(jogo) -> void:
	var lugar: int = 1 if jogo.eu.vivo else mini(jogo.vivos() + 1, jogo.TOTAL)
	resumo = "%s\n%dº lugar   •   %d abates   •   %d de dano\n+%d XP" % [
		"VITÓRIA!" if lugar == 1 else "ÚLTIMA PARTIDA", lugar, jogo.abates_partida,
		int(jogo.dano_partida), int(jogo.perfil.xp) - xp]
	var ganho := int(jogo.perfil.get("pontos", 0)) - pontos
	if ganho != 0:
		resumo += "   •   %+d pontos" % ganho
	jogo.hud._limpar_tela(Color(0, 0, 0, 0))
	assistindo = true
	relogio = TEMPO
	alvo = null if jogo.eu.vivo else _quem_matou(jogo, jogo.eu)
	camada = CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	aviso = Label.new()
	aviso.add_theme_font_size_override("font_size", 26)
	aviso.add_theme_constant_override("outline_size", 8)
	aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	aviso.position = Vector2(24, 24)
	aviso.text = "VITÓRIA!" if jogo.eu.vivo else ""
	camada.add_child(aviso)
	var b := Button.new()
	b.text = "SAIR"
	b.add_theme_font_size_override("font_size", 24)
	camada.add_child(b)
	b.size = Vector2(160, 60)
	b.position = Vector2(get_viewport().get_visible_rect().size.x - 184, 24)
	b.pressed.connect(func():
		_fechar()
		jogo.lobby())


# o bot vivo que estava mirando na vítima; senão, o mais perto dela
func _quem_matou(jogo, vitima):
	var melhor = null
	var nota := INF
	for l in jogo.lutadores:
		if l != vitima and l != jogo.eu and l.vivo:
			var d: float = l.pos.distance_to(vitima.pos) - (1000.0 if l.alvo == vitima else 0.0)
			if d < nota:
				nota = d
				melhor = l
	return melhor


# a partida continua só com os bots enquanto o jogador assiste
func _assistir(jogo, delta: float) -> void:
	if alvo == null:
		return
	relogio -= delta
	if relogio <= 0.0:
		aviso.text = "%s saiu da partida. Toca em SAIR." % alvo.nome
		alvo = null
		return
	if not alvo.vivo:
		alvo = _quem_matou(jogo, alvo)
		if alvo == null:
			return
	aviso.text = "Assistindo: %s   •   vida %d   •   vivos %d" % [alvo.nome, int(alvo.vida), jogo.vivos()]
	jogo.eu.pos = alvo.pos
	jogo.eu.no.visible = false
	jogo.tempo += 0.0
	# ligado só durante este passo, para o dano valer
	jogo.rodando = true
	for l in jogo.lutadores:
		if l == jogo.eu:
			continue
		l.espera -= delta
		if l.recarga > 0.0 and l.atual >= 0:
			l.recarga -= delta
			if l.recarga <= 0.0:
				l.balas[l.atual] = jogo.ARMAS[l.armas[l.atual]].pente
		if l.vivo:
			jogo._bot(l, delta)
		else:
			l.morto_t -= delta
		jogo._animar(l, delta)
	if jogo.vivos() > 1:
		jogo._zona(delta)
	jogo.rodando = false
	var olho: Vector3 = alvo.pos + Vector3(0, 1.8, 0)
	var v: Vector3 = Basis(Vector3.UP, alvo.giro) * Vector3(0.7, 0.4, 3.2)
	var d := v.length()
	var livre: float = jogo.ilha.alcance(olho, v / d, d)
	var destino: Vector3 = olho + v / d * (d if livre >= d else maxf(livre - 0.3, 0.3))
	jogo.camera.position = jogo.camera.position.lerp(destino, minf(1.0, delta * 8.0))
	jogo.camera.look_at(olho + Basis(Vector3.UP, alvo.giro) * Vector3(0, 0, -4.0))


func _fechar() -> void:
	assistindo = false
	alvo = null
	if is_instance_valid(camada):
		camada.queue_free()


func _lobby(jogo) -> void:
	var tela: Control = jogo.hud.tela
	for c in tela.get_children():
		if c is Button and (c.text == "PERSONAGEM" or c.text == "ARSENAL"):
			c.custom_minimum_size = Vector2(180, 44)
			c.add_theme_font_size_override("font_size", 17)
			c.size = Vector2(180, 44)
			c.position = Vector2(14, 92 if c.text == "PERSONAGEM" else 142)
	if resumo == "" or tela.has_node("Resumo"):
		return
	if not tela.get_children().any(func(c): return c is Button and c.text == "JOGAR"):
		return
	var r := Button.new()
	r.name = "Resumo"
	r.text = resumo + "\n(toca para fechar)"
	r.add_theme_font_size_override("font_size", 18)
	tela.add_child(r)
	r.size = Vector2(420, 130)
	r.position = Vector2((get_viewport().get_visible_rect().size.x - 420) / 2, 14)
	r.pressed.connect(func():
		resumo = ""
		r.queue_free())
