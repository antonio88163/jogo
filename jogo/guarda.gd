# guarda-roupa por peça, posição do boneco no lobby e tabela de patentes
extends "res://telas.gd"

# [nome, cor, tipo]
const PECAS := {
	"camisa": [["Branca", "ffffff", ""], ["Preta", "1c1c22", ""], ["Vermelha", "c0392b", ""], ["Azul", "2458c4", ""],
		["Moletom preto", "23252b", "longa"], ["Moletom vinho", "8c1f2f", "longa"], ["Moletom verde", "1f7a44", "longa"], ["Sem camisa", "", "sem"]],
	"calcao": [["Short preto", "1c1c22", ""], ["Short azul", "2458c4", ""], ["Short amarelo", "f2c14e", ""], ["Calça jeans", "3b5b8c", "longa"],
		["Calça preta", "1a1a1f", "longa"], ["Calça militar", "55603a", "longa"], ["Cueca preta", "16161a", "cueca"], ["Cueca vermelha", "b02a2a", "cueca"]],
	"sapato": [["Tênis branco", "ffffff", ""], ["Tênis preto", "1c1c22", ""], ["Tênis vermelho", "c0392b", ""], ["Sandália", "6b4226", "sandalia"], ["Descalço", "", "sem"]]}
const ABAS := [["camisa", "CAMISA"], ["calcao", "CALÇA"], ["sapato", "CALÇADO"], ["cabelo", "CABELO"], ["pele", "PELE"]]

var prova := {}   # troca só nas miniaturas


func _v(jogo, chave: String) -> int:
	return int(prova.get(chave, jogo.perfil.get(chave, 0)))


# sombra e luz que desenham o peitoral e o abdômen na pele
func _musculo(u: float, h: float) -> float:
	if u > 0.1 or h < 0.57 or h > 0.775:
		return 1.0
	if h > 0.685 and absf(h - (0.695 + u * u * 1.6)) < 0.011:
		return 0.62
	if u < 0.007:
		return 0.7
	if h > 0.71 and h < 0.755 and u > 0.02 and u < 0.075:
		return 1.12
	if h < 0.68 and u < 0.052:
		if fmod(h - 0.57, 0.035) < 0.008 or u > 0.044:
			return 0.72
		return 1.08
	return 1.0


func _pintar(jogo, p: Node3D, _roupa: int, _cabelo: int, _pele: int) -> void:
	var chave := "%d-%d-%d-%d-%d" % [_v(jogo, "camisa"), _v(jogo, "calcao"), _v(jogo, "sapato"), _v(jogo, "cabelo") % 5, _v(jogo, "pele") % 4]
	if not p.has_meta("novo") or str(p.get_meta("roupa", "")) == chave:
		return
	p.set_meta("roupa", chave)
	if not malhas.has(chave):
		var base: ArrayMesh = Novidades._malha
		var d: Array = base.surface_get_arrays(0)
		var pos: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
		var cores: PackedColorArray = d[Mesh.ARRAY_COLOR]
		var caixa: AABB = base.get_aabb()
		var meio: Vector3 = caixa.get_center()
		var camisa: Array = PECAS.camisa[_v(jogo, "camisa") % 8]
		var calca: Array = PECAS.calcao[_v(jogo, "calcao") % 8]
		var pe: Array = PECAS.sapato[_v(jogo, "sapato") % 5]
		var tom := Color(PELES[_v(jogo, "pele") % 4])
		var nu: Color = Color(0.9, 0.64, 0.5) * tom
		for i in cores.size():
			var c: Color = cores[i]
			var h: float = (pos[i].y - caixa.position.y) / caixa.size.y
			var claro: bool = c.s < 0.22 and c.v > 0.55
			var pintar := ""
			var pelado := false
			# o branco do olho é claro como o cabelo, mas não pode ser pintado junto
			var olho: bool = absf(absf(pos[i].x + 0.007) - 0.027) < 0.015 and absf(pos[i].y - 1.618) < 0.007 and pos[i].z > 0.06 and pos[i].z < 0.1
			if h > 0.85 and c.s < 0.3 and c.v > 0.45 and not olho:
				if _v(jogo, "cabelo") % 5 != 4:
					pintar = CABELOS[_v(jogo, "cabelo") % 5]
			elif c.s > 0.22 and c.r > c.b and c.v > 0.45:
				if h < 0.3 and calca[2] == "longa":
					pintar = calca[1]
				elif h > 0.49 and h < 0.8 and camisa[2] == "longa" and absf(pos[i].x - meio.x) > caixa.size.x * 0.25:
					pintar = camisa[1]
				else:
					cores[i] = c * tom
			elif claro and h < 0.09:
				# sandália: sola e duas tiras, o resto é o pé
				var frente: float = (pos[i].z - meio.z) / caixa.size.y
				var tira: bool = h < 0.02 or (frente > 0.015 and frente < 0.032) or (frente > 0.062 and frente < 0.078)
				if pe[2] == "sem" or (pe[2] == "sandalia" and not tira):
					pelado = true
				else:
					pintar = pe[1]
			elif claro and h > 0.5 and h < 0.85:
				if camisa[2] == "sem":
					pelado = true
				else:
					pintar = camisa[1]
			elif h > 0.26 and h < 0.55 and (claro or c.v < 0.35):
				if calca[2] == "cueca" and h < 0.43:
					pelado = true
				else:
					cores[i] = Color(str(calca[1]))
			if pelado:
				var f := 1.0
				if camisa[2] == "sem" and pos[i].z > meio.z:
					f = _musculo(absf(pos[i].x - meio.x) / caixa.size.y, h)
				cores[i] = Color(nu.r * f, nu.g * f, nu.b * f)
			elif pintar != "":
				var alvo := Color(pintar)
				var luz: float = maxf(c.v, 0.85)
				cores[i] = Color(alvo.r * luz, alvo.g * luz, alvo.b * luz)
		d[Mesh.ARRAY_COLOR] = cores
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d)
		malhas[chave] = m
	var j: Dictionary = p.get_meta("j")
	j.mi.mesh = malhas[chave]


# miniatura: fica ligada, senão as de baixo da lista saem vazias
func _foto_peca(jogo, pai: Control, chave: String, i: int) -> void:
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
	prova = {chave: i}
	_pintar(jogo, p, 0, 0, 0)
	prova = {}
	B.posar(p, {"tempo": 0.0, "pose": "pe"}, 1.0)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 30.0
	var onde: Array = {"camisa": [1.25, 2.2], "calcao": [0.65, 2.4], "sapato": [0.25, 1.6], "cabelo": [1.65, 1.6], "pele": [1.3, 2.4]}[chave]
	cam.position = Vector3(0, onde[0], onde[1])


func _personagem(jogo) -> void:
	jogo.hud._limpar_tela()
	jogo.hud._voltar(jogo.hud.mostrar_lobby)
	var w: float = get_viewport().get_visible_rect().size.x
	var fundo := Panel.new()
	fundo.name = "Guarda"
	fundo.add_theme_stylebox_override("panel", _caixa(Color(0.05, 0.08, 0.14, 0.94)))
	fundo.position = Vector2(w - 580, 16)
	fundo.size = Vector2(564, 688)
	jogo.hud.tela.add_child(fundo)
	for i in ABAS.size():
		var a := _cartao(jogo, fundo, Vector2(104, 56), Color("b8620f") if i == aba else Color("1b2a41"), i == aba, func():
			aba = i
			_personagem(jogo))
		a.position = Vector2(12 + i * 109, 12)
		_nome(jogo, a, ABAS[i][1], 16, 104, 15)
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
	var chave: String = ABAS[aba][0]
	var total: int = PECAS[chave].size() if PECAS.has(chave) else (5 if chave == "cabelo" else 4)
	var atual: int = int(jogo.perfil.get(chave, 0)) % total
	for i in total:
		var b := _cartao(jogo, grade, Vector2(170, 204), Color("22324e"), i == atual, func():
			jogo.perfil[chave] = i
			jogo.salvar_perfil()
			jogo.vestir()
			_personagem(jogo))
		_foto_peca(jogo, b, chave, i)
		var t: String = str(PECAS[chave][i][0]) if PECAS.has(chave) else "Cor %d" % (i + 1)
		_nome(jogo, b, t, 172, 170, 16)


func _process(delta: float) -> void:
	super(delta)
	var jogo = get_tree().current_scene
	if jogo == null or jogo.get("hud") == null or jogo.hud.tela == null or not jogo.palco.visible:
		return
	if is_instance_valid(aviao):
		aviao.hide()
	var tela: Control = jogo.hud.tela
	if tela.has_node("Perfil") and not tela.get_node("Perfil").has_node("Patentes"):
		_patentes(jogo, tela.get_node("Perfil"))
	if is_instance_valid(atirador):
		return
	# painel aberto: a câmera anda para a direita e o boneco fica fora dele
	var lado: float = 0.9 if tela.has_node("Perfil") or tela.has_node("Guarda") else 0.0
	jogo.camera.position = jogo.palco.position + Vector3(lado, 1.45, 5.8)
	jogo.camera.look_at(jogo.palco.position + Vector3(lado, 1.05, 0))


# quantos pontos cada patente pede, em duas fileiras
func _patentes(jogo, caixa: Control) -> void:
	var fila := GridContainer.new()
	fila.name = "Patentes"
	fila.columns = 5
	fila.position = Vector2(20, 540)
	fila.add_theme_constant_override("h_separation", 4)
	caixa.add_child(fila)
	var pontos := [0, 360, 900, 1620, 2520, 3600, 4860, 6300, 7920, 9720]
	for i in 10:
		var l: Label = jogo.hud.texto(fila, "%s\n%d pts" % [Rank.NOMES[i], pontos[i]], 14, Color(str(Rank.CORES[i])))
		l.custom_minimum_size = Vector2(112, 48)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
