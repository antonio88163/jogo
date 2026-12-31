# roupas pintadas no corpo, telas novas, arsenal atirando e cenário do lobby (autoload, o último)
extends Node

const B = preload("res://boneco.gd")
const M = preload("res://modelos.gd")
# camisa, short, tênis, detalhe (a roupa 0 é a original)
const ROUPAS := [[], ["c0392b", "1c1c22", "eeeeee", "ffd36b"], ["2458c4", "16233f", "ffffff", "45e0d8"],
	["1f7a44", "3b3a2a", "2b2b2b", "c9d65a"], ["16161a", "16161a", "c0392b", "ff4d5e"], ["f08a12", "2b2f3a", "ffffff", "1b2a41"],
	["6a3fb0", "1d1630", "e8e0ff", "ff7ad9"], ["f2c14e", "3a2a10", "3a2a10", "ffffff"], ["e86aa0", "f4f4f4", "e86aa0", "ffffff"],
	["6b7a3a", "4a4f2c", "3a2f20", "2e331c"], ["45c6d6", "1f4f66", "ffffff", "ffffff"], ["8c1f2f", "d8d8dc", "8c1f2f", "f2c14e"],
	["2b2f3a", "5a6070", "45e0d8", "45e0d8"], ["ffffff", "2458c4", "c0392b", "c0392b"], ["101c30", "b8860b", "101c30", "f2c14e"]]
const CABELOS := ["2a211d", "6b4226", "e0b552", "c0392b", "ffffff"]
const PELES := ["ffffff", "a8826c", "ece0d4", "7a5d4e"]

var malhas := {}
var aba := 0
var atirador: Node3D
var arma := ""
var tiro := 0.0
var tempo := 0.0
var cena: Node3D
var aviao: Node3D


func _ready() -> void:
	process_priority = 200


func _process(delta: float) -> void:
	tempo += delta
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null:
		return
	for n in [jogo.boneco_lobby, jogo.eu.no if jogo.eu else null]:
		if is_instance_valid(n):
			_pintar(jogo, n, int(jogo.perfil.conjunto), int(jogo.perfil.cabelo), int(jogo.perfil.pele))
	_modo(jogo)
	if not jogo.palco.visible:
		_sem_atirador(jogo)
		return
	_cenario(jogo, delta)
	var tela: Control = jogo.hud.tela
	var arsenal := ""
	for c in tela.get_children():
		if c is PanelContainer and c.get_child_count() > 0 and c.get_child(0).get_child_count() > 0:
			var t = c.get_child(0).get_child(0)
			if not t is Label:
				continue
			if t.text == "PERSONAGEM":
				_personagem(jogo)
				return
			for k in jogo.ARMAS:
				if t.text == jogo.ARMAS[k].nome:
					arsenal = k
		if c is Label and c.text == "ESCOLHE O MODO":
			_modos(jogo)
			return
	# zoom do lobby
	var perto: bool = arsenal != ""
	jogo.camera.fov = lerpf(jogo.camera.fov, 27.0 if perto else 32.0, minf(1.0, delta * 8.0))
	jogo.camera.position = jogo.palco.position + Vector3(0.0, 1.45, 5.0)
	jogo.camera.look_at(jogo.palco.position + Vector3(0.0, 1.05, 0))
	if perto:
		_arsenal(jogo, arsenal, delta)
	else:
		_sem_atirador(jogo)


# ---------- roupa pintada nas cores dos vértices ----------

func _pintar(jogo, p: Node3D, roupa: int, cabelo: int, pele: int) -> void:
	var chave := "%d-%d-%d" % [roupa % 15, cabelo % 5, pele % 4]
	if not p.has_meta("novo") or str(p.get_meta("roupa", "")) == chave:
		return
	p.set_meta("roupa", chave)
	if not malhas.has(chave):
		var base: ArrayMesh = Novidades._malha
		var d: Array = base.surface_get_arrays(0)
		var pos: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
		var cores: PackedColorArray = d[Mesh.ARRAY_COLOR]
		var caixa: AABB = base.get_aabb()
		var r: Array = ROUPAS[roupa % 15]
		for i in cores.size():
			var c: Color = cores[i]
			var h: float = (pos[i].y - caixa.position.y) / caixa.size.y
			var claro: bool = c.s < 0.22 and c.v > 0.55
			var novo := ""
			if h > 0.85 and c.s < 0.3 and c.v > 0.45:
				if cabelo % 5 != 4:
					novo = CABELOS[cabelo % 5]
			elif c.s > 0.22 and c.r > c.b and c.v > 0.45:
				cores[i] = c * Color(PELES[pele % 4])
			elif not r.is_empty():
				if claro and h < 0.09:
					novo = r[3] if h < 0.025 else r[2]
				elif claro and h > 0.5 and h < 0.85:
					novo = r[3] if (h > 0.66 and h < 0.69) else r[0]
				elif h > 0.26 and h < 0.55:
					if c.v < 0.35:
						cores[i] = Color(r[1])
					elif claro:
						novo = r[3]
			if novo != "":
				var alvo := Color(novo)
				cores[i] = Color(alvo.r * c.v, alvo.g * c.v, alvo.b * c.v)
		d[Mesh.ARRAY_COLOR] = cores
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
		malhas[chave] = m
	var j: Dictionary = p.get_meta("j")
	j.mi.mesh = malhas[chave]


# ---------- peças das telas ----------

func _caixa(cor: Color, borda := Color(1, 1, 1, 0.14)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(16)
	s.border_color = borda
	s.set_border_width_all(3)
	return s


func _cartao(jogo, pai: Control, tam: Vector2, cor: Color, marcado: bool, acao: Callable) -> Button:
	var b: Button = jogo.hud.botao(pai, "", cor, acao, tam, 18)
	for e in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(e, _caixa(cor, Color("ff9d2e") if marcado else Color(1, 1, 1, 0.14)))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


func _nome(jogo, pai: Control, t: String, y: float, largura: float, tam := 18) -> void:
	var l: Label = jogo.hud.texto(pai, t, tam)
	l.position = Vector2(0, y)
	l.size = Vector2(largura, 30)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# miniatura 3D do personagem; desenha uma vez e congela
func _mini(jogo, pai: Control, roupa: int, cabelo: int, pele: int, rosto: bool) -> void:
	var q := SubViewportContainer.new()
	q.stretch = true
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.position = Vector2(8, 8)
	q.size = Vector2(154, 160)
	pai.add_child(q)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	q.add_child(vp)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-30, 20, 0)
	vp.add_child(sol)
	var p: Node3D = B.pessoa(jogo.visual_meu())
	p.rotation.y = PI
	vp.add_child(p)
	Novidades._vestir(p)
	_pintar(jogo, p, roupa, cabelo, pele)
	B.posar(p, {"tempo": 0.0, "pose": "pe"}, 1.0)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 30.0
	cam.position = Vector3(0, 1.65, 1.6) if rosto else Vector3(0, 0.95, 3.8)
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(vp):
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)


func _personagem(jogo) -> void:
	jogo.hud._limpar_tela()
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var tela: Control = jogo.hud.tela
	var w: float = get_viewport().get_visible_rect().size.x
	var fundo := Panel.new()
	fundo.add_theme_stylebox_override("panel", _caixa(Color(0.05, 0.08, 0.14, 0.94)))
	fundo.position = Vector2(w - 580, 16)
	fundo.size = Vector2(564, 688)
	tela.add_child(fundo)
	for i in 3:
		var a := _cartao(jogo, fundo, Vector2(172, 56), Color("b8620f") if i == aba else Color("1b2a41"), i == aba, func():
			aba = i
			_personagem(jogo))
		a.position = Vector2(12 + i * 184, 12)
		_nome(jogo, a, ["ROUPAS", "CABELO", "PELE"][i], 14, 172, 20)
	var rolar := ScrollContainer.new()
	rolar.position = Vector2(12, 82)
	rolar.size = Vector2(540, 594)
	rolar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fundo.add_child(rolar)
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 9)
	grade.add_theme_constant_override("v_separation", 9)
	rolar.add_child(grade)
	var chave: String = ["conjunto", "cabelo", "pele"][aba]
	var total: int = [15, 5, 4][aba]
	var atual: int = int(jogo.perfil[chave]) % total
	for i in total:
		var b := _cartao(jogo, grade, Vector2(170, 204), Color("22324e"), i == atual, func():
			jogo.perfil[chave] = i
			jogo.salvar_perfil()
			jogo.vestir()
			_personagem(jogo))
		var v := [int(jogo.perfil.conjunto), int(jogo.perfil.cabelo), int(jogo.perfil.pele)]
		v[aba] = i
		_mini(jogo, b, v[0], v[1], v[2], aba > 0)
		var t: String = str(B.CONJUNTOS[i].nome) if aba == 0 else "Cor %d" % (i + 1)
		_nome(jogo, b, ("✓ " if i == atual else "") + t, 172, 170)


# ---------- arsenal: boneco atirando ----------

func _arsenal(jogo, tipo: String, delta: float) -> void:
	var tela: Control = jogo.hud.tela
	if not tela.has_node("Armas"):
		for c in tela.get_children():
			if c is Button:
				for k in jogo.ARMAS:
					if c.text == jogo.ARMAS[k].nome:
						c.hide()
		var fila := HBoxContainer.new()
		fila.name = "Armas"
		fila.add_theme_constant_override("separation", 10)
		fila.position = Vector2(20, 590)
		tela.add_child(fila)
		for k in jogo.ARMAS:
			var b := _cartao(jogo, fila, Vector2(160, 110), Color("b8620f") if k == tipo else Color("16233a"), k == tipo, jogo.hud.mostrar_arsenal.bind(k))
			b.draw.connect(func(): jogo.hud.silhueta(b, k, Vector2(80, 44), 1.3, Color.WHITE))
			_nome(jogo, b, str(jogo.ARMAS[k].nome), 76, 160, 16)
	jogo.mostrar_arma("")
	jogo.boneco_lobby.hide()
	if not is_instance_valid(atirador):
		atirador = B.pessoa(jogo.visual_meu())
		atirador.rotation.y = PI + 0.8
		jogo.palco.add_child(atirador)
		Novidades._vestir(atirador)
		arma = ""
	_pintar(jogo, atirador, int(jogo.perfil.conjunto), int(jogo.perfil.cabelo), int(jogo.perfil.pele))
	var mao: Node3D = B.parte(atirador, "mao")
	if arma != tipo:
		arma = tipo
		for c in mao.get_children():
			c.queue_free()
		mao.add_child(M.arma(tipo))
	tiro -= delta
	var fogo: bool = fmod(tempo, 2.6) < 1.6
	B.posar(atirador, {"tempo": tempo, "pose": "pe", "arma": jogo.ARMAS[tipo].tipo, "mira": true, "atira": fogo}, delta)
	if fogo and tiro <= 0.0:
		tiro = maxf(0.12, float(jogo.ARMAS[tipo].cad))
		jogo.tocar_som("t_" + tipo, -14.0)
		var frente: Vector3 = -atirador.global_basis.z
		var boca: Vector3 = mao.global_position + frente * (0.45 if jogo.ARMAS[tipo].tipo == "curta" else 0.85) + Vector3(0, 0.08, 0)
		jogo._clarao(boca - jogo.global_position)
		jogo._rastro(boca, boca + frente * 6.0)


func _sem_atirador(jogo) -> void:
	if is_instance_valid(atirador):
		atirador.queue_free()
		atirador = null
		if is_instance_valid(jogo.boneco_lobby):
			jogo.boneco_lobby.show()


# ---------- modos ----------

func _modo(jogo) -> void:
	var ranq: bool = str(jogo.perfil.get("modo", "classico")) == "ranqueada" and jogo.nivel() >= 8
	if not ranq:
		Rank.valia = false
	for c in jogo.hud.tela.get_children():
		if c is Button and c.text.begins_with("MODO:"):
			c.text = "MODO: %s  ▲" % ("RANQUEADA" if ranq else "CLÁSSICO")
			if not ranq:
				jogo.perfil.dificuldade = 0 if jogo.nivel() < 8 else 1


func _modos(jogo) -> void:
	jogo.hud._limpar_tela(Color(0.03, 0.05, 0.11, 0.96))
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var w: float = get_viewport().get_visible_rect().size.x
	_nome(jogo, jogo.hud.tela, "MODOS DE JOGO", 36, w, 40)
	var nivel: int = jogo.nivel()
	var atual: String = str(jogo.perfil.get("modo", "classico")) if nivel >= 8 else "classico"
	var lista := [["classico", "CLÁSSICO", "Ganha XP e moedas", "c9690f", true],
		["ranqueada", "RANQUEADA", "Vale patente" if nivel >= 8 else "Libera no nível 8", "6b2fa8", nivel >= 8],
		["treino", "TREINO", "Testar as armas", "1f7a52", true], ["cs", "CS 4x4", "Em breve", "2a4a75", false]]
	var largura: float = (w - 100.0) / 4.0
	for i in 4:
		var m: Array = lista[i]
		var aberto: bool = m[4]
		var cor := Color(str(m[3])) if aberto else Color(str(m[3])).darkened(0.6)
		var b := _cartao(jogo, jogo.hud.tela, Vector2(largura, 460), cor, m[0] == atual, func():
			if m[0] == "treino":
				jogo.hud._treinar()
			else:
				jogo.perfil.modo = m[0]
				jogo.salvar_perfil()
				jogo.hud.mostrar_lobby())
		b.position = Vector2(20 + i * (largura + 20), 160)
		b.disabled = not aberto
		b.draw.connect(func():
			var o := Vector2(largura / 2, 170)
			var br := Color(1, 1, 1, 0.95)
			b.draw_circle(o, 92, Color(0, 0, 0, 0.25))
			if not aberto:
				b.draw_arc(o + Vector2(0, -20), 30, PI, TAU, 24, br, 12.0)
				b.draw_rect(Rect2(o + Vector2(-45, -20), Vector2(90, 70)), br)
			elif i == 0:
				b.draw_arc(o + Vector2(0, -10), 52, PI, TAU, 32, br, 16.0)
				b.draw_line(o + Vector2(-52, -10), o + Vector2(0, 55), br, 5.0)
				b.draw_line(o + Vector2(52, -10), o + Vector2(0, 55), br, 5.0)
				b.draw_rect(Rect2(o + Vector2(-14, 45), Vector2(28, 30)), br)
			elif i == 1:
				var p := PackedVector2Array()
				for k in 10:
					p.append(o + Vector2.UP.rotated(k * PI / 5) * (70.0 if k % 2 == 0 else 30.0))
				b.draw_colored_polygon(p, Color("ffd36b"))
			else:
				b.draw_arc(o, 55, 0, TAU, 48, br, 10.0)
				b.draw_circle(o, 16, br))
		_nome(jogo, b, str(m[1]), 310, largura, 34)
		_nome(jogo, b, str(m[2]), 366, largura, 19)


# ---------- cenário com avião decolando ----------

func _cenario(jogo, delta: float) -> void:
	if not is_instance_valid(cena):
		for c in jogo.palco.get_children():
			if c is Node3D and c.position.is_equal_approx(Vector3(9, 5.5, -40)):
				c.hide()
		cena = Node3D.new()
		jogo.palco.add_child(cena)
		M.cubo(cena, Vector3(160, 0.2, 90), Vector3(0, -1.0, -58), Color("4f8f4a"))
		M.cubo(cena, Vector3(90, 0.2, 7), Vector3(0, -0.85, -30), Color("3a3f48"))
		for i in range(-12, 13):
			M.cubo(cena, Vector3(1.8, 0.05, 0.3), Vector3(i * 3.5, -0.72, -30), Color("f4f4f4"), true)
			M.cubo(cena, Vector3(0.25, 0.25, 0.25), Vector3(i * 3.5, -0.7, -26), Color("ffd36b"), true)
		for h in [[-22, -62, 14], [4, -75, 20], [27, -60, 12]]:
			M.tubo(cena, 1.0, h[2], h[2] * 0.55, Vector3(h[0], h[2] * 0.27 - 1.0, h[1]), Color("3f7a52"))
		M.tubo(cena, 0.9, 1.3, 9.0, Vector3(13, 3.5, -40), Color("d8dde6"))
		M.cubo(cena, Vector3(4, 1.6, 4), Vector3(13, 8.6, -40), Color("2f5f86"))
		for x in [-13, -9, 9, 17]:
			M.tubo(cena, 0.15, 0.3, 4.0, Vector3(x, 1.0, -22), Color("7a5533"))
			M.tubo(cena, 0.1, 1.6, 0.9, Vector3(x, 3.3, -22), Color("2f8f4a"))
		aviao = M.aviao()
		aviao.scale = Vector3.ONE * 0.7
		aviao.rotation.y = PI / 2
		cena.add_child(aviao)
	# corre na pista, levanta o nariz e sobe; repete a cada 9 s
	var t: float = fmod(tempo, 9.0) / 9.0
	var sobe: float = maxf(0.0, t - 0.45)
	aviao.position = Vector3(30.0 - 62.0 * t * (0.4 + 0.6 * t), 0.6 + sobe * sobe * 45.0, -30)
	aviao.rotation.x = minf(0.3, sobe * 1.2)
	for h in aviao.get_meta("helices"):
		h.rotate_z(delta * 28.0)
